#!/usr/bin/env node
// Mind Control's tools: let agents and people read, edit, check and render the data-driven mind UI schemas in
// code/_onclick/mindUI/schemas/, and reload them into a local server that is running. See README.md.
//
//   node tools/mind_control_mcp/server.mjs                     the MCP server, over stdio
//   node tools/mind_control_mcp/server.mjs <tool> [options]    runs one tool from the command line (help lists them)
//   node tools/mind_control_mcp/server.mjs --watch             reloads every schema file you save into the running server
//
// Both the MCP server and the command line run the tools of TOOLS below.
// Needs Node 22 or later, and nothing else. render_schema also needs Chrome, Edge or Chromium.
import fs from "node:fs";
import fsp from "node:fs/promises";
import path from "node:path";
import os from "node:os";
import http from "node:http";
import net from "node:net";
import zlib from "node:zlib";
import readline from "node:readline";
import {spawn} from "node:child_process";
import {createRequire} from "node:module";
import {fileURLToPath} from "node:url";

const HERE = path.dirname(fileURLToPath(import.meta.url));
const ARGS = parseArgs(process.argv.slice(2));

const REPO = path.resolve(ARGS.repo || process.env.MIND_CONTROL_REPO || path.join(HERE, "..", ".."));
const MC = createRequire(import.meta.url)(path.join(REPO, "html", "mind_control_core.js"));
const SCHEMA_DIR = path.join(REPO, ...MC.SCHEMA_DIR.split("/"));
const LIVE_FILE = path.resolve(REPO, ARGS.live || process.env.MIND_CONTROL_LIVE_FILE || "data/mind_control_live.json");
const PAGE = "html/mind_control.html";
const VERSION = "1.0.0";
const rel = p => path.relative(REPO, p).split(path.sep).join("/");
const log = (...a) => process.stderr.write("[mind-control] " + a.join(" ") + "\n");

// The options of every mode, the command (a tool's name, or help) and what follows it, which are the tool's options
function parseArgs(argv) {
	const out = {command: null, rest: []};
	for (let i = 0; i < argv.length; i++) {
		const a = argv[i];
		let m;
		if (a === "--watch") out.watch = true;
		else if (a === "--help" || a === "-h") out.help = true;
		else if ((m = /^--(repo|live|browser)(?:=(.*))?$/.exec(a))) out[m[1]] = m[2] !== undefined ? m[2] : argv[++i];
		else if (out.command === null && !a.startsWith("-")) out.command = a;
		else out.rest.push(a);
	}
	return out;
}

/* ==========================================================================================
   Schema files
   ========================================================================================== */

const NEW_SCHEMA = id => ({version: 1, id, anchor_x: "CENTER", anchor_y: "CENTER", elements: [], children: []});
const schemaFile = id => path.join(SCHEMA_DIR, id + ".json");

function checkId(id) {
	if (typeof id !== "string" || !MC.ID_RE.test(id)) throw new ToolError("Schema ids are made of lowercase letters, digits and underscores: " + JSON.stringify(id) + " isn't one.");
}

// The schemas the server would load, by id, with what it would warn about: {schemas: Map(id -> {file, data}), warnings}
function loadSchemas() {
	const schemas = new Map(), warnings = [];
	let names = [];
	try { names = fs.readdirSync(SCHEMA_DIR).filter(n => n.toLowerCase().endsWith(".json")).sort(); } catch (e) { warnings.push("Can't read " + rel(SCHEMA_DIR) + ": " + e.message); }
	for (const name of names) {
		const r = readSchemaText(fs.readFileSync(path.join(SCHEMA_DIR, name), "utf8"));
		const file = MC.SCHEMA_DIR + "/" + name;
		if (r.error) { warnings.push(file + ": " + r.error + " The server skips it."); continue; }
		const id = r.data.id;
		if (typeof id !== "string" || !MC.ID_RE.test(id)) { warnings.push(file + " has no valid id, it should be \"" + name.slice(0, -5) + "\". The server skips it."); continue; }
		if (schemas.has(id)) { warnings.push(schemas.get(id).file + " and " + file + " share the id \"" + id + "\", the server only loads the first one."); continue; }
		if (id + ".json" !== name) warnings.push(file + " has the id \"" + id + "\", it should be named " + id + ".json.");
		schemas.set(id, {file, data: r.data});
	}
	return {schemas, warnings};
}

function readSchemaText(text) {
	if (!text || !text.trim()) return {error: "The file is empty."};
	let data;
	try { data = JSON.parse(text); } catch (e) { return {error: "Not valid JSON: " + e.message}; }
	return MC.isObj(data) ? {data} : {error: "Not a JSON object."};
}

function readSchema(id) {
	checkId(id);
	const file = schemaFile(id);
	if (!fs.existsSync(file)) throw new ToolError("There is no schema \"" + id + "\" (" + rel(file) + "). list_schemas lists them.");
	const text = fs.readFileSync(file, "utf8");
	const r = readSchemaText(text);
	if (r.error) throw new ToolError(rel(file) + ": " + r.error);
	return {file, text, data: r.data};
}

// Writes it the way the server and the page save schemas, keeping the file's line endings
function writeSchema(id, data) {
	const file = schemaFile(id);
	let text = MC.schemaToText(data);
	let crlf = process.platform === "win32";
	try { crlf = fs.readFileSync(file, "utf8").includes("\r\n"); } catch (e) { /* a new file */ }
	if (crlf) text = text.replace(/\n/g, "\r\n");
	fs.mkdirSync(SCHEMA_DIR, {recursive: true});
	fs.writeFileSync(file, text);
	return file;
}

/* ---- checks: the server's, plus what only the files can tell ---- */

async function validate(data) {
	const problems = MC.validateSchema(data, {
		iconMissing: p => !fs.existsSync(path.join(REPO, ...p.split("/"))),
		typeExists: p => dmTypes().has(p),
	});
	// Icon states that aren't in their icon: the game draws nothing for them
	const states = [];
	walkElements(data, (el, at) => { if (MC.validIconPath(el.icon) && typeof el.icon_state === "string" && !el.icon_state.includes("{")) states.push([el, at]); });
	for (const [el, at] of states) {
		const meta = await iconInfo(el.icon);
		if (meta && !meta.states.some(s => s.name === el.icon_state)) problems.push({level: "warning", path: at + ".icon_state", message: "\"" + el.icon_state + "\" isn't a state of " + el.icon + ": nothing will be drawn."});
	}
	return problems;
}

