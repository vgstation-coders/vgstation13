// SSatoms batches: the atoms a map load creates initialize together when SSatoms.map_loader_stop() runs.
//
// A deferred atom's initialize() gets only mapload, not the arguments given to new after the location, so a
// type that needs them keeps them in a var from its own New(). These tests open a batch with map_loader_begin()
// around the same new call the type's real creator makes (as the loader does around a whole map), so its
// initialize() runs from the batch.
//
// While a batch initializes, its atoms get mapload TRUE. When it yields, atoms the rest of the game creates
// meanwhile are not part of it and initialize as they would outside it.

/datum/unit_test/map_load_batch
	abstract_type = /datum/unit_test/map_load_batch

/// Records how it was initialized.
/obj/unit_test_init_probe
	var/initialize_count = 0
	var/got_mapload = null
	var/late_ran = FALSE

/obj/unit_test_init_probe/initialize(mapload)
	. = ..()
	initialize_count++
	got_mapload = mapload
	return INITIALIZE_HINT_LATELOAD

/obj/unit_test_init_probe/LateInitialize()
	late_ran = TRUE

// CreateAtoms() yields when the tick runs out. An atom created by other code meanwhile is not in the batch:
// it gets mapload FALSE and its LateInitialize() runs from its new, and an atom of the batch that something
// else initialized meanwhile isn't initialized again.
/datum/unit_test/map_load_batch/yield/start()
	var/turf/T = get_test_turf(1, 1)
	var/batch = "unit test batch [type]"
	SSatoms.map_loader_begin(batch)
	var/obj/unit_test_init_probe/first = new(T)
	var/obj/unit_test_init_probe/second = new(T)
	if(first.initialized || second.initialized)
		fail("Atoms created while a batch is open: expected them deferred, found them initialized")

	var/old_limit = CURRENT_TICKLIMIT
	var/list/seen = list()
	spawn(0) // Runs once the batch yields
		CURRENT_TICKLIMIT = old_limit
		seen["state"] = SSatoms.initialized
		var/obj/unit_test_init_probe/outsider = new(T)
		seen["outsider"] = outsider
		seen["late ran right after new"] = outsider.late_ran
		SSatoms.InitAtom(first, FALSE, list(FALSE)) // As if another initializer got to it first
	CURRENT_TICKLIMIT = -1 // So CreateAtoms() yields before its first atom
	SSatoms.map_loader_stop(batch)
	if(CURRENT_TICKLIMIT == -1)
		CURRENT_TICKLIMIT = old_limit

	var/obj/unit_test_init_probe/outsider = seen["outsider"]
	if(!outsider)
		fail("Expected the batch to yield before its first atom and the spawned proc to run meanwhile, it didn't")
		return
	if(seen["state"] != INITIALIZATION_INNEW_REGULAR)
		fail("While the batch yields: expected SSatoms.initialized [INITIALIZATION_INNEW_REGULAR], found [seen["state"]]")
	if(outsider.got_mapload != FALSE)
		fail("Atom created while the batch yields: expected initialize() to get mapload FALSE, it got [outsider.got_mapload]")
	if(!seen["late ran right after new"])
		fail("Atom created while the batch yields: expected its LateInitialize() to have run when new returned, it hadn't")
	if(outsider in SSatoms.late_init_atoms)
		fail("Atom created while the batch yields: expected it out of SSatoms.late_init_atoms, found it there")
	if(first.initialize_count != 1)
		fail("Batch atom initialized by other code while the batch yields: expected initialize() to run once, it ran [first.initialize_count] times")
	if(second.got_mapload != TRUE)
		fail("Batch atom: expected initialize() to get mapload TRUE, it got [second.got_mapload]")
	if(!second.late_ran)
		fail("Batch atom: expected its LateInitialize() to have run when map_loader_stop() returned, it hadn't")
	if(SSatoms.initialized != INITIALIZATION_INNEW_REGULAR)
		fail("After the batch: expected SSatoms.initialized [INITIALIZATION_INNEW_REGULAR], found [SSatoms.initialized]")

/// Makes another probe from its LateInitialize(), as a corpse landmark makes its corpse and blood
/obj/unit_test_init_probe/parent
	var/obj/unit_test_init_probe/child

/obj/unit_test_init_probe/parent/LateInitialize()
	..()
	child = new /obj/unit_test_init_probe(loc)

// An atom made by a LateInitialize() of the batch that asks for its own gets it before map_loader_stop() returns
/datum/unit_test/map_load_batch/late_from_late/start()
	var/batch = "unit test batch [type]"
	SSatoms.map_loader_begin(batch)
	var/obj/unit_test_init_probe/parent/parent = new(get_test_turf(1, 1))
	SSatoms.map_loader_stop(batch)
	if(!parent.late_ran)
		fail("Batch atom: expected its LateInitialize() to have run when map_loader_stop() returned, it hadn't")
		return
	if(!parent.child?.initialized)
		fail("Atom made by a batch atom's LateInitialize(): expected it made and initialized, found [parent.child ? "it uninitialized" : "none"]")
		return
	if(!parent.child.late_ran)
		fail("Atom made by a batch atom's LateInitialize(): expected its own LateInitialize() to have run, it hadn't")
	if(parent.child in SSatoms.late_init_atoms)
		fail("Atom made by a batch atom's LateInitialize(): expected it out of SSatoms.late_init_atoms, found it there")

