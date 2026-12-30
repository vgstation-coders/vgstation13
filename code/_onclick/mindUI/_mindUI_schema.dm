/*
	Data-driven mind UIs.

	A schema is a JSON description of a mind UI tree: its anchors, elements and child UIs, read from
	code/_onclick/mindUI/schemas/<id>.json when the server starts. The format is documented in
	code/_onclick/mindUI/schemas/README.md.

	* mind.OpenSchemaWindow(id, host) opens a window built only from a schema (/datum/mind_ui/window/schema).
	* Any /datum/mind_ui with a schema_id builds that schema's elements and children after its own
	  element_types_to_spawn and sub_uis_to_spawn, so code and data can be mixed in a single UI.
	* Schema elements and children can also be DM types, positioned by the schema.

	The UIs built from a schema are rebuilt whenever it changes (see /datum/mind_ui_schema/proc/SetData()),
	which is how Mind Control (_mind_control.dm) shows its changes live.

	What a schema built is marked so it can be deleted and built again without touching the code-built parts:
	elements have a schema_def, child UIs have from_schema set.
*/

var/list/mind_ui_schemas = list()			// id -> /datum/mind_ui_schema
var/mind_ui_schemas_loaded = FALSE
var/list/mind_ui_schema_users = list()		// id -> list of the /datum/mind_ui that have it as their schema_id

// Known keys of each node, in the order they're saved in
var/list/mind_ui_schema_root_keys = list("version", "id", "description", "anchor_x", "anchor_y", "layer_group", "single_instance", "elements", "children", "preview_data")
var/list/mind_ui_schema_element_keys = list("id", "kind", "type", "name", "icon", "icon_state", "x", "y", "layer", "alpha", "color", "mouse_opacity", "hover_state", "tooltip_title", "tooltip", "text", "text_x", "text_y", "text_width", "text_height", "font", "font_size", "text_color", "text_align", "text_outline", "show_if", "action", "params", "click_state", "item_action", "item_types", "art_scale", "art_y", "hit_x", "hit_y", "hit_width", "hit_height")
var/list/mind_ui_schema_child_keys = list("id", "type", "anchor_x", "anchor_y", "x", "y", "layer_group", "display_with_parent", "never_move", "show_if", "repeat", "as", "columns", "step_x", "step_y", "max", "elements", "children")
var/list/mind_ui_schema_bool_keys = list("single_instance", "display_with_parent", "never_move", "hover_state")
var/list/mind_ui_schema_kinds = list("image", "button", "close", "move")
var/list/mind_ui_schema_layers = list("BACK" = MIND_UI_BACK, "BUTTON" = MIND_UI_BUTTON, "FRONT" = MIND_UI_FRONT)
var/list/mind_ui_schema_groups = list("A" = MIND_UI_GROUP_A, "B" = MIND_UI_GROUP_B, "C" = MIND_UI_GROUP_C, "D" = MIND_UI_GROUP_D)

// Data read by the templates, conditions and repeats of the schema windows open on this datum. The mind UI equivalent of ui_data().
/datum/proc/mind_ui_data(var/mob/user, var/datum/mind_ui/window/ui)
	return list()

/datum/mind/proc/OpenSchemaWindow(var/schema_id, var/datum/host, var/mob/viewer = null)
	if (!get_mind_ui_schema(schema_id))
		warning("OpenSchemaWindow() was called with \"[schema_id]\", which isn't a mind UI schema.")
		return null
	return OpenWindow(/datum/mind_ui/window/schema, host, schema_id, viewer)

////////////////////////////////////////////////////////////////////
//																  //
//							 REGISTRY							  //
//																  //
////////////////////////////////////////////////////////////////////

/datum/mind_ui_schema
	var/id
	var/list/data
	var/file = null				// The file it was loaded from or saved to. Null for schemas made in Mind Control and never saved.
	var/dirty = FALSE			// Changed since it was loaded or saved
	var/list/problems = list()	// What mind_ui_schema_validate() found the last time it changed

/datum/mind_ui_schema/New(var/schema_id, var/list/schema_data, var/schema_file)
	id = schema_id
	file = schema_file
	Load(schema_data)

/datum/mind_ui_schema/proc/Load(var/list/new_data)
	if (!islist(new_data))
		new_data = list()
	data = new_data
	data["id"] = id
	problems = mind_ui_schema_validate(data)

// Replaces the schema and rebuilds every UI built from it.
/datum/mind_ui_schema/proc/SetData(var/list/new_data, var/changed = TRUE)
	Load(new_data)
	if (changed)
		dirty = TRUE
	rebuild_mind_uis_using(id)

/datum/mind_ui_schema/proc/Save()
	var/path = file || "[MIND_UI_SCHEMA_DIR][id].json"
	var/text = mind_ui_schema_to_json(data)
	// Written to a temporary file first, so a failed write doesn't lose the one that was there
	var/temp = "data/mind_ui_schema_[id].tmp"
	if (fexists(temp))
		fdel(temp)
	if (!text2file(copytext(text, 1, -1), temp)) // text2file() adds the last newline itself
		return FALSE
	if (fexists(path))
		fdel(path)
	if (!fcopy(temp, path))
		return FALSE // the new text is still in temp
	fdel(temp)
	file = path
	dirty = FALSE
	return TRUE

// Loads the schema from its file again. Returns FALSE if it has no file, or it can't be read.
/datum/mind_ui_schema/proc/Revert()
	if (!file)
		return FALSE
	var/list/loaded = mind_ui_schema_read_file(file)
	if (!loaded)
		return FALSE
	dirty = FALSE
	SetData(loaded, FALSE)
	return TRUE

/proc/get_mind_ui_schema(var/id)
	RETURN_TYPE(/datum/mind_ui_schema)
	if (!mind_ui_schemas_loaded)
		mind_ui_schemas = load_mind_ui_schemas()
	if (!istext(id))
		return null
	return mind_ui_schemas[id]

// Every schema, by id
/proc/get_mind_ui_schemas()
	if (!mind_ui_schemas_loaded)
		mind_ui_schemas = load_mind_ui_schemas()
	return mind_ui_schemas

// Returns the decoded JSON of a schema file, or null if it can't be read.
/proc/mind_ui_schema_read_file(var/path)
	var/text = file2text(path)
	if (!text)
		warning("Mind UI schema [path] is empty or missing.")
		return null
	var/list/data
	try
		data = json_decode(text)
	catch (var/exception/e)
		warning("Mind UI schema [path] isn't valid JSON: [e].")
		return null
	if (!mind_ui_is_dict(data))
		warning("Mind UI schema [path] isn't a JSON object.")
		return null
	return data

