#include "sqlite_unit_testing_procs.dm"

// -- Targets the empty file
/datum/preferences/unit_testing
	// We only target the baseline DB so that we cant EVER even accidentally touch player prefs
	db = ("players2_empty.sqlite")

// -- Only inits its datums
/datum/preferences/unit_testing/New()
	// This will automatically put players2_emtpy to the latest schema
	migration_controller_sqlite = new ("players2_empty.sqlite", "players2_empty.sqlite")
	init_datums()

/datum/preferences/unit_testing/proc/clear_db()
	var/database/query/clear_db = new
	clear_db.Add("DELETE FROM client;")
	ASSERT(clear_db.Execute(db))
	clear_db.Add("DELETE FROM players;")
	ASSERT(clear_db.Execute(db))
	clear_db.Add("DELETE FROM body;")
	ASSERT(clear_db.Execute(db))
	clear_db.Add("DELETE FROM limbs;")
	ASSERT(clear_db.Execute(db))
	clear_db.Add("DELETE FROM client_roles;")
	ASSERT(clear_db.Execute(db))
	clear_db.Add("DELETE FROM jobs;")
	ASSERT(clear_db.Execute(db))

/datum/preferences/unit_testing/Del()
	world.log << "Clearing dummy database..."
	clear_db()
	return ..()

/datum/unit_test/sqlite
	var/datum/preferences/unit_testing/test_prefs

/datum/unit_test/sqlite/Destroy()
	if(test_prefs)
		del test_prefs // Explicitly clears out the DB
	return ..()

