/*
Usage:
	Override /start() to run your test code.
	Use the TEST_ASSERT* macros, or TEST_FAIL(), to fail the test (You should specify a reason).
	Use /New() and Destroy() for setup/teardown, respectively.
	Use allocate() to create things that should be deleted when the test ends.
	Tests run in the test area, a rectangle of powered station floor with breathable air, marked on the map by
	/obj/effect/landmark/unit_test_bottom_left and /obj/effect/landmark/unit_test_top_right. Only test_tiny has one.
	Its corners are run_loc_bottom_left and run_loc_top_right; get_test_turf(dx, dy) and get_test_centre() give turfs in it.
	Never hard-code coordinates: the runner checks the area before each test, and after it deletes whatever was left
	in it and puts back its turfs, areas and air. See README.md.
	Set abstract_type to the type itself on a parent that only groups other tests, so it isn't run.
	The macros are in __DEFINES/unit_tests.dm.
*/

var/datum/unit_test/current_test
var/unit_test_report = "Unit tests haven't been run yet."

/datum/unit_test
	//usable vars
	var/turf/run_loc_bottom_left
	var/turf/run_loc_top_right
	// A type whose abstract_type is itself is only a parent for other tests, and is not run.
	var/abstract_type = /datum/unit_test
	// Set through TEST_FOCUS() and TEST_REPEAT(), not by hand.
	var/focused = FALSE
	var/times_to_run = 1
	// FALSE for a test that doesn't use the test area at all, like one that flies the map's real shuttles. The runner
	// then doesn't check the area before it or restore it after, so it also runs on maps without one. Its
	// run_loc_bottom_left and run_loc_top_right stay null: it must give allocate() a location for every atom, and
	// clean up whatever it changes on the map itself.
	var/uses_test_area = TRUE
	// TRUE for a test too slow to run on every PR. It only runs when UNIT_TESTS_ONLY picks it, as the nightly
	// workflow (.github/workflows/nightly.yml) does, or when it is focused with TEST_FOCUS().
	var/nightly = FALSE

	//internal vars
	var/succeeded = TRUE
	// One list(reason, file, line) per failure. Null if the test passed.
	var/list/fail_reasons
	// Instances created by allocate(), deleted when the test is.
	var/list/allocated
	// The type and the area of each turf of the test area, in block() order, when check_test_area() found it usable.
	// Null if it didn't, in which case the test did not run and the area is left alone.
	var/list/test_area_turf_types
	var/list/test_area_turf_areas

/datum/unit_test/New()
	if(uses_test_area)
		// Null on a map without the landmarks. check_test_area() fails the test before it runs.
		run_loc_bottom_left = get_turf(unit_test_area_bottom_left)
		run_loc_top_right = get_turf(unit_test_area_top_right)
	allocated = list()

/datum/unit_test/Destroy()
	delete_allocated()
	allocated = null
	if(test_area_turf_types)
		restore_test_area()
	..()

// Deletes everything allocate() made. The runner calls this before it deletes the test; Destroy() calls it too.
/datum/unit_test/proc/delete_allocated()
	for(var/thing in allocated)
		// qdel() can't handle turfs and areas
		if(istype(thing, /datum) && !isturf(thing) && !isarea(thing))
			qdel(thing)
	allocated.Cut()

/datum/unit_test/proc/start()
	TEST_FAIL("[type]/start() called parent or not implemented")

// file and line say where the failure happened. Without them, the location of the proc that called fail() is used.
// An empty file ("") reports the failure without a location.
/datum/unit_test/proc/fail(var/reason = "No reason provided", var/file, var/line)
	succeeded = FALSE

	if(!istext(reason))
		reason = "FORMATTED: [isnull(reason) ? "NULL" : reason]"

	if(isnull(file) && caller)
		file = caller.file
		line = caller.line
	if(file)
		file = replacetext("[file]", "\\", "/")

	if(!fail_reasons)
		fail_reasons = list()
	fail_reasons[++fail_reasons.len] = list(reason, file, line)

