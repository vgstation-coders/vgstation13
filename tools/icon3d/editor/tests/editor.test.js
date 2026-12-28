"use strict";
const { test } = require("node:test");
const assert = require("node:assert/strict");
const { dmi, model } = require("./load.js");
globalThis.requestAnimationFrame = () => 1; // Nothing is drawn here
require("../js/ui/editor.js");

const state = (name, height) => ({ name, dirs: 1, frames: 1, delay: null, extra: [], images: [new Uint8Array(32 * height * 4).fill(255)] });
const makeFile = (name, height, ...names) => ({ name, handle: null, doc: { ...dmi.create(32, height), states: names.map(each => state(each, height)) } });

function openPair(icon, file) {
	const editor = new globalThis.I3D.Editor();
	editor.open(file.doc, file);
	editor.sprites = icon;
	return editor;
}

test("another 3D file doesn't keep the 2D icon of the one before", () => {
	const icon = makeFile("vending.dmi", 32, "snack");
	const editor = openPair(icon, makeFile("vending.3d.dmi", 32, "snack front"));
	assert.equal(editor.sprites, icon);

	const again = makeFile("Vending.3d.dmi", 32, "snack front");
	editor.open(again.doc, again);
	assert.equal(editor.sprites, icon, "it's still the icon of a file by the same name");

	const other = makeFile("computer.3d.dmi", 32, "arcade front");
	editor.open(other.doc, other);
	assert.equal(editor.sprites, null);
	assert.equal(editor.spriteOf("snack"), null);
});

test("a 2D icon is made as high as the 3D file's icons", () => {
	const icon = makeFile("door.dmi", 32, "shut");
	const editor = openPair(icon, makeFile("door.3d.dmi", 40, "shut front"));
	assert.equal(editor.sprites.doc.height, 40);
	assert.equal(editor.sprites, editor.sprites, "panels go by whether it's another one");
	assert.deepEqual(model.opaqueBounds(editor.spriteOf("shut"), 32, 40), { left: 0, top: 8, right: 32, bottom: 40 });

	const low = makeFile("door.3d.dmi", 32, "shut front");
	editor.open(low.doc, low);
	assert.equal(editor.sprites, icon);
});
