/datum/migration/sqlite/ss13_prefs/_032
	id = 32
	name = "Remove the NanoUI preference"

/datum/migration/sqlite/ss13_prefs/_032/up()
	if(hasColumn("client","usenanoui"))
		return execute("ALTER TABLE `client` DROP COLUMN `usenanoui`")
	return TRUE

/datum/migration/sqlite/ss13_prefs/_032/down()
	if(!hasColumn("client","usenanoui"))
		return execute("ALTER TABLE `client` ADD COLUMN usenanoui INTEGER")
	return TRUE
