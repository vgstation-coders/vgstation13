// Makes a first 3D model out of a 2D icon state: a box with the icon on its front, and plain sides and a top in its colors.
"use strict";
(function (I3D) {
	// The directions of a state's images, in order
	const SOUTH = 0, NORTH = 1, EAST = 2, WEST = 3;

	const directionImage = (state, frame, direction) => state.images[frame * state.dirs + (direction < state.dirs ? direction : SOUTH)];

	const pictureOf = (pixels, width, height) => ({ width, height, pixels });

	/** The most common color in part of a picture, or null if it's empty */
	function commonColor(picture, x, y, width, height) {
		const part = I3D.paint.cut(picture, { x, y, width, height });
		const counts = new Map();
		let best = null, bestCount = 0;
		for (let i = 0; i < part.pixels.length; i += 4) {
			if (part.pixels[i + 3] < 128)
				continue;
			const color = part.pixels.subarray(i, i + 3);
			const key = color.join();
			const count = (counts.get(key) ?? 0) + 1;
			counts.set(key, count);
			if (count > bestCount)
				[best, bestCount] = [Array.from(color), count];
		}
		return best;
	}

	/**
	 * Guesses which part of a 2D icon is the front of the object. Many are drawn with some of the top or a side showing,
	 * past a dark line.
	 * @returns {{left: number, top: number, right: number, bottom: number}?} Null if the icon is empty
	 */
	function guessFront(pixels, width, height) {
		const bounds = I3D.model.opaqueBounds(pixels, width, height);
		if (!bounds)
			return null;
		const picture = pictureOf(pixels, width, height);
		const front = { ...bounds };
		const across = bounds.right - bounds.left, down = bounds.bottom - bounds.top;

		const levels = [];
		for (let y = bounds.top; y < bounds.bottom; y++) {
			for (let x = bounds.left; x < bounds.right; x++) {
				const color = I3D.paint.get(picture, x, y);
				if (color[3] > 128)
					levels.push(I3D.paint.brightness(color));
			}
		}
		levels.sort((a, b) => a - b);
		const dark = levels[Math.floor(levels.length / 2)] * 0.6;
		const isLine = (count, at) => {
			let darkPixels = 0, pixels = 0;
			for (let i = 0; i < count; i++) {
				const color = I3D.paint.get(picture, ...at(i));
				if (color[3] <= 128)
					continue;
				pixels++;
				if (I3D.paint.brightness(color) <= dark)
					darkPixels++;
			}
			return pixels >= count * 0.6 && darkPixels >= pixels * 0.75;
		};
		const isColumnLine = x => isLine(down, i => [x, bounds.top + i]);
		const isRowLine = y => isLine(across, i => [bounds.left + i, y]);

		for (let inset = 2; inset < across * 0.35; inset++) {
			if (isColumnLine(bounds.right - 1 - inset)) {
				front.right = bounds.right - inset;
				break;
			}
			if (isColumnLine(bounds.left + inset)) {
				front.left = bounds.left + inset;
				break;
			}
		}
		for (let inset = 2; inset < down * 0.35; inset++) {
			if (isRowLine(bounds.top + inset)) {
				front.top = bounds.top + inset;
				break;
			}
		}
		return front;
	}

	// What a machine's other icon states are called after its own name: "snack-off", "secure1", "arcadeb"
	const SAME_OBJECT = new RegExp("^(?:[-_ :\\d]|b$|on|off|broken|vend(?:ing)?|deny|emag(?:ged)?|no_?power|unpowered|dead|empty|full|idle|active" +
		"|working|running|lit|unlit|spark(?:s|ing)?|alert|hacked|welded|locked|unlocked)+$", "i");

	/**
	 * Finds the states of the same object as one, going by their names: all but overlays, such as its open panel
	 * @param {I3D.State[]} states
	 * @param {I3D.State} state
	 * @returns {I3D.State[]}
	 */
	function findRelated(states, state, width, height) {
		const isOf = (name, object) => name === object || (name.startsWith(object) && SAME_OBJECT.test(name.slice(object.length)));
		const object = states.map(({ name }) => name).filter(name => name && isOf(state.name, name)).sort((a, b) => a.length - b.length)[0];
		if (!object)
			return [];
		const countPixels = ({ images: [pixels] }) => {
			let count = 0;
			for (let i = 3; i < width * height * 4; i += 4)
				count += pixels[i] > 0;
			return count;
		};
		const least = countPixels(state) * 0.6; // An overlay only covers some of the object
		return states.filter(other => other !== state && other.name !== state.name && isOf(other.name, object) && countPixels(other) >= least);
	}

	/** A depth that suits a front: most of the game's machines are about 0.7 as deep as they're wide */
	function guessDepth(state, front, width, height) {
		const room = Math.min(width, height);
		if (state.dirs >= 4) {
			const side = I3D.model.opaqueBounds(directionImage(state, 0, EAST), width, height);
			if (side)
				return Math.min(side.right - side.left, room);
		}
		const across = front.right - front.left;
		return Math.min(Math.max(Math.round(across * 0.7), Math.min(across, 12)), 20, room);
	}

	// Plain sides in a front's colors: outlined like it, and shaded row by row
	function plainFaces(sprite, bounds, front, depth) {
		const { paint } = I3D;
		const width = front.right - front.left, height = front.bottom - front.top;
		const picture = paint.cut(sprite, { x: front.left, y: front.top, width, height });
		const main = commonColor(picture, 0, 0, width, height) ?? [128, 128, 128];

		// Some of the side can show in the icon, right or left of the front
		const shown = bounds.right > front.right ? { x: front.right, width: bounds.right - front.right }
			: front.left > bounds.left ? { x: bounds.left, width: front.left - bounds.left } : null;
		const edge = Math.max(1, Math.round(width / 4));

		const side = paint.create(depth, height), back = paint.create(width, height), top = paint.create(width, depth);
		let last = paint.shade(main, 0.8);
		for (let y = 0; y < height; y++) {
			const isEnd = y === 0 || y === height - 1;
			const outline = commonColor(picture, width - 1, y, 1, 1) ?? commonColor(picture, 0, y, 1, 1);
			const inShown = shown && shown.width > 2 && commonColor(sprite, shown.x, front.top + y, shown.width - 1, 1);
			const nearEdge = commonColor(picture, Math.max(0, width - 1 - edge), y, edge, 1);
			const color = inShown ? [...inShown, 255] : nearEdge ? paint.shade(nearEdge, isEnd ? 1 : 0.8) : last;
			last = color;
			paint.rectangle(side, 0, y, depth - 1, y, color, true);
			for (let x = 0; x < width; x++) {
				if (paint.get(picture, width - 1 - x, y)[3] > 0) // As much as shows of the front, seen from behind
					paint.set(back, x, y, paint.shade(color, 0.85));
			}
			if (outline) {
				for (const [face, end] of [[side, depth - 1], [back, width - 1]]) {
					paint.set(face, 0, y, [...outline, 255]);
					if (face !== back || paint.get(picture, 0, y)[3] > 0)
						paint.set(face, end, y, [...outline, 255]);
				}
			}
		}

		const topLine = commonColor(picture, 0, 0, width, 1) ?? main;
		const rowsShown = front.top - bounds.top;
		if (rowsShown >= 6) { // Enough of the top shows to use it
			for (let y = 0; y < depth; y++) {
				const from = bounds.top + Math.floor((y + 0.5) / depth * rowsShown);
				for (let x = 0; x < width; x++) {
					const color = paint.get(sprite, front.left + x, from);
					paint.set(top, x, y, color[3] > 128 ? color : [...topLine, 255]);
				}
			}
		} else {
			const color = (rowsShown > 1 && commonColor(sprite, front.left, bounds.top + 1, width, rowsShown - 1)) ||
				paint.shade(commonColor(picture, 1, Math.min(1, height - 1), Math.max(width - 2, 1), 1) ?? main, 1.15).slice(0, 3);
			paint.rectangle(top, 0, 0, width - 1, depth - 1, [...color, 255], true);
			paint.rectangle(top, 0, 0, width - 1, depth - 1, [...topLine, 255], false);
		}
		return { side: side.pixels, back: back.pixels, top: top.pixels };
	}

	/**
	 * Adds a model made from a 2D icon state
	 * @param {I3D.Doc} doc
	 * @param {string} name What to call it: the icon state's name, for the game to find it
	 * @param {I3D.State} state The 2D icon state, with icons as large as the document's
	 * @param {object} [options]
	 * @param {{left: number, top: number, right: number, bottom: number}} [options.front] The part that's the front
	 * @param {number} [options.depth]
	 * @returns {I3D.Doc}
	 */
	function addModel(doc, name, state, options = {}) {
		const { width, height } = doc;
		const { paint } = I3D;
		const first = pictureOf(directionImage(state, 0, SOUTH), width, height);
		const front = options.front ?? guessFront(first.pixels, width, height);
		const depth = options.depth ?? guessDepth(state, front, width, height);
		const y0 = Math.floor((Math.min(width, height) - depth) / 2);
		const box = { x0: front.left, x1: front.right, y0, y1: y0 + depth, z0: height - front.bottom, z1: height - front.top };
		const across = front.right - front.left, high = front.bottom - front.top;

		const frames = [...Array(state.frames).keys()];
		const cutFront = (direction, area) =>
			frames.map(frame => paint.cut(pictureOf(directionImage(state, frame, direction), width, height), area).pixels);
		const bounds = I3D.model.opaqueBounds(first.pixels, width, height);
		const { side, back, top } = plainFaces(first, bounds, front, depth);
		const art = { front: cutFront(SOUTH, { x: front.left, y: front.top, width: across, height: high }), side: [side], back: [back], top: [top] };

		if (state.dirs >= 4) { // Its other directions show the other sides
			const area = direction => {
				const found = I3D.model.opaqueBounds(directionImage(state, 0, direction), width, height);
				return found && { x: found.left, y: front.top, width: direction === NORTH ? across : depth, height: high };
			};
			const set = (face, direction) => {
				const from = area(direction);
				if (from)
					art[face] = cutFront(direction, from);
			};
			set("back", NORTH);
			set("left", EAST);
			set("right", WEST);
			if (art.left || art.right) {
				delete art.side;
				art.left ??= [side];
				art.right ??= [side];
			}
		}

		const delay = state.frames > 1 ? frames.map(frame => state.delay?.[frame] ?? 1) : null;
		const delays = {};
		for (const face in art) {
			if (art[face].length > 1 && art[face].every(pixels => pixels.every((value, i) => value === art[face][0][i])))
				art[face].length = 1; // Nothing on this side moves
			delays[face] = art[face].length > 1 ? delay : null;
		}
		return I3D.model.addBox(doc, name, box, art, delays).doc;
	}

	I3D.sprite = { guessFront, guessDepth, findRelated, addModel };
})(globalThis.I3D ??= {});
