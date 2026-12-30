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
			TEST_FAIL("[ui_type] is a window but has the uniqueID \"[ID]\". Windows are found through mind.activeWindows, leave it null.")
			continue
		if (ID in seen)
			TEST_FAIL("[ui_type] and [seen[ID]] share the uniqueID \"[ID]\".")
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
	var/mob/living/carbon/human/H = EASY_ALLOCATE()
	var/datum/mind/M = new("mind_ui_unit_test") // Not allocate()d: minds must never be deleted
	M.current = H
	H.mind = M
	var/obj/item/unit_test_mind_ui_host/host = EASY_ALLOCATE()

	// Opening, and finding the window again
	var/datum/mind_ui/window/unit_test/W = M.OpenWindow(/datum/mind_ui/window/unit_test, host)
	TEST_ASSERT_NOTNULL(W, "OpenWindow() returned null")
	TEST_ASSERT_EQUAL(M.GetWindow(/datum/mind_ui/window/unit_test, host), W, "GetWindow() did not find the open window.")
	TEST_ASSERT_EQUAL(M.OpenWindow(/datum/mind_ui/window/unit_test, host), W, "Opening the same window again did not return the open one.")
	TEST_ASSERT_EQUAL(M.activeWindows.len, 1, "Opening the same window twice did not leave exactly one window.")
	TEST_ASSERT_EQUAL(M.activeUIs.len, 0, "A window was registered as a persistent UI.")
	if (!(W in mind_ui_windows_by_host[host]))
		TEST_FAIL("The window isn't registered on its host.")
	if (!W.active)
		TEST_FAIL("The window wasn't displayed.")
	if (!H.has_event(/event/moved, W, "OnTrackedMoved") || !host.has_event(/event/destroyed, W, "OnTrackedDestroyed"))
		TEST_FAIL("The window isn't listening to its user and host.")

	// Reaching children, elements and the host from anywhere in the tree
	var/datum/mind_ui/child = W.GetSubUI(/datum/mind_ui/unit_test_child)
	var/obj/abstract/mind_ui_element/label = W.GetElement(/obj/abstract/mind_ui_element/unit_test_label, TRUE)
	TEST_ASSERT(child && label, "GetSubUI() or GetElement() didn't find the child UI or its element")
	TEST_ASSERT_EQUAL(child.GetHost(), host, "A child UI does not find the window's host.")
	TEST_ASSERT_EQUAL(label.GetHost(), host, "An element of a child UI does not find the window's host.")
	if (!child.active)
		TEST_FAIL("The child UI wasn't displayed with the window.")

	// Actions reach the host, and refresh the windows open on it
	var/refreshes = W.refreshes
	if (!label.Act("ping"))
		TEST_FAIL("Act() wasn't handled by the host.")
	TEST_ASSERT_EQUAL(host.last_action, "ping", "The host did not receive the action.")
	TEST_ASSERT_EQUAL(W.refreshes, refreshes + 1, "An action did not refresh the window once.")
	update_mind_uis(host)
	TEST_ASSERT_EQUAL(W.refreshes, refreshes + 2, "update_mind_uis() did not refresh the host's window once.")

	// Adding and removing elements
	var/obj/abstract/mind_ui_element/added = W.AddElement(/obj/abstract/mind_ui_element/unit_test_label)
	if (!(added in W.elements) || added.invisibility)
		TEST_FAIL("AddElement() didn't add a visible element.")
	W.ClearElements()
	if (!added.gcDestroyed || W.elements.len != 1 || !W.failsafe)
		TEST_FAIL("ClearElements() didn't delete every element but the failsafe.")

	// A status of UI_CLOSE after the user moves closes and deletes the whole window
	W.force_close = TRUE
	H.forceMove(run_loc_top_right)
	if (!W.gcDestroyed)
		TEST_FAIL("The window stayed open after its status became UI_CLOSE.")
	if (!child.gcDestroyed || !label.gcDestroyed)
		TEST_FAIL("The child UI and its elements weren't deleted with the window.")
	if (M.activeWindows.len)
		TEST_FAIL("The mind still lists [M.activeWindows.len] window(s) after the only one closed.")
	if (mind_ui_windows_by_host[host])
		TEST_FAIL("The host still lists the closed window.")
	if (H.has_event(/event/moved, W, "OnTrackedMoved"))
		TEST_FAIL("The user still has the closed window's event handler.")

	// Deleting the host closes its windows
	W = M.OpenWindow(/datum/mind_ui/window/unit_test, host)
	qdel(host)
	if (!W.gcDestroyed)
		TEST_FAIL("Deleting the host didn't close its window.")

	// single_instance windows close the others of their type
	var/obj/item/unit_test_mind_ui_host/host_a = EASY_ALLOCATE()
	var/obj/item/unit_test_mind_ui_host/host_b = EASY_ALLOCATE()
	var/datum/mind_ui/window/unit_test/single/A = M.OpenWindow(/datum/mind_ui/window/unit_test/single, host_a)
	var/datum/mind_ui/window/unit_test/single/B = M.OpenWindow(/datum/mind_ui/window/unit_test/single, host_b)
	if (!A.gcDestroyed || B.gcDestroyed)
		TEST_FAIL("Opening a single_instance window didn't replace the other one.")

	// Logging out closes every window
	var/datum/mind_ui/window/unit_test/other = M.OpenWindow(/datum/mind_ui/window/unit_test, host_a)
	M.RemoveAllUIs()
	if (!B.gcDestroyed || !other.gcDestroyed)
		TEST_FAIL("RemoveAllUIs() didn't close the windows.")
	if (M.activeWindows.len)
		TEST_FAIL("The mind still lists [M.activeWindows.len] window(s) after RemoveAllUIs().")

	M.current = null
	H.mind = null

