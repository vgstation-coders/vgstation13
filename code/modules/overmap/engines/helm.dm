// The helm of ships on engines: they're flown by hand. See code/modules/overmap/_docs.dm, "Helm".
// The console's side is at the end of this file; the panel is HelmPanel in tgui/.../ShuttleControl.tsx.

/datum/overmap_object/ship
	/// Bearing it flies along: degrees clockwise from the top of the chart
	var/heading = 0
	/// The bearing the helm set. The ship turns toward it at turn_rate().
	var/heading_goal = 0
	/// Master throttle, 0 to 1: the share of its top speed it flies at. 0 is a full stop.
	var/throttle = 1
	/// The throttle the helm set. The throttle jumps to it, or ramps there while ramping.
	var/throttle_goal = 1
	/// Smooth mode: the throttle ramps to each new setting at SHIP_HELM_RAMP_RATE, so changes never jolt anyone
	var/smooth_throttle = FALSE
	/// The throttle is ramping toward its goal: a slow brake, or a change made in smooth mode
	var/ramping = FALSE
	/// How far the ramp moved the throttle on this tick. A change of speed from it doesn't jolt anyone.
	var/ramp_step = 0
	/// Throttle per kind of engine (SHIP_ENGINE_*), 0 to 1. Kinds not listed run at full.
	var/list/kind_throttles = list()
	/// Speed on the last tick in flight. A sudden change from it jolts everyone aboard.
	var/last_speed = 0
	/// Top speed at full master throttle on the last tick in flight
	var/last_top_speed = 0
	/// Class of the last sudden change of speed in flight: SHIP_JOLT_NONE, SHIP_JOLT_TRIP or SHIP_JOLT_THROW
	var/last_jolt = SHIP_JOLT_NONE
	/// Whether the trip has a course to arrive at. A ship that spooled up from a stop flies free until one is plotted.
	var/has_course = FALSE
	/// Length of the course when it was set, for the console's progress bar
	var/course_length = 0
	/// Spooling up to leave a stop in deep space: the departure countdown takes SHIP_HELM_SPOOL_TIME and the ship flies free
	var/spooling = FALSE
	/// world.time of the last helm tick, for turning
	var/last_helm_tick = 0

//////////////////////////////
// Bearings
//////////////////////////////

/// A bearing in degrees, from 0 up to 360
/proc/overmap_bearing_normalize(bearing)
	return bearing - 360 * round(bearing / 360)

/// Bearing from (fx, fy) to (tx, ty): degrees clockwise from the top of the chart. Null if they're the same point.
/proc/overmap_bearing(fx, fy, tx, ty)
	var/dx = tx - fx
	var/dy = ty - fy
	if(!dx && !dy)
		return null
	return overmap_bearing_normalize(90 - arctan(dx, dy))

/// The shortest turn from one bearing to another, in degrees: negative to port, positive to starboard
/proc/overmap_turn_angle(from, onto)
	. = overmap_bearing_normalize(onto - from)
	if(. > 180)
		. -= 360

/// Distance from (px, py) to the segment from (ax, ay) to (bx, by)
/proc/overmap_segment_distance(ax, ay, bx, by, px, py)
	var/dx = bx - ax
	var/dy = by - ay
	var/len2 = dx * dx + dy * dy
	if(len2 <= 0)
		return overmap_distance(ax, ay, px, py)
	var/t = clamp(((px - ax) * dx + (py - ay) * dy) / len2, 0, 1)
	return overmap_distance(ax + t * dx, ay + t * dy, px, py)

/// v wrapped into [0, span): the chart's edges wrap around
/proc/overmap_wrap(v, span)
	if(span <= 0)
		return v
	return v - span * round(v / span)

//////////////////////////////
// What the helm has to work with
//////////////////////////////

