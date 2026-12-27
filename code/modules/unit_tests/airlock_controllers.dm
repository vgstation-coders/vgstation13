// Radio airlock controllers (/obj/machinery/embedded_controller/radio) work their doors, pump and sensors over the radio,
// through the id_tags their tag_* vars name. A mistake there only shows when someone cycles the airlock.
// map_wiring checks every controller on the map: run the unit tests with your map's MAP_OVERRIDE to check yours.
// tools/ci/check_airlock_wiring.py applies the same rules to map files, and CI runs it on the maps a pull request
// changes: change both together.

// No map device uses it, so the radio of these tests reaches nothing else.
#define AIRLOCK_TEST_FREQUENCY 1001

// What a controller's tag can name M as, or null if it can't name M.
/proc/airlock_device_kind(var/obj/machinery/M)
	if(istype(M, /obj/machinery/door/airlock))
		return "airlock"
	if(istype(M, /obj/machinery/airlock_sensor))
		return "airlock sensor"
	if(istype(M, /obj/machinery/atmospherics/unary/vent_pump) || istype(M, /obj/machinery/atmospherics/binary/dp_vent_pump))
		return "vent pump"

// Every device a controller's tag can name, by id_tag.
/proc/airlock_devices_by_tag()
	var/list/by_tag = list()
	for(var/obj/machinery/M in all_machines)
		if(isnull(M.id_tag) || !airlock_device_kind(M))
			continue
		var/list/tagged = by_tag["[M.id_tag]"]
		if(!tagged)
			tagged = list()
			by_tag["[M.id_tag]"] = tagged
		tagged += M
	return by_tag

// How far M's status reports travel to reach the turf T. The radio only carries them within one z-level.
/proc/airlock_radio_distance(var/turf/T, var/obj/machinery/M)
	var/turf/device_turf = get_turf(M)
	if(!T || !device_turf || device_turf.z != T.z)
		return INFINITY
	return get_dist(T, device_turf)

/proc/airlock_device_location(var/obj/machinery/M)
	var/turf/T = get_turf(M)
	return T ? "([T.x],[T.y],[T.z])" : "(nowhere)"

