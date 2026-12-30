// The shields between two shield generators must be drawn along the line they make, not across it
/datum/unit_test/shield_walls/start()
	for(var/line_dir in cardinal)
		check_line(line_dir)
		check_holofield(line_dir)

/datum/unit_test/shield_walls/proc/check_line(var/line_dir)
	var/obj/machinery/shieldwall/shield = make_shield(/obj/machinery/shieldwallgen, line_dir)
	TEST_ASSERT_NOTNULL(shield, "No shield between the generators, towards [dir2text(line_dir)].")
	var/icon/sprite = icon(shield.icon, shield.icon_state, shield.dir, 1)
	var/reaches_side = !isnull(sprite.GetPixel(1, 16))
	var/reaches_bottom = !isnull(sprite.GetPixel(16, 1))
	var/runs_sideways = (line_dir & (EAST|WEST)) ? TRUE : FALSE
	TEST_ASSERT_EQUAL(reaches_side, runs_sideways, "Wrong sprite at the sides of a shield towards [dir2text(line_dir)].")
	TEST_ASSERT_EQUAL(reaches_bottom, !runs_sideways, "Wrong sprite at the bottom of a shield towards [dir2text(line_dir)].")

// Holofields fill the whole tile, so only their dir tells how they are drawn: across the line
/datum/unit_test/shield_walls/proc/check_holofield(var/line_dir)
	var/obj/machinery/shieldwall/shield = make_shield(/obj/machinery/shieldwallgen/holofield, line_dir)
	TEST_ASSERT_NOTNULL(shield, "No holofield between the generators, towards [dir2text(line_dir)].")
	TEST_ASSERT(!(shield.dir & (line_dir | turn(line_dir, 180))), "The holofield towards [dir2text(line_dir)] faces [dir2text(shield.dir)].")

// Links two generators that face each other, two tiles apart, and returns the shield between them
/datum/unit_test/shield_walls/proc/make_shield(var/generator_type, var/line_dir)
	delete_allocated() // The last pair and its shields
	var/turf/first = get_test_turf(4, 4)
	var/turf/middle = get_step(first, line_dir)
	var/obj/machinery/shieldwallgen/generator = allocate(generator_type, first)
	var/obj/machinery/shieldwallgen/other = allocate(generator_type, get_step(middle, line_dir))
	generator.dir = line_dir
	other.dir = turn(line_dir, 180)
	generator.active = TRUE
	other.active = TRUE
	generator.setup_field(line_dir)
	allocated += generator.shields["[line_dir]"]
	return locate(/obj/machinery/shieldwall) in middle
