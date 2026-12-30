"use strict";
const { test } = require("node:test");
const assert = require("node:assert/strict");
const { dmi, model, render, sprite, checks, paint, merge } = require("./load.js");

const SIZE = 32;
const makeBox = (x0, y0, x1, y1, z0, z1) => ({ x0, x1, y0, y1, z0, z1 });

// Numbers that look random but are the same every time
function makeRandom(seed) {
	return limit => {
		seed = Math.imul(seed ^ seed >>> 15, 0x2C1B3C6D) + 0x9E3779B9 | 0;
		return (seed >>> 8) % limit;
	};
}

function randomBox(random) {
	const span = () => {
		const size = 1 + random(19);
		const start = random(33 - size);
		return [start, start + size];
	};
	const [x0, x1] = span(), [y0, y1] = span(), [z0, z1] = span();
	return { x0, x1, y0, y1, z0, z1 };
}

function icon(left, top, right, bottom, color = [200, 100, 50, 255]) {
	const picture = paint.create(SIZE, SIZE);
	paint.rectangle(picture, left, top, right - 1, bottom - 1, color, true);
	return picture.pixels;
}

const state = (name, ...images) =>
	({ name, dirs: 1, frames: images.length, delay: images.length > 1 ? images.map(() => 2) : null, extra: [], images });
const makeDoc = (...states) => ({ ...dmi.create(SIZE, SIZE), states });
const boxOf = (doc, name = "m", number = 1) => model.getPart(doc, name, number).box;

// ---- The same cases as Icon3DTests.cs in OpenDream ----

test("a box is measured from its top and front", () => {
	const bounds = { front: { left: 4, top: 7, right: 28, bottom: 22 }, top: { left: 4, top: 12, right: 28, bottom: 26 } };
	assert.deepEqual(model.measure(bounds, SIZE, SIZE), makeBox(4, 6, 28, 20, 10, 25));
});

test("without a top, the sides give the depth", () => {
	const front = { left: 5, top: 2, right: 27, bottom: 32 };
	assert.deepEqual(model.measure({ front, side: { left: 8, top: 2, right: 24, bottom: 32 } }, SIZE, SIZE), makeBox(5, 8, 27, 24, 0, 30));
	assert.deepEqual(model.measure({ front, left: { left: 2, top: 2, right: 18, bottom: 32 } }, SIZE, SIZE), makeBox(5, 14, 27, 30, 0, 30));
});

test("fronts behind other boxes are cut out", () => {
	const desk = makeBox(2, 4, 30, 26, 0, 12), monitor = makeBox(4, 16, 28, 24, 8, 28), lamp = makeBox(10, 10, 14, 14, 12, 20);
	const boxes = [desk, monitor, lamp];
	assert.deepEqual(render.findFrontSeen(desk, boxes), [{ left: 2, right: 30, bottom: 0, top: 12 }]);
	assert.deepEqual(render.findFrontSeen(lamp, boxes), [{ left: 10, right: 14, bottom: 12, top: 20 }]);
	const pieces = render.findFrontSeen(monitor, boxes);
	for (let x = 0.5; x < 32; x++) {
		for (let z = 0.5; z < 32; z++) {
			const seen = x > 4 && x < 28 && z > 12 && z < 28 && !(x > 10 && x < 14 && z < 20);
			const found = pieces.filter(({ left, right, bottom, top }) => x > left && x < right && z > bottom && z < top).length;
			assert.equal(found, seen ? 1 : 0, `${x},${z}`);
		}
	}
});

test("boxes that cover others are found", () => {
	const random = makeRandom(13);
	let covering = 0;
	for (let i = 0; i < 20000; i++) {
		const a = randomBox(random), b = randomBox(random);
		if (checks.overlaps(a, b))
			continue;
		const within = (low, high) => low + (high - low) * random(1000) / 1000;
		const camera = { x: random(432) - 200, y: random(432) - 200, z: 40 + random(360) };
		const point = { x: within(b.x0, b.x1), y: within(b.y0, b.y1), z: within(b.z0, b.z1) };
		if (!render.isBetween(a, camera, point))
			continue;
		covering++;
		assert.ok(render.canCover(a, b, camera), JSON.stringify({ a, b, camera }));
	}
	assert.ok(covering > 100);
});

