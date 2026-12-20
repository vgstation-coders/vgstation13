// Reads and writes PNG images without changing a single pixel.
//
// A browser can decode a PNG by itself, but a canvas multiplies colors by their alpha, which ruins the nearly
// transparent pixels that 3D DMIs use to mark a box's corners. So this does it by hand.
"use strict";
(function (I3D) {
	const SIGNATURE = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A];
	const MAX_PIXELS = 32 * 1024 * 1024;
	const CHANNELS = { 0: 1, 2: 3, 3: 1, 4: 2, 6: 4 };

	const CRC_TABLE = new Uint32Array(256).map((_, n) => {
		for (let bit = 0; bit < 8; bit++)
			n = n & 1 ? 0xEDB88320 ^ (n >>> 1) : n >>> 1;
		return n;
	});

	function crc32(...parts) {
		let crc = 0xFFFFFFFF;
		for (const part of parts) {
			for (let i = 0; i < part.length; i++)
				crc = CRC_TABLE[(crc ^ part[i]) & 0xFF] ^ (crc >>> 8);
		}
		return (crc ^ 0xFFFFFFFF) >>> 0;
	}

	function concat(parts) {
		const all = new Uint8Array(parts.reduce((sum, part) => sum + part.length, 0));
		let at = 0;
		for (const part of parts) {
			all.set(part, at);
			at += part.length;
		}
		return all;
	}

	// Runs bytes through a (de)compressor, giving up once more than `limit` bytes come out
	async function pump(transform, bytes, limit) {
		const writer = transform.writable.getWriter();
		const writing = writer.write(bytes).then(() => writer.close());
		writing.catch(() => {}); // The reader reports it
		const reader = transform.readable.getReader();
		const parts = [];
		let size = 0;
		for (;;) {
			const { done, value } = await reader.read();
			if (done)
				return concat(parts);
			size += value.length;
			if (size > limit) {
				reader.cancel().catch(() => {});
				throw new Error("The file unpacks to far more data than it should.");
			}
			parts.push(value);
		}
	}

	async function inflate(bytes, limit) {
		try {
			return await pump(new DecompressionStream("deflate"), bytes, limit);
		} catch (error) {
			if (error instanceof TypeError)
				throw new Error("The file is damaged: its compressed data can't be read.");
			throw error;
		}
	}

	function deflate(bytes) {
		return pump(new CompressionStream("deflate"), bytes, Infinity);
	}

	function paeth(a, b, c) {
		const p = a + b - c;
		const pa = Math.abs(p - a), pb = Math.abs(p - b), pc = Math.abs(p - c);
		return pa <= pb && pa <= pc ? a : pb <= pc ? b : c;
	}

	// Undoes each row's filter, in place. Rows start with a byte that says which filter they use.
	function unfilter(data, height, rowBytes, pixelBytes) {
		for (let y = 0; y < height; y++) {
			const row = y * (rowBytes + 1) + 1;
			const above = row - rowBytes - 1;
			const filter = data[row - 1];
			if (filter > 4)
				throw new Error("The file is damaged: a row of the image has an unknown filter.");
			if (filter === 0)
				continue;

			for (let i = 0; i < rowBytes; i++) {
				const a = i >= pixelBytes ? data[row + i - pixelBytes] : 0;
				const b = y > 0 ? data[above + i] : 0;
				const c = y > 0 && i >= pixelBytes ? data[above + i - pixelBytes] : 0;
				data[row + i] += filter === 1 ? a : filter === 2 ? b : filter === 3 ? (a + b) >> 1 : paeth(a, b, c);
			}
		}
	}

	// Turns the unfiltered rows of any kind of PNG into RGBA
	function toRgba(data, info, palette, transparency) {
		const { width, height, depth, color, rowBytes } = info;
		const pixels = new Uint8Array(width * height * 4);
		const channels = CHANNELS[color];
		const scale = depth < 8 ? 255 / ((1 << depth) - 1) : 1;
		const sampleAt = (row, index) => {
			if (depth === 8)
				return data[row + index];
			if (depth === 16)
				return data[row + index * 2] << 8 | data[row + index * 2 + 1];
			const bit = index * depth;
			return (data[row + (bit >> 3)] >> (8 - depth - (bit & 7))) & ((1 << depth) - 1);
		};
		const toByte = sample => depth === 16 ? sample >> 8 : Math.round(sample * scale);

		for (let y = 0, out = 0; y < height; y++) {
			const row = y * (rowBytes + 1) + 1;
			if (color === 6 && depth === 8) {
				pixels.set(data.subarray(row, row + rowBytes), out);
				out += rowBytes;
				continue;
			}

			for (let x = 0; x < width; x++, out += 4) {
				const first = sampleAt(row, x * channels);
				if (color === 3) {
					if (first * 3 + 2 >= palette.length)
						throw new Error("The file is damaged: a pixel uses a color that isn't in its palette.");
					pixels[out] = palette[first * 3];
					pixels[out + 1] = palette[first * 3 + 1];
					pixels[out + 2] = palette[first * 3 + 2];
					pixels[out + 3] = transparency && first < transparency.length ? transparency[first] : 255;
				} else if (color === 0 || color === 4) {
					pixels[out] = pixels[out + 1] = pixels[out + 2] = toByte(first);
					if (color === 4)
						pixels[out + 3] = toByte(sampleAt(row, x * 2 + 1));
					else
						pixels[out + 3] = transparency && first === (transparency[0] << 8 | transparency[1]) ? 0 : 255;
				} else {
					const g = sampleAt(row, x * channels + 1), b = sampleAt(row, x * channels + 2);
					pixels[out] = toByte(first);
					pixels[out + 1] = toByte(g);
					pixels[out + 2] = toByte(b);
					if (color === 6)
						pixels[out + 3] = toByte(sampleAt(row, x * 4 + 3));
					else
						pixels[out + 3] = transparency && first === (transparency[0] << 8 | transparency[1]) &&
							g === (transparency[2] << 8 | transparency[3]) && b === (transparency[4] << 8 | transparency[5]) ? 0 : 255;
				}
			}
		}
		return pixels;
	}

	/**
	 * Reads a PNG
	 * @param {Uint8Array} bytes
	 * @returns {Promise<{width: number, height: number, pixels: Uint8Array, chunks: {type: string, data: Uint8Array}[]}>}
	 *  Its pixels as RGBA, and the chunks that aren't part of the picture, such as text
	 */
	async function decode(bytes) {
		if (bytes.length < 33 || SIGNATURE.some((byte, i) => bytes[i] !== byte))
			throw new Error("This isn't a DMI or PNG file.");

		const view = new DataView(bytes.buffer, bytes.byteOffset, bytes.byteLength);
		const image = [], chunks = [];
		let header = null, palette = null, transparency = null;
		for (let at = 8; at + 12 <= bytes.length;) {
			const length = view.getUint32(at);
			const type = String.fromCharCode(...bytes.subarray(at + 4, at + 8));
			if (at + 12 + length > bytes.length)
				throw new Error("The file is cut short.");
			const data = bytes.subarray(at + 8, at + 8 + length);
			at += 12 + length;

			if (type === "IHDR")
				header = data;
			else if (type === "PLTE")
				palette = data;
			else if (type === "tRNS")
				transparency = data;
			else if (type === "IDAT")
				image.push(data);
			else if (type === "IEND")
				break;
			else
				chunks.push({ type, data: data.slice() });
		}

		if (!header || header.length !== 13 || !image.length)
			throw new Error("The file is damaged: it has no image.");
		const size = new DataView(header.buffer, header.byteOffset, 13);
		const width = size.getUint32(0), height = size.getUint32(4), depth = header[8], color = header[9];
		if (!width || !height || width * height > MAX_PIXELS)
			throw new Error(`The image is too large: ${width} by ${height} pixels.`);
		if (!CHANNELS[color] || ![1, 2, 4, 8, 16].includes(depth) || (color === 3 && !palette))
			throw new Error("The file is damaged: it uses an unknown kind of PNG.");
		if (header[12] !== 0)
			throw new Error("Interlaced PNG files can't be opened. Save it without interlacing first.");

		const bits = CHANNELS[color] * depth;
		const rowBytes = Math.ceil(width * bits / 8);
		const expected = (rowBytes + 1) * height;
		const data = await inflate(concat(image), expected + 1024);
		if (data.length < expected)
			throw new Error("The file is damaged: some of its image is missing.");
		unfilter(data, height, rowBytes, Math.max(1, bits >> 3));

		return { width, height, pixels: toRgba(data, { width, height, depth, color, rowBytes }, palette, transparency), chunks };
	}

	// Filters each row the way that leaves the least to compress
	function filterRows(pixels, width, height) {
		const rowBytes = width * 4;
		const out = new Uint8Array((rowBytes + 1) * height);
		const tries = [0, 1, 2, 4].map(filter => ({ filter, row: new Uint8Array(rowBytes) }));
		for (let y = 0; y < height; y++) {
			const row = y * rowBytes;
			let best = null, bestCost = Infinity;
			for (const attempt of tries) {
				let cost = 0;
				for (let i = 0; i < rowBytes && cost < bestCost; i++) {
					const a = i >= 4 ? pixels[row + i - 4] : 0;
					const b = y > 0 ? pixels[row + i - rowBytes] : 0;
					const c = y > 0 && i >= 4 ? pixels[row + i - rowBytes - 4] : 0;
					const { filter } = attempt;
					const value = pixels[row + i] - (filter === 0 ? 0 : filter === 1 ? a : filter === 2 ? b : paeth(a, b, c)) & 0xFF;
					attempt.row[i] = value;
					cost += value < 128 ? value : 256 - value;
				}
				if (cost < bestCost) {
					bestCost = cost;
					best = attempt;
				}
			}
			out[y * (rowBytes + 1)] = best.filter;
			out.set(best.row, y * (rowBytes + 1) + 1);
		}
		return out;
	}

	function chunk(type, data) {
		const head = new Uint8Array(8), tail = new Uint8Array(4);
		new DataView(head.buffer).setUint32(0, data.length);
		for (let i = 0; i < 4; i++)
			head[4 + i] = type.charCodeAt(i);
		new DataView(tail.buffer).setUint32(0, crc32(head.subarray(4), data));
		return concat([head, data, tail]);
	}

	/**
	 * Writes a PNG, as 8 bit RGBA
	 * @param {{width: number, height: number, pixels: Uint8Array, chunks?: {type: string, data: Uint8Array}[]}} image
	 * @returns {Promise<Uint8Array>}
	 */
	async function encode({ width, height, pixels, chunks = [] }) {
		const header = new Uint8Array(13);
		const view = new DataView(header.buffer);
		view.setUint32(0, width);
		view.setUint32(4, height);
		header[8] = 8;
		header[9] = 6;
		return concat([
			new Uint8Array(SIGNATURE),
			chunk("IHDR", header),
			...chunks.map(({ type, data }) => chunk(type, data)),
			chunk("IDAT", await deflate(filterRows(pixels, width, height))),
			chunk("IEND", new Uint8Array(0))
		]);
	}

	I3D.png = { decode, encode, inflate, deflate };
})(globalThis.I3D ??= {});
