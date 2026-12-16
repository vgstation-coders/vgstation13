/datum/unit_test/keybindings
	abstract_type = /datum/unit_test/keybindings

// Two default binds on one key would both fire when it is pressed, so each mode's defaults must use a key once.
/datum/unit_test/keybindings/no_default_conflicts/start()
	var/list/all = get_keybindings_by_name()
	TEST_ASSERT(length(all), "No keybindings were registered")
	for(var/datum/keybinding/kb as anything in subtypesof(/datum/keybinding))
		if(initial(kb.name) && !all[initial(kb.name)])
			TEST_FAIL("[kb] is not registered under its name [initial(kb.name)]")
	for(var/hotkey_mode in list(TRUE, FALSE))
		var/list/by_key = key_bindings_by_key(default_key_bindings(hotkey_mode))
		for(var/key in by_key)
			if(length(by_key[key]) > 1)
				TEST_FAIL("[hotkey_mode ? "Hotkey" : "Classic"] mode binds [key] to [jointext(by_key[key], ", ")]")
	for(var/name in all)
		var/datum/keybinding/kb = all[name]
		if(!kb.full_name)
			TEST_FAIL("[kb.type] has no full_name")
		if(length(kb.default_keys(TRUE)) > MAX_KEYS_PER_KEYBIND || length(kb.default_keys(FALSE)) > MAX_KEYS_PER_KEYBIND)
			TEST_FAIL("[kb.type] has more default keys than MAX_KEYS_PER_KEYBIND")

// A save from before a keybinding existed gets that bind's default keys, unless the player already took them.
/datum/unit_test/keybindings/saved_bindings/start()
	var/datum/preferences/prefs = allocate(/datum/preferences)
	prefs.init_datums()
	var/datum/preference_setting/keybindings/kb_pref = prefs.get_keybindings()

	var/saved = json_encode(list("drop_item" = list("Q", "CtrlQ", "Northwest"), "swap_hands" = list("R"), "no_such_bind" = list("P")))
	kb_pref.setting = kb_pref.sanitize_setting(kb_pref.load_sql(saved))
	var/list/bindings = kb_pref.get_bindings()

	TEST_ASSERT_NULL(bindings["no_such_bind"], "A bind that no longer exists was kept")
	TEST_ASSERT_EQUAL(json_encode(bindings["swap_hands"]), json_encode(list("R")), "A saved bind lost its keys")
	// Toggle Throw Mode was missing from the save: R is taken by Swap Hands, so it only gets its other defaults.
	TEST_ASSERT(!("R" in bindings["toggle_throw_mode"]), "A missing bind took a key the player had rebound")
	TEST_ASSERT("Southwest" in bindings["toggle_throw_mode"], "A missing bind did not get its free default keys")
	TEST_ASSERT_EQUAL(json_encode(kb_pref.get_binds_by_key()["R"]), json_encode(list("swap_hands")), "R is bound to something else")

	// What is saved loads back the same.
	var/list/reloaded = json_decode(kb_pref.save_sql())
	TEST_ASSERT_EQUAL(json_encode(reloaded["drop_item"]), json_encode(list("Q", "CtrlQ", "Northwest")), "Saved keys did not round-trip")

// A save that is not the JSON object we write loads as defaults instead of runtiming.
/datum/unit_test/keybindings/malformed_save/start()
	var/datum/preferences/prefs = allocate(/datum/preferences)
	prefs.init_datums()
	var/datum/preference_setting/keybindings/kb_pref = prefs.get_keybindings()
	var/list/defaults = default_key_bindings(kb_pref.hotkey_mode())

	for(var/saved in list("not json", "\[1, \"drop_item\", \[\"Q\"]]", "\"drop_item\"", "42", "{\"drop_item\": 5}", "{\"drop_item\": \[1, null, \"\"]}"))
		kb_pref.setting = kb_pref.sanitize_setting(kb_pref.load_sql(saved))
		var/list/bindings = kb_pref.get_bindings()
		TEST_ASSERT(islist(bindings), "[saved] did not load")
		if(!islist(bindings["drop_item"]))
			TEST_FAIL("[saved] left drop_item without a key list")
		else if(saved == "{\"drop_item\": \[1, null, \"\"]}")
			TEST_ASSERT_EQUAL(length(bindings["drop_item"]), 0, "Keys that are not text were kept from [saved]")
		else
			TEST_ASSERT_EQUAL(json_encode(bindings["drop_item"]), json_encode(defaults["drop_item"]), "[saved] did not give drop_item its default keys")