// Returns what is wrong with how this controller is wired, one line each.
// devices_by_tag is from airlock_devices_by_tag(), to check many controllers at once.
/obj/machinery/embedded_controller/radio/proc/wiring_problems(var/list/devices_by_tag)
	if(!devices_by_tag)
		devices_by_tag = airlock_devices_by_tag()
	var/list/problems = list()
	var/turf/here = get_turf(src)

	// Every type runs the same program, which uses whichever tags are set. Access controllers only work doors.
	var/list/tag_kinds = list(
		"tag_exterior_door" = "airlock",
		"tag_interior_door" = "airlock",
		"tag_airpump" = "vent pump",
		"tag_chamber_sensor" = "airlock sensor",
		"tag_interior_sensor" = "airlock sensor",
		"tag_exterior_sensor" = "airlock sensor"
	)
	if(istype(src, /obj/machinery/embedded_controller/radio/access_controller))
		tag_kinds = list("tag_exterior_door" = "airlock", "tag_interior_door" = "airlock")

	var/list/sensor_tags = list()
	for(var/tag_var in tag_kinds)
		var/tag_value = vars[tag_var]
		if(!tag_value)
			continue
		var/kind = tag_kinds[tag_var]
		if(kind == "airlock sensor")
			sensor_tags += tag_value
		var/list/tagged = list()
		for(var/obj/machinery/M in devices_by_tag["[tag_value]"])
			if(airlock_device_kind(M) == kind)
				tagged += M
		if(!tagged.len)
			problems += "[tag_var] is \"[tag_value]\", but no [kind] has that id_tag."
			continue

		// The controller's commands and the reports of its doors and sensors only reach AIRLOCK_CONTROL_RANGE tiles.
		// Separate airlocks can reuse a tag, so one in range is enough, and only those are checked.
		var/list/in_range = list()
		var/nearest = INFINITY
		for(var/obj/machinery/M in tagged)
			var/distance = airlock_radio_distance(here, M)
			if(distance <= AIRLOCK_CONTROL_RANGE)
				in_range += M
			else
				nearest = min(nearest, distance)
		if(!in_range.len)
			problems += "[tag_var] is \"[tag_value]\", but no [kind] with that id_tag is within [AIRLOCK_CONTROL_RANGE] tiles on this z-level[nearest == INFINITY ? "" : " (the nearest is [nearest] tiles away)"], so they can't hear each other."
			continue
		for(var/obj/machinery/M in in_range)
			var/frequency_problem = airlock_frequency_problem(M, frequency)
			if(frequency_problem)
				problems += "The [kind] \"[tag_value]\" at [airlock_device_location(M)] [frequency_problem]"

	if(!here || !id_tag)
		return problems

	// A sensor reports under its own id_tag, so the controller only hears those its sensor tags name.
	if(tag_kinds["tag_chamber_sensor"])
		for(var/obj/machinery/airlock_sensor/S in range(AIRLOCK_CONTROL_RANGE, here))
			if(S.master_tag == id_tag && S.frequency == frequency && !(S.id_tag in sensor_tags))
				problems += "The airlock sensor at [airlock_device_location(S)] has this controller as its master_tag, but its id_tag \"[S.id_tag]\" is none of the controller's sensor tags, so the controller ignores its readings."

	// Buttons send commands under the controller's id_tag, and the controller takes anything under it for one.
	for(var/obj/machinery/M in devices_by_tag["[id_tag]"])
		if(M.vars["frequency"] == frequency && airlock_radio_distance(here, M) <= AIRLOCK_CONTROL_RANGE)
			problems += "The [airlock_device_kind(M)] at [airlock_device_location(M)] has the controller's own id_tag \"[id_tag]\", so their signals get mixed up."

	return problems

// Why M can't hear a controller on frequency, or null if it can.
/proc/airlock_frequency_problem(var/obj/machinery/M, var/frequency)
	var/device_frequency = M.vars["frequency"]
	if(device_frequency == frequency)
		return null
	if(!device_frequency)
		return "has no frequency, so it has no radio."
	return "is on frequency [device_frequency], not the controller's [frequency]."

/datum/unit_test/airlock_controller
	abstract_type = /datum/unit_test/airlock_controller

// Deleting a radio device doesn't take it off its frequency, so take this test's devices off theirs.
/datum/unit_test/airlock_controller/delete_allocated()
	for(var/obj/machinery/M in allocated)
		for(var/frequency in radio_controller.frequencies.Copy())
			radio_controller.remove_object(M, text2num(frequency))
	..()

/datum/unit_test/airlock_controller/proc/make_airlock(var/turf/T, var/id)
	var/obj/machinery/door/airlock/door = allocate(/obj/machinery/door/airlock, T)
	door.id_tag = id
	door.set_frequency(AIRLOCK_TEST_FREQUENCY)
	return door

/datum/unit_test/airlock_controller/proc/make_sensor(var/turf/T, var/id, var/master_tag)
	var/obj/machinery/airlock_sensor/sensor = allocate(/obj/machinery/airlock_sensor, T)
	sensor.id_tag = id
	sensor.master_tag = master_tag
	sensor.set_frequency(AIRLOCK_TEST_FREQUENCY)
	return sensor

// An airlock controller that keeps the commands its program sends instead of radioing them, so a test can check
// them and hand them to the doors itself.
/obj/machinery/embedded_controller/radio/airlock_controller/unit_test
	var/list/sent = list()

/obj/machinery/embedded_controller/radio/airlock_controller/unit_test/post_signal(datum/signal/signal)
	var/list/data = signal.data
	sent += list(data.Copy())
	qdel(signal)

