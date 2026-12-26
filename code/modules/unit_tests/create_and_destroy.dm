// Create and destroy: makes and deletes every /atom/movable type and looks for hard deletions.
// It takes a few minutes, so it is a nightly test: CI runs it every night, alone (.github/workflows/nightly.yml).
//
// qdel() calls Destroy(), which has to drop every reference other things hold to the object.
// If something still holds one, BYOND can't free it, and SSgarbage del()s it 30 seconds later:
// a hard deletion, which makes BYOND search the whole world for references and stalls the server.
// See https://hackmd.io/@PowerfulBacon/guide_to_harddels
//
// This test makes every /atom/movable type alone on a private vLevel and qdel()s it, with SSgarbage
// paused. Every object queued by its New() and Destroy() (the type itself, its contents, whatever its
// Destroy() deleted) is charged to the type being tested. What a spawn(), a timer or a subsystem queues
// can come from any type tested before, so it is only logged. After the GC's 30 seconds, whatever is
// still alive would be hard deleted. One search of the world then names the vars still holding each of
// them, which is what a Destroy() has to clear.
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
	// Type being made and deleted, or the last one made while the server runs between two types.
	var/current_path
	// TRUE while the tested types' code runs, whose runtimes are charged instead of failing the test.
	// A runtime in this test's own code fails it.
	var/redirect_runtimes = FALSE
	// TRUE while each object queued is charged to something. Not during the wait: those haven't had their 30 seconds.
	var/recording = FALSE
	// "\ref" of each queued object -> what it is charged to: see charge_to().
	var/list/queued_by = list()
	// "\ref" -> type, for each queued object still alive after the wait.
	var/list/survivors = list()
	// Tested type or late_source() -> list of runtimes charged to it.
	var/list/runtimes = list()
	// Tested type or late_source() -> types it left whose Destroy() never reached /datum/Destroy(). The GC skips
	// those, so they would just stay in the world.
	var/list/not_destroyed = list()
	var/tested = 0
	// Tested types whose own instance was destroyed but never reached queued(). Anything but 0 means the hook in
	// SSgarbage.addTrash() is broken, and the test would see no hard deletions at all.
	var/unreported = 0
	// Types whose New() or Destroy() slept.
	var/slept = 0

/datum/unit_test/create_and_destroy/start()
	vz = map.addVLevel(HARDDEL_VLEVEL_SIZE, HARDDEL_VLEVEL_SIZE, fill_turf_type = /turf/simulated/floor)
	var/center = round(HARDDEL_VLEVEL_SIZE / 2) + 1
	spawn_turf = locate(vz.x(center), vz.y(center), vz.z())

	// world/Error() silences a runtime that repeats too fast, before it reaches fail(), so a Destroy() runtime
	// shared by many types would be recorded for only a few of them.
	var/saved_error_limit = config.error_limit
	config.error_limit = INFINITY
	for(var/error_id in global.error_cooldown)
		global.error_cooldown[error_id] = 0

	// SSgarbage.addTrash() hands each object queued to queued(). The GC is paused, and its queue kept short.
	SSgarbage.can_fire = FALSE
	var/list/saved_queue = SSgarbage.queue.Copy()
	SSgarbage.queue.Cut()
	recording = TRUE
	var/list/ignored = get_ignored_types()
	for(var/path in typesof(/atom/movable))
		if(ignored[path])
			continue
		var/type_slept = test_type(path)
		if(type_slept)
			slept++
		if(let_server_run() || type_slept)
			// What the server left on the vLevel meanwhile would otherwise be deleted as the next type's.
			clear_area()
		SSgarbage.queue.Cut()
	recording = FALSE
	if(unreported)
		fail("[unreported] of [tested] types were destroyed without SSgarbage.addTrash() handing them to queued(), so this test can't see what they leave behind", __FILE__, __LINE__)

	// Anything held only by a spawn() or sleep() that ends within the GC's wait is freed in time.
	// What gets queued during the wait hasn't had its 30 seconds, so it stays out of the test.
	// world.time, unlike world.timeofday, doesn't go back to 0 at midnight.
	var/wait_until = world.time + HARDDEL_GC_DELAY
	while(world.time < wait_until)
		let_server_run(1 SECONDS)
	find_survivors()
	report()

	// Give the survivors back to the GC, which hard deletes them on its next run as it would have.
	// Doing it here would cost minutes, since every del() searches the world.
	var/list/queued_while_waiting = SSgarbage.queue
	SSgarbage.queue = saved_queue
	var/expired = world.timeofday - HARDDEL_GC_DELAY
	for(var/ref in survivors)
		saved_queue[ref] = expired
	for(var/ref in queued_while_waiting)
		saved_queue[ref] = queued_while_waiting[ref]
	SSgarbage.can_fire = TRUE
	config.error_limit = saved_error_limit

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

