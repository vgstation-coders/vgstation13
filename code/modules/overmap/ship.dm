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
	/// The anchor a travelling ship set out from. Viewers that can't see it can't tell which ship this is.
	var/datum/overmap_object/origin

	/// Whether the helm can change course or drop out mid-flight
	var/can_reroute = FALSE
	/// A port in the ship's own parking vLevel. If set, the ship can stop anywhere in deep space.
	var/obj/docking_port/destination/parking_port
	/// Where the ship sits while parked in deep space
	var/datum/overmap_object/poi/deep_space/deep_space
	/// The planet we orbit, drawn behind the stars in our parking vLevel. Kept by update_orbit_backdrop().
	var/datum/overmap_object/poi/planet/backdrop_planet

	/// Small craft only fly to points within range of their mothership
	var/datum/overmap_object/ship/mothership
	var/range = 0
	/// A port a small craft may always fly back to, however far its mothership is
	var/obj/docking_port/destination/home_port

	// Travel state
	/// What we're flying to; null when flying to a point in deep space
	var/datum/overmap_object/target
	/// The port the trip lands at. If something else changes the shuttle's destination_port, the ship follows.
	var/obj/docking_port/destination/course_port
	var/target_x = 0
	var/target_y = 0
	/// list(x, y) for the next trip to parking_port, set when a course to empty space is plotted
	var/list/planned_point
	/// Waypoints (each list(x, y)) for the next trip, set when a course is plotted and used once the ship enters hyperspace
	var/list/planned_waypoints
	/// Waypoints still ahead on the current trip, in order. The ship flies through each before heading for the target.
	var/list/route = list()
	var/depart_time = 0
	var/last_tick = 0
	var/arrival_warned = FALSE
	/// Got there, but the destination port is taken
	var/holding = FALSE

	// Cruising (chart-only sectors): the shuttle's own hyperspace trip, drawn from where it set out to target
	var/cruise_from_x = 0
	var/cruise_from_y = 0
	var/cruise_start = 0
	/// The shuttle's transit delay: the drawn trip lands when the shuttle does
	var/cruise_duration = 0

/datum/overmap_object/ship/New(datum/shuttle/S)
	..()
	shuttle = S
	if(S)
		S.overmap_ship = src
		name = capitalize(S.name)

/// The sector's own ship (map.ship_shuttle) goes by the ship's name this round; see code/datums/ship_name.dm
/datum/overmap_object/ship/name_after_ship()
	if(shuttle && shuttle == map.ship_shuttle)
		name = map.get_ship_name()

/datum/overmap_object/ship/Destroy()
	if(shuttle?.overmap_ship == src)
		shuttle.overmap_ship = null
	shuttle = null
	anchor = null
	origin = null
	target = null
	course_port = null
	mothership = null
	home_port = null
	backdrop_planet = null
	QDEL_NULL(deep_space)
	QDEL_LIST_CUT(free_engine_list)
	return ..()

/datum/overmap_object/ship/get_x()
	if(state == OVERMAP_SHIP_CRUISING)
		x = cruise_from_x + (target_get_x() - cruise_from_x) * cruise_progress()
	else if(state != OVERMAP_SHIP_TRAVELING && anchor && anchor != src)
		x = anchor.get_x()
	return x

/datum/overmap_object/ship/get_y()
	if(state == OVERMAP_SHIP_CRUISING)
		y = cruise_from_y + (target_get_y() - cruise_from_y) * cruise_progress()
	else if(state != OVERMAP_SHIP_TRAVELING && anchor && anchor != src)
		y = anchor.get_y()
	return y

/// In hyperspace and drawn on its way: on an overmap course, or cruising on a chart-only sector
/datum/overmap_object/ship/proc/in_flight()
	return state == OVERMAP_SHIP_TRAVELING || state == OVERMAP_SHIP_CRUISING

/datum/overmap_object/ship/is_visible_to(datum/overmap_object/ship/viewer)
	if(viewer == src)
		return TRUE
	if(state == OVERMAP_SHIP_OFFMAP)
		return FALSE
	// An idle ship sits on its anchor, so it would give away a place the viewer can't see
	if(state == OVERMAP_SHIP_IDLE && anchor && anchor != src && !anchor.location_visible_to(viewer))
		return FALSE
	return ..()

