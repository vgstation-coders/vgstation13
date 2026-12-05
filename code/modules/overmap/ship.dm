/**
 * # Overmap ship
 *
 * A shuttle's presence on the overmap. Idle ships follow their anchor (the object their docking port belongs to);
 * travelling ships move toward their target every SSovermap tick and land the shuttle when they get there.
 */
/datum/overmap_object/ship
	kind = OVERMAP_KIND_SHIP
	sprite = "ship_shuttle"
	var/datum/shuttle/shuttle
	/// Overmap units per second
	var/speed = 0.2
	var/state = OVERMAP_SHIP_IDLE
	/// What an idle ship sits on: a point of interest, or the ship it is docked to
	var/datum/overmap_object/anchor

	/// Whether the helm can change course or drop out mid-flight
	var/can_reroute = FALSE
	/// A port in the ship's own parking vLevel. If set, the ship can stop anywhere in deep space.
	var/obj/docking_port/destination/parking_port
	/// Where the ship sits while parked in deep space
	var/datum/overmap_object/poi/deep_space/deep_space

	/// Small craft only fly to points within range of their mothership
	var/datum/overmap_object/ship/mothership
	var/range = 0

	// Travel state
	/// What we're flying to; null when flying to a point in deep space
	var/datum/overmap_object/target
	var/target_x = 0
	var/target_y = 0
	/// list(x, y) for the next trip to parking_port, set when a course to empty space is plotted
	var/list/planned_point
	var/depart_time = 0
	var/last_tick = 0
	var/arrival_warned = FALSE
	/// Got there, but the destination port is taken
	var/holding = FALSE

/datum/overmap_object/ship/New(datum/shuttle/S)
	..()
	shuttle = S
	if(S)
		S.overmap_ship = src
		name = capitalize(S.name)

/datum/overmap_object/ship/Destroy()
	if(shuttle?.overmap_ship == src)
		shuttle.overmap_ship = null
	shuttle = null
	anchor = null
	target = null
	mothership = null
	QDEL_NULL(deep_space)
	return ..()

/datum/overmap_object/ship/get_x()
	if(state != OVERMAP_SHIP_TRAVELING && anchor && anchor != src)
		x = anchor.get_x()
	return x

/datum/overmap_object/ship/get_y()
	if(state != OVERMAP_SHIP_TRAVELING && anchor && anchor != src)
		y = anchor.get_y()
	return y

/datum/overmap_object/ship/is_visible_to(datum/overmap_object/ship/viewer)
	if(viewer == src)
		return TRUE
	if(state == OVERMAP_SHIP_OFFMAP)
		return FALSE
	return ..()

/// Ports of S's aboard this ship
/datum/overmap_object/ship/ports_for(datum/shuttle/S)
	. = list()
	if(!S || !shuttle || S == shuttle)
		return
	for(var/obj/docking_port/destination/D in S.docking_ports)
		if(D in shuttle.docking_ports_aboard)
			. += D

/// Gives this ship a parking vLevel so it can stop anywhere in deep space
/datum/overmap_object/ship/proc/set_parking_port(obj/docking_port/destination/D)
	parking_port = D
	if(!D)
		QDEL_NULL(deep_space)
		return
	if(!deep_space)
		deep_space = new()
		deep_space.owner = src
		deep_space.x = get_x()
		deep_space.y = get_y()
		overmap?.add_object(deep_space)

/// Re-reads where an idle ship is from its shuttle's current port
/datum/overmap_object/ship/proc/refresh_anchor()
	if(state == OVERMAP_SHIP_TRAVELING || !shuttle)
		return
	var/obj/docking_port/destination/D = shuttle.current_port
	var/datum/overmap_object/O = overmap?.object_for_port(D)
	var/datum/overmap_object/ship/other_ship = O
	if(O == src || (istype(other_ship) && other_ship.anchor == src))
		O = null
	if(O)
		anchor = O
		x = O.get_x()
		y = O.get_y()
		state = OVERMAP_SHIP_IDLE
	else if(D && D == shuttle.transit_port)
		anchor = null // A local hop through hyperspace: stay where we were
		state = OVERMAP_SHIP_IDLE
	else
		anchor = null
		state = OVERMAP_SHIP_OFFMAP

//////////////////////////////
// Planning
//////////////////////////////

/// list(x, y) where docking at D would put us, or null if D is off the chart
/datum/overmap_object/ship/proc/destination_position(obj/docking_port/destination/D)
	if(!D)
		return null
	if(D == parking_port)
		if(planned_point)
			return planned_point
		return list(get_x(), get_y())
	var/datum/overmap_object/O = overmap?.object_for_port(D)
	if(!O || O == src)
		return null
	return list(O.get_x(), O.get_y())

