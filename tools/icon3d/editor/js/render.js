// Draws models as OpenDream's client does (DreamViewOverlay.View3D.cs): the same camera, the same order, and textures
// laid onto each side without regard to distance. It draws onto an array of pixels, so it doesn't need a graphics card.
"use strict";
(function (I3D) {
	const TILE = 32;

	// The client's defaults (OpenDreamCVars.cs): degrees from straight down, and tiles away
	const GAME_TILT = 40;
	const GAME_DISTANCE = 20;

	/**
	 * @typedef {object} Camera
	 * @property {number} yaw Degrees clockwise from looking north
	 * @property {number} tilt Degrees from looking straight down
	 * @property {number} zoom Screen pixels per icon pixel, at the point it looks at
	 * @property {{x: number, y: number}} target The point on the ground it looks at, in the model's pixels
	 * @property {{x: number, y: number}} center Where on the screen that shows
	 */

	/** Works out what's needed to project points. As SetupView3D() and Project3D(). */
	function setUp({ yaw, tilt, zoom, target, center }) {
		const sin = Math.sin(tilt * Math.PI / 180), cos = Math.cos(tilt * Math.PI / 180);
		const turn = yaw * Math.PI / 180;
		const forward = { x: Math.sin(turn), y: Math.cos(turn) };
		const right = { x: forward.y, y: -forward.x };
		const distance = GAME_DISTANCE * TILE;
		const position = { x: target.x - forward.x * distance * sin, y: target.y - forward.y * distance * sin, z: distance * cos };

		return {
			position,
			/** Where a point shows on the screen, or null if it's behind the camera */
			project(x, y, z) {
				const dx = x - position.x, dy = y - position.y, dz = z - position.z;
				const ahead = dx * forward.x + dy * forward.y;
				const side = dx * right.x + dy * right.y;
				const depth = ahead * sin - dz * cos;
				if (depth < 1)
					return null;
				const scale = distance / depth * zoom;
				return { x: center.x + side * scale, y: center.y - (ahead * cos + dz * sin) * scale };
			}
		};
	}

	/** Whether a box could cover some of another that doesn't overlap it, as Icon3DResource.Part.CanCover() */
	function canCover(box, other, camera) {
		const isPast = (low, high, otherLow, otherHigh, at) => (otherLow >= high && at >= high) || (otherHigh <= low && at <= low);
		return !isPast(box.x0, box.x1, other.x0, other.x1, camera.x) &&
			!isPast(box.y0, box.y1, other.y0, other.y1, camera.y) &&
			!isPast(box.z0, box.z1, other.z0, other.z1, camera.z);
	}

	/** Whether the line between two points goes through a box, as Icon3DResource.Part.IsBetween() */
	function isBetween(box, from, to) {
		let enter = 0, leave = 1;
		const clip = (low, high, start, end) => {
			const step = end - start;
			if (step === 0)
				return start > low && start < high;
			enter = Math.max(enter, Math.min((low - start) / step, (high - start) / step));
			leave = Math.min(leave, Math.max((low - start) / step, (high - start) / step));
			return enter < leave;
		};
		return clip(box.x0, box.x1, from.x, to.x) && clip(box.y0, box.y1, from.y, to.y) && clip(box.z0, box.z1, from.z, to.z) &&
			leave - enter > 0.0001;
	}

	/**
	 * What of a box's front isn't behind another box, seen from straight in front, as Icon3DResource.Part.FindFrontSeen()
	 * @returns {{left: number, right: number, bottom: number, top: number}[]}
	 */
	function findFrontSeen(box, boxes) {
		let pieces = [{ left: box.x0, right: box.x1, bottom: box.z0, top: box.z1 }];
		for (const other of boxes) {
			if (other === box || other.y0 >= box.y0)
				continue;
			pieces = pieces.flatMap(piece => {
				const low = Math.max(piece.bottom, other.z0), high = Math.min(piece.top, other.z1);
				const left = Math.max(piece.left, other.x0), right = Math.min(piece.right, other.x1);
				if (low >= high || left >= right)
					return [piece];
				return [
					{ ...piece, top: low }, { ...piece, bottom: high },
					{ left: piece.left, right: left, bottom: low, top: high },
					{ left: right, right: piece.right, bottom: low, top: high }
				].filter(({ left, right, bottom, top }) => left < right && bottom < top);
			});
		}
		return pieces;
	}

	/**
	 * @typedef {object} Quad A side of a box
	 * @property {number} number The box's number
	 * @property {I3D.Box} box
	 * @property {string} slot
	 * @property {number[][]} corners Bottom left, bottom right, top right and top left, seen from outside: x, y, z
	 * @property {number[][]} pixels The point of the image at each corner
	 * @property {Uint8Array} image
	 */

	// The corners of each side that faces the camera, as QueueModelPart()
	function visibleSides(box, camera) {
		const { x0, x1, y0, y1, z0, z1 } = box;
		const upright = (leftX, leftY, rightX, rightY) =>
			[[leftX, leftY, z0], [rightX, rightY, z0], [rightX, rightY, z1], [leftX, leftY, z1]];
		const sides = [];
		if (camera.y < y0)
			sides.push({ slot: "front", corners: upright(x0, y0, x1, y0) });
		if (camera.x > x1)
			sides.push({ slot: "right", corners: upright(x1, y0, x1, y1) });
		if (camera.x < x0)
			sides.push({ slot: "left", corners: upright(x0, y1, x0, y0) });
		if (camera.y > y1)
			sides.push({ slot: "back", corners: upright(x1, y1, x0, y1) });
		if (camera.z > z1)
			sides.push({ slot: "top", corners: [[x0, y0, z1], [x1, y0, z1], [x1, y1, z1], [x0, y1, z1]] });
		return sides;
	}

	const rectPixels = (left, right, top, bottom) => [[left, bottom], [right, bottom], [right, top], [left, top]];

	// The image on a side, and the part of it to show, as QueueModelPart(); null for none
	function textureOf(slot, box, part, isOwn, { width, height, time, sprite }) {
		const { x0, x1, y0, y1, z0, z1 } = box;
		const { faces } = part;
		const now = state => I3D.model.frameImage(state, I3D.model.frameAt(state, time));
		const top = height - z1, bottom = height - z0;
		const fill = !isOwn ? null : faces.front ? now(faces.front) : part.number === 1 ? sprite : null;
		const column = at => fill && { image: fill, pixels: rectPixels(at, at, top, bottom) };

		switch (slot) {
			case "front":
				if (faces.front)
					return { image: now(faces.front), pixels: rectPixels(x0, x1, top, bottom) };
				// All of the 2D icon, even what's past the edges of the box
				return fill && {
					image: fill, pixels: rectPixels(0, width, 0, height),
					corners: [[0, y0, 0], [width, y0, 0], [width, y0, height], [0, y0, height]]
				};
			case "right": {
				const state = faces.right ?? faces.side;
				return state ? { image: now(state), pixels: rectPixels(y0, y1, top, bottom) } : column(x1 - 0.5);
			}
			case "left":
				if (faces.left)
					return { image: now(faces.left), pixels: rectPixels(width - y1, width - y0, top, bottom) };
				return faces.side ? { image: now(faces.side), pixels: rectPixels(y1, y0, top, bottom) } : column(x0 + 0.5);
			case "back":
				if (faces.back)
					return { image: now(faces.back), pixels: rectPixels(width - x1, width - x0, top, bottom) };
				return faces.side && isOwn ? { image: now(faces.side), pixels: rectPixels(y0, y1, top, bottom) } : column(x0 + 0.5);
			default: {
				if (faces.top)
					return { image: now(faces.top), pixels: rectPixels(x0, x1, height - y1, height - y0) };
				const row = Math.min(Math.max(height - z1 + 0.5, 0.5), height - 0.5);
				return fill && { image: fill, pixels: rectPixels(x0, x1, row, row) };
			}
		}
	}

	const MAX_ORDERED = 250; // The largest of the game's models has 45 boxes

	// Each box once it can't cover any that's left, as QueueModel3D()
	function drawingOrder(entries, camera) {
		if (entries.length > MAX_ORDERED)
			return entries.slice(0, MAX_ORDERED);
		const left = entries.slice(), order = [];
		while (left.length) {
			const next = left.findIndex(({ box }) => !left.some(other => other.box !== box && canCover(box, other.box, camera)));
			order.push(...left.splice(Math.max(next, 0), 1));
		}
		return order;
	}

	// Whether an overlay's side is mostly behind the other boxes, as IsOverlayFaceHidden3D()
	function isOverlayHidden(corners, pixels, state, box, boxes, camera, width, height) {
		const opaque = I3D.model.opaqueBounds(state.images[0], width, height);
		if (boxes.length === 1 || !opaque)
			return false;
		const lerp = (a, b, t) => a + (b - a) * t;
		let hidden = 0;
		for (let i = 0; i < 5; i++) { // Its middle, and halfway from there to each corner
			const x = lerp(opaque.left, opaque.right, i === 0 ? 0.5 : i % 2 === 0 ? 0.25 : 0.75);
			const y = lerp(opaque.top, opaque.bottom, i === 0 ? 0.5 : i < 3 ? 0.25 : 0.75);
			const across = (x - pixels[0][0]) / (pixels[1][0] - pixels[0][0]);
			const up = (y - pixels[0][1]) / (pixels[3][1] - pixels[0][1]);
			const point = corners[0].map((start, axis) =>
				start + (corners[1][axis] - start) * across + (corners[3][axis] - start) * up);
			const to = { x: point[0], y: point[1], z: point[2] };
			if (boxes.some(other => other !== box && isBetween(other, camera, to)))
				hidden++;
		}
		return hidden >= 3;
	}

	/**
	 * The sides of a model to draw, furthest first
	 * @param {I3D.Model} model
	 * @param {{x: number, y: number, z: number}} camera
	 * @param {object} options
	 * @param {number} options.width The size of the textures
	 * @param {number} options.height
	 * @param {number} options.time In tenths of a second
	 * @param {Uint8Array} [options.sprite] The model's 2D icon, for a missing front
	 * @param {I3D.Model} [options.base] The model that this one is an overlay of, if it is
	 * @returns {Quad[]}
	 */
	function listQuads(model, camera, options) {
		const { width, height, base = null } = options;
		const boxes = (base ?? model).parts.map(({ box }) => box);
		const entries = model.parts.map(part => {
			const under = base?.parts.find(({ number }) => number === part.number);
			return { part, box: under?.box ?? part.box, isOwn: !under };
		});

		const quads = [];
		for (const { part, box, isOwn } of drawingOrder(entries, camera)) {
			for (const { slot, corners } of visibleSides(box, camera)) {
				const texture = textureOf(slot, box, part, isOwn, options);
				if (!texture)
					continue;
				const face = I3D.model.faceOf(part, slot);
				if (!isOwn && face && isOverlayHidden(corners, texture.pixels, part.faces[face], box, boxes, camera, width, height))
					continue;
				quads.push({ number: part.number, box, slot, corners, ...texture });
			}
		}
		return quads;
	}

	/** A 2D overlay painted on the fronts of a model's boxes, where it's drawn in 2D, as QueueOnModelFront() */
	function listOverlayQuads(model, image, camera, height) {
		const boxes = model.parts.map(({ box }) => box);
		return model.parts.filter(({ box }) => camera.y < box.y0).flatMap(({ number, box }) =>
			findFrontSeen(box, boxes).map(({ left, right, bottom, top }) => ({
				number, box, slot: "front", image,
				corners: [[left, box.y0, bottom], [right, box.y0, bottom], [right, box.y0, top], [left, box.y0, top]],
				pixels: rectPixels(left, right, height - top, height - bottom)
			})));
	}

	// ---- Drawing ----

	/** Something to draw on, and which side is at each of its pixels */
	function createTarget(width, height) {
		const pixels = new Uint8ClampedArray(width * height * 4);
		return { width, height, pixels, sides: new Uint16Array(width * height), quads: [] };
	}

	function clear(target) {
		target.pixels.fill(0);
		target.sides.fill(0);
		target.quads = [];
	}

	// How far across and up a triangle a point is, for corners a, b and c
	function triangle(a, b, c) {
		const area = (b.x - a.x) * (c.y - a.y) - (c.x - a.x) * (b.y - a.y);
		return Math.abs(area) < 1e-6 ? null : {
			a, abX: (c.y - a.y) / area, abY: -(c.x - a.x) / area, acX: -(b.y - a.y) / area, acY: (b.x - a.x) / area
		};
	}

	// Both halves of a quad, to find where in it a point of the screen is
	function halvesOf(points) {
		return [[0, 1, 2], [0, 2, 3]]
			.map(corners => ({ corners, shape: triangle(...corners.map(i => points[i])) }))
			.filter(({ shape }) => shape);
	}

	// What's at a point of the screen, from what's at each corner of the quad there
	function sample(halves, values, x, y) {
		for (const { corners, shape } of halves) {
			const dx = x - shape.a.x, dy = y - shape.a.y;
			const s = dx * shape.abX + dy * shape.abY, t = dx * shape.acX + dy * shape.acY;
			if (s < 0 || t < 0 || s + t > 1)
				continue;
			const a = values[corners[0]], b = values[corners[1]], c = values[corners[2]];
			return [a[0] + (b[0] - a[0]) * s + (c[0] - a[0]) * t, a[1] + (b[1] - a[1]) * s + (c[1] - a[1]) * t];
		}
		return null;
	}

	// The first and last whole pixel between two edges. They're the same for a side filled in from one column or row.
	function pixelRange(a, b) {
		const low = Math.floor(Math.min(a, b));
		return [low, Math.max(low, Math.ceil(Math.max(a, b)) - 1)];
	}

	/**
	 * Draws quads over what's there, in order
	 * @param {object} target From createTarget()
	 * @param {ReturnType<setUp>} view
	 * @param {Quad[]} quads
	 * @param {{width: number, height: number}} size The size of their images
	 * @param {boolean} [pickable] Whether pick() should find them
	 */
	function draw(target, view, quads, size, pickable = true) {
		for (const quad of quads) {
			const points = quad.corners.map(corner => view.project(...corner));
			if (points.includes(null))
				continue;
			const halves = halvesOf(points);
			let id = 0;
			if (pickable)
				id = target.quads.push({ quad, halves });

			const [firstU, lastU] = pixelRange(quad.pixels[0][0], quad.pixels[1][0]);
			const [firstV, lastV] = pixelRange(quad.pixels[0][1], quad.pixels[3][1]);
			const isInside = firstU >= 0 && lastU < size.width && firstV >= 0 && lastV < size.height;
			halves.forEach(({ corners, shape }, half) => {
				const [a, b, c] = corners.map(i => quad.pixels[i]);
				const [left, right] = extent(corners.map(i => points[i].x), target.width);
				const [top, bottom] = extent(corners.map(i => points[i].y), target.height);
				for (let y = top; y < bottom; y++) {
					for (let x = left; x < right; x++) {
						const dx = x + 0.5 - shape.a.x, dy = y + 0.5 - shape.a.y;
						const s = dx * shape.abX + dy * shape.abY, t = dx * shape.acX + dy * shape.acY;
						if (s < 0 || t < 0 || s + t > 1 || (half && t === 0)) // Where the halves meet is the first one's
							continue;

						const at = y * target.width + x;
						if (id)
							target.sides[at] = id;
						const u = Math.min(Math.max(Math.floor(a[0] + (b[0] - a[0]) * s + (c[0] - a[0]) * t), firstU), lastU);
						const v = Math.min(Math.max(Math.floor(a[1] + (b[1] - a[1]) * s + (c[1] - a[1]) * t), firstV), lastV);
						if (isInside || (u >= 0 && u < size.width && v >= 0 && v < size.height))
							blend(target.pixels, at * 4, quad.image, (v * size.width + u) * 4);
					}
				}
			});
		}
	}

	const extent = (values, limit) =>
		[Math.max(0, Math.floor(Math.min(...values))), Math.min(limit, Math.ceil(Math.max(...values)))];

	function blend(to, at, from, index) {
		const alpha = from[index + 3] / 255;
		if (alpha === 0)
			return;
		if (alpha === 1) {
			to[at] = from[index];
			to[at + 1] = from[index + 1];
			to[at + 2] = from[index + 2];
			to[at + 3] = 255;
			return;
		}
		const under = to[at + 3] / 255 * (1 - alpha);
		const total = alpha + under;
		for (let i = 0; i < 3; i++)
			to[at + i] = (from[index + i] * alpha + to[at + i] * under) / total;
		to[at + 3] = total * 255;
	}

	/**
	 * The side at a point of what was drawn
	 * @returns {{number: number, slot: string, u: number, v: number}?} Its box, and the pixel of the side from its top-left
	 */
	function pick(target, x, y) {
		x = Math.floor(x);
		y = Math.floor(y);
		if (x < 0 || y < 0 || x >= target.width || y >= target.height)
			return null;
		const found = target.quads[target.sides[y * target.width + x] - 1];
		if (!found)
			return null;
		const { halves, quad: { corners, box, number, slot } } = found;
		const { x0, x1, y0, y1, z0, z1 } = box;
		const fromTopLeft = {
			front: ([px, , pz]) => [px - x0, z1 - pz],
			right: ([, py, pz]) => [py - y0, z1 - pz],
			left: ([, py, pz]) => [y1 - py, z1 - pz],
			back: ([px, , pz]) => [x1 - px, z1 - pz],
			top: ([px, py]) => [px - x0, y1 - py]
		}[slot];
		const point = sample(halves, corners.map(fromTopLeft), x + 0.5, y + 0.5);
		const across = slot === "left" || slot === "right" ? y1 - y0 : x1 - x0;
		const down = slot === "top" ? y1 - y0 : z1 - z0;
		const clamp = (value, size) => Math.min(Math.max(Math.floor(value), 0), size - 1);
		return point && { number, slot, u: clamp(point[0], across), v: clamp(point[1], down) };
	}

	/**
	 * A camera that looks at a model, and fits it in a picture
	 * @param {I3D.Box[]} boxes
	 */
	function fitCamera(boxes, yaw, tilt, screenWidth, screenHeight, size, maxZoom = 16) {
		const target = { x: size.width / 2, y: Math.min(size.width, size.height) / 2 };
		const view = setUp({ yaw, tilt, zoom: 1, target, center: { x: 0, y: 0 } });
		let left = Infinity, right = -Infinity, top = Infinity, bottom = -Infinity;
		const points = boxes.length ? boxes : [{ x0: 0, x1: size.width, y0: 0, y1: target.y * 2, z0: 0, z1: 1 }];
		for (const { x0, x1, y0, y1, z0, z1 } of points) {
			for (let i = 0; i < 8; i++) {
				const point = view.project(i & 1 ? x1 : x0, i & 2 ? y1 : y0, i & 4 ? z1 : z0);
				if (!point)
					continue;
				left = Math.min(left, point.x);
				right = Math.max(right, point.x);
				top = Math.min(top, point.y);
				bottom = Math.max(bottom, point.y);
			}
		}
		const zoom = Math.min(screenWidth / (right - left), screenHeight / (bottom - top), maxZoom);
		return {
			yaw, tilt, zoom, target,
			center: { x: screenWidth / 2 - (left + right) / 2 * zoom, y: screenHeight / 2 - (top + bottom) / 2 * zoom }
		};
	}

	/** A small picture of a model, as the game shows it from in front */
	function thumbnail(model, doc, size, sprite = null) {
		const target = createTarget(size, size);
		const view = setUp(fitCamera(model.parts.map(({ box }) => box), 0, GAME_TILT, size, size, doc, Math.max(2, size / 24)));
		draw(target, view, listQuads(model, view.position, { width: doc.width, height: doc.height, time: 0, sprite }), doc);
		return target;
	}

	I3D.render = {
		TILE, GAME_TILT, setUp, canCover, isBetween, findFrontSeen, listQuads, listOverlayQuads, createTarget, clear,
		draw, pick, fitCamera, thumbnail
	};
})(globalThis.I3D ??= {});
