// What both of the builds that tools/ci/performance.py measures use: performance_benchmark.dm and
// performance_unit_tests.dm. Like them, it is only ever in a throwaway checkout.

/// The longest a proc may run in a tick before it waits, as a percentage: never.
#define BENCHMARK_TICK_LIMIT 1e30
#define BENCHMARK_FOLDER "data/performance/"

/// How many times any proc was called since the profile was last cleared
/proc/performance_benchmark_calls()
	. = 0
	var/list/profile = world.Profile(PROFILE_REFRESH) // Six column names, then six values for each proc, calls last
	for(var/i in 12 to profile.len step 6)
		. += profile[i]

/// Every proc's calls and seconds since the profile was last cleared
/proc/performance_benchmark_save_profile(name)
	file("[BENCHMARK_FOLDER][name].json") << world.Profile(PROFILE_REFRESH, "json")

/proc/performance_benchmark_save(name, list/results)
	file("[BENCHMARK_FOLDER][name].json") << json_encode(results)

/// Ends the benchmark. It saves which maps were loaded besides the station, so that the report can say which weren't.
/proc/performance_benchmark_done()
	var/list/maps = list()
	for(var/datum/map_element/ME in map_elements)
		if(ME.file_path)
			maps |= ME.file_path
	performance_benchmark_save("maps", maps)
	file("[BENCHMARK_FOLDER]done") << "The script stops the server when it sees this file."