/// Whether flying to D is an overmap trip rather than a local hop
/datum/overmap_object/ship/proc/wants_transit(obj/docking_port/destination/D)
	if(!shuttle || !D || D == shuttle.transit_port)
		return FALSE
	if(state == OVERMAP_SHIP_OFFMAP)
		return FALSE
	var/list/pos = destination_position(D)
	if(!pos)
		return FALSE
	return overmap_distance(get_x(), get_y(), pos[1], pos[2]) > OVERMAP_LOCAL_DISTANCE

/// Deciseconds to fly from where we are to (px, py)
/datum/overmap_object/ship/proc/travel_time_to(px, py)
	var/dist = overmap_distance(get_x(), get_y(), px, py)
	if(dist <= OVERMAP_LOCAL_DISTANCE)
		return 0
	return max(dist / speed * 10, overmap.min_travel_time)

/// Whether (px, py) is within a small craft's range of its mothership
/datum/overmap_object/ship/proc/in_range(px, py)
	if(!mothership || range <= 0)
		return TRUE
	return overmap_distance(mothership.get_x(), mothership.get_y(), px, py) <= range

/// Checked by travel_to() and reroutes. Messages the user or console on failure.
/datum/overmap_object/ship/proc/can_reach(obj/docking_port/destination/D, mob/user, obj/machinery/computer/shuttle_control/broadcast)
	if(!D || !mothership || range <= 0)
		return TRUE
	if(mothership.shuttle && (D in mothership.shuttle.docking_ports_aboard))
		return TRUE // Going home is always allowed
	var/list/pos = destination_position(D)
	if(!pos || in_range(pos[1], pos[2]))
		return TRUE
	var/msg = "[capitalize(D.areaname)] is out of range. Small craft must stay within [range] units of the [mothership.name]."
	if(broadcast)
		broadcast.announce(msg)
	else if(user)
		to_chat(user, "<span class='warning'>[msg]</span>")
	return FALSE

//////////////////////////////
// Travel
//////////////////////////////

/// Called by the shuttle right before it moves into hyperspace for an overmap trip to D
/datum/overmap_object/ship/proc/begin_transit(obj/docking_port/destination/D)
	var/list/pos = destination_position(D)
	x = get_x()
	y = get_y()
	anchor = null
	state = OVERMAP_SHIP_TRAVELING
	set_target(D, pos)
	planned_point = null
	depart_time = world.time
	last_tick = world.time
	arrival_warned = FALSE
	holding = FALSE
	shuttle.on_overmap_departed(target_name())

/datum/overmap_object/ship/proc/set_target(obj/docking_port/destination/D, list/pos)
	if(D == parking_port)
		target = null
		target_x = pos ? pos[1] : x
		target_y = pos ? pos[2] : y
	else
		target = overmap?.object_for_port(D)
		target_x = pos ? pos[1] : x
		target_y = pos ? pos[2] : y

/datum/overmap_object/ship/proc/target_get_x()
	if(target && !QDELETED(target))
		target_x = target.get_x()
	return target_x

/datum/overmap_object/ship/proc/target_get_y()
	if(target && !QDELETED(target))
		target_y = target.get_y()
	return target_y

/datum/overmap_object/ship/proc/target_name()
	if(target)
		return target.name
	if(shuttle?.destination_port && shuttle.destination_port != parking_port)
		return capitalize(shuttle.destination_port.areaname)
	return "deep space"

/// Deciseconds until arrival
/datum/overmap_object/ship/proc/get_eta()
	if(state != OVERMAP_SHIP_TRAVELING)
		return 0
	var/dist = overmap_distance(x, y, target_get_x(), target_get_y())
	return max(dist / speed * 10, depart_time + overmap.min_travel_time - world.time, 0)

/datum/overmap_object/ship/proc/travel_tick()
	var/dt = (world.time - last_tick) / 10
	last_tick = world.time
	if(!shuttle || !shuttle.destination_port || shuttle.current_port != shuttle.transit_port)
		// Something else moved the shuttle (an admin, the round-end jump)
		cancel_travel(FALSE)
		return
	if(istype(target, /datum/overmap_object/ship))
		var/datum/overmap_object/ship/chased = target
		if(chased.state == OVERMAP_SHIP_OFFMAP)
			fail_travel("[chased.name] has left the sector.")
			return
	var/tx = target_get_x()
	var/ty = target_get_y()
	var/dist = overmap_distance(x, y, tx, ty)
	var/step = speed * dt
	if(dist > step)
		x += (tx - x) * step / dist
		y += (ty - y) * step / dist
	else
		x = tx
		y = ty
	var/eta = get_eta()
	shuttle.on_overmap_eta(eta)
	if(!arrival_warned && eta <= OVERMAP_ARRIVAL_WARNING && eta > 0)
		arrival_warned = TRUE
		shuttle.on_overmap_arriving(target_name())
	if(eta <= 0)
		arrive()

