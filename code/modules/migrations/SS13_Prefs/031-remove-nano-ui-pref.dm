/datum/migration/sqlite/ss13_prefs/_031
	id = 31
	name = "Remove the NanoUI preference"

/datum/migration/sqlite/ss13_prefs/_031/up()
//	DROP COLUMN doesn't actually exist in sqlite so this needs some fuckery to actually get functional
//	if(!hasColumn("client","usenanoui"))
//		return execute("ALTER TABLE `client` DROP COLUMN usenanoui")
	return TRUE

/datum/migration/sqlite/ss13_prefs/_031/down()
	if(hasColumn("client","usenanoui"))
		return execute("ALTER TABLE `client` ADD COLUMN usenanoui INTEGER")
	return TRUE
