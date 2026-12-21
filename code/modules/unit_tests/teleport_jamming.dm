// Areas and vLevels can both jam teleportation. A place is as jammed as the stronger of the two.

/area/unit_test_jammed
	name = "teleport jamming test area"
	jammed = 1

/area/unit_test_jammed/super
	jammed = SUPER_JAMMED

/datum/unit_test/teleport_jamming
	abstract_type = /datum/unit_test/teleport_jamming

// The middle of a small vLevel of the tests' own, made once and shared. Its settings are the test's to change, which
// the test area's vLevel's aren't. That is outside the test area, so everything put there must be allocate()d.
/datum/unit_test/teleport_jamming/proc/test_turf()
	var/global/datum/virtual_z/made
	if(!made)
		made = map.addVLevel(40)
	made.teleJammed = VZ_TELEPORTATION_ALLOWED
	return locate(made.x_min + 20, made.y_min + 20, made.z())

// Applying a vLevel's settings leaves the areas on it as jammed as they were declared
/datum/unit_test/teleport_jamming/areas_keep_their_jam
	uses_test_area = FALSE

/datum/unit_test/teleport_jamming/areas_keep_their_jam/start()
	for(var/area/A in areas)
		if(A.jammed < initial(A.jammed))
			TEST_FAIL("[A.type] is only jammed [A.jammed], not the [initial(A.jammed)] it declares")

	var/turf/T = test_turf()
	var/datum/virtual_z/vz = T.get_virtual_z()
	var/area/old_area = T.loc
	var/list/levels = list(
		"allowed" = VZ_TELEPORTATION_ALLOWED,
		"expensive" = VZ_TELEPORTATION_EXPENSIVE,
		"forbidden" = VZ_TELEPORTATION_FORBIDDEN,
		)
	// For each setting of the vLevel, how jammed an area that declares 0, 1 and 2 is
	var/list/expected = list("allowed" = list(0, 1, 2), "expensive" = list(1, 1, 2), "forbidden" = list(2, 2, 2))
	var/list/expected_ignoring_expensive = list("allowed" = list(0, 1, 2), "expensive" = list(0, 1, 2), "forbidden" = list(2, 2, 2))
	var/list/test_areas = list(old_area, new /area/unit_test_jammed, new /area/unit_test_jammed/super)
	for(var/i in 1 to test_areas.len)
		var/area/A = test_areas[i]
		T.set_area(A)
		vz.initialize_turfs()
		for(var/level in levels)
			vz.teleJammed = levels[level]
			vz.update_settings()
			TEST_ASSERT_EQUAL(A.jammed, i - 1, "Making teleportation [level] on the vLevel changed what [A.type] declares.")
			TEST_ASSERT_EQUAL(teleport_jam_level(T), expected[level][i], "Wrong jam in [A.type] with teleportation [level] on the vLevel.")
			TEST_ASSERT_EQUAL(teleport_jam_level(T, TRUE), expected_ignoring_expensive[level][i], "Wrong jam in [A.type] with teleportation [level] on the vLevel, for a device that works on planets.")
	T.set_area(old_area)
	vz.areas -= test_areas

// A bluespace crystal thrown at someone moves them, unless teleportation is forbidden there
/datum/unit_test/teleport_jamming/thrown_crystal/start()
	var/turf/T = test_turf()
	var/datum/virtual_z/vz = T.get_virtual_z()
	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human, T)

	vz.teleJammed = VZ_TELEPORTATION_FORBIDDEN
	throw_crystal(H)
	TEST_ASSERT_EQUAL(H.loc, T, "A thrown bluespace crystal moved its target where teleportation is forbidden.")

	for(var/setting in list(VZ_TELEPORTATION_ALLOWED, VZ_TELEPORTATION_EXPENSIVE))
		vz.teleJammed = setting
		H.forceMove(T)
		for(var/i in 1 to 5) // It can land back where it was
			throw_crystal(H)
			if(H.loc != T)
				break
		TEST_ASSERT_NOTEQUAL(H.loc, T, "Thrown bluespace crystals never moved their target with teleJammed at [setting].")

/datum/unit_test/teleport_jamming/thrown_crystal/proc/throw_crystal(mob/living/target)
	var/obj/item/bluespace_crystal/crystal = allocate(/obj/item/bluespace_crystal, get_turf(target))
	crystal.throw_impact(target)

