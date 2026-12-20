// The 3D view: turning the model around, moving and resizing boxes by their handles, and painting on them.
"use strict";
(function (I3D) {
	const { $, iconButton, button, themeColor } = I3D.dom;
	const { render, model } = I3D;

	const MAX_PIXELS = 1200 * 900; // More than this would be slow to draw
	const HEADINGS = ["north", "east", "south", "west"];
	const HANDLE_REACH = 11; // How far from a handle still takes hold of it, in screen pixels

	// Which way each handle goes, and the edge of the box that it moves
	const AXES = [
		{ low: "x0", high: "x1", step: [1, 0, 0], color: "--axis-x" },
		{ low: "y0", high: "y1", step: [0, 1, 0], color: "--axis-y" },
		{ low: "z0", high: "z1", step: [0, 0, 1], color: "--axis-z" }
	];

	class Preview {
		#editor;
		#painter;
		#canvas = $("preview");
		#context = this.#canvas.getContext("2d");
		#sheet = document.createElement("canvas"); // The model alone, before it's put over the floor
		#target = null;
		#view = null;
		#scale = 1; // Canvas pixels for each CSS pixel
		#camera = { yaw: 0, tilt: render.GAME_TILT, zoom: 8, pan: { x: 0, y: 0 } };
		#focus = { x: 16, y: 16, z: 8 };
		#fitted = null; // What the camera was last fitted to
		#drag = null;
		#hover = null;
		#isPlaying = true;
		#started = performance.now();
		#overlay = null; // What's shown on top of the model: {name, model} or {name, image}
		mode = "move";

		constructor(editor, painter) {
			this.#editor = editor;
			this.#painter = painter;
			const tools = [["move", "move", "Move the box (1)"], ["resize", "resize", "Resize the box (2)"], ["paint", "pencil", "Paint on the model (3)"]];
			$("preview-modes").append(...tools.map(([mode, icon, title]) =>
				iconButton(icon, title, () => this.setMode(mode), { id: `mode-${mode}` })));
			$("preview-views").append(
				iconButton("turnLeft", "Turn the camera left", () => this.#turn(-1)),
				button("Game view", () => this.gameView(), { id: "game-view", title: "See it at the angle of the game's camera (G)" }),
				iconButton("turnRight", "Turn the camera right", () => this.#turn(1)),
				iconButton("fit", "Fit the model in the view (0)", () => this.fit()));
			$("preview-extras").append(
				button("Overlay…", () => this.#pickOverlay(), { id: "show-overlay", title: "See a screen, light or panel on top of the model" }),
				iconButton("pause", "Pause the animation (P)", () => this.togglePlay(), { id: "play" }));

			const canvas = this.#canvas;
			canvas.addEventListener("pointerdown", event => this.#press(event));
			canvas.addEventListener("pointermove", event => this.#move(event));
			canvas.addEventListener("pointerup", event => this.#release(event, true));
			canvas.addEventListener("pointercancel", event => this.#release(event, false));
			canvas.addEventListener("pointerleave", () => { this.#hover = null; editor.refresh(); });
			canvas.addEventListener("contextmenu", event => event.preventDefault());
			canvas.addEventListener("wheel", event => {
				event.preventDefault();
				this.#camera.zoom = Math.min(Math.max(this.#camera.zoom * Math.exp(-event.deltaY * 0.0015), 0.5), 60);
				editor.refresh();
			}, { passive: false });
			new ResizeObserver(() => { this.#fitted = null; editor.refresh(); }).observe(canvas);
			this.#tick();
		}

		// ---- The camera ----

		get #isGameView() {
			return this.#camera.tilt === render.GAME_TILT && this.#camera.yaw % 90 === 0;
		}

		gameView() {
			this.#camera = { ...this.#camera, tilt: render.GAME_TILT, yaw: Math.round(this.#camera.yaw / 90) * 90 % 360 };
			this.fit();
		}

		#turn(quarters) {
			this.#camera.yaw = ((Math.round(this.#camera.yaw / 90) + quarters) * 90 + 360) % 360;
			this.fit();
		}

		fit() {
			this.#fitted = null;
			this.#editor.refresh();
		}

		#boxes() {
			const { model, base } = this.#editor;
			return [...model?.parts ?? [], ...base?.parts ?? []].map(({ box }) => box);
		}

		#fitCamera(width, height) {
			const boxes = this.#boxes();
			const { doc, selection } = this.#editor;
			const fitted = `${selection.model} ${this.#editor.base?.name}`;
			if (this.#fitted === fitted)
				return;
			this.#fitted = fitted;
			// Small enough to still fit when it's turned
			const zoom = Math.min(...[[0, render.GAME_TILT], [90, render.GAME_TILT], [45, 45], [45, 80]].map(([yaw, tilt]) =>
				render.fitCamera(boxes, yaw, tilt, Math.max(width - 70, 50), Math.max(height - 100, 50), doc, 14).zoom));
			const middle = (low, high, all) => boxes.length
				? (Math.min(...boxes.map(box => box[low])) + Math.max(...boxes.map(box => box[high]))) / 2 : all / 2;
			this.#camera = { ...this.#camera, zoom, pan: { x: 0, y: -8 } };
			this.#focus = { x: middle("x0", "x1", doc.width), y: middle("y0", "y1", doc.width), z: middle("z0", "z1", 0) };
		}

		// ---- Animation ----

		togglePlay() {
			this.#isPlaying = !this.#isPlaying;
			this.#editor.refresh();
		}

		pause() {
			if (this.#isPlaying)
				this.togglePlay();
		}

		get #isAnimated() {
			const { model, base } = this.#editor;
			return [model, base, this.#overlay?.model].some(shown =>
				shown?.parts.some(({ faces }) => Object.values(faces).some(state => state.frames > 1)));
		}

		// In tenths of a second. Paused, it's when the selected frame shows.
		get #time() {
			if (this.#isPlaying)
				return (performance.now() - this.#started) / 100;
			const { part, selection } = this.#editor;
			const face = part && model.faceOf(part, selection.slot);
			const delay = face && part.faces[face].delay || [];
			return delay.slice(0, selection.frame).reduce((sum, each) => sum + each, 0) + 0.001;
		}

		#tick() {
			let last = 0;
			const next = now => {
				if (this.#isPlaying && now - last > 45 && this.#editor.doc && this.#isAnimated && !document.hidden) {
					last = now;
					this.render();
				}
				requestAnimationFrame(next);
			};
			requestAnimationFrame(next);
		}

		// ---- Overlays ----

		async #pickOverlay() {
			const { doc, sprites, otherFile, selection } = this.#editor;
			const groups = [{
				title: `3D models in ${this.#editor.file.name}`,
				items: [...model.index(doc).models.values()].filter(({ name }) => name !== selection.model)
					.map(shown => ({ name: shown.name, model: shown, doc }))
			}];
			if (otherFile)
				groups.push({ title: `3D models in ${otherFile.name}`, items: [...model.index(otherFile.doc).models.values()].map(shown => ({ name: shown.name, model: shown, doc: otherFile.doc })) });
			if (sprites)
				groups.push({ title: `2D icons in ${sprites.name}, painted on the front`, items: sprites.doc.states.map(state => ({ name: state.name, image: state.images[0], doc: sprites.doc })) });
			const picked = await I3D.picker.pick("Show on top of the model", groups, this.#overlay && "No overlay");
			if (picked === undefined)
				return;
			this.#overlay = picked;
			this.#editor.refresh();
		}

		// ---- Drawing ----

		render() {
			const { doc, model: shown, base, selection } = this.#editor;
			const canvas = this.#canvas;
			if (!doc || !canvas.clientWidth)
				return;

			const width = canvas.clientWidth, height = canvas.clientHeight;
			this.#scale = Math.min(devicePixelRatio || 1, Math.sqrt(MAX_PIXELS / (width * height)));
			const pixelWidth = Math.round(width * this.#scale), pixelHeight = Math.round(height * this.#scale);
			if (this.#target?.width !== pixelWidth || this.#target.height !== pixelHeight) {
				canvas.width = this.#sheet.width = pixelWidth;
				canvas.height = this.#sheet.height = pixelHeight;
				this.#target = render.createTarget(pixelWidth, pixelHeight);
			}
			this.#fitCamera(width, height);

			const target = this.#target;
			const view = this.#view = this.#setUpView();
			render.clear(target);
			if (shown) {
				const options = { width: doc.width, height: doc.height, time: this.#time };
				if (base) {
					render.draw(target, view, render.listQuads(base, view.position, { ...options, sprite: this.#baseSprite() }), doc);
					render.draw(target, view, render.listQuads(shown, view.position, { ...options, base }), doc);
				} else {
					render.draw(target, view, render.listQuads(shown, view.position, { ...options, sprite: this.#editor.spriteOf(selection.model) }), doc);
				}
				this.#drawOverlay(target, view, shown, options);
			}

			const context = this.#context;
			context.setTransform(1, 0, 0, 1, 0, 0);
			context.clearRect(0, 0, pixelWidth, pixelHeight);
			context.setTransform(this.#scale, 0, 0, this.#scale, 0, 0);
			this.#drawFloor(context, doc);
			context.setTransform(1, 0, 0, 1, 0, 0);
			const sheet = this.#sheet.getContext("2d");
			sheet.putImageData(new ImageData(target.pixels, pixelWidth, pixelHeight), 0, 0);
			context.drawImage(this.#sheet, 0, 0);
			context.setTransform(this.#scale, 0, 0, this.#scale, 0, 0);
			this.#drawRest(context, doc, shown);
			this.#drawHandles(context);
			this.#showControls();
		}

		#baseSprite() {
			const { bases, selection, base } = this.#editor;
			return bases.get(selection.model)?.isOther ? null : this.#editor.spriteOf(base.name);
		}

		#drawOverlay(target, view, shown, options) {
			const overlay = this.#overlay;
			if (!overlay || overlay.doc.width !== options.width || overlay.doc.height !== options.height)
				return;
			// It can have been edited since it was picked
			const now = overlay.model && (model.getModel(this.#editor.doc, overlay.name) ?? overlay.model);
			render.draw(target, view, overlay.image ? render.listOverlayQuads(shown, overlay.image, view.position, options.height)
				: render.listQuads(now, view.position, { ...options, base: shown }), options, false);
		}

		#setUpView() {
			const { yaw, tilt, zoom, pan } = this.#camera;
			const { doc } = this.#editor;
			const target = { x: doc.width / 2, y: Math.min(doc.width, doc.height) / 2 };
			const options = { yaw, tilt, zoom: zoom * this.#scale, target, center: { x: 0, y: 0 } };
			const middle = render.setUp(options).project(this.#focus.x, this.#focus.y, this.#focus.z);
			return render.setUp({
				...options,
				center: { x: (this.#canvas.clientWidth / 2 + pan.x) * this.#scale - middle.x, y: (this.#canvas.clientHeight / 2 + pan.y) * this.#scale - middle.y }
			});
		}

		// Where a point of the model is, in CSS pixels
		#project(x, y, z) {
			const point = this.#view.project(x, y, z);
			return point && { x: point.x / this.#scale, y: point.y / this.#scale };
		}

		#line(context, from, to) {
			const a = this.#project(...from), b = this.#project(...to);
			if (!a || !b)
				return;
			context.beginPath();
			context.moveTo(a.x, a.y);
			context.lineTo(b.x, b.y);
			context.stroke();
		}

		#drawFloor(context, doc) {
			const depth = Math.min(doc.width, doc.height);
			context.lineWidth = 1;
			for (let at = 0; at <= Math.max(doc.width, depth); at += 4) {
				context.strokeStyle = themeColor(at % render.TILE === 0 ? "--floor-strong" : "--floor");
				if (at <= doc.width)
					this.#line(context, [at, 0, 0], [at, depth, 0]);
				if (at <= depth)
					this.#line(context, [0, at, 0], [doc.width, at, 0]);
			}
			const label = this.#project(doc.width / 2, -3, 0);
			if (label) {
				context.fillStyle = themeColor("--ink");
				context.font = "12px system-ui, sans-serif";
				context.textAlign = "center";
				context.textBaseline = "middle";
				context.fillText("Front", label.x, label.y);
			}
		}

		#drawRest(context, doc, shown) {
			const rest = shown?.rest && model.readRest(shown.rest, doc.width, doc.height);
			if (!rest || $("tab-model").getAttribute("aria-selected") !== "true")
				return;
			context.strokeStyle = themeColor("--accent");
			context.setLineDash([5, 4]);
			for (const z of rest.levels) {
				const depth = Math.min(doc.width, doc.height);
				const corners = [[rest.left, 0, z], [rest.right, 0, z], [rest.right, depth, z], [rest.left, depth, z]];
				corners.forEach((corner, i) => this.#line(context, corner, corners[(i + 1) % 4]));
			}
			context.setLineDash([]);
		}

		// ---- Handles ----

		get #canEditBox() {
			return this.mode !== "paint" && this.#editor.part && !this.#editor.basePart;
		}

		// Each handle: where it is, what it does, and how far a pixel of the box is on the screen
		#handles() {
			if (!this.#canEditBox)
				return [];
			const { x0, x1, y0, y1, z0, z1 } = this.#editor.box;
			const middle = [(x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2];
			const beside = x0 + (x1 - x0) * 0.8;

			// Up and back are the same way on the screen from in front, so those handles start at different places
			const starts = this.mode === "move" ? [["x1", 1, [x1, y0, middle[2]]], ["y0", -1, [middle[0], y0, z0]], ["z1", 1, [middle[0], middle[1], z1]]] : [
				["x0", -1, [x0, y0, middle[2]]], ["x1", 1, [x1, y0, middle[2]]],
				["y0", -1, [beside, y0, middle[2]]], ["y1", 1, [beside, y1, z1]],
				["z0", -1, [middle[0], y0, z0]], ["z1", 1, [middle[0], middle[1], z1]]
			];
			const handles = [];
			AXES.forEach(({ low, high, step, color }, index) => {
				for (const [edge, direction, from] of starts) {
					if (edge !== low && edge !== high)
						continue;
					const at = this.#project(...from);
					const next = this.#project(...from.map((value, i) => value + step[i]));
					if (!at || !next)
						continue;
					const along = { x: next.x - at.x, y: next.y - at.y };
					const length = Math.hypot(along.x, along.y);
					if (length < 0.15 * this.#camera.zoom) // Pointing at the camera
						continue;
					const reach = this.mode === "move" ? 38 : 16;
					handles.push({
						edge, index, along, length, color, from: at,
						at: { x: at.x + along.x / length * reach * direction, y: at.y + along.y / length * reach * direction }
					});
				}
			});
			return handles;
		}

		#handleAt(point) {
			let best = null, bestDistance = HANDLE_REACH;
			for (const handle of this.#handles()) {
				const distance = Math.hypot(handle.at.x - point.x, handle.at.y - point.y);
				if (distance < bestDistance)
					[best, bestDistance] = [handle, distance];
			}
			return best;
		}

		#drawHandles(context) {
			const { box, numbers } = this.#editor;
			if (!box)
				return;
			context.lineWidth = 1.5;
			context.strokeStyle = themeColor("--accent");
			if (numbers.length > 1 || this.mode !== "paint") {
				const { x0, x1, y0, y1, z0, z1 } = box;
				for (const [a, b] of [[x0, y0], [x1, y0], [x1, y1], [x0, y1]].map((corner, i, all) => [corner, all[(i + 1) % 4]])) {
					this.#line(context, [...a, z0], [...b, z0]);
					this.#line(context, [...a, z1], [...b, z1]);
					this.#line(context, [...a, z0], [...a, z1]);
				}
			}

			const held = this.#drag?.handle ?? this.#hover;
			for (const { at, from, edge, color } of this.#handles()) {
				const stem = new Path2D(), head = new Path2D();
				stem.moveTo(from.x, from.y);
				stem.lineTo(at.x, at.y);
				if (this.mode === "move") {
					const angle = Math.atan2(at.y - from.y, at.x - from.x);
					const tip = (turn, distance) => [at.x + Math.cos(angle + turn) * distance, at.y + Math.sin(angle + turn) * distance];
					head.moveTo(...tip(0, 11));
					head.lineTo(...tip(2.3, 10));
					head.lineTo(...tip(-2.3, 10));
					head.closePath();
				} else {
					head.rect(at.x - 5, at.y - 5, 10, 10);
				}

				// Outlined, to show up on any art
				context.strokeStyle = themeColor("--panel");
				context.lineWidth = 7;
				context.stroke(stem);
				context.lineWidth = 4;
				context.stroke(head);
				context.strokeStyle = context.fillStyle = themeColor(held?.edge === edge ? "--ink" : color);
				context.lineWidth = 3;
				context.stroke(stem);
				context.fill(head);
			}
		}

		// ---- The mouse ----

		#pointOf(event) {
			const bounds = this.#canvas.getBoundingClientRect();
			return { x: event.clientX - bounds.left, y: event.clientY - bounds.top };
		}

		#pick(point) {
			return this.#target && render.pick(this.#target, point.x * this.#scale, point.y * this.#scale);
		}

		#press(event) {
			const { doc, box } = this.#editor;
			if (!doc || this.#drag)
				return;
			this.#canvas.setPointerCapture(event.pointerId);
			this.#canvas.focus();
			const point = this.#pointOf(event);
			if (event.button === 1 || event.shiftKey) {
				this.#drag = { kind: "pan", point, pan: this.#camera.pan };
				return;
			}
			const handle = event.button === 0 && this.#handleAt(point);
			if (handle) {
				this.#drag = { kind: "handle", handle, point, box };
				return;
			}
			const side = event.button === 0 && this.mode === "paint" && this.#pick(point);
			if (side) {
				this.#startPainting(side, point);
				return;
			}
			this.#drag = { kind: "turn", point, start: point, yaw: this.#camera.yaw, tilt: this.#camera.tilt, isClick: event.button === 0 };
		}

		#startPainting(side, point) {
			this.pause();
			const { number, slot } = side;
			const isSame = number === this.#editor.selection.number && slot === this.#editor.selection.slot;
			this.#editor.select({ number, slot, frame: isSame ? this.#editor.selection.frame : 0 });
			if (this.#painter.tool === "picker") {
				this.#painter.pickColor(number, slot, side.u, side.v);
				return;
			}
			this.#drag = { kind: "paint", point, stroke: this.#painter.startStroke() };
			this.#paintTo(side);
		}

		#paintTo({ number, slot, u, v }) {
			const { selection } = this.#editor;
			const frame = number === selection.number && slot === selection.slot ? selection.frame : 0;
			this.#drag.stroke.moveTo({ number, slot, u, v, frame });
		}

		#move(event) {
			const point = this.#pointOf(event);
			const drag = this.#drag;
			if (!drag) {
				const hover = this.#editor.doc ? this.#handleAt(point) : null;
				if (hover?.edge !== this.#hover?.edge) {
					this.#hover = hover;
					this.#editor.refresh();
				}
				const isPaintable = this.mode === "paint" && this.#pick(point);
				this.#canvas.style.cursor = hover ? "pointer" : isPaintable ? "crosshair" : "grab";
				return;
			}

			const moved = { x: point.x - drag.point.x, y: point.y - drag.point.y };
			switch (drag.kind) {
				case "pan":
					this.#camera.pan = { x: drag.pan.x + moved.x, y: drag.pan.y + moved.y };
					this.#editor.refresh();
					break;
				case "turn":
					if (drag.isClick && Math.hypot(moved.x, moved.y) < 4)
						break;
					drag.isClick = false;
					this.#camera.yaw = (drag.yaw + moved.x * 0.5 + 3600) % 360;
					this.#camera.tilt = Math.min(Math.max(drag.tilt - moved.y * 0.4, 0), 90);
					this.#canvas.style.cursor = "grabbing";
					this.#editor.refresh();
					break;
				case "paint": {
					const side = this.#pick(point);
					if (side)
						this.#paintTo(side);
					break;
				}
				case "handle":
					this.#dragHandle(drag, moved);
			}
		}

		#dragHandle({ handle, box }, moved) {
			const { along, length, index, edge } = handle;
			const distance = Math.round((moved.x * along.x + moved.y * along.y) / (length * length));
			const { low, high } = AXES[index];
			const { doc, committed, selection } = this.#editor;
			let wanted = { ...box };
			if (this.mode === "move") {
				wanted[low] += distance;
				wanted[high] += distance;
				wanted = model.clampBox(wanted, doc.width, doc.height, true);
			} else {
				wanted[edge] += distance;
				if (edge === low)
					wanted[low] = Math.min(wanted[low], wanted[high] - 1);
				else
					wanted[high] = Math.max(wanted[high], wanted[low] + 1);
				wanted = model.clampBox(wanted, doc.width, doc.height);
			}
			this.#editor.propose(model.setBox(committed, selection.model, selection.number, wanted, {
				stretch: $("stretch")?.checked, sprite: this.#editor.spriteOf(selection.model)
			}));
		}

		#release(event, isDone) {
			const drag = this.#drag;
			this.#drag = null;
			if (!drag)
				return;
			if (drag.kind === "handle")
				this.#editor.settle(isDone ? this.mode === "move" ? "move box" : "resize box" : null);
			else if (drag.kind === "paint")
				this.#editor.settle(isDone && drag.stroke.hasPainted ? "painting" : null);
			else if (drag.isClick) {
				const side = this.#pick(this.#pointOf(event));
				if (side)
					this.#editor.select({ number: side.number, slot: side.slot, frame: 0 });
			}
		}

		// ---- Controls ----

		setMode(mode) {
			this.mode = mode;
			this.#editor.refresh();
		}

		#showControls() {
			const { basePart, part } = this.#editor;
			for (const mode of ["move", "resize", "paint"])
				$(`mode-${mode}`).setAttribute("aria-pressed", this.mode === mode);
			$("game-view").setAttribute("aria-pressed", this.#isGameView);
			$("show-overlay").textContent = this.#overlay ? `Overlay: ${this.#overlay.name || "(no name)"}` : "Overlay…";
			$("show-overlay").setAttribute("aria-pressed", Boolean(this.#overlay));
			const play = $("play");
			play.hidden = !this.#isAnimated;
			const title = this.#isPlaying ? "Pause the animation (P)" : "Play the animation (P)";
			if (play.title !== title) {
				play.title = title;
				play.setAttribute("aria-label", title);
				play.replaceChildren(I3D.dom.icon(this.#isPlaying ? "pause" : "play"));
			}

			let hint = "Drag to turn the view, scroll to zoom.";
			if (this.#drag?.kind === "handle") {
				const { x0, x1, y0, y1, z0, z1 } = this.#editor.box;
				hint = `${x1 - x0} wide, ${y1 - y0} deep, ${z1 - z0} high`;
			} else if (this.mode !== "paint" && basePart) {
				hint = "An overlay's boxes are those of what it's drawn on.";
			} else if (this.mode !== "paint" && part) {
				hint = `Drag ${this.mode === "move" ? "an arrow to move" : "a square to resize"} the box, or anywhere else to turn the view.`;
			} else if (this.mode === "paint") {
				hint = "Draw on the model, or drag beside it to turn the view.";
			}
			$("preview-hint").textContent = hint;
			$("game-view").textContent = this.#isGameView ? `Game view, ${HEADINGS[this.#camera.yaw / 90]}` : "Game view";
		}
	}

	I3D.Preview = Preview;
})(globalThis.I3D ??= {});