test("lines through a box are found", () => {
	const box = makeBox(10, 10, 20, 20, 5, 15);
	const isBetween = (from, to) => render.isBetween(box, { x: from[0], y: from[1], z: from[2] }, { x: to[0], y: to[1], z: to[2] });
	assert.ok(isBetween([15, -50, 10], [15, 50, 10]), "straight through");
	assert.ok(isBetween([15, -50, 60], [15, 25, 2]), "down through it");
	assert.ok(!isBetween([15, -50, 10], [15, 5, 10]), "ends in front of it");
	assert.ok(!isBetween([15, -50, 40], [15, 50, 40]), "over it");
	assert.ok(!isBetween([15, -50, 10], [15, 10, 10]), "ends on its front");
	assert.ok(!isBetween([20, -50, 10], [20, 50, 10]), "along its side");
});

// ---- Names ----

test("state names are read as the client reads them", () => {
	assert.deepEqual(model.parseName("snack front"), { model: "snack", kind: "face", face: "front", number: 1 });
	assert.deepEqual(model.parseName("vending off TOP12"), { model: "vending off", kind: "face", face: "top", number: 12 });
	assert.deepEqual(model.parseName("front2"), { model: "", kind: "face", face: "front", number: 2 });
	assert.deepEqual(model.parseName("bed rest"), { model: "bed", kind: "rest" });
	assert.deepEqual(model.parseName("shield fixed"), { model: "shield", kind: "fixed" });
	for (const name of ["snack", "snack frnt", "snack front99999999999", "bed rest2", "frontier"])
		assert.equal(model.parseName(name), null, name);
	assert.equal(model.stateName("snack", "front"), "snack front");
	assert.equal(model.stateName("", "side", 3), "side3");
});

test("states that aren't faces are kept through every edit", () => {
	const note = state("who knows", icon(0, 0, 3, 3));
	let doc = makeDoc(note, state("m front", icon(4, 4, 20, 32)), state("m top", icon(4, 8, 20, 20)), state("m front", icon(0, 0, 1, 1)));
	doc = model.setBox(doc, "m", 1, makeBox(2, 2, 10, 10, 0, 9));
	doc = model.duplicateModel(doc, "m", "n");
	doc = model.deleteModel(model.renameModel(doc, "n", "o"), "o");
	assert.ok(doc.states.includes(note));
	assert.equal(doc.states.filter(({ name }) => name === "m front").length, 2);
});

// ---- Boxes ----

const FACE_SETS = [
	["front", "side", "top"], ["front", "back", "left", "right", "top"], ["front"], ["front", "side"], ["front", "left"], ["front", "right"],
	["top"], ["side"], ["front", "back", "side", "top"], ["back"], ["front", "top"]
];

test("a box can be given any size, whatever faces it has", () => {
	const random = makeRandom(7);
	for (let i = 0; i < 600; i++) {
		const faces = FACE_SETS[i % FACE_SETS.length];
		// Faces that don't agree with each other, with holes
		let doc = makeDoc(...faces.map(face => {
			const { x0, x1, z0, z1 } = randomBox(random);
			const image = icon(x0, z0, x1, z1);
			for (let hole = 0; hole < 5; hole++)
				image[(random(32) * 32 + random(32)) * 4 + 3] = 0;
			return state(`m ${face}`, image);
		}));
		for (let step = 0; step < 3; step++) {
			const wanted = randomBox(random);
			doc = model.setBox(doc, "m", 1, wanted, { stretch: step === 1 });
			assert.deepEqual(boxOf(doc), wanted, `${faces} ${i}`);
		}
	}
});

test("painting doesn't change a box's size", () => {
	const random = makeRandom(99);
	for (let i = 0; i < 400; i++) {
		let { doc } = model.addBox(makeDoc(), "m", randomBox(random));
		if (i % 3 === 0)
			doc = model.setSharedSides(doc, "m", 1, false);
		if (i % 4 === 0)
			doc = model.removeSide(doc, "m", 1, "top");
		const before = boxOf(doc);
		for (const slot of model.SLOTS) {
			doc = model.addSide(doc, "m", 1, slot);
			const side = model.readSide(model.getPart(doc, "m", 1), slot, SIZE, SIZE);
			const pixels = new Uint8Array(side.pixels.length); // Erased
			for (let at = 0; at < pixels.length; at += 4)
				pixels.set(random(6) ? [0, 0, 0, 0] : [9, 8, 7, 255], at);
			doc = model.writeSide(doc, "m", 1, slot, 0, pixels);
			assert.deepEqual(boxOf(doc), before, slot);

			const after = model.readSide(model.getPart(doc, "m", 1), slot, SIZE, SIZE).pixels;
			for (let at = 0; at < pixels.length; at += 4)
				assert.ok(pixels[at + 3] ? after[at] === 9 && after[at + 3] === 255 : after[at + 3] <= 1, slot);
		}
	}
});

