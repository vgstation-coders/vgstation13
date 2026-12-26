/datum/unit_test/vlevel_placement
	abstract_type = /datum/unit_test/vlevel_placement
	uses_test_area = FALSE

// A vLevel that only takes up space: it isn't registered anywhere and has no turfs set up
/datum/virtual_z/placeholder/New(datum/zLevel/z, x, y, width, height)
	parent_z = z
	size_x = width
	size_y = height
	x_min = x
	y_min = y
	x_max = x + width - 1
	y_max = y + height - 1

// Every two levels must be spaced on at least one axis, diagonal neighbours included, or the border of one covers a corner of the other.
/datum/unit_test/vlevel_placement/spacing/start()
	var/datum/zLevel/dynamic/Z = new
	// Shares of the map, so the test works on any map size
	var/list/sizes = list(list(24, 21), list(13, 28), list(19, 16), list(13, 29), list(20, 20), list(7, 9), list(30, 12), list(11, 40), list(9, 9), list(16, 25))
	for(var/list/size in sizes)
		var/width = round(world.maxx * size[1] / 100)
		var/height = round(world.maxy * size[2] / 100)
		var/list/place = SSmapping.try_place_vz(Z, width, height, VIRTUAL_Z_SPACING)
		if(!place)
			continue
		var/datum/virtual_z/new_vz = new /datum/virtual_z/placeholder(Z, place["x"], place["y"], width, height)
		if(new_vz.x_min < 1 || new_vz.y_min < 1 || new_vz.x_max > world.maxx || new_vz.y_max > world.maxy)
			TEST_FAIL("A [width]x[height] level was placed off the map, at [new_vz.x_min],[new_vz.y_min]")
		for(var/datum/virtual_z/other in Z.virtual_z_levels)
			var/gap_x = max(new_vz.x_min - other.x_max, other.x_min - new_vz.x_max) - 1
			var/gap_y = max(new_vz.y_min - other.y_max, other.y_min - new_vz.y_max) - 1
			if(max(gap_x, gap_y) < VIRTUAL_Z_SPACING)
				TEST_FAIL("The levels at [new_vz.x_min],[new_vz.y_min] ([width]x[height]) and [other.x_min],[other.y_min] ([other.size_x]x[other.size_y]) are only [max(gap_x, gap_y)] tiles apart")
		Z.virtual_z_levels += new_vz
	TEST_ASSERT(Z.virtual_z_levels.len >= 4, "Only [Z.virtual_z_levels.len] levels fit on an empty z-level")

// A level may end on the last tile of the map, so four levels of a quarter of the map each fit on one z-level.
/datum/unit_test/vlevel_placement/packing/start()
	var/datum/zLevel/dynamic/Z = new
	var/width = round((world.maxx - VIRTUAL_Z_SPACING) / 2)
	var/height = round((world.maxy - VIRTUAL_Z_SPACING) / 2)
	for(var/i in 1 to 4)
		var/list/place = SSmapping.try_place_vz(Z, width, height, VIRTUAL_Z_SPACING)
		TEST_ASSERT(place, "Quarter-map level [i] doesn't fit on the z-level")
		Z.virtual_z_levels += new /datum/virtual_z/placeholder(Z, place["x"], place["y"], width, height)
	TEST_ASSERT_NULL(SSmapping.try_place_vz(Z, width, height, VIRTUAL_Z_SPACING), "A fifth quarter-map level was placed on a full z-level")

	Z = new
	TEST_ASSERT(SSmapping.try_place_vz(Z, world.maxx, world.maxy, VIRTUAL_Z_SPACING), "A level as big as the map doesn't fit on an empty z-level")

// The border is VIRTUAL_Z_SPACING thick on every side that isn't the edge of the map, and leaves other levels alone.
/datum/unit_test/vlevel_placement/borders/start()
	// As big as the map, so it gets a z-level of its own, then cut down to its bottom left corner
	var/datum/virtual_z/vz = map.addVLevel(world.maxx, world.maxy, TRUE)
	TEST_ASSERT(vz.x_min == 1 && vz.y_min == 1, "The level isn't in the corner of its z-level")
	vz.size_x = 20
	vz.size_y = 20
	vz.x_max = 20
	vz.y_max = 20
	var/datum/virtual_z/neighbour = new /datum/virtual_z/placeholder(vz.parent_z, 25, 25, 5, 5)
	vz.parent_z.virtual_z_levels += neighbour

	vz.make_borders()

	for(var/turf/T in block(locate(1, 1, vz.z()), locate(22 + VIRTUAL_Z_SPACING, 22 + VIRTUAL_Z_SPACING, vz.z())))
		var/expected = (T.x > 20 || T.y > 20) && T.x <= 20 + VIRTUAL_Z_SPACING && T.y <= 20 + VIRTUAL_Z_SPACING
		if(T.x >= 25 && T.x <= 29 && T.y >= 25 && T.y <= 29)
			expected = FALSE
		if(expected != istype(T, /turf/unsimulated/border))
			TEST_FAIL("[T.x],[T.y] is [T.type], but it should[expected ? "" : "n't"] be a border")
	vz.parent_z.virtual_z_levels -= neighbour