// Reads every schema in MIND_UI_SCHEMA_DIR. Returns them by id.
/proc/load_mind_ui_schemas()
	mind_ui_schemas_loaded = TRUE
	var/list/loaded = list()
	for (var/file_name in flist(MIND_UI_SCHEMA_DIR))
		if (lowertext(copytext(file_name, -5)) != ".json")
			continue
		var/path = "[MIND_UI_SCHEMA_DIR][file_name]"
		var/list/data = mind_ui_schema_read_file(path)
		if (!data)
			continue
		var/id = data["id"]
		if (!mind_ui_schema_valid_id(id))
			warning("Mind UI schema [path] has no valid id, it should be \"[copytext(file_name, 1, -5)]\".")
			continue
		if (id in loaded)
			var/datum/mind_ui_schema/first = loaded[id]
			warning("Mind UI schemas [first.file] and [path] share the id \"[id]\", only the first one was loaded.")
			continue
		if ("[id].json" != file_name)
			warning("Mind UI schema [path] has the id \"[id]\", it should be named [id].json.")
		var/datum/mind_ui_schema/S = new(id, data, path)
		for (var/list/problem in S.problems)
			if (problem["level"] == "error")
				warning("Mind UI schema \"[id]\": [problem["path"] ? "[problem["path"]]: " : ""][problem["message"]]")
		loaded[id] = S
	return loaded

// Reads every schema from disk again, and rebuilds the UIs built from them. Schemas that were never saved are kept.
/proc/reload_mind_ui_schemas()
	var/list/previous = mind_ui_schemas
	mind_ui_schemas = load_mind_ui_schemas()
	for (var/id in previous)
		var/datum/mind_ui_schema/S = previous[id]
		if (!S.file && !(id in mind_ui_schemas))
			mind_ui_schemas[id] = S
	for (var/id in mind_ui_schema_users)
		rebuild_mind_uis_using(id)

/proc/mind_ui_schema_register(var/datum/mind_ui/ui)
	var/list/users = mind_ui_schema_users[ui.schema_id]
	if (!users)
		users = list()
		mind_ui_schema_users[ui.schema_id] = users
	users |= ui

/proc/mind_ui_schema_unregister(var/datum/mind_ui/ui)
	var/list/users = mind_ui_schema_users[ui.schema_id]
	if (!users)
		return
	users -= ui
	if (!users.len)
		mind_ui_schema_users -= ui.schema_id

// Rebuilds every UI built from that schema
/proc/rebuild_mind_uis_using(var/id)
	var/list/users = mind_ui_schema_users[id]
	if (!users)
		return
	for (var/datum/mind_ui/ui in users.Copy())
		if (!QDELETED(ui))
			ui.RebuildSchema()

////////////////////////////////////////////////////////////////////
//																  //
//						   BUILDING UIS							  //
//																  //
////////////////////////////////////////////////////////////////////

/datum/mind_ui
	var/list/schema_node = null		// The schema node this UI was built from: the root of schema_id's schema, or one of its children
	var/list/schema_context = null	// Copies of a repeated child: the repeated entry under its "as" name, "index" and "key"
	var/list/schema_repeats = null	// repeated child node -> list of its copies
	var/list/schema_data = null		// Roots only: the data read since the last Display() or Refresh(), see GetSchemaDataCached()
	var/from_schema = FALSE			// Built by its parent's schema, and so deleted when that schema is rebuilt
	var/schema_depth = 0			// How many schema children deep this UI is
	var/schema_element_count = 0	// Roots only: how many elements schemas built in this tree
	var/schema_spawning = FALSE			// TRUE while SpawnSchemaChild() creates a child of a DM type, see /datum/mind_ui/New()
	var/list/schema_spawning_context = null	// The schema_context that child gets

// Data the templates, conditions and repeats of this UI's schema read. Only called on roots.
// Windows read their host's mind_ui_data(). Override it to give data to UIs that aren't windows.
/datum/mind_ui/proc/GetSchemaData()
	var/datum/H = GetHost()
	if (H && !H.gcDestroyed)
		return H.mind_ui_data(GetUser(), GetAncestor())
	return list()

// The data of the root of this UI, read once per Display() or Refresh()
/datum/mind_ui/proc/GetSchemaDataCached()
	var/datum/mind_ui/root = GetAncestor()
	if (isnull(root.schema_data))
		var/list/data = root.GetSchemaData()
		root.schema_data = islist(data) ? data : list()
	return root.schema_data

// Called on the parent of the element by schema elements with an action or item_action. Override it to handle the actions
// of UIs that aren't windows. By default it goes up to the root, which sends it to the window's host with Act().
/datum/mind_ui/proc/SchemaAct(var/action, var/list/params, var/mob/user)
	if (parent)
		return parent.SchemaAct(action, params, user)
	return Act(action, params)

// The schema node to build this UI from, or null.
/datum/mind_ui/proc/GetSchemaNode()
	if (schema_node)
		return schema_node
	if (!schema_id)
		return null
	mind_ui_schema_register(src)
	var/datum/mind_ui_schema/S = get_mind_ui_schema(schema_id)
	if (!S)
		return null
	schema_node = S.data
	return schema_node

// Applies the keys of node that are about the UI itself rather than its contents
/datum/mind_ui/proc/ApplySchemaNode(var/list/node)
	if (mind_ui_schema_valid_anchor(node["anchor_x"], TRUE))
		x = node["anchor_x"]
	if (mind_ui_schema_valid_anchor(node["anchor_y"], FALSE))
		y = node["anchor_y"]
	var/group = mind_ui_schema_group(node["layer_group"])
	if (!isnull(group))
		offset_layer = group

// Builds the elements and children of node
/datum/mind_ui/proc/BuildSchema(var/list/node)
	var/list/element_defs = node["elements"]
	if (islist(element_defs))
		for (var/list/def in element_defs)
			SpawnSchemaElement(def)
	var/list/child_nodes = node["children"]
	if (islist(child_nodes))
		for (var/list/child_node in child_nodes)
			if (child_node["repeat"])
				if (!schema_repeats)
					schema_repeats = list()
				schema_repeats[child_node] = list()
				SyncSchemaRepeat(child_node, FALSE)
			else
				SpawnSchemaChild(child_node)

