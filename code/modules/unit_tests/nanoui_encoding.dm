// NanoUI puts its initial data inside a single-quoted body attribute and the
// client JSON.parses the decoded attribute. nano_escape_attr() is the explicit
// contract that replaced html_encode(); these tests pin its round-trip and the
// get_html() attributes built from it.

/datum/unit_test/nanoui_encoding/start()
	test_escape_round_trip()
	test_get_html_marker_data()
	test_get_html_attributes()

/datum/unit_test/nanoui_encoding/proc/hostile_payloads()
	// Built from code points so the .dm source stays ASCII while the runtime
	// text still holds the non-ASCII cases (ÿ, emoji). Not html_decode():
	// it turns "&#255;" into a raw 0xFF byte, which BYOND reads as the start of
	// a \proper-style marker, and leaves "&#128512;" undecoded.
	return list(
		"'",
		"\"",
		"<",
		">",
		"&",
		"&quot;",
		"&amp;",
		"&lt;",
		ascii2text(255),
		ascii2text(128512),
		"Don't panic",
		"<script>alert('x')</script> & \"quoted\"",
	)

/datum/unit_test/nanoui_encoding/proc/marker_corpus()
	// Real \proper / \improper markers, compiled by DM itself. Both compile to
	// U+FFFD followed by a control byte, and the escape consumes the space
	// after it, so a source literal like "\proper Foo" encodes as "Foo".
	// A marker can only open a literal, so the two-marker string is joined at
	// runtime (the text is still built from real compiled markers).
	return list(
		list("\proper Foo", "Foo"),
		list("\improper Baz", "Baz"),
		list("Foo " + "\improper bar", "Foo bar"),
	)

// Escape -> decode the five entities (&amp; last) must give the input back.
/datum/unit_test/nanoui_encoding/proc/test_escape_round_trip()
	for (var/input in hostile_payloads())
		var/escaped = nano_escape_attr(input)

		if (findtext(escaped, "'"))
			TEST_FAIL("Escaped [json_encode(input)] still contains a bare single quote: [escaped]")

		if (!has_only_known_entities(escaped))
			TEST_FAIL("Escaped [json_encode(input)] contains an entity that is not part of the contract: [escaped]")

		var/decoded = decode_nano_attr(escaped)
		if (!cmptextEx(decoded, input))
			TEST_FAIL("Round trip failed for [json_encode(input)]: escaped [escaped], decoded [json_encode(decoded)]")

// A window whose initial data was built from real markers must not leak U+FFFD
// into the body attribute, and the client must receive the text without them.
// get_html() does not strip the markers itself: json_encode() drops them, so
// this test pins that behaviour for the attribute path.
/datum/unit_test/nanoui_encoding/proc/test_get_html_marker_data()
	var/list/marker_laws = list()
	var/list/expected_laws = list()
	for (var/list/entry in marker_corpus())
		marker_laws += entry[1]
		expected_laws += entry[2]

	var/mob/user = allocate(/mob)
	var/datum/nanoui/ui = allocate(/datum/nanoui, user, null, "marker'key", "layout_default.tmpl", "Marker test")
	ui.set_initial_data(list("laws" = marker_laws))

	var/html = ui.get_html()

	var/initial_attr = extract_single_quoted_attribute(html, "data-initial-data")
	TEST_ASSERT_NOTNULL(initial_attr, "get_html() did not emit a data-initial-data attribute for marker data")

	if (findtext(initial_attr, "\uFFFD"))
		TEST_FAIL("data-initial-data leaked a raw \\proper/\\improper marker: [initial_attr]")

	var/list/parsed = json_decode(decode_nano_attr(initial_attr))
	TEST_ASSERT(islist(parsed) && islist(parsed["data"]), "marker data did not decode back to the initial data object: [json_encode(decode_nano_attr(initial_attr))]")

	var/list/laws = parsed["data"]["laws"]
	TEST_ASSERT(islist(laws) && length(laws) == length(expected_laws), "marker laws did not survive get_html(): [json_encode(laws)]")

	for (var/i in 1 to length(expected_laws))
		if (!cmptextEx(laws[i], expected_laws[i]))
			TEST_FAIL("Marker law #[i] decoded to [json_encode(laws[i])], expected [json_encode(expected_laws[i])].")

