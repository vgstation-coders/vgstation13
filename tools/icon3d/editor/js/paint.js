// Drawing on a side of a box. Pictures here are {width, height, pixels}, with pixels as RGBA.
"use strict";
(function (I3D) {
	const create = (width, height) => ({ width, height, pixels: new Uint8Array(width * height * 4) });
	const copy = picture => ({ ...picture, pixels: picture.pixels.slice() });
	const isInside = (picture, x, y) => x >= 0 && y >= 0 && x < picture.width && y < picture.height;

	function get(picture, x, y) {
		const at = (y * picture.width + x) * 4;
		return Array.from(picture.pixels.subarray(at, at + 4));
	}

	function set(picture, x, y, color) {
		if (isInside(picture, x, y))
			picture.pixels.set(color, (y * picture.width + x) * 4);
	}

	/** Calls back for each pixel of a line, ends included */
	function eachOfLine(x0, y0, x1, y1, visit) {
		const steps = Math.max(Math.abs(x1 - x0), Math.abs(y1 - y0));
		for (let i = 0; i <= steps; i++) {
			const t = steps ? i / steps : 0;
			visit(Math.round(x0 + (x1 - x0) * t), Math.round(y0 + (y1 - y0) * t));
		}
	}

	const line = (picture, x0, y0, x1, y1, color) => eachOfLine(x0, y0, x1, y1, (x, y) => set(picture, x, y, color));

	function rectangle(picture, x0, y0, x1, y1, color, filled) {
		const [left, right] = [Math.min(x0, x1), Math.max(x0, x1)], [top, bottom] = [Math.min(y0, y1), Math.max(y0, y1)];
		for (let y = top; y <= bottom; y++) {
			for (let x = left; x <= right; x++) {
				if (filled || x === left || x === right || y === top || y === bottom)
					set(picture, x, y, color);
			}
		}
	}

	/** Changes every pixel of the same color that touches one */
	function fill(picture, x, y, color) {
		if (!isInside(picture, x, y))
			return;
		const words = new Uint32Array(picture.pixels.buffer, picture.pixels.byteOffset, picture.width * picture.height);
		const from = words[y * picture.width + x];
		set(picture, x, y, color);
		const to = words[y * picture.width + x];
		if (from === to)
			return;
		const waiting = [[x + 1, y], [x - 1, y], [x, y + 1], [x, y - 1]];
		while (waiting.length) {
			const [nextX, nextY] = waiting.pop();
			if (!isInside(picture, nextX, nextY) || words[nextY * picture.width + nextX] !== from)
				continue;
			words[nextY * picture.width + nextX] = to;
			waiting.push([nextX + 1, nextY], [nextX - 1, nextY], [nextX, nextY + 1], [nextX, nextY - 1]);
		}
	}

	/** The part of a picture in a rectangle: {x, y, width, height} */
	function cut(picture, area) {
		const out = create(area.width, area.height);
		for (let y = 0; y < area.height; y++) {
			for (let x = 0; x < area.width; x++) {
				if (isInside(picture, area.x + x, area.y + y))
					set(out, x, y, get(picture, area.x + x, area.y + y));
			}
		}
		return out;
	}

	function clear(picture, area) {
		rectangle(picture, area.x, area.y, area.x + area.width - 1, area.y + area.height - 1, [0, 0, 0, 0], true);
	}

	/** Puts a picture on another, leaving what's under its transparent pixels */
	function paste(picture, from, x, y) {
		for (let v = 0; v < from.height; v++) {
			for (let u = 0; u < from.width; u++) {
				const color = get(from, u, v);
				if (color[3] > I3D.model.FAINT)
					set(picture, x + u, y + v, color);
			}
		}
	}

	function flip(picture, vertical) {
		const out = create(picture.width, picture.height);
		for (let y = 0; y < picture.height; y++) {
			for (let x = 0; x < picture.width; x++)
				set(out, vertical ? x : picture.width - 1 - x, vertical ? picture.height - 1 - y : y, get(picture, x, y));
		}
		return out;
	}

	const ALIKE = 24; // How different colors have to be to both be in a palette, over all of red, green and blue

	/** The most common colors in some images, from dark to light, leaving out those nearly the same as another */
	function palette(images, limit) {
		const counts = new Map();
		for (const pixels of images) {
			for (let i = 0; i < pixels.length; i += 4) {
				if (pixels[i + 3] <= I3D.model.FAINT)
					continue;
				const key = pixels[i] << 16 | pixels[i + 1] << 8 | pixels[i + 2];
				counts.set(key, (counts.get(key) ?? 0) + 1);
			}
		}
		const chosen = [];
		for (const [key] of [...counts].sort((a, b) => b[1] - a[1])) {
			const color = [key >> 16, key >> 8 & 255, key & 255];
			if (chosen.length < limit && !chosen.some(other => other.reduce((sum, value, i) => sum + Math.abs(value - color[i]), 0) < ALIKE))
				chosen.push(color);
		}
		return chosen.sort((a, b) => brightness(a) - brightness(b));
	}

	const brightness = ([r, g, b]) => r * 0.3 + g * 0.59 + b * 0.11;

	/** Makes a color lighter (above 1) or darker */
	const shade = ([r, g, b, a = 255], by) => [r, g, b].map(value => Math.min(255, Math.round(value * by))).concat(a);

	I3D.paint = { create, copy, get, set, isInside, line, rectangle, fill, cut, clear, paste, flip, palette, brightness, shade };
})(globalThis.I3D ??= {});