// A load late-initializes only its own atoms. Another load's may wait for atoms that load hasn't initialized yet,
// while that one yields.
/datum/unit_test/map_load_batch/late_owner/start()
	var/obj/unit_test_init_probe/others = new(get_test_turf(2, 1))
	others.late_ran = FALSE
	SSatoms.late_init_atoms[others] = "unit test: another load"
	var/batch = "unit test batch [type]"
	SSatoms.map_loader_begin(batch)
	var/obj/unit_test_init_probe/own = new(get_test_turf(1, 1))
	SSatoms.map_loader_stop(batch)
	var/still_waiting = (others in SSatoms.late_init_atoms)
	SSatoms.late_init_atoms -= others
	if(!own.late_ran)
		fail("Batch atom: expected its LateInitialize() to have run when map_loader_stop() returned, it hadn't")
	if(others.late_ran)
		fail("Another load's atom: expected its LateInitialize() left to that load, this batch ran it")
	if(!still_waiting)
		fail("Another load's atom: expected it still in SSatoms.late_init_atoms, it was taken out")

/// Makes another probe from its initialize(), as a spawner does
/obj/unit_test_init_probe/maker
	var/obj/unit_test_init_probe/made

/obj/unit_test_init_probe/maker/initialize(mapload)
	. = ..()
	made = new /obj/unit_test_init_probe(loc)

// map_loader_stop() returns what the batch's initialize() procs made too, so a map load connects the pipes a
// spawner makes along with the mapped ones
/datum/unit_test/map_load_batch/made_while_initializing/start()
	var/batch = "unit test batch [type]"
	SSatoms.map_loader_begin(batch)
	var/obj/unit_test_init_probe/maker/maker = new(get_test_turf(1, 1))
	var/list/initialized_atoms = SSatoms.map_loader_stop(batch)
	if(!maker.made?.initialized)
		fail("Atom made by a batch atom's initialize(): expected it made and initialized, found [maker.made ? "it uninitialized" : "none"]")
		return
	if(maker.made.got_mapload != TRUE)
		fail("Atom made by a batch atom's initialize(): expected mapload TRUE, it got [maker.made.got_mapload]")
	if(!(maker in initialized_atoms))
		fail("Batch atom: expected it in what map_loader_stop() returned, it isn't")
	if(!(maker.made in initialized_atoms))
		fail("Atom made by a batch atom's initialize(): expected it in what map_loader_stop() returned, it isn't")

/// Makes one item where it is mapped
/obj/abstract/map/spawner/unit_test_closet
	to_spawn = list(/obj/item/unit_test_closet_filler)

/obj/item/unit_test_closet_filler

// A closed closet holds what the spawners mapped on its tile make, whichever of them the map lists first
/datum/unit_test/map_load_batch/closet_spawner/start()
	var/batch = "unit test batch [type]"
	SSatoms.map_loader_begin(batch)
	var/obj/structure/closet/closet = allocate(/obj/structure/closet, get_test_turf(1, 1))
	allocate(/obj/abstract/map/spawner/unit_test_closet, get_test_turf(1, 1))
	SSatoms.map_loader_stop(batch)
	if(!(locate(/obj/item/unit_test_closet_filler) in closet))
		fail("Closet listed before a spawner: expected the spawned item in it, found [(locate(/obj/item/unit_test_closet_filler) in get_test_turf(1, 1)) ? "it on the floor" : "none"]")

// Map loads don't nest: one can't start while another places its atoms, or from an atom's setup during a load.
// They may take turns while one yields.
/datum/unit_test/map_load_batch/no_nesting/start()
	var/batch = "unit test batch [type]"
	TEST_ASSERT(SSatoms.map_loader_begin(batch), "Expected a map load to start with none open")
	var/nested = SSatoms.map_loader_begin("[batch] nested")
	var/obj/unit_test_init_probe/nester/nester = new(get_test_turf(1, 1))
	SSatoms.map_loader_stop(batch)
	if(nested)
		fail("Expected a map load started while another places its atoms to be refused, it started")
	if(isnull(nester.nested_started))
		fail("Expected the batch atom to have tried to start a map load from its initialize(), it didn't run")
	else if(nester.nested_started)
		fail("Expected a map load started from a batch atom's initialize() to be refused, it started")
	if(SSatoms.open_batch)
		fail("Expected no map load open after map_loader_stop(), found [SSatoms.open_batch[1]]")
	if(SSatoms.initialized != INITIALIZATION_INNEW_REGULAR)
		fail("After the refused map loads: expected SSatoms.initialized [INITIALIZATION_INNEW_REGULAR], found [SSatoms.initialized]")

	// Taking turns: one yields, and another starts and ends meanwhile
	TEST_ASSERT(SSatoms.map_loader_begin(batch), "Expected a map load to start again once the other ended")
	SSatoms.map_loader_pause(batch)
	var/other_started = SSatoms.map_loader_begin("[batch] other")
	if(other_started)
		SSatoms.map_loader_stop("[batch] other")
	SSatoms.map_loader_resume(batch)
	SSatoms.map_loader_stop(batch)
	if(!other_started)
		fail("Expected a map load to start while another yields, it was refused")

