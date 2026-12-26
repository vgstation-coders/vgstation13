var/datum/subsystem/overmap/SSovermap

/**
 * # Overmap Subsystem
 *
 * Builds the map's overmap (if the map has one) once shuttles are set up, then moves travelling ships along it.
 * See code/modules/overmap/_docs.dm.
 */
/datum/subsystem/overmap
	name       = "Overmap"
	init_order = SS_INIT_OVERMAP
	priority   = SS_PRIORITY_OVERMAP
	wait       = OVERMAP_SLOW_TICK // OVERMAP_FAST_TICK while a ship flown by hand is in hyperspace
	flags      = SS_KEEP_TIMING

	/// The sector chart for this round, or null if the map has none
	var/datum/overmap/overmap
	/// Next world.time to look for shuttles that became trackable (loaded dungeons, shuttles back from CentComm)
	var/next_shuttle_scan = 0

/datum/subsystem/overmap/New()
	NEW_SS_GLOBAL(SSovermap)

/datum/subsystem/overmap/Initialize(timeofday)
	if(map?.overmap_type)
		overmap = new map.overmap_type()
		overmap.setup()
		log_startup_progress("Overmap '[overmap.name]' charted with [overmap.objects.len] objects.")
	else
		can_fire = FALSE
	..()

/datum/subsystem/overmap/fire(resumed = FALSE)
	if(!overmap)
		return
	overmap.tick()
	if(world.time >= next_shuttle_scan)
		next_shuttle_scan = world.time + 10 SECONDS
		overmap.scan_shuttles()
	wait = overmap.wants_fast_tick() ? OVERMAP_FAST_TICK : OVERMAP_SLOW_TICK

/datum/subsystem/overmap/stat_entry()
	if(!overmap)
		return ..("No overmap")
	return ..("Objects:[overmap.objects.len] Ships:[overmap.ships.len]")

// Hooks for other systems. Safe to call on maps without an overmap.

/// A planet finished generating
/datum/subsystem/overmap/proc/on_planet_generated(datum/planet_type/P)
	overmap?.register_planet(P)

/// The Deep Space Scanner (or an admin) made an encounter zone
/datum/subsystem/overmap/proc/on_encounter_generated(datum/encounter/E)
	overmap?.register_encounter(E)

/// A dungeon or fixed vault was loaded into its own vLevel
/datum/subsystem/overmap/proc/on_vlevel_loaded(datum/virtual_z/vz)
	overmap?.register_vlevel(vz)
