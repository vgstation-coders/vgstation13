// vLevels with no player on them pause, and SSmob skips the mobs on them. No client is connected during the tests, so
// they set a level's last_occupied, which SSmob.update_vlevels() gets from the clients.
/datum/unit_test/mob_pausing
	abstract_type = /datum/unit_test/mob_pausing

// A small vLevel of the tests' own, made once and shared, since a vLevel can't be deleted. It has no players.
/datum/unit_test/mob_pausing/proc/test_vlevel()
	var/global/datum/virtual_z/made
	if(!made)
		made = map.addVLevel(30)
	made.last_occupied = null
	made.status_override = null
	made.update_status()
	return made

// Well clear of the level's edges, where space would carry a mob off
/datum/unit_test/mob_pausing/proc/test_turf(datum/virtual_z/V)
	return locate(V.x_min + 15, V.y_min + 15, V.z())

// Whether a mob is paused depends on where it is now, not on where it was when a player came or went
/datum/unit_test/mob_pausing/mobs_follow_their_level/start()
	var/datum/virtual_z/V = test_vlevel()
	TEST_ASSERT(!V.active, "A new vLevel runs before any player has been there.")

	var/mob/living/M = allocate(/mob/living/simple_animal/mouse, test_turf(V))
	TEST_ASSERT(SSmob.is_paused(M), "A mob made on an empty vLevel isn't paused.")

	M.forceMove(get_test_centre())
	TEST_ASSERT(!SSmob.is_paused(M), "A mob taken from an empty vLevel to the station stays paused.")
	M.forceMove(test_turf(V))
	TEST_ASSERT(SSmob.is_paused(M), "A mob brought to an empty vLevel isn't paused.")

	V.last_occupied = world.time
	SSmob.update_vlevels()
	TEST_ASSERT(V.active, "A vLevel with a player on it is paused.")
	TEST_ASSERT(!SSmob.is_paused(M), "A mob on a vLevel with a player on it is paused.")

	V.last_occupied = world.time - VZ_PAUSE_DELAY
	SSmob.update_vlevels()
	TEST_ASSERT(!V.active, "A vLevel still runs long after its last player left.")
	TEST_ASSERT(SSmob.is_paused(M), "A mob isn't paused long after the last player left its vLevel.")

// The Level Manager can run an empty vLevel or pause an occupied one, until the level would have that status anyway
/datum/unit_test/mob_pausing/admin_status
	uses_test_area = FALSE

/datum/unit_test/mob_pausing/admin_status/start()
	var/datum/virtual_z/V = test_vlevel()
	V.set_status(TRUE)
	SSmob.update_vlevels()
	TEST_ASSERT(V.active, "An empty vLevel an admin activated paused itself.")
	V.set_status(FALSE)
	SSmob.update_vlevels()
	TEST_ASSERT(!V.active, "An admin couldn't pause a vLevel again.")

	V.last_occupied = world.time
	SSmob.update_vlevels()
	V.set_status(FALSE)
	SSmob.update_vlevels()
	TEST_ASSERT(!V.active, "An occupied vLevel an admin paused started itself again.")

	V.last_occupied = null // Its players leave
	SSmob.update_vlevels()
	V.last_occupied = world.time // And others visit
	SSmob.update_vlevels()
	TEST_ASSERT(V.active, "A vLevel an admin paused earlier doesn't wake for its next visitors.")

// The levels the map is built on never pause, whatever their ids are, and every other level can
/datum/unit_test/mob_pausing/base_levels
	uses_test_area = FALSE

/datum/unit_test/mob_pausing/base_levels/start()
	SSmob.update_vlevels()
	for(var/datum/virtual_z/V in map.getAllVLevels())
		// The Odyssey maps pack their ground level and centcomm in with the rest
		var/base = !istype(V.parent_z, /datum/zLevel/dynamic) || V.name == "Nanotrasen Outpost" || V.name == "Map Element: central command"
		if(!base)
			TEST_ASSERT(V.can_pause(), "vLevel [V.id] ([V.name]) can't pause.")
			continue
		TEST_ASSERT(!V.can_pause(), "The base level [V.name] can pause.")
		V.set_status(FALSE)
		TEST_ASSERT(V.active, "The base level [V.name] is paused.")
