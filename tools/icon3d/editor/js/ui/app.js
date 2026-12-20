// Puts the page together, and its keyboard shortcuts.
"use strict";
(function (I3D) {
	const { $, el, iconButton, ask } = I3D.dom;

	const editor = new I3D.Editor();
	const painter = new I3D.Painter(editor);
	const preview = new I3D.Preview(editor, painter);
	const models = new I3D.Models(editor);
	const details = new I3D.Details(editor);
	const files = new I3D.Files(editor);
	I3D.app = { editor, painter, preview, models, details, files };

	const SHORTCUTS = [
		["Files", [["Ctrl+O", "Open"], ["Ctrl+S", "Save"], ["Ctrl+Z", "Undo"], ["Ctrl+Y", "Redo"]]],
		["3D view", [["1, 2, 3", "Move, resize, paint"], ["G", "The game's camera"], ["0", "Fit the model in the view"], ["P", "Play or pause"],
			["Arrow keys", "Move the box left, right, up or down"], ["Page Up, Page Down", "Move the box back or forward"], ["Delete", "Delete the box"]]],
		["Painting", [["B, E, F, I", "Pencil, eraser, fill, pick a color"], ["L, R, S", "Line, rectangle, select"], ["H, V", "Mirror"],
			["Right click", "Erase"], ["Alt and click", "Pick a color"], ["Ctrl+A", "Select the whole side"], ["Ctrl+C, X, V", "Copy, cut, paste"],
			["Arrow keys", "Move what's selected"], ["Delete", "Erase what's selected"], ["Esc", "Select nothing"]]]
	];

	function showShortcuts() {
		ask("Keyboard shortcuts", [el("div.shortcuts", {}, ...SHORTCUTS.map(([title, keys]) => el("section", {}, el("h3", {}, title),
			el("dl", {}, ...keys.flatMap(([key, what]) => [el("dt", {}, key), el("dd", {}, what)])))))],
		{ accept: null, cancel: "Close", className: "wide" });
	}

	// ---- The bar at the top ----

	$("history").append(
		iconButton("undo", "Undo (Ctrl+Z)", () => editor.undo(), { id: "undo" }),
		iconButton("redo", "Redo (Ctrl+Y)", () => editor.redo(), { id: "redo" }));
	$("open").addEventListener("click", () => files.open());
	$("save").addEventListener("click", () => files.save());
	$("save-as").addEventListener("click", () => files.saveAs());
	$("help").addEventListener("click", showShortcuts);
	$("start-open").addEventListener("click", () => files.open());
	$("notice-open").addEventListener("click", () => files.open());
	$("notice-none").addEventListener("click", () => files.confirmOnlyOne());
	$("other-file").addEventListener("click", () => files.openOther());

	editor.addPanel({
		render() {
			const { doc, file, sprites, isDirty, otherFile } = editor;
			$("start").hidden = Boolean(doc);
			$("workspace").hidden = !doc;
			$("file").hidden = !doc;
			$("save").disabled = $("save-as").disabled = !doc;
			$("file-name").textContent = file.name;
			$("unsaved").hidden = !isDirty;
			$("sprite-name").textContent = sprites ? `with ${sprites.name}` : "without its 2D icon: open that too";
			$("other-file").textContent = otherFile ? `Other file: ${otherFile.name}` : "Use models from another file…";
			document.title = doc ? `${isDirty ? "• " : ""}${file.name} - 3D DMI editor` : "3D DMI editor";
			for (const [id, label, name] of [["undo", editor.undoLabel, "Undo"], ["redo", editor.redoLabel, "Redo"]]) {
				$(id).disabled = !label;
				$(id).title = `${name}${label ? ` ${label}` : ""} (Ctrl+${name === "Undo" ? "Z" : "Y"})`;
			}
			$("no-model").hidden = !doc || Boolean(editor.model);
			$("notice").hidden = !doc || !file.isNew || Boolean(file.isOnlyOne);
			$("notice-text").textContent = `If there's a ${file.name} beside the icon already, open it too, to add to it instead of replacing it.`;
			$("notice-open").textContent = `Open ${file.name}…`;
		}
	});
	for (const panel of [models, preview, painter, details])
		editor.addPanel(panel);
	$("no-model-new").addEventListener("click", () => models.create());

	// ---- The keyboard ----

	const withControl = {
		o: () => files.open(), s: () => files.save(), z: event => event.shiftKey ? editor.redo() : editor.undo(), y: () => editor.redo(),
		c: () => painter.copy(), x: () => painter.cut(), v: () => painter.paste(), a: () => painter.selectAll()
	};
	const alone = {
		1: () => preview.setMode("move"), 2: () => preview.setMode("resize"), 3: () => preview.setMode("paint"),
		g: () => preview.gameView(), 0: () => preview.fit(), p: () => preview.togglePlay(),
		b: () => painter.setTool("pencil"), e: () => painter.setTool("eraser"), f: () => painter.setTool("fill"), i: () => painter.setTool("picker"),
		l: () => painter.setTool("line"), r: () => painter.setTool("rectangle"), s: () => painter.setTool("select"),
		h: () => painter.flip(false), v: () => painter.flip(true), escape: () => painter.deselect(),
		delete: () => painter.erase() || details.deleteBox(), backspace: () => painter.erase() || details.deleteBox(),
		arrowleft: () => painter.nudge(-1, 0) || details.nudge(-1, 0, 0), arrowright: () => painter.nudge(1, 0) || details.nudge(1, 0, 0),
		arrowup: () => painter.nudge(0, -1) || details.nudge(0, 0, 1), arrowdown: () => painter.nudge(0, 1) || details.nudge(0, 0, -1),
		pageup: () => details.nudge(0, 1, 0), pagedown: () => details.nudge(0, -1, 0)
	};

	document.addEventListener("keydown", event => {
		if (document.querySelector("dialog[open]"))
			return;
		const isTyping = /^(INPUT|SELECT|TEXTAREA)$/.test(event.target.tagName) && !["checkbox", "color"].includes(event.target.type);
		const key = event.key.toLowerCase();
		const hasControl = event.ctrlKey || event.metaKey;
		if (isTyping && !(hasControl && "os".includes(key)))
			return;
		const action = event.altKey ? null : hasControl ? withControl[key] : alone[key];
		if (!action || (!editor.doc && key !== "o"))
			return;
		event.preventDefault();
		if (isTyping)
			event.target.blur(); // Takes what was typed
		action(event);
	});

	matchMedia("(prefers-color-scheme: dark)").addEventListener("change", () => editor.refresh());
	editor.refresh();
})(globalThis.I3D ??= {});