// Makes and deletes one type, then clears what it left on the vLevel. Returns TRUE if its New() or Destroy()
// slept: the rest of the server ran meanwhile, so what is on the vLevel may not be its own, and is left for
// the caller to clear as late.
/datum/unit_test/create_and_destroy/proc/test_type(path)
	tested++
	current_path = path
	var/time = world.time
	redirect_runtimes = TRUE
	var/atom/movable/thing = new path(spawn_turf)
	if(thing)
		qdel(thing)
		// qdel() queues whatever Destroy() reached /datum/Destroy(), so the hook must have reported it.
		if(thing.gcDestroyed && isnull(queued_by["\ref[thing]"]))
			unreported++
		check_destroyed(thing)
		thing = null
	redirect_runtimes = FALSE
	if(world.time != time)
		return TRUE
	clear_area()
	return FALSE

// What a queued object, a runtime or a leak is charged to. The tested type if test_type() is on the stack,
// which it stays on while the type's New() or Destroy() sleeps. Otherwise it is a spawn(), a timer or a subsystem,
// with a stack of its own: late_source().
/datum/unit_test/create_and_destroy/proc/charge_to()
	for(var/callee/C = caller; C; C = C.caller)
		if(C.proc == /datum/unit_test/create_and_destroy/proc/test_type)
			return current_path
	return late_source()

// From any type tested so far: the last one is only the likeliest.
/datum/unit_test/create_and_destroy/proc/late_source()
	return current_path ? "after [current_path]" : "before the first type"

// SSgarbage.addTrash() calls this for each object it queues. A "\ref" BYOND reused for a newer object goes to the newer one.
/datum/unit_test/create_and_destroy/proc/queued(ref)
	if(recording)
		queued_by[ref] = charge_to()
	else
		queued_by -= ref

// Lets the rest of the server run: for time, or with no time only if this tick is used up, like CHECK_TICK.
// Returns TRUE if it did.
/datum/unit_test/create_and_destroy/proc/let_server_run(time)
	if(!time && !TICK_CHECK)
		return FALSE
	redirect_runtimes = TRUE
	if(time)
		sleep(time)
	else
		stoplag()
	redirect_runtimes = FALSE
	return TRUE

// Deletes whatever is on the vLevel and puts back the floor.
/datum/unit_test/create_and_destroy/proc/clear_area()
	for(var/turf/T in vz.get_turfs())
		for(var/atom/movable/AM in T)
			if(istype(AM, /atom/movable/lighting_overlay))
				continue
			redirect_runtimes = TRUE
			qdel(AM)
			check_destroyed(AM)
			redirect_runtimes = FALSE
		// Not a tested type's own code, so a runtime here fails the test.
		if(T.type != /turf/simulated/floor)
			T.ChangeTurf(/turf/simulated/floor)

// An object whose Destroy() never reached /datum/Destroy() stays where it was, and the next clear_area() would
// qdel() it again, running its Destroy() once more for the next type. Takes it out of the test instead.
/datum/unit_test/create_and_destroy/proc/check_destroyed(atom/movable/AM)
	if(QDELETED(AM))
		return
	var/source = charge_to()
	if(!not_destroyed[source])
		not_destroyed[source] = list()
	var/list/L = not_destroyed[source]
	L |= AM.type
	AM.forceMove(null, harderforce = TRUE)
	// /atom/movable/Del() runs its Destroy() one last time.
	del(AM)

