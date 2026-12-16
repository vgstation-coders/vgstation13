/datum/migration/sqlite/ss13_prefs/_033
	id = 33
	name = "Keybindings"

/datum/migration/sqlite/ss13_prefs/_033/up()
	if(!hasColumn("client","hotkeys"))
		if(!execute("ALTER TABLE `client` ADD COLUMN hotkeys INTEGER DEFAULT 1"))
			return FALSE
	if(!hasColumn("client","key_bindings"))
		if(!execute("ALTER TABLE `client` ADD COLUMN key_bindings TEXT DEFAULT ''"))
			return FALSE
	return TRUE

/datum/migration/sqlite/ss13_prefs/_033/down()
	if(hasColumn("client","hotkeys"))
		if(!execute("ALTER TABLE `client` DROP COLUMN hotkeys"))
			return FALSE
	if(hasColumn("client","key_bindings"))
		if(!execute("ALTER TABLE `client` DROP COLUMN key_bindings"))
			return FALSE
	return TRUE
