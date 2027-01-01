/* Where a shuttle, and every shuttle docked to it, goes in one move. Every move is planned, checked, then committed:
 * - map() works out where every turf of the shuttle lands, then does the same for each shuttle docked to it that comes
 *   along (see /datum/shuttle/proc/docking_link_policy()), and so on. Each landing is checked as it's mapped, see
 *   landing_problem(). Nothing moves yet, so a plan can also just answer "could it go there?".
 * - problem then says why the shuttle can't make this move, if it can't, released which docked shuttles don't come along,
 *   and left_behind which would but can't. They have to be let go of before the rest leaves.
 * - commit() moves every shuttle in the plan together. Only /datum/shuttle/proc/move_to_dock() calls it, and every move
 *   goes through there: flights, admin moves, the Odyssey sending its transfer shuttle home and the round-end jump.
 * /datum/shuttle/proc/plan_move() makes a plan for a move to a port.
 */
/datum/shuttle_move_plan
	var/datum/shuttle/shuttle // The one that was asked to move. The others come along because they're docked to it.
	var/datum/shuttle_move_plan/into_transit // If the shuttle will make this move from hyperspace, the plan that takes it there. Set before map().
	var/obj/docking_port/bound_for // Where the flight ends, which decides who comes along. Null while only looking for room alongside another shuttle.
	var/landing = TRUE // Whether this move ends the flight. If not, it only takes the shuttle into hyperspace.
	var/datum/virtual_z/to_vz // Where it all has to land, by default the vLevel the shuttle's docking port lands on
	var/problem // Why the shuttle can't make this move, or null if it can
	var/list/fleet = list() // The shuttle, and every shuttle that should come along, associated with the port it's docked to
	var/list/moves = list() // Every shuttle that moves, associated with its /datum/shuttle_move. One docked to another comes after it.
	var/list/released = list() // Every docked shuttle that doesn't come along, associated with the one it's docked to
	var/list/left_behind = list() // Every docked shuttle that would come along but can't, associated with why
	var/list/footprint = list() // Every turf they land on, as turf = TRUE
	var/list/leaving = list() // Every turf the fleet is on now, associated with its area, or with the one it joins once they've left if into_transit is set
	var/list/hulls = list() // Each shuttle's hull_turfs(). Plans of the same shuttles can share it.

/datum/shuttle_move_plan/New(datum/shuttle/S)
	..()
	shuttle = S

/// Plans the move that puts our_center on new_center and turns the shuttle around it, rotation degrees clockwise.
/// D is the port it docks to there, if it's to be committed.
/datum/shuttle_move_plan/proc/map(turf/our_center, turf/new_center, rotation, obj/docking_port/destination/D)
	if(!our_center || !new_center)
		problem = "there's nowhere to land"
		return
	if(!to_vz)
		to_vz = new_center.get_virtual_z()
	gather(shuttle)
	problem = add(shuttle, our_center, new_center, rotation, D)

/// Adds S to the fleet, and the shuttles docked to it. All of it is known before any landing is checked, since nothing may
/// land on where any of them is.
/datum/shuttle_move_plan/proc/gather(datum/shuttle/S, obj/docking_port/destination/docked_to)
	fleet[S] = docked_to || TRUE
	var/list/hull = hulls[S]
	if(!hull)
		hull = S.hull_turfs()
		hulls[S] = hull
	var/area/refill_area = into_transit ? get_refill_area(S.linked_port.docked_with) : null
	for(var/turf/T in hull)
		leaving[T] = refill_area || T.loc
	// A port that's merely sitting in S's area, like one it landed on, stays behind, and so does whatever is docked to it
	var/list/docked_shuttles = S.docked_shuttles()
	for(var/datum/shuttle/docked in docked_shuttles)
		if(fleet[docked])
			continue
		if(docked.linked_port && brings_along(S, docked))
			gather(docked, docked_shuttles[docked])
		else
			released[docked] = S

/// Adds S to the move, and the shuttles docked to it. Returns why S can't land there, or null if it can.
/datum/shuttle_move_plan/proc/add(datum/shuttle/S, turf/our_center, turf/new_center, rotation, obj/docking_port/destination/D)
	var/datum/shuttle_move/move = new(S, our_center, new_center, rotation, D)
	. = map_turfs(move)
	if(!.)
		moves[S] = move
	else if(S != shuttle || !into_transit) // Something in its way now may be gone once it gets there from hyperspace
		return
	var/list/docked_shuttles = S.docked_shuttles()
	for(var/datum/shuttle/docked in docked_shuttles)
		var/obj/docking_port/destination/dock = docked_shuttles[docked]
		if(fleet[docked] != dock)
			continue
		var/list/landing = S.carried_landing(docked, dock, our_center, new_center, rotation)
		var/docked_problem = landing ? add(docked, get_turf(docked.linked_port), landing[1], landing[2], dock) : "it would land off the map"
		if(docked_problem)
			left_behind[docked] = docked_problem

