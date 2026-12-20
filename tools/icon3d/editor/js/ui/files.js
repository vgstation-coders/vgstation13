// Opening and saving. Browsers with the File System Access API save in place; others download the file.
"use strict";
(function (I3D) {
	const { $, el, ask, tell, toast } = I3D.dom;
	const MAX_FILE = 100 * 1024 * 1024;
	const TYPES = [{ description: "BYOND icons", accept: { "image/png": [".dmi", ".png"] } }];

	const is3D = name => /\.3d\.dmi$/i.test(name);
	const name3D = name => name.replace(/(\.3d)?\.(dmi|png)$/i, "") + ".3d.dmi";

	class Files {
		#editor;

		constructor(editor) {
			this.#editor = editor;
			$("file-input").addEventListener("change", async event => {
				const files = [...event.target.files].map(file => ({ file, handle: null }));
				event.target.value = "";
				this.#chosen?.(files);
			});
			document.addEventListener("dragover", event => {
				if (event.dataTransfer.types.includes("Files")) {
					event.preventDefault();
					document.body.classList.add("is-dropping");
				}
			});
			document.addEventListener("dragleave", event => {
				if (!event.relatedTarget)
					document.body.classList.remove("is-dropping");
			});
			document.addEventListener("drop", event => this.#drop(event));
			window.addEventListener("beforeunload", event => {
				if (editor.isDirty)
					event.preventDefault();
			});
		}

		#chosen = null;

		/**
		 * Asks for files
		 * @returns {Promise<{file: File, handle: FileSystemFileHandle?}[]>} None if it was cancelled
		 */
		async #choose() {
			if (!window.showOpenFilePicker) {
				return new Promise(resolve => {
					this.#chosen = resolve;
					$("file-input").click();
				});
			}
			try {
				const handles = await window.showOpenFilePicker({ multiple: true, types: TYPES });
				return await Promise.all(handles.map(async handle => ({ file: await handle.getFile(), handle })));
			} catch (error) {
				if (error.name === "AbortError")
					return [];
				throw error;
			}
		}

		async #drop(event) {
			if (!event.dataTransfer.types.includes("Files"))
				return;
			event.preventDefault();
			document.body.classList.remove("is-dropping");
			if (document.querySelector("dialog[open]"))
				return;
			// Both have to be asked for before anything is waited for
			const dropped = [...event.dataTransfer.items].filter(({ kind }) => kind === "file")
				.map(item => ({ file: item.getAsFile(), handle: item.getAsFileSystemHandle?.() ?? null }));
			const files = await Promise.all(dropped.map(async ({ file, handle }) => ({ file, handle: await handle })));
			await this.take(files.filter(({ file, handle }) => file && handle?.kind !== "directory"));
		}

		async open() {
			await this.take(await this.#choose());
		}

		/** Reads one file, or says what's wrong with it */
		async #read({ file, handle }) {
			try {
				if (file.size > MAX_FILE)
					throw new Error("The file is too large.");
				const bytes = new Uint8Array(await file.arrayBuffer());
				return { name: file.name, handle, lastModified: file.lastModified, bytes, doc: await I3D.dmi.read(bytes) };
			} catch (error) {
				await tell(`${file.name} can't be opened`, error.message);
				return null;
			}
		}

		/** Opens files: a 3D one to edit, and a 2D one to make models from */
		async take(files) {
			const known = files.filter(({ file }) => /\.(dmi|png)$/i.test(file.name));
			if (files.length && !known.length) {
				await tell("These files can't be opened", "Open a .3d.dmi, the .dmi it's for, or both.");
				return;
			}
			document.body.classList.add("is-busy");
			try {
				const read = [];
				for (const file of known)
					read.push(await this.#read(file));
				const file3D = read.find(each => each && is3D(each.name));
				const file2D = read.find(each => each && !is3D(each.name));
				if (file3D) {
					if (!await this.letGo())
						return;
					this.#editor.open(file3D.doc, file3D);
				}
				if (file2D)
					await this.#useSprites(file2D);
			} finally {
				document.body.classList.remove("is-busy");
			}
			this.#editor.refresh();
		}

		async #useSprites(file) {
			const { doc } = this.#editor;
			const isFor = doc && name3D(file.name).toLowerCase() === this.#editor.file.name.toLowerCase();
			if (doc && !isFor) {
				const answer = await ask(`Use ${file.name}?`, [
					el("p", {}, `It isn't the 2D icon of ${this.#editor.file.name}, going by its name.`)
				], { accept: `Use it for ${this.#editor.file.name}`, other: { text: "Start a new 3D file for it", value: "new" } });
				if (!answer || (answer === "new" && !await this.letGo()))
					return;
				if (answer === "new")
					this.#startFor(file);
			} else if (!doc) {
				this.#startFor(file);
			}
			this.#editor.sprites = { name: file.name, doc: file.doc };
			const { width, height } = this.#editor.doc;
			if (file.doc.width !== width || file.doc.height !== height) {
				await tell("The icons aren't the same size", `${file.name} has icons of ${file.doc.width} by ${file.doc.height} pixels, and ` +
					`${this.#editor.file.name} ${width} by ${height}. Each 3D texture has to be as large as the 2D icon.`);
			}
		}

		// Starts an empty 3D file beside a 2D one
		#startFor({ name, doc }) {
			this.#editor.open(I3D.dmi.create(doc.width, doc.height), { name: name3D(name), handle: null, lastModified: 0, bytes: null });
		}

		/** Asks what to do about unsaved work. False means to stay. */
		async letGo() {
			const { isDirty, file } = this.#editor;
			if (!isDirty)
				return true;
			const answer = await ask(`Save ${file.name} first?`, [el("p", {}, "It has changes that aren't saved.")],
				{ accept: "Save", other: { text: "Don't save", value: "drop" } });
			return answer === "drop" || (answer === "ok" && await this.save());
		}

		/** Opens another 3D file, for overlays that are drawn on its models */
		async openOther() {
			const [chosen] = await this.#choose();
			const file = chosen && await this.#read(chosen);
			if (!file)
				return;
			this.#editor.otherFile = { name: file.name, doc: file.doc };
			toast(`Now pick a model of ${file.name} under Drawn on.`);
			this.#editor.refresh();
		}

		// ---- Saving ----

		/** Saves in place if the browser can, else as a new file. False if it wasn't saved. */
		async save() {
			const { file, committed, saved } = this.#editor;
			if (!committed)
				return false;
			if (!file.handle)
				return this.saveAs();
			try {
				if (committed === saved) {
					toast("There's nothing to save.");
					return true;
				}
				const now = await file.handle.getFile();
				if (now.lastModified !== file.lastModified) {
					const answer = await ask(`${file.name} was changed by something else`, [
						el("p", {}, "It isn't the file you opened any more. Saving replaces what it has now.")
					], { accept: "Replace it", other: { text: "Save as another file", value: "other" } });
					if (answer !== "ok")
						return answer === "other" && this.saveAs();
				}
				return await this.#writeTo(file.handle, committed);
			} catch (error) {
				await tell("It couldn't be saved", `${error.message}\nUse Save as to save it somewhere else.`);
				return false;
			}
		}

		async saveAs() {
			const { file, committed } = this.#editor;
			if (!committed)
				return false;
			if (!window.showSaveFilePicker)
				return this.download();
			try {
				return await this.#writeTo(await window.showSaveFilePicker({ suggestedName: file.name, types: TYPES }), committed);
			} catch (error) {
				if (error.name !== "AbortError")
					await tell("It couldn't be saved", error.message);
				return false;
			}
		}

		// A file that wasn't changed is written as it was, byte for byte
		#encode(doc) {
			const { bytes } = this.#editor.file;
			return bytes && doc === this.#editor.saved ? bytes : I3D.dmi.write(doc);
		}

		async #writeTo(handle, doc) {
			const bytes = await this.#encode(doc);
			const stream = await handle.createWritable();
			await stream.write(bytes);
			await stream.close();
			const { lastModified } = await handle.getFile();
			this.#editor.markSaved(doc, { name: handle.name, handle, lastModified, bytes });
			toast(is3D(handle.name) ? `Saved ${handle.name}.` : `Saved ${handle.name}. The game only uses it if its name ends in .3d.dmi.`);
			return true;
		}

		async download() {
			const { committed, file } = this.#editor;
			const bytes = await this.#encode(committed);
			const link = el("a", { href: URL.createObjectURL(new Blob([bytes], { type: "image/png" })), download: file.name });
			link.click();
			setTimeout(() => URL.revokeObjectURL(link.href), 60000);
			this.#editor.markSaved(committed, { ...file, bytes });
			toast(`Downloaded ${file.name}. Put it beside the 2D icon.`);
			return true;
		}
	}

	I3D.Files = Files;
})(globalThis.I3D ??= {});