// Stands in for a client, which unit tests don't have
/datum/unit_test_cursor_client
	var/mouse_pointer_icon = "item"

/proc/unit_test_hovered_button(var/datum/mind_ui/window/W, var/datum/unit_test_cursor_client/C)
	var/obj/abstract/mind_ui_element/hoverable/button = W.AddElement(/obj/abstract/mind_ui_element/hoverable/unit_test_button)
	button.hovering = TRUE
	button.cursor_client = C
	button.previous_cursor = "own"
	button.item_cursor = "item"
	return button

// An element that shows the held item as the mouse cursor gives the player's own cursor back once it isn't hovered anymore
/datum/unit_test/mind_ui_item_cursor/start()
	var/mob/living/carbon/human/H = EASY_ALLOCATE() // without a client, like a body its player just left
	var/datum/mind/M = new("mind_ui_unit_test") // Not allocate()d: minds must never be deleted
	M.current = H
	H.mind = M
	var/obj/item/unit_test_mind_ui_host/host = EASY_ALLOCATE()
	var/datum/mind_ui/window/unit_test/W = M.OpenWindow(/datum/mind_ui/window/unit_test, host)
	TEST_ASSERT_NOTNULL(W, "OpenWindow() returned null")

	var/datum/unit_test_cursor_client/C = new
	var/obj/abstract/mind_ui_element/hoverable/button = unit_test_hovered_button(W, C)
	button.MouseExited()
	TEST_ASSERT_EQUAL(C.mouse_pointer_icon, "own", "The cursor stayed the item after the mouse left.")

	// BYOND sends no MouseExited() when the mouse button is pressed on the element and released over something else
	C = new
	button = unit_test_hovered_button(W, C)
	button.MouseDrop(host)
	TEST_ASSERT_EQUAL(C.mouse_pointer_icon, "own", "The cursor stayed the item after a drag that ended off the element.")
	TEST_ASSERT(!button.hovering, "The element is still hovered after a drag that ended off it")

	// Another cursor set while the element was hovered isn't ours to replace
	C = new
	button = unit_test_hovered_button(W, C)
	C.mouse_pointer_icon = "other"
	button.MouseExited()
	TEST_ASSERT_EQUAL(C.mouse_pointer_icon, "other", "A cursor set by something else was replaced.")

	// Leaving the body closes the window
	C = new
	button = unit_test_hovered_button(W, C)
	W.Close()
	TEST_ASSERT_EQUAL(C.mouse_pointer_icon, "own", "The cursor stayed the item after the window closed.")
	TEST_ASSERT(isnull(button.cursor_client), "The deleted element still holds on to the client")

	M.current = null
	H.mind = null