/// Whether viewer may tell which ship this is. One that set out from a place viewer can't see stays unidentified until it stops.
/datum/overmap_object/ship/proc/identity_visible_to(datum/overmap_object/ship/viewer)
	if(viewer == src || !in_flight() || !origin || QDELETED(origin))
		return TRUE
	return origin.location_visible_to(viewer)

/// Whether viewer may see where this ship is headed. A course to or from a place viewer can't see would give it away.
/datum/overmap_object/ship/proc/course_visible_to(datum/overmap_object/ship/viewer)
	if(viewer == src)
		return TRUE
	if(!identity_visible_to(viewer))
		return FALSE
	if(!target)
		return TRUE
	return target.location_visible_to(viewer)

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
	if(state == OVERMAP_SHIP_CRUISING)
		if(D && D == shuttle.transit_port && shuttle.destination_port)
			return // Still on its way
		end_cruise() // Landed, or holding in hyperspace where the trip ended without landing (an obstructed dock)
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
		// A hop through hyperspace: stay where we were. A shuttle coming from off the chart (CentComm) stays off it
		// until it lands, or it would show wherever it last was.
		anchor = null
		if(state != OVERMAP_SHIP_OFFMAP)
			state = OVERMAP_SHIP_IDLE
	else
		anchor = null
		state = OVERMAP_SHIP_OFFMAP
	update_orbit_backdrop()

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
	if(!overmap?.navigable || !shuttle || !D || D == shuttle.transit_port)
		return FALSE
	if(state == OVERMAP_SHIP_OFFMAP)
		return FALSE
	if(D == parking_port && spooling) // Spooled up from a stop: it flies free from where it is
		return TRUE
	// Docking alongside a ship: the approach only starts in range of it (see in_docking_range()), so it's a short hop
	if(istype(D, /obj/docking_port/destination/dock_request))
		return FALSE
	var/list/pos = destination_position(D)
	if(!pos)
		return FALSE
	return overmap_path_length(get_x(), get_y(), planned_waypoints, pos[1], pos[2]) > OVERMAP_LOCAL_DISTANCE

/// Deciseconds to fly from where we are to (px, py), through waypoints if given. Null if the ship can't move.
/datum/overmap_object/ship/proc/travel_time_to(px, py, list/waypoints = null)
	var/dist = overmap_path_length(get_x(), get_y(), waypoints, px, py)
	if(dist <= OVERMAP_LOCAL_DISTANCE)
		return 0
	if(speed <= 0) // An engine-driven ship with no thrust, or its throttle at 0%
		return null
	if(engine_driven) // Flown by hand: the trip takes as long as the flying
		return dist / speed * 10
	return max(dist / speed * 10, overmap.min_travel_time)

/// Deciseconds a course to (px, py) through waypoints would take if plotted now. Matches get_eta() once underway.
/datum/overmap_object/ship/proc/course_time(px, py, list/waypoints = null)
	if(state == OVERMAP_SHIP_TRAVELING) // A reroute keeps the trip's clock running
		if(speed <= 0)
			return null
		var/dist = overmap_path_length(x, y, waypoints, px, py)
		if(engine_driven)
			return dist / speed * 10
		return max(dist / speed * 10, depart_time + overmap.min_travel_time - world.time, 0)
	. = travel_time_to(px, py, waypoints)
	if(. == 0 && shuttle?.transit_port) // A local hop, like landing from orbit, goes through the shuttle's own transit
		. = shuttle.get_transit_delay()

/// Whether every waypoint is within a small craft's range of its mothership
/datum/overmap_object/ship/proc/waypoints_in_range(list/waypoints)
	for(var/list/W in waypoints)
		if(!in_range(W[1], W[2]))
			return FALSE
	return TRUE

/// The visible planet at (px, py), if any. A ship stopped there is in its orbit.
/datum/overmap_object/ship/proc/planet_at(px, py)
	for(var/datum/overmap_object/poi/planet/P in overmap?.objects)
		if(P.is_visible_to(src) && overmap_distance(px, py, P.get_x(), P.get_y()) <= OVERMAP_LOCAL_DISTANCE)
			return P

