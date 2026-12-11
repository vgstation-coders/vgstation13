// Tests for data-driven mind UIs, see code/_onclick/mindUI/_mindUI_schema.dm

// Every schema file loads without errors, and is saved in the format Mind Control writes it in, so saving it doesn't change it.
/datum/unit_test/mind_ui_schema_files/start()
	var/list/schemas = get_mind_ui_schemas()
	if (!schemas.len)
		fail("No mind UI schema was loaded from [MIND_UI_SCHEMA_DIR].")
	for (var/id in schemas)
		var/datum/mind_ui_schema/S = schemas[id]
		if (!S.file)
			continue
		if (S.file != "[MIND_UI_SCHEMA_DIR][id].json")
			fail("The schema \"[id]\" is in [S.file], it should be in [MIND_UI_SCHEMA_DIR][id].json.")
		for (var/list/problem in S.problems)
			if (problem["level"] == "error")
				fail("[S.file]: [problem["path"]]: [problem["message"]]")
		var/on_disk = replacetext(file2text(S.file), ascii2text(13), "")
		if (on_disk != mind_ui_schema_to_json(S.data))
			fail("[S.file] isn't in the format Mind Control saves it in. Open it in Mind Control and save it.")

// Saving writes exactly what mind_ui_schema_to_json() returns, and reverting reads it back
/datum/unit_test/mind_ui_schema_save/start()
	var/path = "data/logs/mind_ui_schema_unit_test.json"
	var/datum/mind_ui_schema/S = new("unit_test_save", list("description" = "Saved", "elements" = list(list("id" = "a", "x" = 1, "hover_state" = 0)), "preview_data" = list("kept" = 1, "nulled" = null, "only_null" = list("a" = null))), path)
	if (!S.Save())
		fail("Couldn't save to [path].")
		return
	var/on_disk = replacetext(file2text(path), ascii2text(13), "")
	if (on_disk != mind_ui_schema_to_json(S.data))
		fail("The saved file isn't what mind_ui_schema_to_json() returned: [json_encode(on_disk)]")
	if (!findtext(on_disk, "\"hover_state\": false"))
		fail("Booleans weren't saved as true and false: [json_encode(on_disk)]")
	if (!findtext(on_disk, "\"nulled\": null") || !findtext(on_disk, "\"a\": null") || findtext(on_disk, "\[\"a\"\]"))
		fail("Objects with keys set to null weren't saved as objects: [json_encode(on_disk)]")
	if (fexists("data/mind_ui_schema_unit_test_save.tmp"))
		fail("Save() left its temporary file behind.")
	S.SetData(list("description" = "Changed"))
	if (!S.dirty)
		fail("Changing the schema didn't mark it as changed.")
	if (!S.Revert() || S.data["description"] != "Saved" || S.dirty)
		fail("Revert() didn't read the saved schema back.")
	fdel(path)

/datum/unit_test/mind_ui_schema_validation/start()
	var/list/problems = mind_ui_schema_validate(list(
		"id" = "Bad Id",
		"elements" = list(
			list("kind" = "nope", "x" = "left", "icon" = "../secrets.dmi", "color" = "red", "unknown" = 1),
		),
		"children" = list(
			list("repeat" = 3, "type" = "/datum/mind_ui/window"),
		),
	))
	var/list/found = list()
	for (var/list/problem in problems)
		found["[problem["level"]] [problem["path"]]"] = TRUE
	for (var/expected in list("error id", "error elements\[0\].kind", "error elements\[0\].x", "error elements\[0\].icon", "error elements\[0\].color", "warning elements\[0\].unknown", "error children\[0\].repeat", "error children\[0\].type"))
		if (!found[expected])
			fail("Validation didn't report \"[expected]\". It reported: [json_encode(problems)]")

	// Objects whose values are all null are still objects
	if (!mind_ui_is_dict(json_decode("{\"a\": null}")) || mind_ui_is_dict(json_decode("\[\"a\"\]")))
		fail("mind_ui_is_dict() mixed up {\"a\": null} and \[\"a\"\].")
	if (mind_ui_schema_validate(list("id" = "nulls", "preview_data" = json_decode("{\"selected\": null}"))).len)
		fail("A preview_data whose values are all null was refused.")

	// Mind Control ops
	var/list/data = list("elements" = list(list("x" = 1), list("x" = 2)), "params" = list())
	if (!mind_ui_schema_apply_op(data, list("elements", 1, "x"), 12))
		fail("apply_op couldn't set a value in an array.")
	var/list/second = data["elements"][2]
	assert_eq(second["x"], 12)
	mind_ui_schema_apply_op(data, list("elements", 2), list("y" = 3))
	var/list/elements = data["elements"]
	assert_eq(elements.len, 3)
	mind_ui_schema_apply_op(data, list("elements", 0, "x"), null)
	var/list/first = elements[1]
	if ("x" in first)
		fail("apply_op didn't remove a key set to null.")
	mind_ui_schema_apply_op(data, list("params", "name"), "{item.name}")
	assert_eq(data["params"]["name"], "{item.name}")
	if (mind_ui_schema_apply_op(data, list("elements", 9, "x"), 1) || mind_ui_schema_apply_op(data, list("nothing", "x"), 1))
		fail("apply_op followed a path that doesn't exist.")