/// Degrees a second it turns: SHIP_HELM_TURN_RATE at SHIP_HELM_TURN_MASS floor tiles, slower the heavier it is
/datum/overmap_object/ship/proc/turn_rate()
	return clamp(SHIP_HELM_TURN_RATE * sqrt(SHIP_HELM_TURN_MASS / max(1, mass())), SHIP_HELM_MIN_TURN_RATE, SHIP_HELM_MAX_TURN_RATE)

/// The helm's throttle for one kind of engine, 0 to 1
/datum/overmap_object/ship/proc/kind_throttle(kind)
	return (kind in kind_throttles) ? kind_throttles[kind] : 1

/// Thrust its engines would give at full master throttle, each kind at the helm's throttle for it
/datum/overmap_object/ship/proc/helm_thrust()
	. = 0
	for(var/datum/ship_engine/E in engines())
		. += E.thrust_now() * kind_throttle(E.kind)

/// Top speed at full master throttle, each kind of engine at the helm's throttle for it
/datum/overmap_object/ship/proc/helm_top_speed()
	return top_speed(helm_thrust())

/// Whether it's stopped in deep space (parked where it dropped out, or in orbit), where throttling up spools it up
/datum/overmap_object/ship/proc/stopped_in_deep_space()
	return engine_driven && state == OVERMAP_SHIP_IDLE && parking_port && shuttle?.current_port == parking_port && !shuttle.moving

/// The point the helm steers for: the next waypoint, then the target. Null with no course.
/datum/overmap_object/ship/proc/chevron_point()
	if(!has_course || state != OVERMAP_SHIP_TRAVELING)
		return null
	if(route.len && !in_arrival_range())
		return route[1]
	return list(target_get_x(), target_get_y())

/// Bearing of chevron_point(), or null
/datum/overmap_object/ship/proc/chevron_bearing()
	var/list/P = chevron_point()
	return P ? overmap_bearing(x, y, P[1], P[2]) : null

/// Whether stopping now arrives at the target
/datum/overmap_object/ship/proc/in_arrival_range()
	return has_course && state == OVERMAP_SHIP_TRAVELING && overmap_distance(x, y, target_get_x(), target_get_y()) <= SHIP_HELM_ARRIVAL_RANGE

/// Deciseconds to the target at today's speed, while the ship points at the chevron. Null otherwise.
/datum/overmap_object/ship/proc/helm_eta()
	if(!has_course || state != OVERMAP_SHIP_TRAVELING || speed <= 0)
		return null
	var/bearing = chevron_bearing()
	if(!isnull(bearing) && abs(overmap_turn_angle(heading, bearing)) > SHIP_HELM_ETA_ARC)
		return null
	return overmap_path_length(x, y, route, target_get_x(), target_get_y()) / speed * 10

/// Bearing of the course the ship is about to set out on, or null if it isn't leaving on an overmap trip
/datum/overmap_object/ship/proc/departure_bearing()
	var/obj/docking_port/destination/D = shuttle?.destination_port
	if(!D || !shuttle.moving || spooling || !wants_transit(D))
		return null
	var/list/next = planned_waypoints?.len ? planned_waypoints[1] : destination_position(D)
	if(!next)
		return null
	return overmap_bearing(get_x(), get_y(), next[1], next[2])

//////////////////////////////
// Ticks
//////////////////////////////

/// Every overmap tick, for ships on engines: turns the ship and ramps its throttle. In flight it flies on; before an
/// overmap trip it lines up on the course.
/datum/overmap_object/ship/proc/helm_tick()
	var/dt = last_helm_tick ? (world.time - last_helm_tick) / 10 : 0
	last_helm_tick = world.time
	if(state == OVERMAP_SHIP_TRAVELING)
		steer(dt)
		ramp_throttle(dt)
		travel_tick()
		return
	if(spooling && !shuttle?.moving) // Its countdown was called off some other way
		spooling = FALSE
	var/bearing = departure_bearing()
	if(!isnull(bearing))
		heading_goal = bearing
	steer(dt)
	// Not flying, the throttle sits where the helm set it
	throttle = throttle_goal
	ramping = FALSE
	update_speed()