test("resizing keeps outlines, and repeats what's inside them", () => {
	const { doc } = model.addBox(makeDoc(), "m", makeBox(4, 4, 12, 12, 0, 8));
	for (const wanted of [makeBox(4, 4, 20, 20, 0, 20), makeBox(1, 1, 12, 12, 0, 5), makeBox(6, 4, 12, 9, 2, 8)]) {
		const now = model.setBox(doc, "m", 1, wanted);
		for (const slot of model.SLOTS) {
			const { width, height, pixels } = model.readSide(model.getPart(now, "m", 1), slot, SIZE, SIZE);
			for (let i = 0; i < width * height; i++) {
				const x = i % width, y = Math.floor(i / width);
				const isEdge = x === 0 || y === 0 || x === width - 1 || y === height - 1;
				assert.equal(pixels[i * 4] === 38, isEdge, `${slot} ${x},${y} of ${width} by ${height}`);
			}
		}
	}
});

test("moving a box and back changes nothing", () => {
	const { doc } = model.addBox(makeDoc(), "m", makeBox(4, 4, 12, 12, 3, 8));
	const there = model.setBox(doc, "m", 1, makeBox(9, 10, 17, 18, 5, 10));
	assert.deepEqual(model.setBox(there, "m", 1, boxOf(doc)), doc);
});

test("widening a box shows the front that its top cut off", () => {
	const front = icon(4, 10, 28, 32);
	const doc = makeDoc(state("m front", front), state("m top", icon(4, 10, 16, 20)));
	const wide = model.setBox(doc, "m", 1, { ...boxOf(doc), x1: 28 });
	assert.deepEqual(model.getPart(wide, "m", 1).faces.front.images[0], front);
});

test("sides can be shared and split again", () => {
	const side = icon(5, 6, 20, 32);
	side[(10 * SIZE + 6) * 4] = 1; // So that it isn't the same mirrored
	const doc = makeDoc(state("m front", icon(4, 6, 20, 32)), state("m top", icon(4, 12, 20, 27)), state("m side", side));
	const read = (from, slot) => model.readSide(model.getPart(from, "m", 1), slot, SIZE, SIZE);
	const split = model.setSharedSides(doc, "m", 1, false);
	assert.deepEqual(Object.keys(model.getPart(split, "m", 1).faces).sort(), ["front", "left", "right", "top"]);
	for (const slot of ["left", "right"])
		assert.deepEqual(read(split, slot), read(doc, slot));
	assert.deepEqual(read(model.setSharedSides(split, "m", 1, true), "left"), read(doc, "left"));
});

test("a new texture starts as what the game filled in", () => {
	const front = icon(4, 6, 20, 32);
	for (let i = 0; i < front.length; i += 4)
		front[i] = i % 251;
	const doc = makeDoc(state("m front", front), state("m side", icon(5, 6, 20, 32)));
	for (const slot of ["back", "top"]) {
		const before = model.readSide(model.getPart(doc, "m", 1), slot, SIZE, SIZE);
		const after = model.addSide(doc, "m", 1, slot);
		assert.ok(model.getPart(after, "m", 1).faces[slot]);
		assert.deepEqual(model.readSide(model.getPart(after, "m", 1), slot, SIZE, SIZE), before);
	}
});

test("boxes can be copied, renumbered and deleted", () => {
	let { doc } = model.addBox(makeDoc(), "m", makeBox(0, 0, 8, 8, 0, 8));
	let number;
	({ doc, number } = model.duplicateBox(doc, "m", 1));
	assert.equal(number, 2);
	assert.deepEqual(boxOf(doc, "m", 2), makeBox(8, 0, 16, 8, 0, 8));
	doc = model.renumberBox(doc, "m", 1, 2);
	assert.deepEqual(boxOf(doc, "m", 1), makeBox(8, 0, 16, 8, 0, 8));
	doc = model.renumberBox(doc, "m", 2, 5);
	doc = model.deleteBox(doc, "m", 1);
	assert.deepEqual(model.getModel(doc, "m").parts.map(part => part.number), [5]);
	assert.ok(doc.states.every(({ name }) => /^m \w+5$/.test(name)));
});