// do_teleport() says whether it worked, and the teleporter only hurts those it did send to an unstable vLevel
/datum/unit_test/teleport_jamming/refused_teleport/start()
	var/turf/T = test_turf()
	var/datum/virtual_z/vz = T.get_virtual_z()
	vz.teleJammed = VZ_TELEPORTATION_EXPENSIVE

	var/turf/start = get_test_turf(1, 1)
	var/obj/machinery/teleport/hub/hub = allocate(/obj/machinery/teleport/hub, start)
	allocate(/obj/machinery/teleport/station, get_test_turf(2, 1))
	var/obj/machinery/computer/teleporter/computer = allocate(/obj/machinery/computer/teleporter, get_test_turf(3, 1))
	computer.locked = allocate(/obj/item/beacon, T)
	TEST_ASSERT_EQUAL(hub.get_target_lock(), computer.locked, "The teleporter is not locked on to the beacon.")

	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human, start)
	var/obj/item/weapon/disk/nuclear/disk = allocate(/obj/item/weapon/disk/nuclear, H)
	for(var/i in 1 to 20) // The damage is random
		hub.teleport(H)
	TEST_ASSERT_EQUAL(H.loc, start, "Someone holding the nuclear authentication disk was teleported.")
	TEST_ASSERT_EQUAL(H.getCloneLoss(), 0, "The teleporter hurt someone it didn't teleport.")
	TEST_ASSERT(!do_teleport(H, T), "do_teleport() claims to have teleported someone it refused.")

	disk.forceMove(start)
	for(var/i in 1 to 20)
		H.forceMove(start)
		hub.teleport(H)
		TEST_ASSERT_EQUAL(H.loc, T, "The teleporter didn't send someone to the beacon.")
	TEST_ASSERT(H.getCloneLoss() > 0, "The teleporter never hurt anyone it sent to an unstable vLevel.")
	TEST_ASSERT(do_teleport(H, start), "do_teleport() claims not to have teleported someone it did.")

// Central command's restrictions apply to its own vLevel, not to whatever else is on its z-level
/datum/unit_test/teleport_jamming/centcomm_vlevel/start()
	var/turf/T = test_turf()
	var/datum/virtual_z/vz = T.get_virtual_z()
	TEST_ASSERT(!map.is_centcomm(null), "No vLevel counts as central command's.")
	TEST_ASSERT(map.is_centcomm(map.getVLevel(map.zCentcomm)), "Central command's own vLevel doesn't count as its.")
	TEST_ASSERT(!map.is_centcomm(vz), "A new vLevel counts as central command's.")
	var/obj/item/weapon/storage/backpack/holding/bag = allocate(/obj/item/weapon/storage/backpack/holding, get_test_turf(1, 1))
	var/obj/item/weapon/storage/box/box = allocate(/obj/item/weapon/storage/box, get_test_turf(1, 1))
	bag.forceMove(box)
	var/old_z = map.zCentcomm
	map.zCentcomm = T.z
	var/sent = do_teleport(box, T)
	var/obj/item/beacon/beacon = allocate(/obj/item/beacon, T)
	var/obj/machinery/computer/teleporter/computer = allocate(/obj/machinery/computer/teleporter, get_test_turf(2, 1))
	var/list/destinations = computer.get_avail_dests()
	var/listed = FALSE
	for(var/destination in destinations)
		if(destinations[destination] == beacon)
			listed = TRUE
	map.zCentcomm = old_z
	TEST_ASSERT(sent, "A bag of holding couldn't be teleported to a vLevel that shares a z-level number with central command.")
	TEST_ASSERT(listed, "The teleporter doesn't list a beacon on a vLevel that shares a z-level number with central command.")

// An uncalibrated RCS sends crates to a space vLevel that allows it, well inside its edges
/datum/unit_test/teleport_jamming/random_rcs/start()
	var/turf/T = test_turf()
	var/datum/virtual_z/vz = T.get_virtual_z()
	var/obj/item/weapon/rcs/rcs = allocate(/obj/item/weapon/rcs)
	for(var/i in 1 to 20)
		var/turf/target = rcs.get_random_target()
		TEST_ASSERT_NOTNULL(target, "An uncalibrated RCS found nowhere to send a crate.")
		var/datum/virtual_z/target_vz = target.get_virtual_z()
		TEST_ASSERT_EQUAL(target_vz?.level_type, VZ_SPACE, "An uncalibrated RCS picked [target_vz?.name], which isn't in space.")
		TEST_ASSERT_NOTEQUAL(target_vz.teleJammed, VZ_TELEPORTATION_FORBIDDEN, "An uncalibrated RCS picked [target_vz.name], where teleportation is forbidden.")
	vz.teleJammed = VZ_TELEPORTATION_FORBIDDEN
	for(var/i in 1 to 20)
		var/turf/target = rcs.get_random_target()
		TEST_ASSERT(!target || target.get_virtual_z() != vz, "An uncalibrated RCS picked a vLevel where teleportation is forbidden.")
	vz.teleJammed = VZ_TELEPORTATION_EXPENSIVE
	vz.planet = allocate(/datum/planet_type/beach)
	var/picked_planet = FALSE
	for(var/i in 1 to 20)
		var/turf/target = rcs.get_random_target()
		if(target?.get_virtual_z() == vz)
			picked_planet = TRUE
	vz.planet = null
	TEST_ASSERT(!picked_planet, "An uncalibrated RCS picked a planet that is still being generated.")