// Deletes what the schema built in this UI and builds it again. Called on the UIs whose schema_id changed.
/datum/mind_ui/proc/RebuildSchema()
	if (gcDestroyed || !mind)
		return
	for (var/datum/mind_ui/child in subUIs.Copy())
		if (child.from_schema)
			qdel(child)
	for (var/obj/abstract/mind_ui_element/element in elements.Copy())
		if (element.schema_def)
			qdel(element)
	schema_repeats = null
	schema_node = null
	x = initial(x)
	y = initial(y)
	offset_layer = initial(offset_layer)
	var/list/node = GetSchemaNode()
	if (node)
		ApplySchemaNode(node)
		BuildSchema(node)
	else if (istype(src, /datum/mind_ui/window/schema))
		var/datum/mind_ui/window/schema/W = src
		W.Close() // its schema is gone, and it was all the window had
		return
	UpdateUIScreenLoc()
	var/mob/M = GetUser()
	var/client/C = M?.client
	if (C)
		for (var/datum/mind_ui/ui in GetTree())
			C.screen |= ui.elements
	if (active)
		Display()
	else
		Hide(TRUE)

// Adds or removes the copies of the repeated children, and gives them their entry. Called before UIs display or refresh.
// show displays the new copies at once. Display() leaves it unset, because it displays every child right after.
/datum/mind_ui/proc/SyncSchema(var/show = TRUE)
	if (!parent)
		schema_data = null // read the data again
	if (schema_repeats)
		for (var/list/node in schema_repeats)
			SyncSchemaRepeat(node, show)

/datum/mind_ui/proc/SyncSchemaRepeat(var/list/node, var/show)
	var/list/copies = schema_repeats[node]
	if (!copies)
		return
	var/list/entries = ResolveSchemaPath(node["repeat"])
	var/count = 0
	if (islist(entries))
		var/limit = isnum(node["max"]) ? clamp(round(node["max"]), 0, MIND_UI_SCHEMA_MAX_REPEAT) : MIND_UI_SCHEMA_DEFAULT_REPEAT
		count = min(entries.len, limit)
	while (copies.len > count)
		var/datum/mind_ui/extra = copies[copies.len]
		copies.len--
		qdel(extra)
	var/columns = isnum(node["columns"]) ? max(0, round(node["columns"])) : 1
	var/step_x = isnum(node["step_x"]) ? node["step_x"] : 32
	var/step_y = isnum(node["step_y"]) ? node["step_y"] : -32
	var/entry_name = (istext(node["as"]) && node["as"]) ? node["as"] : "item"
	for (var/i = 1 to count)
		var/list/context = mind_ui_schema_repeat_context(entries, i, entry_name)
		if (i <= copies.len)
			var/datum/mind_ui/copy = copies[i]
			copy.schema_context = context
			continue
		var/column = columns ? (i - 1) % columns : i - 1
		var/row = columns ? round((i - 1) / columns) : 0
		var/datum/mind_ui/copy = SpawnSchemaChild(node, context, column * step_x, row * step_y, show)
		if (!copy)
			break
		copies += copy

/proc/mind_ui_schema_repeat_context(var/list/entries, var/index, var/entry_name)
	var/entry = entries[index]
	var/list/context = list("index" = index)
	if (istext(entry) && !isnull(entries[entry])) // entries is an object, entry is one of its keys
		context["key"] = entry
		entry = entries[entry]
	context[entry_name] = entry
	return context

// Builds an element from a schema element. Returns it, or null if it couldn't be built.
/datum/mind_ui/proc/SpawnSchemaElement(var/list/def)
	if (!mind_ui_is_dict(def))
		return null
	var/datum/mind_ui/root = GetAncestor()
	if (root.schema_element_count >= MIND_UI_SCHEMA_MAX_ELEMENTS)
		return null
	var/obj/abstract/mind_ui_element/element
	try
		var/type_text = def["type"]
		if (type_text)
			var/element_type = istext(type_text) ? text2path(type_text) : null
			if (!ispath(element_type, /obj/abstract/mind_ui_element))
				return null
			element = new element_type(null, src)
			if (QDELETED(element))
				return null
			mind_ui_schema_apply_common(element, def)
			element.UpdateUIScreenLoc()
			element.schema_def = def // only once it's built: elements with a schema_def take themselves off the count when deleted
		else
			element = new /obj/abstract/mind_ui_element/hoverable/movable/schema(null, src, def)
			if (QDELETED(element))
				return null
	catch (var/exception/e)
		warning("Mind UI [type] couldn't build the schema element [def["id"] || def["type"]]: [e].")
		if (element && !element.gcDestroyed)
			qdel(element)
		return null
	elements += element
	root.schema_element_count++
	return element

// Builds a child UI from a schema child, offset by dx, dy. Shown at once if show is set, else left to its parent's next Display().
/datum/mind_ui/proc/SpawnSchemaChild(var/list/node, var/list/context = null, var/dx = 0, var/dy = 0, var/show = FALSE)
	if (!mind_ui_is_dict(node) || schema_depth >= MIND_UI_SCHEMA_MAX_DEPTH)
		return null
	var/datum/mind_ui/child
	try
		var/type_text = node["type"]
		if (type_text)
			var/child_type = istext(type_text) ? text2path(type_text) : null
			if (!mind_ui_schema_valid_child_type(child_type))
				return null
			// The child takes from_schema, schema_depth and its context in New(), before it builds its own schema if it has one
			schema_spawning = TRUE
			schema_spawning_context = context
			child = new child_type(mind, src)
			schema_spawning = FALSE
			schema_spawning_context = null
			if (QDELETED(child))
				return null
			var/shift_x = offset_x + dx + (isnum(node["x"]) ? node["x"] : 0)
			var/shift_y = offset_y + dy + (isnum(node["y"]) ? node["y"] : 0)
			if (shift_x || shift_y)
				child.MoveBy(shift_x, shift_y)
		else
			child = new /datum/mind_ui/schema_node(mind, src, node, context, dx, dy)
			if (QDELETED(child))
				return null
	catch (var/exception/e)
		schema_spawning = FALSE
		schema_spawning_context = null
		warning("Mind UI [type] couldn't build the schema child [node["id"] || node["type"]]: [e].")
		if (child && !child.gcDestroyed)
			qdel(child)
		return null
	subUIs += child
	if (show)
		if (active && child.display_with_parent && child.Valid())
			child.Display()
		else
			child.Hide(TRUE)
	return child

