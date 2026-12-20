/*
	Mind Control: the editor of data-driven mind UIs (see _mindUI_schema.dm).

	Its page, html/mind_control.html, runs two ways:
	* In game, from the "Mind Control" verb of the Debug tab (R_DEBUG, which coders have). Every change it makes is
	  applied to the schema at once, which rebuilds every UI built from it, including the preview window it opens on its
	  user's own screen, and it saves schemas through the server.
	* Standalone, opened in a browser from the repository. It then reads and writes the schema files itself, and draws
	  the icons from the .dmi files. See code/_onclick/mindUI/schemas/README.md.

	The page is read from disk every time the verb opens it, so it can be changed without recompiling. Its messages
	are described in the README. It shares the schema format's code with the MCP server through html/mind_control_core.js,
	which is inlined into the page here.

	The preview window's host is the Mind Control datum: it gets the schema's preview_data as its data, and the actions
	of its buttons are shown in the page rather than performed.

	Tools on the same machine, like the Mind Control MCP server (tools/mind_control_mcp), can also reload schemas and open
	previews on a running server through world/Topic(): see LIVE below.

	Only compiled with MIND_CONTROL_ENABLED (developer mode, or unit tests): production servers have neither the verb
	nor the world/Topic() hook. Schemas themselves are always loaded, see _mindUI_schema.dm.
*/

#if MIND_CONTROL_ENABLED

#define MIND_CONTROL_PAGE "html/mind_control.html"
#define MIND_CONTROL_CORE "html/mind_control_core.js"
#define MIND_CONTROL_CORE_TAG "<script src=\"mind_control_core.js\"></script>"
#define MIND_CONTROL_WINDOW "mind_control"
#define MIND_CONTROL_MAX_CHUNKS 256
#define MIND_CONTROL_LIVE_FILE "data/mind_control_live.json"
#define MIND_CONTROL_MAX_ACTIONS 100

var/list/mind_controls = list()	// ckey -> /datum/mind_control
var/datum/ui_state/admin_state/mind_control_state = new(R_DEBUG)

/client/proc/mind_control()
	set name = "Mind Control"
	set category = "Debug"
	set desc = "Edit data-driven mind UIs live, and save them."
	if (!check_rights(R_DEBUG))
		return
	var/datum/mind_control/session = mind_controls[ckey]
	if (!session || session.gcDestroyed)
		session = new
		mind_controls[ckey] = session
	session.client = src
	session.Open()
	log_admin("[key_name(src)] opened Mind Control.")
	feedback_add_details("admin_verb", "MCTL")

/datum/mind_control
	var/client/client
	var/current_id = null		// The schema being edited
	var/preview = TRUE			// Whether to show the current schema on the user's screen
	var/list/chunks = list()	// message id -> list of the chunks received so far

/datum/mind_control/Destroy()
	close_mind_uis(src)
	client = null
	..()

/datum/mind_control/proc/Open()
	var/page = file2text(MIND_CONTROL_PAGE)
	var/core = file2text(MIND_CONTROL_CORE)
	if (!page || !core)
		to_chat(client, "<span class='warning'>Mind Control's page, [page ? MIND_CONTROL_CORE : MIND_CONTROL_PAGE], is missing.</span>")
		return
	chunks.Cut()
	page = replacetext(page, MIND_CONTROL_CORE_TAG, "<script>\n[core]\n</script>")
	page = replacetext(page, "__MUI_REF__", "\ref[src]")
	client << browse(page, "window=[MIND_CONTROL_WINDOW];size=1280x800;can_resize=1;can_minimize=1")
	onclose(client.mob, MIND_CONTROL_WINDOW, src)