/obj/item/unit_test_schema_host
	var/list/data = list()
	var/last_action
	var/list/last_params

/obj/item/unit_test_schema_host/ui_state(var/mob/user)
	return always_state

/obj/item/unit_test_schema_host/mind_ui_data(var/mob/user, var/datum/mind_ui/window/ui)
	return data

/obj/item/unit_test_schema_host/mind_ui_act(var/action, var/list/params, var/mob/user, var/datum/mind_ui/window/ui)
	last_action = action
	last_params = params
	return TRUE

// A window with both code and schema elements
/datum/mind_ui/window/unit_test_schema
	element_types_to_spawn = list(
		/obj/abstract/mind_ui_element/unit_test_label,
		)
	schema_id = "unit_test_schema"

/datum/unit_test/mind_ui_schema_window/start()
	var/list/schemas = get_mind_ui_schemas()
	var/datum/mind_ui_schema/S = new("unit_test_schema", list(
		"anchor_x" = "LEFT+1",
		"elements" = list(
			list("id" = "image", "icon" = "icons/ui/32x32.dmi", "icon_state" = "hello", "x" = 4, "y" = 8, "layer" = "FRONT"),
			list("id" = "button", "kind" = "button", "icon" = "icons/ui/32x32.dmi", "icon_state" = "hello", "action" = "press", "params" = list("who" = "{name}", "n" = 2)),
			list("id" = "label", "text" = "Credits: {credits}"),
			list("id" = "shown_if", "show_if" = "flag"),
			list("id" = "hidden_if", "show_if" = "!flag"),
			list("id" = "code", "type" = "/obj/abstract/mind_ui_element/hoverable/unit_test_button", "x" = 7),
		),
		"children" = list(
			list("id" = "row", "x" = 100, "repeat" = "items", "columns" = 2, "step_x" = 10, "step_y" = -20, "elements" = list(
				list("id" = "cell", "kind" = "button", "text" = "{index}:{item.name}", "action" = "pick", "params" = list("name" = "{item.name}")),
			)),
		),
	), null)
	schemas[S.id] = S
	if (S.problems.len)
		fail("The test schema has problems: [json_encode(S.problems)]")

	var/mob/living/carbon/human/H = new(run_loc_bottom_left)
	var/datum/mind/M = new("mind_ui_schema_unit_test")
	M.current = H
	H.mind = M
	var/obj/item/unit_test_schema_host/host = new(run_loc_bottom_left)
	host.data = list("name" = "Test", "credits" = 5, "flag" = 1, "items" = list(list("name" = "A"), list("name" = "B"), list("name" = "C")))

	var/datum/mind_ui/window/unit_test_schema/W = M.OpenWindow(/datum/mind_ui/window/unit_test_schema, host)
	if (!W)
		fail("The window didn't open.")
		schemas -= S.id
		return
	if (!(W in mind_ui_schema_users["unit_test_schema"]))
		fail("The window isn't registered as a user of its schema.")

	// Elements
	var/obj/abstract/mind_ui_element/image = W.GetSchemaElement("image")
	var/obj/abstract/mind_ui_element/button = W.GetSchemaElement("button")
	var/obj/abstract/mind_ui_element/label = W.GetSchemaElement("label")
	var/obj/abstract/mind_ui_element/shown = W.GetSchemaElement("shown_if")
	var/obj/abstract/mind_ui_element/hidden = W.GetSchemaElement("hidden_if")
	var/obj/abstract/mind_ui_element/code = W.GetSchemaElement("code")
	if (!image || !button || !label || !shown || !hidden || !code)
		fail("Some schema elements weren't built.")
		W.Close()
		schemas -= S.id
		return
	assert_eq(image.icon_state, "hello")
	assert_eq(image.screen_loc, "LEFT+1:4,CENTER:8")
	assert_eq(image.layer, MIND_UI_FRONT + MIND_UI_GROUP_A)
	var/obj/abstract/mind_ui_element/hoverable/hover_button = button
	if (!hover_button.hover_state)
		fail("The button didn't find its hello-hover state.")
	if (!findtext(label.maptext, "Credits: 5"))
		fail("The label's text is \"[label.maptext]\" instead of containing \"Credits: 5\".")
	if (shown.invisibility || !hidden.invisibility)
		fail("show_if didn't show and hide the right elements.")
	if (!istype(code, /obj/abstract/mind_ui_element/hoverable/unit_test_button) || code.offset_x != 7)
		fail("The element with a type wasn't built from that type at the schema's position.")
	if (!W.GetElement(/obj/abstract/mind_ui_element/unit_test_label))
		fail("The window lost its code element.")

	// Repeats
	var/list/copies = W.schema_repeats ? W.schema_repeats[W.schema_repeats[1]] : null
	if (length(copies) != 3)
		fail("The repeated child has [length(copies)] copies instead of 3.")
	else
		var/datum/mind_ui/second_copy = copies[2]
		var/datum/mind_ui/third_copy = copies[3]
		var/obj/abstract/mind_ui_element/second_cell = second_copy.GetSchemaElement("cell")
		var/obj/abstract/mind_ui_element/third_cell = third_copy.GetSchemaElement("cell")
		assert_eq(second_cell.screen_loc, "LEFT+1:110,CENTER:0")
		assert_eq(third_cell.screen_loc, "LEFT+1:100,CENTER:-20")
		if (!findtext(third_cell.maptext, "3:C"))
			fail("The third copy's text is \"[third_cell.maptext]\" instead of containing \"3:C\".")
		third_cell.OnClick(H, "")
		assert_eq(host.last_action, "pick")
		var/list/pick_params = host.last_params || list()
		assert_eq(pick_params["name"], "C")

	// Actions
	button.OnClick(H, "")
	assert_eq(host.last_action, "press")
	var/list/press_params = host.last_params || list()
	assert_eq(press_params["who"], "Test")
	assert_eq(press_params["n"], 2)

	// Data changes
	host.data = list("name" = "Test", "credits" = 7, "flag" = 0, "items" = list(list("name" = "Z")))
	update_mind_uis(host)
	if (length(copies) != 1)
		fail("The repeated child has [length(copies)] copies instead of 1 after the data changed.")
	if (!findtext(label.maptext, "Credits: 7"))
		fail("The label's text wasn't updated: \"[label.maptext]\".")
	if (!shown.invisibility || hidden.invisibility)
		fail("show_if didn't follow the data.")

	// Changing the schema rebuilds its parts, and only those
	var/list/new_data = json_decode(json_encode(S.data))
	var/list/new_elements = new_data["elements"]
	var/list/new_image = new_elements[1]
	new_image["x"] = 20
	new_elements.Cut(3, 4) // removes the label
	S.SetData(new_data)
	image = W.GetSchemaElement("image")
	if (!image || image.offset_x != 20)
		fail("The window wasn't rebuilt with the new schema.")
	if (W.GetSchemaElement("label") || !label.gcDestroyed)
		fail("The removed element is still there.")
	if (!W.GetElement(/obj/abstract/mind_ui_element/unit_test_label))
		fail("Rebuilding the schema deleted a code element.")
	var/expected_count = new_elements.len + 1 // and one cell
	assert_eq(W.schema_element_count, expected_count)

	// A window made only of a schema
	var/datum/mind_ui/window/schema/plain = M.OpenSchemaWindow("unit_test_schema", host)
	if (!plain || plain == W || !plain.GetSchemaElement("image"))
		fail("OpenSchemaWindow() didn't open a window built from the schema.")
	assert_eq(M.GetWindow(/datum/mind_ui/window/schema, host, "unit_test_schema"), plain)
	if (M.OpenSchemaWindow("no_such_schema", host))
		fail("OpenSchemaWindow() opened a window for a schema that doesn't exist.")

	// Closing
	W.Close()
	plain?.Close()
	if (mind_ui_schema_users["unit_test_schema"])
		fail("Closed windows are still registered as users of their schema.")

	schemas -= S.id
	M.current = null
	H.mind = null

