var/datum/subsystem/burnable/SSburnable
var/list/zone/burnable_zones_processing = list() // Every zone of at least AUTOIGNITION_TRIGGER. See /zone/proc/check_for_events()

// Sets flammable things on fire that are in a hot zone, and makes the ones smoke that are close to catching fire.
/datum/subsystem/burnable
	name          = "Burnable"
	wait          = SS_WAIT_BURNABLE
	flags         = SS_KEEP_TIMING
	priority      = SS_PRIORITY_BURNABLE
	display_order = SS_DISPLAY_BURNABLE

	var/list/turf/simulated/currentrun = list() // The turfs of the hot zones
	var/list/obj/item/currentrun_smouldering = list()
	var/list/obj/item/smouldering = list() // Items that smoke. Not all of them are still in a hot zone
	var/next_smoulder = 0 // world.time at which those are next gone through

/datum/subsystem/burnable/New()
	NEW_SS_GLOBAL(SSburnable)

/datum/subsystem/burnable/stat_entry()
	..("P:[burnable_zones_processing.len]|S:[smouldering.len]")

/datum/subsystem/burnable/fire(var/resumed = FALSE)
	if(!resumed)
		currentrun = list()
		for(var/zone/Z in burnable_zones_processing)
			currentrun += Z.contents
		if(world.time >= next_smoulder)
			next_smoulder = world.time + 10 SECONDS
			currentrun_smouldering = smouldering.Copy()

	while(currentrun_smouldering.len)
		var/obj/item/I = currentrun_smouldering[currentrun_smouldering.len]
		currentrun_smouldering.len--

		I?.smoulder()

		if (MC_TICK_CHECK)
			return

	while(currentrun.len)
		var/turf/simulated/T = currentrun[currentrun.len]
		currentrun.len--

		if(istype(T)) // It may have changed since this run started
			T.autoignite()

		if (MC_TICK_CHECK)
			return