/// The planet this ship is orbiting: stopped in deep space on the planet's spot
/datum/overmap_object/ship/proc/orbiting()
	if(state != OVERMAP_SHIP_IDLE || !deep_space || anchor != deep_space)
		return null
	return planet_at(deep_space.x, deep_space.y)

/// Re-checks which planet we orbit. If it changed, redraws the space background of everyone looking out of our parking vLevel.
/datum/overmap_object/ship/proc/update_orbit_backdrop()
	var/datum/overmap_object/poi/planet/P = orbiting()
	if(P == backdrop_planet)
		return
	backdrop_planet = P
	var/datum/virtual_z/vz = parking_port?.get_virtual_z()
	if(!vz)
		return
	for(var/client/C in clients)
		var/turf/T = get_turf(C.eye)
		if(T && C.mob?.hud_used && T.get_virtual_z() == vz)
			C.mob.hud_used.update_planet_backdrop()

/// The planet the ship parked here is orbiting, as an icon state in icons/turf/planet_backdrops.dmi
/datum/virtual_z/proc/orbit_backdrop()
	if(level_type != VZ_PARKING)
		return null
	var/datum/overmap_object/poi/planet/P = linked_shuttle?.overmap_ship?.backdrop_planet
	return P?.backdrop_state()

/// What a trip to D is called: D's area, or for our own parking port, the orbit or deep space it parks us in
/datum/overmap_object/ship/proc/destination_name(obj/docking_port/destination/D)
	if(D != parking_port)
		return capitalize(D.areaname)
	// Off the chart we have no position: coming back, we park wherever deep_space was left
	var/off_chart = state == OVERMAP_SHIP_OFFMAP && deep_space
	var/list/pos = off_chart ? list(deep_space.x, deep_space.y) : destination_position(D)
	var/datum/overmap_object/planet = planet_at(pos[1], pos[2])
	return planet ? "orbit of [planet.name]" : "deep space"

/// Where the ship is when docked at D: D's area, or for our own parking port, the orbit or deep space we're parked in
/datum/overmap_object/ship/proc/location_name(obj/docking_port/destination/D)
	if(D != parking_port || state == OVERMAP_SHIP_OFFMAP)
		return D.areaname
	var/datum/overmap_object/planet = orbiting()
	return planet ? "Orbit of [planet.name]" : "Deep space"

/// The rest of the current course as a list of list(x, y): the waypoints left, then the target
/datum/overmap_object/ship/proc/course_points()
	. = list()
	for(var/list/W in route)
		. += list(W.Copy())
	. += list(list(target_get_x(), target_get_y()))

/// Whether (px, py) is within a small craft's range of its mothership
/datum/overmap_object/ship/proc/in_range(px, py)
	if(!mothership || range <= 0)
		return TRUE
	return overmap_distance(mothership.get_x(), mothership.get_y(), px, py) <= range

/// Whether a small craft may fly to O whatever its range: its mothership, or the place its home port is at
/datum/overmap_object/ship/proc/always_reachable(datum/overmap_object/O)
	if(!O)
		return FALSE
	if(O == mothership)
		return TRUE
	return home_port && (home_port in O.ports_for(shuttle))

/// Checked by travel_to() and reroutes. Messages the user or console on failure.
/datum/overmap_object/ship/proc/can_reach(obj/docking_port/destination/D, mob/user, obj/machinery/computer/shuttle_control/broadcast)
	if(!overmap?.navigable || !D || !mothership || range <= 0)
		return TRUE // A chart-only sector doesn't limit where shuttles go
	if(D == home_port || (mothership.shuttle && (D in mothership.shuttle.docking_ports_aboard)))
		return TRUE // Going back to the mothership or home is always allowed, so a small craft is never stranded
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
	// Only a spool-up from a stop leaves with no course: it heads for its parking spot with no point picked
	var/course = D != parking_port || !isnull(planned_point)
	x = get_x()
	y = get_y()
	origin = anchor
	anchor = null
	state = OVERMAP_SHIP_TRAVELING
	set_target(D, pos)
	route = planned_waypoints ? planned_waypoints.Copy() : list()
	planned_waypoints = null
	planned_point = null
	depart_time = world.time
	last_tick = world.time
	arrival_warned = FALSE
	holding = FALSE
	update_orbit_backdrop() // Anyone left behind in our parking vLevel loses the planet with us
	if(engine_driven)
		begin_hand_flight(course)
	shuttle.on_overmap_departed(target_name())

