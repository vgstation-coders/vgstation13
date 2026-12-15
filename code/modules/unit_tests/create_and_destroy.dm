// Create and destroy: makes and deletes every /atom/movable type and looks for hard deletions.
// It takes a few minutes, so it is a nightly test: CI runs it every night, alone (.github/workflows/nightly.yml).
//
// qdel() calls Destroy(), which has to drop every reference other things hold to the object.
// If something still holds one, BYOND can't free it, and SSgarbage del()s it 30 seconds later:
// a hard deletion, which makes BYOND search the whole world for references and stalls the server.
// See https://hackmd.io/@PowerfulBacon/guide_to_harddels
//
// This test makes every /atom/movable type alone on a private vLevel and qdel()s it, with SSgarbage
// paused. Every object queued meanwhile (the type itself, its contents, whatever its Destroy()
// deleted) is charged to the type being tested. After the GC's 30 seconds, whatever is still alive
// would be hard deleted. One search of the world then names the vars still holding each of them,
// which is what a Destroy() has to clear.
//
// create_and_destroy_known.dm lists the types known to leave hard deletions when made and deleted: the
// burn-down backlog. They are logged, but only a type that isn't on that list fails the test.
// Fix one, then take it off the list.

#define HARDDEL_VLEVEL_SIZE 9
// Same wait as GC_COLLECTION_TIMEOUT in garbage.dm.
#define HARDDEL_GC_DELAY (30 SECONDS)
#define HARDDEL_MAX_HOLDERS 4

/datum/unit_test/create_and_destroy
	// Twelve thousand types' New() and Destroy() leave the world in no state for other tests, so it runs alone.
	nightly = TRUE
	// It makes everything on a vLevel of its own.
	uses_test_area = FALSE
	var/datum/virtual_z/vz
	var/turf/spawn_turf
	// Type being made and deleted. While set, runtimes are recorded against it instead of failing the test.
	var/current_path
	// "\ref" of each queued object -> the type whose test queued it.
	var/list/queued_by = list()
	// "\ref" -> type, for each queued object still alive after the wait.
	var/list/survivors = list()
	// type -> list of runtimes seen while testing it.
	var/list/runtimes = list()
	// Types whose Destroy() never reached /datum/Destroy(), so the GC skips them and they just leak.
	var/list/not_destroyed = list()
	var/tested = 0

/datum/unit_test/create_and_destroy/start()
	vz = map.addVLevel(HARDDEL_VLEVEL_SIZE, HARDDEL_VLEVEL_SIZE, fill_turf_type = /turf/simulated/floor)
	var/center = round(HARDDEL_VLEVEL_SIZE / 2) + 1
	spawn_turf = locate(vz.x(center), vz.y(center), vz.z())

	// With the GC paused and its queue emptied, whatever is in the queue after a type was queued by that type.
	SSgarbage.can_fire = FALSE
	var/list/saved_queue = SSgarbage.queue.Copy()
	SSgarbage.queue.Cut()
	var/list/ignored = get_ignored_types()
	var/last_qdel = world.timeofday
	for(var/path in typesof(/atom/movable))
		if(ignored[path])
			continue
		test_type(path)
		last_qdel = world.timeofday
		CHECK_TICK

	// Anything held only by a spawn() or sleep() that ends within the GC's wait is freed in time.
	// What gets queued during the wait hasn't had its 30 seconds, so it stays out of the test.
	current_path = "(after the last type)"
	while(world.timeofday < last_qdel + HARDDEL_GC_DELAY)
		sleep(1 SECONDS)
	current_path = null
	find_survivors()
	report()

	// Give the survivors back to the GC, oldest first, to be hard deleted as they would have been.
	// Doing it here would cost minutes, since every del() searches the world.
	var/list/queued_while_waiting = SSgarbage.queue
	SSgarbage.queue = saved_queue
	for(var/ref in survivors)
		saved_queue[ref] = last_qdel
	for(var/ref in queued_while_waiting)
		saved_queue[ref] = queued_while_waiting[ref]
	SSgarbage.can_fire = TRUE