// Where screen_locs and the mouse put things on a screen, which dragging elements needs to measure how far they moved
/datum/unit_test/mind_ui_screen_locs/start()
	TEST_ASSERT_EQUAL(mind_ui_anchor_pixels("LEFT", 15), 0, "\"LEFT\" on a 15-tile screen")
	TEST_ASSERT_EQUAL(mind_ui_anchor_pixels("WEST+2", 15), 2 * WORLD_ICON_SIZE, "\"WEST+2\" on a 15-tile screen")
	TEST_ASSERT_EQUAL(mind_ui_anchor_pixels("RIGHT", 15), 14 * WORLD_ICON_SIZE, "\"RIGHT\" on a 15-tile screen")
	TEST_ASSERT_EQUAL(mind_ui_anchor_pixels("EAST-1", 15), 13 * WORLD_ICON_SIZE, "\"EAST-1\" on a 15-tile screen")
	TEST_ASSERT_EQUAL(mind_ui_anchor_pixels("TOP-2", 15), 12 * WORLD_ICON_SIZE, "\"TOP-2\" on a 15-tile screen")
	TEST_ASSERT_EQUAL(mind_ui_anchor_pixels("BOTTOM+1", 15), WORLD_ICON_SIZE, "\"BOTTOM+1\" on a 15-tile screen")
	TEST_ASSERT_EQUAL(mind_ui_anchor_pixels("CENTER", 15), 7 * WORLD_ICON_SIZE, "\"CENTER\" on a 15-tile screen")
	TEST_ASSERT_EQUAL(mind_ui_anchor_pixels("CENTER-5", 15), 2 * WORLD_ICON_SIZE, "\"CENTER-5\" on a 15-tile screen")
	TEST_ASSERT_EQUAL(mind_ui_anchor_pixels("CENTER+1", 20), 10.5 * WORLD_ICON_SIZE, "\"CENTER+1\" on a 20-tile screen")
	TEST_ASSERT_EQUAL(mind_ui_anchor_pixels("8", 15), 7 * WORLD_ICON_SIZE, "\"8\" on a 15-tile screen")
	if (!isnull(mind_ui_anchor_pixels("MIDDLE", 15)))
		TEST_FAIL("\"MIDDLE\" was read as an anchor.")

	var/list/where = mind_ui_screen_loc_pixels("CENTER-5:12,CENTER-2:3", list(15, 15))
	if (!where)
		TEST_FAIL("\"CENTER-5:12,CENTER-2:3\" couldn't be read.")
	else
		TEST_ASSERT_EQUAL(where[1], 2 * WORLD_ICON_SIZE + 12, "The x of \"CENTER-5:12,CENTER-2:3\" is wrong.")
		TEST_ASSERT_EQUAL(where[2], 5 * WORLD_ICON_SIZE + 3, "The y of \"CENTER-5:12,CENTER-2:3\" is wrong.")
	// how mouse parameters give it
	where = mind_ui_screen_loc_pixels("mapwindow.map:8:16,9:1", list(15, 15))
	if (!where)
		TEST_FAIL("\"mapwindow.map:8:16,9:1\" couldn't be read.")
	else
		TEST_ASSERT_EQUAL(where[1], 7 * WORLD_ICON_SIZE + 16, "The x of the mouse's \"mapwindow.map:8:16,9:1\" is wrong.")
		TEST_ASSERT_EQUAL(where[2], 8 * WORLD_ICON_SIZE + 1, "The y of the mouse's \"mapwindow.map:8:16,9:1\" is wrong.")
	if (mind_ui_screen_loc_pixels("CENTER", list(15, 15)))
		TEST_FAIL("A screen_loc without its y was read.")