/// Turns toward the heading the helm set, at turn_rate() degrees a second
/datum/overmap_object/ship/proc/steer(dt)
	var/turn = overmap_turn_angle(heading, heading_goal)
	if(!turn || dt <= 0)
		return
	var/most = turn_rate() * dt
	if(abs(turn) <= most)
		heading = heading_goal
	else
		heading = overmap_bearing_normalize(heading + (turn > 0 ? most : -most))

/// Moves the throttle toward its goal by SHIP_HELM_RAMP_RATE a second while ramping
/datum/overmap_object/ship/proc/ramp_throttle(dt)
	ramp_step = 0
	if(!ramping || dt <= 0)
		return
	var/most = SHIP_HELM_RAMP_RATE * dt
	var/before = throttle
	throttle = throttle_goal > throttle ? min(throttle_goal, throttle + most) : max(throttle_goal, throttle - most)
	ramp_step = throttle - before
	if(throttle == throttle_goal)
		ramping = FALSE

//////////////////////////////
// Flight
//////////////////////////////

/// Sets out on a trip flown by hand, from begin_transit(): at the throttle set, or ramping up to it in smooth mode,
/// lined up on the course if it has one
/datum/overmap_object/ship/proc/begin_hand_flight(course)
	has_course = course
	spooling = FALSE
	last_speed = 0
	ramp_step = 0
	if(smooth_throttle && throttle_goal > 0)
		throttle = 0
		ramping = TRUE
	else
		throttle = throttle_goal
		ramping = FALSE
	set_hand_course()
	var/bearing = chevron_bearing()
	if(!isnull(bearing))
		heading = bearing
		heading_goal = bearing

/// A course was set: the chevron and the progress bar follow it
/datum/overmap_object/ship/proc/set_hand_course()
	arrival_warned = FALSE
	course_length = has_course ? overmap_path_length(x, y, route, target_get_x(), target_get_y()) : 0

/**
 * One tick of flight by hand, from travel_tick(): burns the engines at the throttle, flies along the heading, passes
 * waypoints, and stops the ship once the throttle is down to 0 or the engines give out. A sudden change of speed jolts
 * everyone aboard.
 */
/datum/overmap_object/ship/proc/fly_by_hand(dt)
	if(dt <= 0)
		return
	if(throttle <= 0 && throttle_goal <= 0)
		// The ramp's own part of the change doesn't jolt anyone, so a slow brake stops softly
		stop_flight(-last_speed - ramp_step * last_top_speed)
		return
	var/thrust = throttle > 0 ? burn_engines(dt, throttle) : 0
	var/top = throttle > 0 ? top_speed(thrust / throttle) : helm_top_speed()
	if(throttle > 0 && top <= 0)
		if(helm_thrust() <= 0 && thrust_now() > 0) // The engines work: the helm throttled every kind aboard to 0%
			stop_flight(-last_speed)
		else
			engines_failed()
		return
	speed = throttle * top
	var/change = speed - last_speed - ramp_step * top
	last_speed = speed
	last_top_speed = top
	jolt(change)

	var/old_x = x
	var/old_y = y
	var/step = speed * dt
	x += sin(heading) * step
	y += cos(heading) * step
	pass_waypoints(old_x, old_y)
	if(overmap)
		x = overmap_wrap(x, overmap.width)
		y = overmap_wrap(y, overmap.height)

	var/in_range = in_arrival_range()
	if(in_range && !arrival_warned)
		shuttle.on_overmap_in_range(target_name())
	arrival_warned = in_range
	var/eta = helm_eta()
	shuttle.on_overmap_eta(eta ? eta : 0)