// ---- Other settings ----

test("beds, shelves and fixed models", () => {
	const { doc } = model.addBox(makeDoc(), "m", makeBox(0, 0, 8, 8, 0, 8));
	const rest = { levels: [3, 12, 25], left: 2, right: 30 };
	const shelves = model.setRest(doc, "m", rest);
	assert.deepEqual(model.readRest(model.getModel(shelves, "m").rest, SIZE, SIZE), rest);
	assert.deepEqual(model.setRest(shelves, "m", null), doc);

	// One level can be drawn as more than one row: the lowest counts
	assert.deepEqual(model.readRest(state("m rest", icon(4, 20, 28, 24)), SIZE, SIZE), { levels: [8], left: 4, right: 28 });

	for (const mark of ["fixed", "door"]) {
		const marked = model.setMark(doc, "m", mark, true);
		assert.ok(model.getModel(marked, "m")[mark]);
		assert.deepEqual(model.setMark(marked, "m", mark, false), doc);
	}
});

test("what's said about a model goes where it goes", () => {
	const names = doc => doc.states.map(({ name }) => name).sort();
	const marks = ["m rest", "m fixed", "m door"].map(name => state(name, icon(0, 20, 32, 21)));
	const doc = makeDoc(state("m front", icon(4, 4, 28, 32)), ...marks);
	assert.deepEqual(model.index(doc).others, []);
	assert.deepEqual(names(model.renameModel(doc, "m", "n")), ["n door", "n fixed", "n front", "n rest"]);
	assert.deepEqual(names(model.duplicateModel(doc, "m", "n")), [...names(doc), "n door", "n fixed", "n front", "n rest"]);
	assert.deepEqual(model.deleteModel(doc, "m").states, []);
	assert.deepEqual(merge.compare(makeDoc(), doc), { models: ["m"], states: [], different: [] });
});

test("higher icons keep what's on them on the floor", () => {
	const { doc } = model.addBox(makeDoc(), "m", makeBox(4, 6, 20, 22, 0, 30));
	const higher = dmi.raise(doc, 40);
	assert.equal(higher.height, 40);
	assert.deepEqual(boxOf(higher), boxOf(doc));
	for (const slot of model.SLOTS) {
		const [before, after] = [[doc, 32], [higher, 40]].map(([from, height]) => model.readSide(model.getPart(from, "m", 1), slot, SIZE, height));
		assert.deepEqual(after, before, slot);
	}
	assert.equal(dmi.raise(doc, 32), doc);
	assert.equal(dmi.raise({ ...doc }, 40).states[0], higher.states[0], "undo steps should share their states");
});

test("models can be added to a file with higher icons, and the other way round", () => {
	const { doc: low } = model.addBox(makeDoc(), "mine", makeBox(4, 6, 20, 22, 0, 30));
	const { doc: high } = model.addBox(dmi.create(SIZE, 40), "theirs", makeBox(0, 0, 32, 32, 0, 40));
	for (const [doc, file] of [[low, high], [high, low]]) {
		assert.ok(merge.canAdd(doc, file));
		const added = merge.add(doc, file);
		assert.equal(added.height, 40);
		assert.ok(added.states.every(({ images: [image] }) => image.length === SIZE * 40 * 4));
		assert.deepEqual([boxOf(added, "mine"), boxOf(added, "theirs")], [boxOf(low, "mine"), boxOf(high, "theirs")]);
	}
	assert.deepEqual(merge.compare(low, dmi.raise(low, 40)), { models: [], states: [], different: [] });
	assert.ok(!merge.canAdd(low, dmi.create(64, 40)));
});

test("animations show the frame the client does", () => {
	const animated = { ...state("m front", ...Array(3).fill(icon(0, 0, 1, 1))), delay: [1, 2.5, 4] };
	const shown = [0, 0.9, 1, 3.4, 3.5, 7.4, 7.5, 8.5].map(time => model.frameAt(animated, time));
	assert.deepEqual(shown, [0, 0, 1, 1, 2, 2, 0, 1]);
});