/// Whether docked, docked to S, moves with it
/datum/shuttle_move_plan/proc/brings_along(datum/shuttle/S, datum/shuttle/docked)
	return (!into_transit || into_transit.moves[docked]) && S.will_carry_along(docked, bound_for, landing)

/// Works out where every turf of one shuttle lands. Returns why it can't land there, or null if it can.
/datum/shuttle_move_plan/proc/map_turfs(datum/shuttle_move/move)
	var/datum/shuttle/S = move.shuttle
	var/turf/old_center = move.old_center
	var/turf/new_center = move.new_center
	var/cosine = round(cos(move.rotation), 1)
	var/sine = round(sin(move.rotation), 1)
	move.throw_y = world.maxy
	for(var/turf/T in hulls[S])
		var/dx = T.x - old_center.x
		var/dy = T.y - old_center.y
		var/turf/new_turf = locate(new_center.x + cosine * dx + sine * dy, new_center.y - sine * dx + cosine * dy, new_center.z)
		. = landing_problem(S, new_turf)
		if(.)
			return
		move.turfs[T] = new_turf
		move.turf_areas[T] = T.loc
		if(new_turf.y < move.throw_y)
			move.throw_y = new_turf.y
	for(var/turf/T in move.turfs)
		footprint[move.turfs[T]] = TRUE

/// Why S can't land on T, or null if it can
/datum/shuttle_move_plan/proc/landing_problem(datum/shuttle/S, turf/T)
	if(!T)
		return "it would land off the map"
	var/area/A = T.loc
	if(into_transit && leaving[T]) // The fleet will be gone by then
		A = leaving[T]
	// Breaking blueprint areas and space is fine, breaking the station is not. Breaking randomly generated vaults is fine, in case they spawn in a bad spot!
	if(!A.shuttle_can_crush && !S.destroy_everything)
		return "it would destroy [A] ([A.type]) and its \"destroy_everything\" variable isn't set"
	// A hull that has grown (see the blueprints' extend_shuttle()) can stick out of the vLevel it was given, into the one
	// next to it. A docked shuttle has to stay inside: nothing was sized for it.
	if(to_vz && T.v != to_vz)
		var/datum/virtual_z/vz = T.get_virtual_z()
		if(vz != to_vz && (vz || S != shuttle))
			return "it doesn't fit in [to_vz.name][vz ? " and would run into [vz.name]" : ""]"
	// A shuttle that lands on itself, or on one moving with it, destroys itself and potentially gibs everybody inside
	if(leaving[T] && !into_transit)
		return "it would land on where it, or a shuttle moving with it, is now"
	if(footprint[T])
		return "it would land on a shuttle moving with it"

/// Takes S out of the move, along with the shuttles docked to it
/datum/shuttle_move_plan/proc/leave_behind(datum/shuttle/S, why)
	left_behind[S] = why
	drop(S)

/datum/shuttle_move_plan/proc/drop(datum/shuttle/S)
	moves -= S
	for(var/datum/shuttle/docked in S.docked_shuttles())
		if(docked != shuttle && moves[docked])
			drop(docked)

/// Makes the move, in passes over every shuttle in it (see /datum/shuttle_move), then docks each one where it landed
/datum/shuttle_move_plan/proc/commit()
	var/list/all_moves = list()
	for(var/datum/shuttle/S in moves)
		all_moves += moves[S]

	for(var/datum/shuttle_move/move in all_moves)
		move.before()
	for(var/datum/shuttle_move/move in all_moves)
		move.move_turfs()
	for(var/datum/shuttle_move/move in all_moves)
		move.move_contents()
	for(var/datum/shuttle_move/move in all_moves)
		move.move_areas()
	for(var/datum/shuttle_move/move in all_moves)
		move.after()
	for(var/datum/shuttle_move/move in all_moves)
		move.late()

	for(var/datum/shuttle_move/move in all_moves)
		move.dock()
	for(var/i = all_moves.len to 1 step -1) // The docked shuttles first, the one that brought them last
		var/datum/shuttle_move/move = all_moves[i]
		move.arrive()