// A door sends its status when open() returns, so it must have opened by then. A controller that hears "closed" never
// closes the door again: cycling out after cycling in left the inner door open.
/datum/unit_test/airlock_controller/door_status/start()
	var/obj/machinery/door/airlock/door = make_airlock(get_test_turf(4, 4), "door_status_interior")
	var/obj/machinery/embedded_controller/radio/airlock_controller/unit_test/controller = allocate(/obj/machinery/embedded_controller/radio/airlock_controller/unit_test, get_test_turf(3, 4))
	controller.id_tag = "door_status_control"
	controller.tag_interior_door = door.id_tag
	controller.frequency = AIRLOCK_TEST_FREQUENCY
	controller.initialize()
	var/datum/computer/file/embedded_program/program = controller.program

	program.receive_user_command("cycle_int")
	program.process()
	deliver_commands(controller, door) // Sleeps until the door has opened
	TEST_ASSERT(!door.density, "The inner door hadn't opened when its controller had cycled in.")
	TEST_ASSERT_EQUAL(program.memory["interior_status"]["state"], "open", "The controller didn't hear that the inner door opened.")

	program.receive_user_command("cycle_ext")
	program.process()
	var/closed = FALSE
	for(var/list/data in controller.sent)
		if(data["tag"] == door.id_tag && (data["command"] in list("close", "secure_close")))
			closed = TRUE
	TEST_ASSERT(closed, "The controller didn't close the inner door when it cycled out.")

// Hands the door the commands the controller sent it, as the radio would.
/datum/unit_test/airlock_controller/door_status/proc/deliver_commands(var/obj/machinery/embedded_controller/radio/airlock_controller/unit_test/controller, var/obj/machinery/door/airlock/door)
	for(var/list/data in controller.sent)
		if(data["tag"] != door.id_tag)
			continue
		var/datum/signal/signal = new
		signal.data = data.Copy()
		door.receive_signal(signal)
		qdel(signal)
	controller.sent.Cut()

// open() sleeps, so a door can be told to open again, or be destroyed, while it opens.
/datum/unit_test/airlock_controller/opening_door/start()
	var/obj/machinery/door/airlock/door = make_airlock(get_test_turf(4, 4), "opening_door")
	spawn()
		door.open(1)
	sleep(world.tick_lag)
	TEST_ASSERT(door.operating && door.density, "The door didn't start opening.")
	var/time = world.time
	TEST_ASSERT(!door.open(1), "A door that was opening opened a second time.")
	TEST_ASSERT_EQUAL(world.time, time, "A door that was opening slept when told to open again.")
	qdel(door)
	sleep(door.animation_delay) // A runtime in the rest of open() fails the test

// Alarm airlocks open when the round starts. The initialization of the whole map must not wait for that.
/datum/unit_test/airlock_controller/alarmlock_initialize/start()
	var/obj/machinery/door/airlock/alarmlock/door = allocate(/obj/machinery/door/airlock/alarmlock, get_test_turf(4, 4))
	var/time = world.time
	door.initialize()
	TEST_ASSERT_EQUAL(world.time, time, "An alarm airlock's initialize() slept.")
	sleep(door.animation_delay + world.tick_lag)
	TEST_ASSERT(!door.density, "An alarm airlock didn't open when it was initialized.")

