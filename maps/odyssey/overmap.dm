// The Odyssey's sector. The Orbital Reef sits near the middle; each fixed site gets its own corner of the chart.
// Planets and scanner encounters land anywhere. See code/modules/overmap/_docs.dm.

/datum/overmap/odyssey
	name = "Frontier Sector"
	width = 60
	height = 60
	min_spacing = 8 // Room for names under each marker

/datum/overmap/odyssey/place_sites()
	add_site(find_vlevel_named("Orbital Reef"), "Orbital Reef", OVERMAP_KIND_STATION, list(26, 26, 34, 34), sprite = "station_nt")
	add_site(find_element_vlevel(/datum/map_element/fixedvault/derelict), "Derelict Station", OVERMAP_KIND_SITE, list(6, 38, 20, 54), sprite = "site_derelict")
	add_site(find_element_vlevel(/datum/map_element/fixedvault/dj_sat), "Abandoned DJ Satellite", OVERMAP_KIND_SITE, list(40, 38, 54, 54), sprite = "site_djsat")
	add_site(find_element_vlevel(/datum/map_element/fixedvault/vox_parking), "Vox Trade Outpost", OVERMAP_KIND_STATION, list(6, 6, 20, 20), sprite = "station_vox")
	// Shares the Vox corner, so the trade shuttle's run between the two stays short
	add_site(find_element_vlevel(/datum/map_element/fixedvault/vox_casino), "Vox Casino", OVERMAP_KIND_STATION, list(6, 6, 20, 20), sprite = "station_vox")

/datum/overmap/odyssey/register_vlevel(datum/virtual_z/vz)
	// The raiders' skipjack loads into its own dungeon. It goes on a chart edge, seen only by its own crew.
	if(vz && !vz.overmap_poi && istype(vz.map_element, /datum/map_element/dungeon/vox_shuttle))
		var/list/edges = list(
			list(1, 1, 4, height - 1),
			list(width - 4, 1, width - 1, height - 1),
			list(1, 1, width - 1, 4),
			list(1, height - 4, width - 1, height - 1)
		)
		return add_site(vz, "Unknown Signal", OVERMAP_KIND_SITE, pick(edges), secret = TRUE, sprite = "site_hideout")
	return ..()

/datum/overmap/odyssey/home_ship()
	return odyssey_shuttle?.overmap_ship

/datum/overmap/odyssey/configure_ship(datum/overmap_object/ship/O)
	var/datum/shuttle/S = O.shuttle
	if(S == odyssey_shuttle)
		O.speed = 0.25
		O.can_reroute = TRUE
		O.follow_ship_name() // Takes the ship's name this round, and follows it if the captain renames the ship
		O.sprite = "ship_odyssey"
		for(var/obj/docking_port/destination/D in S.docking_ports)
			var/datum/virtual_z/vz = D.get_virtual_z()
			if(vz?.level_type == VZ_PARKING && vz.linked_shuttle == S)
				O.set_parking_port(D)
				break
	else if(S == odyssey_transfer_shuttle)
		O.speed = 0.15
		O.range = 12
		O.mothership = odyssey_shuttle?.overmap_ship || track(odyssey_shuttle)
		O.home_port = odyssey_transfer_shuttle.outpost_dock
	else if(istype(S, /datum/shuttle/trade))
		O.speed = 0.15
		O.sprite = "ship_trade"
	else if(istype(S, /datum/shuttle/vox))
		O.speed = 0.35 // Faster than the Odyssey, so a raid can catch it
		O.sprite = "ship_vox"