/// Tries to start a map load from its initialize(), as a map spawner might
/obj/unit_test_init_probe/nester
	var/nested_started = null

/obj/unit_test_init_probe/nester/initialize(mapload)
	. = ..()
	nested_started = SSatoms.map_loader_begin("unit test nested load from initialize()")
	if(nested_started)
		SSatoms.map_loader_stop("unit test nested load from initialize()")

// A requests console makes its landline in New(), so on a map the landline is in the batch too
/datum/unit_test/map_load_batch/landline/start()
	var/batch = "unit test batch [type]"
	SSatoms.map_loader_begin(batch)
	var/obj/machinery/requests_console/console = new(get_test_turf(1, 1))
	SSatoms.map_loader_stop(batch)

	var/obj/landline/landline = console.landline
	if(!landline?.initialized)
		fail("Requests console from a batch: expected an initialized landline, found [landline ? "it uninitialized" : "none"]")
		return
	if(landline.attached_to != console)
		fail("Requests console from a batch: expected its landline attached to it, found [landline.attached_to]")
	if(landline.linked_phone?.linked_landline != landline)
		fail("Requests console from a batch: expected its landline's phone linked back to the landline, found [landline.linked_phone]")
	qdel(console)

// A weed node is its own node: the weeds it grows join it, and so does the node itself
/datum/unit_test/map_load_batch/weed_node/start()
	var/batch = "unit test batch [type]"
	SSatoms.map_loader_begin(batch)
	var/obj/effect/alien/weeds/node/node = new(get_test_turf(1, 1))
	SSatoms.map_loader_stop(batch)
	check_node(node, "Weed node from a batch")

	node = new(get_test_turf(2, 1))
	check_node(node, "Weed node created mid-round")

/datum/unit_test/map_load_batch/weed_node/proc/check_node(obj/effect/alien/weeds/node/node, context)
	if(!node.initialized)
		fail("[context]: expected it initialized, it isn't")
	if(node.linked_node != node)
		fail("[context]: expected it linked to itself, found [node.linked_node]")
	if(!(node in node.connected_weeds))
		fail("[context]: expected it among its own connected weeds, it isn't")
	qdel(node)

/datum/climate/unit_test/New()
	return // No virtual z-level, no weather system

/datum/weather/unit_test
	precip_intensity = WEATHER_SEVERE

/datum/weather/unit_test/New()
	return

// A climate makes its weather holder with new(null, climate), at the start of the round before SSatoms runs
/datum/unit_test/map_load_batch/weather_holder/start()
	var/datum/climate/unit_test/climate = new
	climate.current_weather = new /datum/weather/unit_test
	var/batch = "unit test batch [type]"
	SSatoms.map_loader_begin(batch)
	var/obj/effect/weather_holder/blizzard/holder = new(null, climate)
	SSatoms.map_loader_stop(batch)
	check_holder(holder, climate, "Weather holder from a batch")

	holder = new(null, climate)
	check_holder(holder, climate, "Weather holder created mid-round")

/datum/unit_test/map_load_batch/weather_holder/proc/check_holder(obj/effect/weather_holder/holder, datum/climate/climate, context)
	if(!holder.initialized)
		fail("[context]: expected it initialized, it isn't")
	if(holder.parent_climate != climate)
		fail("[context]: expected its climate to be the one given to new, found [holder.parent_climate]")
	// The blizzard holder has three snowfall overlays at severe weather, two otherwise
	if(length(holder.overlays) != 3)
		fail("[context]: expected the climate's severe weather shown with 3 overlays, found [length(holder.overlays)]")
	qdel(holder)

// The asteroid temple's map element makes item mimics copying an object, at the start of the round before SSatoms runs
/datum/unit_test/map_load_batch/item_mimic/start()
	var/obj/item/tool/crowbar/original = new(get_test_turf(0, 0))
	var/batch = "unit test batch [type]"
	SSatoms.map_loader_begin(batch)
	var/mob/living/simple_animal/hostile/mimic/crate/item/mimic = new(get_test_turf(1, 1), original)
	SSatoms.map_loader_stop(batch)
	check_mimic(mimic, original, "Item mimic from a batch")

	mimic = new(get_test_turf(2, 1), original)
	check_mimic(mimic, original, "Item mimic created mid-round")

/datum/unit_test/map_load_batch/item_mimic/proc/check_mimic(mob/living/simple_animal/hostile/mimic/crate/item/mimic, obj/original, context)
	if(!mimic.initialized)
		fail("[context]: expected it initialized, it isn't")
	if(mimic.copied_object != original.type)
		fail("[context]: expected it disguised as [original.type], found [mimic.copied_object]")
	if(mimic.icon_state != initial(original.icon_state))
		fail("[context]: expected the icon state of [original.type], \"[initial(original.icon_state)]\", found \"[mimic.icon_state]\"")