// A UI whose schema places a child of its own type
/datum/mind_ui/unit_test_recursive
	schema_id = "unit_test_recursive"

// Children of DM types know they come from a schema while they build, so the depth limit stops a schema that nests itself
/datum/unit_test/mind_ui_schema_typed_child/start()
	var/list/schemas = get_mind_ui_schemas()
	var/datum/mind_ui_schema/S = new("unit_test_recursive", list("children" = list(list("type" = "/datum/mind_ui/unit_test_recursive"))), null)
	schemas[S.id] = S
	var/datum/mind/M = new("mind_ui_schema_typed_child_unit_test")
	var/datum/mind_ui/root = new /datum/mind_ui/unit_test_recursive(M)
	var/depth = 0
	var/datum/mind_ui/ui = root
	while (ui.subUIs.len && depth <= MIND_UI_SCHEMA_MAX_DEPTH)
		ui = ui.subUIs[1]
		depth++
		if (!ui.from_schema || ui.schema_depth != depth)
			fail("The child [depth] deep has from_schema [ui.from_schema] and schema_depth [ui.schema_depth].")
			break
	assert_eq(depth, MIND_UI_SCHEMA_MAX_DEPTH)
	qdel(root)
	schemas -= S.id

// A UI a mind has only one of
/datum/mind_ui/unit_test_unique
	uniqueID = "Unit Test Unique"

