/datum/migration/sqlite/ss13_prefs/_032
	id = 32
	name = "Full Body Prosthesis Limbs"

/datum/migration/sqlite/ss13_prefs/_032/up()
	if(!hasColumn("limbs","chest"))
		if(!execute("ALTER TABLE `limbs` ADD COLUMN `chest` TEXT"))
			return FALSE
	if(!hasColumn("limbs","groin"))
		if(!execute("ALTER TABLE `limbs` ADD COLUMN `groin` TEXT"))
			return FALSE
	if(!hasColumn("limbs","head"))
		if(!execute("ALTER TABLE `limbs` ADD COLUMN `head` TEXT"))
			return FALSE
	return TRUE

/datum/migration/sqlite/ss13_prefs/_032/down()
	if(hasColumn("limbs","chest"))
		if(!execute("ALTER TABLE `limbs` DROP COLUMN `chest`"))
			return FALSE
	if(hasColumn("limbs","groin"))
		if(!execute("ALTER TABLE `limbs` DROP COLUMN `groin`"))
			return FALSE
	if(hasColumn("limbs","head"))
		if(!execute("ALTER TABLE `limbs` DROP COLUMN `head`"))
			return FALSE
	return TRUE
