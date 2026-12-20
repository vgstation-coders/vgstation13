// The dialog for a new model: made from a 2D icon state, or a plain box.
"use strict";
(function (I3D) {
	const { el, ask, showPixels, themeColor } = I3D.dom;
	const { model, sprite, render } = I3D;
	const PICTURE = 256;

	/**
	 * Asks what the new model should be
	 * @param {I3D.Editor} editor
	 * @returns {Promise<{doc: I3D.Doc, name: string}?>}
	 */
	I3D.askNewModel = async function (editor) {
		const { committed: doc, sprites } = editor;
		const { width, height } = doc;
		const fits = sprites && sprites.doc.width === width && sprites.doc.height === height;
		const states = fits ? sprites.doc.states.filter(state => model.opaqueBounds(state.images[0], width, height)) : [];
		let state = null, front = null, made = null;

		const name = el("input", { type: "text", autocomplete: "off", spellcheck: false, id: "new-name" });
		const depth = el("input", { type: "number", min: 1, max: Math.min(width, height), id: "new-depth" });
		const picture = el("canvas", { id: "new-front", width: PICTURE, height: PICTURE, tabIndex: -1 });
		const result = el("canvas", { id: "new-result" });
		const step = Math.floor(PICTURE / Math.max(width, height));

		const build = () => {
			const key = name.value;
			const empty = { ...doc, states: [] };
			if (state) {
				made = sprite.addModel(empty, key, state, { front, depth: Math.max(1, Math.min(depth.valueAsNumber || 1, width, height)) });
			} else {
				const size = Math.min(width, height);
				const inset = Math.round(size / 8);
				const deep = Math.max(1, Math.min(depth.valueAsNumber || 1, size));
				const y0 = Math.floor((size - deep) / 2);
				made = model.addBox(empty, key, {
					x0: inset, x1: width - inset, y0, y1: y0 + deep, z0: 0, z1: Math.round(height * 0.75)
				}).doc;
			}
			const shown = render.thumbnail(model.getModel(made, key), made, 200);
			showPixels(result, shown.pixels, shown.width, shown.height);
			drawPicture();
		};

		const drawPicture = () => {
			const context = picture.getContext("2d");
			context.clearRect(0, 0, PICTURE, PICTURE);
			if (!state)
				return;
			const sheet = showPixels(document.createElement("canvas"), state.images[0], width, height);
			context.imageSmoothingEnabled = false;
			context.globalAlpha = 0.35;
			context.drawImage(sheet, 0, 0, width * step, height * step);
			context.globalAlpha = 1;
			const { left, top, right, bottom } = front;
			context.drawImage(sheet, left, top, right - left, bottom - top, left * step, top * step, (right - left) * step, (bottom - top) * step);
			context.strokeStyle = themeColor("--accent");
			context.lineWidth = 2;
			context.strokeRect(left * step, top * step, (right - left) * step, (bottom - top) * step);
			context.fillStyle = themeColor("--accent");
			for (const [x, y] of [[left, (top + bottom) / 2], [right, (top + bottom) / 2], [(left + right) / 2, top], [(left + right) / 2, bottom]])
				context.fillRect(x * step - 4, y * step - 4, 8, 8);
		};

		const choose = chosen => {
			state = chosen;
			for (const tile of tiles.querySelectorAll(".tile"))
				tile.setAttribute("aria-selected", tile.state === state);
			fromSprite.hidden = !state;
			if (state) {
				front = sprite.guessFront(state.images[0], width, height);
				depth.value = sprite.guessDepth(state, front, width, height);
				name.value = state.name;
			} else {
				depth.value = Math.round(Math.min(width, height) * 0.6);
				name.value ||= "new";
			}
			build();
		};

		// Each edge of the front can be dragged
		let edge = null;
		const pointOf = event => {
			const bounds = picture.getBoundingClientRect();
			return { x: (event.clientX - bounds.left) / bounds.width * PICTURE / step, y: (event.clientY - bounds.top) / bounds.height * PICTURE / step };
		};
		const nearestEdge = ({ x, y }) => [["left", Math.abs(x - front.left)], ["right", Math.abs(x - front.right)], ["top", Math.abs(y - front.top)],
			["bottom", Math.abs(y - front.bottom)]].sort((a, b) => a[1] - b[1])[0][0];
		picture.addEventListener("pointerdown", event => {
			if (!state)
				return;
			picture.setPointerCapture(event.pointerId);
			edge = nearestEdge(pointOf(event));
		});
		picture.addEventListener("pointermove", event => {
			if (!state)
				return;
			const point = pointOf(event);
			const near = edge ?? nearestEdge(point);
			picture.style.cursor = near === "left" || near === "right" ? "ew-resize" : "ns-resize";
			if (!edge)
				return;
			const at = Math.round(edge === "left" || edge === "right" ? point.x : point.y);
			const limits = {
				left: [0, front.right - 1], right: [front.left + 1, width], top: [0, front.bottom - 1], bottom: [front.top + 1, height]
			}[edge];
			const next = Math.min(Math.max(at, limits[0]), limits[1]);
			if (next !== front[edge]) {
				front = { ...front, [edge]: next };
				build();
			}
		});
		for (const type of ["pointerup", "pointercancel"])
			picture.addEventListener(type, () => { edge = null; });
		depth.addEventListener("input", build);

		const { models } = model.index(doc);
		const items = states.map(each => ({ name: each.name, state: each })).sort((a, b) => models.has(a.name) - models.has(b.name));
		const tiles = el("div.grid");
		const search = el("input", { type: "search", placeholder: "Search by name", "aria-label": "Search by name", autocomplete: "off" });
		const showTiles = () => I3D.picker.fillList(tiles, items, search.value, item => {
			const tile = el("button.tile", {
				type: "button", title: models.has(item.name) ? `${item.name} (has a model already)` : item.name, "aria-selected": item.state === state,
				onclick: () => choose(item.state)
			}, I3D.picker.lazyPicture(() => ({ pixels: item.state.images[0], width, height })), el("span", {}, item.name || "(no name)"));
			tile.classList.toggle("is-done", models.has(item.name));
			tile.state = item.state;
			return tile;
		});
		search.addEventListener("input", showTiles);
		search.addEventListener("keydown", event => {
			if (event.key === "Enter")
				event.preventDefault();
		});

		const fromSprite = el("div", {},
			el("p", {}, "Drag the edges around just the front. Leave out any top or side that's drawn on the icon."), picture);
		const source = states.length
			? el("div.new-source", {}, el("h3", {}, `Icon states in ${sprites.name}`), search, el("div.scroll", {}, tiles),
				el("button", { type: "button", onclick: () => choose(null) }, "Use a plain box instead"))
			: el("div.new-source", {}, el("p", {}, !sprites ? "Open the 2D icon first to make a model from its art. This makes a plain box."
				: "The 2D icon's states aren't the same size as this file's, so this makes a plain box."));
		showTiles();

		const asked = ask("New model", [el("div.new-model", {}, source, fromSprite, el("div.new-settings", {},
			result,
			el("label.field", { htmlFor: "new-name" }, "Name of the icon state", name),
			el("label.field", { htmlFor: "new-depth" }, "Depth, in pixels", depth)))], {
			accept: "Add it", className: "wide",
			check: () => model.checkName(doc, name.value)
		});
		choose(items.find(item => !models.has(item.name))?.state ?? items[0]?.state ?? null);
		if (await asked !== "ok")
			return null;
		build();
		return { doc: { ...doc, states: [...doc.states, ...made.states] }, name: name.value };
	};
})(globalThis.I3D ??= {});