/datum/mind_control/Topic(href, href_list)
	if (!client || usr?.client != client)
		return
	if (!check_rights(R_DEBUG))
		return
	if (href_list["close"])
		close_mind_uis(src)
		return
	var/text = href_list["p"]
	if (!istext(text))
		return
	if (href_list["cid"])
		text = ReceiveChunk(href_list["cid"], text2num(href_list["ci"]), text2num(href_list["cn"]), text)
		if (!text)
			return
	var/list/message
	try
		message = json_decode(text)
	catch (var/exception/decode_error)
		Toast("error", "The server couldn't read a message from Mind Control: [decode_error]")
		return
	if (!islist(message))
		return
	try
		Handle(message)
	catch (var/exception/handle_error)
		Toast("error", "The server failed to handle \"[message["type"]]\": [handle_error]")
	if (!isnull(message["seq"]))
		Send(list("type" = "ack", "seq" = message["seq"]))

// Stores a chunk of a long message. Returns the whole message once every chunk arrived.
/datum/mind_control/proc/ReceiveChunk(var/cid, var/index, var/count, var/part)
	if (!istext(cid) || !isnum(index) || !isnum(count) || count < 1 || count > MIND_CONTROL_MAX_CHUNKS || index < 1 || index > count)
		return null
	var/list/parts = chunks[cid]
	if (!parts)
		if (chunks.len >= 4)
			chunks.Cut() // forget messages the page gave up on
		parts = new /list(count)
		chunks[cid] = parts
	if (parts.len != count)
		return null
	parts[index] = part
	Send(list("type" = "chunk_ack", "cid" = cid, "ci" = index))
	for (var/received in parts)
		if (isnull(received))
			return null
	chunks -= cid
	return jointext(parts, "")

/datum/mind_control/proc/Send(var/list/message)
	if (client)
		client << output(list2params(list(json_encode(message))), "[MIND_CONTROL_WINDOW].browser:muiReceive")

/datum/mind_control/proc/Toast(var/level, var/text)
	Send(list("type" = "toast", "level" = level, "message" = text))

/datum/mind_control/proc/Handle(var/list/message)
	switch (message["type"])
		if ("ready")
			SendInit()
		if ("select")
			Select(message["id"])
		if ("ops")
			ApplyOps(message["id"], message["ops"])
		if ("create")
			Create(message["id"], message["copy_from"])
		if ("save")
			SaveSchema(message["id"])
		if ("revert")
			RevertSchema(message["id"])
		if ("reload_all")
			reload_mind_ui_schemas()
			log_admin("[key_name(usr)] reloaded the mind UI schemas from disk.")
			SendSchemas()
			if (get_mind_ui_schema(current_id))
				Select(current_id)
			else
				current_id = null
				UpdatePreview()
		if ("icon")
			SendIcon(message["icon"], message["state"])
		if ("icon_states")
			var/path = message["icon"]
			Send(list("type" = "icon_states", "icon" = path, "states" = mind_ui_schema_icon_states(mind_ui_schema_icon(path))))
		if ("preview")
			preview = message["on"] ? TRUE : FALSE
			UpdatePreview()
			SendStatus(current_id)

/datum/mind_control/proc/SendInit()
	var/list/view_size = GetViewSize()
	Send(list(
		"type" = "init",
		"view" = list("w" = view_size[1], "h" = view_size[2]),
		"schemas" = SchemaList(),
		"current" = current_id,
		"can_save" = TRUE,
		"preview" = preview,
		"icons" = mind_control_icon_paths(),
		"element_types" = mind_control_element_types(),
		"ui_types" = mind_control_ui_types(),
		"layers" = mind_ui_schema_layers,
		"groups" = mind_ui_schema_groups,
	))

/datum/mind_control/proc/GetViewSize()
	var/view = client?.view || world.view
	if (isnum(view))
		return list(view * 2 + 1, view * 2 + 1)
	var/list/sizes = splittext(view, "x")
	if (sizes.len == 2 && text2num(sizes[1]) && text2num(sizes[2]))
		return list(text2num(sizes[1]), text2num(sizes[2]))
	return list(15, 15)

