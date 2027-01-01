// Removing vLevels, and shuttles letting go of theirs.

/area/shuttle/unit_test_lifecycle
	name = "unit test lifecycle shuttle"

/datum/unit_test/vlevel_lifecycle
	abstract_type = /datum/unit_test/vlevel_lifecycle
	uses_test_area = FALSE

/datum/unit_test/vlevel_lifecycle/proc/make_planet()
	var/datum/virtual_z/vz = map.addVLevel(30)
	var/datum/planet_type/planet = new /datum/planet_type/desert
	planet.v = vz
	vz.planet = planet
	SSmapping.planets += planet
	return vz

// A 3x3 shuttle in a vLevel of its own
/datum/unit_test/vlevel_lifecycle/proc/make_shuttle()
	var/datum/virtual_z/vz = map.addVLevel(20)
	var/area/A = new /area/shuttle/unit_test_lifecycle
	for(var/turf/T in block(locate(vz.x_min + 8, vz.y_min + 8, vz.z()), locate(vz.x_min + 10, vz.y_min + 10, vz.z())))
		T.set_area(A)
		T.ChangeTurf(/turf/simulated/floor/shuttle)
	var/obj/docking_port/shuttle/port = new(locate(vz.x_min + 9, vz.y_min + 10, vz.z()))
	port.warn_admins_on_loss = FALSE
	var/datum/shuttle/S = new(starting_area = A)
	S.name = "unit test lifecycle shuttle"
	S.initialize()
	return S

// A removed vLevel leaves every list, its place is empty and free again, and ghosts and other vLevels' ids are left alone
/datum/unit_test/vlevel_lifecycle/removal/start()
	var/datum/virtual_z/vz = make_planet()
	var/datum/virtual_z/next = map.addVLevel(20)
	var/datum/planet_type/planet = vz.planet
	var/id = vz.id
	var/datum/zLevel/parent = vz.parent_z
	var/list/box = list(vz.x_min, vz.y_min, vz.x_max, vz.y_max)
	var/turf/middle = locate(vz.x_min + 15, vz.y_min + 15, vz.z())
	vz.make_borders()
	planet.climate = SSweather.set_climate(/datum/climate/temperate, vz)
	daynight_v_lvls += vz
	vz.movementJammed = FALSE
	vz.update_settings()
	middle.set_area(new /area/planet)
#ifdef OPENDREAM_SKY_EXISTS
	vz.update_opendream_sky(0) // Without a fade, as that starts dark
	TEST_ASSERT(opendream_lumcount(middle), "The vLevel's sky doesn't light its outdoors")