/* Docking alongside another shuttle (see code/datums/docking.dm) takes more care: everything has to land on open space,
 * more than TRANSITIONEDGE tiles inside the vLevel, clear of every shuttle and of where others are about to dock.
 */
/datum/shuttle_move_plan/docking
	// The dock was agreed on: the shuttle's own landing was checked and reserved then. What comes along with it is checked
	// again, since another shuttle may have docked to it since.
	var/reserved = FALSE
	var/list/shuttle_areas // See /datum/shuttle/proc/get_docking_obstacles()
	var/list/blocked

/datum/shuttle_move_plan/docking/New(datum/shuttle/S, list/shuttle_areas, list/blocked)
	..()
	src.shuttle_areas = shuttle_areas
	src.blocked = blocked

/datum/shuttle_move_plan/docking/landing_problem(datum/shuttle/S, turf/T)
	. = ..()
	if(. || (reserved && S == shuttle))
		return
	if(!istype(T, /turf/space))
		return "[T] is in the way"
	if(shuttle_areas[T.loc])
		return "another shuttle is in the way"
	if(blocked[T])
		return "another shuttle is about to dock there"
	if(min(T.x - to_vz.x_min, to_vz.x_max - T.x, T.y - to_vz.y_min, to_vz.y_max - T.y) <= TRANSITIONEDGE)
		return "it would land too close to the edge of [to_vz.name]"

/* One shuttle's part in a move: what moves where. A /datum/shuttle_move_plan works it out, then makes it in passes,
 * each over every shuttle in the move:
 * 1. before(): the landing site is cleared, and every turf and atom that moves gets before_shuttle_move(), to let go
 *    of or save what it needs to.
 * 2. move_turfs(): every turf at the landing site joins the shuttle's area. Those under the shuttle's own turfs are
 *    rebuilt as them, and each shuttle turf hands its state over with transfer_to().
 * 3. move_contents(): every mob and object moves. Atoms covering several turfs are put down last.
 * 4. move_areas(): every turf left behind joins the refill area and gets its ground back.
 * 5. after(): every turf and atom that moved gets after_shuttle_move(), now that everything is in place, and whatever
 *    smooths re-smooths. Then the systems that keep records by turf update them.
 * 6. late(): late_shuttle_move(), for what needs every after_shuttle_move() done first.
 * Then dock(), once every shuttle is in place, and arrive(), once every shuttle is docked.
 * Every callback is handed the move. The callbacks themselves are in code/game/atoms.dm.
 */
/datum/shuttle_move
	var/datum/shuttle/shuttle
	var/turf/old_center // The turf the shuttle's docking port is on
	var/turf/new_center // and the one it lands on. The shuttle turns around it.
	var/offset_x // new_center minus old_center
	var/offset_y
	var/rotation // Degrees the shuttle turns clockwise, a multiple of 90
	var/datum/virtual_z/from_vz
	var/datum/virtual_z/to_vz
	var/area/refill_area // The area the turfs left behind join
	var/obj/docking_port/destination/departed_port // The port the shuttle leaves, which may say what ground to leave behind
	var/obj/docking_port/destination/to_port // The port the shuttle docks to where it lands
	var/obj/docking_port/destination/old_port // The shuttle's current_port before the move: to_port if it's docked to another shuttle that brings it along
	var/area/landing_area // The area new_center was in before the move
	var/datum/virtual_z/old_port_vz // The vLevel that was on
	var/throw_y // The landing site's lowest row, where what's in the way is pushed if it isn't crushed
	var/list/turfs = list() // Every turf that moves, in its area's order, associated with the turf it moves to
	var/list/turf_areas = list() // Every turf that moves, associated with the shuttle area it's in
	var/list/rebuilt = list() // The turfs that are the shuttle's own, as turf = TRUE. The others are ground the shuttle's exterior structures sit on, which stays behind.
	var/list/atoms = list() // Every mob and object that moves, associated with the turf it moves from
	var/list/multi_tile = list() // Atoms covering several turfs, associated with the turf they're put down on

/datum/shuttle_move/New(datum/shuttle/S, turf/our_center, turf/landing_center, angle, obj/docking_port/destination/D)
	shuttle = S
	old_center = our_center
	new_center = landing_center
	offset_x = new_center.x - old_center.x
	offset_y = new_center.y - old_center.y
	rotation = angle
	to_port = D
	from_vz = old_center.get_virtual_z()
	to_vz = new_center.get_virtual_z()