// The element built from the schema element with that id, in this UI or below it
/datum/mind_ui/proc/GetSchemaElement(var/id)
	for (var/obj/abstract/mind_ui_element/element in elements)
		if (element.schema_def && element.schema_def["id"] == id)
			return element
	for (var/datum/mind_ui/child in subUIs)
		var/obj/abstract/mind_ui_element/found = child.GetSchemaElement(id)
		if (found)
			return found
	return null

////////////////////////////////////////////////////////////////////
//																  //
//					  TEMPLATES AND CONDITIONS					  //
//																  //
////////////////////////////////////////////////////////////////////

// The value at a dotted path: the first key is looked for in the repeat contexts from this UI up, then in the root's data.
/datum/mind_ui/proc/ResolveSchemaPath(var/path)
	if (!istext(path) || !path)
		return null
	var/list/keys = splittext(path, ".")
	var/first = keys[1]
	var/value = null
	var/found = FALSE
	var/datum/mind_ui/ui = src
	while (ui)
		if (ui.schema_context && (first in ui.schema_context))
			value = ui.schema_context[first]
			found = TRUE
			break
		ui = ui.parent
	if (!found)
		var/list/data = GetSchemaDataCached()
		value = data[first]
	for (var/i = 2 to keys.len)
		value = mind_ui_schema_index(value, keys[i])
		if (isnull(value))
			return null
	return value

/proc/mind_ui_schema_index(var/value, var/key)
	if (!islist(value))
		return null
	var/list/L = value
	if (mind_ui_is_dict(L)) // a number is just a key in an object, as in Mind Control's preview
		return L[key]
	var/n = text2num(key)
	if (!isnull(n) && "[n]" == key)
		if (n >= 1 && n <= L.len && n == round(n))
			return L[n]
		return null
	return L[key]

// Whether a condition ("path" or "!path") holds
/datum/mind_ui/proc/CheckSchemaCondition(var/condition)
	if (!istext(condition) || !condition)
		return TRUE
	var/negate = FALSE
	if (copytext(condition, 1, 2) == "!")
		negate = TRUE
		condition = copytext(condition, 2)
	var/result = mind_ui_schema_truthy(ResolveSchemaPath(condition))
	return negate ? !result : result

/proc/mind_ui_schema_truthy(var/value)
	if (islist(value))
		var/list/L = value
		return L.len > 0
	return value ? TRUE : FALSE

// Replaces every {path} in text by its value. HTML-escapes the values if escape is set.
/datum/mind_ui/proc/FormatSchemaText(var/text, var/escape = FALSE)
	if (isnum(text))
		return "[text]"
	if (!istext(text))
		return ""
	if (!findtext(text, "{"))
		return text
	var/regex/R = new(@"\{([\w.]+)\}", "g")
	var/result = ""
	var/last = 1
	while (R.Find(text))
		var/value = mind_ui_schema_value_text(ResolveSchemaPath(R.group[1]))
		if (escape)
			value = html_encode(value)
		result += copytext(text, last, R.index) + value
		last = R.next
	return result + copytext(text, last)

/proc/mind_ui_schema_value_text(var/value)
	if (isnull(value) || islist(value))
		return ""
	return "[value]"

////////////////////////////////////////////////////////////////////
//																  //
//						  SCHEMA CHILD UI						  //
//																  //
////////////////////////////////////////////////////////////////////
// A child UI built from a schema child node. It starts with its parent's anchors, layer group and offset.

/datum/mind_ui/schema_node
	display_with_parent = TRUE

/datum/mind_ui/schema_node/New(var/datum/mind/M, var/datum/mind_ui/parent_ui, var/list/node, var/list/context, var/dx = 0, var/dy = 0)
	schema_node = node
	schema_context = context
	from_schema = TRUE
	if (istype(parent_ui))
		x = parent_ui.x
		y = parent_ui.y
		offset_layer = parent_ui.offset_layer
		offset_x = parent_ui.offset_x
		offset_y = parent_ui.offset_y
		schema_depth = parent_ui.schema_depth + 1
	offset_x += dx + (isnum(node["x"]) ? node["x"] : 0)
	offset_y += dy + (isnum(node["y"]) ? node["y"] : 0)
	if (!isnull(node["display_with_parent"]))
		display_with_parent = node["display_with_parent"] ? TRUE : FALSE
	if (!isnull(node["never_move"]))
		never_move = node["never_move"] ? TRUE : FALSE
	..(M, parent_ui)

/datum/mind_ui/schema_node/Valid()
	if (schema_node && !CheckSchemaCondition(schema_node["show_if"]))
		return FALSE
	return ..()

// Shows or hides the child when its show_if changes
/datum/mind_ui/schema_node/Refresh()
	if (display_with_parent && parent?.active)
		if (!Valid())
			if (active)
				Hide()
			return
		if (!active)
			Display()
			return
	..()

////////////////////////////////////////////////////////////////////
//																  //
//							SCHEMA WINDOW						  //
//																  //
////////////////////////////////////////////////////////////////////
// A window made only of a schema. Open it with mind.OpenSchemaWindow(schema_id, host).

/datum/mind_ui/window/schema

/datum/mind_ui/window/schema/New(var/datum/mind/M, var/datum/mind_ui/parent_ui, var/datum/host_datum, var/schema, var/mob/viewer)
	if (!schema)
		warning("A schema window was opened without a schema, use mind.OpenSchemaWindow().")
		qdel(src)
		return
	..()

////////////////////////////////////////////////////////////////////
//																  //
//						   SCHEMA ELEMENT						  //
//																  //
////////////////////////////////////////////////////////////////////

/obj/abstract/mind_ui_element
	var/list/schema_def = null	// The schema element this element was built from, if any

// Applies the keys every element supports, including DM element types. Keys that aren't there leave the element as it is.
/proc/mind_ui_schema_apply_common(var/obj/abstract/mind_ui_element/element, var/list/def)
	if (istext(def["name"]))
		element.name = def["name"]
	if (istext(def["icon"]))
		var/icon_file = mind_ui_schema_icon(def["icon"])
		if (icon_file)
			element.icon = icon_file
	if (istext(def["icon_state"]) && !findtext(def["icon_state"], "{"))
		element.icon_state = def["icon_state"]
		element.base_icon_state = element.icon_state
	if (isnum(def["x"]))
		element.offset_x = def["x"]
	if (isnum(def["y"]))
		element.offset_y = def["y"]
	var/layer = mind_ui_schema_layer(def["layer"])
	if (!isnull(layer))
		element.base_layer = layer
	if (isnum(def["alpha"]))
		element.alpha = clamp(round(def["alpha"]), 0, 255)
	if (mind_ui_schema_valid_color(def["color"]))
		element.color = def["color"]
	if (def["mouse_opacity"] in list(0, 1, 2))
		element.mouse_opacity = def["mouse_opacity"]

