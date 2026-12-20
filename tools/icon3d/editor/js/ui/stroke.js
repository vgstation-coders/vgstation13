// Drawing with the pencil, eraser or fill, on the side's pixels or on the model itself.
"use strict";
(function (I3D) {
	const { paint, model } = I3D;

	/**
	 * A side of a box as it can be painted: what the game shows there, or for an overlay only its own pixels
	 * @returns {{width: number, height: number, pixels: Uint8Array}}
	 */
	function readSide(editor, number, slot, frame) {
		const { doc } = editor;
		const part = editor.model?.parts.find(part => part.number === number) ?? null;
		const under = editor.base?.parts.find(part => part.number === number);
		if (!part && !under)
			return null;
		const shown = { number, faces: part?.faces ?? {}, box: under?.box ?? part.box };
		if (under && !model.faceOf(shown, slot))
			shown.faces = {};
		return model.readSide(shown, slot, doc.width, doc.height, {
			frame: () => frame, sprite: under ? null : editor.spriteOf(editor.selection.model)
		});
	}

	/** Gives a side its own texture if it doesn't have one, and puts pixels on it */
	function writeSide(editor, doc, number, slot, frame, pixels) {
		const name = editor.selection.model;
		const box = editor.base?.parts.find(part => part.number === number)?.box ?? null;
		const sprite = editor.spriteOf(name);
		const ready = model.addSide(doc, name, number, slot, { sprite, box });
		return model.writeSide(ready, name, number, slot, frame, pixels, box);
	}

	/** One press of the pencil, eraser or fill, until it's let go */
	class Stroke {
		#editor;
		#tool;
		#color;
		#doc;
		#last = null;
		#picture = null;
		hasPainted = false;

		constructor(editor, tool, color) {
			this.#editor = editor;
			this.#tool = tool;
			this.#color = tool === "eraser" ? [0, 0, 0, 0] : color;
			this.#doc = editor.doc;
		}

		/** Carries on to a pixel of a side */
		moveTo({ number, slot, u, v, frame }) {
			const isSameSide = this.#last?.number === number && this.#last.slot === slot;
			if (isSameSide && this.#last.u === u && this.#last.v === v)
				return;
			if (!isSameSide || !this.#picture) {
				const side = readSide(this.#editor, number, slot, frame);
				if (!side)
					return;
				this.#picture = paint.copy(side);
			}

			if (this.#tool === "fill") {
				if (this.#last)
					return;
				paint.fill(this.#picture, u, v, this.#color);
			} else {
				const from = isSameSide ? this.#last : { u, v };
				paint.line(this.#picture, from.u, from.v, u, v, this.#color);
			}
			this.#last = { number, slot, u, v };
			this.hasPainted = true;
			this.#doc = writeSide(this.#editor, this.#doc, number, slot, frame, this.#picture.pixels);
			this.#editor.propose(this.#doc);
		}
	}

	I3D.stroke = { Stroke, readSide, writeSide };
})(globalThis.I3D ??= {});
