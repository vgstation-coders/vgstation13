/*
 * Keybindings, ported from /tg/station.
 *
 * Every key a client presses or releases reaches /client/verb/keyDown or /client/verb/keyUp
 * through the "Any" macros, and is looked up in the client's preferences to find the
 * keybindings it fires. Players rebind them in the Keybindings tab of the preferences menu.
 *
 * To add one, make a subtype with a unique name and override down() (and up() if it needs it).
 * Return TRUE from down() to stop lower-weight binds on the same key from firing.
 */
/datum/keybinding
	/// Default keys in hotkey mode. Modifiers prefix the key, in the order Alt, Ctrl, Shift: "CtrlShiftW".
	var/list/hotkey_keys
	/// Default keys in classic mode. Copied from hotkey_keys when left null.
	var/list/classic_keys
	/// Unique id, also the key it is saved under. Abstract types leave it null.
	var/name
	/// What the preferences menu shows.
	var/full_name
	var/description = ""
	var/category = CATEGORY_MISC
	var/weight = WEIGHT_LOWEST
	/// FALSE for keys BYOND handles on the client, which we list but cannot rebind.
	var/can_edit = TRUE
	/// When TRUE, the bind also fires while Alt, Ctrl or Shift is held, for binds that must work even if one is stuck.
	var/ignores_modifiers = FALSE

/datum/keybinding/New()
	if(length(hotkey_keys) && !length(classic_keys))
		classic_keys = hotkey_keys.Copy()

/// Called when one of this bind's keys is pressed. Return TRUE to stop other binds on the key.
/datum/keybinding/proc/down(client/user)
	return FALSE

/// Called when one of this bind's keys is released.
/datum/keybinding/proc/up(client/user)
	return FALSE

/datum/keybinding/proc/can_use(client/user)
	return TRUE

/// Default keys for one mode, without the UNBOUND_KEY placeholder.
/datum/keybinding/proc/default_keys(hotkey_mode)
	. = list()
	for(var/key in (hotkey_mode ? hotkey_keys : classic_keys))
		if(key != UNBOUND_KEY)
			. += key

/// A bind that runs a command on the client as if it were typed, so verb permissions stay with BYOND.
/datum/keybinding/proc/run_command(client/user, command)
	winset(user, null, list2params(list("command" = command)))

var/list/keybindings_by_name

/// All keybindings, by name, sorted by weight.
/proc/get_keybindings_by_name()
	if(keybindings_by_name)
		return keybindings_by_name
	var/list/instances = list()
	for(var/path in subtypesof(/datum/keybinding))
		var/datum/keybinding/kb = path
		if(!initial(kb.name))
			continue
		instances += new path
	instances = sortTim(instances, /proc/cmp_keybinding_weight)
	keybindings_by_name = list()
	for(var/datum/keybinding/kb in instances)
		if(keybindings_by_name[kb.name])
			stack_trace("Duplicate keybinding name [kb.name] on [kb.type]")
			continue
		keybindings_by_name[kb.name] = kb
	return keybindings_by_name

/proc/cmp_keybinding_weight(datum/keybinding/a, datum/keybinding/b)
	return a.weight - b.weight

/// Default bindings for a mode: list(keybinding name = list(keys)).
/proc/default_key_bindings(hotkey_mode)
	. = list()
	var/list/all = get_keybindings_by_name()
	for(var/name in all)
		var/datum/keybinding/kb = all[name]
		.[name] = kb.default_keys(hotkey_mode)

/// Turns list(bind = list(keys)) into list(key = list(binds)), keeping bind weight order.
/proc/key_bindings_by_key(list/key_bindings)
	. = list()
	var/list/all = get_keybindings_by_name()
	for(var/name in all)
		for(var/key in key_bindings[name])
			if(!.[key])
				.[key] = list()
			.[key] += name
