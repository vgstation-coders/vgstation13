/// Whether the client starts in hotkey mode, and which default keys it gets.
/datum/preference_setting/toggle/hotkeys
	name = "Hotkey mode"
	sql_name = "hotkeys"
	sql_table = "client"
	enabled = TRUE

	default_setting = TRUE

/datum/preference_setting/toggle/hotkeys/choose_setting(var/mob/user)
	setting = !setting
	parent.client?.set_hotkey_mode(setting)

/*
 * Keybindings: list(keybinding name = list(keys)).
 *
 * The setting is the JSON text saved in the database; the parsed bindings are kept in `bindings`.
 * Binds missing from the save are filled in with their default keys when first read, skipping keys
 * already taken, so a new keybinding never steals a key a player rebound.
 */
/datum/preference_setting/keybindings
	name = "Keybindings"
	sql_name = "key_bindings"
	sql_table = "client"
	enabled = TRUE

	default_setting = ""
	/// The parsed setting with every keybinding present, or null until get_bindings() builds it.
	var/list/bindings
	/// list(key = list(keybinding names)), rebuilt whenever the bindings change.
	var/list/binds_by_key
	/// Names of keybindings new to this save whose default keys were all taken, so they were left unbound.
	var/list/conflicts = list()

/datum/preference_setting/keybindings/load_sql(var/sql_value)
	return istext(sql_value) ? sql_value : ""

/datum/preference_setting/keybindings/save_sql()
	get_bindings()
	return setting

/// Keeps the saved binds that still exist, with keys that look like keys.
/datum/preference_setting/keybindings/sanitize_setting(var/new_setting)
	bindings = null
	binds_by_key = null
	if(!istext(new_setting) || !length(new_setting))
		return ""
	var/list/saved
	try
		saved = json_decode(new_setting)
	catch
		return ""
	if(!islist(saved))
		return ""
	var/list/all = get_keybindings_by_name()
	var/list/clean = list()
	for(var/name in saved)
		if(!istext(name)) // A JSON array, or some other shape no save has
			continue
		var/datum/keybinding/kb = all[name]
		if(!kb || !kb.can_edit || !islist(saved[name]))
			continue
		clean[name] = sanitize_keys(saved[name])
	return json_encode(clean)

/datum/preference_setting/keybindings/proc/sanitize_keys(list/keys)
	. = list()
	for(var/key in keys)
		if(!istext(key) || !length(key) || length(key) > MAX_KEYPRESS_COMMANDLENGTH * 2)
			continue
		. |= key
		if(length(.) >= MAX_KEYS_PER_KEYBIND)
			break

/datum/preference_setting/keybindings/proc/hotkey_mode()
	var/datum/preference_setting/hotkeys = parent.preference_settings_client[/datum/preference_setting/toggle/hotkeys]
	return hotkeys?.setting

/// list(keybinding name = list(keys)), with every keybinding present.
/datum/preference_setting/keybindings/proc/get_bindings()
	if(bindings)
		return bindings
	var/list/all = get_keybindings_by_name()
	var/list/defaults = default_key_bindings(hotkey_mode())
	var/had_save = length(setting)
	var/list/saved = had_save ? json_decode(setting) : list() // Already sanitized
	var/list/missing = list()
	for(var/name in all)
		var/datum/keybinding/kb = all[name]
		if(!kb.can_edit)
			saved[name] = defaults[name]
		else if(!(name in saved))
			missing += name
	var/list/used = key_bindings_by_key(saved)
	var/list/unbound = list()
	for(var/name in missing)
		saved[name] = list()
		for(var/key in defaults[name])
			if(!used[key])
				saved[name] += key
		if(length(defaults[name]) && !length(saved[name]))
			unbound += name
	set_bindings(saved)
	// A new player has nothing to conflict with; only a save made before these binds existed does.
	if(had_save && length(unbound))
		conflicts |= unbound
		parent.announce_keybinding_conflicts()
	return bindings

/datum/preference_setting/keybindings/proc/set_bindings(list/new_bindings)
	bindings = new_bindings
	binds_by_key = null
	setting = json_encode(bindings)
	parent.client?.update_movement_keys()

/datum/preference_setting/keybindings/proc/get_binds_by_key()
	if(!binds_by_key)
		binds_by_key = key_bindings_by_key(get_bindings())
	return binds_by_key

/// Names of the binds a key press fires. full_key has the held modifiers ("CtrlEscape"), key does not ("Escape").
/// Binds that ignore modifiers also fire for the bare key, so a stuck Ctrl or Alt can't block them.
/datum/preference_setting/keybindings/proc/get_binds_for(full_key, key)
	var/list/by_key = get_binds_by_key()
	var/list/binds = by_key[full_key]
	if(full_key == key || !by_key[key])
		return binds
	binds = binds ? binds.Copy() : list()
	var/list/all = get_keybindings_by_name()
	for(var/kb_name in by_key[key])
		var/datum/keybinding/kb = all[kb_name]
		if(kb.ignores_modifiers)
			binds |= kb_name
	return binds