/// Drops the waypoints the ship passed close to on its way from (old_x, old_y)
/datum/overmap_object/ship/proc/pass_waypoints(old_x, old_y)
	while(route.len)
		var/list/W = route[1]
		if(overmap_segment_distance(old_x, old_y, x, y, W[1], W[2]) > SHIP_HELM_WAYPOINT_RANGE)
			return
		route.Cut(1, 2)

/**
 * Stops in flight: arrives if the ship is in range of its target, otherwise drops out of hyperspace into its parking spot
 * where it is. change: the sudden change of speed, which jolts everyone aboard once the ship has moved. reason, if
 * given, is announced.
 */
/datum/overmap_object/ship/proc/stop_flight(change = 0, reason = null)
	throttle = 0
	throttle_goal = 0
	ramping = FALSE
	last_speed = 0
	speed = 0
	if(in_arrival_range())
		var/why = arrival_blocked()
		if(!why)
			if(reason)
				shuttle.overmap_announce(reason)
			x = target_get_x()
			y = target_get_y()
			route.Cut()
			arrive()
			jolt(change)
			return
		reason = reason ? "[reason] [why]" : why
	drop_out(reason)
	jolt(change)

/// Why the ship can't arrive at its target now, or null if it can: the port is taken, or it's aboard a ship under way
/datum/overmap_object/ship/proc/arrival_blocked()
	var/obj/docking_port/destination/D = shuttle?.destination_port
	if(!D || !D.loc)
		return "The destination is gone."
	if(D.docked_with && D.docked_with != shuttle.linked_port)
		return "[capitalize(D.areaname)] is occupied."
	var/datum/overmap_object/ship/carrier = overmap?.object_for_port(D)
	if(istype(carrier) && carrier != src && carrier.moving_under_engines())
		return "The [carrier.name] is under way. It can only be docked with once it stops."
	return null

/// Whether it's under way in hyperspace on its engines, when nothing can dock with it
/datum/overmap_object/ship/proc/moving_under_engines()
	return engine_driven && state == OVERMAP_SHIP_TRAVELING

/// Drops out of hyperspace into its parking spot where it is. reason, if given, is announced first.
/datum/overmap_object/ship/proc/drop_out(reason = null)
	if(!parking_port || (parking_port.docked_with && parking_port.docked_with != shuttle.linked_port))
		fail_travel(reason || "There's nowhere to drop out to.")
		return
	shuttle.overmap_announce(reason ? "[reason] Dropping out of hyperspace." : "Dropping out of hyperspace.")
	var/obj/docking_port/destination/old_port = shuttle.destination_port
	retarget(parking_port, list(x, y))
	var/datum/shuttle_dock_request/R = shuttle.active_dock
	if(R?.state == SDR_STATE_INBOUND && R.dest == old_port && old_port != parking_port)
		R.end("Docking approach called off: the ship stopped.", "[shuttle.name]'s approach has been called off.")
	log_game("[shuttle.name] ([shuttle.type]) stopped and dropped out of hyperspace at [round(x, 0.1)],[round(y, 0.1)].")
	arrive()

/// Its target is gone, so it has no course any more. A ship flown by hand flies on.
/datum/overmap_object/ship/proc/lose_course(reason)
	if(!parking_port || (parking_port.docked_with && parking_port.docked_with != shuttle.linked_port))
		fail_travel(reason)
		return
	shuttle.overmap_announce("[reason] Course cleared.")
	retarget(parking_port, list(x, y))
	route.Cut()
	has_course = FALSE
	set_hand_course()

//////////////////////////////
// Spooling up from a stop
//////////////////////////////