/datum/mind_control/proc/SchemaList()
	var/list/result = list()
	var/list/schemas = get_mind_ui_schemas()
	for (var/id in schemas)
		var/datum/mind_ui_schema/S = schemas[id]
		result += list(list("id" = id, "file" = S.file, "dirty" = S.dirty, "users" = length(mind_ui_schema_users[id])))
	return result

/datum/mind_control/proc/SendSchemas()
	Send(list("type" = "schemas", "schemas" = SchemaList()))

// follow makes the page switch to that schema, when it wasn't the one it asked for
/datum/mind_control/proc/SendSchema(var/datum/mind_ui_schema/S, var/follow = FALSE)
	Send(list(
		"type" = "schema",
		"id" = S.id,
		"data" = S.data,
		"file" = S.file,
		"dirty" = S.dirty,
		"problems" = S.problems,
		"users" = length(mind_ui_schema_users[S.id]),
		"follow" = follow,
	))

/datum/mind_control/proc/SendStatus(var/id)
	var/datum/mind_ui_schema/S = get_mind_ui_schema(id)
	if (!S)
		return
	Send(list(
		"type" = "status",
		"id" = id,
		"dirty" = S.dirty,
		"problems" = S.problems,
		"users" = length(mind_ui_schema_users[id]),
		"preview" = preview,
	))

/datum/mind_control/proc/Select(var/id)
	var/datum/mind_ui_schema/S = get_mind_ui_schema(id)
	if (!S)
		Toast("error", "There is no mind UI schema \"[id]\".")
		return
	current_id = id
	UpdatePreview()
	SendSchema(S)

/datum/mind_control/proc/ApplyOps(var/id, var/list/ops)
	var/datum/mind_ui_schema/S = get_mind_ui_schema(id)
	if (!S || !islist(ops))
		return
	var/list/data = S.data
	for (var/list/op in ops)
		var/list/path = op["p"]
		if (!islist(path))
			continue
		if (!path.len)
			if (mind_ui_is_dict(op["v"]))
				data = op["v"]
			continue
		if (!mind_ui_schema_apply_op(data, path, op["v"]))
			Toast("warning", "Couldn't change [jointext(path, ".")], Mind Control is out of sync. Select the schema again.")
	S.SetData(data)
	SendStatus(id)

/datum/mind_control/proc/Create(var/id, var/copy_from)
	if (!mind_ui_schema_valid_id(id))
		Toast("error", "Schema ids are made of lowercase letters, digits and underscores.")
		return
	if (get_mind_ui_schema(id))
		Toast("error", "There already is a schema \"[id]\".")
		return
	var/list/data
	var/datum/mind_ui_schema/source = get_mind_ui_schema(copy_from)
	if (source)
		data = json_decode(json_encode(source.data))
	else
		data = list("version" = 1, "id" = id, "anchor_x" = "CENTER", "anchor_y" = "CENTER", "elements" = list(), "children" = list())
	var/datum/mind_ui_schema/S = new(id, data, null)
	S.dirty = TRUE
	var/list/schemas = get_mind_ui_schemas()
	schemas[id] = S
	log_admin("[key_name(usr)] created the mind UI schema \"[id]\"[source ? " from \"[source.id]\"" : ""].")
	SendSchemas()
	Select(id)

/datum/mind_control/proc/SaveSchema(var/id)
	var/datum/mind_ui_schema/S = get_mind_ui_schema(id)
	if (!S)
		return
	if (S.Save())
		log_admin("[key_name(usr)] saved the mind UI schema \"[id]\" to [S.file].")
		Toast("info", "Saved [S.file].")
	else
		Toast("error", "Couldn't write [S.file || "[MIND_UI_SCHEMA_DIR][id].json"].")
	SendStatus(id)
	SendSchemas()

/datum/mind_control/proc/RevertSchema(var/id)
	var/datum/mind_ui_schema/S = get_mind_ui_schema(id)
	if (!S)
		return
	if (!S.Revert())
		Toast("error", S.file ? "Couldn't read [S.file]." : "\"[id]\" was never saved.")
		return
	SendSchema(S)
	SendSchemas()

