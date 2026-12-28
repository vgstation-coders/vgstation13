/* One move of a shuttle: what moves where. move_area_to() in code/datums/shuttle.dm plans it, checks it, then makes it
 * in passes, each over the whole shuttle:
 * 1. before(): the landing site is cleared, and every turf and atom that moves gets before_shuttle_move(), to let go
 *    of or save what it needs to.
 * 2. move_turfs(): every turf at the landing site joins the shuttle's area. Those under the shuttle's own turfs are
 *    rebuilt as them, and each shuttle turf hands its state over with transfer_to().
 * 3. move_contents(): every mob and object moves. Atoms covering several turfs are put down last.
 * 4. move_areas(): every turf left behind joins the refill area and gets its ground back.
 * 5. after(): every turf and atom that moved gets after_shuttle_move(), now that everything is in place, and whatever
 *    smooths re-smooths. Then the systems that keep records by turf update them.
 * 6. late(): late_shuttle_move(), for what needs every after_shuttle_move() done first.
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
	var/throw_y // The landing site's lowest row, where what's in the way is pushed if it isn't crushed
	var/list/turfs = list() // Every turf that moves, in its area's order, associated with the turf it moves to
	var/list/turf_areas = list() // Every turf that moves, associated with the shuttle area it's in
	var/list/rebuilt = list() // The turfs that are the shuttle's own, as turf = TRUE. The others are ground the shuttle's exterior structures sit on, which stays behind.
	var/list/atoms = list() // Every mob and object that moves, associated with the turf it moves from
	var/list/multi_tile = list() // Atoms covering several turfs, associated with the turf they're put down on

/datum/shuttle_move/New(datum/shuttle/S, turf/our_center, turf/landing_center, angle)
	shuttle = S
	old_center = our_center
	new_center = landing_center
	offset_x = new_center.x - old_center.x
	offset_y = new_center.y - old_center.y
	rotation = angle
	from_vz = old_center.get_virtual_z()
	to_vz = new_center.get_virtual_z()

/datum/shuttle_move/proc/make()
	before()
	move_turfs()
	move_contents()
	move_areas()
	after()
	late()

/datum/shuttle_move/proc/before()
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