function walkElements(node, fn, prefix = "") {
	if (!MC.isObj(node)) return;
	(Array.isArray(node.elements) ? node.elements : []).forEach((el, i) => { if (MC.isObj(el)) fn(el, prefix + "elements[" + i + "]"); });
	(Array.isArray(node.children) ? node.children : []).forEach((c, i) => walkElements(c, fn, prefix + "children[" + i + "]."));
}

function problemText(problems) {
	if (!problems.length) return "No problems.";
	const errors = problems.filter(p => p.level === "error").length;
	return errors + " error(s), " + (problems.length - errors) + " warning(s):\n" + problems.map(p => "  " + p.level + " " + (p.path || "(schema)") + ": " + p.message).join("\n");
}

/* ---- icons ---- */

const iconCache = new Map();	// path -> {mtime, meta}
async function iconInfo(iconPath) {	// {width, height, states: [{name, dirs, frames, movement}]} or null
	const file = path.join(REPO, ...iconPath.split("/"));
	let st;
	try { st = fs.statSync(file); } catch (e) { return null; }
	const hit = iconCache.get(iconPath);
	if (hit && hit.mtime === st.mtimeMs) return hit.meta;
	const u8 = new Uint8Array(fs.readFileSync(file));
	const meta = MC.iconMeta(await MC.readPngInfo(u8, async bytes => zlib.inflateSync(bytes).toString("utf8")));
	iconCache.set(iconPath, {mtime: st.mtimeMs, meta});
	return meta;
}

function listIcons(dir, query) {
	const start = dir || "icons/ui";
	if (!/^icons(\/|$)/.test(start) || start.split("/").includes("..")) throw new ToolError("dir must be under icons/.");
	const out = [], q = query ? String(query).toLowerCase() : null;
	const walk = d => {
		let entries;
		try { entries = fs.readdirSync(path.join(REPO, ...d.split("/")), {withFileTypes: true}); } catch (e) { return; }
		for (const e of entries.sort((a, b) => a.name.localeCompare(b.name))) {
			const p = d.replace(/\/$/, "") + "/" + e.name;
			if (e.isDirectory()) walk(p);
			else if (/\.(dmi|png)$/i.test(e.name) && (!q || p.toLowerCase().includes(q))) out.push(p);
		}
	};
	walk(start);
	return out;
}

/* ---- DM types: read from the code the .dme includes ---- */

