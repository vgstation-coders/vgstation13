// Reads and writes DMI files: a PNG with every icon in a grid, and a text chunk that says which icon is which.
//
// An open file is a "document". Documents, their states and their images are never changed in place: an edit makes a new
// document that shares whatever stayed the same. That makes undo a list of earlier documents.
"use strict";
(function (I3D) {
	const MAX_ICON = 2048;
	const MAX_ICONS = 200000;
	const MAX_TEXT = 32 * 1024 * 1024;

	/**
	 * @typedef {object} State An icon state
	 * @property {string} name
	 * @property {number} dirs 1, 4 or 8
	 * @property {number} frames
	 * @property {number[]?} delay How long each frame lasts, in tenths of a second
	 * @property {string[][]} extra Its other settings, such as loop and rewind, as they were written
	 * @property {Uint8Array[]} images RGBA pixels: every direction of the first frame, then of the second, and so on
	 */

	/**
	 * @typedef {object} Doc
	 * @property {number} width The width of each icon
	 * @property {number} height The height of each icon
	 * @property {State[]} states
	 * @property {string[][]} head The settings before the first state, other than the size
	 * @property {{type: string, data: Uint8Array}[]} chunks The file's other PNG chunks
	 * @property {number} columns How many icons wide the sheet was, 0 for a new one
	 * @property {boolean} isOld Whether its description wasn't UTF-8
	 */

	/** @returns {Doc} */
	function create(width, height) {
		return { width, height, states: [], head: [["version", "4.0"]], chunks: [], columns: 0, isOld: false };
	}

	const KEYWORD = new TextEncoder().encode("Description\0");

	function isDescription({ type, data }) {
		return (type === "zTXt" || type === "tEXt") && KEYWORD.every((byte, i) => data[i] === byte);
	}

	// Old files can hold names that aren't UTF-8. Each of their bytes is kept as one character.
	function decodeText(bytes) {
		try {
			return { text: new TextDecoder("utf-8", { fatal: true }).decode(bytes), isOld: false };
		} catch {
			return { text: Array.from(bytes, byte => String.fromCharCode(byte)).join(""), isOld: true };
		}
	}

	function encodeText(text, isOld) {
		return isOld && !/[^\x00-\xFF]/.test(text)
			? Uint8Array.from(text, letter => letter.charCodeAt(0))
			: new TextEncoder().encode(text);
	}

	function parseCount(value, what) {
		const count = Number(value);
		if (!Number.isInteger(count) || count < 1 || count > 100000)
			throw new Error(`The file's description is damaged: "${value}" isn't a number of ${what}.`);
		return count;
	}

	function parseDescription(text) {
		const description = { width: 32, height: 32, head: [], states: [] };
		let state = null;
		for (const line of text.split("\n")) {
			if (line.startsWith("#") || !line.trim())
				continue;
			const equals = line.indexOf("=");
			if (equals === -1)
				throw new Error(`The file's description is damaged at "${line.trim().slice(0, 60)}".`);

			const key = line.slice(0, equals).trim();
			const value = line.slice(equals + 1).trim();
			if (key === "state") {
				if (value.length < 2 || !value.startsWith('"') || !value.endsWith('"'))
					throw new Error("The file's description is damaged: a state has no name.");
				state = { name: value.slice(1, -1), dirs: 1, frames: 1, delay: null, extra: [], images: [] };
				description.states.push(state);
			} else if (!state) {
				if (key === "width" || key === "height")
					description[key] = parseCount(value, "pixels");
				else
					description.head.push([key, value]);
			} else if (key === "dirs" || key === "frames") {
				state[key] = parseCount(value, key);
			} else if (key === "delay") {
				state.delay = value.split(",").map(Number);
				if (state.delay.some(delay => !Number.isFinite(delay)))
					throw new Error(`The file's description is damaged: "${state.name}" has a delay that isn't a number.`);
			} else {
				state.extra.push([key, value]);
			}
		}
		return description;
	}

	function copyIcon(from, fromWidth, fromX, fromY, to, toWidth, toX, toY, width, height) {
		for (let y = 0; y < height; y++) {
			const start = ((fromY + y) * fromWidth + fromX) * 4;
			to.set(from.subarray(start, start + width * 4), ((toY + y) * toWidth + toX) * 4);
		}
	}

	/**
	 * Reads a DMI. A PNG without a description is a single icon state without a name.
	 * @param {Uint8Array} bytes
	 * @returns {Promise<Doc>}
	 */
	async function read(bytes) {
		const image = await I3D.png.decode(bytes);
		const found = image.chunks.find(isDescription);
		const { text, isOld } = !found ? { text: null, isOld: false } : decodeText(found.type === "zTXt"
			? await I3D.png.inflate(found.data.subarray(KEYWORD.length + 1), MAX_TEXT)
			: found.data.subarray(KEYWORD.length));
		const description = text === null ? {
			width: image.width, height: image.height, head: [["version", "4.0"]],
			states: [{ name: "", dirs: 1, frames: 1, delay: null, extra: [], images: [] }]
		} : parseDescription(text);
		const { width, height, states } = description;
		if (width > MAX_ICON || height > MAX_ICON)
			throw new Error(`Icons of ${width} by ${height} pixels are too large.`);

		const columns = Math.floor(image.width / width);
		const room = columns * Math.floor(image.height / height);
		const needed = states.reduce((sum, state) => sum + state.dirs * state.frames, 0);
		if (needed > MAX_ICONS)
			throw new Error(`The file has too many icons: ${needed}.`);
		if (needed > room)
			throw new Error(`The file is damaged: it lists ${needed} icons, but its image only has room for ${room}.`);

		let index = 0;
		for (const state of states) {
			for (let i = 0; i < state.dirs * state.frames; i++, index++) {
				const icon = new Uint8Array(width * height * 4);
				copyIcon(image.pixels, image.width, index % columns * width, Math.floor(index / columns) * height, icon, width, 0, 0,
					width, height);
				state.images.push(icon);
			}
		}

		// A lowercase last letter means that a chunk still holds after the image is edited
		const chunks = image.chunks.filter(other => !isDescription(other) && /[a-z]$/.test(other.type));
		return { width, height, states, head: description.head, chunks, columns, isOld };
	}

	function describe(doc) {
		const lines = ["# BEGIN DMI"];
		const head = doc.head.some(([key]) => key === "version") ? doc.head : [["version", "4.0"], ...doc.head];
		for (const [key, value] of head)
			lines.push(key === "version" ? `${key} = ${value}` : `\t${key} = ${value}`);
		lines.push(`\twidth = ${doc.width}`, `\theight = ${doc.height}`);
		for (const state of doc.states) {
			lines.push(`state = "${state.name}"`, `\tdirs = ${state.dirs}`, `\tframes = ${state.frames}`);
			if (state.delay)
				lines.push(`\tdelay = ${state.delay.join(",")}`);
			for (const [key, value] of state.extra)
				lines.push(`\t${key} = ${value}`);
		}
		lines.push("# END DMI", "");
		return lines.join("\n");
	}

	/**
	 * Writes a DMI
	 * @param {Doc} doc
	 * @returns {Promise<Uint8Array>}
	 */
	async function write(doc) {
		const { width, height } = doc;
		const icons = doc.states.flatMap(state => state.images);
		// As wide as it was, for a smaller change to the file, unless that leaves it long and thin
		const square = Math.max(1, Math.ceil(Math.sqrt(icons.length)));
		const rowsBefore = doc.columns ? Math.ceil(icons.length / doc.columns) : 0;
		const columns = rowsBefore && rowsBefore <= doc.columns * 2 + 1 && doc.columns <= square * 2 ? doc.columns : square;
		const rows = Math.max(1, Math.ceil(icons.length / columns));
		const pixels = new Uint8Array(columns * width * rows * height * 4);
		icons.forEach((icon, i) => copyIcon(icon, width, 0, 0, pixels, columns * width, i % columns * width,
			Math.floor(i / columns) * height, width, height));

		const body = await I3D.png.deflate(encodeText(describe(doc), doc.isOld));
		const description = new Uint8Array(KEYWORD.length + 1 + body.length); // The byte between them is the compression: 0
		description.set(KEYWORD);
		description.set(body, KEYWORD.length + 1);

		return I3D.png.encode({
			width: columns * width, height: rows * height, pixels,
			chunks: [{ type: "zTXt", data: description }, ...doc.chunks]
		});
	}

	/** What the 3D file of a 2D one is called */
	const name3D = name => name.replace(/(\.3d)?\.(dmi|png)$/i, "") + ".3d.dmi";

	const raisedStates = new WeakMap();

	/**
	 * Makes a document's icons higher, with what's on them still at the bottom: that's the floor
	 * @returns {Doc} The same one if it's that high already
	 */
	function raise(doc, height) {
		if (doc.height >= height)
			return doc;
		const start = doc.width * (height - doc.height) * 4;
		const states = doc.states.map(state => {
			let raised = raisedStates.get(state); // Undo steps share most of their states, and have to go on doing so
			if (raised?.height !== height) {
				raised = { height, state: { ...state, images: state.images.map(image => {
					const higher = new Uint8Array(doc.width * height * 4);
					higher.set(image, start);
					return higher;
				}) } };
				raisedStates.set(state, raised);
			}
			return raised.state;
		});
		return { ...doc, height, states };
	}

	I3D.dmi = { create, read, write, raise, name3D };
})(globalThis.I3D ??= {});