#endif
	middle.ChangeTurf(/turf/simulated/wall)
	var/turf/hyperspace = locate(middle.x + 3, middle.y, middle.z)
	hyperspace.ChangeTurf(/turf/space/transit)
	var/obj/structure/closet/closet = new(locate(middle.x + 1, middle.y, middle.z))
	var/obj/structure/bookcase/bookcase = new(locate(middle.x, middle.y + 1, middle.z)) // Drops its books when it is deleted
	new /obj/item/weapon/book(bookcase)
	var/mob/dead/observer/ghost = allocate(/mob/dead/observer, locate(middle.x + 2, middle.y, middle.z))

	var/blocker = vz.removal_blocker()
	if(blocker)
		TEST_FAIL("An empty planet can't be removed: [blocker]")
	vz.remove(instant = TRUE)

	TEST_ASSERT(QDELETED(vz), "The vLevel was not deleted")
	TEST_ASSERT(!(vz in map.getAllVLevels()), "The map still lists the vLevel")
	TEST_ASSERT_EQUAL(map.getVLevel(id), null, "The vLevel's id still leads somewhere.")
	TEST_ASSERT_EQUAL(map.getVLevel(next.id), next, "Another vLevel's id no longer leads to it.")
	TEST_ASSERT(!(vz in daynight_v_lvls), "The vLevel still has a day/night cycle")
	TEST_ASSERT(!SSweather.get_climate(vz), "The vLevel still has a climate")
	TEST_ASSERT(!("[id]" in accessable_v_levels["Default"]), "People can still drift to the vLevel")
	TEST_ASSERT(!(planet in SSmapping.planets), "The planet can still be scanned")
	TEST_ASSERT_EQUAL(planet.v, null, "The planet still has the vLevel.")
	for(var/datum/virtual_z/other in parent.virtual_z_levels)
		if(other.x_min <= box[3] && other.x_max >= box[1] && other.y_min <= box[4] && other.y_max >= box[2])
			TEST_FAIL("The vLevel's place is still taken")
	TEST_ASSERT_EQUAL(middle.v, null, "A turf still belongs to the vLevel.")
	TEST_ASSERT_EQUAL(middle.type, /turf/space, "A wall was left behind.")
	TEST_ASSERT_EQUAL(hyperspace.type, /turf/space, "Hyperspace was left behind.")
	TEST_ASSERT(isspace(middle.loc), "The planet's area was left behind")
	for(var/turf/unsimulated/border/T in block(locate(max(1, box[1] - VIRTUAL_Z_SPACING), max(1, box[2] - VIRTUAL_Z_SPACING), middle.z), locate(box[3] + VIRTUAL_Z_SPACING, box[4] + VIRTUAL_Z_SPACING, middle.z)))
		if(!next.in_border_of(T, parent.virtual_z_levels))
			TEST_FAIL("A border turf was left behind at [T.x],[T.y],[T.z]")
			break
	TEST_ASSERT(QDELETED(closet), "A closet was left behind")
	TEST_ASSERT(!(locate(/obj/item) in locate(middle.x, middle.y + 1, middle.z)), "A bookcase's book was left behind")
	TEST_ASSERT(!QDELETED(ghost), "A ghost was deleted")
#ifdef OPENDREAM_SKY_EXISTS
	middle.set_area(new /area/planet)
	var/light = opendream_lumcount(middle)
	middle.set_area(get_space_area())
	TEST_ASSERT_EQUAL(light, 0, "The vLevel's sky was left behind.")
#endif
	next.remove(instant = TRUE)

// A vLevel with a player's body or a shuttle on it is not removed
/datum/unit_test/vlevel_lifecycle/in_use/start()
	var/datum/virtual_z/vz = make_planet()
	var/turf/middle = locate(vz.x_min + 15, vz.y_min + 15, vz.z())
	var/mob/living/carbon/monkey/M = allocate(/mob/living/carbon/monkey, middle)
	TEST_ASSERT(!vz.removal_blocker(), "An animal keeps the vLevel from being removed")
	M.mind = new /datum/mind("unittest")
	TEST_ASSERT(vz.removal_blocker(), "A vLevel with a player on it can be removed")
	M.mind = null

	var/datum/shuttle/S = make_shuttle()
	var/datum/virtual_z/home = S.linked_port.get_virtual_z()
	TEST_ASSERT(home.removal_blocker(), "A vLevel with a shuttle on it can be removed")
	S.destination_port = vz.get_shuttle_landing_zone(S, S.get_size())
	TEST_ASSERT(vz.removal_blocker(), "A vLevel a shuttle is flying to can be removed")
	qdel(S)
	home.remove(instant = TRUE)
	vz.remove(instant = TRUE)

