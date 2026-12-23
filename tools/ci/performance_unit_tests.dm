// Counts how often each unit test calls each proc, for tools/ci/performance.py, which adds this to a throwaway
// checkout. The tests are what already uses most features the way players do, so a feature that got slower shows here.

/// Proc calls by proc, by test type
var/list/performance_benchmark_tests = list()

/datum/unit_test/New()
	..()
	CURRENT_TICKLIMIT = BENCHMARK_TICK_LIMIT
	// Otherwise a test that a change adds would give those after it other random rolls.
	rand_seed(UNIT_TEST_RAND_SEED)
	world.Profile(PROFILE_CLEAR)

/datum/unit_test/Destroy()
	. = ..()
	var/list/calls = list()
	// Six column names, then six values for each proc: its name first, its calls last
	var/list/profile = world.Profile(PROFILE_REFRESH)
	for(var/i in 7 to profile.len step 6)
		if(profile[i + 5])
			calls[profile[i]] += profile[i + 5]
	global.performance_benchmark_tests["[type]"] = calls

// The runner deletes the world after the last test.
/world/Del()
	performance_benchmark_save("unit_tests", global.performance_benchmark_tests)
	performance_benchmark_done()
	..()