// Sends a PNG of the first frame of that icon state, facing south, and its size
/datum/mind_control/proc/SendIcon(var/path, var/state)
	if (!istext(state))
		state = ""
	var/list/reply = list("type" = "icon", "icon" = path, "state" = state, "src" = null, "w" = 32, "h" = 32, "missing" = TRUE)
	var/icon_file = mind_ui_schema_icon(path)
	if (icon_file)
		var/has_state = (state in mind_ui_schema_icon_states(icon_file))
		var/icon/frame = has_state ? icon(icon_file, state, SOUTH, 1) : icon(icon_file)
		reply["w"] = frame.Width()
		reply["h"] = frame.Height()
		if (has_state)
			var/file_name = "mui_[md5("[path]|[state]")].png"
			client << browse_rsc(frame, file_name)
			reply["src"] = file_name
			reply["missing"] = FALSE
	Send(reply)

// Closes the preview windows that don't show the current schema anymore, and opens the one that should be shown.
// Returns why it couldn't be opened, if it couldn't.
/datum/mind_control/proc/UpdatePreview()
	var/datum/mind/M = client?.mob?.mind
	var/list/windows = mind_ui_windows_by_host[src]
	if (windows)
		for (var/datum/mind_ui/window/W in windows.Copy())
			if (!preview || W.mind != M || W.schema_id != current_id)
				W.Close()
	if (!preview || !current_id)
		return null
	var/problem = null
	if (!M)
		problem = "The live preview needs a mob with a mind."
	else if (!M.OpenWindow(/datum/mind_ui/window/schema, src, current_id, client.mob))
		problem = "The preview window couldn't be opened."
	if (problem)
		Toast("warning", problem)
	return problem

/datum/mind_control/ui_state(var/mob/user)
	return mind_control_state

/datum/mind_control/mind_ui_data(var/mob/user, var/datum/mind_ui/window/ui)
	var/datum/mind_ui_schema/S = get_mind_ui_schema(ui?.schema_id)
	if (!S)
		return list()
	var/list/data = S.data["preview_data"]
	return mind_ui_is_dict(data) ? data : list()

// Preview windows don't do anything, they show what they would have done, and log it for live tools
/datum/mind_control/mind_ui_act(var/action, var/list/params, var/mob/user, var/datum/mind_ui/window/ui)
	Send(list("type" = "action", "action" = action, "params" = params))
	mind_control_action_seq++
	mind_control_actions += list(list(
		"seq" = mind_control_action_seq,
		"time" = world.time,
		"schema" = ui?.schema_id,
		"action" = action,
		"params" = params,
		"ckey" = user?.ckey,
	))
	if (mind_control_actions.len > MIND_CONTROL_MAX_ACTIONS)
		mind_control_actions.Cut(1, mind_control_actions.len - MIND_CONTROL_MAX_ACTIONS + 1)
	return FALSE

////////////////////////////////////////////////////////////////////
//																  //
//							   LIVE								  //
//																  //
////////////////////////////////////////////////////////////////////

/*
	Lets tools on the server's machine reload schemas into the running game after they changed the files, open their
	previews on a coder's screen and read what the previews' buttons did, through world/Topic():

		mind_control=<op>&token=<token>[&id=<schema id>][&ckey=<ckey>][&force=1][&since=<seq>]

	The token is written to MIND_CONTROL_LIVE_FILE when the server starts, with its port. Only 127.0.0.1 is answered,
	and only with the right token. Answers are JSON objects, with "ok" set, and "error" when it's not.

	* status: the schemas, the online clients with R_DEBUG and what they preview.
	* reload: reads id's file again, or every schema without id. Refused if Mind Control changed it and it wasn't saved,
	  unless force is set: in game edits would be lost.
	* preview: shows schema id on the screen of ckey, who needs R_DEBUG (default: the only such client online). Its
	  Mind Control page follows, if it is open.
	* close: closes ckey's previews.
	* actions: what the buttons of previews did, after the seq since.
*/