/datum/unit_test/sqlite/start()
	test_prefs = new
	test_prefs.clear_db()
	// All migrations above the baseline must record, 032 included (a no-op on SQLite: the column
	// stays, see that file). Read the table: the controller's own version cache is only filled on
	// construction, so it still says 29 right after migrating.
	var/list/migration_rows = migration_controller_sqlite.query("SELECT version FROM _migrations WHERE pkgID = 'ss13_prefs'")
	TEST_ASSERT(migration_rows && migration_rows.len, "the ss13_prefs migrations did not record")
	TEST_ASSERT_EQUAL(text2num(migration_rows[1]["version"]), 33, "the ss13_prefs migrations did not all record")
	var/dummy_ckey = "this_ckey_does_not_exist" // this dummy ckey contains _, so we won't ever accidentally collide with an existing ckey
	var/DEFAULT_SLOT = 1

	// TEST 1: loading a pref for a new client
	var/load_pref = test_prefs.try_load_preferences(dummy_ckey, null) // Here, `null` simply means there is no mob to recieve confirmation messages
	TEST_ASSERT(load_pref, "could not load preferences for a new client")

	// TEST 2: creating a new save
	test_prefs.try_load_save_sqlite(dummy_ckey, null, DEFAULT_SLOT)

	// TEST 3: client table is not empty
	var/database/query/check_existing = new
	check_existing.Add("SELECT ckey FROM client WHERE ckey = ?", dummy_ckey)
	check_existing.Execute(test_prefs.db)
	TEST_ASSERT(check_existing.NextRow(), "creating a save did not add the client to the client table")

	// TEST 4: loading a character works
	test_prefs.load_character_sqlite(dummy_ckey, null, DEFAULT_SLOT)

	// TEST 5: Checking vars:
	for (var/setting in typesof(/datum/preference_setting))
		var/datum/preference_setting/setting_type = setting
		if (!initial(setting_type.enabled))
			continue

		// Cannot check for default values since body is randomised at first entry.
		var/datum/preference_setting/test = test_prefs.get_pref_datum(setting)
		if(!test)
			TEST_FAIL("The preferences have no datum for the enabled setting [setting].")

	// TEST 6: Checking if vars are equal to what is on the database
	// For client
	var/list/database_data = test_prefs.execute_load_pref_query(dummy_ckey)
	for (var/setting in typesof(/datum/preference_setting))
		var/datum/preference_setting/setting_type = setting
		if (!initial(setting_type.enabled))
			continue
		if (initial(setting_type.sql_table) != "client")
			continue

		var/datum/preference_setting/the_setting = test_prefs.get_pref_datum(setting_type)
		var/db_value = the_setting.load_sql(database_data[the_setting.sql_name])
		var/actual_value = the_setting.setting

		if(!(actual_value ~= db_value))
			TEST_FAIL("equal values test failed. actual_value = [actual_value], db_value = [db_value]. Setting type = [setting]")

	// For body
	var/sql = test_prefs.load_character_sql()
	var/database/query/check_body = new
	var/list/preference_list = list()
	// Ckey and slot and ?/joker parameters in the prepared query
	check_body.Add(sql, dummy_ckey, DEFAULT_SLOT)

	if(check_body.Execute(test_prefs.db))
		while(check_body.NextRow())
			var/list/row = check_body.GetRowData()
			for(var/a in row)
				preference_list[a] = row[a]

	for (var/setting in typesof(/datum/preference_setting))
		var/datum/preference_setting/setting_type = setting
		if (!initial(setting_type.enabled))
			continue
		if (initial(setting_type.sql_table) == "client")
			continue

		var/datum/preference_setting/the_setting = test_prefs.get_pref_datum(setting_type)
		var/db_value = the_setting.load_sql(preference_list[the_setting.sql_name])
		var/actual_value = the_setting.setting

		if(!(actual_value ~= db_value))
			TEST_FAIL("equal values test failed. actual_value = [islist(actual_value) ? json_encode(actual_value) : actual_value], db_value = [islist(db_value) ? json_encode(db_value) : db_value]. Setting type = [setting]")

	// 7. Change some vars (will be checked later)

	for (var/type, setting in test_prefs.preference_settings_client)
		var/datum/preference_setting/the_setting = setting
		the_setting.simulate_setting_change()

	for (var/type, setting in test_prefs.preference_settings_character)
		var/datum/preference_setting/the_setting = setting
		the_setting.simulate_setting_change()

	test_prefs.save_character_sqlite(dummy_ckey, null, DEFAULT_SLOT)
	test_prefs.save_preferences_sqlite(null, dummy_ckey)

	// 8. Creating a new slot on an unoccupied slot

	var/NEW_SLOT = 2
	var/load_new_slot_result = test_prefs.try_load_slot(dummy_ckey, null, NEW_SLOT)
	TEST_ASSERT(load_new_slot_result, "could not create a character on an empty slot")

	// Simulate default slot change
	var/datum/preference_setting/slot_pref = test_prefs.get_pref_datum(/datum/preference_setting/numerical/default_slot)
	slot_pref.setting = NEW_SLOT
	test_prefs.slot = NEW_SLOT
	test_prefs.save_preferences_sqlite(null, dummy_ckey)

	// 9. Has the defaultslot being changed?
	var/database/query/check_slot = new
	var/list/data_default_slot = list()
	check_slot.Add("SELECT [slot_pref.sql_name] FROM [slot_pref.sql_table] WHERE ckey = ?", dummy_ckey)
	TEST_ASSERT(check_slot.Execute(test_prefs.db), "could not read the default slot back from the database")
	while(check_slot.NextRow())
		var/list/row = check_slot.GetRowData()
		for(var/a in row)
			data_default_slot[a] = row[a]

	var/def_slot_db_result = slot_pref.load_sql(data_default_slot[slot_pref.sql_name])
	TEST_ASSERT_EQUAL(slot_pref.setting, def_slot_db_result, "The default slot saved to the database is not the one chosen.")

	// 10. Load back initial slot
	var/load_initial_slot_result = test_prefs.try_load_slot(dummy_ckey, null, DEFAULT_SLOT)
	TEST_ASSERT(load_initial_slot_result, "could not load the first slot back")

	// 11. Check if we get our vars back. The client settings are read back from the database too.
	TEST_ASSERT(test_prefs.load_preferences_sqlite(dummy_ckey), "could not load the client preferences back")

	for (var/type, setting in test_prefs.preference_settings_client)
		var/datum/preference_setting/the_setting = setting
		if(!the_setting.check_setting_change())
			TEST_FAIL("[type] did not keep its changed value through a save and reload: [the_setting.setting]")

	for (var/type, setting in test_prefs.preference_settings_character)
		var/datum/preference_setting/the_setting = setting
		if(!the_setting.check_setting_change())
			TEST_FAIL("[type] did not keep its changed value through a save and reload: [the_setting.setting]")