/// Throttled up while stopped in deep space: spools up for SHIP_HELM_SPOOL_TIME, then flies free along its heading.
/// The departure countdown is the usual one (travel_to()), just longer, so docks and warnings work as for any trip.
/datum/overmap_object/ship/proc/start_spool(mob/user)
	if(spooling || !stopped_in_deep_space())
		return FALSE
	spooling = TRUE
	planned_point = null
	planned_waypoints = null
	shuttle.travel_to(parking_port, null, user)
	if(shuttle.destination_port != parking_port)
		spooling = FALSE
		return FALSE
	if(shuttle.transit_port)
		shuttle.transit_port.areaname = "hyperspace"
	shuttle.overmap_announce("Spooling up. Leaving in [SHIP_HELM_SPOOL_TIME / 10] seconds.")
	log_game("[user ? key_name(user) : "Something"] throttled up [shuttle.name] ([shuttle.type]) in deep space; it's spooling up.")
	return TRUE

/// Calls off a spool-up that hasn't finished
/datum/overmap_object/ship/proc/cancel_spool()
	if(!spooling)
		return
	spooling = FALSE
	if(state != OVERMAP_SHIP_TRAVELING && shuttle?.moving && shuttle.destination_port == parking_port)
		shuttle.cancel_flight()
		shuttle.overmap_announce("Spool-up called off.")

//////////////////////////////
// The helm's controls
//////////////////////////////

/datum/overmap_object/ship/proc/helm_set_heading(bearing)
	heading_goal = overmap_bearing_normalize(bearing)

/// Turns the heading the helm set by `degrees`: negative to port, positive to starboard
/datum/overmap_object/ship/proc/helm_turn(degrees)
	heading_goal = overmap_bearing_normalize(heading_goal + degrees)

/// Sets the master throttle, 0 to 1. In flight it jumps there, or ramps in smooth mode. Throttling up while stopped in
/// deep space spools the ship up, and 0 calls that off.
/datum/overmap_object/ship/proc/helm_set_throttle(value, mob/user)
	value = clamp(value, 0, 1)
	throttle_goal = value
	if(state == OVERMAP_SHIP_TRAVELING && smooth_throttle)
		ramping = TRUE
	else
		throttle = value
		ramping = FALSE
	if(value <= 0)
		cancel_spool()
	else if(stopped_in_deep_space())
		start_spool(user)

/// Full brake: the throttle drops to 0 at once, and the ship stops on the next tick
/datum/overmap_object/ship/proc/helm_brake(mob/user)
	throttle_goal = 0
	throttle = 0
	ramping = FALSE
	cancel_spool()
	if(state == OVERMAP_SHIP_TRAVELING)
		log_game("[user ? key_name(user) : "Something"] braked [shuttle.name] ([shuttle.type]) at [round(x, 0.1)],[round(y, 0.1)].")

/// Slow brake: the throttle ramps down to 0, and the ship stops without jolting anyone
/datum/overmap_object/ship/proc/helm_slow_brake(mob/user)
	throttle_goal = 0
	if(state == OVERMAP_SHIP_TRAVELING)
		ramping = TRUE
		log_game("[user ? key_name(user) : "Something"] slow-braked [shuttle.name] ([shuttle.type]) at [round(x, 0.1)],[round(y, 0.1)].")
	else
		throttle = 0
	cancel_spool()

/datum/overmap_object/ship/proc/helm_set_kind_throttle(kind, value)
	kind_throttles[kind] = clamp(value, 0, 1)

/// The console's progress bar in flight: the share of the course flown, or nothing in free flight
/datum/overmap_object/ship/proc/helm_progress()
	if(!has_course)
		return list("phase" = "transit", "label" = "Free flight", "value" = 0, "remaining_s" = null)
	var/left = overmap_path_length(x, y, route, target_get_x(), target_get_y())
	var/eta = helm_eta()
	return list(
		"phase" = "transit",
		"label" = in_arrival_range() ? "In range of [target_name()]" : "En route to [target_name()]",
		"value" = course_length > 0 ? clamp(1 - left / course_length, 0, 1) : 1,
		"remaining_s" = isnull(eta) ? null : round(eta / 10),
	)