/datum/overmap_object/ship/proc/arrive()
	var/obj/docking_port/destination/D = shuttle.destination_port
	if(!D || !D.loc)
		fail_travel("The destination is gone.")
		return
	if(D.docked_with && D.docked_with != shuttle.linked_port)
		if(!holding)
			holding = TRUE
			shuttle.on_overmap_holding(D)
		return
	holding = FALSE
	if(D == parking_port && deep_space)
		deep_space.x = x
		deep_space.y = y
	state = OVERMAP_SHIP_IDLE
	target = null
	shuttle.on_overmap_eta(0)
	shuttle.complete_flight()
	refresh_anchor()

/// Stops tracking the trip. If clear_shuttle, also tells the shuttle it isn't going anywhere.
/datum/overmap_object/ship/proc/cancel_travel(clear_shuttle = TRUE)
	if(state != OVERMAP_SHIP_TRAVELING)
		return
	state = OVERMAP_SHIP_IDLE
	target = null
	holding = FALSE
	if(shuttle)
		shuttle.on_overmap_eta(0)
		if(clear_shuttle)
			clear_lz_warnings(shuttle.destination_port)
			shuttle.destination_port = null
			shuttle.moving = 0
	refresh_anchor()

/// The trip can't finish. Stop in deep space if we can, otherwise go back where we came from.
/datum/overmap_object/ship/proc/fail_travel(reason)
	if(reason)
		shuttle?.overmap_announce("[reason] Course aborted.")
	if(parking_port && !parking_port.docked_with)
		retarget(parking_port, list(x, y))
		return
	var/obj/docking_port/destination/home = shuttle?.previous_port
	cancel_travel()
	if(home && home.loc && !home.docked_with)
		shuttle.move_to_dock(home)
		shuttle.open_all_doors()
	shuttle?.previous_port = null
	refresh_anchor()

/datum/overmap_object/ship/proc/clear_lz_warnings(obj/docking_port/destination/D)
	var/datum/virtual_z/vz = D?.get_virtual_z()
	if(vz?.planet && shuttle)
		vz.clear_lz_warnings(shuttle)

/// Points the current trip at D without the checks reroute() does
/datum/overmap_object/ship/proc/retarget(obj/docking_port/destination/D, list/pos)
	clear_lz_warnings(shuttle.destination_port)
	shuttle.destination_port = D
	var/datum/virtual_z/vz = D.get_virtual_z()
	if(vz?.planet)
		vz.spawn_lz_warnings(shuttle)
	set_target(D, pos || destination_position(D))
	arrival_warned = FALSE
	holding = FALSE

/// Changes course mid-flight. pos is only needed for points in deep space.
/datum/overmap_object/ship/proc/reroute(obj/docking_port/destination/D, list/pos, mob/user, obj/machinery/computer/shuttle_control/broadcast)
	var/fail_msg
	if(state != OVERMAP_SHIP_TRAVELING)
		fail_msg = "The [name] is not underway."
	else if(!can_reroute)
		fail_msg = "The [name] cannot change course in flight."
	else if(!D || !D.loc)
		fail_msg = "No approach vector to that destination."
	else if(D.docked_with && D.docked_with != shuttle.linked_port)
		fail_msg = "[capitalize(D.areaname)] is in use by another shuttle."
	else if(D.require_admin_permission)
		fail_msg = "[capitalize(D.areaname)] requires docking clearance. Stop the ship first."
	if(fail_msg)
		if(broadcast)
			broadcast.announce(fail_msg)
		else if(user)
			to_chat(user, "<span class='warning'>[fail_msg]</span>")
		return FALSE
	if(D == parking_port)
		planned_point = pos
	if(!can_reach(D, user, broadcast) || !shuttle.overmap_can_plot(D, user, broadcast))
		planned_point = null
		return FALSE
	retarget(D, D == parking_port ? (pos || list(x, y)) : null)
	planned_point = null
	log_game("[user ? key_name(user) : "Something"] rerouted [shuttle.name] to [target_name()]")
	shuttle.on_overmap_rerouted(target_name())
	return TRUE

/// Drops out of hyperspace where we are
/datum/overmap_object/ship/proc/abort(mob/user, obj/machinery/computer/shuttle_control/broadcast)
	if(!parking_port)
		var/msg = "The [name] cannot stop in deep space."
		if(broadcast)
			broadcast.announce(msg)
		else if(user)
			to_chat(user, "<span class='warning'>[msg]</span>")
		return FALSE
	return reroute(parking_port, list(x, y), user, broadcast)
