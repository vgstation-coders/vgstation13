// Opening and saving. Browsers with the File System Access API save in place; others download the file.
//
// A file that's already there can hold other people's models, so nothing is written over one before it's been read.
// showSaveFilePicker() can't be used for that reason: browsers empty the file that's picked in it before the page gets it.
"use strict";
(function (I3D) {
	const { $, el, ask, tell, toast, listNames } = I3D.dom;
	const MAX_FILE = 100 * 1024 * 1024;
	const TYPES = [{ description: "BYOND icons", accept: { "image/png": [".dmi", ".png"] } }];

	const is3D = name => /\.3d\.dmi$/i.test(name);
	const name3D = name => name.replace(/(\.3d)?\.(dmi|png)$/i, "") + ".3d.dmi";

	const isSameSize = (a, b) => a.width === b.width && a.height === b.height;
	const count = (number, what) => `${number} ${what}${number === 1 ? "" : "s"}`;
	const paragraph = text => el("p", {}, text);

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
				const handles = await window.showOpenFilePicker({ multiple: true, types: TYPES, startIn: this.#folderOf });
				return await Promise.all(handles.map(async handle => ({ file: await handle.getFile(), handle })));
			} catch (error) {
				if (error.name === "AbortError")
					return [];
				throw error;
			}
		}

		/** A file in the folder that dialogs should start in, if it's known */
		get #folderOf() { return this.#editor.file.handle ?? this.#editor.sprites?.handle ?? undefined; }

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
				if (file3D && !await this.#open3D(file3D))
					return;
				if (file2D)
					await this.#useSprites(file2D);
			} finally {
				document.body.classList.remove("is-busy");
			}
			this.#editor.refresh();
		}

		// False if it was cancelled. New models are added to the file that they're for.
		async #open3D(file) {
			const { committed, file: { isNew, name } } = this.#editor;
			const isTheirs = isNew && committed.states.length && name.toLowerCase() === file.name.toLowerCase();
			if (!isTheirs || !isSameSize(committed, file.doc)) {
				if (!await this.letGo())
					return false;
				this.#editor.open(file.doc, file);
				return true;
			}
			const { different } = I3D.merge.compare(committed, file.doc);
			if (different.length) {
				const answer = await ask(`Add your new models to ${file.name}?`,
					[paragraph(`It has its own ${listNames(different)}. Yours will be used instead, unless you rename yours first.`)], { accept: "Add mine" });
				if (answer !== "ok")
					return false;
			}
			this.#editor.rebase(doc => I3D.merge.add(doc, file.doc), file.doc, file);
			toast(`Added your new models to ${file.name}. Save to keep them.`);
			return true;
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
			this.#editor.sprites = { name: file.name, handle: file.handle, doc: file.doc };
			const { width, height } = this.#editor.doc;
			if (!isSameSize(file.doc, this.#editor.doc)) {
				await tell("The icons aren't the same size", `${file.name} has icons of ${file.doc.width} by ${file.doc.height} pixels, and ` +
					`${this.#editor.file.name} ${width} by ${height}. Each 3D texture has to be as large as the 2D icon.`);
			}
		}

		// Starts an empty 3D file beside a 2D one
		#startFor({ name, doc }) {
			this.#editor.open(I3D.dmi.create(doc.width, doc.height), { name: name3D(name), handle: null, lastModified: 0, bytes: null, isNew: true });
		}

		/** Notes that there's no 3D file beside the icon yet */
		confirmOnlyOne() {
			this.#editor.file = { ...this.#editor.file, isOnlyOne: true };
			this.#editor.refresh();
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
			if (committed === saved) {
				toast("There's nothing to save.");
				return true;
			}
			return this.#saveInPlace();
		}

		async #saveInPlace() {
			const { file, committed } = this.#editor;
			try {
				const now = await file.handle.getFile();
				if (now.lastModified !== file.lastModified) {
					const answer = await ask(`${file.name} was changed by something else`,
						[paragraph("It isn't the file you opened any more. Saving replaces what it has now.")],
						{ accept: "Save as another file", other: { text: "Replace it", value: "replace" } });
					if (answer !== "replace")
						return answer === "ok" && this.saveAs();
				}
				this.#editor.markSaved(committed, await this.#writeTo(file.handle, committed));
				return true;
			} catch (error) {
				await tell("It couldn't be saved", `${error.message}\nUse Save as to save it somewhere else.`);
				return false;
			}
		}

		async saveAs() {
			const { file, committed } = this.#editor;
			if (!committed)
				return false;
			if (!window.showDirectoryPicker)
				return this.download();

			const input = el("input", { type: "text", value: file.name, autocomplete: "off", spellcheck: false });
			const answer = await ask("Save as", [el("label.field", {}, "Name", input),
				paragraph("Next, pick the folder that the 2D icon is in. If there's a file by this name there, you can add your models to it.")], {
				accept: "Pick the folder…",
				check: () => !is3D(input.value) ? "The name has to end in .3d.dmi for the game to use it."
					: /[\\/:*?"<>|\x00-\x1F]/.test(input.value) ? "A file's name can't have any of these: \\ / : * ? \" < > |" : null
			});
			if (answer !== "ok")
				return false;
			try {
				const folder = await window.showDirectoryPicker({ mode: "readwrite", startIn: this.#folderOf });
				return await this.#saveIn(folder, input.value);
			} catch (error) {
				if (error.name !== "AbortError")
					await tell("It couldn't be saved", error.message);
				return false;
			}
		}

		async #saveIn(folder, name) {
			const { file, committed } = this.#editor;
			const there = await folder.getFileHandle(name).catch(error => {
				if (error.name === "NotFoundError")
					return null;
				throw error;
			});
			if (!there) {
				this.#editor.markSaved(committed, await this.#writeTo(await folder.getFileHandle(name, { create: true }), committed));
				return true;
			}
			if (file.handle && await there.isSameEntry(file.handle))
				return this.#saveInPlace();

			const answer = await this.#askToReplace(await there.getFile());
			if (!answer)
				return false;
			if (answer.addTo) {
				const added = I3D.merge.add(committed, answer.addTo);
				const saved = await this.#writeTo(there, added);
				this.#editor.rebase(doc => doc === committed ? added : I3D.merge.add(doc, answer.addTo), added, saved);
			} else {
				this.#editor.markSaved(committed, await this.#writeTo(there, committed));
			}
			return true;
		}

		/**
		 * Asks what to do about a file that's where the document is to be saved
		 * @param {File} there
		 * @returns {Promise<{addTo: I3D.Doc?}?>} The file's own document if it's to be added to, or null to leave it alone
		 */
		async #askToReplace(there) {
			const { committed } = this.#editor;
			const replace = { text: "Replace the whole file", value: "replace" };
			const onlyReplace = async text => await ask(`There's already a ${there.name}`, [paragraph(text)], { accept: null, other: replace }) === "replace"
				? { addTo: null } : null;

			if (there.size === 0)
				return { addTo: null };
			let doc;
			try {
				if (there.size > MAX_FILE)
					throw new Error("The file is too large.");
				doc = await I3D.dmi.read(new Uint8Array(await there.arrayBuffer()));
			} catch (error) {
				return onlyReplace(`It can't be read, so your models can't be added to it. ${error.message}`);
			}
			if (!isSameSize(doc, committed)) {
				return onlyReplace(`Its icons are ${doc.width} by ${doc.height} pixels and yours are ${committed.width} by ${committed.height}, ` +
					`so your models can't be added to it. It has ${count(I3D.model.index(doc).models.size, "model")}.`);
			}

			const { models, states, different } = I3D.merge.compare(committed, doc);
			const others = [models.length && count(models.length, "model"), states.length && count(states.length, "other state")].filter(Boolean);
			const both = different.length ? paragraph(`It has its own ${listNames(different)}. Yours will be used instead.`) : null;
			if (others.length) {
				const answer = await ask(`There's already a ${there.name}`, [
					paragraph(`It has ${others.join(" and ")} that yours doesn't: ${listNames([...models, ...states])}. Replacing it deletes them.`), both
				].filter(Boolean), { accept: "Add mine to it", other: replace });
				return answer === "ok" ? { addTo: doc } : answer === "replace" ? { addTo: null } : null;
			}
			if (both && await ask(`There's already a ${there.name}`, [both], { accept: "Save mine" }) !== "ok")
				return null;
			return { addTo: doc };
		}

		// A file that wasn't changed is written as it was, byte for byte
		#encode(doc) {
			const { bytes } = this.#editor.file;
			return bytes && doc === this.#editor.saved ? bytes : I3D.dmi.write(doc);
		}

		// Gives what the editor has to know about the file after it
		async #writeTo(handle, doc) {
			const bytes = await this.#encode(doc);
			const stream = await handle.createWritable(); // The file itself only changes when this is closed
			await stream.write(bytes);
			await stream.close();
			const { lastModified } = await handle.getFile();
			toast(`Saved ${handle.name}.`);
			return { name: handle.name, handle, lastModified, bytes };
		}

		async download() {
			const { committed, file } = this.#editor;
			if (file.isNew && !file.isOnlyOne) {
				const answer = await ask(`Is there a ${file.name} already?`, [
					paragraph("This browser can only download files, so the editor can't look in the icon's folder."),
					paragraph(`If there's a ${file.name} there, putting this one over it deletes the models in it. Open it first, and your new models are added to it.`)
				], { accept: "Open it…", other: { text: "There isn't one, download", value: "none" } });
				if (answer === "ok")
					await this.open();
				if (answer !== "none")
					return false;
			}
			const bytes = await this.#encode(committed);
			const link = el("a", { href: URL.createObjectURL(new Blob([bytes], { type: "image/png" })), download: file.name });
			link.click();
			setTimeout(() => URL.revokeObjectURL(link.href), 60000);
			this.#editor.markSaved(committed, { ...file, bytes, isNew: false });
			toast(`Downloaded ${file.name}. Put it beside the 2D icon.`);
			return true;
		}
	}

	I3D.Files = Files;
})(globalThis.I3D ??= {});
