/datum/migration/sqlite/ss13_prefs/_031
	id = 31
	name = "Overtime Credits ledger"

/datum/migration/sqlite/ss13_prefs/_031/up()
	for(var/sql in seeding_schema_sql())
		if(!execute(sql))
			return FALSE
	return TRUE

/datum/migration/sqlite/ss13_prefs/_031/down()
	for(var/table in list("seeding_ledger", "seeding_steps"))
		if(hasTable(table) && !execute("DROP TABLE `[table]`"))
			return FALSE
	return TRUE