// The element type of schema elements without a "type". Its "kind" decides what it does: it's a plain image, a button,
// a close button or a move handle. Being movable lets it be any of them.
/obj/abstract/mind_ui_element/hoverable/movable/schema
	name = ""
	icon = null
	icon_state = ""
	layer = MIND_UI_BACK
	hover_state = FALSE
	var/schema_kind = "image"
	var/explicit_hover_state = null	// The schema's hover_state. Null to use the -hover state if the icon has one.

/obj/abstract/mind_ui_element/hoverable/movable/schema/initialize(mapload, var/datum/mind_ui/P, var/list/def)
	// Before ..(): the element's setup reads the icon state and layer the def gives it
	schema_def = def
	if (mind_ui_is_dict(def))
		ApplySchemaDef(def)
	. = ..(mapload, P)

/obj/abstract/mind_ui_element/hoverable/movable/schema/proc/ApplySchemaDef(var/list/def)
	schema_kind = (def["kind"] in mind_ui_schema_kinds) ? def["kind"] : "image"
	if (schema_kind == "close" || schema_kind == "move")
		icon = 'icons/ui/16x16.dmi'
		icon_state = schema_kind
		base_layer = MIND_UI_BUTTON
	else if (schema_kind == "button")
		base_layer = MIND_UI_BUTTON
	else
		base_layer = MIND_UI_BACK
	mind_ui_schema_apply_common(src, def)
	explicit_hover_state = isnull(def["hover_state"]) ? null : (def["hover_state"] ? TRUE : FALSE)
	move_whole_ui = (schema_kind == "move")
	move_root_ui = move_whole_ui
	if (schema_kind != "image" && (def["tooltip"] || def["tooltip_title"]))
		element_flags |= MINDUI_FLAG_TOOLTIP
	maptext_x = isnum(def["text_x"]) ? def["text_x"] : 0
	maptext_y = isnum(def["text_y"]) ? def["text_y"] : 0
	maptext_width = isnum(def["text_width"]) ? def["text_width"] : 128
	maptext_height = isnum(def["text_height"]) ? def["text_height"] : 32

/obj/abstract/mind_ui_element/hoverable/movable/schema/UpdateIcon(var/appear = FALSE)
	if (!parent || !schema_def)
		return
	if (!parent.CheckSchemaCondition(schema_def["show_if"]))
		invisibility = 101
		return
	if (parent.active)
		invisibility = 0

	var/state_template = schema_def["icon_state"]
	if (istext(state_template) && findtext(state_template, "{"))
		base_icon_state = parent.FormatSchemaText(state_template)
	if (!isnull(explicit_hover_state))
		hover_state = explicit_hover_state
	else
		hover_state = (schema_kind != "image") && ("[base_icon_state]-hover" in mind_ui_schema_icon_states(icon))
	icon_state = (hovering && hover_state) ? "[base_icon_state]-hover" : base_icon_state

	tooltip_title = parent.FormatSchemaText(schema_def["tooltip_title"] || name, TRUE)
	tooltip_content = parent.FormatSchemaText(schema_def["tooltip"], TRUE)

	var/text = schema_def["text"]
	if ((istext(text) && text != "") || isnum(text))
		maptext = BuildMaptext(parent.FormatSchemaText(text, TRUE))
	else
		maptext = null

/obj/abstract/mind_ui_element/hoverable/movable/schema/proc/BuildMaptext(var/text)
	var/font = mind_ui_schema_valid_font(schema_def["font"]) ? schema_def["font"] : "Consolas"
	var/font_size = mind_ui_schema_valid_font_size(schema_def["font_size"]) ? schema_def["font_size"] : "8pt"
	var/text_color = mind_ui_schema_valid_color(schema_def["text_color"]) ? schema_def["text_color"] : "#ffffff"
	var/align = (schema_def["text_align"] in list("left", "center", "right")) ? schema_def["text_align"] : "left"
	var/outline = mind_ui_schema_valid_color(schema_def["text_outline"]) ? "-dm-text-outline:1px [schema_def["text_outline"]];" : ""
	return {"<div style="font-family:'[font]';font-size:[font_size];color:[text_color];text-align:[align];[outline]">[text]</div>"}

// Close buttons skip the window's status check, like /obj/abstract/mind_ui_element/hoverable/close
/obj/abstract/mind_ui_element/hoverable/movable/schema/Click(location, control, params)
	if (schema_kind == "close")
		parent?.Close()
		return
	return ..()

/obj/abstract/mind_ui_element/hoverable/movable/schema/OnClick(var/mob/user, var/params)
	var/action = schema_def ? schema_def["action"] : null
	if (!istext(action) || !action)
		return ..()
	var/click_state = schema_def["click_state"]
	if (istext(click_state) && click_state)
		flick(click_state, src)
	parent?.SchemaAct(action, BuildSchemaParams(), user)

/obj/abstract/mind_ui_element/hoverable/movable/schema/AcceptsItem(var/obj/item/I, var/mob/user)
	var/item_action = schema_def ? schema_def["item_action"] : null
	if (!istext(item_action) || !item_action)
		return FALSE
	var/list/item_types = schema_def["item_types"]
	if (!islist(item_types) || !item_types.len)
		return TRUE
	for (var/type_text in item_types)
		var/item_type = istext(type_text) ? text2path(type_text) : null
		if (item_type && istype(I, item_type))
			return TRUE
	return FALSE

/obj/abstract/mind_ui_element/hoverable/movable/schema/OnItemUse(var/obj/item/I, var/mob/user, var/params)
	parent?.SchemaAct(schema_def["item_action"], BuildSchemaParams(), user)

// The schema's params, with their templates filled in
/obj/abstract/mind_ui_element/hoverable/movable/schema/proc/BuildSchemaParams()
	var/list/result = list()
	var/list/template = schema_def["params"]
	if (!mind_ui_is_dict(template))
		return result
	for (var/key in template)
		var/value = template[key]
		if (istext(value))
			value = parent.FormatSchemaText(value)
		else if (islist(value))
			var/list/L = value
			value = L.Copy()
		result[key] = value
	return result