var/mind_control_live_token = null
var/list/mind_control_actions = list()		// list("seq", "time", "schema", "action", "params", "ckey"), oldest first
var/mind_control_action_seq = 0

// Writes the live file. Called when mind UIs are initialised.
/proc/mind_control_start_live()
	if (!world.port)
		return
	mind_control_live_token = md5("[world.realtime]-[world.timeofday]-[rand(1, 1e6)]-[rand(1, 1e6)]-[rand(1, 1e6)]-[world.port]")
	if (fexists(MIND_CONTROL_LIVE_FILE))
		fdel(MIND_CONTROL_LIVE_FILE)
	text2file(json_encode(list("port" = world.port, "token" = mind_control_live_token, "started" = time2text(world.realtime, "YYYY-MM-DD hh:mm:ss"))), MIND_CONTROL_LIVE_FILE)

// Answers a world/Topic() starting with mind_control=. Returns JSON.
/proc/mind_control_topic(var/T, var/addr)
	var/list/input = params2list(T)
	var/op = input["mind_control"]
	if (addr != "127.0.0.1" || !mind_control_live_token || input["token"] != mind_control_live_token)
		return json_encode(list("ok" = FALSE, "error" = "Denied: Mind Control only answers the server's machine, with the token in [MIND_CONTROL_LIVE_FILE]."))
	diary << "TOPIC: mind_control [op] id=[input["id"]] ckey=[input["ckey"]] force=[input["force"]]"
	var/list/result
	try
		switch (op)
			if ("status")
				result = mind_control_live_status()
			if ("reload")
				result = mind_control_live_reload(input["id"], text2num(input["force"]))
			if ("preview")
				result = mind_control_live_preview(input["id"], input["ckey"])
			if ("close")
				result = mind_control_live_close(input["ckey"])
			if ("actions")
				result = mind_control_live_actions(text2num(input["since"]))
			else
				result = list("ok" = FALSE, "error" = "Unknown op \"[op]\": status, reload, preview, close or actions.")
	catch (var/exception/e)
		result = list("ok" = FALSE, "error" = "[op] failed: [e]")
	return json_encode(result)

/proc/mind_control_live_status()
	var/list/schemas = list()
	var/list/all = get_mind_ui_schemas()
	for (var/id in all)
		var/datum/mind_ui_schema/S = all[id]
		var/errors = 0
		for (var/list/problem in S.problems)
			if (problem["level"] == "error")
				errors++
		schemas += list(list("id" = id, "file" = S.file, "dirty" = S.dirty, "users" = length(mind_ui_schema_users[id]), "errors" = errors))
	var/list/coders = list()
	for (var/client/C in clients)
		if (!C.holder || !(C.holder.rights & R_DEBUG))
			continue
		var/datum/mind_control/session = mind_controls[C.ckey]
		var/previewing = (session && !session.gcDestroyed && session.client == C && session.preview) ? session.current_id : null
		coders += list(list("ckey" = C.ckey, "mob" = "[C.mob]", "has_mind" = !!C.mob?.mind, "previewing" = previewing))
	return list("ok" = TRUE, "port" = world.port, "schemas" = schemas, "coders" = coders, "last_action" = mind_control_action_seq)

