// The map of a z-level's vLevels that admins open from the Level Manager, see code/_onclick/mindUI/zLevel.dm
/datum/mind_ui/window/zlevel_map/unit_test

/datum/mind_ui/window/zlevel_map/unit_test/GetState(var/mob/user)
	return always_state

/datum/unit_test/zlevel_map/proc/get_displays(datum/mind_ui/window/W)
	var/list/displays = list()
	for(var/obj/abstract/mind_ui_element/hoverable/virtual_z_display/D in W.elements)
		displays[D.v] = D
	return displays

/datum/unit_test/zlevel_map/start()
	// Inside a locker, the user has no coordinates of their own
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human, allocate(/obj/structure/closet))
	var/datum/mind/M = new("unit test") // Not allocated: a mind must not be qdel()ed
	M.current = user
	var/turf/T = get_turf(user)
	var/datum/virtual_z/here = T.v
	var/datum/zLevel/Z = map.zLevels[T.z]

	var/datum/mind_ui/window/zlevel_map/unit_test/W = M.OpenWindow(/datum/mind_ui/window/zlevel_map/unit_test, Z)
	TEST_ASSERT_NOTNULL(W, "The map didn't open.")
	var/list/before = get_displays(W)
	TEST_ASSERT_EQUAL(before.len, Z.virtual_z_levels.len, "The map doesn't show every vLevel.")
	var/obj/abstract/mind_ui_element/hoverable/virtual_z_display/D = before[here]
	TEST_ASSERT(findtext(D.tooltip_title, "You are here"), "The map doesn't mark the vLevel of a user inside a locker.")
	W.Close()

	// A vLevel made while the map is open shows up on it
	var/datum/virtual_z/first = map.addVLevel(20)
	W = M.OpenWindow(/datum/mind_ui/window/zlevel_map/unit_test, first.parent_z)
	var/datum/virtual_z/second = map.addVLevel(20)
	if(second.parent_z != first.parent_z) // The first took the last room on its z-level, so try again on the next one
		W.Close()
		first = second
		W = M.OpenWindow(/datum/mind_ui/window/zlevel_map/unit_test, first.parent_z)
		second = map.addVLevel(20)
	TEST_ASSERT_EQUAL(second.parent_z, first.parent_z, "Two small vLevels aren't packed onto the same z-level.")
	sleep(3)
	TEST_ASSERT(get_displays(W)[second], "The open map doesn't show a new vLevel.")
	W.Close()
