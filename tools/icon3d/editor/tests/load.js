// Loads the editor's scripts that don't need a page, the way index.html does
"use strict";
for (const name of ["png", "dmi", "model", "render", "paint", "sprite", "checks", "merge"])
	require(`../js/${name}.js`);
module.exports = globalThis.I3D;
