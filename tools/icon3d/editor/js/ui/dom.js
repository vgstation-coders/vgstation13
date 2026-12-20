// Small helpers for building the page. Text from files only ever goes in as text, never as HTML.
"use strict";
(function (I3D) {
	const $ = id => document.getElementById(id);

	/**
	 * Makes an element
	 * @param {string} tag With classes after dots, such as "button.primary"
	 * @param {object} [props] Properties, or attributes for names with a dash, and "on" functions
	 * @param {...(Node|string|null|false)} children
	 */
	function el(tag, props = {}, ...children) {
		const [name, ...classes] = tag.split(".");
		const element = document.createElement(name);
		element.className = classes.join(" ");
		for (const [key, value] of Object.entries(props)) {
			if (value === undefined || value === null)
				continue;
			if (key.includes("-") || key === "role" || key === "list")
				element.setAttribute(key, value);
			else
				element[key] = value;
		}
		element.append(...children.flat().filter(child => child !== null && child !== false && child !== undefined));
		return element;
	}

	// Each is drawn on a 16 by 16 grid, in the color of the text
	const ICONS = {
		pencil: "M3 13l1-3 7-7 2 2-7 7-3 1z", eraser: "M2 10l7-7 4 4-6 6H5l-3-3zM6 6l4 4M7 13h7",
		fill: "M3 8l5-5 5 5-5 5-5-5zM8 3V1M3 8h10M14 10v3", picker: "M10 2l4 4-2 1-5 5-4 1 1-4 5-5 1-2zM7 5l4 4",
		line: "M3 13L13 3", rectangle: "M3 4h10v8H3z", select: "M3 5V3h2M8 3h1M11 3h2v2M13 8v1M13 11v2h-2M8 13H7M5 13H3v-2M3 8V7",
		flipX: "M8 2v12M6 5L2 12h4zM10 5l4 7h-4z", flipY: "M2 8h12M5 6l7-4v4zM5 10l7 4v-4z",
		copy: "M6 6h7v7H6zM10 6V3H3v7h3", paste: "M4 3h8v11H4zM6 2h4v2H6z",
		move: "M8 2v12M2 8h12M6 4l2-2 2 2M6 12l2 2 2-2M4 6L2 8l2 2M12 6l2 2-2 2", resize: "M3 13h5M3 13V8M3 13l10-10M13 3H8M13 3v5",
		play: "M5 3l8 5-8 5z", pause: "M5 3v10M11 3v10", plus: "M8 3v10M3 8h10", trash: "M3 4h10M6 4V2h4v2M4 4l1 10h6l1-10",
		rename: "M3 13h10M4 10l6-6 2 2-6 6H4z", undo: "M6 3L3 6l3 3M3 6h6a4 4 0 010 8H6", redo: "M10 3l3 3-3 3M13 6H7a4 4 0 000 8h3",
		turnLeft: "M5 2L2 5l3 3M2 5h7a4 4 0 014 4v4", turnRight: "M11 2l3 3-3 3M14 5H7a4 4 0 00-4 4v4", left: "M10 3L5 8l5 5", right: "M6 3l5 5-5 5",
		fit: "M2 6V2h4M10 2h4v4M14 10v4h-4M6 14H2v-4"
	};

	function icon(name) {
		const svg = document.createElementNS("http://www.w3.org/2000/svg", "svg");
		svg.setAttribute("viewBox", "0 0 16 16");
		svg.setAttribute("aria-hidden", "true");
		const path = document.createElementNS("http://www.w3.org/2000/svg", "path");
		path.setAttribute("d", ICONS[name]);
		svg.append(path);
		return svg;
	}

	/** A button with a picture on it, and what it does as its tooltip */
	function iconButton(name, title, onclick, props = {}) {
		return el("button.icon", { type: "button", title, "aria-label": title, onclick, ...props }, icon(name));
	}

	function button(text, onclick, props = {}) {
		return el(props.primary ? "button.primary" : "button", { type: "button", onclick, ...props, primary: undefined }, text);
	}

	/** Names in a sentence: "a, b, c and 4 more" */
	function listNames(names, most = 3) {
		const shown = names.slice(0, names.length === most + 1 ? most + 1 : most).map(name => name || "(no name)");
		const rest = names.length - shown.length;
		const last = rest ? `${rest} more` : shown.length > 1 ? shown.pop() : null;
		return last ? `${shown.join(", ")} and ${last}` : shown.join();
	}

	let toastTimer = 0;

	/** Shows a short message for a while, with a button if there's something to do about it */
	function toast(text, action = null) {
		const box = $("toast");
		box.replaceChildren(text);
		if (action)
			box.append(button(action.text, () => { box.hidden = true; action.run(); }));
		box.hidden = false;
		clearTimeout(toastTimer);
		toastTimer = setTimeout(() => { box.hidden = true; }, 2500 + text.length * 45);
	}

	/**
	 * Opens a dialog, and waits for it to close
	 * @param {string} title
	 * @param {Node[]} content
	 * @param {object} options
	 * @param {string} [options.accept] The text on the button that accepts it. Without one, the content closes it.
	 * @param {string} [options.className]
	 * @param {() => string?} [options.check] What's still wrong, if anything, when it's accepted
	 * @param {{text: string, value: string}} [options.other] Another button
	 * @returns {Promise<string>} "ok", the other button's value, or "" if it was cancelled
	 */
	function ask(title, content, { accept = "OK", className = "", check = () => null, other = null, cancel = "Cancel" } = {}) {
		return new Promise(resolve => {
			const error = el("p.error", { role: "alert" });
			const form = el("form", {
				method: "dialog",
				onsubmit: event => {
					const wrong = check();
					error.textContent = wrong ?? "";
					if (wrong)
						event.preventDefault();
					else
						dialog.returnValue = "ok";
				}
			}, el("h2", {}, title), ...content, error, el("div.actions", {},
				other && button(other.text, () => dialog.close(other.value)),
				button(cancel, () => dialog.close("")),
				accept && el("button.primary", { type: "submit" }, accept)));
			if (!form.querySelector("input")) // Enter shouldn't do what can't be undone
				form.querySelector(accept ? "[type=submit]" : ".actions button:last-child").autofocus = true;
			const dialog = el("dialog", { className, onclose: () => { dialog.remove(); resolve(dialog.returnValue); } }, form);
			dialog.addEventListener("cancel", () => { dialog.returnValue = ""; });
			document.body.append(dialog);
			dialog.showModal();
		});
	}

	const tell = (title, text) => ask(title, text.split("\n").map(line => el("p", {}, line)), { cancel: "Close", accept: null });

	async function askName(title, label, value, check) {
		const input = el("input", { type: "text", value, autocomplete: "off", spellcheck: false });
		const asked = ask(title, [el("label.field", {}, label, input)], { check: () => check(input.value) });
		input.select();
		return await asked === "ok" ? input.value : null;
	}

	/** Shows pixels on a canvas of their size */
	function showPixels(canvas, pixels, width, height) {
		canvas.width = width;
		canvas.height = height;
		canvas.getContext("2d").putImageData(new ImageData(new Uint8ClampedArray(pixels), width, height), 0, 0);
		return canvas;
	}

	const cssColor = ([r, g, b, a = 255]) => `rgba(${r}, ${g}, ${b}, ${a / 255})`;

	const themeColors = new Map();
	matchMedia("(prefers-color-scheme: dark)").addEventListener("change", () => themeColors.clear());

	/** One of the page's colors (see editor.css) as a canvas takes it */
	function themeColor(name) {
		if (!themeColors.has(name)) {
			const probe = el("span");
			probe.style.color = `var(${name})`;
			document.body.append(probe);
			themeColors.set(name, getComputedStyle(probe).color);
			probe.remove();
		}
		return themeColors.get(name);
	}

	I3D.dom = { $, el, icon, iconButton, button, toast, ask, askName, tell, listNames, showPixels, cssColor, themeColor };
})(globalThis.I3D ??= {});
