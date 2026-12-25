"use strict";
const { test } = require("node:test");
const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const { dmi, png } = require("./load.js");

const root = path.join(__dirname, "../../../..");

function find(folder, matches) {
	return fs.readdirSync(path.join(root, folder), { recursive: true }).filter(matches).map(file => path.join(root, folder, file));
}

const sameBytes = (a, b) => Buffer.compare(a, b) === 0;

// Writes a document and reads it back, and makes sure that nothing changed
async function checkRoundTrip(file) {
	const before = await dmi.read(new Uint8Array(fs.readFileSync(file)));
	const after = await dmi.read(await dmi.write(before));
	assert.deepEqual([after.width, after.height, after.head], [before.width, before.height, before.head], file);
	assert.equal(after.states.length, before.states.length, file);
	before.states.forEach((state, i) => {
		const { images, ...settings } = state;
		const { images: afterImages, ...afterSettings } = after.states[i];
		assert.deepEqual(afterSettings, settings, file);
		assert.ok(images.length === afterImages.length && images.every((image, j) => sameBytes(image, afterImages[j])),
			`${file}: the pixels of "${state.name}" changed`);
	});
	assert.deepEqual(after.chunks, before.chunks, file);
}

test("every 3D DMI in the repository survives being saved", async () => {
	const files = ["icons", "goon", "maps"].flatMap(folder => find(folder, file => file.endsWith(".3d.dmi")));
	assert.ok(files.length >= 200, `only found ${files.length}`);
	await Promise.all(files.map(checkRoundTrip));
});

test("2D DMIs of every kind survive being saved", async () => {
	// Big ones, and the first of each kind of image and setting: palettes, grayscale, hotspots, movement states
	const files = [
		"icons/effects/352x352.dmi", "icons/mob/mob.dmi", "icons/obj/items.dmi", "icons/obj/vending.dmi", "icons/obj/doors/Doorglass.dmi",
		"icons/barsigns.dmi", "icons/lamprey.dmi", "icons/chat_icons.dmi", "icons/fence-ew.dmi", "icons/minimap.dmi",
		"icons/policetape.dmi", "icons/effects/chemsmoke.dmi", "icons/misc/static.dmi", "icons/jointon.dmi",
		"icons/obj/flora/universal_spawner.dmi", "icons/obj/zap.dmi"
	].map(file => path.join(root, file)).filter(file => fs.existsSync(file));
	assert.ok(files.length >= 12);
	await Promise.all(files.map(checkRoundTrip));
});

test("settings this editor doesn't know are kept", async () => {
	const icon = new Uint8Array(4 * 4 * 4).fill(200);
	const doc = {
		...dmi.create(4, 4),
		states: [
			{ name: "a front", dirs: 1, frames: 2, delay: [1.5, 2], extra: [["loop", "3"], ["rewind", "1"], ["new thing", "7,8"]], images: [icon, icon] },
			{ name: "nobody knows", dirs: 4, frames: 1, delay: null, extra: [["hotspot", "1,2,1"]], images: [icon, icon, icon, icon] },
			{ name: "a front", dirs: 1, frames: 1, delay: null, extra: [], images: [icon] }
		],
		chunks: [{ type: "teXt", data: new Uint8Array([1, 2, 3]) }]
	};
	const { columns, ...after } = await dmi.read(await dmi.write(doc));
	const { columns: before, ...expected } = doc;
	assert.deepEqual(after, expected);
});

test("an invisible pixel keeps its color", async () => {
	const pixels = new Uint8Array([12, 34, 56, 0, 78, 90, 12, 1]);
	assert.deepEqual((await png.decode(await png.encode({ width: 2, height: 1, pixels }))).pixels, pixels);
});

test("damaged files are refused with a message", async () => {
	const good = await dmi.write({ ...dmi.create(32, 32), states: [
		{ name: "a", dirs: 1, frames: 1, delay: null, extra: [], images: [new Uint8Array(32 * 32 * 4)] }
	] });
	await assert.rejects(dmi.read(new Uint8Array(0)), /isn't a DMI/);
	await assert.rejects(dmi.read(new TextEncoder().encode("hello".repeat(20))), /isn't a DMI/);
	await assert.rejects(dmi.read(good.subarray(0, good.length - 40)), /cut short|no image/);

	const huge = good.slice();
	new DataView(huge.buffer).setUint32(16, 1 << 30);
	await assert.rejects(dmi.read(huge), /too large/);

	const icon = new Uint8Array(4);
	const crowded = { name: "a", dirs: 1, frames: 90000, delay: null, extra: [], images: Array(90000).fill(icon) };
	await assert.rejects(dmi.read(await dmi.write({ ...dmi.create(1, 1), states: [crowded, crowded, crowded] })), /too many icons/);

	// Each byte changed in turn: it can fail, but only with a message, and it can't hang
	for (let i = 8; i < good.length; i++) {
		const bad = good.slice();
		bad[i] ^= 0xFF;
		await dmi.read(bad).catch(error => assert.ok(error instanceof Error && error.constructor === Error, `${i}: ${error.stack}`));
	}
});