/// Called when the shuttle starts a hop that doesn't cross the overmap, like lifting off a planet into its orbit
/datum/overmap_object/ship/proc/begin_local_hop(obj/docking_port/destination/D)
	if(D && D == parking_port && deep_space && state != OVERMAP_SHIP_OFFMAP)
		var/list/pos = destination_position(D)
		deep_space.x = pos[1]
		deep_space.y = pos[2]
	planned_point = null
	planned_waypoints = null

/datum/overmap_object/ship/proc/set_target(obj/docking_port/destination/D, list/pos)
	course_port = D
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
	var/datum/overmap_object/planet = planet_at(target_x, target_y)
	if(planet)
		return "orbit of [planet.name]"
	return "deep space"

/// Deciseconds until arrival, following the waypoints left. For a ship flown by hand, only while it points at the
/// chevron, and null otherwise; see helm_eta().
/datum/overmap_object/ship/proc/get_eta()
	if(state == OVERMAP_SHIP_CRUISING)
		return max(cruise_start + cruise_duration - world.time, 0)
	if(engine_driven && state == OVERMAP_SHIP_TRAVELING)
		return helm_eta()
	if(state != OVERMAP_SHIP_TRAVELING || speed <= 0)
		return 0
	var/dist = overmap_path_length(x, y, route, target_get_x(), target_get_y())
	return max(dist / speed * 10, depart_time + overmap.min_travel_time - world.time, 0)

/datum/overmap_object/ship/proc/travel_tick()
	var/dt = (world.time - last_tick) / 10
	last_tick = world.time
	if(!shuttle)
		cancel_travel(FALSE)
		return
	if(shuttle.current_port != shuttle.transit_port)
		interrupt_travel()
		return
	var/obj/docking_port/destination/D = shuttle.destination_port
	if(!D || !D.loc)
		// The port was deleted on the way, which clears destination_port (a planet an admin deleted)
		course_failed("The destination is gone.")
		return
	if(D != course_port)
		// Something else changed where the shuttle lands, like a docking approach turning back: head there instead
		set_target(D, destination_position(D))
		route.Cut()
		arrival_warned = FALSE
		holding = FALSE
		if(engine_driven)
			has_course = TRUE
			set_hand_course()
	if(istype(target, /datum/overmap_object/ship))
		var/datum/overmap_object/ship/chased = target
		if(chased.state == OVERMAP_SHIP_OFFMAP)
			course_failed("[chased.name] has left the sector.")
			return
		var/reason = shuttle.overmap_stop_chasing(chased)
		if(reason)
			course_failed(reason)
			return
	// Ships on engines are flown by hand: see code/modules/overmap/engines/helm.dm
	if(engine_driven)
		fly_by_hand(dt)
		return
	// Fly through the waypoints in order, carrying any distance left over into the next leg
	var/step = speed * dt
	while(step > 0)
		var/list/W = route.len ? route[1] : null
		var/tx = W ? W[1] : target_get_x()
		var/ty = W ? W[2] : target_get_y()
		var/dist = overmap_distance(x, y, tx, ty)
		if(dist > step)
			// The short way round, off one edge and back on at the other
			x += overmap_dx(x, tx) * step / dist
			y += overmap_dy(y, ty) * step / dist
			wrap_position()
			break
		x = tx
		y = ty
		step -= dist
		if(!W)
			break
		route.Cut(1, 2)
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
	// A ship under way on its engines can't be docked with, so hold off as if its port were taken
	var/datum/overmap_object/ship/carrier = overmap?.object_for_port(D)
	var/carrier_moving = istype(carrier) && carrier != src && carrier.moving_under_engines()
	if((D.docked_with && D.docked_with != shuttle.linked_port) || carrier_moving)
		if(engine_driven) // A stopped ship never loiters in hyperspace
			drop_out(arrival_blocked())
			return
		if(!holding)
			holding = TRUE
			shuttle.on_overmap_holding(D)
		return
	holding = FALSE
	// Its thrust fell on the way and can't hold up its weight: stop in the planet's orbit instead of landing
	if(D.on_planet() && !can_land_or_lift_off())
		var/msg = "Thrust-to-weight ratio is [round(thrust_to_weight(), 0.01)]. The [name] needs [SHIP_PLANET_MIN_TWR] to land."
		if(engine_driven)
			drop_out(msg)
		else
			fail_travel(msg)
		return
	if(D == parking_port && deep_space)
		deep_space.x = x
		deep_space.y = y
	state = OVERMAP_SHIP_IDLE
	target = null
	course_port = null
	route.Cut()
	shuttle.on_overmap_eta(0)
	shuttle.complete_flight() // Refreshes our anchor

