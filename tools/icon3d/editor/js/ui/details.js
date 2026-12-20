// The tabs under the 3D view: the model's boxes, its other settings, and what's probably wrong with it.
"use strict";
(function (I3D) {
	const { $, el, button, iconButton, toast } = I3D.dom;
	const { model } = I3D;

	const FIELDS = [
		{ id: "box-x", low: "x0", high: "x1", size: false }, { id: "box-w", low: "x0", high: "x1", size: true },
		{ id: "box-y", low: "y0", high: "y1", size: false }, { id: "box-d", low: "y0", high: "y1", size: true },
		{ id: "box-z", low: "z0", high: "z1", size: false }, { id: "box-h", low: "z0", high: "z1", size: true }
	];

	class Details {
		#editor;
		#problemsOf = null;
		#boxShown = null;

		constructor(editor) {
			this.#editor = editor;
			for (const tab of ["boxes", "model", "problems"])
				$(`tab-${tab}`).addEventListener("click", () => this.show(tab));
			$("box-tools").append(
				iconButton("plus", "Add a box", () => this.addBox(), { id: "add-box" }),
				iconButton("copy", "Duplicate this box", () => this.duplicateBox(), { id: "duplicate-box" }),
				iconButton("trash", "Delete this box (Delete)", () => this.deleteBox(), { id: "delete-box" }));
			for (const field of FIELDS)
				$(field.id).addEventListener("change", event => this.#setField(field, event.target.valueAsNumber));
			$("box-number").addEventListener("change", event => this.#renumber(event.target.valueAsNumber));
			$("drawn-on").addEventListener("click", () => this.#pickBase());
			$("fixed").addEventListener("change", event => this.#editor.commit("change how it's turned",
				model.setFixed(this.#editor.committed, this.#editor.selection.model, event.target.checked)));
			$("rest-kind").addEventListener("change", event => this.#setRestKind(event.target.value));
			for (const id of ["rest-levels", "rest-left", "rest-right"])
				$(id).addEventListener("change", () => this.#readRest());
		}

		show(tab) {
			for (const other of ["boxes", "model", "problems"]) {
				$(`tab-${other}`).setAttribute("aria-selected", other === tab);
				$(`page-${other}`).hidden = other !== tab;
			}
			this.#editor.refresh();
		}

		// ---- Boxes ----

		addBox() {
			const { doc, committed, selection, model: shown } = this.#editor;
			const depth = Math.min(doc.width, doc.height);
			const size = Math.max(4, Math.round(depth / 4));
			const box = this.#editor.box ?? { x0: 0, x1: doc.width, y0: 0, y1: depth, z0: 0, z1: 0 };
			const x = Math.round((box.x0 + box.x1 - size) / 2), y = Math.round((box.y0 + box.y1 - size) / 2);

			// On top of the selected box, else in front of it or beside it: wherever there's room
			const places = [[x, y, box.z1], [x, box.y0 - size, box.z0], [box.x1, y, box.z0], [box.x0 - size, y, box.z0], [x, box.y1, box.z0]].map(([x0, y0, z0]) =>
				({ x0, x1: x0 + size, y0, y1: y0 + size, z0, z1: z0 + size }));
			const isFree = place => place.x0 >= 0 && place.x1 <= doc.width && place.y0 >= 0 && place.y1 <= depth && place.z1 <= doc.height &&
				!shown.parts.some(part => I3D.checks.overlaps(part.box, place));
			const added = model.addBox(committed, selection.model, places.find(isFree) ?? model.clampBox(places[0], doc.width, doc.height, true));
			this.#editor.commit("add a box", added.doc, { number: added.number, slot: "front", frame: 0 });
		}

		duplicateBox() {
			const { committed, selection, part } = this.#editor;
			if (!part)
				return;
			const copy = model.duplicateBox(committed, selection.model, selection.number);
			this.#editor.commit("duplicate a box", copy.doc, { number: copy.number });
		}

		deleteBox() {
			const { committed, selection, part, model: shown } = this.#editor;
			if (!part)
				return;
			if (shown.parts.length === 1 && !shown.rest && !shown.fixed) {
				toast("A model needs at least one box. Delete the model instead.");
				return;
			}
			this.#editor.commit("delete a box", model.deleteBox(committed, selection.model, selection.number), { frame: 0 });
		}

		#setField({ low, high, size }, value) {
			const { doc, committed, selection, box, part, basePart } = this.#editor;
			if (!Number.isFinite(value) || !part || basePart) {
				this.#editor.refresh();
				return;
			}
			const wanted = { ...box };
			if (size) {
				wanted[high] = box[low] + Math.max(1, value);
			} else {
				wanted[low] = value;
				wanted[high] = value + box[high] - box[low];
			}
			this.setBox(size ? "resize box" : "move box", model.clampBox(wanted, doc.width, doc.height, !size));
		}

		setBox(label, wanted) {
			const { committed, selection } = this.#editor;
			this.#editor.commit(label, model.setBox(committed, selection.model, selection.number, wanted, {
				stretch: $("stretch").checked, sprite: this.#editor.spriteOf(selection.model)
			}));
		}

		/** Moves the selected box by whole pixels */
		nudge(x, y, z) {
			const { doc, box, part, basePart } = this.#editor;
			if (!part || basePart)
				return;
			this.setBox("move box", model.clampBox({
				x0: box.x0 + x, x1: box.x1 + x, y0: box.y0 + y, y1: box.y1 + y, z0: box.z0 + z, z1: box.z1 + z
			}, doc.width, doc.height, true));
		}

		#renumber(number) {
			const { committed, selection, part } = this.#editor;
			if (!part || !Number.isInteger(number) || number < 1 || number > 999) {
				this.#editor.refresh();
				return;
			}
			this.#editor.commit("renumber a box", model.renumberBox(committed, selection.model, selection.number, number), { number });
		}

		// ---- The model ----

		async #pickBase() {
			const { doc, file, otherFile, selection, bases } = this.#editor;
			const items = (from, isOther) => [...model.index(from).models.values()]
				.filter(shown => (isOther || shown.name !== selection.model) && shown.parts.length)
				.map(shown => ({ name: shown.name, model: shown, doc: from, isOther }));
			const groups = [{ title: file.name, items: items(doc, false) }];
			if (otherFile)
				groups.push({ title: otherFile.name, items: items(otherFile.doc, true) });
			const picked = await I3D.picker.pick("What is this drawn on?", groups, bases.has(selection.model) && "It isn't an overlay");
			if (picked === undefined)
				return;
			if (picked)
				bases.set(selection.model, { name: picked.name, isOther: picked.isOther });
			else
				bases.delete(selection.model);
			this.#editor.select({ frame: 0 });
		}

		get #rest() {
			const { doc, model: shown } = this.#editor;
			return shown?.rest ? model.readRest(shown.rest, doc.width, doc.height) : null;
		}

		#setRest(rest) {
			this.#editor.commit("change what rests on it", model.setRest(this.#editor.committed, this.#editor.selection.model, rest));
		}

		#setRestKind(kind) {
			const { doc, box } = this.#editor;
			const top = Math.min(box?.z1 ?? 8, doc.height - 1);
			const now = this.#rest ?? { levels: [top], left: box?.x0 ?? 0, right: box?.x1 ?? doc.width };
			const levels = kind === "shelves" && now.levels.length < 2
				? [...new Set([0, 1, 2].map(i => Math.round(doc.height / 3 * i) + 2))] : now.levels.slice(0, kind === "bed" ? 1 : undefined);
			this.#setRest(kind === "nothing" ? null : { ...now, levels });
		}

		#readRest() {
			const { doc } = this.#editor;
			const levels = $("rest-levels").value.split(/[^0-9]+/).filter(Boolean).map(Number).sort((a, b) => a - b);
			const left = $("rest-left").valueAsNumber, right = $("rest-right").valueAsNumber;
			if (!levels.length || levels.at(-1) >= doc.height || !(left >= 0 && right > left && right <= doc.width)) {
				toast(`Heights go from 0 to ${doc.height - 1}, and left to right from 0 to ${doc.width}.`);
				this.#editor.refresh();
				return;
			}
			if (levels.some((level, i) => i && level - levels[i - 1] < 2)) {
				toast("Shelves need to be at least 2 pixels apart.");
				this.#editor.refresh();
				return;
			}
			this.#setRest({ levels, left, right });
		}

		// ---- Showing it ----

		render() {
			const { doc, model: shown } = this.#editor;
			if (!doc)
				return;
			$("details").classList.toggle("is-empty", !shown);
			if (!shown)
				return;
			this.#showBoxes();
			this.#showModel(shown);
			this.#showProblems(shown);
		}

		#showBoxes() {
			const { doc, numbers, selection, box, part, basePart, model: shown } = this.#editor;
			const chips = $("boxes");
			const focused = chips.contains(document.activeElement);
			chips.replaceChildren(...numbers.map(number => el("button.chip", {
				type: "button", role: "option", "aria-selected": number === selection.number,
				title: shown.parts.some(part => part.number === number) ? "" : "Only what it's drawn on has this box",
				onclick: () => this.#editor.select({ number, frame: 0 })
			}, `Box ${number}`)));
			if (focused)
				chips.querySelector('[aria-selected="true"]')?.focus();

			const isLocked = !part || Boolean(basePart);
			$("duplicate-box").disabled = isLocked;
			$("delete-box").disabled = !part;
			$("box-fields").disabled = isLocked;
			$("box-locked").hidden = !basePart;
			const limits = { x: doc.width, y: Math.min(doc.width, doc.height), z: doc.height };
			for (const { id, low, high, size } of FIELDS) {
				const input = $(id);
				input.min = size ? 1 : 0;
				input.max = limits[low[0]];
				if (box !== this.#boxShown || document.activeElement !== input) // Don't undo what's being typed
					input.value = !box ? "" : size ? box[high] - box[low] : box[low];
			}
			this.#boxShown = box;
			$("box-number").value = selection.number;
			$("box-number").disabled = !part;
		}

		#showModel(shown) {
			const { bases, selection, otherFile, sprites, doc } = this.#editor;
			const base = bases.get(selection.model);
			$("drawn-on").textContent = base ? `${base.name || "(no name)"}${base.isOther ? `, in ${otherFile.name}` : ""}` : "Nothing: it's a model of its own";

			const sprite = sprites?.doc.states.find(state => state.name === shown.name);
			$("fixed").checked = Boolean(shown.fixed);
			$("fixed-note").hidden = !(sprite?.dirs > 1);

			const rest = this.#rest;
			const isShelves = rest?.levels.length > 1;
			$("rest-kind").value = !rest ? "nothing" : isShelves ? "shelves" : "bed";
			$("rest-fields").hidden = !rest;
			if (rest) {
				$("rest-levels-label").textContent = isShelves ? "Heights of the shelves" : "Height";
				$("rest-levels").value = rest.levels.join(", ");
				$("rest-left").value = rest.left;
				$("rest-right").value = rest.right;
				$("rest-left").max = $("rest-right").max = doc.width;
			}
			$("rest-note").textContent = !rest ? "" : isShelves
				? "Things put on it stand on the shelf nearest their height." : "People who lie down on its tile lie this high up. Bedsheets do too.";
		}

		#showProblems(shown) {
			const { doc, sprites, base } = this.#editor;
			const key = [shown, sprites, base];
			if (this.#problemsOf?.every((value, i) => value === key[i]))
				return;
			this.#problemsOf = key;
			const problems = I3D.checks.checkModel(doc, shown, { sprites: sprites?.doc, base });
			const tab = $("tab-problems");
			tab.textContent = problems.length ? `Problems (${problems.length})` : "No problems";
			tab.classList.toggle("has-problems", problems.length > 0);
			$("problems").replaceChildren(...problems.map(({ text, number, slot }) => el("li", {},
				number === undefined ? text : button(text, () => {
					this.#editor.select({ number, frame: 0, ...slot && { slot } });
				}, { title: "Show where" }))));
			$("no-problems").hidden = problems.length > 0;
			$("no-problems").textContent = sprites ? "This model looks fine."
				: "This model looks fine. Open the 2D icon too, to check that the model's name matches one of its states.";
		}
	}

	I3D.Details = Details;
})(globalThis.I3D ??= {});