test("mistakes are found", () => {
	const texts = (doc, options) => checks.checkModel(doc, model.getModel(doc, "m"), options).map(({ text }) => text).join("\n");
	const { doc } = model.addBox(makeDoc(), "m", makeBox(4, 4, 20, 20, 0, 20));
	assert.equal(texts(doc), "");
	assert.match(texts(doc, { sprites: makeDoc(state("other", icon(0, 0, 9, 9))) }), /no "m" state/);
	assert.equal(texts(doc, { sprites: makeDoc(state("m", icon(0, 0, 9, 9))) }), "");
	assert.match(texts(model.addBox(doc, "m", makeBox(10, 10, 30, 30, 10, 30)).doc), /Boxes 1 and 2 overlap/);
	assert.match(texts(model.removeSide(model.addBox(doc, "m", makeBox(20, 4, 30, 20, 0, 9)).doc, "m", 2, "top")), /Box 2 has no top/);
	assert.match(texts(makeDoc(state("m front", icon(4, 4, 28, 32)), state("m top", icon(8, 8, 20, 20)))), /narrower than its front/);
	assert.match(texts(makeDoc(state("m front", icon(0, 0, 0, 0), icon(4, 4, 28, 32)), state("m top", icon(4, 8, 28, 20)))), /first frame of the front/);
	assert.match(texts(makeDoc(state("m front3", icon(4, 4, 28, 32)))), /Looks like an overlay/);
});

// ---- Drawing ----

test("the same pixel is found on the model as on its side", () => {
	// Every pixel of every side has its own color, so what's drawn says which one it is
	const box = makeBox(6, 5, 26, 21, 2, 25);
	let { doc } = model.addBox(makeDoc(), "m", box);
	doc = model.setSharedSides(doc, "m", 1, false);
	model.SLOTS.forEach((slot, index) => {
		const { width, height, pixels } = model.readSide(model.getPart(doc, "m", 1), slot, SIZE, SIZE);
		for (let i = 0; i < width * height; i++)
			pixels.set([index, i % width, Math.floor(i / width), 255], i * 4);
		doc = model.writeSide(doc, "m", 1, slot, 0, pixels);
	});

	const seen = new Set();
	for (const [yaw, tilt] of [[0, 40], [90, 40], [180, 40], [270, 40], [35, 60], [215, 20], [0, 90]]) {
		const target = render.createTarget(300, 300);
		const view = render.setUp(render.fitCamera([box], yaw, tilt, 300, 300, doc));
		render.draw(target, view, render.listQuads(model.getModel(doc, "m"), view.position, { width: SIZE, height: SIZE, time: 0 }), doc);
		for (let i = 0; i < 300 * 300; i += 7) {
			const found = render.pick(target, i % 300, Math.floor(i / 300));
			const [slot, u, v, alpha] = target.pixels.subarray(i * 4, i * 4 + 4);
			assert.equal(Boolean(found), alpha > 0);
			if (found) {
				assert.deepEqual([found.slot, found.u, found.v], [model.SLOTS[slot], u, v]);
				seen.add(found.slot);
			}
		}
	}
	assert.equal(seen.size, 5);
});

test("the game's camera sees what it should", () => {
	const { doc } = model.addBox(makeDoc(), "m", makeBox(4, 4, 28, 28, 0, 20));
	const slots = yaw => {
		const view = render.setUp(render.fitCamera([boxOf(doc)], yaw, render.GAME_TILT, 100, 100, doc));
		return render.listQuads(model.getModel(doc, "m"), view.position, { width: SIZE, height: SIZE, time: 0 }).map(({ slot }) => slot);
	};
	assert.deepEqual([0, 90, 180, 270].map(slots), [["front", "top"], ["left", "top"], ["back", "top"], ["right", "top"]]);
});

test("boxes in front are drawn last", () => {
	let { doc } = model.addBox(makeDoc(), "m", makeBox(4, 2, 28, 10, 0, 20));
	({ doc } = model.addBox(doc, "m", makeBox(4, 20, 28, 30, 0, 30)));
	const order = yaw => {
		const view = render.setUp(render.fitCamera([boxOf(doc)], yaw, 40, 100, 100, doc));
		const quads = render.listQuads(model.getModel(doc, "m"), view.position, { width: SIZE, height: SIZE, time: 0 });
		return [...new Set(quads.map(({ number }) => number))];
	};
	assert.deepEqual(order(0), [2, 1]);
	assert.deepEqual(order(180), [1, 2]);
});

