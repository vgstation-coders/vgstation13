// Painting one side of a box, pixel by pixel, with its palette and animation frames.
"use strict";
(function (I3D) {
	const { $, el, iconButton, button, toast, showPixels, cssColor, themeColor } = I3D.dom;
	const { paint, model } = I3D;

	const SLOT_TITLES = { front: "Front", left: "Left", right: "Right", back: "Back", top: "Top" };
	const TOOLS = [
		["pencil", "pencil", "Pencil (B)"], ["eraser", "eraser", "Eraser (E)"], ["fill", "fill", "Fill (F)"],
		["picker", "picker", "Pick a color (I, or hold Alt)"], ["line", "line", "Line (L)"],
		["rectangle", "rectangle", "Rectangle (R). Hold Shift to fill it."], ["select", "select", "Select and move (S)"]
	];

	const toHex = color => "#" + color.slice(0, 3).map(value => value.toString(16).padStart(2, "0")).join("");
	const fromHex = hex => [1, 3, 5].map(i => parseInt(hex.slice(i, i + 2), 16));

	class Painter {
		#editor;
		#canvas = $("side");
		#context = this.#canvas.getContext("2d");
		#zoom = 10;
		#picture = null; // The side as it's shown
		#drag = null;
		#hover = null;
		#area = null; // The selected pixels: {x, y, width, height}
		#floating = null; // Selected pixels that were moved or pasted, and what's under them: {piece, under, side}
		#clipboard = null;
		#paletteOf = null;
		tool = "pencil";
		color = [200, 60, 50, 255];

		constructor(editor) {
			this.#editor = editor;
			for (const slot of model.SLOTS)
				$("slots").append(el("button", { type: "button", role: "tab", id: `slot-${slot}`, onclick: () => editor.select({ slot, frame: 0 }) }, SLOT_TITLES[slot]));
			$("tools").append(...TOOLS.map(([tool, icon, title]) => iconButton(icon, title, () => this.setTool(tool), { id: `tool-${tool}` })),
				el("span.gap"),
				iconButton("flipX", "Mirror left to right (H)", () => this.flip(false)),
				iconButton("flipY", "Mirror top to bottom (V)", () => this.flip(true)),
				iconButton("copy", "Copy this side, or what's selected (Ctrl+C)", () => this.copy()),
				iconButton("paste", "Paste onto this side (Ctrl+V)", () => this.paste()));
			$("color").addEventListener("input", event => this.#setColor([...fromHex(event.target.value), this.color[3]]));
			$("opacity").addEventListener("input", event => this.#setColor([...this.color.slice(0, 3), Math.round(event.target.value * 2.55)]));
			$("share-sides").addEventListener("change", event => this.#shareSides(event.target.checked));

			const canvas = this.#canvas;
			canvas.addEventListener("pointerdown", event => this.#press(event));
			canvas.addEventListener("pointermove", event => this.#move(event));
			canvas.addEventListener("pointerup", event => this.#release(event, true));
			canvas.addEventListener("pointercancel", event => this.#release(event, false));
			canvas.addEventListener("pointerleave", () => { this.#hover = null; editor.refresh(); });
			canvas.addEventListener("contextmenu", event => event.preventDefault());
			new ResizeObserver(() => editor.refresh()).observe($("side-room"));
			this.#setColor(this.color);
		}

		// ---- What's being painted ----

		#read() {
			const { number, slot, frame } = this.#editor.selection;
			return this.#editor.box && I3D.stroke.readSide(this.#editor, number, slot, frame);
		}

		get #face() {
			const { part, selection } = this.#editor;
			return part && model.faceOf(part, selection.slot);
		}

		#write(doc, picture) {
			const { number, slot, frame } = this.#editor.selection;
			return I3D.stroke.writeSide(this.#editor, doc, number, slot, frame, picture.pixels);
		}

		startStroke() {
			const tool = ["eraser", "fill"].includes(this.tool) ? this.tool : "pencil";
			return new I3D.stroke.Stroke(this.#editor, tool, this.color);
		}

		pickColor(number, slot, u, v) {
			const side = I3D.stroke.readSide(this.#editor, number, slot, this.#editor.selection.frame);
			const color = side && paint.get(side, u, v);
			if (color && color[3] > model.FAINT)
				this.#setColor(color);
			if (this.tool === "picker")
				this.setTool("pencil");
		}

		#setColor(color) {
			this.color = color;
			$("color").value = toHex(color);
			$("opacity").value = Math.round(color[3] / 2.55);
			$("opacity-value").textContent = `${$("opacity").value}%`;
			this.#editor.refresh();
		}

		setTool(tool) {
			this.tool = tool;
			if (tool !== "select")
				this.#area = this.#floating = null;
			this.#editor.refresh();
		}

		#shareSides(shared) {
			const { committed, selection } = this.#editor;
			this.#editor.commit(shared ? "mirror the sides" : "split the sides",
				model.setSharedSides(committed, selection.model, selection.number, shared));
		}

		/** Gives this side its own texture, starting as what's there */
		own() {
			const { committed, selection, onBox } = this.#editor;
			this.#editor.commit("paint a side", model.addSide(committed, selection.model, selection.number, selection.slot, {
				sprite: this.#editor.spriteOf(selection.model), box: onBox
			}));
		}

		#disown() {
			const { committed, selection, box, onBox } = this.#editor;
			const doc = model.removeSide(committed, selection.model, selection.number, selection.slot);
			if (doc === committed) {
				toast("This is the box's only side. Delete the box instead.");
				return;
			}
			this.#editor.commit("remove a side", doc, { frame: 0 });
			const now = this.#editor.box;
			if (!onBox && Object.keys(box).some(key => box[key] !== now[key]))
				toast("Nothing else says how large the box is this way, so it's as large as the tile now.", { text: "Undo", run: () => this.#editor.undo() });
		}

		// ---- Edits of the whole side, or of what's selected ----

		flip(vertical) {
			const side = this.#read();
			if (!side)
				return;
			const area = this.#area ?? { x: 0, y: 0, width: side.width, height: side.height };
			const picture = paint.copy(side);
			const piece = paint.flip(paint.cut(picture, area), vertical);
			paint.clear(picture, area);
			paint.paste(picture, piece, area.x, area.y);
			this.#floating = null;
			this.#editor.commit("mirror", this.#write(this.#editor.committed, picture));
		}

		copy() {
			const side = this.#read();
			if (!side)
				return;
			this.#clipboard = paint.cut(side, this.#area ?? { x: 0, y: 0, width: side.width, height: side.height });
			toast(this.#area ? "Copied what's selected." : "Copied this side. Go to another one and paste it.");
		}

		cut() {
			if (this.#area) {
				this.copy();
				this.erase();
			}
		}

		paste() {
			const side = this.#read();
			if (!side)
				return;
			if (!this.#clipboard) {
				toast("Copy a side, or part of one, first.");
				return;
			}
			this.setTool("select");
			this.#area = { x: 0, y: 0, width: this.#clipboard.width, height: this.#clipboard.height };
			this.#floating = { piece: this.#clipboard, under: side };
			this.#place("paste");
		}

		/** Clears what's selected */
		erase() {
			const side = this.#read();
			if (!side || !this.#area)
				return false;
			const picture = this.#floating?.under ?? paint.copy(side);
			if (!this.#floating)
				paint.clear(picture, this.#area);
			this.#floating = null;
			this.#editor.commit("erase", this.#write(this.#editor.committed, picture));
			return true;
		}

		/** Moves what's selected, by whole pixels */
		nudge(dx, dy) {
			if (!this.#area || !this.#lift())
				return false;
			this.#area = { ...this.#area, x: this.#area.x + dx, y: this.#area.y + dy };
			this.#place("move pixels");
			return true;
		}

		selectAll() {
			const side = this.#read();
			if (!side)
				return;
			this.setTool("select");
			this.#area = { x: 0, y: 0, width: side.width, height: side.height };
			this.#floating = null;
		}

		deselect() {
			this.#area = this.#floating = null;
			this.#editor.refresh();
		}

		// Takes what's selected off the side, so that it can be moved without taking what's under it along
		#lift() {
			if (this.#floating)
				return true;
			const side = this.#read();
			if (!side)
				return false;
			const under = paint.copy(side);
			const piece = paint.cut(under, this.#area);
			paint.clear(under, this.#area);
			this.#floating = { piece, under };
			return true;
		}

		#placed() {
			const picture = paint.copy(this.#floating.under);
			paint.paste(picture, this.#floating.piece, this.#area.x, this.#area.y);
			return this.#write(this.#editor.committed, picture);
		}

		#place(label) {
			this.#editor.commit(label, this.#placed());
			this.#floating.doc = this.#editor.committed;
		}

		// ---- The mouse ----

		#pixelOf(event) {
			const bounds = this.#canvas.getBoundingClientRect();
			return { u: Math.floor((event.clientX - bounds.left) / this.#zoom), v: Math.floor((event.clientY - bounds.top) / this.#zoom) };
		}

		#press(event) {
			const side = this.#read();
			if (!side || this.#drag)
				return;
			this.#canvas.setPointerCapture(event.pointerId);
			const { u, v } = this.#pixelOf(event);
			const { number, slot, frame } = this.#editor.selection;
			const tool = event.altKey ? "picker" : event.button === 2 ? "eraser" : this.tool;

			if (tool === "picker") {
				this.pickColor(number, slot, u, v);
			} else if (tool === "select") {
				const area = this.#area;
				const isInside = area && u >= area.x && v >= area.y && u < area.x + area.width && v < area.y + area.height;
				if (isInside && this.#lift())
					this.#drag = { kind: "move", u, v, area };
				else
					this.#drag = { kind: "select", u, v };
				if (!isInside)
					this.#area = this.#floating = null;
			} else if (tool === "line" || tool === "rectangle") {
				this.#drag = { kind: tool, u, v, side };
				this.#drawShape(u, v, event.shiftKey);
			} else {
				const stroke = new I3D.stroke.Stroke(this.#editor, tool, this.color);
				this.#drag = { kind: "stroke", stroke };
				stroke.moveTo({ number, slot, u, v, frame });
			}
			this.#editor.refresh();
		}

		#drawShape(u, v, isFilled) {
			const { kind, side, u: startU, v: startV } = this.#drag;
			const picture = paint.copy(side);
			if (kind === "line")
				paint.line(picture, startU, startV, u, v, this.color);
			else
				paint.rectangle(picture, startU, startV, u, v, this.color, isFilled);
			this.#editor.propose(this.#write(this.#editor.committed, picture));
		}

		#move(event) {
			const { u, v } = this.#pixelOf(event);
			if (this.#hover?.u !== u || this.#hover.v !== v) {
				this.#hover = { u, v };
				this.#editor.refresh();
			}
			const drag = this.#drag;
			const side = this.#picture;
			if (!drag || !side)
				return;
			const { number, slot, frame } = this.#editor.selection;
			switch (drag.kind) {
				case "stroke":
					drag.stroke.moveTo({ number, slot, u, v, frame });
					break;
				case "line":
				case "rectangle":
					this.#drawShape(u, v, event.shiftKey);
					break;
				case "select": {
					const clamp = (value, size) => Math.min(Math.max(value, 0), size - 1);
					const [x0, x1] = [clamp(Math.min(drag.u, u), side.width), clamp(Math.max(drag.u, u), side.width)];
					const [y0, y1] = [clamp(Math.min(drag.v, v), side.height), clamp(Math.max(drag.v, v), side.height)];
					if (u !== drag.u || v !== drag.v || this.#area)
						this.#area = { x: x0, y: y0, width: x1 - x0 + 1, height: y1 - y0 + 1 };
					this.#editor.refresh();
					break;
				}
				case "move":
					this.#area = { ...drag.area, x: drag.area.x + u - drag.u, y: drag.area.y + v - drag.v };
					this.#editor.propose(this.#placed());
			}
		}

		#release(event, isDone) {
			const drag = this.#drag;
			this.#drag = null;
			if (!drag)
				return;
			if (drag.kind === "stroke")
				this.#editor.settle(isDone && drag.stroke.hasPainted ? "painting" : null);
			else if (drag.kind === "line" || drag.kind === "rectangle")
				this.#editor.settle(isDone ? drag.kind : null);
			else if (drag.kind === "move") {
				const hasMoved = this.#area.x !== drag.area.x || this.#area.y !== drag.area.y;
				this.#editor.settle(isDone && hasMoved ? "move pixels" : null);
				this.#floating.doc = this.#editor.committed;
			}
		}

		// ---- Frames ----

		#editFrames(label, edit, frame) {
			const { committed, selection, onBox } = this.#editor;
			this.#editor.commit(label, model.editFrames(committed, selection.model, selection.number, selection.slot, edit, onBox), { frame });
		}

		addFrame() {
			const { frame } = this.#editor.selection;
			this.#editFrames("add a frame", frames => [...frames.slice(0, frame + 1), frames[frame], ...frames.slice(frame + 1)], frame + 1);
		}

		#deleteFrame() {
			const { frame } = this.#editor.selection;
			this.#editFrames("delete a frame", frames => frames.filter((_, i) => i !== frame), Math.max(frame - 1, 0));
		}

		#moveFrame(by) {
			const { frame } = this.#editor.selection;
			this.#editFrames("move a frame", frames => {
				const moved = frames.slice();
				moved.splice(frame + by, 0, ...moved.splice(frame, 1));
				return moved;
			}, frame + by);
		}

		#setDelay(index, value) {
			const delay = Number(value);
			if (Number.isFinite(delay) && delay > 0)
				this.#editFrames("change a frame's time", frames => frames.map((frame, i) => i === index ? { ...frame, delay } : frame), index);
			else
				this.#editor.refresh();
		}

		// ---- Showing it ----

		render() {
			const { doc, part, selection } = this.#editor;
			const side = this.#picture = doc ? this.#read() : null;
			$("painter").classList.toggle("is-empty", !side);
			if (!side) {
				this.#area = this.#floating = null;
				return;
			}

			// What's selected belongs to one side of one box
			const key = `${selection.model} ${selection.number} ${selection.slot} ${selection.frame}`;
			if (this.#area && this.#area.key !== key) {
				if (this.#area.key)
					this.#area = this.#floating = null;
				else
					this.#area.key = key;
			}
			if (this.#floating?.doc && this.#floating.doc !== this.#editor.committed)
				this.#floating = null; // Undone, or painted over

			for (const slot of model.SLOTS) {
				const tab = $(`slot-${slot}`);
				const isOwn = part && model.faceOf(part, slot);
				tab.setAttribute("aria-selected", slot === selection.slot);
				tab.classList.toggle("is-automatic", !isOwn);
				tab.title = isOwn ? "" : this.#editor.basePart ? "This overlay has nothing here" : "Filled in by the game";
			}
			for (const [tool] of TOOLS)
				$(`tool-${tool}`).setAttribute("aria-pressed", this.tool === tool);

			this.#showSide(side);
			this.#showNote(side);
			this.#showPalette();
			this.#showFrames();
		}

		#showSide(side) {
			const room = $("side-room");
			const zoom = this.#zoom = Math.min(Math.max(Math.floor(Math.min((room.clientWidth - 24) / side.width, (room.clientHeight - 24) / side.height)), 3), 24);
			const canvas = this.#canvas, context = this.#context;
			const ratio = devicePixelRatio || 1;
			const width = side.width * zoom + 1, height = side.height * zoom + 1;
			canvas.width = Math.round(width * ratio);
			canvas.height = Math.round(height * ratio);
			canvas.style.width = `${width}px`;
			canvas.style.height = `${height}px`;
			context.setTransform(ratio, 0, 0, ratio, 0, 0);

			context.fillStyle = themeColor("--check-a");
			context.fillRect(0, 0, width, height);
			context.fillStyle = themeColor("--check-b");
			const half = zoom / 2;
			for (let y = 0; y < side.height * 2; y++) {
				for (let x = y % 2; x < side.width * 2; x += 2)
					context.fillRect(x * half, y * half, half, half);
			}

			const { basePart, doc, selection } = this.#editor;
			if (basePart) { // What the overlay is drawn on, faintly
				const under = model.readSide(basePart, selection.slot, doc.width, doc.height);
				this.#drawPixels(context, under, zoom, 0.4);
			}
			this.#drawPixels(context, side, zoom, 1);

			if (zoom >= 5) {
				context.fillStyle = themeColor("--grid");
				for (let x = 0; x <= side.width; x++)
					context.fillRect(x * zoom, 0, 1, height);
				for (let y = 0; y <= side.height; y++)
					context.fillRect(0, y * zoom, width, 1);
			}

			if (this.#area) {
				const { x, y, width: across, height: down } = this.#area;
				context.lineWidth = 1.5;
				for (const [color, offset] of [["#000", 0], ["#fff", 4]]) {
					context.strokeStyle = color;
					context.setLineDash([4, 4]);
					context.lineDashOffset = offset;
					context.strokeRect(x * zoom + 0.5, y * zoom + 0.5, across * zoom, down * zoom);
				}
				context.setLineDash([]);
			} else if (this.#hover && !this.#drag) {
				const { u, v } = this.#hover;
				context.strokeStyle = themeColor("--ink");
				context.lineWidth = 1.5;
				context.strokeRect(u * zoom + 0.5, v * zoom + 0.5, zoom, zoom);
			}
			canvas.style.cursor = this.tool === "select" && this.#area ? "move" : "crosshair";
		}

		#drawPixels(context, side, zoom, opacity) {
			context.globalAlpha = opacity;
			for (let v = 0; v < side.height; v++) {
				for (let u = 0; u < side.width; u++) {
					const color = paint.get(side, u, v);
					if (color[3] <= model.FAINT) // Only marks the box's corners
						continue;
					context.fillStyle = cssColor(color);
					context.fillRect(u * zoom, v * zoom, zoom, zoom);
				}
			}
			context.globalAlpha = 1;
		}

		#showNote(side) {
			const { part, basePart, selection } = this.#editor;
			const { slot } = selection;
			const isOwn = Boolean(this.#face);
			const note = $("side-note");
			const isSide = slot === "left" || slot === "right";
			note.replaceChildren(el("span", {}, `${side.width} by ${side.height} pixels.`));
			if (!isOwn) {
				note.append(el("span", {}, basePart ? " The overlay has nothing here. Draw to add something." : " Filled in by the game. Draw to make it your own."));
				if (!basePart)
					note.append(button("Make it my own", () => this.own()));
			} else {
				note.append(button(basePart ? "Remove" : "Let the game fill it in", () => this.#disown(), {
					title: basePart ? "Take this side off the overlay" : "Remove this side's art, and have the game fill it in from the others"
				}));
			}
			$("share-sides-field").hidden = !isSide || !part || !(part.faces.side || part.faces.left || part.faces.right);
			$("share-sides").checked = Boolean(part) && model.sharesSides(part);
		}

		#showPalette() {
			const { model: shown, selection, sprites, isDirty } = this.#editor;
			if (this.#drag)
				return;
			const key = [selection.model, shown, sprites, isDirty];
			if (this.#paletteOf?.every((value, i) => value === key[i]))
				return;
			this.#paletteOf = key;
			const images = shown.parts.flatMap(({ faces }) => Object.values(faces).map(state => state.images[0]));
			const sprite = this.#editor.spriteOf(selection.model);
			if (sprite)
				images.push(sprite);
			$("palette").replaceChildren(...paint.palette(images, 48).map(color => {
				const hex = toHex(color);
				const swatch = el("button.swatch", { type: "button", title: hex, "aria-label": hex, onclick: () => this.#setColor([...color, 255]) });
				swatch.style.background = hex;
				return swatch;
			}));
		}

		#showFrames() {
			const { part, selection, doc } = this.#editor;
			const strip = $("frames");
			const state = this.#face && part.faces[this.#face];
			strip.hidden = !state;
			if (!state || strip.contains(document.activeElement) && document.activeElement.tagName === "INPUT")
				return;

			const isAnimated = state.frames > 1;
			const items = [];
			for (let i = 0; isAnimated && i < state.frames; i++) {
				const picture = I3D.stroke.readSide(this.#editor, selection.number, selection.slot, i);
				const canvas = showPixels(el("canvas"), picture.pixels, picture.width, picture.height);
				const isSelected = i === selection.frame;
				items.push(el(isSelected ? "div.frame.is-selected" : "div.frame", {},
					el("button", {
						type: "button", title: `Frame ${i + 1}`, "aria-pressed": isSelected,
						onclick: () => { I3D.app.preview.pause(); this.#editor.select({ frame: i }); }
					}, canvas),
					el("input", {
						type: "number", min: 0.1, step: 0.5, value: state.delay?.[i] ?? 1, title: "How long it shows, in tenths of a second",
						"aria-label": `Time of frame ${i + 1}, in tenths of a second`, onchange: event => this.#setDelay(i, event.target.value)
					})));
			}
			const { frame } = selection;
			strip.replaceChildren(
				el("div.frame-list", {}, ...items),
				el("div.frame-tools", {},
					button(isAnimated ? "Add frame" : "Animate this side", () => { I3D.app.preview.pause(); this.addFrame(); }, { title: "Add a copy of this frame after it" }),
					isAnimated && iconButton("left", "Move the frame earlier", () => this.#moveFrame(-1), { disabled: frame === 0 }),
					isAnimated && iconButton("right", "Move the frame later", () => this.#moveFrame(1), { disabled: frame === state.frames - 1 }),
					isAnimated && iconButton("trash", "Delete the frame", () => this.#deleteFrame())));
		}
	}

	I3D.Painter = Painter;
	I3D.SLOT_TITLES = SLOT_TITLES;
})(globalThis.I3D ??= {});
