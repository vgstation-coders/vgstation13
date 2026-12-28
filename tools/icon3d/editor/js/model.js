// Finds the 3D models in a document, and edits them.
//
// A model is boxes, and a box isn't stored anywhere: OpenDream measures it from the opaque pixels of its faces, in
// Icon3DResource.cs. measure() follows that to the letter. Every edit here ends with the faces measuring what the box
// should be, with nearly transparent corner pixels where its art alone wouldn't.
//
// A box's coordinates are in pixels from the front-left corner of the model's tile: x to the right, y to the back, z up.
"use strict";
(function (I3D) {
	const FACES = ["front", "back", "left", "right", "side", "top"];

	// States that go after a model's name like a face, but say something about all of it
	const MARKS = ["rest", "fixed", "door"];

	// The sides of a box, as a person sees them. "side" is a texture for two of them.
	const SLOTS = ["front", "left", "right", "back", "top"];

	// Pixels with this alpha or less only mark a box's corners: nobody sees them
	const FAINT = 10;

	/**
	 * @typedef {{x0: number, x1: number, y0: number, y1: number, z0: number, z1: number}} Box
	 * @typedef {{number: number, faces: Object<string, I3D.State>, box: Box}} Part A box and its faces' states
	 * @typedef {{name: string, parts: Part[], rest: I3D.State?, fixed: I3D.State?, door: I3D.State?}} Model
	 */

	// ---- Reading ----

	const parsedNames = new Map();

	// What a state's name says it is, as Icon3DResource.Load() reads it
	function parseName(name) {
		let parsed = parsedNames.get(name);
		if (parsed === undefined) {
			const split = name.lastIndexOf(" ");
			const model = split === -1 ? "" : name.slice(0, split);
			const [, word, digits] = /^(.*?)([0-9]*)$/s.exec(name.slice(split + 1));
			const kind = word.toLowerCase();
			const number = digits === "" ? 1 : Number(digits);
			if (digits === "" && MARKS.includes(kind))
				parsed = { model, kind };
			else if (FACES.includes(kind) && number <= 0x7FFFFFFF)
				parsed = { model, kind: "face", face: kind, number };
			else
				parsed = null;
			parsedNames.set(name, parsed);
		}
		return parsed;
	}

	function stateName(model, face, number = 1) {
		return (model === "" ? "" : model + " ") + face + (number === 1 ? "" : number);
	}

	const indexes = new WeakMap();

	/**
	 * The models in a document, and the states that aren't part of one
	 * @returns {{models: Map<string, Model>, others: I3D.State[]}}
	 */
	function index(doc) {
		let found = indexes.get(doc);
		if (found)
			return found;

		const drafts = new Map(), others = [], seen = new Set();
		for (const state of doc.states) {
			const parsed = seen.has(state.name) ? null : parseName(state.name); // The first of a name is the one that counts
			seen.add(state.name);
			if (!parsed) {
				others.push(state);
				continue;
			}

			let draft = drafts.get(parsed.model);
			if (!draft)
				drafts.set(parsed.model, draft = { boxes: new Map(), rest: null, fixed: null, door: null });
			if (parsed.kind !== "face") {
				draft[parsed.kind] = state;
				continue;
			}
			if (!draft.boxes.has(parsed.number))
				draft.boxes.set(parsed.number, {});
			draft.boxes.get(parsed.number)[parsed.face] = state;
		}

		const models = new Map();
		for (const [name, { boxes, ...marks }] of drafts) {
			const parts = [...boxes].sort((a, b) => a[0] - b[0])
				.map(([number, faces]) => ({ number, faces, box: measureFaces(faces, doc.width, doc.height) }));
			models.set(name, { name, parts, ...marks });
		}
		indexes.set(doc, found = { models, others });
		return found;
	}

	const getModel = (doc, name) => index(doc).models.get(name) ?? null;
	const getPart = (doc, name, number) => getModel(doc, name)?.parts.find(part => part.number === number) ?? null;

	const boundsCache = new WeakMap();

	// The pixels of an icon that aren't fully transparent, from its top-left; null if there are none
	function opaqueBounds(pixels, width, height) {
		let bounds = boundsCache.get(pixels);
		if (bounds !== undefined)
			return bounds;

		let left = width, top = height, right = 0, bottom = 0;
		for (let y = 0, i = 3; y < height; y++) {
			for (let x = 0; x < width; x++, i += 4) {
				if (pixels[i] === 0)
					continue;
				left = Math.min(left, x);
				right = Math.max(right, x + 1);
				top = Math.min(top, y);
				bottom = y + 1;
			}
		}
		bounds = right === 0 ? null : { left, top, right, bottom };
		boundsCache.set(pixels, bounds);
		return bounds;
	}

	/**
	 * Works out a box from the opaque pixels of its faces, as Icon3DResource.Part.Measure()
	 * @param {Object<string, {left: number, top: number, right: number, bottom: number}?>} bounds By face
	 * @returns {Box}
	 */
	function measure(bounds, width, height) {
		const { front, left, back, top } = bounds;
		const right = "right" in bounds ? bounds.right : bounds.side;
		let x0 = 0, x1 = width, y0 = 0, y1 = Math.min(width, height);
		if (top) {
			[x0, x1, y0, y1] = [top.left, top.right, height - top.bottom, height - top.top];
		} else {
			if (front)
				[x0, x1] = [front.left, front.right];
			if (right)
				[y0, y1] = [right.left, right.right];
			else if (left)
				[y0, y1] = [width - left.right, width - left.left];
		}
		const upright = front ?? right ?? left ?? back;
		return upright
			? { x0, x1, y0, y1, z0: height - upright.bottom, z1: height - upright.top }
			: { x0, x1, y0, y1, z0: 0, z1: height };
	}

	function measureFaces(faces, width, height) {
		const bounds = {};
		for (const face in faces)
			bounds[face] = opaqueBounds(faces[face].images[0], width, height);
		return measure(bounds, width, height);
	}

	/**
	 * Where what's on a model rests: how high up each of its levels is, lowest first, and from where to where along its front
	 */
	function readRest(state, width, height) {
		const bounds = state && opaqueBounds(state.images[0], width, height);
		if (!bounds)
			return null;
		const isOpaque = row => {
			for (let x = 0; x < width; x++) {
				if (state.images[0][(row * width + x) * 4 + 3])
					return true;
			}
			return false;
		};
		const levels = [];
		for (let row = bounds.bottom - 1; row >= bounds.top; row--) {
			if (isOpaque(row) && (row + 1 === bounds.bottom || !isOpaque(row + 1)))
				levels.push(height - row - 1);
		}
		return { levels, left: bounds.left, right: bounds.right };
	}

	// ---- The pixels on each side of a box ----

	/**
	 * Where the pixels of a side of a box are in a texture. Columns and rows count from the side's top-left, seen from outside.
	 * @returns {{width: number, height: number, column: (u: number) => number, row: (v: number) => number}}
	 */
	function mapFace(face, slot, box, width, height) {
		const { x0, x1, y0, y1, z0, z1 } = box;
		const upright = { height: z1 - z0, row: v => height - z1 + v };
		switch (face) {
			case "front": return { width: x1 - x0, column: u => x0 + u, ...upright };
			case "back": return { width: x1 - x0, column: u => width - x1 + u, ...upright };
			case "left": return { width: y1 - y0, column: u => width - y1 + u, ...upright };
			case "top": return { width: x1 - x0, height: y1 - y0, column: u => x0 + u, row: v => height - y1 + v };
			default: return slot === "left" // The right side, mirrored
				? { width: y1 - y0, column: u => y1 - 1 - u, ...upright }
				: { width: y1 - y0, column: u => y0 + u, ...upright };
		}
	}

	// The face that gives a side its texture, or null if it's filled in from the others
	function faceOf(part, slot) {
		if (part.faces[slot])
			return slot;
		return (slot === "left" || slot === "right") && part.faces.side ? "side" : null;
	}

	/** The frame of an animation to show at a time in tenths of a second, as Icon3DResource.Face.GetFrame() */
	function frameAt(state, time) {
		if (state.frames === 1)
			return 0;
		const delays = state.delay ?? [];
		const delayOf = frame => delays[frame] ?? 1;
		let length = 0;
		for (let i = 0; i < state.frames; i++)
			length += delayOf(i);
		if (length <= 0)
			return 0;
		let into = time % length;
		for (let i = 0; i < state.frames; i++) {
			if (into < delayOf(i))
				return i;
			into -= delayOf(i);
		}
		return state.frames - 1;
	}

	const frameImage = (state, frame) => state.images[Math.min(frame, state.frames - 1) * state.dirs];

	/**
	 * A side of a box as the game draws it, filled in if it has no texture
	 * @param {Part} part
	 * @param {string} slot
	 * @param {object} options
	 * @param {(state: I3D.State) => number} [options.frame] The frame to show of each state
	 * @param {Uint8Array} [options.sprite] The 2D icon, which stands in for the first box's missing front
	 * @returns {{width: number, height: number, pixels: Uint8Array}}
	 */
	function readSide(part, slot, width, height, { frame = () => 0, sprite = null } = {}) {
		const { box, faces } = part;
		const own = faceOf(part, slot);
		const size = mapFace(own ?? (slot === "left" || slot === "right" ? "side" : slot), slot, box, width, height);
		const out = { width: size.width, height: size.height, pixels: new Uint8Array(size.width * size.height * 4) };
		let source, column = size.column, row = size.row;

		if (own) {
			source = frameImage(faces[own], frame(faces[own]));
		} else if (slot === "back" && faces.side) { // The right side, stretched
			source = frameImage(faces.side, frame(faces.side));
			column = u => box.y0 + Math.floor((u + 0.5) / size.width * (box.y1 - box.y0));
		} else {
			source = faces.front ? frameImage(faces.front, frame(faces.front)) : part.number === 1 ? sprite : null;
			if (slot === "right")
				column = () => box.x1 - 1;
			else if (slot === "left" || slot === "back")
				column = () => box.x0;
			else if (slot === "top")
				row = () => Math.min(Math.max(height - box.z1, 0), height - 1);
		}

		if (source) {
			for (let v = 0, at = 0; v < size.height; v++) {
				for (let u = 0; u < size.width; u++, at += 4) {
					const x = column(u), y = row(v);
					if (x < 0 || x >= width || y < 0 || y >= height)
						continue;
					const from = (y * width + x) * 4;
					for (let i = 0; i < 4; i++)
						out.pixels[at + i] = source[from + i];
				}
			}
		}
		return out;
	}

	// ---- Editing ----

	const copyState = (state, changes) => ({ ...state, ...changes });
	const blank = doc => new Uint8Array(doc.width * doc.height * 4);

	function newState(name, images, delay = null) {
		return { name, dirs: 1, frames: images.length, delay, extra: [], images };
	}

	// A document with some states replaced, and others added after the last one of their model
	function change(doc, replaced, added = []) {
		const states = [];
		for (const state of doc.states) {
			const now = replaced.has(state) ? replaced.get(state) : state;
			if (now)
				states.push(now);
		}
		for (const state of added) {
			const model = parseName(state.name)?.model;
			let after = states.length - 1;
			while (after >= 0 && parseName(states[after].name)?.model !== model)
				after--;
			states.splice(after === -1 ? states.length : after + 1, 0, state);
		}
		return { ...doc, states };
	}

	// A copy of a state's first direction (the only one the 3D view uses) with its images changed
	function mapImages(state, edit) {
		return copyState(state, { images: state.images.map((image, i) => i % state.dirs ? image : edit(image, i / state.dirs)) });
	}

	/**
	 * Makes a box's faces measure what they should, with nearly transparent pixels in the corners that need them.
	 * A box without faces to measure something from gets one, filled in as the game does.
	 * @param {Box} wanted
	 * @param {Uint8Array} [sprite] The 2D icon, for a missing front
	 */
	function keepBox(doc, model, number, wanted, sprite = null) {
		const { width, height } = doc;
		const same = box => Object.keys(wanted).every(key => box[key] === wanted[key]);
		let part = getPart(doc, model, number);
		if (!part || same(part.box))
			return doc;

		const { x0, x1, y0, y1, z0, z1 } = part.box;
		const { faces } = part;
		const add = face => {
			const { pixels } = readSide({ ...part, box: wanted }, face, width, height, { sprite });
			doc = writeSide(change(doc, new Map(), [newState(stateName(model, face, number), [blank(doc)])]),
				model, number, face, 0, pixels, wanted);
			part = getPart(doc, model, number);
		};
		const wide = faces.top || faces.front, deep = faces.top || faces.side || faces.right || faces.left;
		if ((!wide && (x0 !== wanted.x0 || x1 !== wanted.x1)) || (!deep && (y0 !== wanted.y0 || y1 !== wanted.y1)))
			add("top");
		if (!faces.front && !faces.right && !faces.side && !faces.left && !faces.back && (z0 !== wanted.z0 || z1 !== wanted.z1))
			add("front");

		const now = part.faces;
		const right = now.right ? "right" : "side";
		const replaced = new Map();
		const hold = (face, horizontal, vertical) => {
			const { width: across, height: down, column, row } = mapFace(face, "right", wanted, width, height);
			const rect = { left: column(0), right: column(across - 1) + 1, top: row(0), bottom: row(down - 1) + 1 };
			const state = now[face];
			const image = state.images[0].slice();
			for (let y = 0, i = 3; y < height; y++) {
				for (let x = 0; x < width; x++, i += 4) {
					if ((horizontal && (x < rect.left || x >= rect.right)) || (vertical && (y < rect.top || y >= rect.bottom)))
						image[i] = 0;
				}
			}
			const bounds = opaqueBounds(image, width, height);
			const isHeld = bounds && (!horizontal || (bounds.left === rect.left && bounds.right === rect.right)) &&
				(!vertical || (bounds.top === rect.top && bounds.bottom === rect.bottom));
			const held = image.slice();
			if (!isHeld) {
				for (const [x, y] of [[rect.left, rect.top], [rect.right - 1, rect.bottom - 1]]) {
					const at = (y * width + x) * 4 + 3;
					held[at] ||= 1;
				}
			}
			replaced.set(state, copyState(state, { images: [held, ...state.images.slice(1)] }));
		};

		const upright = now.front ? "front" : now[right] ? right : now.left ? "left" : now.back ? "back" : null;
		const across = now.top ? "top" : now.front ? "front" : null;
		const depth = now.top ? "top" : now[right] ? right : now.left ? "left" : null;
		const jobs = new Map();
		const job = (face, axis) => face && jobs.set(face, { ...jobs.get(face), [axis]: true });
		job(across, "horizontal");
		job(depth, depth === "top" ? "vertical" : "horizontal");
		job(upright, "vertical");
		for (const [face, { horizontal, vertical }] of jobs)
			hold(face, horizontal, vertical);
		return change(doc, replaced);
	}

	/**
	 * Puts pixels on a side of a box that has its own texture. The box stays as it is.
	 * @param {Uint8Array} pixels As wide and high as the side
	 * @param {Box} [box] The box they're on, if it isn't the one its faces measure: that of the model this is an overlay of
	 */
	function writeSide(doc, model, number, slot, frame, pixels, box = null) {
		const part = getPart(doc, model, number);
		const face = faceOf(part, slot);
		const size = mapFace(face, slot, box ?? part.box, doc.width, doc.height);
		const state = part.faces[face];
		const edited = mapImages(state, (image, i) => {
			if (i !== frame)
				return image;
			const copy = image.slice();
			for (let v = 0, from = 0; v < size.height; v++) {
				for (let u = 0; u < size.width; u++, from += 4) {
					const x = size.column(u), y = size.row(v);
					if (x >= 0 && x < doc.width && y >= 0 && y < doc.height)
						copy.set(pixels.subarray(from, from + 4), (y * doc.width + x) * 4);
				}
			}
			return copy;
		});
		const written = change(doc, new Map([[state, edited]]));
		return box ? written : keepBox(written, model, number, part.box);
	}

	/**
	 * Gives a side of a box its own texture, which starts as what the game fills it in with
	 * @param {Box} [box] As in writeSide(). An overlay's new texture starts empty.
	 */
	function addSide(doc, model, number, slot, { sprite = null, box = null } = {}) {
		const part = getPart(doc, model, number);
		if (part && faceOf(part, slot))
			return doc;
		const face = (slot === "left" || slot === "right") && !part?.faces.left && !part?.faces.right ? "side" : slot;
		const added = change(doc, new Map(), [newState(stateName(model, face, number), [blank(doc)])]);
		if (box || !part)
			return added;
		const { pixels } = readSide(part, slot, doc.width, doc.height, { sprite });
		return keepBox(writeSide(added, model, number, slot, 0, pixels, part.box), model, number, part.box);
	}

	/** Takes a side's texture away, so that the game fills it in. The box keeps its size, if another face can give it. */
	function removeSide(doc, model, number, slot) {
		const part = getPart(doc, model, number);
		const face = faceOf(part, slot);
		if (!face || Object.keys(part.faces).length === 1)
			return doc;
		const removed = change(doc, new Map([[part.faces[face], null]]));
		const now = getPart(removed, model, number);
		const { x0, x1, y0, y1, z0, z1 } = now.box;
		const { faces } = now;
		// Only what's left can be made to measure it
		return keepBox(removed, model, number, {
			...(faces.top || faces.front ? { x0: part.box.x0, x1: part.box.x1 } : { x0, x1 }),
			...(faces.top || faces.side || faces.right || faces.left ? { y0: part.box.y0, y1: part.box.y1 } : { y0, y1 }),
			...(Object.keys(faces).some(other => other !== "top") ? { z0: part.box.z0, z1: part.box.z1 } : { z0, z1 })
		});
	}

	/** Whether a box's left side is its right side mirrored */
	const sharesSides = part => Boolean(part.faces.side) && !part.faces.left && !part.faces.right;

	function mirrorImage(pixels, width, height) {
		const out = new Uint8Array(pixels.length);
		for (let y = 0; y < height; y++) {
			for (let x = 0; x < width; x++) {
				const from = (y * width + x) * 4;
				out.set(pixels.subarray(from, from + 4), (y * width + width - 1 - x) * 4);
			}
		}
		return out;
	}

	/** Has both sides of a box share one texture, or gives each its own */
	function setSharedSides(doc, model, number, shared) {
		const part = getPart(doc, model, number);
		const { side, left, right } = part.faces;
		const rename = (state, face) => copyState(state, { name: stateName(model, face, number) });
		if (sharesSides(part) === shared || !(side || left || right))
			return doc;

		const mirrored = state => mapImages(state, image => mirrorImage(image, doc.width, doc.height));
		const replaced = new Map(), added = [];
		if (shared) {
			const kept = right ?? side;
			if (kept) {
				replaced.set(kept, rename(kept, "side"));
				if (side && side !== kept)
					replaced.set(side, null);
				if (left)
					replaced.set(left, null);
			} else {
				replaced.set(left, rename(mirrored(left), "side"));
			}
		} else {
			replaced.set(side, rename(side, "right"));
			added.push(rename(mirrored(side), "left"));
		}
		return keepBox(change(doc, replaced, added), model, number, part.box);
	}

	// ---- Boxes ----

	/** A box kept within what the textures have room for, and at least a pixel each way */
	function clampBox(box, width, height, keepSize = false) {
		const clamp = (low, high, limit) => {
			low = Math.round(low);
			high = Math.round(high);
			if (keepSize) {
				const size = Math.min(high - low, limit);
				low = Math.min(Math.max(low, 0), limit - size);
				return [low, low + size];
			}
			low = Math.min(Math.max(low, 0), limit - 1);
			return [low, Math.min(Math.max(high, low + 1), limit)];
		};
		const [x0, x1] = clamp(box.x0, box.x1, width);
		const [y0, y1] = clamp(box.y0, box.y1, Math.min(width, height));
		const [z0, z1] = clamp(box.z0, box.z1, height);
		return { x0, x1, y0, y1, z0, z1 };
	}

	/**
	 * For each column (or row) of a resized side, the one it shows of the side as it was. The edges stay as they are, and
	 * the art next to the edge that moved is repeated or cut, so outlines survive.
	 * @param {number} before The side's old size
	 * @param {number} after Its new one
	 * @param {boolean} isStartMoved Whether its first edge moved, rather than its last
	 * @param {"repeat"|"stretch"|"reveal"} how "reveal" shows what was cut off past the edge
	 */
	function resizeAxis(before, after, isStartMoved, how) {
		return i => {
			if (how === "reveal")
				return isStartMoved ? i + before - after : i;
			if (how === "stretch")
				return Math.floor((i + 0.5) / after * before);
			if (before === after)
				return i;
			const fromFixed = isStartMoved ? after - 1 - i : i;
			const kept = fromFixed === after - 1 ? before - 1 : Math.min(fromFixed, Math.max(before - 2, 0));
			return isStartMoved ? before - 1 - kept : kept;
		};
	}

	function hasArt(image, width, height, left, right, top, bottom) {
		for (let y = Math.max(top, 0); y < Math.min(bottom, height); y++) {
			for (let x = Math.max(left, 0); x < Math.min(right, width); x++) {
				if (image[(y * width + x) * 4 + 3] > FAINT)
					return true;
			}
		}
		return false;
	}

	// A copy of an image with each pixel from where `source` says, or transparent
	function remap(image, width, height, source) {
		const out = new Uint8Array(image.length);
		for (let y = 0; y < height; y++) {
			for (let x = 0; x < width; x++) {
				const from = source(x, y);
				if (!from || from[0] < 0 || from[0] >= width || from[1] < 0 || from[1] >= height)
					continue;
				const at = (from[1] * width + from[0]) * 4;
				out.set(image.subarray(at, at + 4), (y * width + x) * 4);
			}
		}
		return out;
	}

	/**
	 * Moves or resizes a box, and the art on its faces with it
	 * @param {Box} wanted
	 * @param {object} [options]
	 * @param {boolean} [options.stretch] Stretch the art to the new size, rather than repeat or cut it next to the edge
	 * @param {Uint8Array} [options.sprite] The 2D icon, for a missing front
	 */
	function setBox(doc, model, number, wanted, { stretch = false, sprite = null } = {}) {
		const { width, height } = doc;
		const part = getPart(doc, model, number);
		const old = part.box;
		const isMoved = key => wanted[key] !== old[key];
		const replaced = new Map();

		for (const [face, state] of Object.entries(part.faces)) {
			const from = mapFace(face, "right", old, width, height), to = mapFace(face, "right", wanted, width, height);
			const left = from.column(0), top = from.row(0), newLeft = to.column(0), newTop = to.row(0);
			if (from.width === to.width && from.height === to.height) { // Only moved: everything goes with it
				replaced.set(state, mapImages(state, image =>
					remap(image, width, height, (x, y) => [x - newLeft + left, y - newTop + top])));
				continue;
			}

			const isDeep = face === "left" || face === "right" || face === "side";
			const [low, high] = isDeep ? ["y0", "y1"] : ["x0", "x1"];
			const isFlipped = face === "left" || face === "back"; // Its first column is the box's far end
			const isStartMoved = isFlipped ? isMoved(high) && !isMoved(low) : isMoved(low) && !isMoved(high);
			const isTopMoved = isMoved(face === "top" ? "y1" : "z1");

			const image = state.images[0];
			const moreLeft = isStartMoved ? left + from.width - to.width : left + from.width;
			const moreTop = isTopMoved ? top + from.height - to.height : top + from.height;
			const hidesAcross = to.width > from.width && hasArt(image, width, height, moreLeft, moreLeft + to.width - from.width,
				top, top + from.height);
			const hidesDown = to.height > from.height && hasArt(image, width, height, left, left + from.width,
				moreTop, moreTop + to.height - from.height);
			const column = resizeAxis(from.width, to.width, isStartMoved, stretch ? "stretch" : hidesAcross ? "reveal" : "repeat");
			const row = resizeAxis(from.height, to.height, isTopMoved, stretch ? "stretch" : hidesDown ? "reveal" : "repeat");
			replaced.set(state, mapImages(state, old => remap(old, width, height, (x, y) => {
				const u = x - newLeft, v = y - newTop;
				return u < 0 || u >= to.width || v < 0 || v >= to.height ? null : [left + column(u), top + row(v)];
			})));
		}
		return keepBox(change(doc, replaced), model, number, wanted, sprite);
	}

	const nextNumber = model => {
		let number = 1;
		while (model?.parts.some(part => part.number === number))
			number++;
		return number;
	};

	/**
	 * Adds a box, plain unless it's given art
	 * @param {Object<string, Uint8Array[]>} [art] The frames of each face, each as large as its side of the box
	 * @param {Object<string, number[]>} [delays] By face
	 * @returns {{doc: I3D.Doc, number: number}}
	 */
	function addBox(doc, model, box, art = null, delays = {}) {
		const number = nextNumber(getModel(doc, model));
		art ??= plainArt(box);
		const added = Object.entries(art).map(([face, frames]) => {
			const size = mapFace(face, "right", box, doc.width, doc.height);
			return newState(stateName(model, face, number), frames.map(pixels => {
				const image = blank(doc);
				for (let v = 0, from = 0; v < size.height; v++) {
					for (let u = 0; u < size.width; u++, from += 4)
						image.set(pixels.subarray(from, from + 4), (size.row(v) * doc.width + size.column(u)) * 4);
				}
				return image;
			}), delays[face] ?? null);
		});
		return { doc: keepBox(change(doc, new Map(), added), model, number, box), number };
	}

	function plainArt(box) {
		const plain = (width, height, [r, g, b]) => {
			const pixels = new Uint8Array(width * height * 4);
			for (let i = 0; i < width * height; i++) {
				const x = i % width, y = Math.floor(i / width);
				const isEdge = x === 0 || y === 0 || x === width - 1 || y === height - 1;
				pixels.set(isEdge ? [38, 38, 42, 255] : [r, g, b, 255], i * 4);
			}
			return [pixels];
		};
		const across = box.x1 - box.x0, deep = box.y1 - box.y0, high = box.z1 - box.z0;
		return {
			front: plain(across, high, [112, 114, 120]), back: plain(across, high, [78, 80, 86]),
			side: plain(deep, high, [92, 94, 100]), top: plain(across, deep, [140, 142, 148])
		};
	}

	function deleteBox(doc, model, number) {
		return change(doc, new Map(Object.values(getPart(doc, model, number).faces).map(state => [state, null])));
	}

	/** Copies a box, beside itself if there's room */
	function duplicateBox(doc, model, number) {
		const { faces, box } = getPart(doc, model, number);
		const to = nextNumber(getModel(doc, model));
		const copies = Object.entries(faces).map(([face, state]) => copyState(state, { name: stateName(model, face, to) }));
		const copied = change(doc, new Map(), copies);
		const across = box.x1 - box.x0;
		const moved = box.x1 + across <= doc.width ? { ...box, x0: box.x1, x1: box.x1 + across }
			: box.x0 - across >= 0 ? { ...box, x0: box.x0 - across, x1: box.x0 } : box;
		return { doc: moved === box ? copied : setBox(copied, model, to, moved), number: to };
	}

	/** Changes a box's number, swapping it with the box that has it already */
	function renumberBox(doc, model, from, to) {
		const replaced = new Map();
		for (const [number, other] of [[from, to], [to, from]]) {
			for (const [face, state] of Object.entries(getPart(doc, model, number)?.faces ?? {}))
				replaced.set(state, copyState(state, { name: stateName(model, face, other) }));
		}
		return change(doc, replaced);
	}

	// ---- Models ----

	function checkName(doc, name, except = null) {
		if (/["\\\x00-\x1F]/.test(name))
			return "A name can't have quotes or backslashes in it.";
		if (name !== name.trim())
			return "A name can't start or end with a space.";
		if (name !== except && getModel(doc, name))
			return `There's already a model called "${name}".`;
		return null;
	}

	const statesOf = (doc, name) => doc.states.filter(state => parseName(state.name)?.model === name);

	function renameModel(doc, name, to) {
		return change(doc, new Map(statesOf(doc, name).map(state => {
			const { kind, face, number } = parseName(state.name);
			return [state, copyState(state, { name: stateName(to, face ?? kind, number) })];
		})));
	}

	function duplicateModel(doc, name, to) {
		const copies = statesOf(doc, name).map(state => {
			const { kind, face, number } = parseName(state.name);
			return copyState(state, { name: stateName(to, face ?? kind, number) });
		});
		const states = doc.states.slice();
		const last = states.findLastIndex(state => parseName(state.name)?.model === name);
		states.splice(last + 1, 0, ...copies);
		return { ...doc, states };
	}

	function deleteModel(doc, name) {
		return change(doc, new Map(statesOf(doc, name).map(state => [state, null])));
	}

	function replaceMark(doc, name, kind, image) {
		const state = getModel(doc, name)?.[kind];
		if (state)
			return change(doc, new Map([[state, image && copyState(state, { images: [image, ...state.images.slice(1)] })]]));
		return image ? change(doc, new Map(), [newState(stateName(name, kind), [image])]) : doc;
	}

	/**
	 * Gives a model a mark that's only there or not, or takes it away
	 * @param {"fixed"|"door"} kind "fixed" keeps it from being turned away from the wall it's against, and "door" stands it across the way through
	 */
	function setMark(doc, name, kind, isSet) {
		if (isSet === Boolean(getModel(doc, name)?.[kind]))
			return doc;
		return replaceMark(doc, name, kind, isSet ? blank(doc).fill(255) : null);
	}

	/**
	 * Sets where what's on a model rests, as readRest() gives it, or null for nothing
	 */
	function setRest(doc, name, rest) {
		if (!rest)
			return replaceMark(doc, name, "rest", null);
		const image = blank(doc);
		const left = Math.min(Math.max(rest.left, 0), doc.width - 1);
		const right = Math.min(Math.max(rest.right, left + 1), doc.width);
		for (const level of rest.levels) {
			const row = doc.height - 1 - Math.min(Math.max(level, 0), doc.height - 1);
			image.fill(255, (row * doc.width + left) * 4, (row * doc.width + right) * 4);
		}
		return replaceMark(doc, name, "rest", image);
	}

	// ---- Animation ----

	/**
	 * Changes the frames of a side's texture
	 * @param {(frames: Frame[]) => Frame[]} edit Each Frame is {images: Uint8Array[], delay: number}
	 */
	function editFrames(doc, model, number, slot, edit, box = null) {
		const part = getPart(doc, model, number);
		const state = part.faces[faceOf(part, slot)];
		const frames = [];
		for (let i = 0; i < state.frames; i++)
			frames.push({ images: state.images.slice(i * state.dirs, (i + 1) * state.dirs), delay: state.delay?.[i] ?? 1 });
		const edited = edit(frames);
		const now = copyState(state, {
			frames: edited.length,
			delay: edited.length > 1 ? edited.map(({ delay }) => delay) : null,
			images: edited.flatMap(({ images }) => images)
		});
		const changed = change(doc, new Map([[state, now]]));
		return box ? changed : keepBox(changed, model, number, part.box);
	}

	I3D.model = {
		SLOTS, FAINT, parseName, stateName, index, getModel, getPart, opaqueBounds, measure, readRest, faceOf, frameAt, frameImage,
		readSide, writeSide, addSide, removeSide, sharesSides, setSharedSides, clampBox, setBox, addBox, deleteBox, duplicateBox,
		renumberBox, checkName, renameModel, duplicateModel, deleteModel, setMark, setRest, editFrames
	};
})(globalThis.I3D ??= {});
