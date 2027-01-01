// Uses each type of object and mob that a change touches, for tools/ci/performance.py, which says which types those are
// and adds this to the build of performance_benchmark.dm. A quiet round never uses most of them.
//
// Each one is made, clicked, hit with tools, damaged and deleted by a person beside it, on a floor of its own.
// Nothing waits here, so no other proc runs in between, and the same code makes the same calls every time. What a proc
// does after it sleeps isn't counted.

/// Turfs along each side of the floor. Odd, so that it has a middle.
#define BENCHMARK_ROOM 15
#define BENCHMARK_ROOM_FLOOR /turf/simulated/floor
/// How many of a type are processed together, to see whether each takes longer when there are more of them
#define BENCHMARK_CROWD 30
/// How often they are processed. More of them being made is only counted in the second half: some things make another
/// one once, such as a turret its cover.
#define BENCHMARK_CROWD_ROUNDS 20

/area/performance_benchmark
	name = "performance benchmark"
	requires_power = FALSE

/datum/subsystem/performance_benchmark
	/// Used on each object, by type path as text so that this compiles whether or not they exist
	var/list/tools = list(
		"/obj/item/tool/wrench",
		"/obj/item/tool/screwdriver",
		"/obj/item/tool/crowbar",
		"/obj/item/tool/wirecutters",
		"/obj/item/tool/weldingtool",
		"/obj/item/device/multitool",
		"/obj/item/stack/cable_coil",
		"/obj/item/stack/sheet/metal",
		"/obj/item/weapon/card/id",
		"/obj/item/weapon/pen",
	)
	var/turf/middle

/// Returns the results of each type in tools/ci/performance_objects.json that exists in this version of the code.
/datum/subsystem/performance_benchmark/proc/measure_objects()
	. = list()
	// The buttons in the tgui window of each type, by type
	var/list/requested = json_decode(file2text("tools/ci/performance_objects.json"))
	if(!length(requested))
		return
	var/datum/virtual_z/level = map.addVLevel(BENCHMARK_ROOM, fill_turf_type = BENCHMARK_ROOM_FLOOR)
	var/list/turfs = level.get_turfs()
	var/area/performance_benchmark/room = new
	for(var/turf/T in turfs)
		room.contents += T
	middle = turfs[round(turfs.len / 2) + 1]
	for(var/name in requested)
		var/path = text2path(name)
		if(path)
			world.log << "Measuring [name]" // The last one in the log is the one that stopped the server, if any did
			.[name] = measure_object(path, requested[name])
			sleep(world.tick_lag)
	clear_room()

/datum/subsystem/performance_benchmark/proc/clear_room()
	CURRENT_TICKLIMIT = BENCHMARK_TICK_LIMIT
	rand_seed(UNIT_TEST_RAND_SEED)
	for(var/turf/T in range(round(BENCHMARK_ROOM / 2), middle))
		for(var/atom/movable/AM in T)
			if(!istype(AM, /atom/movable/lighting_overlay) && !AM.gcDestroyed)
				attempt(GLOBAL_PROC, /proc/qdel, list(AM))
				if(AM && !AM.gcDestroyed)
					AM.loc = null // A runtime stopped its Destroy()
		if(T.type != BENCHMARK_ROOM_FLOOR)
			T.ChangeTurf(BENCHMARK_ROOM_FLOOR)

/// Calls a proc and returns the milliseconds until it is done or waits for something. A runtime only ends that proc.
/datum/subsystem/performance_benchmark/proc/attempt(datum/target, procedure, list/arguments)
	var/usage = world.tick_usage
	call_without_waiting(target, procedure, arguments)
	return (world.tick_usage - usage) * world.tick_lag // Percent of a tick, in deciseconds

/// What the times are compared with, as it is slower on a slower machine too.
/datum/subsystem/performance_benchmark/proc/loop_over_world()
	for(var/obj/O in world)
		if(O == src)
			return

/datum/subsystem/performance_benchmark/proc/call_without_waiting(datum/target, procedure, list/arguments)
	set waitfor = FALSE
	try
		if(target == GLOBAL_PROC)
			call(procedure)(arglist(arguments))
		else
			call(target, procedure)(arglist(arguments))
	catch(var/exception/E)
		world.log << "  [procedure]: [E]"

/proc/performance_benchmark_make(path, turf/T)
	new path(T)

/// Makes one, and returns it even if New() is still waiting for something.
/datum/subsystem/performance_benchmark/proc/make(path, turf/T, list/milliseconds)
	var/list/before = T.contents.Copy()
	var/cost = attempt(GLOBAL_PROC, /proc/performance_benchmark_make, list(path, T))
	if(milliseconds)
		milliseconds["New"] = cost
	for(var/atom/movable/AM in T.contents - before)
		if(AM.type == path)
			return AM

/datum/subsystem/performance_benchmark/proc/measure_object(path, list/window_actions)
	. = list()
	// Twice, for the times: the first also has what is only done once in a round, such as making an icon for the chat.
	var/list/first = list()
	var/list/second = list()
	use_object(path, window_actions, first)
	.["calls"] = use_object(path, window_actions, second)
	for(var/action in first)
		second[action] = min(first[action], second[action])
	.["milliseconds"] = second

	var/list/alone = process_crowd(path, 1)
	var/list/crowd = process_crowd(path, BENCHMARK_CROWD)
	.["round_calls"] = crowd["calls"]
	.["round_milliseconds"] = crowd["milliseconds"]
	.["crowding"] = alone["calls"] ? crowd["calls"] / alone["calls"] : 1
	.["makes"] = crowd["makes"]
	.["idle_processing"] = alone["idle_processing"]
	clear_room()

