// What's open and selected, with undo. The panels show it, and change it through here.
"use strict";
(function (I3D) {
	const UNDO_LIMIT = 500;

	/**
	 * @typedef {object} Selection
	 * @property {string?} model
	 * @property {number} number The box
	 * @property {string} slot The side of it, from I3D.model.SLOTS
	 * @property {number} frame
	 */

	class Editor {
		/** @type {I3D.Doc?} */
		saved = null; // The document as it is in the file
		#doc = null;
		#draft = null; // What a drag has made of it so far
		#past = [];
		#future = [];
		#panels = [];
		#waiting = 0;

		/**
		 * The file: its name, what saves it in place, when it was last changed and what was in it. isNew if it was started
		 * here and never saved, and isOnlyOne once there's known to be none by its name beside the icon.
		 */
		file = { name: "", handle: null, lastModified: 0, bytes: null };

		#sprites = null;
		#raisedSprites = null; // The same with higher icons, and the file they're from

		/** Another 3D file, whose models overlays can be drawn on: {name, doc}, or null */
		otherFile = null;

		/** What each model is drawn on, by its name, if it's an overlay: {isOther, name} */
		bases = new Map();

		/** @type {Selection} */
		selection = { model: null, number: 1, slot: "front", frame: 0 };

		get doc() { return this.#draft ?? this.#doc; }

		/** The 2D icon file: {name, handle, doc}, or null. Its icons are made as high as the document's, if those are higher. */
		get sprites() {
			const file = this.#sprites, { doc } = this;
			if (!file || !doc || file.doc.width !== doc.width || file.doc.height >= doc.height)
				return file;
			if (this.#raisedSprites?.file !== file || this.#raisedSprites.sprites.doc.height !== doc.height)
				this.#raisedSprites = { file, sprites: { ...file, doc: I3D.dmi.raise(file.doc, doc.height) } };
			return this.#raisedSprites.sprites;
		}

		set sprites(file) { this.#sprites = file; }

		/** Whether a 2D file is the open 3D file's own, going by its name */
		isItsIcon(sprites) { return I3D.dmi.name3D(sprites.name).toLowerCase() === this.file.name.toLowerCase(); }

		get isDirty() { return this.#doc !== this.saved; }
		get undoLabel() { return this.#past.at(-1)?.label ?? null; }
		get redoLabel() { return this.#future.at(-1)?.label ?? null; }

		/** The selected model */
		get model() { return this.doc && this.selection.model !== null ? I3D.model.getModel(this.doc, this.selection.model) : null; }

		/** The selected box's own faces, null if an overlay doesn't have any there yet */
		get part() { return this.model?.parts.find(({ number }) => number === this.selection.number) ?? null; }

		/** The model that the selected one is an overlay of */
		get base() {
			const base = this.bases.get(this.selection.model);
			const doc = base?.isOther ? this.otherFile?.doc : this.doc;
			return base && doc ? I3D.model.getModel(doc, base.name) : null;
		}

		/** The box that the selected faces are on: the one under an overlay, or the one they measure */
		get box() { return this.basePart?.box ?? this.part?.box ?? null; }

		get basePart() { return this.base?.parts.find(({ number }) => number === this.selection.number) ?? null; }

		/** The boxes there are to pick from: those of the model, and of what it's drawn on */
		get numbers() {
			const numbers = [...this.model?.parts ?? [], ...this.base?.parts ?? []].map(({ number }) => number);
			return [...new Set(numbers)].sort((a, b) => a - b);
		}

		/** The 2D icon state that a model is for, as an image, or null */
		spriteOf(name, sprites = this.sprites) {
			const doc = this.doc;
			if (!sprites || !doc || sprites.doc.width !== doc.width || sprites.doc.height !== doc.height)
				return null;
			return sprites.doc.states.find(state => state.name === name)?.images[0] ?? null;
		}

		/** The options that edits of the selected side need when it's on another model's box */
		get onBox() { return this.basePart?.box ?? null; }

		/** Calls a panel's render() whenever something changed */
		addPanel(panel) { this.#panels.push(panel); }

		/** Has every panel show what changed, before the next frame */
		refresh() {
			this.#waiting ||= requestAnimationFrame(() => {
				this.#waiting = 0;
				for (const panel of this.#panels)
					panel.render();
			});
		}

		/** Opens a document, forgetting the one before it and its 2D icon */
		open(doc, file, saved = doc) {
			this.#doc = doc;
			this.saved = saved;
			this.file = file;
			if (this.#sprites && !this.isItsIcon(this.#sprites))
				this.#sprites = null;
			this.#draft = null;
			this.#past = [];
			this.#future = [];
			this.bases = new Map();
			this.select({ model: I3D.model.index(doc).models.keys().next().value ?? null, number: 1, slot: "front", frame: 0 });
		}

		markSaved(doc, file) {
			this.saved = doc;
			this.file = file;
			this.refresh();
		}

		/**
		 * Carries the work over to another document, undo steps and all, such as when it's added to a file
		 * @param {(doc: I3D.Doc) => I3D.Doc} change Makes each step's document into the new one
		 * @param {I3D.Doc} saved
		 * @param {object} file
		 */
		rebase(change, saved, file) {
			for (const step of [...this.#past, ...this.#future])
				step.doc = change(step.doc);
			this.#doc = change(this.#doc);
			this.#draft = null;
			this.saved = saved;
			this.file = file;
			this.select({});
		}

		/** The document without what a drag has done to it */
		get committed() { return this.#doc; }

		/** Shows an edit that isn't finished */
		propose(doc) {
			this.#draft = doc;
			this.refresh();
		}

		/** Keeps what was proposed, as one step to undo, or drops it without a label */
		settle(label = null) {
			const draft = this.#draft;
			this.#draft = null;
			if (draft && label)
				this.commit(label, draft);
			else
				this.refresh();
		}

		/**
		 * Changes the document
		 * @param {string} label What undo says it undoes
		 * @param {I3D.Doc} doc
		 * @param {Partial<Selection>} [selection] What to select after it
		 */
		commit(label, doc, selection = {}) {
			if (doc !== this.#doc) {
				this.#past.push({ label, doc: this.#doc, selection: this.selection });
				if (this.#past.length > UNDO_LIMIT)
					this.#past.shift();
				this.#future = [];
				this.#doc = doc;
			}
			this.#draft = null;
			this.select(selection);
		}

		undo() { this.#step(this.#past, this.#future); }
		redo() { this.#step(this.#future, this.#past); }

		#step(from, to) {
			if (this.#draft || !from.length)
				return;
			const { label, doc, selection } = from.pop();
			to.push({ label, doc: this.#doc, selection: this.selection });
			this.#doc = doc;
			this.select(selection);
		}

		/** Changes what's selected, to something that's there */
		select(changes) {
			const next = { ...this.selection, ...changes };
			if (this.#doc) {
				const { models } = I3D.model.index(this.doc);
				if (!models.has(next.model))
					next.model = models.keys().next().value ?? null;
			}
			if (next.model !== this.selection.model && !("frame" in changes))
				next.frame = 0;
			this.selection = next;
			const numbers = this.numbers;
			if (!numbers.includes(next.number))
				this.selection = { ...next, number: numbers[0] ?? 1 };
			const face = this.part && I3D.model.faceOf(this.part, this.selection.slot);
			const frames = face ? this.part.faces[face].frames : 1;
			if (this.selection.frame >= frames)
				this.selection = { ...this.selection, frame: frames - 1 };
			this.refresh();
		}
	}

	I3D.Editor = Editor;
})(globalThis.I3D ??= {});