/datum/preference_setting/keybindings/proc/set_keys(kb_name, list/keys)
	var/list/new_bindings = get_bindings().Copy()
	new_bindings[kb_name] = sanitize_keys(keys)
	if(length(new_bindings[kb_name]))
		conflicts -= kb_name
	set_bindings(new_bindings)

/datum/preference_setting/keybindings/proc/reset_to_defaults()
	conflicts.Cut()
	set_bindings(default_key_bindings(hotkey_mode()))

/datum/preferences/proc/get_keybindings() as /datum/preference_setting/keybindings
	return preference_settings_client[/datum/preference_setting/keybindings]

// -- Preferences menu --

/datum/preference_setting/keybindings/process_link(var/task, var/mob/user, var/list/href_list)
	var/datum/keybinding/kb = get_keybindings_by_name()[href_list["keybinding"]]
	switch(task)
		if("capture")
			if(kb?.can_edit)
				open_capture_window(user, kb, href_list["old_key"])
			return TRUE
		if("set")
			user << browse(null, "window=keybind_capture")
			if(kb?.can_edit)
				rebind(kb, href_list)
			parent.ShowChoices(user)
			return TRUE
		if("cancel")
			user << browse(null, "window=keybind_capture")
			return TRUE
		if("reset")
			if(alert(user, "Reset every keybinding to the [hotkey_mode() ? "hotkey" : "classic"] mode defaults?", "Reset keybindings", "Yes", "No") == "Yes")
				reset_to_defaults()
			parent.ShowChoices(user)
			return TRUE
	return FALSE

/// Applies a key captured by the capture window: replaces old_key, or adds the key if there was none.
/datum/preference_setting/keybindings/proc/rebind(datum/keybinding/kb, list/href_list)
	var/list/keys = get_bindings()[kb.name]
	keys = keys ? keys.Copy() : list()
	var/old_key = href_list["old_key"]
	var/index = old_key ? keys.Find(old_key) : 0
	if(text2num(href_list["clear"]))
		if(index)
			keys.Cut(index, index + 1)
		set_keys(kb.name, keys)
		return
	var/new_key = href_list["key"]
	if(!istext(new_key) || !length(new_key) || length(new_key) > MAX_KEYPRESS_COMMANDLENGTH)
		return
	var/alt_mod = text2num(href_list["alt"]) ? "Alt" : ""
	var/ctrl_mod = text2num(href_list["ctrl"]) ? "Ctrl" : ""
	var/shift_mod = text2num(href_list["shift"]) ? "Shift" : ""
	// Same order keyDown builds them in. A lone modifier is named by the modifiers held with it.
	var/full_key
	switch(new_key)
		if("Alt")
			full_key = "Alt[ctrl_mod][shift_mod]"
		if("Ctrl")
			full_key = "[alt_mod]Ctrl[shift_mod]"
		if("Shift")
			full_key = "[alt_mod][ctrl_mod]Shift"
		else
			full_key = "[alt_mod][ctrl_mod][shift_mod][new_key]"
	if(index)
		keys[index] = full_key
	else if(length(keys) < MAX_KEYS_PER_KEYBIND)
		keys += full_key
	set_keys(kb.name, keys)