// Only move handles can be dragged
/obj/abstract/mind_ui_element/hoverable/movable/schema/MouseDown(location, control, params)
	if (schema_kind == "move")
		return ..()

/obj/abstract/mind_ui_element/hoverable/movable/schema/MouseUp(location, control, params)
	if (schema_kind == "move")
		return ..()

/obj/abstract/mind_ui_element/hoverable/movable/schema/MouseDrop(over_object, src_location, over_location, src_control, over_control, params)
	if (schema_kind == "move")
		return ..()
	DraggedOnto(over_object)

/obj/abstract/mind_ui_element/hoverable/movable/schema/AltClick(mob/user)
	if (schema_kind == "move")
		return ..()

////////////////////////////////////////////////////////////////////
//																  //
//							  HELPERS							  //
//																  //
////////////////////////////////////////////////////////////////////

// JSON objects and arrays both decode to lists. This tells them apart, except an empty one, which is both.
/proc/mind_ui_is_dict(var/list/L)
	if (!islist(L))
		return FALSE
	if (!L.len)
		return TRUE
	for (var/key in L)
		if (!istext(key))
			return FALSE
		if (!isnull(L[key]))
			return TRUE
	// Every value is null: {"key": null} and ["key"] look the same from DM, but the list remembers its keys have values,
	// and json_encode() writes it back as the object it was
	return copytext(json_encode(L), 1, 2) == "{"

/proc/mind_ui_schema_valid_id(var/id)
	if (!istext(id))
		return FALSE
	var/regex/R = regex(@"^[a-z0-9_]+$")
	return R.Find(id) ? TRUE : FALSE

// Whether a schema child can be of that DM type. Not windows, and not UIs with a uniqueID: a mind has only one of
// those, in its activeUIs, and a copy built by a schema would take that place from the real one.
/proc/mind_ui_schema_valid_child_type(var/child_type)
	if (!ispath(child_type, /datum/mind_ui) || ispath(child_type, /datum/mind_ui/window))
		return FALSE
	var/datum/mind_ui/prototype = child_type
	return !initial(prototype.uniqueID)

/proc/mind_ui_schema_valid_anchor(var/anchor, var/horizontal)
	if (!istext(anchor))
		return FALSE
	var/regex/R = horizontal ? regex(@"^((LEFT|RIGHT|CENTER|WEST|EAST)([+-]\d+)?|\d+)$") : regex(@"^((TOP|BOTTOM|CENTER|NORTH|SOUTH)([+-]\d+)?|\d+)$")
	return R.Find(anchor) ? TRUE : FALSE

/proc/mind_ui_schema_valid_color(var/color)
	if (!istext(color))
		return FALSE
	var/regex/R = regex(@"^#([0-9a-fA-F]{3}|[0-9a-fA-F]{6}|[0-9a-fA-F]{8})$")
	return R.Find(color) ? TRUE : FALSE

/proc/mind_ui_schema_valid_font(var/font)
	if (!istext(font))
		return FALSE
	var/regex/R = regex(@"^[\w ,\-]+$")
	return R.Find(font) ? TRUE : FALSE

/proc/mind_ui_schema_valid_font_size(var/size)
	if (!istext(size))
		return FALSE
	var/regex/R = regex(@"^\d+(\.\d+)?(pt|px)$")
	return R.Find(size) ? TRUE : FALSE

// The layer of a schema "layer" value, or null if it isn't one
/proc/mind_ui_schema_layer(var/value)
	if (isnum(value))
		return value
	if (istext(value) && (value in mind_ui_schema_layers))
		return mind_ui_schema_layers[value]
	return null

// The offset_layer of a schema "layer_group" value, or null if it isn't one
/proc/mind_ui_schema_group(var/value)
	if (isnum(value))
		return value
	if (istext(value) && (value in mind_ui_schema_groups))
		return mind_ui_schema_groups[value]
	return null

/proc/mind_ui_schema_valid_icon_path(var/path)
	if (!istext(path) || copytext(path, 1, 7) != "icons/")
		return FALSE
	if (findtext(path, "..") || findtext(path, "\\"))
		return FALSE
	var/extension = lowertext(copytext(path, -4))
	return extension == ".dmi" || extension == ".png"

var/list/mind_ui_schema_icon_cache = list()

// The icon file at path, or null. Only .dmi and .png files under icons/ can be used.
/proc/mind_ui_schema_icon(var/path)
	if (!mind_ui_schema_valid_icon_path(path))
		return null
	var/icon_file = mind_ui_schema_icon_cache[path]
	if (icon_file)
		return icon_file
	if (!fexists(path))
		return null
	icon_file = fcopy_rsc(file(path))
	mind_ui_schema_icon_cache[path] = icon_file
	return icon_file

var/list/mind_ui_schema_icon_states_cache = list()

/proc/mind_ui_schema_icon_states(var/icon_file)
	if (!icon_file)
		return list()
	var/list/states = mind_ui_schema_icon_states_cache[icon_file]
	if (!states)
		states = icon_states(icon_file)
		mind_ui_schema_icon_states_cache[icon_file] = states
	return states

////////////////////////////////////////////////////////////////////
//																  //
//							VALIDATION							  //
//																  //
////////////////////////////////////////////////////////////////////
// Returns a list of problems, each a list("level" = "error" or "warning", "path" = "children[0].elements[2].icon", "message")

/proc/mind_ui_schema_validate(var/list/data)
	var/list/problems = list()
	if (!mind_ui_is_dict(data))
		mind_ui_schema_problem(problems, "error", "", "The schema must be a JSON object.")
		return problems
	if (!mind_ui_schema_valid_id(data["id"]))
		mind_ui_schema_problem(problems, "error", "id", "The id must be made of lowercase letters, digits and underscores.")
	if (!isnull(data["version"]) && (!isnum(data["version"]) || data["version"] > MIND_UI_SCHEMA_VERSION))
		mind_ui_schema_problem(problems, "warning", "version", "This server reads version [MIND_UI_SCHEMA_VERSION] of the format.")
	mind_ui_schema_check_keys(problems, data, mind_ui_schema_root_keys, "")
	mind_ui_schema_check_text(problems, data, list("description"), "")
	if (!isnull(data["single_instance"]) && !(data["single_instance"] in list(0, 1)))
		mind_ui_schema_problem(problems, "error", "single_instance", "Must be true or false.")
	if (!isnull(data["preview_data"]) && !mind_ui_is_dict(data["preview_data"]))
		mind_ui_schema_problem(problems, "error", "preview_data", "Must be an object.")
	var/list/count = list(0)
	mind_ui_schema_validate_ui(problems, data, "", 0, count)
	if (count[1] > MIND_UI_SCHEMA_MAX_ELEMENTS)
		mind_ui_schema_problem(problems, "error", "", "The schema has [count[1]] elements, more than the [MIND_UI_SCHEMA_MAX_ELEMENTS] a UI can have.")
	return problems