// The attributes actually emitted by get_html() must survive the same data.
/datum/unit_test/nanoui_encoding/proc/test_get_html_attributes()
	var/mob/user = allocate(/mob)
	var/datum/nanoui/ui = allocate(/datum/nanoui, user, null, "hostile'key", "layout_default.tmpl", "Hostile test")
	var/hostile_law = "Don't panic &quot; 1 < 2 > 0 " + ascii2text(255) + " " + ascii2text(128512)
	ui.set_initial_data(list("laws" = list(hostile_law)))

	var/html = ui.get_html()

	var/initial_attr = extract_single_quoted_attribute(html, "data-initial-data")
	TEST_ASSERT_NOTNULL(initial_attr, "get_html() did not emit a data-initial-data attribute")

	if (findtext(initial_attr, "'"))
		TEST_FAIL("data-initial-data contains a bare single quote: [initial_attr]")

	if (!has_only_known_entities(initial_attr))
		TEST_FAIL("data-initial-data contains an entity outside the escape contract: [initial_attr]")

	var/decoded = decode_nano_attr(initial_attr)
	var/list/parsed = json_decode(decoded)
	TEST_ASSERT(islist(parsed) && islist(parsed["data"]), "data-initial-data did not decode back to the initial data object: [json_encode(decoded)]")

	var/list/laws = parsed["data"]["laws"]
	if (!islist(laws) || length(laws) != 1 || !cmptextEx(laws[1], hostile_law))
		TEST_FAIL("A law with quotes/entities/non-ASCII text did not survive get_html(): [json_encode(laws)]")

	var/template_attr = extract_single_quoted_attribute(html, "data-template-data")
	TEST_ASSERT_NOTNULL(template_attr, "get_html() did not emit a data-template-data attribute")

	if (findtext(template_attr, "'") || !has_only_known_entities(template_attr))
		TEST_FAIL("data-template-data is not safely escaped: [template_attr]")

	if (!islist(json_decode(decode_nano_attr(template_attr))))
		TEST_FAIL("data-template-data does not decode back to a JSON object: [template_attr]")

	var/ui_key_attr = extract_single_quoted_attribute(html, "data-ui-key")
	TEST_ASSERT_NOTNULL(ui_key_attr, "get_html() did not emit a data-ui-key attribute")

	if (findtext(ui_key_attr, "'"))
		TEST_FAIL("data-ui-key contains a bare single quote: [ui_key_attr]")

// Inverse of nano_escape_attr: the five entities, &amp; decoded last.
/datum/unit_test/nanoui_encoding/proc/decode_nano_attr(var/escaped)
	var/text = escaped
	text = replacetext(text, "&lt;", "<")
	text = replacetext(text, "&gt;", ">")
	text = replacetext(text, "&quot;", "\"")
	text = replacetext(text, "&#39;", "'")
	text = replacetext(text, "&amp;", "&")
	return text

// Every '&' must start one of the five entities the contract emits.
/datum/unit_test/nanoui_encoding/proc/has_only_known_entities(var/text)
	var/list/entities = list("&amp;", "&lt;", "&gt;", "&quot;", "&#39;")
	var/index = findtext(text, "&")

	while (index)
		var/rest = copytext(text, index)
		var/matched = FALSE
		for (var/entity in entities)
			if (findtext(rest, entity) == 1)
				matched = TRUE
				break
		if (!matched)
			return FALSE
		index = findtext(text, "&", index + 1)

	return TRUE

// Read the value of name='...' from html. NanoUI never emits a bare quote in
// these attributes after escaping, so the next quote terminates the value.
/datum/unit_test/nanoui_encoding/proc/extract_single_quoted_attribute(var/html, var/name)
	var/marker = "[name]='"
	var/start = findtext(html, marker)
	if (!start)
		return null
	start += length(marker)
	var/end = findtext(html, "'", start)
	if (!end)
		return null
	return copytext(html, start, end)