let typeIndex = null;
function dmTypes(refresh) {
	if (typeIndex && !refresh) return typeIndex;
	const set = new Set();
	const dme = fs.readdirSync(REPO).find(n => n.toLowerCase().endsWith(".dme"));
	if (!dme) return (typeIndex = set);
	const includes = fs.readFileSync(path.join(REPO, dme), "utf8").matchAll(/^#include\s+"([^"]+\.dm)"/gm);
	for (const [, inc] of includes) {
		let text;
		try { text = fs.readFileSync(path.join(REPO, ...inc.split(/[\\/]/)), "utf8"); } catch (e) { continue; }
		scanTypes(text, set);
	}
	return (typeIndex = set);
}

const ROOT_TYPES = new Set(["atom", "area", "turf", "obj", "mob", "datum", "client", "image", "world", "list", "savefile", "icon", "sound", "database", "exception", "regex", "matrix", "mutable_appearance", "generator", "particles", "callee"]);
const NOT_TYPES = new Set(["var", "proc", "verb", "tmp", "const", "global", "static", "return", "continue", "break", "else", "if", "for", "while", "do", "switch", "spawn", "sleep", "del", "new", "try", "catch", "throw", "goto", "set", "in", "to", "as", "step", "operator"]);
function addType(set, p) {
	const parts = p.split("/").filter(Boolean);
	for (let i = 1; i <= parts.length; i++) set.add("/" + parts.slice(0, i).join("/"));
}
// Finds type definitions: /a/b/c at the start of a line (a proc or var under it implies the type), and blocks nested by
// indentation under them. Good enough to tell whether a type exists.
function scanTypes(text, set) {
	const stack = [];	// {indent, path} of the open type blocks; path null for procs and var blocks
	let comment = false;
	for (const raw of text.split(/\r?\n/)) {
		let line = raw;
		if (comment) { const end = line.indexOf("*/"); if (end < 0) continue; line = " ".repeat(end + 2) + line.slice(end + 2); comment = false; }
		const open = line.indexOf("/*");
		if (open >= 0 && line.indexOf("*/", open) < 0) { comment = true; line = line.slice(0, open); }
		if (!line.trim() || /^\s*\/\//.test(line)) continue;
		const indent = /^\t*/.exec(line)[0].length;
		while (stack.length && stack[stack.length - 1].indent >= indent) stack.pop();
		const m = /^\t*(\/?[A-Za-z_]\w*(?:\/[A-Za-z_]\w*)*)\s*(\(|\/\/|\{|$)/.exec(line);
		if (!m) { if (indent === 0) stack.length = 0; continue; }
		let parts = m[1].split("/").filter(Boolean);
		const isProc = m[2] === "(";
		let base;
		if (indent === 0) {
			if (!m[1].startsWith("/") && !ROOT_TYPES.has(parts[0])) continue;
			base = [];
		} else {
			const parent = stack[stack.length - 1];
			if (!parent || parent.path == null || parent.indent !== indent - 1 || NOT_TYPES.has(parts[0]) && !isProc) {
				if (parent && parent.path != null && parent.indent === indent - 1 && NOT_TYPES.has(parts[0])) stack.push({indent, path: null});
				continue;
			}
			base = parent.path.split("/").filter(Boolean);
		}
		const cut = parts.findIndex(p => p === "proc" || p === "verb" || p === "var");
		const typeParts = base.concat(cut >= 0 ? parts.slice(0, cut) : isProc ? parts.slice(0, -1) : parts);
		if (typeParts.length) addType(set, "/" + typeParts.join("/"));
		stack.push({indent, path: cut >= 0 || isProc ? null : "/" + typeParts.join("/")});
	}
}

/* ==========================================================================================
   Live: the running local server, through world/Topic() (see _mind_control.dm)
   ========================================================================================== */

function readLive() {
	try {
		const j = JSON.parse(fs.readFileSync(LIVE_FILE, "utf8"));
		return j && j.port && j.token ? j : null;
	} catch (e) { return null; }
}

// A BYOND world/Topic() call: the query goes after a "?", the answer is a string or a number
function byondTopic(port, query, timeout = 5000) {
	return new Promise((resolve, reject) => {
		const q = Buffer.from("?" + query, "utf8");
		const head = Buffer.alloc(9);
		head[1] = 0x83;
		head.writeUInt16BE(q.length + 6, 2);
		const sock = net.connect({host: "127.0.0.1", port});
		const chunks = [];
		let done = false;
		const finish = (err, value) => { if (done) return; done = true; sock.destroy(); if (err) reject(err); else resolve(value); };
		sock.setTimeout(timeout, () => finish(new Error("timed out")));
		sock.on("connect", () => sock.write(Buffer.concat([head, q, Buffer.from([0])])));
		sock.on("data", d => {
			chunks.push(d);
			const buf = Buffer.concat(chunks);
			if (buf.length < 4 || buf.length < 4 + buf.readUInt16BE(2)) return;
			const size = buf.readUInt16BE(2), type = buf[4];
			if (type === 0x06) { let s = buf.subarray(5, 4 + size); if (s[s.length - 1] === 0) s = s.subarray(0, -1); finish(null, s.toString("utf8")); }
			else if (type === 0x2a) finish(null, String(buf.readFloatLE(5)));
			else finish(null, "");
		});
		sock.on("error", e => finish(e));
		sock.on("end", () => finish(new Error("the server closed the connection")));
	});
}

async function live(op, params = {}) {
	const info = readLive();
	if (!info) return {ok: false, offline: true, error: "No local server is running: " + rel(LIVE_FILE) + " is written by a server started from this repository, with a port (Dream Daemon, or the BYOND pager's Host), and compiled with DEVELOPER_MODE set to 1 in __DEFINES/__compile_options.dm."};
	const query = new URLSearchParams({mind_control: op});
	for (const [k, v] of Object.entries(params)) if (v !== undefined && v !== null && v !== false && v !== "") query.set(k, v === true ? "1" : String(v));
	query.set("token", info.token);
	let text;
	try { text = await byondTopic(info.port, query.toString()); }
	catch (e) { return {ok: false, offline: true, error: "The server that wrote " + rel(LIVE_FILE) + " doesn't answer on port " + info.port + " (" + e.message + "): it was probably shut down."}; }
	try {
		const r = JSON.parse(text);	// BYOND's json_encode() writes TRUE and FALSE as 1 and 0
		if (MC.isObj(r)) {
			r.ok = !!r.ok;
			for (const s of Array.isArray(r.schemas) ? r.schemas : []) if (MC.isObj(s) && "dirty" in s) s.dirty = !!s.dirty;
			for (const c of Array.isArray(r.coders) ? r.coders : []) if (MC.isObj(c) && "has_mind" in c) c.has_mind = !!c.has_mind;
		}
		return r;
	} catch (e) { return {ok: false, error: "The server answered something that isn't JSON: " + JSON.stringify(text.slice(0, 200)) + ". It probably wasn't compiled with DEVELOPER_MODE set to 1 in __DEFINES/__compile_options.dm, which the Mind Control live hook needs, and " + rel(LIVE_FILE) + " was left by an earlier server."}; }
}

// After a schema file changed: has the running server read it again, if there is one
async function liveAfterWrite(id) {
	if (!readLive()) return "";
	const r = await live("reload", id ? {id} : {});
	if (r.offline) return "\nLive: " + r.error;
	if (!r.ok) return "\nLive: the running server didn't reload it. " + r.error;
	return id ? "\nLive: reloaded in the running server, " + (r.users || 0) + " open UI(s) rebuilt." : "\nLive: the running server reloaded every schema.";
}

/* ==========================================================================================
   Rendering, with Mind Control's own page in a headless browser
   ========================================================================================== */

function findBrowser() {
	const given = ARGS.browser || process.env.MIND_CONTROL_BROWSER || process.env.CHROME_PATH;
	if (given) return given;
	const candidates = [];
	if (process.platform === "win32") {
		for (const base of [process.env.PROGRAMFILES, process.env["PROGRAMFILES(X86)"], process.env.LOCALAPPDATA].filter(Boolean))
			candidates.push(path.join(base, "Google", "Chrome", "Application", "chrome.exe"), path.join(base, "Microsoft", "Edge", "Application", "msedge.exe"), path.join(base, "Chromium", "Application", "chrome.exe"));
	} else if (process.platform === "darwin") {
		candidates.push("/Applications/Google Chrome.app/Contents/MacOS/Google Chrome", "/Applications/Microsoft Edge.app/Contents/MacOS/Microsoft Edge", "/Applications/Chromium.app/Contents/MacOS/Chromium");
	} else {
		for (const dir of (process.env.PATH || "").split(path.delimiter))
			for (const name of ["google-chrome", "google-chrome-stable", "chromium", "chromium-browser", "microsoft-edge", "microsoft-edge-stable"]) candidates.push(path.join(dir, name));
	}
	return candidates.find(p => { try { return fs.statSync(p).isFile(); } catch (e) { return false; } }) || null;
}

// Serves html/ and icons/ of the repository to the page, on 127.0.0.1 only
const CONTENT_TYPES = {".html": "text/html; charset=utf-8", ".js": "text/javascript; charset=utf-8", ".json": "application/json", ".png": "image/png", ".dmi": "image/png", ".css": "text/css"};
function startFileServer() {
	return new Promise((resolve, reject) => {
		const server = http.createServer(async (req, res) => {
			try {
				const relPath = decodeURIComponent(new URL(req.url, "http://localhost").pathname).replace(/^\/+/, "");
				const parts = relPath.split("/");
				if (!/^(html|icons)$/.test(parts[0]) || parts.some(p => p === ".." || p === "") || /[\\\0:]/.test(relPath)) throw new Error("not served");
				const file = path.join(REPO, ...parts);
				if (!(await fsp.stat(file)).isFile()) throw new Error("not a file");
				res.writeHead(200, {"content-type": CONTENT_TYPES[path.extname(file).toLowerCase()] || "application/octet-stream", "cache-control": "no-store"});
				if (req.method === "HEAD") res.end(); else fs.createReadStream(file).pipe(res);
			} catch (e) { res.writeHead(404); res.end(); }
		});
		server.on("error", reject);
		server.listen(0, "127.0.0.1", () => resolve(server));
	});
}

class Cdp {
	constructor(url) { this.url = url; this.id = 0; this.pending = new Map(); this.waiters = []; }
	open() {
		this.ws = new WebSocket(this.url);
		this.ws.onmessage = e => {
			const m = JSON.parse(e.data);
			if (m.id && this.pending.has(m.id)) {
				const {resolve, reject} = this.pending.get(m.id);
				this.pending.delete(m.id);
				if (m.error) reject(new Error(m.error.message || JSON.stringify(m.error))); else resolve(m.result);
			} else if (m.method) {
				this.waiters = this.waiters.filter(w => !(w.method === m.method && w.sessionId === m.sessionId && (w.resolve(m.params), true)));
			}
		};
		this.ws.onclose = () => { this.closed = true; for (const {reject} of this.pending.values()) reject(new Error("The browser went away.")); this.pending.clear(); };
		return new Promise((resolve, reject) => { this.ws.onopen = resolve; this.ws.onerror = () => reject(new Error("Can't connect to the browser.")); });
	}
	send(method, params = {}, sessionId) {
		return new Promise((resolve, reject) => {
			const id = ++this.id;
			this.pending.set(id, {resolve, reject});
			this.ws.send(JSON.stringify({id, method, params, sessionId}));
		});
	}
	event(method, sessionId, timeout = 15000) {
		return new Promise((resolve, reject) => {
			const w = {method, sessionId, resolve: v => { clearTimeout(t); resolve(v); }};
			const t = setTimeout(() => { this.waiters = this.waiters.filter(x => x !== w); reject(new Error(method + " didn't come.")); }, timeout);
			this.waiters.push(w);
		});
	}
}

let renderer = null;	// {proc, profile, server, cdp, sessionId}
async function getRenderer() {
	if (renderer && !renderer.cdp.closed) return renderer;
	await closeRenderer();
	const exe = findBrowser();
	if (!exe) throw new ToolError("render_schema needs Chrome, Edge or Chromium, and none was found. Point MIND_CONTROL_BROWSER at one.");
	const profile = fs.mkdtempSync(path.join(os.tmpdir(), "mind-control-mcp-"));
	const proc = spawn(exe, ["--headless=new", "--remote-debugging-port=0", "--user-data-dir=" + profile, "--no-first-run", "--no-default-browser-check",
		"--disable-extensions", "--disable-gpu", "--hide-scrollbars", "--mute-audio", "about:blank"], {stdio: ["ignore", "ignore", "pipe"]});
	let output = "";
	const wsUrl = await new Promise((resolve, reject) => {
		const timer = setTimeout(() => reject(new ToolError("The browser didn't start: " + output.slice(-400))), 20000);
		proc.stderr.on("data", d => {
			output = (output + d).slice(-4000);
			const m = /DevTools listening on (ws:\/\/\S+)/.exec(output);
			if (m) { clearTimeout(timer); resolve(m[1]); }
		});
		proc.on("error", e => { clearTimeout(timer); reject(new ToolError("Can't start " + exe + ": " + e.message)); });
		proc.on("exit", code => { clearTimeout(timer); reject(new ToolError("The browser quit (" + code + "): " + output.slice(-400))); });
	});
	const server = await startFileServer();
	const cdp = new Cdp(wsUrl);
	await cdp.open();
	const {targetId} = await cdp.send("Target.createTarget", {url: "about:blank"});
	const {sessionId} = await cdp.send("Target.attachToTarget", {targetId, flatten: true});
	await cdp.send("Page.enable", {}, sessionId);
	renderer = {proc, profile, server, cdp, sessionId, base: "http://127.0.0.1:" + server.address().port + "/"};
	log("renderer started:", exe);
	return renderer;
}

async function closeRenderer() {
	const r = renderer;
	renderer = null;
	if (!r) return;
	try { await Promise.race([r.cdp.send("Browser.close"), new Promise(res => setTimeout(res, 2000))]); } catch (e) { /* already gone */ }
	try { r.proc.kill(); } catch (e) { /* already gone */ }
	r.server.close();
	setTimeout(() => { try { fs.rmSync(r.profile, {recursive: true, force: true}); } catch (e) { /* still locked */ } }, 500);
}

let renderQueue = Promise.resolve();
function render(opts) {
	const run = renderQueue.then(() => renderNow(opts));
	renderQueue = run.catch(() => {});
	return run;
}

const PAD = 64;	// room around the view, for elements past its edges
async function renderNow({schema, zoom, crop, select, showHidden, view}) {
	const r = await getRenderer();
	const s = (method, params) => r.cdp.send(method, params, r.sessionId);
	await s("Emulation.setDeviceMetricsOverride", {width: 1400, height: 900, deviceScaleFactor: 1, mobile: false});
	await s("Emulation.setEmulatedMedia", {features: [{name: "prefers-color-scheme", value: "dark"}]});
	const loaded = r.cdp.event("Page.loadEventFired", r.sessionId);
	await s("Page.navigate", {url: r.base + PAGE});
	await loaded;
	const options = {schema, iconBase: r.base, zoom, select: select || null, showHidden: !!showHidden, view: view || undefined};
	const expr = `(async () => {
		for (let i = 0; i < 200 && !(window.__muiTest && window.__muiTest.render); i++) await new Promise(r => setTimeout(r, 25));
		${crop === "editor" ? "" : `const wrap = document.getElementById("canvasWrap");
		document.body.append(wrap);
		wrap.style.position = "absolute"; wrap.style.left = wrap.style.top = "${PAD}px"; wrap.style.margin = "0"; wrap.style.zIndex = "100000";`}
		return await window.__muiTest.render(${JSON.stringify(options)});
	})()`;
	const ev = await s("Runtime.evaluate", {expression: expr, awaitPromise: true, returnByValue: true, timeout: 30000});
	if (ev.exceptionDetails) throw new ToolError("The page failed to render: " + (ev.exceptionDetails.exception?.description || ev.exceptionDetails.text));
	const result = ev.result.value;
	const z = result.zoom, W = result.view.w * 32, H = result.view.h * 32, sc = result.screen;
	let clip;
	if (crop === "editor") clip = {x: 0, y: 0, width: 1400, height: 900};
	else if (crop === "screen" || !result.bbox) clip = {x: sc.left, y: sc.top, width: W * z, height: H * z};
	else {
		const b = result.bbox, m = 4 * z;
		const x0 = Math.max(0, sc.left + b.x0 * z - m), y0 = Math.max(0, sc.top + (H - b.y1) * z - m);
		clip = {x: x0, y: y0, width: sc.left + b.x1 * z + m - x0, height: sc.top + (H - b.y0) * z + m - y0};
	}
	if (crop !== "editor") await s("Emulation.setDeviceMetricsOverride", {width: Math.ceil(Math.max(clip.x + clip.width, sc.left + W * z) + PAD), height: Math.ceil(Math.max(clip.y + clip.height, sc.top + H * z) + PAD), deviceScaleFactor: 1, mobile: false});
	const shot = await s("Page.captureScreenshot", {format: "png", clip: {...clip, scale: 1}, captureBeyondViewport: true});
	return {result, png: shot.data};
}

/* ==========================================================================================
   Tools
   ========================================================================================== */

class ToolError extends Error {}
const text = t => ({content: [{type: "text", text: t}]});
const json = v => JSON.stringify(v, null, 2);

const PATH_HELP = "Paths look like \"children[0].elements[2].icon\", 0-based; \"elements[]\" means after the last element.";
const TOOLS = [
	{
		name: "list_schemas",
		description: "Lists the mind UI schemas (code/_onclick/mindUI/schemas/*.json): id, description, element and child counts, problems, and, when a local server is running, how many UIs use each one and which were changed in game without being saved.",
		inputSchema: {type: "object", properties: {}},
		async run() {
			const {schemas, warnings} = loadSchemas();
			const status = readLive() ? await live("status") : null;
			const liveById = new Map((status?.ok ? status.schemas : []).map(x => [x.id, x]));
			const rows = [];
			for (const [id, {file, data}] of schemas) {
				let elements = 0, children = 0;
				const count = n => { if (!MC.isObj(n)) return; elements += Array.isArray(n.elements) ? n.elements.length : 0; for (const c of Array.isArray(n.children) ? n.children : []) { children++; count(c); } };
				count(data);
				const problems = await validate(data), l = liveById.get(id);
				rows.push({id, file, description: data.description || "", elements, children,
					errors: problems.filter(p => p.level === "error").length, warnings: problems.filter(p => p.level !== "error").length,
					...(l ? {open_in_game: l.users, changed_in_game: !!l.dirty} : {})});
			}
			for (const [id, l] of liveById) if (!schemas.has(id)) rows.push({id, file: null, note: "Only in the running server: made in Mind Control and never saved.", open_in_game: l.users});
			let out = json(rows);
			if (warnings.length) out += "\n\nWarnings:\n" + warnings.map(w => "  " + w).join("\n");
			out += "\n\n" + (status ? (status.ok ? "A local server is running on port " + status.port + "." : "Live: " + status.error) : "No local server is running.");
			return text(out);
		},
	},
	{
		name: "get_schema",
		description: "Returns a schema's JSON as it is in its file, with its problems. The format is documented in code/_onclick/mindUI/schemas/README.md.",
		inputSchema: {type: "object", properties: {id: {type: "string", description: "The schema id, which is its file name without .json."}}, required: ["id"]},
		async run({id}) {
			const {file, text: content, data} = readSchema(id);
			let out = rel(file) + ":\n" + content.replace(/\r\n/g, "\n") + "\n" + problemText(await validate(data));
			if (readLive()) {
				const status = await live("status");
				const l = status.ok && status.schemas.find(x => x.id === id);
				if (l && l.dirty) out += "\nThe running server has unsaved changes to it, made in game, which the file doesn't have.";
			}
			return text(out);
		},
	},
	{
		name: "validate_schema",
		description: "Checks a schema like the server does when it loads it (keys, values, icons, DM types), and that its icon states exist. Give either the id of a schema file or a schema object.",
		inputSchema: {type: "object", properties: {id: {type: "string"}, schema: {type: "object", description: "A whole schema, instead of id."}}},
		async run({id, schema}) {
			const data = schema !== undefined ? schema : readSchema(id).data;
			return text(problemText(await validate(data)));
		},
	},
	{
		name: "create_schema",
		description: "Creates a new schema file, empty or copied from another schema. Then edit it with edit_schema, or replace it with write_schema.",
		inputSchema: {type: "object", properties: {
			id: {type: "string", description: "Lowercase letters, digits and underscores."},
			copy_from: {type: "string", description: "The id of a schema to copy."},
			description: {type: "string"},
		}, required: ["id"]},
		async run({id, copy_from, description}) {
			checkId(id);
			if (fs.existsSync(schemaFile(id))) throw new ToolError("There already is a schema \"" + id + "\".");
			const data = copy_from ? readSchema(copy_from).data : NEW_SCHEMA(id);
			data.id = id;
			if (description !== undefined) data.description = description;
			const file = writeSchema(id, data);
			return text("Created " + rel(file) + ".\n" + problemText(await validate(data)) + await liveAfterWrite(id));
		},
	},
	{
		name: "write_schema",
		description: "Writes a whole schema to code/_onclick/mindUI/schemas/<id>.json, creating or replacing it, in the format Mind Control saves. It's refused if the schema has errors, unless force is set. When a local server is running, it reloads the schema, which rebuilds its open UIs.",
		inputSchema: {type: "object", properties: {
			schema: {type: "object", description: "The whole schema, with its id."},
			force: {type: "boolean", description: "Write it even if it has errors."},
		}, required: ["schema"]},
		async run({schema, force}) {
			if (!MC.isObj(schema)) throw new ToolError("schema must be a JSON object.");
			checkId(schema.id);
			const problems = await validate(schema);
			if (!force && problems.some(p => p.level === "error")) throw new ToolError("Not written: " + problemText(problems));
			const file = writeSchema(schema.id, schema);
			return text("Wrote " + rel(file) + ".\n" + problemText(problems) + await liveAfterWrite(schema.id));
		},
	},
	{
		name: "edit_schema",
		description: "Changes parts of a schema file. The edits are applied in order, and written together only if they all apply and the schema has no errors after them (unless force is set). " + PATH_HELP + " When a local server is running, it reloads the schema, which rebuilds its open UIs.",
		inputSchema: {type: "object", properties: {
			id: {type: "string"},
			edits: {type: "array", items: {type: "object", properties: {
				op: {type: "string", enum: ["set", "insert", "remove"], description: "set (the default) replaces or adds the value, null removes a key; insert puts it at an index of an array, moving the next entries; remove deletes a key or an entry."},
				path: {type: "string"},
				value: {description: "Any JSON value. Not needed by remove."},
			}, required: ["path"]}},
			force: {type: "boolean", description: "Write it even if it has errors."},
		}, required: ["id", "edits"]},
		async run({id, edits, force}) {
			const {data} = readSchema(id);
			if (!Array.isArray(edits) || !edits.length) throw new ToolError("edits must be a non-empty array.");
			for (const [i, e] of edits.entries()) {
				const error = MC.applyEdit(data, MC.isObj(e) ? e : {});
				if (error) throw new ToolError("Nothing was written: edit " + i + " (" + JSON.stringify(e && e.path) + ") failed: " + error);
			}
			if (data.id !== id) throw new ToolError("Nothing was written: edits can't change the id. Write the schema under its new id with write_schema, then delete_schema the old one.");
			const problems = await validate(data);
			if (!force && problems.some(p => p.level === "error")) throw new ToolError("Nothing was written: " + problemText(problems));
			writeSchema(id, data);
			return text("Applied " + edits.length + " edit(s) to " + MC.SCHEMA_DIR + "/" + id + ".json.\n" + problemText(problems) + await liveAfterWrite(id));
		},
	},
	{
		name: "delete_schema",
		description: "Deletes a schema file. Code that opens it by id will warn and open nothing.",
		inputSchema: {type: "object", properties: {id: {type: "string"}}, required: ["id"]},
		async run({id}) {
			const {file} = readSchema(id);
			fs.unlinkSync(file);
			return text("Deleted " + rel(file) + "." + await liveAfterWrite(null));
		},
	},
	{
		name: "render_schema",
		description: "Draws a schema the way Mind Control's preview does, with the real icons, and returns a PNG with the position of every element. Give the id of a schema file, or a schema to try before writing it. preview_data replaces the schema's preview_data, to see its templates, conditions and repeats with other data.",
		inputSchema: {type: "object", properties: {
			id: {type: "string"},
			schema: {type: "object", description: "A whole schema, instead of id."},
			preview_data: {type: "object", description: "The data the UI reads, like its host's mind_ui_data() would return."},
			crop: {type: "string", enum: ["ui", "screen", "editor"], description: "ui (the default): around what is drawn; screen: the whole game view; editor: Mind Control's whole page."},
			zoom: {type: "number", description: "1 to 4, default 2."},
			select: {type: "string", description: "A path, like children[0].elements[1], to draw a selection box around."},
			show_hidden: {type: "boolean", description: "Outline what show_if hides."},
			view: {type: "object", properties: {w: {type: "integer"}, h: {type: "integer"}}, description: "The view in tiles, default 15x15."},
		}},
		async run({id, schema, preview_data, crop, zoom, select, show_hidden, view}) {
			const data = schema !== undefined ? schema : readSchema(id).data;
			if (!MC.isObj(data)) throw new ToolError("schema must be a JSON object.");
			if (preview_data !== undefined) data.preview_data = preview_data;
			const z = Math.min(4, Math.max(1, Math.round(Number(zoom) || 2)));
			const v = view && Number.isInteger(view.w) && Number.isInteger(view.h) ? {w: Math.min(41, Math.max(1, view.w)), h: Math.min(41, Math.max(1, view.h))} : null;
			const {result, png} = await render({schema: data, zoom: z, crop: crop || "ui", select, showHidden: show_hidden, view: v});
			const lines = result.items.map(it => {
				const bits = [it.path || "(root)", it.kind];
				if (it.id) bits.push("id=" + it.id);
				if (it.type) bits.push("type=" + it.type);
				bits.push("at " + it.x + "," + it.y);
				if (it.icon) bits.push(it.w + "x" + it.h, it.icon + (it.state != null ? ":" + JSON.stringify(it.state) : ""));
				if (it.missing) bits.push("MISSING ICON");
				if (it.text) bits.push("text=" + JSON.stringify(it.text) + (it.text_box ? " in " + it.text_box.w + "x" + it.text_box.h + " at " + it.text_box.x + "," + it.text_box.y : ""));
				if (it.hidden) bits.push("hidden by show_if");
				return "  " + bits.join(" ");
			});
			const b = result.bbox;
			const summary = "Rendered \"" + result.id + "\" at zoom " + result.zoom + ", in a " + result.view.w + "x" + result.view.h + " tile view (" + result.view.w * 32 + "x" + result.view.h * 32 + " px). " +
				"Positions are pixels from the bottom left of the view; repeated children appear once per copy.\n" +
				(b ? "Drawn between " + b.x0 + "," + b.y0 + " and " + b.x1 + "," + b.y1 + ".\n" : "Nothing is drawn.\n") +
				lines.join("\n") + "\n" + problemText(await validate(data));
			return {content: [{type: "image", data: png, mimeType: "image/png"}, {type: "text", text: summary}]};
		},
	},
	{
		name: "list_icons",
		description: "Lists the .dmi and .png files under a folder of icons/ (default icons/ui), whose names contain query if given.",
		inputSchema: {type: "object", properties: {dir: {type: "string"}, query: {type: "string"}}},
		async run({dir, query}) {
			const icons = listIcons(dir, query);
			return text(icons.length ? icons.slice(0, 500).join("\n") + (icons.length > 500 ? "\n(" + (icons.length - 500) + " more, narrow it with query)" : "") : "None found.");
		},
	},
	{
		name: "icon_states",
		description: "The size of an icon file's frames and its states, with their directions and frames.",
		inputSchema: {type: "object", properties: {icon: {type: "string", description: "Like icons/ui/mind_ui.dmi"}}, required: ["icon"]},
		async run({icon}) {
			if (!MC.validIconPath(icon)) throw new ToolError("Icons are .dmi or .png files under icons/.");
			const meta = await iconInfo(icon);
			if (!meta) throw new ToolError("There is no readable " + icon + ".");
			return text(icon + ": " + meta.width + "x" + meta.height + ", " + meta.states.length + " state(s)\n" +
				meta.states.map(s => "  " + JSON.stringify(s.name) + (s.dirs > 1 ? " dirs=" + s.dirs : "") + (s.frames > 1 ? " frames=" + s.frames : "") + (s.movement ? " movement" : "")).join("\n"));
		},
	},
	{
		name: "list_dm_types",
		description: "Lists the DM types under a base type, read from the code the .dme includes: what an element's or child's \"type\" can be. base defaults to /obj/abstract/mind_ui_element; use /datum/mind_ui for child UIs, or /obj/item for item_types.",
		inputSchema: {type: "object", properties: {
			base: {type: "string"},
			query: {type: "string", description: "Only the types containing it."},
			refresh: {type: "boolean", description: "Read the code again, after it changed."},
		}},
		async run({base, query, refresh}) {
			const root = (base || "/obj/abstract/mind_ui_element").replace(/\/$/, "");
			const all = [...dmTypes(refresh)].filter(t => (t === root || t.startsWith(root + "/")) && (!query || t.includes(query))).sort();
			return text(all.length ? all.slice(0, 500).join("\n") + (all.length > 500 ? "\n(" + (all.length - 500) + " more, narrow it with query)" : "") : "No types under " + root + (query ? " containing " + query : "") + ".");
		},
	},
	{
		name: "live_status",
		description: "Whether a local server is running, the schemas it has loaded (users: how many UIs are built from each; dirty: changed in game and not saved), and who can see previews: the connected clients with +DEBUG.",
		inputSchema: {type: "object", properties: {}},
		async run() { return liveResult(await live("status")); },
	},
	{
		name: "live_reload",
		description: "Has the running local server read a schema file again (or all of them without id), which rebuilds the UIs built from it. Writing tools already do it. It's refused when the schema was changed in game and not saved, unless force is set.",
		inputSchema: {type: "object", properties: {id: {type: "string"}, force: {type: "boolean"}}},
		async run({id, force}) { return liveResult(await live("reload", {id, force})); },
	},
	{
		name: "live_preview",
		description: "Opens a schema as a preview window on the screen of a connected client with +DEBUG (ckey, or the only one), with its preview_data. Clicking its buttons does nothing but log the action: see live_actions. To test a schema with real procs, open it from code instead: mind.OpenSchemaWindow(id, host).",
		inputSchema: {type: "object", properties: {id: {type: "string"}, ckey: {type: "string"}}, required: ["id"]},
		async run({id, ckey}) { return liveResult(await live("preview", {id, ckey})); },
	},
	{
		name: "live_close",
		description: "Closes the preview windows on a client's screen (ckey, or the only client with +DEBUG).",
		inputSchema: {type: "object", properties: {ckey: {type: "string"}}},
		async run({ckey}) { return liveResult(await live("close", {ckey})); },
	},
	{
		name: "live_actions",
		description: "What the buttons of previews did since seq number since: their action and params, as the host's mind_ui_act() would get them. The last seq is in every answer.",
		inputSchema: {type: "object", properties: {since: {type: "integer"}}},
		async run({since}) { return liveResult(await live("actions", {since: Number.isInteger(since) ? since : undefined})); },
	},
];

function liveResult(r) {
	const out = text(json(r));
	if (!r.ok) out.isError = true;
	return out;
}

/* ==========================================================================================
   MCP over stdio: JSON-RPC 2.0, one message per line
   ========================================================================================== */

const PROTOCOLS = ["2025-06-18", "2025-03-26", "2024-11-05"];
const INSTRUCTIONS = `Mind Control edits data-driven mind UIs: JSON schemas in ${MC.SCHEMA_DIR}/, documented in its README.md, which a vgstation13 server builds into on-screen UIs.
Work like this: list_schemas, get_schema, then edit_schema (small changes by path) or write_schema (a whole schema), then render_schema to look at the result. The writing tools check the schema first, and reload it into a local server when one is running, so UIs open in game change at once; live_preview shows it on a coder's screen and live_actions tells what its buttons sent.
Schemas never name procs: a button sends its action and params to its host's mind_ui_act(), and templates, show_if and repeat read the host's mind_ui_data(). Those are DM code.`;

function reply(id, result) { process.stdout.write(JSON.stringify({jsonrpc: "2.0", id, result}) + "\n"); }
function replyError(id, code, message) { process.stdout.write(JSON.stringify({jsonrpc: "2.0", id, error: {code, message}}) + "\n"); }

async function handle(msg) {
	const {id, method, params} = msg;
	const isRequest = id !== undefined && id !== null;
	switch (method) {
		case "initialize":
			return reply(id, {
				protocolVersion: PROTOCOLS.includes(params?.protocolVersion) ? params.protocolVersion : PROTOCOLS[0],
				capabilities: {tools: {}},
				serverInfo: {name: "mind-control", version: VERSION},
				instructions: INSTRUCTIONS,
			});
		case "ping":
			return isRequest && reply(id, {});
		case "tools/list":
			return reply(id, {tools: TOOLS.map(({name, description, inputSchema}) => ({name, description, inputSchema}))});
		case "tools/call": {
			const tool = TOOLS.find(t => t.name === params?.name);
			if (!tool) return replyError(id, -32602, "Unknown tool: " + params?.name);
			try { return reply(id, await tool.run(params.arguments || {})); }
			catch (e) {
				if (!(e instanceof ToolError)) log(tool.name, "failed:", e.stack || e);
				return reply(id, {content: [{type: "text", text: e instanceof ToolError ? e.message : tool.name + " failed: " + e.message}], isError: true});
			}
		}
		default:
			if (isRequest && !method?.startsWith("notifications/")) replyError(id, -32601, "Unknown method: " + method);
	}
}

async function shutdown() {
	await closeRenderer();
	process.exit(0);
}

function serveMcp() {
	const rl = readline.createInterface({input: process.stdin});
	rl.on("line", line => {
		if (!line.trim()) return;
		let msg;
		try { msg = JSON.parse(line); } catch (e) { return replyError(null, -32700, "Parse error"); }
		for (const m of Array.isArray(msg) ? msg : [msg]) handle(m).catch(e => { log("error:", e.stack || e); if (m.id != null) replyError(m.id, -32603, e.message); });
	});
	rl.on("close", shutdown);
	log("serving", rel(SCHEMA_DIR), "of", REPO);
}

/* ==========================================================================================
   Command line: the same tools, for agents that run commands and for people
   ========================================================================================== */

const CLI = "node tools/mind_control_mcp/server.mjs";
const firstSentence = s => s.split(/(?<=\.)\s/)[0];
const findTool = name => TOOLS.find(t => t.name === name.replace(/-/g, "_"));

function cliHelp() {
	return `Mind Control: read, check, edit, render and live reload the mind UI schemas of ${MC.SCHEMA_DIR}/.
Their format is documented in its README.md.

  ${CLI}                     the MCP server, over stdio, for MCP clients
  ${CLI} <tool> [options]    runs a tool and prints what it returns
  ${CLI} <tool> --help       a tool's options
  ${CLI} --watch             reloads every schema file you save into the running server

Tools:
${TOOLS.map(t => "  " + t.name.padEnd(15) + " " + firstSentence(t.description)).join("\n")}

Options are --name value, or --name=value. A tool's id can come first instead: render_schema example_panel --zoom 3
Values that are JSON (schema, edits, preview_data, view) can be given inline, as @file, or as - to read stdin.
--json gives all the options as one JSON object, the way MCP clients send them.
Images are written to --out <file>, or to a temporary file, and their path is printed.
The exit code is 1 when the tool fails, and 2 when the command line is wrong.

Every mode takes --repo <path> (default: the repository this file is in), --live <file> (default:
data/mind_control_live.json) and --browser <exe> (default: the first Chrome, Edge or Chromium found).
`;
}

function cliToolHelp(tool) {
	const props = tool.inputSchema.properties || {}, required = tool.inputSchema.required || [];
	const lines = Object.entries(props).map(([key, p]) => {
		const type = p.type === "boolean" ? "" : " <" + (p.enum ? p.enum.join("|") : p.type === "string" || p.type === "integer" || p.type === "number" ? p.type : "json") + ">";
		return "  --" + key + type + (required.includes(key) ? " (required)" : "") + (p.description ? "\n      " + p.description : "");
	});
	return `${CLI} ${tool.name}${"id" in props ? " [id]" : ""} [options]

${tool.description}

${lines.length ? "Options:\n" + lines.join("\n") : "No options."}
  --json <json>
      All the options as one object.${tool.name === "render_schema" ? "\n  --out <file>\n      Where to write the PNG. Default: a temporary file." : ""}
`;
}

// JSON given inline, as @file, or as - for stdin
function cliJson(raw, what) {
	const text = raw === "-" ? fs.readFileSync(0, "utf8") : raw.startsWith("@") ? fs.readFileSync(raw.slice(1), "utf8") : raw;
	try { return JSON.parse(text); } catch (e) { throw new ToolError(what + " isn't valid JSON: " + e.message); }
}

// The tool's arguments, from its options
function cliArgs(tool, argv) {
	const props = tool.inputSchema.properties || {};
	const args = {};
	let out = null;
	for (let i = 0; i < argv.length; i++) {
		const a = argv[i];
		if (!a.startsWith("--")) {
			if ("id" in props && args.id === undefined) { args.id = a; continue; }
			throw new ToolError("Unexpected argument \"" + a + "\".");
		}
		const eq = a.indexOf("=");
		const key = a.slice(2, eq < 0 ? undefined : eq).replace(/-/g, "_");
		const p = props[key];
		if (p?.type === "boolean") {
			const v = eq < 0 ? "true" : a.slice(eq + 1);
			if (v !== "true" && v !== "false") throw new ToolError("--" + key + " is true or false.");
			args[key] = v === "true";
			continue;
		}
		const raw = eq < 0 ? argv[++i] : a.slice(eq + 1);
		if (raw === undefined) throw new ToolError("--" + key + " needs a value.");
		if (key === "out") out = path.resolve(raw);
		else if (key === "json") {
			const all = cliJson(raw, "--json");
			if (!MC.isObj(all)) throw new ToolError("--json must be an object.");
			Object.assign(args, all);
		}
		else if (!p) throw new ToolError(tool.name + " has no option --" + key + ".");
		else if (p.type === "string") args[key] = raw;
		else if (p.type === "integer" || p.type === "number") {
			const n = Number(raw);
			if (raw.trim() === "" || !Number.isFinite(n) || (p.type === "integer" && !Number.isInteger(n))) throw new ToolError("--" + key + " must be " + (p.type === "integer" ? "a whole number." : "a number."));
			args[key] = n;
		}
		else args[key] = cliJson(raw, "--" + key);
	}
	for (const key of tool.inputSchema.required || []) if (args[key] === undefined) throw new ToolError("--" + key + " is required.");
	return {args, out};
}

async function runCli(name, argv) {
	const tool = findTool(name);
	if (!tool) {
		process.stderr.write("There is no tool \"" + name + "\". " + CLI + " help lists them.\n");
		return void (process.exitCode = 2);
	}
	if (ARGS.help) return void process.stdout.write(cliToolHelp(tool));
	let call;
	try { call = cliArgs(tool, argv); }
	catch (e) {
		process.stderr.write(e.message + "\n" + CLI + " " + tool.name + " --help lists its options.\n");
		return void (process.exitCode = 2);
	}
	let result;
	try { result = await tool.run(call.args); }
	catch (e) { result = {content: [{type: "text", text: e instanceof ToolError ? e.message : tool.name + " failed: " + (e.stack || e.message)}], isError: true}; }
	finally { await closeRenderer(); }
	for (const c of result.content) {
		if (c.type === "image") {
			const file = call.out || path.join(os.tmpdir(), "mind-control-" + (call.args.id || "schema") + "-" + Date.now() + ".png");
			fs.mkdirSync(path.dirname(file), {recursive: true});
			fs.writeFileSync(file, Buffer.from(c.data, "base64"));
			process.stdout.write("Image: " + file + "\n");
		}
		else (result.isError ? process.stderr : process.stdout).write(c.text.replace(/\n?$/, "\n"));
	}
	if (result.isError) process.exitCode = 1;
}

/* ==========================================================================================
   --watch: reload saved schema files into the running server
   ========================================================================================== */

function watch() {
	const timers = new Map();
	const status = readLive();
	console.log("Watching " + rel(SCHEMA_DIR) + "; " + (status ? "schemas you save reload into the server on port " + status.port + "." : "no server is running yet, start one from this repository.") + " Ctrl+C stops.");
	fs.watch(SCHEMA_DIR, (event, name) => {
		if (!name || !name.toLowerCase().endsWith(".json")) return;
		clearTimeout(timers.get(name));
		timers.set(name, setTimeout(async () => {
			timers.delete(name);
			const id = name.slice(0, -5), file = path.join(SCHEMA_DIR, name);
			const time = new Date().toLocaleTimeString();
			if (!fs.existsSync(file)) { console.log(time + " " + name + " was deleted." + (await liveAfterWrite(null)).replace(/^\n/, " ")); return; }
			const r = readSchemaText(fs.readFileSync(file, "utf8"));
			if (r.error) { console.log(time + " " + name + ": " + r.error + " Not reloaded."); return; }
			if (r.data.id !== id) { console.log(time + " " + name + " has the id " + JSON.stringify(r.data.id) + ", it should be \"" + id + "\". Not reloaded."); return; }
			const errors = (await validate(r.data)).filter(p => p.level === "error");
			const result = await live("reload", {id});
			console.log(time + " " + name + ": " + (result.ok ? "reloaded, " + (result.users || 0) + " open UI(s) rebuilt" : result.error) + (errors.length ? " (" + errors.length + " error(s), validate_schema lists them)" : "") + ".");
		}, 200));
	});
}

process.on("SIGINT", shutdown);
process.on("SIGTERM", shutdown);
if (ARGS.watch) watch();
else if (ARGS.command === "help" || (ARGS.help && !ARGS.command)) {
	const tool = ARGS.command === "help" && ARGS.rest[0] ? findTool(ARGS.rest[0]) : null;
	process.stdout.write(tool ? cliToolHelp(tool) : cliHelp());
}
else if (ARGS.command) runCli(ARGS.command, ARGS.rest);
else serveMcp();