/proc/mind_ui_schema_problem(var/list/problems, var/level, var/path, var/message)
	problems += list(list("level" = level, "path" = path, "message" = message))

// Checks the keys a root and a child have in common, and their elements and children
/proc/mind_ui_schema_validate_ui(var/list/problems, var/list/node, var/path, var/depth, var/list/count)
	var/prefix = path ? "[path]." : ""
	if (!isnull(node["anchor_x"]) && !mind_ui_schema_valid_anchor(node["anchor_x"], TRUE))
		mind_ui_schema_problem(problems, "error", "[prefix]anchor_x", "Not a horizontal anchor, like CENTER, LEFT+1 or RIGHT-2.")
	if (!isnull(node["anchor_y"]) && !mind_ui_schema_valid_anchor(node["anchor_y"], FALSE))
		mind_ui_schema_problem(problems, "error", "[prefix]anchor_y", "Not a vertical anchor, like CENTER, TOP-1 or BOTTOM+2.")
	if (!isnull(node["layer_group"]) && isnull(mind_ui_schema_group(node["layer_group"])))
		mind_ui_schema_problem(problems, "error", "[prefix]layer_group", "Must be A, B, C or D.")

	var/list/element_defs = node["elements"]
	if (!isnull(element_defs) && (!islist(element_defs) || (element_defs.len && mind_ui_is_dict(element_defs))))
		mind_ui_schema_problem(problems, "error", "[prefix]elements", "Must be an array.")
	else if (element_defs)
		for (var/i = 1 to element_defs.len)
			count[1]++
			mind_ui_schema_validate_element(problems, element_defs[i], "[prefix]elements\[[i - 1]\]")

	var/list/child_nodes = node["children"]
	if (!isnull(child_nodes) && (!islist(child_nodes) || (child_nodes.len && mind_ui_is_dict(child_nodes))))
		mind_ui_schema_problem(problems, "error", "[prefix]children", "Must be an array.")
	else if (child_nodes)
		if (child_nodes.len && depth >= MIND_UI_SCHEMA_MAX_DEPTH)
			mind_ui_schema_problem(problems, "error", "[prefix]children", "Children can't be nested more than [MIND_UI_SCHEMA_MAX_DEPTH] deep.")
			return
		for (var/i = 1 to child_nodes.len)
			mind_ui_schema_validate_child(problems, child_nodes[i], "[prefix]children\[[i - 1]\]", depth + 1, count)

/proc/mind_ui_schema_validate_element(var/list/problems, var/list/def, var/path)
	if (!mind_ui_is_dict(def))
		mind_ui_schema_problem(problems, "error", path, "An element must be a JSON object.")
		return
	mind_ui_schema_check_keys(problems, def, mind_ui_schema_element_keys, path)
	mind_ui_schema_check_text(problems, def, list("id", "name", "icon_state", "tooltip_title", "tooltip", "show_if", "action", "click_state", "item_action"), path)
	mind_ui_schema_check_numbers(problems, def, list("x", "y", "alpha", "text_x", "text_y", "text_width", "text_height", "art_scale", "art_y", "hit_x", "hit_y", "hit_width", "hit_height"), path)
	if (!isnull(def["text"]) && !istext(def["text"]) && !isnum(def["text"]))
		mind_ui_schema_problem(problems, "error", "[path].text", "Must be a string.")
	if (!isnull(def["kind"]) && !(def["kind"] in mind_ui_schema_kinds))
		mind_ui_schema_problem(problems, "error", "[path].kind", "Must be one of [jointext(mind_ui_schema_kinds, ", ")].")
	if (!isnull(def["type"]))
		var/element_type = istext(def["type"]) ? text2path(def["type"]) : null
		if (!ispath(element_type, /obj/abstract/mind_ui_element))
			mind_ui_schema_problem(problems, "error", "[path].type", "Not a /obj/abstract/mind_ui_element type.")
		else if (!isnull(def["kind"]))
			mind_ui_schema_problem(problems, "warning", "[path].kind", "Ignored, because type is set.")
	if (!isnull(def["icon"]))
		if (!mind_ui_schema_valid_icon_path(def["icon"]))
			mind_ui_schema_problem(problems, "error", "[path].icon", "Must be a .dmi or .png file under icons/.")
		else if (!fexists(def["icon"]))
			mind_ui_schema_problem(problems, "error", "[path].icon", "There is no file [def["icon"]].")
	if (isnum(def["alpha"]) && (def["alpha"] < 0 || def["alpha"] > 255))
		mind_ui_schema_problem(problems, "warning", "[path].alpha", "Must be between 0 and 255.")
	if (!isnull(def["layer"]) && isnull(mind_ui_schema_layer(def["layer"])))
		mind_ui_schema_problem(problems, "error", "[path].layer", "Must be BACK, BUTTON, FRONT or a number.")
	if (!isnull(def["mouse_opacity"]) && !(def["mouse_opacity"] in list(0, 1, 2)))
		mind_ui_schema_problem(problems, "error", "[path].mouse_opacity", "Must be 0, 1 or 2.")
	if (!isnull(def["hover_state"]) && !(def["hover_state"] in list(0, 1)))
		mind_ui_schema_problem(problems, "error", "[path].hover_state", "Must be true or false.")
	for (var/key in list("color", "text_color", "text_outline"))
		if (!isnull(def[key]) && !mind_ui_schema_valid_color(def[key]))
			mind_ui_schema_problem(problems, "error", "[path].[key]", "Must be a color like #ff8000.")
	if (!isnull(def["font"]) && !mind_ui_schema_valid_font(def["font"]))
		mind_ui_schema_problem(problems, "error", "[path].font", "Must be a font name.")
	if (!isnull(def["font_size"]) && !mind_ui_schema_valid_font_size(def["font_size"]))
		mind_ui_schema_problem(problems, "error", "[path].font_size", "Must be a size like 8pt or 12px.")
	if (!isnull(def["text_align"]) && !(def["text_align"] in list("left", "center", "right")))
		mind_ui_schema_problem(problems, "error", "[path].text_align", "Must be left, center or right.")
	if (!isnull(def["params"]) && !mind_ui_is_dict(def["params"]))
		mind_ui_schema_problem(problems, "error", "[path].params", "Must be an object.")
	if (!isnull(def["item_types"]))
		var/list/item_types = def["item_types"]
		if (!islist(item_types) || mind_ui_is_dict(item_types) && item_types.len)
			mind_ui_schema_problem(problems, "error", "[path].item_types", "Must be an array of item types.")
		else
			for (var/type_text in item_types)
				if (!ispath(istext(type_text) ? text2path(type_text) : null, /obj/item))
					mind_ui_schema_problem(problems, "warning", "[path].item_types", "[type_text] isn't an /obj/item type.")
	if (def["tooltip"] && (isnull(def["kind"]) || def["kind"] == "image") && isnull(def["type"]))
		mind_ui_schema_problem(problems, "warning", "[path].tooltip", "Images don't show tooltips, make it a button.")