/// Does everything to one of them. Adds the milliseconds each action took to the list, and returns all proc calls.
/datum/subsystem/performance_benchmark/proc/use_object(path, list/window_actions, list/milliseconds)
	clear_room()
	var/mob/living/carbon/human/user = new(get_step(middle, WEST))
	var/mob/living/carbon/human/other = new(get_step(middle, EAST))
	for(var/mob/living/carbon/human/H in list(user, other))
		H.zone_sel = new /obj/abstract/screen/zone_sel // Only a player's mob gets one by itself
		H.zone_sel.selecting = LIMB_CHEST
	var/atom/movable/A
	var/calls = performance_benchmark_calls()

	// Procs of the object, with their arguments. Text, as only some types have them. Made anew if one deletes it.
	var/list/actions = list(
		list("examine", user),
		list("update_icon"),
		list("power_change"),
		list(ispath(path, /mob/living) ? "Life" : "process"),
		list("ui_static_data", user),
		list("ui_data", user),
		list("tgui_interact", user),
		list("ui_interact", user),
		list("attack_hand", user),
		list("attack_paw", user),
		list("attack_ghost", user),
		list("AltClick", user),
		list("CtrlClick", user),
		list("Crossed", other),
		list("Bumped", other),
	)
	if(ispath(path, /obj/item))
		actions += list(
			list("attack_self", user),
			list("attack", other, user, LIMB_CHEST),
			list("afterattack", other, user, TRUE),
			list("afterattack", middle, user, TRUE),
		)
	for(var/tool in tools)
		if(text2path(tool))
			actions += list(list("attackby", text2path(tool), user))
	for(var/action in window_actions)
		actions += list(list("ui_act", action))
	actions += list(
		list("emag_act", user),
		list("kick_act", user),
		list("bite_act", user),
		list("throw_impact", other, 3, user),
		list("emp_act", 2),
		list("bullet_act", /obj/item/projectile/beam),
		list("blob_act"),
		list("ex_act", 2),
	)

	for(var/list/action in actions)
		if(!A || A.gcDestroyed)
			A = make(path, middle, milliseconds)
			if(!A)
				break // It deletes itself at once, or can't be on a floor
		var/procedure = action[1]
		if(!hascall(A, procedure))
			continue
		var/list/arguments = action.Copy(2)
		var/obj/item/held
		switch(procedure)
			if("attackby", "bullet_act")
				var/held_path = arguments[1]
				held = new held_path(user.loc)
				arguments[1] = held
			if("attack_self", "attack", "afterattack")
				held = A
			if("ui_act")
				// Without an open window it would refuse. The buttons get no parameters.
				var/datum/tgui/window = new(user, A, "PerformanceBenchmark")
				window.status = UI_INTERACTIVE
				arguments = list(action[2], list(), window, window.state)
		// Who is doing it, as after a click. Nobody is when the game does it, such as processing.
		usr = (user in action) || procedure == "ui_act" ? user : null
		if(held && procedure != "bullet_act")
			attempt(user, "put_in_hands", list(held))
		var/cost = attempt(A, procedure, arguments)
		milliseconds[procedure] = max(milliseconds[procedure], cost)
		if(held == A && !A.gcDestroyed)
			attempt(user, "drop_item", list(A, middle, TRUE))
		else if(held && !held.gcDestroyed)
			attempt(GLOBAL_PROC, /proc/qdel, list(held))
	if(A && !A.gcDestroyed)
		milliseconds["Destroy"] = attempt(GLOBAL_PROC, /proc/qdel, list(A))
	return performance_benchmark_calls() - calls

/// Processes this many of them together. Returns the proc calls of one in a round, the milliseconds of them all in a
/// round, how many more things there are for each of them after a round, and whether the first is still processed
/// although nobody used it. That is only for what puts itself in a list for it: every machine starts in one.
/datum/subsystem/performance_benchmark/proc/process_crowd(path, amount)
	clear_room()
	var/list/crowd = list()
	for(var/i in 1 to amount)
		// Nine turfs in the middle
		var/atom/movable/A = make(path, locate(middle.x - 1 + i % 3, middle.y - 1 + round(i / 3) % 3, middle.z))
		if(A)
			crowd += A
	var/calls = 0
	var/milliseconds = 0
	var/things = 0
	for(var/half in 1 to 2)
		things = count_things()
		calls -= performance_benchmark_calls()
		for(var/round in 1 to BENCHMARK_CROWD_ROUNDS / 2)
			for(var/atom/movable/A in crowd)
				var/procedure = ismob(A) ? "Life" : "process"
				if(!A.gcDestroyed && hascall(A, procedure))
					milliseconds += attempt(A, procedure, list())
		calls += performance_benchmark_calls()
	things = count_things() - things // Since the start of the second half
	return list(
		"calls" = calls / BENCHMARK_CROWD_ROUNDS / amount,
		"milliseconds" = milliseconds / BENCHMARK_CROWD_ROUNDS,
		"makes" = things / (BENCHMARK_CROWD_ROUNDS / 2) / amount,
		"idle_processing" = crowd.len && ((crowd[1] in processing_objects) || (crowd[1] in fast_objects)),
	)

/datum/subsystem/performance_benchmark/proc/count_things()
	set background = 1
	. = 0
	for(var/atom/movable/AM in world)
		if(!AM.gcDestroyed)
			.++
