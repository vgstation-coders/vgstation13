// Measures what starting the server and a quiet round cost, for tools/ci/performance.py, which explains the results.
// It isn't in vgstation13.dme: that script adds it to a throwaway checkout, built with unit tests, so no server has it.
//
// The number of proc calls is what the comparison rests on, because it repeats where times don't. So nothing here may
// depend on how fast the machine is, and a random roll added in one place must not change what is rolled elsewhere:
//  - Every atom restarts the random sequence from its own position. One extra roll during startup otherwise gives the
//    whole map other loot, ruins and rock.
//  - No work is put off to the next tick because this one is full.
//  - The round is run from here, a fixed number of steps, rather than by the master controller.

/// The longest a proc may run in a tick before it waits, as a percentage: never.
#define BENCHMARK_TICK_LIMIT 1e30
/// Each step stands for this much of the round, although it only takes a tick.
#define BENCHMARK_STEP (0.5 SECONDS)
/// Steps before measuring, for the machines with nothing to do to stop processing and for the lights to come on.
#define BENCHMARK_WARMUP_STEPS 40
#define BENCHMARK_STEPS 80
/// People standing in the arrivals area. They are the only mobs that run: what animals do is too random to compare.
#define BENCHMARK_HUMANS 10
#define BENCHMARK_FOLDER "data/performance/"

/datum/subsystem/performance_benchmark
	name = "Performance benchmark"
	init_order = -100000 // Last
	flags = SS_NO_FIRE

	/// Calls and seconds that each subsystem took to initialize, by type. The first has the map loading in it.
	var/list/init_costs = list()
	/// All calls up to the end of the last subsystem that was initialized
	var/init_calls = 0
	/// Subsystems left out of the round, by type path as text so that this compiles whether or not they exist.
	/// The first three need players, the next two move animals and bots around, and garbage waits by the real clock.
	var/list/skipped = list(
		"/datum/subsystem/ticker",
		"/datum/subsystem/event",
		"/datum/subsystem/vote",
		"/datum/subsystem/bots",
		"/datum/subsystem/pathing",
		"/datum/subsystem/garbage",
	)
	/// Global lists whose length says how much there is to process
	var/list/measured_lists = list(
		"machines",
		"fast_machines",
		"processing_objects",
		"fast_objects",
		"mob_list",
		"powernets",
		"pipe_networks",
	)

var/datum/subsystem/performance_benchmark/performance_benchmark

/datum/subsystem/performance_benchmark/New()
	performance_benchmark = src

/atom/New()
	benchmark_seed()
	return ..()

/atom/initialize()
	benchmark_seed()
	return ..()

/atom/proc/benchmark_seed()
	var/turf/T = get_step(src, 0) // The turf it is on, however deep inside other things
	if(T)
		rand_seed(UNIT_TEST_RAND_SEED + T.x + T.y * 500 + T.z * 250000)

/datum/subsystem/Initialize(start_timeofday)
	. = ..()
	CURRENT_TICKLIMIT = BENCHMARK_TICK_LIMIT
	var/calls = performance_benchmark.count_calls()
	var/label = performance_benchmark.init_calls ? "[type]" : "the map"
	performance_benchmark.init_costs[label] = list(calls - performance_benchmark.init_calls, .)
	performance_benchmark.init_calls = calls

/datum/subsystem/performance_benchmark/Initialize(start_timeofday)
	var/list/results = list()
	results["startup_seconds"] = (world.timeofday - world_startup_time) / 10
	save_profile("startup")
	results["init"] = init_costs
	results["types"] = count_types()
	results["lists_after_startup"] = count_lists()
	results["round"] = run_round()
	results["lists_in_round"] = count_lists()
	file("[BENCHMARK_FOLDER]results.json") << json_encode(results)
	file("[BENCHMARK_FOLDER]done") << "The script stops the server when it sees this file."
	del(world)

/datum/subsystem/performance_benchmark/proc/save_profile(name)
	file("[BENCHMARK_FOLDER][name].json") << world.Profile(PROFILE_REFRESH, "json")

/// How many times any proc was called since the profile was last cleared
/datum/subsystem/performance_benchmark/proc/count_calls()
	. = 0
	var/list/profile = world.Profile(PROFILE_REFRESH) // Six column names, then six values for each proc, calls last
	for(var/i in 12 to profile.len step 6)
		. += profile[i]

/// How many of each type of atom and datum there are
/datum/subsystem/performance_benchmark/proc/count_types()
	set background = 1
	. = list()
	for(var/atom/A in world)
		.["[A.type]"]++
	for(var/datum/D)
		.["[D.type]"]++

/datum/subsystem/performance_benchmark/proc/count_lists()
	. = list()
	for(var/name in measured_lists)
		var/list/L = global.vars[name]
		if(islist(L))
			.[name] = L.len

/// Fires every subsystem as often as a round would. Returns the fires, calls and milliseconds of each, by type.
/datum/subsystem/performance_benchmark/proc/run_round()
	. = list()
	world.tick_lag = config.Ticklag
	CURRENT_TICKLIMIT = BENCHMARK_TICK_LIMIT

	var/list/humans = list()
	for(var/i in 1 to BENCHMARK_HUMANS)
		humans += new /mob/living/carbon/human(pick(latejoin))

	var/list/subsystems = list()
	for(var/datum/subsystem/SS in Master.subsystems)
		if(!(SS.flags & SS_NO_FIRE) && SS.can_fire && !("[SS.type]" in skipped))
			subsystems += SS
			.["[SS.type]"] = list(0, 0, 0)

	for(var/step in 1 to BENCHMARK_WARMUP_STEPS + BENCHMARK_STEPS)
		var/measuring = step > BENCHMARK_WARMUP_STEPS
		if(step == BENCHMARK_WARMUP_STEPS + 1)
			world.Profile(PROFILE_CLEAR)
		var/calls = measuring && count_calls()
		for(var/datum/subsystem/SS in subsystems)
			// The wait of an SS_TICKER subsystem is in ticks: they fire every step
			if(!(SS.flags & SS_TICKER) && step % max(1, round(SS.wait / BENCHMARK_STEP)))
				continue
			rand_seed(UNIT_TEST_RAND_SEED + step)
			var/usage = world.tick_usage
			fire_subsystem(SS, humans)
			if(measuring)
				var/list/cost = .["[SS.type]"]
				cost[1]++
				cost[3] += (world.tick_usage - usage) * world.tick_lag // Percent of a tick, in deciseconds
				var/calls_now = count_calls()
				cost[2] += calls_now - calls
				calls = calls_now
		sleep(world.tick_lag)
	save_profile("round")

/datum/subsystem/performance_benchmark/proc/fire_subsystem(datum/subsystem/SS, list/humans)
	var/list/all_mobs = mob_list
	if(SS == SSmob)
		mob_list = humans
	SS.state = SS_RUNNING // What the master controller sets. MC_TICK_CHECK stops the subsystem otherwise.
	SS.ignite()
	SS.state = SS_IDLE
	mob_list = all_mobs