// Creates an instance of type, passing it the rest of the arguments, and deletes it when the test ends,
// even if the test failed or runtimed. Atoms are placed at run_loc_bottom_left if no loc is given.
// If there is no test area to put it in either, the test fails and nothing is made, rather than an atom in nullspace.
/datum/unit_test/proc/allocate(var/type, ...)
	var/list/arguments = args.Copy(2)
	if(ispath(type, /atom))
		if(!arguments.len)
			arguments = list(run_loc_bottom_left)
		else if(isnull(arguments[1]))
			arguments[1] = run_loc_bottom_left
		if(isnull(arguments[1]))
			fail("allocate() was given no location for [type], and [uses_test_area ? "there is no test area" : "[src.type] doesn't use the test area"] to put it in", caller.file, caller.line)
			return null
	var/instance
	// arglist() of an empty list is an error
	if(arguments.len)
		instance = new type(arglist(arguments))
	else
		instance = new type()
	allocated += instance
	return instance

// The turf dx tiles east and dy tiles north of run_loc_bottom_left. Fails the test and returns null if it is outside the test area.
/datum/unit_test/proc/get_test_turf(var/dx, var/dy)
	if(!uses_test_area)
		fail("[type] doesn't use the test area, so it has no test turfs", caller.file, caller.line)
		return null
	if(!run_loc_bottom_left || !run_loc_top_right)
		return null // No test area, so check_test_area() has already failed the test
	var/width = run_loc_top_right.x - run_loc_bottom_left.x + 1
	var/height = run_loc_top_right.y - run_loc_bottom_left.y + 1
	if(dx < 0 || dy < 0 || dx >= width || dy >= height)
		fail("([dx], [dy]) is outside the [width]x[height] unit test area", caller.file, caller.line)
		return null
	return locate(run_loc_bottom_left.x + dx, run_loc_bottom_left.y + dy, run_loc_bottom_left.z)

// The turf in the middle of the test area. Rounded down towards run_loc_bottom_left if the area has an even side.
/datum/unit_test/proc/get_test_centre()
	if(!uses_test_area)
		fail("[type] doesn't use the test area, so it has no test turfs", caller.file, caller.line)
		return null
	if(!run_loc_bottom_left || !run_loc_top_right)
		return null // No test area, so check_test_area() has already failed the test
	return get_test_turf(round((run_loc_top_right.x - run_loc_bottom_left.x) / 2), round((run_loc_top_right.y - run_loc_bottom_left.y) / 2))

// Movables that belong in the test area: its landmarks, and the lighting overlay the lighting system keeps on each turf.
// Everything else in it was left behind by a test.
/datum/unit_test/proc/is_test_area_fixture(var/atom/movable/AM)
	return AM == unit_test_area_bottom_left || AM == unit_test_area_top_right || istype(AM, /atom/movable/lighting_overlay)

// Returns what is wrong with the test area, or null if a test can run in it. Called before each test.
// Deletes anything that turned up in it after the previous test was cleaned up, like the remains of a
// timer that test started, so that one test's leftovers don't fail all the tests after it.
// If it is usable, records its turfs and areas, which restore_test_area() puts back after the test.
/datum/unit_test/proc/check_test_area()
	if(!unit_test_area_bottom_left && !unit_test_area_top_right)
		return "This map has no unit test area. Run the unit tests on test_tiny (MAP_OVERRIDE 6), whose map marks one with /obj/effect/landmark/unit_test_bottom_left and /obj/effect/landmark/unit_test_top_right."
	if(!run_loc_bottom_left || !run_loc_top_right)
		return "The unit test area's [run_loc_bottom_left ? "top right" : "bottom left"] landmark is missing or not on the map."
	if(run_loc_bottom_left.z != run_loc_top_right.z)
		return "The unit test area's landmarks are on different z-levels ([run_loc_bottom_left.z] and [run_loc_top_right.z])."
	if(run_loc_bottom_left.x > run_loc_top_right.x || run_loc_bottom_left.y > run_loc_top_right.y)
		return "The unit test area's bottom left landmark ([run_loc_bottom_left.x],[run_loc_bottom_left.y]) is not below and left of its top right landmark ([run_loc_top_right.x],[run_loc_top_right.y])."

	var/list/leftovers = delete_test_area_leftovers()
	if(leftovers.len)
		world.log << "Deleted what turned up in the unit test area after the previous test: [jointext(leftovers, ", ")]"

	var/list/turf_types = list()
	var/list/turf_areas = list()
	var/list/checked_zones = list()
	for(var/turf/T in block(run_loc_bottom_left, run_loc_top_right))
		if(!istype(T, /turf/simulated/floor))
			return "The unit test area's turf at ([T.x],[T.y],[T.z]) is [T.type], not a simulated floor."
		for(var/atom/movable/AM in T)
			if(!is_test_area_fixture(AM))
				return "Could not empty the unit test area: [AM] ([AM.type]) is at ([T.x],[T.y],[T.z])."
		var/turf/simulated/floor/F = T
		// Every turf of a zone shares the zone's air, so each zone is checked once.
		if(!F.zone || F.zone.invalid || !(F.zone in checked_zones))
			if(F.zone)
				checked_zones += F.zone
			var/bad_air = describe_unbreathable_air(F.return_air())
			if(bad_air)
				return "The unit test area's air at ([T.x],[T.y],[T.z]) is not breathable: [bad_air]."
		turf_types += T.type
		turf_areas += T.loc

	test_area_turf_types = turf_types
	test_area_turf_areas = turf_areas

// Returns why a human couldn't breathe this air comfortably, or null if they could.
/datum/unit_test/proc/describe_unbreathable_air(var/datum/gas_mixture/air)
	var/pressure = air.return_pressure()
	if(pressure < WARNING_LOW_PRESSURE || pressure > WARNING_HIGH_PRESSURE)
		return "its pressure is [round(pressure, 0.1)] kPa"
	var/oxygen = air.partial_pressure(GAS_OXYGEN)
	if(oxygen < 16) // /mob/living/carbon/human's safe_oxygen_min
		return "it has [round(oxygen, 0.1)] kPa of oxygen"
	var/plasma = air.partial_pressure(GAS_PLASMA)
	if(plasma > 0.1)
		return "it has [round(plasma, 0.1)] kPa of plasma"
	if(air.temperature < T0C || air.temperature > T20C + 20)
		return "its temperature is [round(air.temperature, 0.1)] K"

// Puts the test area back as check_test_area() found it: deletes what the test left in it, changes back
// turfs it changed, moves turfs back to their areas, and resets the air.
/datum/unit_test/proc/restore_test_area()
	delete_test_area_leftovers()

	var/list/turfs = block(run_loc_bottom_left, run_loc_top_right)
	for(var/i in 1 to turfs.len)
		var/turf/T = turfs[i]
		var/turf/simulated/floor/F = T
		// A floor that was only broken or burnt keeps its type, and is rebuilt too.
		if(T.type != test_area_turf_types[i] || (istype(F) && (F.broken || F.burnt)))
			T.ChangeTurf(test_area_turf_types[i]) // T still refers to the turf at that spot, now the new one
		var/area/A = test_area_turf_areas[i]
		if(T.loc != A)
			A.contents += T

	reset_test_area_air()

// Deletes every movable in the test area that isn't a fixture. Returns a description of each.
/datum/unit_test/proc/delete_test_area_leftovers()
	. = list()
	var/list/turfs = block(run_loc_bottom_left, run_loc_top_right)
	// Deleting something can drop more things, like a mob's belongings, so go over the area again until it is empty.
	for(var/pass in 1 to 3)
		var/deleted_something = FALSE
		for(var/turf/T in turfs)
			for(var/atom/movable/AM in T)
				if(is_test_area_fixture(AM))
					continue
				if(QDELETED(AM))
					// Something put it back on the map while it was being deleted. qdel() won't touch it again.
					. += "[AM] ([AM.type], already deleted)"
					AM.loc = null
					continue
				. += "[AM] ([AM.type])"
				// A deleted mob with a key leaves a ghost with that key behind, so a test mob given a key would never go.
				if(ismob(AM))
					var/mob/M = AM
					if(!M.client)
						M.key = null
				qdel(AM)
				deleted_something = TRUE
		if(!deleted_something)
			break

// Gives the test area the air its turfs start with. The turfs share the air of the zone they are in, so this
// resets the whole zone, which is the same air anyway.
/datum/unit_test/proc/reset_test_area_air()
	var/list/reset_zones = list()
	for(var/turf/simulated/T in block(run_loc_bottom_left, run_loc_top_right))
		var/datum/gas_mixture/initial_air = T.get_initial_air()
		// The turf's own air: what it has while it is in no zone, and what ChangeTurf() hands to the turf that replaces it
		T.air = initial_air
		if(!T.zone || (T.zone in reset_zones))
			continue
		reset_zones += T.zone
		// A zone the air system has thrown away is reset too: until its turfs are given a new one, they read their air from it.
		// Scaled up to the volume of the zone
		T.zone.air.copy_from(initial_air)
		if(!T.zone.invalid)
			SSair.mark_zone_update(T.zone)

// Escapes text for the message of a GitHub Actions workflow command.
/proc/unit_test_escape_message(var/text)
	text = replacetext("[text]", "%", "%25")
	text = replacetext(text, ascii2text(13), "%0D")
	return replacetext(text, "\n", "%0A")

// Escapes text for a property (file=, title=) of a GitHub Actions workflow command.
/proc/unit_test_escape_property(var/text)
	text = unit_test_escape_message(text)
	text = replacetext(text, ":", "%3A")
	return replacetext(text, ",", "%2C")

/proc/run_unit_tests()
	CHECK_TICK

	fdel(UNIT_TEST_CLEAN_RUN_FILE)

	var/list/tests_to_run = list()
	var/list/focused_tests = list()
	for(var/path in subtypesof(/datum/unit_test))
		var/datum/unit_test/test_path = path
		if(initial(test_path.abstract_type) == test_path)
			continue
#ifdef UNIT_TESTS_ONLY
		// A CI job can run just some tests (and their subtypes), like the Odyssey job in .github/workflows/ci.yml.
		// Unlike TEST_FOCUS, a run filtered this way still writes the clean run file when every test it ran passed.
		if(!ispath(test_path, UNIT_TESTS_ONLY))
			continue
#endif
		if(initial(test_path.focused))
			focused_tests += test_path
#ifndef UNIT_TESTS_ONLY
		// A focused nightly test runs, and gets the TEST_FOCUS warning, like any other.
		else if(initial(test_path.nightly))
			continue
#endif
		tests_to_run += test_path
	if(focused_tests.len)
		tests_to_run = focused_tests

#ifdef UNIT_TESTS_ONLY
	world.log << "UNIT_TESTS_ONLY is set: only [UNIT_TESTS_ONLY] and its subtypes run."
	if(!tests_to_run.len)
		// tests_run stays 0, so no clean run file is written and CI fails
		world.log << "::error::[unit_test_escape_message("UNIT_TESTS_ONLY is [UNIT_TESTS_ONLY], which matches no test that can run.")]"
#endif

	var/list/results = list()
	var/list/report = list()
	var/tests_run = 0
	var/tests_failed = 0

	for(var/path in tests_to_run)
		var/datum/unit_test/test_path = path
		var/run_count = max(1, initial(test_path.times_to_run))
		for(var/run_number in 1 to run_count)
			CHECK_TICK
			tests_run++
			if(!run_unit_test(test_path, results, report, run_number, run_count))
				tests_failed++

	fdel(UNIT_TEST_RESULTS_FILE)
	file(UNIT_TEST_RESULTS_FILE) << json_encode(results)

	var/summary = "UNIT TESTS FINISHED: [tests_run] run, [tests_failed] failed."
	report += summary
	world.log << summary
	if(focused_tests.len)
		var/focus_warning = "TEST_FOCUS is in use, so only [jointext(focused_tests, ", ")] ran. Remove it before committing."
		report += focus_warning
		world.log << "::error::[unit_test_escape_message(focus_warning)]"

	if(tests_run && !tests_failed && !focused_tests.len)
		file(UNIT_TEST_CLEAN_RUN_FILE) << summary

	global.unit_test_report = "<pre>[html_encode(report.Join("\n"))]</pre>"

	#if UNIT_TESTS_STOP_SERVER_WHEN_DONE == 1
	del(world)
	#endif

// Runs one test, logs its result, and adds it to results and report. Returns TRUE if it passed.
/proc/run_unit_test(var/test_path, var/list/results, var/list/report, var/run_number = 1, var/run_count = 1)
	var/label = "[test_path]"
	if(run_count > 1)
		label += " (run [run_number] of [run_count])"

	// Anything the test logs, runtimes included, is folded away in the GitHub Actions log.
	world.log << "::group::[label]"

	var/datum/unit_test/test = new test_path
	global.current_test = test
	var/start_time = REALTIMEOFDAY

	// A test that doesn't use the test area runs without it, and Destroy() then has nothing of it to restore.
	var/test_area_problem = test.uses_test_area ? test.check_test_area() : null
	if(test_area_problem)
		// The map is at fault, not a line of the test: an empty file gives no location.
		test.fail(test_area_problem, "")
	else
		test.start()
	// Cleaning up is part of the test, so a runtime while deleting what it allocated fails it.
	test.delete_allocated()
	// The deleted test's variables can still be read below.
	qdel(test)

	var/duration = REALTIMEOFDAY - start_time
	global.current_test = null

	var/status_line = "UNIT TEST [test.succeeded ? "PASS" : "FAIL"]: [label] [duration / 10]s"
	var/list/reason_lines = list()
	var/list/annotations = list()
	for(var/i in 1 to length(test.fail_reasons))
		var/list/failure = test.fail_reasons[i]
		var/reason = failure[1]
		var/file = failure[2]
		var/line = failure[3]
		reason_lines += "\tREASON #[i]: [reason][file ? " at [file]:[line]" : ""]"
		var/location = file ? "file=[unit_test_escape_property(file)],line=[line]," : ""
		annotations += "::error [location]title=[unit_test_escape_property(test_path)]::[unit_test_escape_message(reason)]"

	if(test.succeeded)
		world.log << status_line
	world.log << "::endgroup::"
	if(!test.succeeded)
		world.log << status_line
		world.log << reason_lines.Join("\n")
		world.log << annotations.Join("\n")

	report += status_line
	report += reason_lines

	// A failed run of a repeated test is kept over a passing one.
	var/list/previous = results["[test_path]"]
	if(!previous || previous["status"] == UNIT_TEST_PASSED)
		results["[test_path]"] = list(
			"name" = "[test_path]",
			"status" = test.succeeded ? UNIT_TEST_PASSED : UNIT_TEST_FAILED,
			"message" = reason_lines.Join("\n"),
			"duration" = duration / 10
		)

	return test.succeeded

/client/proc/unit_test_panel()
	set category = "Debug"
	set name = "Unit test report"
	set desc = "Shows the log of unit tests."

	var/datum/browser/popup = new(usr, "\ref[global.unit_test_report]", "Unit test report", 800, 800)
	popup.set_content(global.unit_test_report)
	popup.open()
