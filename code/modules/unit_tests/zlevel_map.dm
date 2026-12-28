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

/mob/dead/observer/unit_test_admin/check_rights(rights_required)
	return TRUE

// The Level Manager shows the map to an admin's ghost, not to the body whose mind it shares
/datum/unit_test/zlevel_map/admin_ghost/start()
	var/mob/living/carbon/human/body = allocate(/mob/living/carbon/human)
	var/datum/mind/M = new("unit test") // Not allocated: a mind must not be qdel()ed
	M.current = body
	body.mind = M
	var/mob/dead/observer/unit_test_admin/ghost = allocate(/mob/dead/observer/unit_test_admin, body)
	TEST_ASSERT_EQUAL(ghost.mind, M, "The ghost doesn't have its body's mind, so this test proves nothing.")
	var/datum/virtual_z/V = map.addVLevel(20)
	var/datum/zLevel/Z = V.parent_z
	ghost.forceMove(locate(V.x_min + 10, V.y_min + 10, V.z()))

	var/datum/level_manager/manager = allocate(/datum/level_manager, ghost)
	usr = ghost
	manager.handle_act("show_map", list("ref" = "\ref[Z]"))
	var/datum/mind_ui/window/zlevel_map/W = M.GetWindow(/datum/mind_ui/window/zlevel_map, Z)
	TEST_ASSERT_NOTNULL(W, "The map didn't open for an admin's ghost.")
	TEST_ASSERT_EQUAL(W.GetUser(), ghost, "The map isn't shown to the ghost.")
	var/obj/abstract/mind_ui_element/hoverable/virtual_z_display/D = get_displays(W)[V]
	TEST_ASSERT(findtext(D.tooltip_title, "You are here"), "The map doesn't mark the vLevel that the ghost is on.")

	// The mark follows the ghost while the map is open
	ghost.forceMove(get_turf(body))
	D = get_displays(W)[V]
	TEST_ASSERT(!findtext(D.tooltip_title, "You are here"), "The map still marks the vLevel that the ghost left.")
	manager.handle_act("jump", list("ref" = "\ref[V]"))
	D = get_displays(W)[V]
	TEST_ASSERT(findtext(D.tooltip_title, "You are here"), "The map doesn't mark the vLevel that the ghost jumped to.")

	manager.handle_act("show_map", list("ref" = "\ref[Z]"))
	TEST_ASSERT(W.gcDestroyed, "Asking for the open map again didn't close it.")

// A dead pAI's ghost has no mind, which is what windows belong to
/datum/unit_test/zlevel_map/mindless_admin_ghost/start()
	var/mob/dead/observer/unit_test_admin/ghost = allocate(/mob/dead/observer/unit_test_admin)
	TEST_ASSERT_NULL(ghost.mind, "The ghost has a mind, so this test proves nothing.")
	var/datum/virtual_z/V = map.addVLevel(20)
	var/datum/zLevel/Z = V.parent_z
	var/datum/level_manager/manager = allocate(/datum/level_manager, ghost)
	usr = ghost
	manager.handle_act("show_map", list("ref" = "\ref[Z]"))
	var/datum/mind_ui/window/zlevel_map/W = ghost.mind?.GetWindow(/datum/mind_ui/window/zlevel_map, Z, viewer = ghost)
	TEST_ASSERT_NOTNULL(W, "The map didn't open for an admin's ghost without a mind.")

	manager.handle_act("show_map", list("ref" = "\ref[Z]"))
	TEST_ASSERT(W.gcDestroyed, "Asking for the open map again didn't close it.")
