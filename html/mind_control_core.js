/*
	Mind Control core: the parts of the mind UI schema format that html/mind_control.html and the Mind Control MCP
	server (tools/mind_control_mcp) share.

	It mirrors code/_onclick/mindUI/_mindUI_schema.dm: the format's keys, mind_ui_schema_validate() and
	mind_ui_schema_to_json(), so that a schema saved by the page or the MCP server is exactly what the server would write.
	Change them together.

	Loaded as a script by the page (window.MindControlCore; in game, _mind_control.dm inlines it into the page), and with
	require() by Node.
*/
(function (root, factory) {
	const core = factory();
	if (typeof module === "object" && module.exports) module.exports = core;
	else root.MindControlCore = core;
})(typeof self !== "undefined" ? self : this, function () {
	"use strict";

	const SCHEMA_DIR = "code/_onclick/mindUI/schemas";
	const SCHEMA_VERSION = 1, MAX_ELEMENTS = 1000, MAX_DEPTH = 8, MAX_REPEAT = 100;
	const ID_RE = /^[a-z0-9_]+$/;
	const KEYS = {
		root: ["version", "id", "description", "anchor_x", "anchor_y", "layer_group", "single_instance", "elements", "children", "preview_data"],
		element: ["id", "kind", "type", "name", "icon", "icon_state", "x", "y", "layer", "alpha", "color", "mouse_opacity", "hover_state",
			"tooltip_title", "tooltip", "text", "text_x", "text_y", "text_width", "text_height", "font", "font_size", "text_color", "text_align",
			"text_outline", "show_if", "action", "params", "click_state", "item_action", "item_types", "art_scale", "art_y",
			"hit_x", "hit_y", "hit_width", "hit_height"],
		child: ["id", "type", "anchor_x", "anchor_y", "x", "y", "layer_group", "display_with_parent", "never_move", "show_if", "repeat", "as",
			"columns", "step_x", "step_y", "max", "elements", "children"],
	};
	const BOOL_KEYS = new Set(["single_instance", "display_with_parent", "never_move", "hover_state"]);
	const KINDS = ["image", "button", "close", "move"];
	const LAYERS = {BACK: 10, BUTTON: 11, FRONT: 12};	// MIND_UI_BACK, MIND_UI_BUTTON, MIND_UI_FRONT
	const GROUPS = {A: 0, B: 3, C: 6, D: 9};		// MIND_UI_GROUP_A..D

	const isObj = v => v !== null && typeof v === "object" && !Array.isArray(v);
	const arr = v => Array.isArray(v) ? v : [];
	const validIconPath = p => typeof p === "string" && p.startsWith("icons/") && !p.includes("..") && !p.includes("\\") && /\.(dmi|png)$/i.test(p);

	/* ---- saving: mind_ui_schema_to_json() ---- */

	// As BYOND's json_encode() writes its 32-bit numbers: whole numbers up to 2^24 in full, else 6 significant digits.
	function dmNumber(n) {
		if (!isFinite(n)) return "null";
		n = Math.fround(n);
		if (n === 0) return "0";
		if (Number.isInteger(n) && Math.abs(n) <= 16777216) return String(n);
		const [mantissa, e] = n.toExponential(5).split("e"), exp = +e;
		const trim = s => s.includes(".") ? s.replace(/0+$/, "").replace(/\.$/, "") : s;
		if (exp < -4 || exp >= 6) return trim(mantissa) + "e" + (exp < 0 ? "-" : "+") + String(Math.abs(exp)).padStart(2, "0");
		return trim(n.toFixed(Math.max(0, 5 - exp)));
	}
	// json_encode() escapes everything past ASCII
	function dmString(s) {
		return JSON.stringify(String(s)).replace(/[\u0080-￿]/g, c => "\\u" + c.charCodeAt(0).toString(16).padStart(4, "0"));
	}
	function isEmptyValue(v) { return v == null || v === "" || (Array.isArray(v) && !v.length) || (isObj(v) && !Object.keys(v).length); }
	// Known keys in their order, empty ones dropped, then the unknown keys that aren't null
	function normalizeForSave(node, keys) {
		if (!isObj(node)) return node;
		const out = {};
		for (const k of keys) {
			if (!(k in node)) continue;
			let v = node[k];
			if ((k === "elements" || k === "children") && Array.isArray(v)) v = v.map(x => normalizeForSave(x, k === "elements" ? KEYS.element : KEYS.child));
			if (isEmptyValue(v)) continue;
			out[k] = v;
		}
		for (const k of Object.keys(node)) if (!keys.includes(k) && node[k] != null) out[k] = node[k];
		return out;
	}
	function writeJson(v, indent, key) {
		const list = Array.isArray(v), dict = isObj(v);
		if (list || dict) {
			const ks = dict ? Object.keys(v) : null;
			if (list ? !v.length : !ks.length) return "[]";
			const inner = indent + "\t";
			if (dict) return "{\n" + ks.map(k => inner + dmString(k) + ": " + writeJson(v[k], inner, k)).join(",\n") + "\n" + indent + "}";
			const parts = v.map(x => writeJson(x, inner, null));
			if (v.every(x => !Array.isArray(x) && !isObj(x))) return "[" + parts.join(", ") + "]";
			return "[\n" + inner + parts.join(",\n" + inner) + "\n" + indent + "]";
		}
		if (key && BOOL_KEYS.has(key) && (typeof v === "number" || typeof v === "boolean")) return v ? "true" : "false";
		if (typeof v === "boolean") return v ? "1" : "0";	// BYOND reads true and false as 1 and 0
		if (typeof v === "number") return dmNumber(v);
		if (typeof v === "string") return dmString(v);
		return "null";
	}
	// The text of a schema file, with \n line endings
	function schemaToText(schema) { return writeJson(normalizeForSave(schema, KEYS.root), "", null) + "\n"; }

	/* ---- validation: mind_ui_schema_validate() ---- */

	// options: layers, groups (name -> value), iconMissing(path) -> true if that icon file doesn't exist,
	// typeExists(path) -> false if that DM type doesn't exist. Without typeExists, types are only checked to look like paths.
	function validateSchema(data, options) {
		const o = options || {}, layers = o.layers || LAYERS, groups = o.groups || GROUPS;
		const iconMissing = o.iconMissing || (() => false), typeExists = o.typeExists || (() => true);
		const P = [], add = (level, path, message) => P.push({level, path, message});
		const at = (path, key) => path ? path + "." + key : key;
		const given = v => v != null;
		const isText = v => typeof v === "string";
		const isNumber = v => typeof v === "number" || typeof v === "boolean";
		const isBool = v => v === true || v === false || v === 0 || v === 1;
		const isDict = v => isObj(v) || (Array.isArray(v) && !v.length);
		const isList = v => Array.isArray(v) || (isObj(v) && !Object.keys(v).length);
		const typePath = (v, base) => isText(v) && /^(\/\w+)+$/.test(v) && (v === base || v.startsWith(base + "/")) && typeExists(v) !== false;
		const anchor = (v, horizontal) => isText(v) && (horizontal ? /^((LEFT|RIGHT|CENTER|WEST|EAST)([+-]\d+)?|\d+)$/ : /^((TOP|BOTTOM|CENTER|NORTH|SOUTH)([+-]\d+)?|\d+)$/).test(v);
		const named = (v, table) => typeof v === "number" || typeof v === "boolean" || (isText(v) && Object.prototype.hasOwnProperty.call(table, v));
		const color = v => isText(v) && /^#([0-9a-fA-F]{3}|[0-9a-fA-F]{6}|[0-9a-fA-F]{8})$/.test(v);
		const keys = (node, known, path) => { for (const k of Object.keys(node)) if (!known.includes(k)) add("warning", at(path, k), "Unknown key \"" + k + "\"."); };
		const texts = (node, list, path) => { for (const k of list) if (given(node[k]) && !isText(node[k])) add("error", at(path, k), "Must be a string."); };
		const numbers = (node, list, path) => { for (const k of list) if (given(node[k]) && !isNumber(node[k])) add("error", at(path, k), "Must be a number."); };
		let count = 0;

		if (!isObj(data)) { add("error", "", "The schema must be a JSON object."); return P; }
		if (!isText(data.id) || !ID_RE.test(data.id)) add("error", "id", "The id must be made of lowercase letters, digits and underscores.");
		if (given(data.version) && (!isNumber(data.version) || data.version > SCHEMA_VERSION)) add("warning", "version", "Mind Control reads version " + SCHEMA_VERSION + " of the format.");
		keys(data, KEYS.root, "");
		texts(data, ["description"], "");
		if (given(data.single_instance) && !isBool(data.single_instance)) add("error", "single_instance", "Must be true or false.");
		if (given(data.preview_data) && !isDict(data.preview_data)) add("error", "preview_data", "Must be an object.");
		ui(data, "", 0);
		if (count > MAX_ELEMENTS) add("error", "", "The schema has " + count + " elements, more than the " + MAX_ELEMENTS + " a UI can have.");
		return P;

		function ui(node, path, depth) {
			const prefix = path ? path + "." : "";
			if (given(node.anchor_x) && !anchor(node.anchor_x, true)) add("error", prefix + "anchor_x", "Not a horizontal anchor, like CENTER, LEFT+1 or RIGHT-2.");
			if (given(node.anchor_y) && !anchor(node.anchor_y, false)) add("error", prefix + "anchor_y", "Not a vertical anchor, like CENTER, TOP-1 or BOTTOM+2.");
			if (given(node.layer_group) && !named(node.layer_group, groups)) add("error", prefix + "layer_group", "Must be A, B, C or D.");
			const els = node.elements, kids = node.children;
			if (given(els) && !isList(els)) add("error", prefix + "elements", "Must be an array.");
			else if (Array.isArray(els)) els.forEach((def, i) => { count++; element(def, prefix + "elements[" + i + "]"); });
			if (given(kids) && !isList(kids)) add("error", prefix + "children", "Must be an array.");
			else if (Array.isArray(kids) && kids.length) {
				if (depth >= MAX_DEPTH) { add("error", prefix + "children", "Children can't be nested more than " + MAX_DEPTH + " deep."); return; }
				kids.forEach((c, i) => child(c, prefix + "children[" + i + "]", depth + 1));
			}
		}
		function element(def, path) {
			if (!isDict(def)) { add("error", path, "An element must be a JSON object."); return; }
			if (Array.isArray(def)) return;
			keys(def, KEYS.element, path);
			texts(def, ["id", "name", "icon_state", "tooltip_title", "tooltip", "show_if", "action", "click_state", "item_action"], path);
			numbers(def, ["x", "y", "alpha", "text_x", "text_y", "text_width", "text_height", "art_scale", "art_y", "hit_x", "hit_y", "hit_width", "hit_height"], path);
			if (given(def.text) && !isText(def.text) && !isNumber(def.text)) add("error", path + ".text", "Must be a string.");
			if (given(def.kind) && !KINDS.includes(def.kind)) add("error", path + ".kind", "Must be one of " + KINDS.join(", ") + ".");
			if (given(def.type)) {
				if (!typePath(def.type, "/obj/abstract/mind_ui_element")) add("error", path + ".type", "Not a /obj/abstract/mind_ui_element type.");
				else if (given(def.kind)) add("warning", path + ".kind", "Ignored, because type is set.");
			}
			if (given(def.icon)) {
				if (!validIconPath(def.icon)) add("error", path + ".icon", "Must be a .dmi or .png file under icons/.");
				else if (iconMissing(def.icon)) add("error", path + ".icon", "There is no file " + def.icon + ".");
			}
			if (typeof def.alpha === "number" && (def.alpha < 0 || def.alpha > 255)) add("warning", path + ".alpha", "Must be between 0 and 255.");
			if (given(def.layer) && !named(def.layer, layers)) add("error", path + ".layer", "Must be BACK, BUTTON, FRONT or a number.");
			if (given(def.mouse_opacity) && ![0, 1, 2, true, false].includes(def.mouse_opacity)) add("error", path + ".mouse_opacity", "Must be 0, 1 or 2.");
			if (given(def.hover_state) && !isBool(def.hover_state)) add("error", path + ".hover_state", "Must be true or false.");
			for (const k of ["color", "text_color", "text_outline"]) if (given(def[k]) && !color(def[k])) add("error", path + "." + k, "Must be a color like #ff8000.");
			if (given(def.font) && !(isText(def.font) && /^[\w ,\-]+$/.test(def.font))) add("error", path + ".font", "Must be a font name.");
			if (given(def.font_size) && !(isText(def.font_size) && /^\d+(\.\d+)?(pt|px)$/.test(def.font_size))) add("error", path + ".font_size", "Must be a size like 8pt or 12px.");
			if (given(def.text_align) && !["left", "center", "right"].includes(def.text_align)) add("error", path + ".text_align", "Must be left, center or right.");
			if (given(def.params) && !isDict(def.params)) add("error", path + ".params", "Must be an object.");
			if (given(def.item_types)) {
				if (!isList(def.item_types)) add("error", path + ".item_types", "Must be an array of item types.");
				else for (const t of arr(def.item_types)) if (!typePath(t, "/obj/item")) add("warning", path + ".item_types", t + " isn't an /obj/item type.");
			}
			if (def.tooltip && (!given(def.kind) || def.kind === "image") && !given(def.type)) add("warning", path + ".tooltip", "Images don't show tooltips, make it a button.");
		}
		function child(node, path, depth) {
			if (!isDict(node)) { add("error", path, "A child must be a JSON object."); return; }
			if (Array.isArray(node)) return;
			keys(node, KEYS.child, path);
			texts(node, ["id", "show_if", "repeat", "as"], path);
			numbers(node, ["x", "y", "columns", "step_x", "step_y", "max"], path);
			for (const k of ["display_with_parent", "never_move"]) if (given(node[k]) && !isBool(node[k])) add("error", path + "." + k, "Must be true or false.");
			if (typeof node.max === "number" && (node.max < 0 || node.max > MAX_REPEAT)) add("warning", path + ".max", "Must be between 0 and " + MAX_REPEAT + ".");
			if (given(node.type)) {
				if (!typePath(node.type, "/datum/mind_ui") || node.type === "/datum/mind_ui/window" || node.type.startsWith("/datum/mind_ui/window/"))
					add("error", path + ".type", "Not a /datum/mind_ui type, or a window.");
				for (const k of ["anchor_x", "anchor_y", "layer_group", "display_with_parent", "never_move", "show_if", "elements", "children"])
					if (given(node[k])) add("warning", path + "." + k, "Ignored, because type is set.");
				return;
			}
			ui(node, path, depth);
		}
	}

	/* ---- paths and edits ---- */

	// "children[0].elements[2].icon" or ["children", 0, "elements", 2, "icon"] -> the array form. "elements[]" ends with "[]",
	// which means after the last entry. Returns null if it can't be read.
	function parsePath(p) {
		if (Array.isArray(p)) return p.every(k => typeof k === "string" || (Number.isInteger(k) && k >= 0) || k === "[]") ? p.slice() : null;
		if (typeof p !== "string") return null;
		if (p === "") return [];
		const first = /^[^.[\]]+/.exec(p);
		if (!first) return null;
		const out = [first[0]];
		let rest = p.slice(first[0].length), m;
		while (rest) {
			if ((m = /^\.([^.[\]]+)/.exec(rest))) out.push(m[1]);
			else if ((m = /^\[(\d*)\]/.exec(rest))) out.push(m[1] === "" ? "[]" : +m[1]);
			else return null;
			rest = rest.slice(m[0].length);
		}
		return out;
	}
	function pathText(path) {
		return path.map((k, i) => typeof k === "number" ? "[" + k + "]" : k === "[]" ? "[]" : (i ? "." : "") + k).join("");
	}
	// Applies one edit: {op: "set" | "insert" | "remove", path, value}. "set" replaces the value at path, or adds it after the
	// last entry of an array when the index is its length or "[]". "insert" puts value at that index of an array and moves
	// the next entries up. "remove" deletes the key, or the entry of the array. Returns an error message, or null.
	function applyEdit(data, edit) {
		const op = edit.op || "set", path = parsePath(edit.path);
		if (!path) return "Can't read the path " + JSON.stringify(edit.path) + ".";
		if (!path.length) return "The path is empty: use write_schema to replace a whole schema.";
		if (op !== "remove" && edit.value === undefined) return "\"" + op + "\" needs a value.";
		let container = data;
		for (let i = 0; i < path.length - 1; i++) {
			const k = path[i];
			const next = typeof k === "number" ? (Array.isArray(container) ? container[k] : undefined) : (isObj(container) ? container[k] : undefined);
			if (next === undefined || next === null || typeof next !== "object") {
				if (typeof k === "string" && k !== "[]" && isObj(container) && op === "set") {	// make missing objects and arrays on the way
					container[k] = typeof path[i + 1] === "number" || path[i + 1] === "[]" ? [] : {};
					container = container[k];
					continue;
				}
				return "Nothing at " + pathText(path.slice(0, i + 1)) + ".";
			}
			container = next;
		}
		const last = path[path.length - 1];
		if (typeof last === "number" || last === "[]") {
			if (!Array.isArray(container)) return pathText(path.slice(0, -1)) + " isn't an array.";
			const index = last === "[]" ? container.length : last;
			if (op === "remove") {
				if (index >= container.length) return "There is no " + pathText(path) + ".";
				container.splice(index, 1);
			} else if (op === "insert") {
				if (index > container.length) return pathText(path) + " is past the end of the array (" + container.length + " entries).";
				container.splice(index, 0, edit.value);
			} else if (op === "set") {
				if (index > container.length) return pathText(path) + " is past the end of the array (" + container.length + " entries).";
				container[index] = edit.value;
			} else return "Unknown op \"" + op + "\".";
			return null;
		}
		if (!isObj(container)) return pathText(path.slice(0, -1)) + " isn't an object.";
		if (op === "remove" || (op === "set" && edit.value === null)) delete container[last];
		else if (op === "set") container[last] = edit.value;
		else return "\"" + op + "\" needs an array index at the end of the path.";
		return null;
	}

	/* ---- icons ---- */

	// The size of a PNG and its "Description" text chunk, where a .dmi describes its states.
	// inflate(bytes) -> Promise of the text of zlib compressed bytes.
	async function readPngInfo(u8, inflate) {
		if (u8.length < 24 || [137, 80, 78, 71, 13, 10, 26, 10].some((b, i) => u8[i] !== b)) return null;
		const dec = new TextDecoder(), u32 = p => ((u8[p] << 24) | (u8[p + 1] << 16) | (u8[p + 2] << 8) | u8[p + 3]) >>> 0;
		const info = {width: u32(16), height: u32(20), description: null};
		let p = 8;
		while (p + 12 <= u8.length) {
			const len = u32(p), type = String.fromCharCode(u8[p + 4], u8[p + 5], u8[p + 6], u8[p + 7]);
			if (type === "IEND" || p + 12 + len > u8.length) break;
			const data = u8.subarray(p + 8, p + 8 + len);
			if (info.description == null && (type === "tEXt" || type === "zTXt" || type === "iTXt")) {
				const z = data.indexOf(0);
				if (z > 0 && dec.decode(data.subarray(0, z)) === "Description") {
					if (type === "tEXt") info.description = dec.decode(data.subarray(z + 1));
					else if (type === "zTXt") info.description = await inflate(data.subarray(z + 2));
					else {	// iTXt: compression flag and method, language and translated keyword, then the text
						let q = data.indexOf(0, z + 3) + 1;
						q = data.indexOf(0, q) + 1;
						info.description = data[z + 1] ? await inflate(data.subarray(q)) : dec.decode(data.subarray(q));
					}
				}
			}
			p += 12 + len;
		}
		return info;
	}
	// The states of a .dmi: {width, height, states: [{name, dirs, frames, movement, index}]}. index is where the state's first
	// icon is in the sheet: each state takes dirs * frames icons, frame by frame, south first.
	function parseDmiDescription(text) {
		const meta = {width: 32, height: 32, states: []};
		let cur = null;
		for (const line of String(text).split(/\r?\n/)) {
			const m = /^\s*(\w+)\s*=\s*(.*?)\s*$/.exec(line);
			if (!m) continue;
			const k = m[1], v = m[2];
			if (k === "state") { cur = {name: /^".*"$/.test(v) ? v.slice(1, -1).replace(/\\(.)/g, "$1") : v, dirs: 1, frames: 1, movement: false}; meta.states.push(cur); }
			else if (!cur) { if (k === "width") meta.width = parseInt(v, 10) || 32; else if (k === "height") meta.height = parseInt(v, 10) || 32; }
			else if (k === "dirs") cur.dirs = parseInt(v, 10) || 1;
			else if (k === "frames") cur.frames = parseInt(v, 10) || 1;
			else if (k === "movement") cur.movement = v === "1";
		}
		let index = 0;
		for (const s of meta.states) { s.index = index; index += s.dirs * s.frames; }
		return meta;
	}
	// The states of an icon file's PNG info: a .dmi's, or a single "" state for a plain .png
	function iconMeta(info) {
		if (!info) return null;
		if (info.description && info.description.includes("# BEGIN DMI")) return parseDmiDescription(info.description);
		return {width: info.width, height: info.height, states: [{name: "", dirs: 1, frames: 1, movement: false, index: 0}]};
	}

	return {
		SCHEMA_DIR, SCHEMA_VERSION, MAX_ELEMENTS, MAX_DEPTH, MAX_REPEAT, ID_RE, KEYS, BOOL_KEYS, KINDS, LAYERS, GROUPS,
		isObj, validIconPath, dmNumber, dmString, normalizeForSave, writeJson, schemaToText, validateSchema,
		parsePath, pathText, applyEdit, readPngInfo, parseDmiDescription, iconMeta,
	};
});
