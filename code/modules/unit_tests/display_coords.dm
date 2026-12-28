// Every device shows players the same coordinates for a tile, wherever its vLevel is packed.

/datum/unit_test/display_coords
	abstract_type = /datum/unit_test/display_coords
	uses_test_area = FALSE

// Two small vLevels of the tests' own on the same z-level, so that at least one doesn't start at (1,1).
// Everything put on them must be allocate()d.
/datum/unit_test/display_coords/proc/test_vlevels()
	var/global/list/made
	if(!made)
		var/datum/virtual_z/here = map.addVLevel(40)
		var/datum/virtual_z/elsewhere = map.addVLevel(40)
		if(here.parent_z != elsewhere.parent_z) // Here took the last room on its z-level, so try again on the next one
			here = elsewhere
			elsewhere = map.addVLevel(40)
		made = list(here, elsewhere)
		var/i = 0
		for(var/datum/virtual_z/vz in made)
			i++
			vz.gps_allowed = TRUE
			vz.offset_x = i
			vz.offset_y = -2 * i
	return made

// What a GPS on T shows, as "x, y, z"
/datum/unit_test/display_coords/proc/gps_coords(turf/T)
	var/obj/item/device/gps/gps = allocate(/obj/item/device/gps, T)
	var/list/parts = splittext(gps.get_location_name(), "(")
	return replacetext(parts[parts.len], ")", "")

/datum/unit_test/display_coords/helper/start()
	for(var/datum/virtual_z/vz in test_vlevels())
		var/turf/T = locate(vz.x_min + 19, vz.y_min + 9, vz.parent_z.z)
		var/expected = "[20 - vz.offset_x], [10 - vz.offset_y], [vz.id]"
		TEST_ASSERT_EQUAL(T.display_coords_text(), expected, "Wrong coordinates for a turf 20 by 10 tiles into [vz.name]")

		var/obj/structure/closet/closet = allocate(/obj/structure/closet, T)
		var/obj/item/tool/wrench/wrench = allocate(/obj/item/tool/wrench, closet)
		TEST_ASSERT_EQUAL(wrench.display_coords_text(), expected, "Wrong coordinates for something inside a closet")

		TEST_ASSERT_EQUAL(gps_coords(T), expected, "Wrong coordinates on a GPS")

		TEST_ASSERT_EQUAL(vz.turf_at_display_coords(20 - vz.offset_x, 10 - vz.offset_y), T, "The coordinates didn't lead back to their turf")
		TEST_ASSERT_EQUAL(vz.turf_at_display_coords(-1000, 1000), locate(vz.x_min, vz.y_max, vz.parent_z.z), "Coordinates off the vLevel didn't give its nearest corner")

// A bhangmeter lists the explosions of its own vLevel, at the coordinates a GPS shows there.
/datum/unit_test/display_coords/bhangmeter/start()
	var/list/vlevels = test_vlevels()
	var/datum/virtual_z/here = vlevels[1]
	var/datum/virtual_z/elsewhere = vlevels[2]
	TEST_ASSERT_EQUAL(here.parent_z, elsewhere.parent_z, "The test vLevels aren't on the same z-level")
	var/obj/machinery/computer/bhangmeter/meter = allocate(/obj/machinery/computer/bhangmeter, locate(here.x_min + 15, here.y_min + 15, here.parent_z.z))
	meter.stat = 0

	var/turf/near = locate(here.x_min + 20, here.y_min + 18, here.parent_z.z)
	var/turf/far = locate(elsewhere.x_min + 22, elsewhere.y_min + 18, elsewhere.parent_z.z)
	var/turf/gap = locate(here.x_max + 1, here.y_min + 18, here.parent_z.z)
	TEST_ASSERT_NULL(vz_at_loc(gap.x, gap.y, gap.z), "The turf next to the test vLevel belongs to a vLevel")

	var/datum/sensed_explosion/far_boom = allocate(/datum/sensed_explosion, far.x, far.y, far.z, 1, 2, 3)
	meter.announce_explosion(far_boom)
	TEST_ASSERT_NULL(meter.last_announced_explosion, "Announced an explosion on another vLevel of its z-level")
	var/datum/sensed_explosion/gap_boom = allocate(/datum/sensed_explosion, gap.x, gap.y, gap.z, 1, 2, 3)
	meter.announce_explosion(gap_boom)
	TEST_ASSERT_NULL(meter.last_announced_explosion, "Announced an explosion outside every vLevel")
	var/datum/sensed_explosion/near_boom = allocate(/datum/sensed_explosion, near.x, near.y, near.z, 1, 2, 3)
	meter.announce_explosion(near_boom)
	TEST_ASSERT_EQUAL(meter.last_announced_explosion, near_boom, "Didn't announce an explosion on its own vLevel")

	var/panel = meter.bhangmeterPanel()
	if(!findtext(panel, "([gps_coords(near)])"))
		TEST_FAIL("The database doesn't list the explosion on its own vLevel at [gps_coords(near)]")
	if(findtext(panel, "([gps_coords(far)])"))
		TEST_FAIL("The database lists an explosion on another vLevel")

// Telescience fed the coordinates a GPS shows reaches that tile.
/datum/unit_test/display_coords/telescience/start()
	var/list/vlevels = test_vlevels()
	var/datum/virtual_z/vz = vlevels[2]
	vz.teleJammed = VZ_TELEPORTATION_ALLOWED
	var/turf/pad_turf = locate(vz.x_min + 15, vz.y_min + 15, vz.parent_z.z)
	var/turf/target = locate(vz.x_min + 25, vz.y_min + 20, vz.parent_z.z)
	var/obj/machinery/computer/telescience/console = allocate(/obj/machinery/computer/telescience, locate(pad_turf.x + 1, pad_turf.y, pad_turf.z))
	var/obj/machinery/telepad/pad = allocate(/obj/machinery/telepad, pad_turf)
	console.telepad = pad
	pad.linked = console
	console.ignores_jamming = TRUE
	console.x_off = 0
	console.y_off = 0
	var/obj/item/tool/wrench/wrench = allocate(/obj/item/tool/wrench, target)

	var/list/coords = splittext(gps_coords(target), ", ")
	console.x_co = text2num(coords[1])
	console.y_co = text2num(coords[2])
	console.z_co = text2num(coords[3])
	console.doteleport(null, 1) // DIRECTION_RECEIVE
	TEST_ASSERT_EQUAL(get_turf(wrench), pad_turf, "Receiving from the coordinates a GPS shows didn't bring what was there")