// ---- New models ----

test("a model made from a 2D icon has its art on the front", () => {
	const image = icon(6, 4, 26, 30);
	const doc = sprite.addModel(makeDoc(), "m", state("m", image), { front: { left: 6, top: 4, right: 26, bottom: 30 } });
	assert.deepEqual(model.getPart(doc, "m", 1).faces.front.images[0], image);
	assert.deepEqual(boxOf(doc), makeBox(6, 9, 26, 23, 2, 28));
	assert.deepEqual(checks.checkModel(doc, model.getModel(doc, "m")), []);
});

test("a model made from an animated icon with directions uses them all", () => {
	const images = [1, 2].flatMap(frame => [[6, 26], [6, 26], [10, 20], [12, 22]].map(([left, right], i) => icon(left, 8, right, 32, [frame, i, 0, 255])));
	const turned = { name: "m", dirs: 4, frames: 2, delay: [3, 4], extra: [], images };
	const doc = sprite.addModel(makeDoc(), "m", turned);
	const part = model.getPart(doc, "m", 1);
	assert.deepEqual(part.box, makeBox(6, 11, 26, 21, 0, 24));
	assert.deepEqual([part.faces.front.delay, part.faces.front.frames], [[3, 4], 2]);
	const colorOf = (slot, frame) => Array.from(model.readSide(part, slot, SIZE, SIZE, { frame: () => frame }).pixels.subarray(0, 2));
	assert.deepEqual(["front", "back", "left", "right"].map(slot => colorOf(slot, 1)), [[2, 0], [2, 1], [2, 2], [2, 3]]);
});

// ---- Several models at once, and adding them to a file ----

test("finds the other states of an object, but not its overlays", () => {
	const full = icon(4, 2, 28, 32), panel = icon(10, 10, 16, 16);
	const states = ["snack", "snack-off", "snack-broken", "snack-vend2", "snackbar", "snack-fancy", "other-off"].map(name => state(name, full));
	states.push(state("snack-panel", panel), state("snack-on", panel), state("", full));
	const related = name => sprite.findRelated(states, states.find(each => each.name === name), SIZE, SIZE).map(each => each.name);
	assert.deepEqual(related("snack"), ["snack-off", "snack-broken", "snack-vend2"]);
	assert.deepEqual(related("snack-off"), ["snack", "snack-broken", "snack-vend2"]);
	assert.deepEqual(related("other-off"), []);
	assert.deepEqual(related(""), []);
});

test("states with the same front and depth make boxes of the same size", () => {
	const front = { left: 4, top: 6, right: 26, bottom: 32 };
	let doc = dmi.create(SIZE, SIZE);
	for (const [name, image] of [["m", icon(4, 2, 28, 32)], ["m-off", icon(6, 8, 20, 30)], ["m-broken", icon(0, 0, 32, 32)]])
		doc = sprite.addModel(doc, name, state(name, image), { front, depth: 14 });
	for (const name of ["m", "m-off", "m-broken"])
		assert.deepEqual(boxOf(doc, name), makeBox(4, 9, 26, 23, 0, 26), name);
});

test("adding to a file keeps what's in it, and replaces whole models", () => {
	const one = icon(0, 0, 8, 8), two = icon(0, 0, 9, 9);
	const file = { ...makeDoc(state("a front", one), state("b front", one), state("b rest", one), state("b top2", one), state("odd", one), state("a top", one)),
		head: [["version", "4.0"], ["future", "1"]] };
	const doc = makeDoc(state("b front", two), state("c front", two));
	assert.deepEqual(merge.compare(doc, file), { models: ["a"], states: ["odd"], different: ["b"] });

	const added = merge.add(doc, file);
	assert.deepEqual(added.states.map(({ name }) => name), ["a front", "a top", "b front", "odd", "c front"]);
	assert.equal(added.states[2].images[0], two);
	assert.equal(added.head, file.head);
	assert.deepEqual(merge.compare(added, file), { models: [], states: [], different: ["b"] });
	assert.deepEqual(merge.compare(file, makeDoc(...file.states.map(each => ({ ...each, images: each.images.map(image => image.slice()) })))),
		{ models: [], states: [], different: [] });
	assert.equal(merge.add(makeDoc(), file), file);
});
