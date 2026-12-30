// The shields between two shield generators must be drawn along the line they make, not across it
/datum/unit_test/shield_walls/start()
	for(var/line_dir in cardinal)
		check_line(line_dir)

/datum/unit_test/shield_walls/proc/check_line(var/line_dir)
	var/turf/first = get_test_turf(4, 4)
	var/turf/middle = get_step(first, line_dir)
	var/obj/machinery/shieldwallgen/generator = allocate(/obj/machinery/shieldwallgen, first)
	var/obj/machinery/shieldwallgen/other = allocate(/obj/machinery/shieldwallgen, get_step(middle, line_dir))
	generator.active = TRUE
	other.active = TRUE
	generator.setup_field(line_dir)

	var/obj/machinery/shieldwall/shield = locate() in middle
	TEST_ASSERT_NOTNULL(shield, "No shield between the generators, towards [dir2text(line_dir)].")
	var/icon/sprite = icon(shield.icon, shield.icon_state, shield.dir, 1)
	var/reaches_side = !isnull(sprite.GetPixel(1, 16))
	var/reaches_bottom = !isnull(sprite.GetPixel(16, 1))
	var/runs_sideways = (line_dir & (EAST|WEST)) ? TRUE : FALSE
	TEST_ASSERT_EQUAL(reaches_side, runs_sideways, "Wrong sprite at the sides of a shield towards [dir2text(line_dir)].")
	TEST_ASSERT_EQUAL(reaches_bottom, !runs_sideways, "Wrong sprite at the bottom of a shield towards [dir2text(line_dir)].")

	qdel(shield)
	qdel(generator)
	qdel(other)
