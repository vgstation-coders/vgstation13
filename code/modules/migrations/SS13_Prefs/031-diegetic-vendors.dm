/datum/migration/sqlite/ss13_prefs/_031
	id = 31
	name = "Diegetic Vendors"

/datum/migration/sqlite/ss13_prefs/_031/up()
	if(!hasColumn("client","diegetic_vendors"))
		return execute("ALTER TABLE `client` ADD COLUMN diegetic_vendors INTEGER DEFAULT 0")
	return TRUE

/datum/migration/sqlite/ss13_prefs/_031/down()
	if(hasColumn("client","diegetic_vendors"))
		return execute("ALTER TABLE `client` DROP COLUMN diegetic_vendors")
	return TRUE
