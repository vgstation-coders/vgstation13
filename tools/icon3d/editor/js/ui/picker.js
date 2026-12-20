// Lists of models and icon states with small pictures, and a dialog to pick one from them.
"use strict";
(function (I3D) {
	const { el, ask, showPixels } = I3D.dom;
	const SHOWN_AT_ONCE = 200;

	/**
	 * A picture of something in a list, drawn once it's scrolled into view
	 * @param {() => {pixels: Uint8Array, width: number, height: number}} draw
	 */
	const observer = new IntersectionObserver(entries => {
		for (const { target, isIntersecting } of entries) {
			if (!isIntersecting)
				continue;
			observer.unobserve(target);
			const { pixels, width, height } = target.draw();
			showPixels(target, pixels, width, height);
		}
	}, { rootMargin: "100px" });

	function lazyPicture(draw) {
		const canvas = el("canvas.thumbnail", { width: 1, height: 1, draw });
		observer.observe(canvas);
		return canvas;
	}

	/**
	 * Shows the items that match what's typed, with a button for more of them
	 * @param {HTMLElement} list
	 * @param {object[]} items Each with a name
	 * @param {string} text
	 * @param {(item: object) => Node} show
	 */
	function fillList(list, items, text, show) {
		const words = text.toLowerCase().split(/\s+/).filter(Boolean);
		const found = items.filter(({ name }) => words.every(word => name.toLowerCase().includes(word)));
		let shown = 0;
		const more = el("button.more", {
			type: "button", onclick: () => {
				more.before(...found.slice(shown, shown += SHOWN_AT_ONCE).map(show));
				more.hidden = shown >= found.length;
				more.textContent = `Show more (${found.length - shown})`;
			}
		});
		list.replaceChildren(more);
		more.onclick();
		return found.length;
	}

	const pictureOf = ({ image, model, doc, sprite }) => () => image
		? { pixels: image, width: doc.width, height: doc.height }
		: I3D.render.thumbnail(model, doc, 48, sprite);

	/**
	 * Asks for a model or an icon state
	 * @param {string} title
	 * @param {{title: string, items: object[]}[]} groups Each item has a name, a document, and a model or an image
	 * @param {string?} none The text of a button for none of them
	 * @returns {Promise<object|null|undefined>} Null for none of them, undefined if it was cancelled
	 */
	async function pick(title, groups, none = null) {
		let picked;
		const lists = groups.filter(({ items }) => items.length).map(group => ({ ...group, list: el("div.grid"), heading: el("h3", {}, group.title) }));
		const search = el("input", { type: "search", placeholder: "Search by name", "aria-label": "Search by name", autocomplete: "off" });
		const empty = el("p.quiet", {}, "Nothing by that name.");
		const show = () => {
			let total = 0;
			for (const { items, list, heading } of lists) {
				const count = fillList(list, items, search.value, item => el("button.tile", {
					type: "button", title: item.name, onclick: event => {
						picked = item;
						event.target.closest("dialog").close("ok");
					}
				}, lazyPicture(pictureOf(item)), el("span", {}, item.name || "(no name)")));
				heading.hidden = list.hidden = count === 0;
				total += count;
			}
			empty.hidden = total > 0;
		};
		search.addEventListener("input", show);
		search.addEventListener("keydown", event => {
			if (event.key === "Enter")
				event.preventDefault();
		});
		show();
		const answer = await ask(title, [search, el("div.scroll", {}, ...lists.flatMap(({ heading, list }) => [heading, list]), empty)],
			{ accept: null, className: "wide", other: none && { text: none, value: "none" } });
		return answer === "none" ? null : answer === "ok" ? picked : undefined;
	}

	I3D.picker = { pick, fillList, lazyPicture };
})(globalThis.I3D ??= {});