// A controller only works the doors around it, not every door on the map that has the right tag and frequency.
/datum/unit_test/airlock_controller/command_range/start()
	// At the east edge, so the far turf is just outside the test area on test_tiny, as in wiring_check.
	var/obj/machinery/embedded_controller/radio/airlock_controller/controller = allocate(/obj/machinery/embedded_controller/radio/airlock_controller, get_test_turf(8, 4))
	controller.set_frequency(AIRLOCK_TEST_FREQUENCY)
	var/turf/edge = locate(controller.x - AIRLOCK_CONTROL_RANGE, controller.y, controller.z)
	var/turf/far = get_step(edge, WEST)
	TEST_ASSERT_NOTNULL(far, "There is no turf [AIRLOCK_CONTROL_RANGE + 1] tiles west of the test area's east edge.")
	var/obj/machinery/door/airlock/near_door = make_airlock(edge, "command_range")
	var/obj/machinery/door/airlock/far_door = make_airlock(far, "command_range")

	var/datum/signal/signal = new
	signal.data["tag"] = "command_range"
	signal.data["command"] = "lock"
	controller.post_signal(signal)
	TEST_ASSERT(near_door.locked, "A controller didn't bolt a door [AIRLOCK_CONTROL_RANGE] tiles away.")
	TEST_ASSERT(!far_door.locked, "A controller bolted a door [AIRLOCK_CONTROL_RANGE + 1] tiles away.")

// wiring_problems() finds each kind of mistake, and nothing in a correctly wired airlock.
/datum/unit_test/airlock_controller/wiring_check
	var/obj/machinery/embedded_controller/radio/controller

/datum/unit_test/airlock_controller/wiring_check/start()
	// At the east edge, so the far turf below is AIRLOCK_CONTROL_RANGE + 1 tiles west of it. On test_tiny that is
	// bar floor just outside the test area.
	controller = allocate(/obj/machinery/embedded_controller/radio/advanced_airlock_controller, get_test_turf(8, 4))
	controller.id_tag = "wiring_control"
	controller.frequency = AIRLOCK_TEST_FREQUENCY
	var/obj/machinery/door/airlock/interior = make_airlock(get_test_turf(2, 4), "wiring_interior")
	var/obj/machinery/door/airlock/exterior = make_airlock(get_test_turf(6, 4), "wiring_exterior")
	var/obj/machinery/atmospherics/unary/vent_pump/pump = allocate(/obj/machinery/atmospherics/unary/vent_pump, get_test_turf(4, 4))
	pump.id_tag = "wiring_pump"
	pump.frequency = AIRLOCK_TEST_FREQUENCY
	var/obj/machinery/airlock_sensor/chamber = make_sensor(get_test_turf(4, 5), "wiring_chamber", controller.id_tag)
	var/obj/machinery/airlock_sensor/inner = make_sensor(get_test_turf(1, 5), "wiring_inner", controller.id_tag)
	var/obj/machinery/airlock_sensor/outer = make_sensor(get_test_turf(7, 5), "wiring_outer", controller.id_tag)
	controller.tag_interior_door = interior.id_tag
	controller.tag_exterior_door = exterior.id_tag
	controller.tag_airpump = pump.id_tag
	controller.tag_chamber_sensor = chamber.id_tag
	controller.tag_interior_sensor = inner.id_tag
	controller.tag_exterior_sensor = outer.id_tag
	expect_problems(list(), "A correctly wired airlock")

	controller.tag_exterior_door = "wiring_typo"
	expect_problems(list("tag_exterior_door is \"wiring_typo\", but no airlock"), "A door tag naming nothing")
	controller.tag_exterior_door = exterior.id_tag

	controller.tag_airpump = chamber.id_tag
	expect_problems(list("tag_airpump is \"wiring_chamber\", but no vent pump"), "A pump tag naming a sensor")
	controller.tag_airpump = pump.id_tag

	exterior.frequency = null
	expect_problems(list("\"wiring_exterior\" at [airlock_device_location(exterior)] has no frequency"), "A door with no frequency")
	exterior.frequency = AIRLOCK_TEST_FREQUENCY

	pump.frequency = AIRLOCK_TEST_FREQUENCY + 2
	expect_problems(list("\"wiring_pump\" at [airlock_device_location(pump)] is on frequency [AIRLOCK_TEST_FREQUENCY + 2]"), "A pump on another frequency")
	pump.frequency = AIRLOCK_TEST_FREQUENCY

	chamber.frequency = AIRLOCK_TEST_FREQUENCY + 2
	expect_problems(list("\"wiring_chamber\" at [airlock_device_location(chamber)] is on frequency [AIRLOCK_TEST_FREQUENCY + 2]"), "A sensor on another frequency")
	chamber.frequency = AIRLOCK_TEST_FREQUENCY

	var/turf/far = locate(controller.x - (AIRLOCK_CONTROL_RANGE + 1), controller.y, controller.z)
	TEST_ASSERT_NOTNULL(far, "There is no turf [AIRLOCK_CONTROL_RANGE + 1] tiles west of the test area's east edge.")
	var/turf/inner_turf = inner.loc
	inner.forceMove(far)
	expect_problems(list("no airlock sensor with that id_tag is within [AIRLOCK_CONTROL_RANGE] tiles"), "A sensor out of radio range")
	inner.forceMove(inner_turf)

	// Another airlock out of range may reuse a tag, even with a different radio.
	var/obj/machinery/door/airlock/elsewhere = make_airlock(far, exterior.id_tag)
	elsewhere.frequency = null
	expect_problems(list(), "A door tag reused out of range")
	qdel(elsewhere)

	var/obj/machinery/airlock_sensor/stray = make_sensor(get_test_turf(5, 5), "wiring_stray", controller.id_tag)
	expect_problems(list("its id_tag \"wiring_stray\" is none of the controller's sensor tags"), "A sensor the controller doesn't listen to")
	// The mistake of the Odyssey's side airlocks
	stray.id_tag = controller.id_tag
	expect_problems(list("its id_tag \"wiring_control\" is none of the controller's sensor tags", "airlock sensor at [airlock_device_location(stray)] has the controller's own id_tag"), "A sensor with the controller's id_tag")
	qdel(stray)

	var/obj/machinery/door/airlock/impostor = make_airlock(get_test_turf(5, 3), controller.id_tag)
	expect_problems(list("airlock at [airlock_device_location(impostor)] has the controller's own id_tag"), "A door with the controller's id_tag")
	qdel(impostor)

	// Access controllers only work doors, so a sensor can be their button.
	controller = allocate(/obj/machinery/embedded_controller/radio/access_controller, get_test_turf(0, 8))
	controller.id_tag = "wiring_access"
	controller.frequency = AIRLOCK_TEST_FREQUENCY
	controller.tag_interior_door = interior.id_tag
	controller.tag_exterior_door = exterior.id_tag
	make_sensor(get_test_turf(0, 7), "wiring_button", controller.id_tag)
	expect_problems(list(), "An access controller with a sensor as its button")

