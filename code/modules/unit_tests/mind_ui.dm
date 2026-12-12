// Tests for the mind UI framework, see code/_onclick/mindUI/_mindUI.dm

// Two persistent UIs sharing an ID overwrite each other in mind.activeUIs.
/datum/unit_test/mind_ui_unique_ids/start()
	var/list/seen = list()
	for (var/ui_type in subtypesof(/datum/mind_ui))
		var/datum/mind_ui/ui = ui_type
		var/ID = initial(ui.uniqueID)
		if (!ID)
			continue
		if (ispath(ui_type, /datum/mind_ui/window))
			fail("[ui_type] is a window but has the uniqueID \"[ID]\". Windows are found through mind.activeWindows, leave it null.")
			continue
		if (ID in seen)
			fail("[ui_type] and [seen[ID]] share the uniqueID \"[ID]\".")
			continue
		seen[ID] = ui_type

/datum/mind_ui/window/unit_test
	element_types_to_spawn = list(
		/obj/abstract/mind_ui_element/hoverable/unit_test_button,
		)
	sub_uis_to_spawn = list(
		/datum/mind_ui/unit_test_child,
		)
	var/force_close = FALSE
	var/refreshes = 0

/datum/mind_ui/window/unit_test/GetState(var/mob/user)
	return always_state

/datum/mind_ui/window/unit_test/ComputeStatus(var/mob/user)
	if (force_close)
		return UI_CLOSE
	return ..()

/datum/mind_ui/window/unit_test/Refresh()
	refreshes++
	..()

/datum/mind_ui/window/unit_test/single
	single_instance = TRUE

/datum/mind_ui/unit_test_child
	display_with_parent = TRUE
	element_types_to_spawn = list(
		/obj/abstract/mind_ui_element/unit_test_label,
		)

/obj/abstract/mind_ui_element/hoverable/unit_test_button

/obj/abstract/mind_ui_element/unit_test_label

/obj/item/unit_test_mind_ui_host
	var/last_action

/obj/item/unit_test_mind_ui_host/mind_ui_act(var/action, var/list/params, var/mob/user, var/datum/mind_ui/window/ui)
	last_action = action
	return TRUE

/datum/unit_test/mind_ui_window/start()
	var/mob/living/carbon/human/H = new(run_loc_bottom_left)
	var/datum/mind/M = new("mind_ui_unit_test")
	M.current = H
	H.mind = M
	var/obj/item/unit_test_mind_ui_host/host = new(run_loc_bottom_left)

	// Opening, and finding the window again
	var/datum/mind_ui/window/unit_test/W = M.OpenWindow(/datum/mind_ui/window/unit_test, host)
	if (!W)
		fail("OpenWindow() returned null.")
		return
	assert_eq(M.GetWindow(/datum/mind_ui/window/unit_test, host), W)
	assert_eq(M.OpenWindow(/datum/mind_ui/window/unit_test, host), W)
	assert_eq(M.activeWindows.len, 1)
	assert_eq(M.activeUIs.len, 0)
	if (!(W in mind_ui_windows_by_host[host]))
		fail("The window isn't registered on its host.")
	if (!W.active)
		fail("The window wasn't displayed.")
	if (!H.has_event(/event/moved, W, "OnTrackedMoved") || !host.has_event(/event/destroyed, W, "OnTrackedDestroyed"))
		fail("The window isn't listening to its user and host.")

	// Reaching children, elements and the host from anywhere in the tree
	var/datum/mind_ui/child = W.GetSubUI(/datum/mind_ui/unit_test_child)
	var/obj/abstract/mind_ui_element/label = W.GetElement(/obj/abstract/mind_ui_element/unit_test_label, TRUE)
	if (!child || !label)
		fail("GetSubUI() or GetElement() didn't find the child UI or its element.")
		return
	assert_eq(child.GetHost(), host)
	assert_eq(label.GetHost(), host)
	if (!child.active)
		fail("The child UI wasn't displayed with the window.")

	// Actions reach the host, and refresh the windows open on it
	var/refreshes = W.refreshes
	if (!label.Act("ping"))
		fail("Act() wasn't handled by the host.")
	assert_eq(host.last_action, "ping")
	assert_eq(W.refreshes, refreshes + 1)
	update_mind_uis(host)
	assert_eq(W.refreshes, refreshes + 2)

	// Adding and removing elements
	var/obj/abstract/mind_ui_element/added = W.AddElement(/obj/abstract/mind_ui_element/unit_test_label)
	if (!(added in W.elements) || added.invisibility)
		fail("AddElement() didn't add a visible element.")
	W.ClearElements()
	if (!added.gcDestroyed || W.elements.len != 1 || !W.failsafe)
		fail("ClearElements() didn't delete every element but the failsafe.")

	// A status of UI_CLOSE after the user moves closes and deletes the whole window
	W.force_close = TRUE
	H.forceMove(run_loc_top_right)
	if (!W.gcDestroyed)
		fail("The window stayed open after its status became UI_CLOSE.")
	if (!child.gcDestroyed || !label.gcDestroyed)
		fail("The child UI and its elements weren't deleted with the window.")
	assert_eq(M.activeWindows.len, 0)
	if (mind_ui_windows_by_host[host])
		fail("The host still lists the closed window.")
	if (H.has_event(/event/moved, W, "OnTrackedMoved"))
		fail("The user still has the closed window's event handler.")

	// Deleting the host closes its windows
	W = M.OpenWindow(/datum/mind_ui/window/unit_test, host)
	qdel(host)
	if (!W.gcDestroyed)
		fail("Deleting the host didn't close its window.")

	// single_instance windows close the others of their type
	var/obj/item/unit_test_mind_ui_host/host_a = new(run_loc_bottom_left)
	var/obj/item/unit_test_mind_ui_host/host_b = new(run_loc_bottom_left)
	var/datum/mind_ui/window/unit_test/single/A = M.OpenWindow(/datum/mind_ui/window/unit_test/single, host_a)
	var/datum/mind_ui/window/unit_test/single/B = M.OpenWindow(/datum/mind_ui/window/unit_test/single, host_b)
	if (!A.gcDestroyed || B.gcDestroyed)
		fail("Opening a single_instance window didn't replace the other one.")

	// Logging out closes every window
	var/datum/mind_ui/window/unit_test/other = M.OpenWindow(/datum/mind_ui/window/unit_test, host_a)
	M.RemoveAllUIs()
	if (!B.gcDestroyed || !other.gcDestroyed)
		fail("RemoveAllUIs() didn't close the windows.")
	assert_eq(M.activeWindows.len, 0)

	M.current = null
	H.mind = null