// The random character slot preference loads a saved character. It must leave every saved character and the default slot alone.
/datum/unit_test/sqlite/random_slot
	var/dummy_ckey = "this_ckey_does_not_exist"

// Everything saved for our client and its characters, to compare before and after
/datum/unit_test/sqlite/random_slot/proc/get_saved_data()
	var/list/data = list()
	var/database/query/q = new
	for(var/source in list("client", "players ORDER BY player_slot", "body ORDER BY player_slot", "jobs ORDER BY player_slot", "limbs ORDER BY player_slot", "client_roles ORDER BY slot, role"))
		q.Add("SELECT * FROM [source]")
		ASSERT(q.Execute(test_prefs.db))
		while(q.NextRow())
			data += json_encode(q.GetRowData())
	return jointext(data, "\n")

/datum/unit_test/sqlite/random_slot/start()
	test_prefs = new
	test_prefs.clear_db()
	TEST_ASSERT(test_prefs.try_load_preferences(dummy_ckey, null), "could not load preferences for a new client")
	var/datum/preference_setting/held_name = test_prefs.get_pref_datum(/datum/preference_setting/string/real_name)
	var/datum/preference_setting/held_species = test_prefs.get_pref_datum(/datum/preference_setting/string/species)

	held_name.setting = "Unsaved Character"
	TEST_ASSERT(!test_prefs.random_character_sqlite(null, dummy_ckey), "picked a random character when none are saved")
	TEST_ASSERT_EQUAL(held_name.setting, "Unsaved Character", "Having no saved characters to pick from lost the loaded one.")

	var/list/names = list("Alice Alpha", "Bob Beta", "Carol Gamma")
	var/list/species = list("Human", "Human", "Vox")
	for(var/slot in 1 to names.len)
		TEST_ASSERT(test_prefs.try_load_slot(dummy_ckey, null, slot), "could not create a character in slot [slot]")
		test_prefs.slot = slot
		held_name.setting = names[slot]
		held_species.setting = species[slot]
		TEST_ASSERT(test_prefs.save_character_sqlite(dummy_ckey, null, slot), "could not save the character in slot [slot]")
	var/datum/preference_setting/default_slot = test_prefs.get_pref_datum(/datum/preference_setting/numerical/default_slot)
	default_slot.setting = 2
	test_prefs.save_preferences_sqlite(null, dummy_ckey)
	var/saved_data = get_saved_data()

	// Whichever slot is picked, it has neither this character nor this slot number, so the pick always shows
	held_name.setting = "Unsaved Character"
	test_prefs.slot = names.len + 1
	TEST_ASSERT(test_prefs.random_character_sqlite(null, dummy_ckey), "could not load a random character")
	TEST_ASSERT(get_saved_data() == saved_data, "loading a random character changed the saved data")
	TEST_ASSERT(test_prefs.slot in 1 to names.len, "the slot is [test_prefs.slot] after loading a random character")
	TEST_ASSERT_EQUAL(held_name.setting, names[test_prefs.slot], "The loaded character is not the one saved in slot [test_prefs.slot].")
	TEST_ASSERT_EQUAL(default_slot.setting, 2, "Loading a random character changed the default slot.")

	// The same two calls as the "Save slot" link
	test_prefs.save_preferences_sqlite(null, dummy_ckey)
	test_prefs.save_character_sqlite(dummy_ckey, null, test_prefs.slot)
	TEST_ASSERT(get_saved_data() == saved_data, "saving after loading a random character changed another slot")

	// A late joiner's job limits the pick to the species that can have it
	var/datum/job/trader/job = allocate(/datum/job/trader)
	for(var/i in 1 to 10)
		test_prefs.random_character_sqlite(null, dummy_ckey, job)
		TEST_ASSERT_EQUAL(held_name.setting, "Carol Gamma", "Only Carol Gamma's species can be a trader.")
	job.species_whitelist = list("Unathi")
	TEST_ASSERT(!test_prefs.random_character_sqlite(null, dummy_ckey, job), "picked a character whose species can't have the job")
	TEST_ASSERT_EQUAL(held_name.setting, "Carol Gamma", "Having no character that can have the job lost the loaded one.")