// Reads schema files again: id's, or all of them
/proc/mind_control_live_reload(var/id, var/force)
	var/list/schemas = get_mind_ui_schemas()
	if (!id)
		var/list/dirty = list()
		for (var/schema_id in schemas)
			var/datum/mind_ui_schema/S = schemas[schema_id]
			if (S.dirty && S.file)
				dirty += schema_id
		if (dirty.len && !force)
			return list("ok" = FALSE, "conflict" = dirty, "error" = "Changed in game and not saved: [jointext(dirty, ", ")]. Reload with force to lose those changes.")
		reload_mind_ui_schemas()
		mind_control_refresh_sessions(null)
		return mind_control_live_status()
	if (!mind_ui_schema_valid_id(id))
		return list("ok" = FALSE, "error" = "\"[id]\" isn't a schema id.")
	var/datum/mind_ui_schema/S = schemas[id]
	if (S?.dirty && !force)
		return list("ok" = FALSE, "conflict" = list(id), "error" = "\"[id]\" was changed in game and not saved. Reload with force to lose those changes.")
	var/path = S?.file || "[MIND_UI_SCHEMA_DIR][id].json"
	if (!fexists(path))
		return list("ok" = FALSE, "error" = "There is no [path].")
	var/list/loaded = mind_ui_schema_read_file(path)
	if (!loaded)
		return list("ok" = FALSE, "error" = "[path] isn't a JSON object, the server log says why.")
	if (S)
		S.file = path
		S.dirty = FALSE
		S.SetData(loaded, FALSE)
	else
		S = new(id, loaded, path)
		schemas[id] = S
		rebuild_mind_uis_using(id)
	log_admin("Mind Control: a tool on the server's machine reloaded the mind UI schema \"[id]\" from [path].")
	mind_control_refresh_sessions(id)
	return list("ok" = TRUE, "id" = id, "file" = path, "users" = length(mind_ui_schema_users[id]), "problems" = S.problems)

/proc/mind_control_live_preview(var/id, var/ckey)
	var/datum/mind_ui_schema/S = get_mind_ui_schema(id)
	if (!S)
		return list("ok" = FALSE, "error" = "There is no schema \"[id]\": reload it first if its file is new.")
	var/client/C = mind_control_live_client(ckey)
	if (!istype(C))
		return list("ok" = FALSE, "error" = C)
	var/datum/mind_control/session = mind_controls[C.ckey]
	if (!session || session.gcDestroyed)
		session = new
		mind_controls[C.ckey] = session
	session.client = C
	session.preview = TRUE
	session.current_id = id
	var/problem = session.UpdatePreview()
	session.SendSchema(S, TRUE)
	session.SendStatus(id)
	if (problem)
		return list("ok" = FALSE, "error" = problem)
	return list("ok" = TRUE, "id" = id, "ckey" = C.ckey, "problems" = S.problems)

/proc/mind_control_live_close(var/ckey)
	var/client/C = mind_control_live_client(ckey)
	if (!istype(C))
		return list("ok" = FALSE, "error" = C)
	var/datum/mind_control/session = mind_controls[C.ckey]
	if (session && !session.gcDestroyed)
		session.preview = FALSE
		session.UpdatePreview()
		session.SendStatus(session.current_id)
	return list("ok" = TRUE, "ckey" = C.ckey)

/proc/mind_control_live_actions(var/since)
	var/list/result = list()
	for (var/list/entry in mind_control_actions)
		if (!isnum(since) || entry["seq"] > since)
			result += list(entry)
	return list("ok" = TRUE, "actions" = result, "last_action" = mind_control_action_seq)

// The client with R_DEBUG to preview on: ckey's, or the only one online. Returns an error message if there's none.
/proc/mind_control_live_client(var/ckey)
	if (ckey)
		var/client/C = directory[ckey(ckey)]
		if (!C)
			return "[ckey] isn't connected."
		if (!C.holder || !(C.holder.rights & R_DEBUG))
			return "[ckey] doesn't have +DEBUG."
		return C
	var/list/coders = list()
	for (var/client/C in clients)
		if (C.holder && (C.holder.rights & R_DEBUG))
			coders += C
	if (coders.len == 1)
		return coders[1]
	if (!coders.len)
		return "Nobody with +DEBUG is connected: join the server as a coder or admin."
	var/list/ckeys = list()
	for (var/client/C in coders)
		ckeys += C.ckey
	return "Several clients have +DEBUG, choose one with ckey: [jointext(ckeys, ", ")]."