// Types that can't exist on their own, or that would wreck the test area or the round.
/datum/unit_test/create_and_destroy/proc/get_ignored_types()
	var/list/ignored = list()
	var/list/paths = list()
	// Owned by a turf or another atom, never made alone.
	paths += typesof(/atom/movable/lighting_overlay)
	paths += typesof(/atom/movable/border_dummy)
	paths += typesof(/mob/virtualhearer)
	// Shared viewers that refuse qdel() by design.
	paths += typesof(/mob/dview)
	// Eats the test area and everything near it.
	paths += typesof(/obj/machinery/singularity)
	for(var/path in paths)
		ignored[path] = TRUE
	return ignored

// current_path stays set until the next type, so a spawn() from this one that runtimes later is charged to it.
/datum/unit_test/create_and_destroy/proc/test_type(path)
	tested++
	current_path = path
	var/atom/movable/thing = new path(spawn_turf)
	if(thing)
		qdel(thing)
		if(!thing.gcDestroyed)
			not_destroyed[path] = TRUE
		thing = null
	clear_area()
	charge_queue(path)

// Charges everything queued since the last call to path. A ref BYOND reused for a newer object goes to the newer one.
/datum/unit_test/create_and_destroy/proc/charge_queue(path)
	var/list/queue = SSgarbage.queue
	for(var/ref in queue)
		queued_by[ref] = path
	queue.Cut()

// Deletes whatever New() or Destroy() left behind and puts back the floor.
/datum/unit_test/create_and_destroy/proc/clear_area()
	for(var/turf/T in vz.get_turfs())
		for(var/atom/movable/AM in T)
			if(!istype(AM, /atom/movable/lighting_overlay))
				qdel(AM)
		if(T.type != /turf/simulated/floor)
			T.ChangeTurf(/turf/simulated/floor)

// Runtimes reach the running test through world/Error(). Charge them to the type being tested.
/datum/unit_test/create_and_destroy/fail(reason, file, line)
	if(!current_path)
		return ..()
	if(!runtimes[current_path])
		runtimes[current_path] = list()
	var/list/L = runtimes[current_path]
	var/list/lines = splittext(reason, "\n")
	var/first_line = lines[1]
	var/at = findtext(first_line, "Runtime in ")
	L |= at ? copytext(first_line, at + 11) : first_line

// Same test as SSgarbage.fire(): still there, and destroyed.
/datum/unit_test/create_and_destroy/proc/find_survivors()
	for(var/ref in queued_by)
		var/datum/D = locate(ref)
		if(D && D.gcDestroyed)
			survivors[ref] = D.type

/datum/unit_test/create_and_destroy/proc/report()
	var/list/known = get_known_hard_dels()
	var/list/holders = find_holders()
	// Tested type -> (type left alive -> what holds the first one found).
	var/list/left = list()
	for(var/ref in survivors)
		var/source = queued_by[ref]
		var/path = survivors[ref]
		if(!left[source])
			left[source] = list()
		var/list/L = left[source]
		if(!L[path])
			var/list/info = holders[ref]
			L[path] = info.Join("; ")

	// Something left alive is excused if the type that left it is on the list, or if it is itself
	// on the list: a listed type made by some other type's New() still hard deletes the same way.
	var/list/new_hard_dels = list()
	for(var/source in left)
		var/list/L = left[source]
		for(var/path in L)
			var/line = "[source] | [path == source ? "itself" : path]: [L[path]]"
			world.log << "HARDDEL: [line]"
			if(!known[source] && !known[path])
				new_hard_dels += line
	for(var/path in not_destroyed)
		world.log << "HARDDEL-LEAK: [path] | Destroy() never reached /datum/Destroy(), so the GC skips it and it stays in the world"
	for(var/path in runtimes)
		var/list/L = runtimes[path]
		world.log << "HARDDEL-RUNTIME: [path] | [L.Join(" ; ")]"
	for(var/path in known)
		if(!left[path])
			world.log << "HARDDEL-FIXED: [path] left nothing behind this time; if it's fixed, take it off the list in create_and_destroy_known.dm"
	world.log << "HARDDEL-SUMMARY: [tested] types made and deleted, [survivors.len] objects would be hard deleted, left by [left.len] types ([new_hard_dels.len] not covered by the known list), [not_destroyed.len] types leak, [runtimes.len] types runtimed"

	for(var/line in new_hard_dels)
		// No file or line: the fault is in the type's Destroy(), not in this test.
		fail("Hard deletes: [line]", "")