// Where screen_locs and the mouse put things on a screen, which dragging elements needs to measure how far they moved
/datum/unit_test/mind_ui_screen_locs/start()
	assert_eq(mind_ui_anchor_pixels("LEFT", 15), 0)
	assert_eq(mind_ui_anchor_pixels("WEST+2", 15), 2 * WORLD_ICON_SIZE)
	assert_eq(mind_ui_anchor_pixels("RIGHT", 15), 14 * WORLD_ICON_SIZE)
	assert_eq(mind_ui_anchor_pixels("EAST-1", 15), 13 * WORLD_ICON_SIZE)
	assert_eq(mind_ui_anchor_pixels("TOP-2", 15), 12 * WORLD_ICON_SIZE)
	assert_eq(mind_ui_anchor_pixels("BOTTOM+1", 15), WORLD_ICON_SIZE)
	assert_eq(mind_ui_anchor_pixels("CENTER", 15), 7 * WORLD_ICON_SIZE)
	assert_eq(mind_ui_anchor_pixels("CENTER-5", 15), 2 * WORLD_ICON_SIZE)
	assert_eq(mind_ui_anchor_pixels("CENTER+1", 20), 10.5 * WORLD_ICON_SIZE)
	assert_eq(mind_ui_anchor_pixels("8", 15), 7 * WORLD_ICON_SIZE)
	if (!isnull(mind_ui_anchor_pixels("MIDDLE", 15)))
		fail("\"MIDDLE\" was read as an anchor.")

	var/list/where = mind_ui_screen_loc_pixels("CENTER-5:12,CENTER-2:3", list(15, 15))
	if (!where)
		fail("\"CENTER-5:12,CENTER-2:3\" couldn't be read.")
	else
		assert_eq(where[1], 2 * WORLD_ICON_SIZE + 12)
		assert_eq(where[2], 5 * WORLD_ICON_SIZE + 3)
	// how mouse parameters give it
	where = mind_ui_screen_loc_pixels("mapwindow.map:8:16,9:1", list(15, 15))
	if (!where)
		fail("\"mapwindow.map:8:16,9:1\" couldn't be read.")
	else
		assert_eq(where[1], 7 * WORLD_ICON_SIZE + 16)
		assert_eq(where[2], 8 * WORLD_ICON_SIZE + 1)
	if (mind_ui_screen_loc_pixels("CENTER", list(15, 15)))
		fail("A screen_loc without its y was read.")