// Fails unless controller.wiring_problems() reports exactly one problem containing each of expected.
/datum/unit_test/airlock_controller/wiring_check/proc/expect_problems(var/list/expected, var/setup)
	var/list/problems = controller.wiring_problems()
	var/list/unmatched = problems.Copy()
	for(var/fragment in expected)
		var/found
		for(var/problem in unmatched)
			if(findtext(problem, fragment))
				found = problem
				break
		if(found)
			unmatched -= found
		else
			TEST_FAIL("[setup]: no problem containing '[fragment]' was reported. Reported: [problems.len ? jointext(problems, " | ") : "nothing"]")
	for(var/problem in unmatched)
		TEST_FAIL("[setup]: unexpected problem: [problem]")

// Checks every radio airlock controller on the map. Run the unit tests with your map's MAP_OVERRIDE to check yours.
/datum/unit_test/airlock_controller/map_wiring
	uses_test_area = FALSE

/datum/unit_test/airlock_controller/map_wiring/start()
	var/list/devices_by_tag = airlock_devices_by_tag()
	for(var/obj/machinery/embedded_controller/radio/controller in all_machines)
		var/turf/T = get_turf(controller)
		if(!T)
			continue
		for(var/problem in controller.wiring_problems(devices_by_tag))
			TEST_FAIL("[controller.name] \"[controller.id_tag]\" at ([T.x],[T.y],[T.z]): [problem]")

#undef AIRLOCK_TEST_FREQUENCY