/// Stops tracking the trip. If clear_shuttle, also tells the shuttle it isn't going anywhere.
/datum/overmap_object/ship/proc/cancel_travel(clear_shuttle = TRUE)
	if(state != OVERMAP_SHIP_TRAVELING)
		return
	state = OVERMAP_SHIP_IDLE
	target = null
	course_port = null
	route.Cut()
	holding = FALSE
	if(shuttle)
		shuttle.on_overmap_eta(0)
		if(clear_shuttle)
			clear_lz_warnings(shuttle.destination_port)
			shuttle.destination_port = null
			shuttle.moving = 0
			shuttle.on_overmap_flight_abandoned()
	refresh_anchor()

/// Something other than the overmap took the shuttle out of hyperspace (an admin teleport): the trip is over
/datum/overmap_object/ship/proc/interrupt_travel()
	var/obj/docking_port/destination/D = shuttle.destination_port
	cancel_travel()
	shuttle.previous_port = null
	shuttle.reset_visuals()
	if(D)
		shuttle.docking_flight_aborted(D) // An approach to a dock ends here
	log_game("[shuttle.name] ([shuttle.type]) was moved out of hyperspace mid-flight, ending its overmap trip.")

/// The course can't be finished. A ship flown by hand flies on without one; any other gives up the trip.
/datum/overmap_object/ship/proc/course_failed(reason)
	if(engine_driven)
		lose_course(reason)
	else
		fail_travel(reason)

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

/// Points the current trip at D, through waypoints if given, without the checks reroute() does
/datum/overmap_object/ship/proc/retarget(obj/docking_port/destination/D, list/pos, list/waypoints = null)
	clear_lz_warnings(shuttle.destination_port)
	shuttle.destination_port = D
	var/datum/virtual_z/vz = D.get_virtual_z()
	if(vz?.planet)
		vz.spawn_lz_warnings(shuttle)
	set_target(D, pos || destination_position(D))
	route = waypoints ? waypoints.Copy() : list()
	arrival_warned = FALSE
	holding = FALSE

/// Whether the helm can change course mid-flight: ships with can_reroute, and every ship flown by hand
/datum/overmap_object/ship/proc/may_reroute()
	return can_reroute || engine_driven

/// Changes course mid-flight. pos is only needed for points in deep space; waypoints replace the ones left.
/datum/overmap_object/ship/proc/reroute(obj/docking_port/destination/D, list/pos, mob/user, obj/machinery/computer/shuttle_control/broadcast, list/waypoints = null)
	var/fail_msg
	if(state != OVERMAP_SHIP_TRAVELING)
		fail_msg = "The [name] is not underway."
	else if(!may_reroute())
		fail_msg = "The [name] cannot change course in flight."
	else if(!D || !D.loc)
		fail_msg = "No approach vector to that destination."
	else if(D != parking_port && !destination_position(D))
		fail_msg = "[capitalize(D.areaname)] is not on the star map. Stop the ship first."
	else if(D.docked_with && D.docked_with != shuttle.linked_port)
		fail_msg = "[capitalize(D.areaname)] is in use by another shuttle."
	else if(D.require_admin_permission)
		fail_msg = "[capitalize(D.areaname)] requires docking clearance. Stop the ship first."
	else if(!waypoints_in_range(waypoints))
		fail_msg = "A waypoint is out of range. Small craft must stay within [range] units of the [mothership.name]."
	if(fail_msg)
		if(broadcast)
			broadcast.announce(fail_msg)
		else if(user)
			to_chat(user, "<span class='warning'>[fail_msg]</span>")
		return FALSE
	// The checks travel_to() makes before a trip: lockdown, whether this console may pick D at all, and whether the
	// engines can land there
	if(!shuttle.can_select_destination(D, broadcast, user) || !engines_allow_travel(broadcast, user, D))
		return FALSE
	if(D == parking_port)
		planned_point = pos
	if(!can_reach(D, user, broadcast) || !shuttle.overmap_can_plot(D, user, broadcast))
		planned_point = null
		return FALSE
	var/obj/docking_port/destination/old_port = shuttle.destination_port
	retarget(D, D == parking_port ? (pos || list(x, y)) : null, waypoints)
	planned_point = null
	if(engine_driven)
		has_course = TRUE
		set_hand_course()
	var/datum/shuttle_dock_request/R = shuttle.active_dock
	if(R?.state == SDR_STATE_INBOUND && R.dest == old_port && D != old_port)
		R.end("Docking approach called off: course changed.", "[shuttle.name]'s approach has been called off.")
	log_game("[user ? key_name(user) : "Something"] rerouted [shuttle.name] to [target_name()]")
	shuttle.on_overmap_rerouted(target_name())
	return TRUE