/proc/mind_ui_schema_validate_child(var/list/problems, var/list/node, var/path, var/depth, var/list/count)
	if (!mind_ui_is_dict(node))
		mind_ui_schema_problem(problems, "error", path, "A child must be a JSON object.")
		return
	mind_ui_schema_check_keys(problems, node, mind_ui_schema_child_keys, path)
	mind_ui_schema_check_text(problems, node, list("id", "show_if", "repeat", "as"), path)
	mind_ui_schema_check_numbers(problems, node, list("x", "y", "columns", "step_x", "step_y", "max"), path)
	for (var/key in list("display_with_parent", "never_move"))
		if (!isnull(node[key]) && !(node[key] in list(0, 1)))
			mind_ui_schema_problem(problems, "error", "[path].[key]", "Must be true or false.")
	if (isnum(node["max"]) && (node["max"] < 0 || node["max"] > MIND_UI_SCHEMA_MAX_REPEAT))
		mind_ui_schema_problem(problems, "warning", "[path].max", "Must be between 0 and [MIND_UI_SCHEMA_MAX_REPEAT].")
	if (!isnull(node["type"]))
		var/child_type = istext(node["type"]) ? text2path(node["type"]) : null
		if (!ispath(child_type, /datum/mind_ui) || ispath(child_type, /datum/mind_ui/window))
			mind_ui_schema_problem(problems, "error", "[path].type", "Not a /datum/mind_ui type, or a window.")
		else if (!mind_ui_schema_valid_child_type(child_type))
			mind_ui_schema_problem(problems, "error", "[path].type", "[child_type] has a uniqueID: it's a UI a mind has only one of, so a schema can't place it.")
		for (var/key in list("anchor_x", "anchor_y", "layer_group", "display_with_parent", "never_move", "show_if", "elements", "children"))
			if (!isnull(node[key]))
				mind_ui_schema_problem(problems, "warning", "[path].[key]", "Ignored, because type is set.")
		return
	mind_ui_schema_validate_ui(problems, node, path, depth, count)

/proc/mind_ui_schema_check_keys(var/list/problems, var/list/node, var/list/known_keys, var/path)
	for (var/key in node)
		if (!(key in known_keys))
			mind_ui_schema_problem(problems, "warning", path ? "[path].[key]" : "[key]", "Unknown key \"[key]\".")

/proc/mind_ui_schema_check_text(var/list/problems, var/list/node, var/list/keys, var/path)
	for (var/key in keys)
		if (!isnull(node[key]) && !istext(node[key]))
			mind_ui_schema_problem(problems, "error", path ? "[path].[key]" : "[key]", "Must be a string.")

/proc/mind_ui_schema_check_numbers(var/list/problems, var/list/node, var/list/keys, var/path)
	for (var/key in keys)
		if (!isnull(node[key]) && !isnum(node[key]))
			mind_ui_schema_problem(problems, "error", path ? "[path].[key]" : "[key]", "Must be a number.")

////////////////////////////////////////////////////////////////////
//																  //
//							  SAVING							  //
//																  //
////////////////////////////////////////////////////////////////////

// The schema as the JSON text it's saved as: known keys in a fixed order, nulls and empty values dropped, tabs.
/proc/mind_ui_schema_to_json(var/list/data)
	return mind_ui_json_write(mind_ui_schema_normalize(data, mind_ui_schema_root_keys), "", null) + "\n"

/proc/mind_ui_schema_normalize(var/list/node, var/list/known_keys)
	if (!mind_ui_is_dict(node))
		return node
	var/list/result = list()
	for (var/key in known_keys)
		if (!(key in node))
			continue
		var/value = node[key]
		if (key == "elements" || key == "children")
			if (islist(value))
				var/list/normalized = list()
				for (var/item in value)
					normalized += list(mind_ui_schema_normalize(item, key == "elements" ? mind_ui_schema_element_keys : mind_ui_schema_child_keys))
				value = normalized
		if (mind_ui_schema_empty(value))
			continue
		result[key] = value
	for (var/key in node)
		if (!istext(key) || (key in known_keys) || isnull(node[key]))
			continue
		result[key] = node[key]
	return result

/proc/mind_ui_schema_empty(var/value)
	if (isnull(value) || value == "")
		return TRUE
	if (islist(value))
		var/list/L = value
		return !L.len
	return FALSE

/proc/mind_ui_json_write(var/value, var/indent, var/key)
	if (islist(value))
		var/list/L = value
		if (!L.len)
			return "\[\]"
		var/inner = indent + "\t"
		var/list/parts = list()
		if (mind_ui_is_dict(L))
			for (var/item_key in L)
				parts += "[inner][json_encode(item_key)]: [mind_ui_json_write(L[item_key], inner, item_key)]"
			return "{\n[jointext(parts, ",\n")]\n[indent]}"
		var/scalars = TRUE
		for (var/item in L)
			if (islist(item))
				scalars = FALSE
			parts += mind_ui_json_write(item, inner, null)
		if (scalars)
			return "\[[jointext(parts, ", ")]\]"
		return "\[\n[inner][jointext(parts, ",\n[inner]")]\n[indent]\]"
	if (key && isnum(value) && (key in mind_ui_schema_bool_keys))
		return value ? "true" : "false"
	return json_encode(value)