/datum/shuttle_move/proc/before()
	old_port = shuttle.current_port
	old_port_vz = old_port?.get_virtual_z()
	departed_port = shuttle.linked_port.docked_with
	landing_area = get_area(new_center)
	refill_area = get_refill_area(departed_port)
	if(!refill_area)
		warning("Unable to find refill area for shuttle [shuttle.type]")

	// Whatever is in the way is crushed, or pushed to the landing site's lowest row
	for(var/turf/old_turf in turfs)
		var/turf/new_turf = turfs[old_turf]
		var/turf/displace_to = locate(new_turf.x, throw_y, new_turf.z)
		for(var/atom/movable/AM as mob|obj in new_turf.contents)
			if(AM.anchored || shuttle.collision_type == COLLISION_DESTROY)
				shuttle.collide(AM)
			else
				AM.forceMove(displace_to)

	for(var/turf/old_turf in turfs)
		if(isshuttleturf(old_turf) || (old_turf.turf_flags & SHUTTLE_TURF))
			rebuilt[old_turf] = TRUE
		for(var/mob/M in old_turf) // Mobs first
			add_atom(M, old_turf)
		for(var/atom/movable/AM in old_turf)
			add_atom(AM, old_turf)

	for(var/turf/old_turf in turfs)
		old_turf.before_shuttle_move(src)
	for(var/atom/movable/AM in atoms)
		AM.before_shuttle_move(src)

/datum/shuttle_move/proc/add_atom(atom/movable/AM, turf/T)
	if(atoms[AM] || !AM.can_shuttle_move(shuttle))
		return
	// An atom covering several turfs is in the contents of each: it moves from the one it's on, if that one moves
	atoms[AM] = turfs[AM.loc] ? AM.loc : T

/datum/shuttle_move/proc/move_turfs()
	for(var/turf/old_turf in turfs)
		var/turf/new_turf = turfs[old_turf]
		var/area/landed_on = get_area(new_turf) || get_space_area()
		var/area/shuttle_area = turf_areas[old_turf] || shuttle.linked_area
		shuttle_area.contents.Add(new_turf)
		new_turf.change_area(landed_on, shuttle_area)
		old_turf.pixel_y = initial(old_turf.pixel_y) // Lifting off animates it
		if(!rebuilt[old_turf])
			continue
		// The ground here, put back when the shuttle leaves (see move_areas())
		shuttle.saved_ground_turfs["[new_turf.x],[new_turf.y],[new_turf.z]"] = list("type" = new_turf.type, "icon" = new_turf.icon, "icon_state" = new_turf.icon_state, "dir" = new_turf.dir)
		new_turf.ChangeTurf(old_turf.type, allow = 1)
		new_turf.turf_flags |= SHUTTLE_TURF
		old_turf.turf_flags &= ~SHUTTLE_TURF
		old_turf.transfer_to(new_turf)
		if(rotation)
			new_turf.map_element_rotate(rotation)

/datum/shuttle_move/proc/move_contents()
	for(var/atom/movable/AM in atoms)
		var/turf/from = atoms[AM]
		if(QDELETED(AM) || !(AM in from)) // Something before it took it along, or away
			continue
		if(AM.locs.len > 1)
			// Every turf it covers lists it, and would move it again: take it off the map, and put it down once
			// everything else has moved, where the turf its loc is on goes
			multi_tile[AM] = turfs[AM.loc] || turfs[from]
			AM.forceMove(null)
		else
			AM.forceMove(turfs[from])
		if(rotation)
			AM.map_element_rotate(rotation)

	for(var/atom/movable/AM in multi_tile)
		if(!QDELETED(AM))
			AM.forceMove(multi_tile[AM])
			AM.announce_v_transition(from_vz, to_vz) // It was nowhere in between, so forceMove() can't tell

/datum/shuttle_move/proc/move_areas()
	for(var/turf/old_turf in turfs)
		var/area/shuttle_area = turf_areas[old_turf] || shuttle.linked_area
		refill_area.contents.Add(old_turf)
		old_turf.change_area(shuttle_area, refill_area)
		for(var/atom/movable/AM in old_turf) // What stayed behind is in the refill area now
			if(!AM.can_shuttle_move(shuttle))
				AM.change_area(shuttle_area, refill_area)

		if(rebuilt[old_turf])
			put_ground_back(old_turf)
			old_turf.after_shuttle_left(src)