/// Drops out of hyperspace where we are. A ship flown by hand brakes to a stop instead, which drops it out.
/datum/overmap_object/ship/proc/abort(mob/user, obj/machinery/computer/shuttle_control/broadcast)
	if(engine_driven && state == OVERMAP_SHIP_TRAVELING)
		helm_brake(user)
		return TRUE
	if(!parking_port)
		var/msg = "The [name] cannot stop in deep space."
		if(broadcast)
			broadcast.announce(msg)
		else if(user)
			to_chat(user, "<span class='warning'>[msg]</span>")
		return FALSE
	return reroute(parking_port, list(x, y), user, broadcast)

//////////////////////////////
// Cruising (chart-only sectors)
//////////////////////////////

/// Called as the shuttle enters hyperspace on its own trip to D, which takes duration deciseconds. On a chart-only
/// sector the ship is drawn flying there meanwhile. Trips from or to somewhere off the chart aren't drawn.
/datum/overmap_object/ship/proc/begin_cruise(obj/docking_port/destination/D, duration)
	if(!overmap || overmap.navigable || state != OVERMAP_SHIP_IDLE || duration <= 0)
		return FALSE
	return cruise_to(overmap.object_for_port(D), duration)

/// Draws a trip from where we sit to O, lasting duration deciseconds. Returns TRUE if there is one to draw.
/datum/overmap_object/ship/proc/cruise_to(datum/overmap_object/O, duration)
	if(!O || O == src || anchor == src || anchor == O)
		return FALSE
	if(!anchor && !holding_in_hyperspace())
		return FALSE // Nowhere on the chart to draw it from
	var/datum/overmap_object/ship/other = O
	if(istype(other) && other.anchor == src) // Docked to us: it goes where we go
		return FALSE
	x = get_x()
	y = get_y()
	cruise_from_x = x
	cruise_from_y = y
	cruise_start = world.time
	cruise_duration = duration
	origin = anchor
	anchor = null
	target = O
	target_x = O.get_x()
	target_y = O.get_y()
	state = OVERMAP_SHIP_CRUISING
	return TRUE

/// How far along the drawn trip is, from 0 to 1
/datum/overmap_object/ship/proc/cruise_progress()
	if(cruise_duration <= 0)
		return 1
	return clamp((world.time - cruise_start) / cruise_duration, 0, 1)

/// Whether the ship is drawn holding in hyperspace, where an earlier drawn trip ended without landing
/datum/overmap_object/ship/proc/holding_in_hyperspace()
	return state == OVERMAP_SHIP_IDLE && !anchor && cruise_duration > 0 && shuttle && shuttle.current_port == shuttle.transit_port

/// Every SSovermap fire while cruising: once the shuttle lands, the ship sits where it landed. A trip that ends
/// without landing leaves it holding in hyperspace where it's drawn, until the crew picks somewhere else.
/datum/overmap_object/ship/proc/cruise_tick()
	if(!shuttle)
		end_cruise()
	else if(shuttle.current_port != shuttle.transit_port || !shuttle.destination_port)
		refresh_anchor()

/datum/overmap_object/ship/proc/end_cruise()
	if(state != OVERMAP_SHIP_CRUISING)
		return
	x = get_x()
	y = get_y()
	state = OVERMAP_SHIP_IDLE
	target = null
	origin = null