// Setting a shuttle up again keeps the vLevels it has
/datum/unit_test/vlevel_lifecycle/initialize_again/start()
	var/datum/shuttle/S = make_shuttle()
	var/datum/virtual_z/home = S.linked_port.get_virtual_z()
	S.set_transit_dock(generate_transit_area(S))
	S.parking_port = S.add_dock(generate_parking_area(S))
	var/datum/virtual_z/transit = S.transit_port.get_virtual_z()
	var/datum/virtual_z/parking = S.parking_port.get_virtual_z()
	var/count = map.vLevels.len

	S.initialize()
	S.set_transit_dock(generate_transit_area(S))
	S.parking_port = S.add_dock(generate_parking_area(S))
	TEST_ASSERT_EQUAL(map.vLevels.len, count, "The shuttle left its vLevels behind and made new ones.")
	TEST_ASSERT_EQUAL(S.transit_port?.get_virtual_z(), transit, "The shuttle lost its transit vLevel.")
	TEST_ASSERT_EQUAL(S.parking_port?.get_virtual_z(), parking, "The shuttle lost its parking vLevel.")
	TEST_ASSERT(S.parking_port in S.docking_ports, "The shuttle can't fly to its parking spot any more")

	// It outgrows its transit vLevel
	for(var/turf/T in block(locate(home.x_min + 11, home.y_min + 8, home.z()), locate(home.x_min + 13, home.y_min + 8, home.z())))
		T.set_area(S.linked_area)
	S.initialize()
	TEST_ASSERT_EQUAL(S.transit_port, null, "The shuttle kept a transit vLevel that it no longer fits in.")
	qdel(S)
	home.remove(instant = TRUE)
	parking.remove(instant = TRUE)

// The place of a removed vLevel can be used again, also with another one above it
/datum/unit_test/vlevel_lifecycle/reuse/start()
	var/datum/virtual_z/first = map.addVLevel(30)
	var/datum/virtual_z/second = map.addVLevel(30)
	var/place = "[first.x_min],[first.y_min],[first.z()]"
	first.remove(instant = TRUE)
	var/datum/virtual_z/again = map.addVLevel(30)
	TEST_ASSERT_EQUAL("[again.x_min],[again.y_min],[again.z()]", place, "A new vLevel isn't put in the place of a removed one.")
	again.remove(instant = TRUE)
	second.remove(instant = TRUE)

// A deleted shuttle leaves no landing zone, encounter dock or vLevel behind
/datum/unit_test/vlevel_lifecycle/deleted_shuttle/start()
	var/datum/shuttle/S = make_shuttle()
	var/datum/virtual_z/home = S.linked_port.get_virtual_z()
	var/datum/virtual_z/vz = make_planet()
	var/obj/docking_port/landing_port = vz.get_shuttle_landing_zone(S, S.get_size())
	TEST_ASSERT(landing_port, "The shuttle found nowhere to land")
	var/datum/encounter/E = new
	E.v = map.addVLevel(60)
	var/datum/virtual_z/encounter_vz = E.v
	SSmapping.encounters += E
	var/obj/docking_port/encounter_port = E.get_shuttle_docking_port(S)
	TEST_ASSERT(encounter_port, "The shuttle found nowhere to dock")
	var/obj/docking_port/transit_port = S.set_transit_dock(generate_transit_area(S))
	var/datum/virtual_z/transit = transit_port.get_virtual_z()

	qdel(S)
	TEST_ASSERT(!(S in vz.shuttle_landing_zones), "The planet still has a landing zone for the shuttle")
	TEST_ASSERT(QDELETED(landing_port), "The planet still has the shuttle's docking port")
	TEST_ASSERT(!(S in E.shuttle_docking_ports), "The encounter still has a dock for the shuttle")
	TEST_ASSERT(QDELETED(encounter_port), "The encounter still has the shuttle's docking port")
	TEST_ASSERT_EQUAL(transit.linked_shuttle, null, "The transit vLevel still belongs to the shuttle.")
	home.remove(instant = TRUE)
	vz.remove(instant = TRUE)
	encounter_vz.remove(instant = TRUE)

// A landing zone that can't be made because its planet has no vLevel is thrown away without a runtime
/datum/unit_test/vlevel_lifecycle/failed_landing_zone/start()
	var/datum/shuttle/S = make_shuttle()
	var/datum/virtual_z/home = S.linked_port.get_virtual_z()
	var/datum/landing_zone/zone = new(S, new /datum/planet_type/desert)
	TEST_ASSERT(QDELETED(zone), "A landing zone was made on a planet without a vLevel")
	qdel(S)
	home.remove(instant = TRUE)
