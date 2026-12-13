/datum/migration/sqlite/ss13_prefs/_032
	id = 32
	name = "Remove the NanoUI preference"

/datum/migration/sqlite/ss13_prefs/_032/up()
	// SQLite has no DROP COLUMN (007 hit the same: the statement fails with "near DROP: syntax
	// error"), and this package is sqlite-only and the runner only runs up(). So the column stays
	// as an orphan: nothing reads or writes it because the preference datum is gone. Removing it
	// would need a table rebuild, which no SS13_Prefs migration does; not worth it for one column.
	return TRUE

/datum/migration/sqlite/ss13_prefs/_032/down()
	if(!hasColumn("client","usenanoui"))
		return execute("ALTER TABLE `client` ADD COLUMN usenanoui INTEGER")
	return TRUE
