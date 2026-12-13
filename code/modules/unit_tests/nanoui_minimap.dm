// A generated minimap PNG always spans MAX_ICON_DIMENSION / ICON_SIZE tiles
// from the bottom-left corner, whatever world.maxx/maxy are, so the NanoUI map
// has to size the picture from that and not from the world. The server sends
// the span as config.minimapTiles; the client reads it for #uiMapImage.

/datum/unit_test/nanoui_minimap
	var/const/callbacks_file = "nano/js/nano_base_callbacks.js"

/datum/unit_test/nanoui_minimap/start()
	test_config_span()
	test_client_uses_span()

/datum/unit_test/nanoui_minimap/proc/test_config_span()
	var/mob/user = allocate(/mob)
	var/datum/nanoui/ui = allocate(/datum/nanoui, user, user, "unit_test_minimap", "atmos_control.tmpl", "Unit test")

	// generateMiniMap() draws every tile, ICON_SIZE pixels wide, onto this picture
	var/icon/minimap_base = icon('html/mapbase2000.png')
	var/expected = minimap_base.Width() / ICON_SIZE
	var/list/config = ui.get_config_data()

	TEST_ASSERT("minimapTiles" in config, "get_config_data() does not send minimapTiles")
	TEST_ASSERT_EQUAL(config["minimapTiles"], expected, "minimapTiles is not the number of tiles a minimap picture spans.")

// The picture must be sized from minimapTiles. Sizing it from worldmaxx/worldmaxy
// is the bug: it squeezes the station into the top-left of smaller worlds.
/datum/unit_test/nanoui_minimap/proc/test_client_uses_span()
	var/source = file2text(callbacks_file)
	TEST_ASSERT(source, "could not read [callbacks_file]")

	var/list/lines = splittext(source, "\n")
	var/found_width = FALSE
	var/found_height = FALSE
	for (var/line in lines)
		if (!findtext(line, "#uiMapImage"))
			continue
		if (findtext(line, "'width'"))
			found_width = TRUE
			if (!findtext(line, "minimapTiles"))
				TEST_FAIL("#uiMapImage width is not taken from minimapTiles: [trim(line)]")
		if (findtext(line, "'height'"))
			found_height = TRUE
			if (!findtext(line, "minimapTiles"))
				TEST_FAIL("#uiMapImage height is not taken from minimapTiles: [trim(line)]")

	if (!found_width || !found_height)
		TEST_FAIL("Did not find the #uiMapImage width/height lines in [callbacks_file]; the test would prove nothing.")
