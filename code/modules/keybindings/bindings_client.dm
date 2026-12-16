/client
	/// list(key = world.time it was pressed) of every key held down, modifiers included.
	var/tmp/list/keys_held = list()
	/// list(key = full key) for keys pressed with modifiers, such as list("W" = "CtrlW"), so their release can be matched.
	var/tmp/list/key_combos_held = list()
	/// list(key = direction) built from the movement keybindings.
	var/tmp/list/movement_keys = list()
	/// While TRUE, movement keys turn the mob instead of moving it.
	var/tmp/movement_locked = FALSE
	var/tmp/client_keysend_amount = 0
	var/tmp/next_keysend_reset = 0
	var/tmp/next_keysend_trip_reset = 0
	var/tmp/keysend_tripped = FALSE
	/// Hotkey mode sends keys to the game; classic mode sends unmodified printable keys to the chat bar.
	/// Kept here rather than in the skin, so nothing on the client side can switch it behind our back.
	var/tmp/hotkey_mode = FALSE

// Sent by the "Any" macro in interface/skin.dmf for every key pressed.
/client/verb/keyDown(_key as text)
	set name = "KeyDown"
	set hidden = TRUE
	set instant = TRUE

	client_keysend_amount++
	if(keysend_tripped && next_keysend_trip_reset <= world.time)
		keysend_tripped = FALSE
	if(next_keysend_reset <= world.time)
		client_keysend_amount = 0
		next_keysend_reset = world.time + 1 SECONDS
	// One spike may be lag delivering a backlog of keys at once, so kick only if the next second floods too.
	if(client_keysend_amount >= MAX_KEYPRESS_AUTOKICK)
		if(!keysend_tripped)
			keysend_tripped = TRUE
			next_keysend_trip_reset = world.time + 2 SECONDS
		else
			to_chat(src, "<span class='danger'>Flooding keysends! This could have been caused by lag, or by a plugged-in game controller. You have been disconnected from the server automatically.</span>")
			log_admin("Client [ckey] was autokicked for flooding keysends; likely abuse but potentially a lag spike.")
			message_admins("Client [ckey] was autokicked for flooding keysends; likely abuse but potentially a lag spike.")
			del(src)
			return

	if(!istext(_key) || length(_key) > MAX_KEYPRESS_COMMANDLENGTH)
		return

	// Classic mode: typing belongs to the chat bar, so give it focus for the keys that follow.
	// This key is dropped rather than written into the bar, which would replace what is already there.
	if(!hotkey_mode && length(_key) == 1 && !keys_held["Ctrl"] && !keys_held["Alt"])
		winset(src, "input", "focus=true")
		return

	if(length(keys_held) >= HELD_KEY_BUFFER_LENGTH && !keys_held[_key])
		keyUp(keys_held[1]) // Too many keys held; let go of the oldest.

	keys_held[_key] = world.time

	var/movement = movement_keys[_key]
	if(movement)
		if(movement_locked)
			mob?.directionface(movement)
		else
			move_key(movement, TRUE)

	var/alt_mod = keys_held["Alt"] ? "Alt" : ""
	var/ctrl_mod = keys_held["Ctrl"] ? "Ctrl" : ""
	var/shift_mod = keys_held["Shift"] ? "Shift" : ""
	var/full_key
	switch(_key)
		if("Alt", "Ctrl", "Shift")
			full_key = "[alt_mod][ctrl_mod][shift_mod]"
		else
			full_key = "[alt_mod][ctrl_mod][shift_mod][_key]"
			if(full_key != _key)
				key_combos_held[_key] = full_key

	if(!prefs || !mob)
		return
	var/datum/preference_setting/keybindings/kb_pref = prefs.get_keybindings()
	var/list/binds = kb_pref.get_binds_for(full_key, _key)
	if(!length(binds))
		return
	var/list/all = get_keybindings_by_name()
	var/fired = 0
	for(var/kb_name in binds)
		var/datum/keybinding/kb = all[kb_name]
		if(!kb.can_use(src))
			continue
		fired++
		if(kb.down(src) || fired >= MAX_COMMANDS_PER_KEY)
			break

// Sent by the "Any+UP" macro for every key released.
/client/verb/keyUp(_key as text)
	set name = "KeyUp"
	set hidden = TRUE
	set instant = TRUE

	if(!keys_held[_key])
		return
	keys_held -= _key

	var/movement = movement_keys[_key]
	if(movement && !movement_key_held(movement))
		move_key(movement, FALSE)

	if(!prefs || !mob)
		return
	// Released modifiers are matched without the other modifiers, since the binds need to know whatever was held.
	var/list/released = list(_key)
	if(key_combos_held[_key])
		released += key_combos_held[_key]
		key_combos_held -= _key
	var/datum/preference_setting/keybindings/kb_pref = prefs.get_keybindings()
	var/list/binds_by_key = kb_pref.get_binds_by_key()
	var/list/all = get_keybindings_by_name()
	for(var/key in released)
		for(var/kb_name in binds_by_key[key])
			var/datum/keybinding/kb = all[kb_name]
			if(kb.can_use(src) && kb.up(src))
				break

/client/verb/reset_held_keys_verb()
	set name = "Reset-Held-Keys"
	set hidden = TRUE
	reset_held_keys()

/// Whether a held key other than the one just released still moves in this direction.
/client/proc/movement_key_held(direction)
	for(var/key in keys_held)
		if(movement_keys[key] == direction)
			return TRUE
	return FALSE

/// Releases every held key, in case lag or a lost window focus left one stuck down.
/client/proc/reset_held_keys()
	for(var/key in keys_held.Copy())
		keyUp(key)
	keys_held.Cut()
	key_combos_held.Cut()
	movement_locked = FALSE
	move_dir = 0
	keypresses = 0
	true_dir = 0

/// Rebuilds movement_keys from the movement keybindings.
/client/proc/update_movement_keys()
	if(!prefs)
		return
	var/datum/preference_setting/keybindings/kb_pref = prefs.get_keybindings()
	var/list/bindings = kb_pref.get_bindings()
	var/list/all = get_keybindings_by_name()
	movement_keys = list()
	for(var/kb_name in bindings)
		var/datum/keybinding/movement/kb = all[kb_name]
		if(!istype(kb))
			continue
		for(var/key in bindings[kb_name])
			movement_keys[key] = kb.move_dir

/// Called at login: resets input state and picks the starting mode.
/// The macro set in interface/skin.dmf sends every key to keyDown and keyUp through its "Any" macros.
/client/proc/set_macros()
	set waitfor = FALSE
	reset_held_keys()
	update_movement_keys()
	set_hotkey_mode(prefs?.get_pref(/datum/preference_setting/toggle/hotkeys))

/// Switches between hotkey and classic mode, and gives focus to the map or the chat bar to match.
/client/proc/set_hotkey_mode(enabled)
	hotkey_mode = !!enabled
	if(hotkey_mode)
		winset(src, null, "hotkey_toggle.is-checked=true;mapwindow.map.focus=true")
	else
		winset(src, null, "hotkey_toggle.is-checked=false;input.focus=true")

// Sent by the Tab macro and the Hotkey Toggle button.
/client/verb/toggle_hotkey_mode()
	set name = "Toggle-Hotkey-Mode"
	set hidden = TRUE
	set instant = TRUE
	set_hotkey_mode(!hotkey_mode)
