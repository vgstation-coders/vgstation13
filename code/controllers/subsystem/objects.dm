var/datum/subsystem/obj/SSobj

var/list/processing_objects = list()

/datum/subsystem/obj
	name          = "Objects"
	init_order    = SS_INIT_OBJECT
	display_order = SS_DISPLAY_OBJECTS
	priority      = SS_PRIORITY_OBJECTS
	wait          = 2 SECONDS

	var/list/currentrun

/datum/subsystem/obj/New()
	NEW_SS_GLOBAL(SSobj)

/datum/subsystem/obj/Initialize()
	//Atom initialization is handled by SSatoms (INITIALIZATION_INNEW_MAPLOAD pass) before this subsystem runs.
	//This loop is short enough that it no longer needs set background (that was for the old full-world initialize() sweep, which SSatoms now handles with TICK_CHECK/stoplag).
	for(var/area/A in areas)
		if(A.areaapc)
			A.areaapc.update()
		//Toggle lights without lightswitches
		//with better area organization, a lot of this headache can be limited
		if(!A.requires_power || !A.haslightswitch)
			for(var/obj/machinery/light/L in A.lights)
				L.seton(1)
	..()

/datum/subsystem/obj/stat_entry()
	..("P:[processing_objects.len]")


/datum/subsystem/obj/fire(resumed = FALSE)
	if (!resumed)
		currentrun = global.processing_objects.Copy()

	while (currentrun.len)
		var/atom/o = currentrun[currentrun.len]
		currentrun.len--

		if (!o || o.gcDestroyed || o.timestopped)
			continue

		// > this fucking proc isn't defined on a global level.
		// > Which means I can't fucking set waitfor on all of them.
		o:process()
		if (MC_TICK_CHECK)
			return
