// Finds likely mistakes in a document's models.
"use strict";
(function (I3D) {
	const SLOT_NAMES = { front: "front", back: "back", left: "left side", right: "right side", side: "sides", top: "top" };
	const FAR = 2; // Faces within this many pixels of each other are close enough
	const MAX_PROBLEMS = 50;

	const overlaps = (a, b) => a.x0 < b.x1 && b.x0 < a.x1 && a.y0 < b.y1 && b.y0 < a.y1 && a.z0 < b.z1 && b.z0 < a.z1;

	// The opaque pixels of every frame of a state, together
	function allFrames(state, width, height) {
		const all = { left: Infinity, top: Infinity, right: -Infinity, bottom: -Infinity };
		for (let i = 0; i < state.images.length; i += state.dirs) {
			const bounds = I3D.model.opaqueBounds(state.images[i], width, height);
			if (!bounds)
				continue;
			all.left = Math.min(all.left, bounds.left);
			all.top = Math.min(all.top, bounds.top);
			all.right = Math.max(all.right, bounds.right);
			all.bottom = Math.max(all.bottom, bounds.bottom);
		}
		return all.left === Infinity ? null : all;
	}

	// Overlays have the numbers of the boxes they're drawn on, and only the faces they need
	function looksLikeOverlay({ parts }) {
		return parts.length > 0 && (parts[0].number !== 1 || parts.every(({ faces }) => !faces.top || !faces.front));
	}

	/**
	 * @typedef {object} Problem
	 * @property {string} text
	 * @property {number} [number] The box it's about
	 * @property {string} [slot] The side it's about
	 */

	/**
	 * What's probably wrong with a model
	 * @param {I3D.Doc} doc
	 * @param {I3D.Model} model
	 * @param {object} [options]
	 * @param {I3D.Doc} [options.sprites] The 2D icon file, to check the model's name against
	 * @param {I3D.Model} [options.base] The model that this one is an overlay of, if it is. It's laid on that one's boxes.
	 * @returns {Problem[]}
	 */
	function checkModel(doc, model, { sprites = null, base = null } = {}) {
		const { width, height } = doc;
		const problems = [];
		const several = model.parts.length > 1;
		const called = number => several ? `Box ${number}` : "The box";

		if (sprites && !sprites.states.some(state => state.name === model.name)) {
			problems.push({ text: model.name === "" ? "The 2D icon has no state without a name, so the game never shows this model."
				: `The 2D icon has no state called "${model.name}", so the game never shows this model.` });
		}

		if (!base && looksLikeOverlay(model)) {
			problems.push({ text: "This looks like an overlay: a screen or panel drawn on another model. Pick that model under Model, then " +
				"Drawn on, to see it there and check it." });
			return problems;
		}

		for (const part of model.parts) {
			const { number, faces, box } = part;
			const isPainted = base?.parts.some(other => other.number === number);
			const report = (text, slot) => problems.push({ text, number, slot });

			if (!isPainted) {
				if (!faces.front)
					report(`${called(number)} has no front${number === 1 ? ", so the whole 2D icon is drawn there" : ""}.`, "front");
				if (!faces.top) {
					report(`${called(number)} has no top, so its front is carried back over it.` +
						(faces.side || faces.right || faces.left ? "" : " It's as deep as a whole tile."), "top");
				}

				const front = faces.front && allFrames(faces.front, width, height);
				if (front && faces.top && (front.left < box.x0 || front.right > box.x1)) {
					report(`${called(number)} is narrower than its front, because its top is. Some of the front is cut off: ` +
						"make the box wider to show it.", "front");
				}
				if (box.y1 > width && (faces.side || faces.right || faces.left))
					report(`${called(number)} goes further back than its sides have room for.`, "right");
			}

			for (const [face, state] of Object.entries(faces)) {
				const slot = face === "side" ? "right" : face;
				const first = I3D.model.opaqueBounds(state.images[0], width, height);
				const all = allFrames(state, width, height);
				if (all && !isPainted && (!first || first.left > all.left + FAR || first.right < all.right - FAR ||
					first.top > all.top + FAR || first.bottom < all.bottom - FAR)) {
					report(`${called(number)}: the first frame of the ${SLOT_NAMES[face]} shows less than the others, and the game measures ` +
						"the box from it.", slot);
				}
			}
		}

		for (let i = 0; !base && i < model.parts.length && problems.length < MAX_PROBLEMS; i++) {
			const part = model.parts[i];
			for (const other of model.parts.slice(i + 1)) {
				if (overlaps(part.box, other.box))
					problems.push({ text: `Boxes ${part.number} and ${other.number} overlap, so one can show through the other.`, number: other.number });
			}
		}
		return problems.slice(0, MAX_PROBLEMS);
	}

	I3D.checks = { checkModel, overlaps };
})(globalThis.I3D ??= {});