// Runtimes reach the running test through world/Error(), on the stack of the proc that failed.
/datum/unit_test/create_and_destroy/fail(reason, file, line)
	if(!redirect_runtimes)
		return ..()
	var/source = charge_to()
	if(!runtimes[source])
		runtimes[source] = list()
	var/list/L = runtimes[source]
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
	// What it is charged to -> (type left alive -> what holds the first one found).
	var/list/left = list()
	for(var/ref in survivors)
		var/source = queued_by[ref]
		var/path = survivors[ref]
		if(!left[source])
			left[source] = list()
		var/list/L = left[source]
		if(!L[path])
			var/list/info = holders[ref]
			L[path] = info ? info.Join("; ") : "del()'d by something else during the search"

	// Something left alive is excused if the type that left it is on the list, or if it is itself
	// on the list: a listed type made by some other type's New() still hard deletes the same way.
	// What was queued between types only gets logged: there is no telling which type it came from.
	var/list/new_hard_dels = list()
	var/types_left = 0
	for(var/source in left)
		var/list/L = left[source]
		var/late = !ispath(source)
		if(!late)
			types_left++
		for(var/path in L)
			var/line = "[source] | [path == source ? "itself" : path]: [L[path]]"
			if(late)
				world.log << "HARDDEL-LATE: [line]"
				continue
			world.log << "HARDDEL: [line]"
			if(!known[source] && !known[path])
				new_hard_dels += line
	var/leaks = 0
	for(var/source in not_destroyed)
		var/list/L = not_destroyed[source]
		for(var/path in L)
			leaks++
			world.log << "HARDDEL-LEAK: [source] | [path == source ? "itself" : path]: Destroy() never reached /datum/Destroy(), so the GC would skip it and leave it in the world"
	for(var/source in runtimes)
		var/list/L = runtimes[source]
		world.log << "HARDDEL-RUNTIME: [source] | [L.Join(" ; ")]"
	// A listed type is only fixed if it left nothing behind, and no instance of it was left alive either:
	// one made by another type's New() is excused above because it is on the list.
	var/list/surviving_types = list()
	for(var/ref in survivors)
		surviving_types[survivors[ref]] = TRUE
	for(var/path in known)
		if(!left[path] && !surviving_types[path])
			world.log << "HARDDEL-FIXED: [path] left nothing behind this time, and none was left alive; if it's fixed, take it off the list in create_and_destroy_known.dm"
	world.log << "HARDDEL-SUMMARY: [tested] types made and deleted, [slept] of them slept. [survivors.len] objects would be hard deleted, left by [types_left] types ([new_hard_dels.len] HARDDEL lines not covered by the known list) and [left.len - types_left] times between types. [leaks] HARDDEL-LEAK lines, [runtimes.len] HARDDEL-RUNTIME lines."

	for(var/line in new_hard_dels)
		// No file or line: the fault is in the type's Destroy(), not in this test.
		fail("Hard deletes: [line]", "")

// One pass over every var in the world, looking for the survivors.
// Returns "\ref" -> list of descriptions: how many references it has, and the first few vars found holding it.
/datum/unit_test/create_and_destroy/proc/find_holders()
	. = list()
	if(!survivors.len)
		return
	// Counted before targets holds them too.
	var/list/ref_counts = list()
	for(var/ref in survivors)
		ref_counts[ref] = count_refs(ref)
	// Object -> its "\ref". Holding them until the summary is built keeps a "\ref" from being reused by a newer
	// object if whatever else held it lets go while the search sleeps.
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
		let_server_run()
	for(var/datum/thing)
		if(thing != src)
			search_datum(thing, targets, found, seen_lists)
		let_server_run()

	for(var/datum/D in targets)
		var/ref = targets[D]
		var/list/L = found[ref]
		var/found_count = L ? L[1] : 0
		var/list/info = list("[ref_counts[ref]] reference\s")
		if(L)
			info += L.Copy(2)
		var/atom/movable/AM = D
		if(istype(AM) && AM.loc)
			found_count++
			info += "still inside [AM.loc.type]"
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
