// Puts a document's models into a file that has others, so that saving doesn't lose those.
"use strict";
(function (I3D) {
	// A model is kept or replaced as a whole: its faces only make sense together
	function groupStates(doc) {
		const groups = new Map();
		for (const state of doc.states) {
			const parsed = I3D.model.parseName(state.name);
			const key = parsed ? `model ${parsed.model}` : `state ${state.name}`;
			if (!groups.has(key))
				groups.set(key, { isModel: Boolean(parsed), name: parsed ? parsed.model : state.name, states: [] });
			groups.get(key).states.push(state);
		}
		return groups;
	}

	const isSameList = (a, b) => a === b || Boolean(a && b) && a.length === b.length && a.every((value, i) => value === b[i]);

	const isSameState = (a, b) => a === b || a.name === b.name && a.dirs === b.dirs && a.frames === b.frames &&
		isSameList(a.delay, b.delay) && isSameList(a.extra.flat(), b.extra.flat()) && a.images.every((image, i) => isSameList(image, b.images[i]));

	// Two documents with icons as high as the higher one's
	function level(doc, file) {
		const height = Math.max(doc.height, file.height);
		return [I3D.dmi.raise(doc, height), I3D.dmi.raise(file, height)];
	}

	/** Whether two documents' icons fit in one file. They can be of different heights, but not widths. */
	const canAdd = (doc, file) => doc.width === file.width;

	/**
	 * What a file has that a document doesn't
	 * @param {I3D.Doc} doc
	 * @param {I3D.Doc} file
	 * @returns {{models: string[], states: string[], different: string[]}} The names of models and of other states that
	 *   are only in the file, and of those that are in both but aren't the same
	 */
	function compare(doc, file) {
		[doc, file] = level(doc, file);
		const mine = groupStates(doc);
		const models = [], states = [], different = [];
		for (const [key, theirs] of groupStates(file)) {
			const group = mine.get(key);
			if (!group)
				(theirs.isModel ? models : states).push(theirs.name);
			else if (group.states.length !== theirs.states.length || !group.states.every((state, i) => isSameState(state, theirs.states[i])))
				different.push(theirs.name);
		}
		return { models, states, different };
	}

	/**
	 * Adds everything in a document to a file. What's in both is replaced with the document's.
	 * @param {I3D.Doc} doc
	 * @param {I3D.Doc} file With icons of the same width. Those of the lower one are made as high as the other's.
	 * @returns {I3D.Doc}
	 */
	function add(doc, file) {
		[doc, file] = level(doc, file);
		if (!doc.states.length)
			return file;
		const mine = groupStates(doc);
		const states = [];
		for (const [key, theirs] of groupStates(file)) {
			states.push(...(mine.get(key) ?? theirs).states);
			mine.delete(key);
		}
		for (const group of mine.values())
			states.push(...group.states);
		return { ...file, states };
	}

	I3D.merge = { canAdd, compare, add };
})(globalThis.I3D ??= {});