// T was one of the shuttle's own turfs: make it what was there before the shuttle landed, or else the ground the port
// it left says, or else the ground under the area
/datum/shuttle_move/proc/put_ground_back(turf/T)
	var/ground_key = "[T.x],[T.y],[T.z]"
	var/list/ground_data = shuttle.saved_ground_turfs[ground_key]
	if(ground_data)
		T.ChangeTurf(ground_data["type"], allow = 1)
		T.icon = ground_data["icon"]
		T.icon_state = ground_data["icon_state"]
		T.dir = ground_data["dir"]
		shuttle.saved_ground_turfs -= ground_key
		return
	var/replacing_turf_type = T.get_underlying_turf()
	if(istype(departed_port) && departed_port.base_turf_type)
		replacing_turf_type = departed_port.base_turf_type
	T.ChangeTurf(replacing_turf_type, allow = 1)
	if(istype(departed_port))
		if(departed_port.base_turf_icon)
			T.icon = departed_port.base_turf_icon
		if(departed_port.base_turf_icon_state)
			T.icon_state = departed_port.base_turf_icon_state

/datum/shuttle_move/proc/after()
	for(var/turf/old_turf in turfs)
		var/turf/new_turf = turfs[old_turf]
		new_turf.after_shuttle_move(src, old_turf)
	for(var/atom/movable/AM in atoms)
		if(!QDELETED(AM))
			AM.after_shuttle_move(src, atoms[AM])
	resmooth()

	// Records kept by turf
	SSweather.shuttle_moved(src)
	SSDayNight.shuttle_moved(src)
	shuttle_moved_landmarks(src)

// Whatever smooths against its neighbours does it again, now that they've all arrived: what moved, and what's beside
// the shuttle where it landed and where it left. Smoothing while the move was under way saw half-moved neighbours.
/datum/shuttle_move/proc/resmooth()
	var/list/smooth = list()
	var/list/landed = list()
	for(var/turf/old_turf in turfs)
		landed[turfs[old_turf]] = TRUE
	for(var/turf/T in landed)
		smooth[T] = TRUE
	for(var/atom/movable/AM in atoms)
		if(!QDELETED(AM))
			smooth[AM] = TRUE
	for(var/turf/T in turfs + landed)
		for(var/cdir in cardinal)
			var/turf/beside = get_step(T, cdir)
			if(!beside || landed[beside] || turfs[beside] || smooth[beside])
				continue
			smooth[beside] = TRUE
			for(var/atom/movable/AM in beside)
				smooth[AM] = TRUE
	for(var/atom/A in smooth)
		if(A.canSmoothWith())
			A.relativewall()

/datum/shuttle_move/proc/late()
	for(var/turf/old_turf in turfs)
		var/turf/new_turf = turfs[old_turf]
		new_turf.late_shuttle_move(src, old_turf)
	for(var/atom/movable/AM in atoms)
		if(!QDELETED(AM))
			AM.late_shuttle_move(src, atoms[AM])

/datum/shuttle_move/proc/dock()
	if(to_port == old_port && istype(to_port, /obj/docking_port/destination/dock_request))
		// Brought along by the shuttle it's docked alongside. The port made for that isn't aboard either, so it hasn't moved.
		to_port.forceMove(shuttle.linked_port.get_docking_turf())
		to_port.dir = turn(shuttle.linked_port.dir, 180)
		to_port.refill_area = landing_area?.type
	shuttle.linked_port.dock(to_port)
	shuttle.current_port = to_port

/datum/shuttle_move/proc/arrive()
	log_game("[shuttle.name] ([shuttle.type]) moved to [to_port.areaname]")
	shuttle.docking_moved(old_port, to_port)

	if(old_port_vz)
		INVOKE_EVENT(shuttle, /event/shuttle_departed, "vz" = old_port_vz, "shuttle" = shuttle)
	var/datum/virtual_z/new_port_vz = to_port.get_virtual_z()
	if(new_port_vz)
		INVOKE_EVENT(shuttle, /event/shuttle_arrived, "vz" = new_port_vz, "shuttle" = shuttle)

	if(old_port_vz && old_port_vz.level_type == VZ_TRANSIT && old_port_vz.linked_shuttle == shuttle)
		spawn(10 SECONDS)
			if(shuttle.current_port?.get_virtual_z() == old_port_vz)
				return
			shuttle.cleaup_transit_level(old_port_vz)

	shuttle.after_flight() //Shake the shuttle, weaken unbuckled mobs, etc.