// Tells the open Mind Control pages that schemas changed on disk: id, or every one
/proc/mind_control_refresh_sessions(var/id)
	for (var/ckey in mind_controls)
		var/datum/mind_control/session = mind_controls[ckey]
		if (!session?.client || session.gcDestroyed)
			continue
		session.SendSchemas()
		if (!session.current_id || (id && session.current_id != id))
			continue
		var/datum/mind_ui_schema/S = get_mind_ui_schema(session.current_id)
		if (S)
			session.SendSchema(S)
		session.UpdatePreview()

////////////////////////////////////////////////////////////////////

// Sets the value at path in data. path is a list of keys and 0-based indexes. A null value removes the key.
// Returns FALSE if the path doesn't lead anywhere.
/proc/mind_ui_schema_apply_op(var/list/data, var/list/path, var/value)
	var/list/container = data
	for (var/i = 1 to path.len - 1)
		var/next = mind_ui_schema_step(container, path[i])
		if (!islist(next))
			return FALSE
		container = next
	var/last = path[path.len]
	if (isnum(last))
		if (mind_ui_is_dict(container) && container.len)
			return FALSE
		if (last < 0 || last > container.len || last != round(last))
			return FALSE
		if (last == container.len)
			container += list(value)
		else
			container[last + 1] = value
		return TRUE
	if (!istext(last) || (container.len && !mind_ui_is_dict(container)))
		return FALSE
	if (isnull(value))
		container -= last
	else
		container[last] = value
	return TRUE

/proc/mind_ui_schema_step(var/list/container, var/key)
	if (isnum(key))
		if (mind_ui_is_dict(container) || key < 0 || key >= container.len || key != round(key))
			return null
		return container[key + 1]
	if (istext(key) && mind_ui_is_dict(container))
		return container[key]
	return null

// Icons Mind Control suggests: every file under icons/ui/, and the icons of every element type
/proc/mind_control_icon_paths()
	var/list/paths = list()
	var/list/folders = list("icons/ui/")
	while (folders.len && paths.len < 1000)
		var/folder = folders[folders.len]
		folders.len--
		for (var/entry in flist(folder))
			if (copytext(entry, -1) == "/")
				folders += "[folder][entry]"
			else if (mind_ui_schema_valid_icon_path("[folder][entry]"))
				paths |= "[folder][entry]"
	for (var/element_type in subtypesof(/obj/abstract/mind_ui_element))
		var/obj/abstract/mind_ui_element/E = element_type
		var/icon_path = initial(E.icon) ? "[initial(E.icon)]" : null
		if (mind_ui_schema_valid_icon_path(icon_path))
			paths |= icon_path
	return sortList(paths)

/proc/mind_control_element_types()
	var/list/result = list()
	for (var/element_type in subtypesof(/obj/abstract/mind_ui_element))
		if (ispath(element_type, /obj/abstract/mind_ui_element/hoverable/movable/schema))
			continue
		var/obj/abstract/mind_ui_element/E = element_type
		result += list(list(
			"path" = "[element_type]",
			"icon" = initial(E.icon) ? "[initial(E.icon)]" : null,
			"state" = initial(E.icon_state),
			"x" = initial(E.offset_x),
			"y" = initial(E.offset_y),
			"layer" = initial(E.layer),
		))
	return result

/proc/mind_control_ui_types()
	var/list/result = list()
	for (var/ui_type in subtypesof(/datum/mind_ui))
		if (!mind_ui_schema_valid_child_type(ui_type) || ispath(ui_type, /datum/mind_ui/schema_node))
			continue
		result += "[ui_type]"
	return result

#undef MIND_CONTROL_PAGE
#undef MIND_CONTROL_CORE
#undef MIND_CONTROL_CORE_TAG
#undef MIND_CONTROL_WINDOW
#undef MIND_CONTROL_MAX_CHUNKS
#undef MIND_CONTROL_LIVE_FILE
#undef MIND_CONTROL_MAX_ACTIONS

#endif // MIND_CONTROL_ENABLED
