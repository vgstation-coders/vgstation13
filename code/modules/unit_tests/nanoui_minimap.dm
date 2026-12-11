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
	var/mob/user = new()
	var/datum/nanoui/ui = new(user, user, "unit_test_minimap", "atmos_control.tmpl", "Unit test")

	var/expected = MAX_ICON_DIMENSION / ICON_SIZE
	var/list/config = ui.get_config_data()

	if (!("minimapTiles" in config))
		fail("get_config_data() does not send minimapTiles.")
	else if (config["minimapTiles"] != expected)
		fail("minimapTiles is [config["minimapTiles"]], expected MAX_ICON_DIMENSION / ICON_SIZE = [expected].")

	if (expected <= 0 || expected != round(expected))
		fail("MAX_ICON_DIMENSION / ICON_SIZE is not a positive whole number of tiles ([expected]).")

	qdel(ui)
	qdel(user)

// The picture must be sized from minimapTiles. Sizing it from worldmaxx/worldmaxy
// is the bug: it squeezes the station into the top-left of smaller worlds.
/datum/unit_test/nanoui_minimap/proc/test_client_uses_span()
	var/source = file2text(callbacks_file)
	if (!source)
		fail("Could not read [callbacks_file].")
		return

	var/list/lines = splittext(source, "\n")
	var/found_width = FALSE
	var/found_height = FALSE
	for (var/line in lines)
		if (!findtext(line, "#uiMapImage"))
			continue
		if (findtext(line, "'width'"))
			found_width = TRUE
			if (!findtext(line, "minimapTiles"))
				fail("#uiMapImage width is not taken from minimapTiles: [trim(line)]")
		if (findtext(line, "'height'"))
			found_height = TRUE
			if (!findtext(line, "minimapTiles"))
				fail("#uiMapImage height is not taken from minimapTiles: [trim(line)]")

	if (!found_width || !found_height)
		fail("Did not find the #uiMapImage width/height lines in [callbacks_file]; the test would prove nothing.")
