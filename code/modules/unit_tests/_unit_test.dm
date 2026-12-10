/*
Usage:
	Override /start() to run your test code.
	Use the TEST_ASSERT* macros, or TEST_FAIL(), to fail the test (You should specify a reason).
	Use /New() and Destroy() for setup/teardown, respectively.
	Use allocate() to create things that should be deleted when the test ends.
	You can use the run_loc_bottom_left and run_loc_top_right if your tests require turfs.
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

	//internal vars
	var/succeeded = TRUE
	// One list(reason, file, line) per failure. Null if the test passed.
	var/list/fail_reasons
	// Instances created by allocate(), deleted when the test is.
	var/list/allocated

/datum/unit_test/New()
	run_loc_bottom_left = locate(1, 1, 1)
	run_loc_top_right = locate(5, 5, 1)
	allocated = list()

/datum/unit_test/Destroy()
	for(var/thing in allocated)
		// qdel() can't handle turfs and areas
		if(istype(thing, /datum) && !isturf(thing) && !isarea(thing))
			qdel(thing)
	allocated = null
	//clear the test area
	for(var/atom/movable/AM in block(run_loc_bottom_left, run_loc_top_right))
		qdel(AM)
	..()

/datum/unit_test/proc/start()
	TEST_FAIL("[type]/start() called parent or not implemented")

// file and line say where the failure happened. Without them, the location of the proc that called fail() is used.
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
/datum/unit_test/proc/allocate(var/type, ...)
	var/list/arguments = args.Copy(2)
	if(ispath(type, /atom))
		if(!arguments.len)
			arguments = list(run_loc_bottom_left)
		else if(isnull(arguments[1]))
			arguments[1] = run_loc_bottom_left
	var/instance
	// arglist() of an empty list is an error
	if(arguments.len)
		instance = new type(arglist(arguments))
	else
		instance = new type()
	allocated += instance
	return instance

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
		if(initial(test_path.focused))
			focused_tests += test_path
		tests_to_run += test_path
	if(focused_tests.len)
		tests_to_run = focused_tests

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

	test.start()
	// Cleaning up is part of the test, so a runtime while deleting what it allocated fails it.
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