/// The console's Helm panel. Null for ships not on engines.
/datum/overmap_object/ship/proc/helm_payload(obj/machinery/computer/shuttle_control/console, mob/user)
	if(!engine_driven)
		return null
	var/list/kinds = list()
	var/list/seen = list()
	for(var/datum/ship_engine/E in engines())
		if(E.kind in seen)
			continue
		seen += E.kind
		kinds += list(list("kind" = E.kind, "throttle" = round(kind_throttle(E.kind) * 100)))
	var/traveling = state == OVERMAP_SHIP_TRAVELING
	var/mode = "docked"
	if(traveling)
		mode = "flying"
	else if(spooling)
		mode = "spooling"
	else if(shuttle?.moving)
		mode = "departing"
	else if(stopped_in_deep_space())
		mode = "stopped"
	var/chevron = chevron_bearing()
	var/eta = helm_eta()
	return list(
		"mode" = mode,
		"heading" = round(heading, 0.1),
		"heading_goal" = round(heading_goal, 0.1),
		"turn_rate" = round(turn_rate(), 0.1),
		"turn_step" = SHIP_HELM_TURN_STEP,
		"throttle" = round(throttle * 100, 0.1),
		"throttle_goal" = round(throttle_goal * 100, 0.1),
		"smooth" = smooth_throttle,
		"ramping" = ramping,
		"ramp_rate" = SHIP_HELM_RAMP_RATE * 100,
		"kinds" = kinds,
		"speed" = round(traveling ? speed : 0, 0.01),
		"top_speed" = round(traveling ? last_top_speed : helm_top_speed(), 0.01),
		"chevron" = isnull(chevron) ? null : round(chevron, 0.1),
		"in_range" = in_arrival_range(),
		"eta_s" = isnull(eta) ? null : round(eta / 10),
		"can_steer" = !!console?.helm_allowed(user),
	)

//////////////////////////////
// The console
//////////////////////////////

/// Whether user may steer, throttle and brake: anyone with bridge access, or the ship's own access
/obj/machinery/computer/shuttle_control/proc/helm_allowed(mob/user)
	if(!user)
		return FALSE
	if(allowed(user))
		return TRUE
	return can_access(user.GetAccess(), list(access_heads))

/// Handles the Helm panel's actions. Returns TRUE if the action was one of ours.
/obj/machinery/computer/shuttle_control/proc/helm_act(action, list/params, mob/user)
	if(copytext(action, 1, 6) != "helm_")
		return FALSE
	var/datum/overmap_object/ship/self = get_overmap_ship()
	if(!self?.engine_driven)
		return TRUE
	if(!helm_allowed(user))
		to_chat(user, "<span class='red'>Access denied.</span>")
		return TRUE
	switch(action)
		if("helm_heading")
			var/bearing = helm_number(params["bearing"])
			if(!isnull(bearing))
				self.helm_set_heading(bearing)
		if("helm_turn")
			var/side = helm_number(params["side"])
			if(side)
				self.helm_turn(side > 0 ? SHIP_HELM_TURN_STEP : -SHIP_HELM_TURN_STEP)
		if("helm_throttle")
			var/value = helm_number(params["value"])
			if(!isnull(value))
				self.helm_set_throttle(value / 100, user)
		if("helm_kind_throttle")
			var/value = helm_number(params["value"])
			var/kind = params["kind"]
			if(!isnull(value) && (kind in list(SHIP_ENGINE_GAS, SHIP_ENGINE_ION, SHIP_ENGINE_FREE)))
				self.helm_set_kind_throttle(kind, value / 100)
		if("helm_brake")
			self.helm_brake(user)
		if("helm_slow_brake")
			self.helm_slow_brake(user)
		if("helm_smooth")
			self.smooth_throttle = !self.smooth_throttle
	return TRUE

/// A number sent by the panel, which may come as text. Null if it isn't one.
/proc/helm_number(value)
	if(isnum(value))
		return value
	return istext(value) ? text2num(value) : null