/datum/preference_setting/keybindings/proc/open_capture_window(mob/user, datum/keybinding/kb, old_key)
	var/old_key_param = old_key ? ";old_key=[url_encode(old_key)]" : ""
	var/base_url = "byond://?_src_=prefs;preference=[sql_name];task=set;keybinding=[url_encode(kb.name)][old_key_param]"
	var/dat = {"
	<div id='focus' style='outline: 0; text-align: center;' tabindex='0'>
		<b>[kb.full_name]</b><br>
		[kb.description]<br><br>
		Press the key to bind[old_key ? " in place of <b>[html_encode(old_key)]</b>" : ""].<br>
		[old_key ? "<a href='[base_url];clear=1'>Unbind</a> " : ""]<a href='byond://?_src_=prefs;preference=[sql_name];task=cancel'>Cancel</a>
	</div>
	<script>
	var done = false;
	var codes = {
		ArrowUp: "North", ArrowDown: "South", ArrowLeft: "West", ArrowRight: "East",
		Home: "Northwest", PageUp: "Northeast", End: "Southwest", PageDown: "Southeast", Clear: "Center",
		Insert: "Insert", Delete: "Delete", Space: "Space", Enter: "Return", NumpadEnter: "Return",
		Backspace: "Back", Tab: "Tab", Pause: "Pause", Escape: "Escape",
		Backquote: "`", Minus: "-", Equal: "=", BracketLeft: "\[", BracketRight: "]", Backslash: "\\\\",
		Semicolon: ";", Quote: "'", Comma: ",", Period: ".", Slash: "/",
		NumpadMultiply: "Multiply", NumpadAdd: "Add", NumpadSubtract: "Subtract", NumpadDecimal: "Decimal", NumpadDivide: "Divide",
		ShiftLeft: "Shift", ShiftRight: "Shift", ControlLeft: "Ctrl", ControlRight: "Ctrl", AltLeft: "Alt", AltRight: "Alt"
	};
	var keys = {
		ArrowUp: "North", ArrowDown: "South", ArrowLeft: "West", ArrowRight: "East",
		Home: "Northwest", PageUp: "Northeast", End: "Southwest", PageDown: "Southeast", Clear: "Center",
		Insert: "Insert", Delete: "Delete"
	};
	// Names the key the way BYOND's macros do.
	function byondKey(e) {
		var code = e.code;
		if (/^Key\[A-Z]$/.test(code)) return code.substr(3);
		if (/^Digit\[0-9]$/.test(code)) return code.substr(5);
		if (/^F\[0-9]+$/.test(code)) return code;
		// Without num lock, the numpad sends arrows and the like.
		if (/^Numpad\[0-9]$/.test(code)) return /^\[0-9]$/.test(e.key) ? code : keys\[e.key];
		return codes\[code];
	}
	document.onkeydown = function(e) {
		e.preventDefault();
		return false;
	};
	document.onkeyup = function(e) {
		e.preventDefault();
		if (done) return false;
		var key = byondKey(e);
		if (!key) return false;
		var url = "[base_url];key=" + encodeURIComponent(key) + ";alt=" + (e.altKey ? 1 : 0) + ";ctrl=" + (e.ctrlKey ? 1 : 0) + ";shift=" + (e.shiftKey ? 1 : 0);
		done = true;
		window.location = url;
		return false;
	};
	document.getElementById("focus").focus();
	</script>
	"}
	var/datum/browser/popup = new(user, "keybind_capture", "Rebind key", 350, 230)
	popup.set_content(dat)
	popup.open(use_onclose = FALSE)

/datum/preferences/proc/setup_keybindings(var/dat, var/mob/user)
	var/datum/preference_setting/keybindings/kb_pref = get_keybindings()
	var/list/bindings = kb_pref.get_bindings()
	var/list/binds_by_key = kb_pref.get_binds_by_key()
	var/list/all = get_keybindings_by_name()
	var/hotkey_mode = get_pref(/datum/preference_setting/toggle/hotkeys)

	dat += {"
	<h1>Keybindings</h1>
		<b>Start in:</b>
		<a href='?_src_=prefs;preference=hotkeys;task=input'><b>[hotkey_mode ? "Hotkey mode" : "Classic mode"]</b></a>
		- <a href='?_src_=prefs;preference=[kb_pref.sql_name];task=reset'>Reset to [hotkey_mode ? "hotkey" : "classic"] defaults</a><br>
		<i>Tab switches between hotkey mode, where keys go to the game, and classic mode, where letters and numbers go to the chat bar.
		Click a key to change it, or + to add one. Keys marked <span style='color: #e04040;'>red</span> are bound to more than one action.</i>
	"}

	var/list/categories = list(
		CATEGORY_MOVEMENT = "Movement",
		CATEGORY_MOB = "Actions",
		CATEGORY_TARGETING = "Targeting",
		CATEGORY_CARBON = "Storage",
		CATEGORY_COMMUNICATION = "Communication",
		CATEGORY_CLIENT = "Client",
		CATEGORY_ADMIN = "Admin",
		CATEGORY_MISC = "Miscellaneous",
	)
	for(var/category in categories)
		if(category == CATEGORY_ADMIN && !user.client.holder)
			continue
		var/rows = ""
		for(var/kb_name in all)
			var/datum/keybinding/kb = all[kb_name]
			if(kb.category != category)
				continue
			var/list/keys = bindings[kb_name]
			var/links = ""
			for(var/key in keys)
				var/style = length(binds_by_key[key]) > 1 ? " style='color: #e04040;'" : ""
				if(kb.can_edit)
					links += "<a href='?_src_=prefs;preference=[kb_pref.sql_name];task=capture;keybinding=[url_encode(kb_name)];old_key=[url_encode(key)]'[style]>[html_encode(key)]</a> "
				else
					links += "<b>[html_encode(key)]</b> "
			if(kb.can_edit && length(keys) < MAX_KEYS_PER_KEYBIND)
				links += "<a href='?_src_=prefs;preference=[kb_pref.sql_name];task=capture;keybinding=[url_encode(kb_name)]'>+</a>"
			var/desc = kb.description ? " title='[html_encode(kb.description)]'" : ""
			rows += "<tr><td[desc]>[kb.full_name]</td><td>[links]</td></tr>"
		if(rows)
			dat += "<h2>[categories[category]]</h2><table style='width: 100%;'>[rows]</table>"

	return dat