// A bind missing from a save is reported only when every one of its default keys was taken.
/datum/unit_test/keybindings/conflict_reported/start()
	var/datum/preferences/prefs = allocate(/datum/preferences)
	prefs.init_datums()
	var/datum/preference_setting/keybindings/kb_pref = prefs.get_keybindings()
	var/list/defaults = default_key_bindings(kb_pref.hotkey_mode())

	// The save has every bind but Ghost and Toggle Throw Mode. Ghost's only key, F5, went to Say;
	// Toggle Throw Mode loses R to Swap Hands but keeps its other keys.
	var/list/saved = defaults.Copy()
	saved -= "ghost"
	saved -= "toggle_throw_mode"
	saved["say"] = list("T", "F5")
	saved["swap_hands"] = list("R")
	kb_pref.setting = kb_pref.sanitize_setting(json_encode(saved))
	var/list/bindings = kb_pref.get_bindings()

	TEST_ASSERT_EQUAL(length(bindings["ghost"]), 0, "Ghost took F5 from Say")
	TEST_ASSERT("ghost" in kb_pref.conflicts, "Ghost was left unbound without being reported")
	TEST_ASSERT(!("toggle_throw_mode" in kb_pref.conflicts), "Toggle Throw Mode was reported though it kept some keys")

	// Binding it a key clears the report.
	kb_pref.set_keys("ghost", list("F9"))
	TEST_ASSERT(!("ghost" in kb_pref.conflicts), "Ghost was still reported after it was bound")

	// A new player has no save, so nothing is reported.
	var/datum/preferences/fresh = allocate(/datum/preferences)
	fresh.init_datums()
	var/datum/preference_setting/keybindings/fresh_pref = fresh.get_keybindings()
	fresh_pref.get_bindings()
	TEST_ASSERT_EQUAL(length(fresh_pref.conflicts), 0, "A new player was told about keybinding conflicts")

// Escape must reset held keys even while the server thinks a modifier is held, since a stuck modifier is what it fixes.
/datum/unit_test/keybindings/ignores_modifiers/start()
	var/datum/preferences/prefs = allocate(/datum/preferences)
	prefs.init_datums()
	var/datum/preference_setting/keybindings/kb_pref = prefs.get_keybindings()

	for(var/full_key in list("Escape", "CtrlEscape", "AltEscape", "AltCtrlShiftEscape"))
		TEST_ASSERT("reset_held_keys" in kb_pref.get_binds_for(full_key, "Escape"), "[full_key] did not reset held keys")
	// Other binds still need their exact modifiers.
	TEST_ASSERT(!("say" in kb_pref.get_binds_for("AltT", "T")), "Alt+T opened Say")
	// With a bind on Ctrl+Escape itself, both fire, and the cached lookup is left alone.
	kb_pref.set_keys("ghost", list("CtrlEscape"))
	var/list/binds = kb_pref.get_binds_for("CtrlEscape", "Escape")
	TEST_ASSERT("ghost" in binds, "The bind on Ctrl+Escape did not fire")
	TEST_ASSERT("reset_held_keys" in binds, "Escape's bind did not fire alongside it")
	TEST_ASSERT_EQUAL(length(kb_pref.get_binds_by_key()["CtrlEscape"]), 1, "The cached lookup was changed")