// Counts how many times it's displayed
/datum/mind_ui/unit_test_display_count
	display_with_parent = TRUE
	var/displays = 0

/datum/mind_ui/unit_test_display_count/Display()
	displays++
	..()

/datum/unit_test/mind_ui_schema_edges/start()
	var/list/schemas = get_mind_ui_schemas()
	var/mob/living/carbon/human/H = new(run_loc_bottom_left)
	var/datum/mind/M = new("mind_ui_schema_edges_unit_test")
	M.current = H
	H.mind = M
	var/obj/item/unit_test_schema_host/host = new(run_loc_bottom_left)

	// Schemas can't place UIs with a uniqueID: the copy would take the real one's place in activeUIs
	var/datum/mind_ui_schema/unique = new("unit_test_unique", list("children" = list(list("type" = "/datum/mind_ui/unit_test_unique"))), null)
	schemas[unique.id] = unique
	var/reported = FALSE
	for (var/list/problem in unique.problems)
		if (problem["level"] == "error" && problem["path"] == "children\[0\].type")
			reported = TRUE
	if (!reported)
		fail("Validation didn't refuse a child type with a uniqueID. It reported: [json_encode(unique.problems)]")
	var/datum/mind_ui/unit_test_unique/real = new(M)
	var/datum/mind_ui/window/W = M.OpenSchemaWindow("unit_test_unique", host)
	if (!W)
		fail("The window of a schema with problems didn't open.")
	else
		if (W.subUIs.len)
			fail("The schema built a child with a uniqueID.")
		W.Close()
	if (M.activeUIs["Unit Test Unique"] != real)
		fail("The real UI with the uniqueID lost its place in activeUIs.")
	qdel(real)
	schemas -= unique.id

	// Copies added by Display() are displayed once, and so are those added by Refresh()
	var/datum/mind_ui_schema/repeat = new("unit_test_repeat_display", list("children" = list(list("type" = "/datum/mind_ui/unit_test_display_count", "repeat" = "items"))), null)
	schemas[repeat.id] = repeat
	host.data = list("items" = list(1))
	W = M.OpenSchemaWindow(repeat.id, host)
	if (!W)
		fail("The repeat window didn't open.")
		schemas -= repeat.id
		return
	host.data = list("items" = list(1, 2))
	M.OpenSchemaWindow(repeat.id, host) // displays the window already open
	var/list/copies = W.schema_repeats[W.schema_repeats[1]]
	assert_eq(length(copies), 2)
	if (length(copies) == 2)
		var/datum/mind_ui/unit_test_display_count/added = copies[2]
		assert_eq(added.displays, 1)
	host.data = list("items" = list(1, 2, 3))
	update_mind_uis(host)
	assert_eq(length(copies), 3)
	if (length(copies) == 3)
		var/datum/mind_ui/unit_test_display_count/refreshed = copies[3]
		assert_eq(refreshed.displays, 1)

	// A number picks a list entry, and is an ordinary key in an object
	host.data = list("list" = list("a", "b"), "numbered" = list("1" = "one"), "named" = list("first" = "X"))
	W.schema_data = null
	assert_eq(W.ResolveSchemaPath("list.2"), "b")
	assert_eq(W.ResolveSchemaPath("numbered.1"), "one")
	if (!isnull(W.ResolveSchemaPath("named.1")))
		fail("A number picked an entry of an object: [W.ResolveSchemaPath("named.1")].")

	// A window made only of a schema closes when the schema is gone
	schemas -= repeat.id
	rebuild_mind_uis_using(repeat.id)
	if (!QDELETED(W))
		fail("The schema window stayed open after its schema was removed.")
		W.Close()
	if (mind_ui_schema_users[repeat.id])
		fail("The closed window is still registered as a user of its schema.")

	M.current = null
	H.mind = null

