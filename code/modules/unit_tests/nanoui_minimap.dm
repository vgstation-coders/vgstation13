// A generated minimap PNG always spans MAX_ICON_DIMENSION / ICON_SIZE tiles
// from the bottom-left corner, whatever world.maxx/maxy are, so the NanoUI map
// has to size the picture from that and not from the world. The server sends
// the span as config.minimapTiles; the client reads it for #uiMapImage.

/datum/unit_test/nanoui_minimap
	var/const/callbacks_file = "nano/js/nano_base_callbacks.js"
	var/const/css_file = "nano/css/icons.css"

/datum/unit_test/nanoui_minimap/start()
	test_config_span()
	test_client_uses_span()
	test_generator_tile_origin()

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

// nano/css/icons.css places the marker for tile (x, y) with "left: x; bottom: y"
// on a picture that is minimapTiles = MAX_ICON_DIMENSION / ICON_SIZE CSS pixels
// wide (one CSS pixel per tile) and centres it with translate(-1.75px, 1.75px),
// i.e. it assumes tile X is drawn over picture pixels X-1 to X.
//
// generateMiniMap() writes tile (x, y) with
//   map_icon.Blend(turf_icon, ICON_OVERLAY, (x - 1) * ICON_SIZE, (y - 1) * ICON_SIZE)
// (code/modules/html_interface/map/interactive_map.dm:206). Blend() offsets are
// 1-based, so passing (x - 1) * ICON_SIZE puts the first picture pixel on the
// 1-based column (x - 1) * ICON_SIZE, one pixel before the 0-based origin the
// CSS assumes. Every tile is drawn 1 / ICON_SIZE of a tile (0.25 tile, 0.25 CSS
// px at minimapTiles = 500) to the left and up of its marker, so the marker's
// translate has to carry that extra quarter tile on top of the half tile.
/datum/unit_test/nanoui_minimap/proc/test_generator_tile_origin()
	var/tile_x = 110
	var/tile_y = 93

	// A solid ICON_SIZE square, the same block the generator blends per tile.
	var/icon/block = new/icon('icons/obj/device.dmi', "motion3", SOUTH, 1, 0)
	block.DrawBox("#ff00ff", 1, 1, 32, 32)
	block.Scale(ICON_SIZE, ICON_SIZE)

	var/icon/map_icon = new/icon('html/mapbase2000.png')
	map_icon.Blend(block, ICON_OVERLAY, (tile_x - 1) * ICON_SIZE, (tile_y - 1) * ICON_SIZE)

	// Measure where the block really landed. GetPixel() is 1-based.
	var/min_x = 0
	var/min_y = 0
	var/pixels = 0
	for (var/px = (tile_x - 1) * ICON_SIZE - 2 to (tile_x - 1) * ICON_SIZE + ICON_SIZE + 1)
		for (var/py = (tile_y - 1) * ICON_SIZE - 2 to (tile_y - 1) * ICON_SIZE + ICON_SIZE + 1)
			if (findtext(lowertext(map_icon.GetPixel(px, py)), "#ff00ff") != 1)
				continue
			pixels++
			if (!min_x || px < min_x)
				min_x = px
			if (!min_y || py < min_y)
				min_y = py

	// What a 0-based drawing of tile (x, y) would start on, in 1-based pixels.
	var/grid_x = (tile_x - 1) * ICON_SIZE + 1
	var/grid_y = (tile_y - 1) * ICON_SIZE + 1

	if (pixels != ICON_SIZE * ICON_SIZE)
		fail("Could not measure the blended tile: found [pixels] pixel(s) of the [ICON_SIZE * ICON_SIZE] expected near ([grid_x],[grid_y]).")
		return

	// Blend() is 1-based: the generator's offsets land one picture pixel left and up
	// of the tile grid the marker is placed on.
	var/off_x = grid_x - min_x
	var/off_y = grid_y - min_y
	if (off_x != 1 || off_y != 1)
		fail("Blend() drew tile ([tile_x],[tile_y]) at picture pixel ([min_x],[min_y]), [off_x] px left and [off_y] px up of the tile grid ([grid_x],[grid_y]); the generator is expected to land exactly 1 px off, so this changed and nano/css/icons.css has to follow it.")
		return

	// The marker's translate has to make up that offset: half a tile plus half its
	// own 2 px box, shifted by the generator's offset in tiles.
	var/want_x = -(1.5 + off_x / ICON_SIZE)
	var/want_y = (1.5 + off_y / ICON_SIZE)

	var/css = file2text(css_file)
	if (!css)
		fail("Could not read [css_file].")
		return

	var/translate
	for (var/line in splittext(css, "\n"))
		if (findtext(line, "transform: translate(") && findtext(line, "scale(0.125)"))
			translate = trim(line)
			break

	if (!translate)
		fail("Did not find the marker translate in [css_file].")
		return

	var/pair = splittext(splittext(translate, "translate(")[2], ")")[1]
	var/values = splittext(pair, ",")
	var/got_x = text2num(replacetext(trim(values[1]), "px", ""))
	var/got_y = text2num(replacetext(trim(values[2]), "px", ""))

	if (got_x != want_x || got_y != want_y)
		fail("The marker translate is ([got_x]px, [got_y]px), expected ([want_x]px, [want_y]px): the generator draws every tile [off_x] picture pixel ([off_x / ICON_SIZE] of a tile) off its marker grid, so the marker has to move that much further to stay centred.")
