/datum/migration/sqlite/ss13_prefs/_031
	id = 31
	name = "Pixel Shadows"

/datum/migration/sqlite/ss13_prefs/_031/up()
	if(!hasColumn("client","pixel_shadows"))
		return execute("ALTER TABLE `client` ADD COLUMN pixel_shadows INTEGER DEFAULT 1")
	return TRUE

/datum/migration/sqlite/ss13_prefs/_031/down()
	if(hasColumn("client","pixel_shadows"))
		return execute("ALTER TABLE `client` DROP COLUMN pixel_shadows")
	return TRUE
