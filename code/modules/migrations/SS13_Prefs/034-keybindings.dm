/datum/migration/sqlite/ss13_prefs/_034
	id = 34
	name = "Keybindings"

/datum/migration/sqlite/ss13_prefs/_034/up()
	if(!hasColumn("client","key_bindings"))
		if(!execute("ALTER TABLE `client` ADD COLUMN key_bindings TEXT DEFAULT ''"))
			return FALSE
	return TRUE

/datum/migration/sqlite/ss13_prefs/_034/down()
	if(hasColumn("client","key_bindings"))
		if(!execute("ALTER TABLE `client` DROP COLUMN key_bindings"))
			return FALSE
	return TRUE
