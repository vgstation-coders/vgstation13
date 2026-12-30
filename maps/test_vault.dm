#ifndef MAP_OVERRIDE
//**************************************************************
// Map Datum -- Vault test
//**************************************************************
/datum/zLevel/vault
	name = "vault land"
	movementJammed = 1
	base_turf = /turf/unsimulated/floor/grass

/datum/map/active
	nameShort = "test_vault"
	nameLong = "Vaults test"
	map_dir = "test_vault"
	file_dir = "test_vault"
	zLevels = list(/datum/zLevel/vault)
	enabled_jobs = list(/datum/job/trader)
	zCentcomm = 1

/datum/map/active/map_specific_init()
	generate_mapvaults()

/datum/map/active/generate_mapvaults()
	for(var/datum/map_element/ME in get_map_elements_from_config())
		if(!ME.width)
			ME.assign_dimensions()
		// Without a config, every map element is tried: some can't be tested here
		if(ME.width > world.maxx || ME.height > world.maxy)
			world.log << "Vault test: skipped [ME.type], [ME.width]x[ME.height] doesn't fit in a [world.maxx]x[world.maxy] level"
			continue
		if(istype(ME, /datum/map_element/vault/keycards))
			world.log << "Vault test: skipped [ME.type], which scatters its keycards over a station's /area/random_vault"
			continue
		if(!load_dungeon(ME))
			continue
		new /obj/item/beacon(ME.location)

/datum/map/active/proc/get_map_elements_from_config()
	var/list/vaults = list()
	var/list/Lines = file2list("config/testvaults.txt")
	for(var/line in Lines)
		if(!length(line))
			continue
		if(copytext(line,1,2) == "#")
			continue
		if(copytext(line,1,2) == "/" && ispath(text2path(line),/datum/map_element))
			var/ourpath = text2path(line)
			vaults += new ourpath
	if(!vaults.len)
		return get_map_element_objects()
	return vaults

////////////////////////////////////////////////////////////////
#endif
