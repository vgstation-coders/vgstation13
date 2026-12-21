/datum/migration/sqlite/ss13_prefs/_033
	id = 33
	name = "Remove the NanoUI preference"

/datum/migration/sqlite/ss13_prefs/_033/up()
	// SQLite has no DROP COLUMN, so the column stays as an orphan that nothing reads or writes.
	return TRUE

/datum/migration/sqlite/ss13_prefs/_033/down()
	if(!hasColumn("client","usenanoui"))
		return execute("ALTER TABLE `client` ADD COLUMN usenanoui INTEGER")
	return TRUE