#if MIND_CONTROL_ENABLED
// Mind Control's live hook only answers the server's machine with its token, and reloads schemas from their files
/datum/unit_test/mind_control_live/start()
	var/live_file = "data/mind_control_live.json"
	if (world.port)
		var/list/live = json_decode(file2text(live_file) || "{}")
		if (!mind_control_live_token || live["token"] != mind_control_live_token || live["port"] != world.port)
			fail("[live_file] doesn't have the live token and port: [json_encode(live)]")
	var/previous_token = mind_control_live_token
	mind_control_live_token = "unit_test_token"

	var/list/answer = json_decode(mind_control_topic("mind_control=status&token=unit_test_token", "10.1.2.3"))
	if (answer["ok"])
		fail("The live hook answered another machine.")
	answer = json_decode(mind_control_topic("mind_control=status&token=wrong", "127.0.0.1"))
	if (answer["ok"])
		fail("The live hook answered a wrong token.")
	answer = json_decode(mind_control_topic("mind_control=status&token=unit_test_token", "127.0.0.1"))
	if (!answer["ok"] || !islist(answer["schemas"]) || !islist(answer["coders"]))
		fail("status didn't answer: [json_encode(answer)]")
	answer = json_decode(mind_control_topic("mind_control=nonsense&token=unit_test_token", "127.0.0.1"))
	if (answer["ok"] || !answer["error"])
		fail("An unknown op didn't fail.")

	// Reloading a schema changed in game is refused, unless forced
	var/datum/mind_ui_schema/S = get_mind_ui_schema("example_panel")
	if (!S)
		fail("example_panel isn't loaded.")
	else
		var/list/changed = json_decode(json_encode(S.data))
		changed["description"] = "Changed in game"
		S.SetData(changed)
		answer = json_decode(mind_control_topic("mind_control=reload&id=example_panel&token=unit_test_token", "127.0.0.1"))
		if (answer["ok"] || !islist(answer["conflict"]) || S.data["description"] != "Changed in game")
			fail("reload overwrote a schema changed in game: [json_encode(answer)]")
		answer = json_decode(mind_control_topic("mind_control=reload&token=unit_test_token", "127.0.0.1"))
		if (answer["ok"])
			fail("reloading every schema overwrote a schema changed in game.")
		answer = json_decode(mind_control_topic("mind_control=reload&id=example_panel&force=1&token=unit_test_token", "127.0.0.1"))
		S = get_mind_ui_schema("example_panel")
		if (!answer["ok"] || S.dirty || S.data["description"] == "Changed in game")
			fail("A forced reload didn't read the file again: [json_encode(answer)]")
	answer = json_decode(mind_control_topic("mind_control=reload&id=no_such_schema&token=unit_test_token", "127.0.0.1"))
	if (answer["ok"])
		fail("Reloading a schema with no file worked.")
	answer = json_decode(mind_control_topic("mind_control=preview&id=no_such_schema&token=unit_test_token", "127.0.0.1"))
	if (answer["ok"])
		fail("Previewing a schema that doesn't exist worked.")

	// What preview buttons do is logged
	var/since = mind_control_action_seq
	var/datum/mind_control/session = new
	session.mind_ui_act("unit_test_action", list("n" = "1"), null, null)
	answer = json_decode(mind_control_topic("mind_control=actions&since=[since]&token=unit_test_token", "127.0.0.1"))
	var/list/actions = answer["actions"]
	if (!answer["ok"] || length(actions) != 1 || actions[1]["action"] != "unit_test_action")
		fail("actions didn't return the preview's action: [json_encode(answer)]")
	qdel(session)

	mind_control_live_token = previous_token
#endif // MIND_CONTROL_ENABLED