// One pass over every var in the world, looking for the survivors.
// Returns "\ref" -> list of descriptions: how many references it has, and the first few vars found holding it.
/datum/unit_test/create_and_destroy/proc/find_holders()
	. = list()
	if(!survivors.len)
		return
	var/list/ref_counts = list()
	for(var/ref in survivors)
		ref_counts[ref] = count_refs(ref)
	// Held for the length of the search only: object -> its "\ref".
	var/list/targets = list()
	for(var/ref in survivors)
		var/datum/D = locate(ref)
		if(D)
			targets[D] = ref
	var/list/found = list()
	var/list/seen_lists = list()
	for(var/varname in global.vars)
		var/value = global.vars[varname]
		if(isdatum(value))
			if(targets[value])
				add_holder(found, targets[value], null, "global var [varname]")
		else if(islist(value))
			search_list(value, null, "global var [varname]", targets, found, seen_lists)
	for(var/datum/thing in world)
		search_datum(thing, targets, found, seen_lists)
		CHECK_TICK
	for(var/datum/thing)
		if(thing != src)
			search_datum(thing, targets, found, seen_lists)
		CHECK_TICK
	targets = null

	for(var/ref in survivors)
		var/list/L = found[ref]
		var/found_count = L ? L[1] : 0
		var/list/info = list("[ref_counts[ref]] reference\s")
		if(L)
			info += L.Copy(2)
		var/atom/movable/AM = locate(ref)
		if(istype(AM) && AM.loc)
			found_count++
			info += "still inside [AM.loc.type]"
		AM = null
		if(ref_counts[ref] > found_count)
			info += "[ref_counts[ref] - found_count] not in any var (a sleeping proc's local, or held by BYOND itself)"
		.[ref] = info

// References to the object from anything but this proc.
/datum/unit_test/create_and_destroy/proc/count_refs(ref)
	var/datum/D = locate(ref)
	return refcount(D) - 1

/datum/unit_test/create_and_destroy/proc/search_datum(datum/thing, list/targets, list/found, list/seen_lists)
	try
		for(var/varname in thing.vars)
			if(varname == "vars" || varname == "contents" || varname == "overlays" || varname == "underlays" || varname == "verbs")
				continue
			var/value = thing.vars[varname]
			if(isdatum(value))
				if(targets[value])
					add_holder(found, targets[value], thing, value == thing ? "[varname] (itself)" : varname)
			else if(islist(value))
				search_list(value, thing, varname, targets, found, seen_lists)
	catch

// Labels are only built for nested lists and hits, since this runs on every list in the world.
/datum/unit_test/create_and_destroy/proc/search_list(list/L, datum/owner, label, list/targets, list/found, list/seen_lists)
	if(seen_lists[L])
		return
	seen_lists[L] = TRUE
	for(var/key in L)
		var/value = null
		if(!isnum(key))
			try // Some built-in lists can't be read as associative.
				value = L[key]
			catch
		if(isdatum(key) && targets[key])
			add_holder(found, targets[key], owner, "[label]\[key\]")
		if(isdatum(value) && targets[value])
			add_holder(found, targets[value], owner, "[label]\[[key]\]")
		if(islist(key))
			search_list(key, owner, "[label]\[list\]", targets, found, seen_lists)
		if(islist(value))
			search_list(value, owner, "[label]\[[key]\]", targets, found, seen_lists)

// found["\ref"] is list(number of holders found, first few holder descriptions...).
/datum/unit_test/create_and_destroy/proc/add_holder(list/found, ref, datum/owner, label)
	if(!found[ref])
		found[ref] = list(0)
	var/list/L = found[ref]
	L[1]++
	if(L.len <= HARDDEL_MAX_HOLDERS)
		L += owner ? "[owner.type][owner.gcDestroyed ? " (qdel'd)" : ""].[label]" : label

#undef HARDDEL_VLEVEL_SIZE
#undef HARDDEL_GC_DELAY
#undef HARDDEL_MAX_HOLDERS
