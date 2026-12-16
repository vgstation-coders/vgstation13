// The sector of a station map: what /datum/map/var/overmap_type is unless a map has its own. It's chart-only, so wall
// star maps show it, but shuttles keep their own consoles and trip times. See code/modules/overmap/_docs.dm.
//
// The station sits near the middle, and the map's other z-levels go around it in new spots every round: the
// telecommunications satellite close by, the mining asteroid further out, and a derelict or DJ satellite, where one is
// mapped, near the edge. More decks of the station, and the planet a surface station stands on, are the station's
// place too. Empty space, vault levels and CentComm aren't charted. Planets and encounters land anywhere as the Deep
// Space Scanner finds them, except ones an admin hid from the scanner.

/datum/overmap/station
	name = "Local Sector"
	navigable = FALSE
	min_spacing = 7
	untracked_shuttles = list(
		/datum/shuttle/escape, // The emergency shuttle and pods
		// Antagonists and CentComm's own: a wall map would give them away
		/datum/shuttle/syndicate,
		/datum/shuttle/elite_syndie,
		/datum/shuttle/vox,
		/datum/shuttle/ert,
		/datum/shuttle/deathsquad,
		/datum/shuttle/striketeam,
		/datum/shuttle/admin,
	)
	/// The station's place on the chart
	var/datum/overmap_object/poi/site/station
	/// Wrecks charted by their areas, each on the z-level with the most of it: name, star map sprite, how far from the
	/// station, and the fewest turfs that count. Vaults reuse derelict areas for scraps (a teleporter room, a secret
	/// room on the mining asteroid) that stay under the count: the random derelicts are a thousand turfs and more.
	var/list/wreck_areas = list(
		/area/derelict = list("Derelict Station", "site_derelict", 16, 24, 500),
		/area/djstation = list("Abandoned DJ Satellite", "site_djsat", 12, 20, 100),
	)

/datum/overmap/station/place_sites()
	var/datum/zLevel/station_level = base_zlevel(map.zMainStation)
	var/datum/virtual_z/station_vz = base_vlevel(map.zMainStation)
	if(!station_level || !station_vz)
		return
	station = add_site(station_vz, station_name(), OVERMAP_KIND_STATION, list(27, 27, 33, 33), sprite = station_sprite(station_level))
	var/list/station_decks = decks_of(station_level)
	var/telecomms_z = telecomms_z(station_decks + map.zAdditionalStationZlevel)
	var/list/wrecks = wrecks_by_z()
	for(var/z = 1 to map.zLevels.len)
		var/datum/zLevel/level = base_zlevel(z)
		var/datum/virtual_z/vz = base_vlevel(z)
		if(!vz || vz.overmap_poi)
			continue
		if((z in station_decks) || z == map.zAdditionalStationZlevel || (station_level.planetside && level.planetside))
			station.link_vlevel(vz) // More of the station, or the planet it stands on
		else if(z == map.zCentcomm)
			continue
		// The nearer sites stay off due east of the station: ships docked there are drawn in a row on that side
		else if(z == telecomms_z)
			place_near(new_site(vz, "Telecommunications Satellite", sprite = "site_djsat"), station.x, station.y, 7, 9, 45, 315)
		else if(is_mining_level(level))
			place_near(new_site(vz, "Mining Asteroid", sprite = "planet_roid[rand(1, 4)]"), station.x, station.y, 10, 15, 45, 315)
		else if(wrecks["[z]"])
			var/list/wreck = wrecks["[z]"]
			place_near(new_site(vz, wreck[1], sprite = wreck[2]), station.x, station.y, wreck[3], wreck[4])

/// The station's star map sprite: the map's own, or a surface station on its planet
/datum/overmap/station/proc/station_sprite(datum/zLevel/level)
	if(map.overmap_station_sprite)
		return map.overmap_station_sprite
	if(istype(level, /datum/zLevel/junglesurface))
		return "station_jungle"
	if(istype(level, /datum/zLevel/snowsurface) || istype(level, /datum/zLevel/snow))
		return "station_snow"
	if(istype(level, /datum/zLevel/desert))
		return "planet_desert"
	if(level.planetside)
		return "planet_earth"
	return "station_nt"

/// The z-levels of level and every deck above and below it
/datum/overmap/station/proc/decks_of(datum/zLevel/level)
	var/list/decks = list(level.z)
	for(var/i = 1; i <= decks.len; i++)
		var/datum/zLevel/deck = base_zlevel(decks[i])
		if(!deck)
			continue
		for(var/next in list(deck.z_above, deck.z_below))
			if(next && !(next in decks))
				decks += next
	return decks

/// The z-level of a telecommunications hub out on a satellite: not CentComm's, nor one on the levels in station_levels
/datum/overmap/station/proc/telecomms_z(list/station_levels)
	for(var/obj/machinery/telecomms/hub/H in telecomms_list)
		var/turf/T = get_turf(H)
		if(T && T.z != map.zCentcomm && !(T.z in station_levels))
			return T.z

/// Where each wreck in wreck_areas is, the first listed winning a shared z-level: "z" = its wreck_areas entry.
/// SSmapping has loaded the random derelict by now.
/datum/overmap/station/proc/wrecks_by_z()
	var/list/wrecks = list()
	for(var/area_type in wreck_areas)
		var/list/wreck = wreck_areas[area_type]
		var/list/turfs_by_z = list()
		for(var/area/A in areas)
			if(!istype(A, area_type) || istype(A, /area/derelict/ship)) // That one's the whiteship's
				continue
			for(var/turf/T in A)
				turfs_by_z["[T.z]"] += 1
		var/best_z
		for(var/z in turfs_by_z)
			if(!wrecks[z] && turfs_by_z[z] >= wreck[5] && (!best_z || turfs_by_z[z] > turfs_by_z[best_z]))
				best_z = z
		if(best_z)
			wrecks[best_z] = wreck
	return wrecks

/datum/overmap/station/proc/is_mining_level(datum/zLevel/level)
	return level.z == map.zAsteroid || istype(level, /datum/zLevel/mining) || istype(level, /datum/zLevel/krakenroid) || istype(level, /datum/zLevel/snowmine)

/datum/overmap/station/should_register_vlevel(datum/virtual_z/vz)
	// A z-level's own vLevel is charted by place_sites() or not at all (deep space, CentComm)
	if(vz && base_vlevel(vz.parent_z?.z) == vz)
		return FALSE
	return ..()

/datum/overmap/station/should_track(datum/shuttle/S)
	if(!..())
		return FALSE
	// Shuttles that only go between ports in one place (taxis, lifts) would just crowd it
	var/datum/overmap_object/home = object_for_port(S.current_port)
	for(var/obj/docking_port/destination/D in S.docking_ports)
		if(D != S.transit_port && D.loc && object_for_port(D) != home)
			return TRUE
	return FALSE

/datum/overmap/station/configure_ship(datum/overmap_object/ship/O)
	if(istype(O.shuttle, /datum/shuttle/trade))
		O.sprite = "ship_trade"
	else if(istype(O.shuttle, /datum/shuttle/voxprobe))
		O.sprite = "ship_vox"
