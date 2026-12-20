// The list of models in the file.
"use strict";
(function (I3D) {
	const { $, el, button, iconButton, askName, toast, tell } = I3D.dom;
	const { model } = I3D;

	class Models {
		#editor;
		#shown = null;
		#file = null;
		#scrolledTo = null;
		#pictures = new Map(); // Each model's row, and the states it was drawn from

		constructor(editor) {
			this.#editor = editor;
			$("model-search").addEventListener("input", () => { this.#shown = null; this.render(); });
			$("model-tools").append(
				button("New model", () => this.create(), { primary: true, id: "new-model" }),
				iconButton("rename", "Rename this model", () => this.rename(), { id: "rename-model" }),
				iconButton("copy", "Duplicate this model", () => this.duplicate(), { id: "duplicate-model" }),
				iconButton("trash", "Delete this model", () => this.remove(), { id: "delete-model" }));
			$("models").addEventListener("keydown", event => this.#step(event));
		}

		// ---- Changing the list ----

		async create() {
			const made = await I3D.askNewModel(this.#editor);
			if (made)
				this.#editor.commit("new models", made.doc, { model: made.name, number: 1, slot: "front", frame: 0 });
		}

		async rename() {
			const { committed, selection } = this.#editor;
			const name = await this.#askFreeName("Rename the model", selection.model, selection.model);
			if (name === null || name === selection.model)
				return;
			const base = this.#editor.bases.get(selection.model);
			if (base)
				this.#editor.bases.set(name, base);
			this.#editor.commit("rename a model", model.renameModel(committed, selection.model, name), { model: name });
		}

		async duplicate() {
			const { committed, selection } = this.#editor;
			const name = await this.#askFreeName("Duplicate the model", `${selection.model}-copy`);
			if (name !== null)
				this.#editor.commit("duplicate a model", model.duplicateModel(committed, selection.model, name), { model: name });
		}

		#askFreeName(title, value, except = null) {
			return askName(title, "Name of the 2D icon state it's for", value, name => model.checkName(this.#editor.doc, name, except));
		}

		remove() {
			const { committed, selection } = this.#editor;
			const names = [...model.index(committed).models.keys()];
			const at = names.indexOf(selection.model);
			this.#editor.commit("delete a model", model.deleteModel(committed, selection.model), { model: names[at + 1] ?? names[at - 1] ?? null });
			toast(`Deleted ${selection.model || "the model without a name"}.`, { text: "Undo", run: () => this.#editor.undo() });
		}

		#step(event) {
			const by = { ArrowUp: -1, ArrowDown: 1 }[event.key];
			if (!by)
				return;
			event.preventDefault();
			event.stopPropagation();
			const rows = [...$("models").querySelectorAll("button.row")];
			const next = rows[rows.findIndex(row => row.getAttribute("aria-selected") === "true") + by];
			next?.focus();
			next?.click();
		}

		// ---- Showing it ----

		render() {
			const { doc, selection, sprites } = this.#editor;
			if (!doc)
				return;
			const { models, others } = model.index(doc);
			for (const id of ["rename-model", "duplicate-model", "delete-model"])
				$(id).disabled = selection.model === null;

			// Only the rows that changed are made again: files can have hundreds of models
			const names = [...models.keys()].join("\n");
			const rows = $("models");
			if (this.#file !== this.#editor.file.name) { // Another file was opened
				this.#file = this.#editor.file.name;
				$("model-search").value = "";
				this.#shown = null;
			}
			if (this.#shown !== names) {
				this.#shown = names;
				this.#pictures.clear();
				const found = I3D.picker.fillList(rows, [...models.values()], $("model-search").value, ({ name }) => this.#makeRow(name));
				$("no-models-found").hidden = found > 0 || !models.size;
			}
			for (const row of rows.querySelectorAll("button.row")) {
				const shown = models.get(row.name3d);
				const isSelected = row.name3d === selection.model;
				row.setAttribute("aria-selected", isSelected);
				row.tabIndex = isSelected ? 0 : -1;
				const now = [shown, sprites];
				const before = this.#pictures.get(row.name3d);
				if (!isSameModel(before?.[0], shown) || before[1] !== sprites) {
					this.#pictures.set(row.name3d, now);
					row.firstChild.replaceWith(I3D.picker.lazyPicture(() =>
						I3D.render.thumbnail(shown, doc, 40, this.#editor.spriteOf(row.name3d))));
				}
			}
			const selected = rows.querySelector('[aria-selected="true"]');
			if (selected && this.#scrolledTo !== selection.model) {
				this.#scrolledTo = selection.model;
				selected.scrollIntoView({ block: "nearest" });
			}

			$("other-states").hidden = !others.length;
			$("other-states").textContent = others.length === 1 ? "1 other state, kept as it is" : `${others.length} other states, kept as they are`;
			$("other-states").onclick = () => tell("States that aren't part of a model",
				"These are in the file, but the 3D view doesn't use them. They're saved as they are.\n" + others.map(({ name }) => name || "(no name)").join("\n"));
		}

		#makeRow(name) {
			const row = el("button.row", {
				type: "button", role: "option", title: name,
				onclick: () => this.#editor.select({ model: name, number: 1, slot: "front", frame: 0 })
			}, el("canvas.thumbnail"), el("span", {}, name || "(no name)"));
			row.name3d = name;
			return row;
		}
	}

	function isSameModel(a, b) {
		return Boolean(a) && a.parts.length === b.parts.length && a.parts.every((part, i) => {
			const other = b.parts[i];
			const faces = Object.keys(part.faces);
			return part.number === other.number && faces.length === Object.keys(other.faces).length &&
				faces.every(face => part.faces[face] === other.faces[face]);
		});
	}

	I3D.Models = Models;
})(globalThis.I3D ??= {});
