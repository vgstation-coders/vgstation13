// Star map support for the shuttle control console. The TGUI side is ShuttleControl.tsx and common/StarMap.tsx.

/obj/machinery/computer/shuttle_control
	/// Star map selection: an overmap object id, "point" for a spot in deep space, or null
	var/overmap_selected = null
	/// list(x, y) when overmap_selected is "point"
	var/list/overmap_point = null
	/// Waypoints (each list(x, y)) the next course flies through, in order
	var/list/overmap_waypoints = list()

/obj/machinery/computer/shuttle_control/ui_assets(mob/user)
	if(SSovermap?.overmap?.navigable)
		return list(/datum/asset/spritesheet/overmap)
	return ..()

/// The ship this console plots courses for. Null on chart-only sectors: their consoles keep the destination list.
/obj/machinery/computer/shuttle_control/proc/get_overmap_ship()
	if(!SSovermap?.overmap?.navigable || !shuttle)
		return null
	return shuttle.overmap_ship

/// Seconds for a panel from a time in deciseconds. Null stays null: a ship with no thrust can't get there.
/proc/overmap_eta_s(time)
	return isnull(time) ? null : round(time / 10)

/proc/overmap_points_payload(list/points)
	. = list()
	for(var/list/P in points)
		. += list(list("x" = round(P[1], 0.1), "y" = round(P[2], 0.1)))

/**
 * The chart as self sees it, for common/StarMap.tsx: what's on it and where self is headed.
 * self may be null (a wall star map with no ship to follow): then only the chart is sent.
 * console, if given, adds what plotting a course from it needs to each entry; see overmap_payload().
 * here, if given, is the place a wall star map with no ship to follow is at: the map marks it.
 */
/proc/overmap_chart_payload(datum/overmap_object/ship/self, obj/machinery/computer/shuttle_control/console = null, datum/overmap_object/here = null)
	var/datum/overmap/OM = SSovermap?.overmap
	if(!OM)
		return null
	var/traveling = !!self?.in_flight()

	var/list/objects = list()
	for(var/datum/overmap_object/O in OM.objects)
		if(!O.is_visible_to(self))
			continue
		var/list/entry = list(
			"id" = O.id,
			"name" = O.name,
			"kind" = O.kind,
			"subkind" = O.subkind,
			"sprite" = O.sprite,
			"x" = round(O.get_x(), 0.1),
			"y" = round(O.get_y(), 0.1),
			"self" = O == self,
		)
		if(istype(O, /datum/overmap_object/ship))
			var/datum/overmap_object/ship/S = O
			if(!S.identity_visible_to(self))
				// It set out from somewhere self can't see: its name and sprite would say whose it is and where it came from
				entry["name"] = "Unidentified ship"
				entry["sprite"] = null
			entry["traveling"] = S.in_flight()
			if(S.engine_driven)
				// Flown by hand: it points along its heading, wherever its course goes
				entry["heading"] = round(S.heading)
				entry["hand_flown"] = TRUE
			if(S.in_flight())
				var/list/course = S.course_points()
				if(S.course_visible_to(self) && (!S.engine_driven || S.has_course))
					entry["route"] = overmap_points_payload(course)
				else if(!S.engine_driven)
					// Only which way it's flying, so its sprite still faces that way
					var/list/next = course[1]
					var/dist = overmap_distance(S.x, S.y, next[1], next[2])
					if(dist > 0)
						entry["facing"] = list("x" = round(S.x + overmap_dx(S.x, next[1]) / dist, 0.1), "y" = round(S.y + overmap_dy(S.y, next[2]) / dist, 0.1))
		if(console && O != self)
			console.overmap_plot_info(entry, O, self)
		objects += list(entry)

	// Where the ship is headed: the rest of the trip, or the course it takes once the pre-flight countdown ends
	var/list/course = null
	var/departing_to = null
	var/datum/shuttle/shuttle = self?.shuttle
	if(traveling)
		if(!self.engine_driven || self.has_course)
			course = self.course_points()
	else if(shuttle?.moving && shuttle.destination_port && !self.spooling)
		var/list/pos = self.destination_position(shuttle.destination_port)
		if(pos)
			course = list()
			for(var/list/W in self.planned_waypoints)
				course += list(W)
			course += list(pos)
			departing_to = self.destination_name(shuttle.destination_port)

	var/free_flight = traveling && self.engine_driven && !self.has_course
	var/list/travel = list(
		"active" = traveling,
		"dest_name" = traveling && !free_flight ? self.target_name() : null,
		"dest_id" = traveling && !free_flight ? self.target?.id : null,
		"eta_s" = traveling ? overmap_eta_s(self.get_eta()) : null,
		"holding" = traveling && self.holding,
		"route" = overmap_points_payload(course),
		"departing_to" = departing_to,
	)

	var/datum/overmap_object/orbited = self?.orbiting()
	return list(
		"width" = OM.width,
		"height" = OM.height,
		"wraps" = OM.navigable,
		"self_id" = self?.id,
		"self_name" = self?.name,
		"here_id" = here?.id,
		"here_name" = here?.name,
		"anchor_id" = (self?.state == OVERMAP_SHIP_IDLE) ? self.anchor?.id : null,
		"orbiting_id" = orbited?.id,
		"offmap" = self?.state == OVERMAP_SHIP_OFFMAP,
		"objects" = objects,
		"travel" = travel,
		"can_reroute" = !!self?.may_reroute(),
		"can_stop" = !!self?.parking_port,
		"hand_flown" = !!self?.engine_driven,
		"range" = self?.range || 0,
		"mothership_id" = self?.mothership?.id,
		"selected" = null,
		"point" = null,
		"waypoints" = list(),
		"max_waypoints" = OVERMAP_MAX_WAYPOINTS,
	)

/// Adds what plotting a course to O from this console needs to O's star map entry
/obj/machinery/computer/shuttle_control/proc/overmap_plot_info(list/entry, datum/overmap_object/O, datum/overmap_object/ship/self)
	var/list/ports = list()
	for(var/obj/docking_port/destination/D in O.ports_for(shuttle))
		ports += list(list(
			"ref" = "\ref[D]",
			"name" = capitalize(D.areaname),
			"in_use" = !!D.docked_with,
		))
	entry["ports"] = ports
	entry["plottable"] = !!O.can_host(shuttle)
	entry["orbitable"] = O.kind == OVERMAP_KIND_PLANET && !!self.parking_port
	entry["in_range"] = self.in_range(O.get_x(), O.get_y()) || self.always_reachable(O)
	entry["eta_s"] = overmap_eta_s(self.course_time(O.get_x(), O.get_y(), overmap_waypoints))
	entry["fuel"] = self.fuel_estimate(self.flight_seconds(O.get_x(), O.get_y(), overmap_waypoints))

/obj/machinery/computer/shuttle_control/proc/overmap_payload(mob/user)
	var/datum/overmap_object/ship/self = get_overmap_ship()
	if(!self)
		return null
	self.update_speed()
	. = overmap_chart_payload(self, src)

	var/list/waypoints = list()
	for(var/list/W in overmap_waypoints)
		waypoints += list(list(
			"x" = W[1],
			"y" = W[2],
			"in_range" = self.in_range(W[1], W[2]),
		))
	.["waypoints"] = waypoints

	// The rendezvous point of a request we sent or got, or of one agreed, for the chart's marker
	var/datum/shuttle_dock_request/R = shuttle.rendezvous_request
	if(!R && shuttle.pending_request?.rendezvous)
		R = shuttle.pending_request
	.["rendezvous"] = R ? list(
		"x" = R.rendezvous[1],
		"y" = R.rendezvous[2],
		"with" = R.other(shuttle).name,
		"agreed" = R.state == SDR_STATE_MEETING,
		"range" = SHIP_DOCK_RANGE,
	) : null

	.["selected"] = overmap_selected
	if(overmap_selected == "point" && overmap_point)
		.["point"] = list(
			"x" = overmap_point[1],
			"y" = overmap_point[2],
			"eta_s" = overmap_eta_s(self.course_time(overmap_point[1], overmap_point[2], overmap_waypoints)),
			"in_range" = self.in_range(overmap_point[1], overmap_point[2]),
			"fuel" = self.fuel_estimate(self.flight_seconds(overmap_point[1], overmap_point[2], overmap_waypoints)),
		)

/// Handles star map actions. Returns TRUE if the action was one of ours.
/obj/machinery/computer/shuttle_control/proc/overmap_act(action, list/params, mob/user)
	switch(action)
		if("overmap_select")
			var/datum/overmap/OM = SSovermap?.overmap
			var/datum/overmap_object/O = OM?.find_by_id(params["id"])
			// Clicking the selection again clears it
			overmap_selected = (O && O.id != overmap_selected) ? O.id : null
			overmap_point = null
			return TRUE
		if("overmap_deselect")
			overmap_selected = null
			overmap_point = null
			return TRUE
		if("overmap_select_point")
			var/datum/overmap/OM = SSovermap?.overmap
			var/px = text2num(params["x"])
			var/py = text2num(params["y"])
			if(!OM || isnull(px) || isnull(py))
				return TRUE
			overmap_selected = "point"
			overmap_point = list(round(clamp(px, 0, OM.width), 0.1), round(clamp(py, 0, OM.height), 0.1))
			return TRUE
		if("overmap_add_waypoint")
			var/datum/overmap/OM = SSovermap?.overmap
			var/px = text2num(params["x"])
			var/py = text2num(params["y"])
			if(!OM || isnull(px) || isnull(py))
				return TRUE
			if(overmap_waypoints.len >= OVERMAP_MAX_WAYPOINTS)
				to_chat(user, "<span class='warning'>A course can have at most [OVERMAP_MAX_WAYPOINTS] waypoints.</span>")
				return TRUE
			overmap_waypoints += list(list(round(clamp(px, 0, OM.width), 0.1), round(clamp(py, 0, OM.height), 0.1)))
			return TRUE
		if("overmap_remove_waypoint")
			var/index = text2num(params["index"])
			if(!isnull(index) && index >= 1 && index <= overmap_waypoints.len)
				overmap_waypoints.Cut(index, index + 1)
			return TRUE
		if("overmap_clear_waypoints")
			overmap_waypoints.Cut()
			return TRUE
		if("overmap_plot")
			if(!allowed(user))
				to_chat(user, "<span class='red'>Access denied.</span>")
				return TRUE
			overmap_plot(user, params["port"], params["mode"], params["id"])
			return TRUE
		if("overmap_abort")
			if(!allowed(user))
				to_chat(user, "<span class='red'>Access denied.</span>")
				return TRUE
			var/datum/overmap_object/ship/self = get_overmap_ship()
			self?.abort(user, src)
			return TRUE
		if("overmap_disk_send")
			if(!allowed(user))
				to_chat(user, "<span class='red'>Access denied.</span>")
				return TRUE
			overmap_disk_send(user)
			return TRUE
	return FALSE

/**
 * Plots a course to the selection (or to target_id), through the planned waypoints.
 * mode "orbit" stops in deep space on a planet's spot; anything else docks or lands at the target.
 */
/obj/machinery/computer/shuttle_control/proc/overmap_plot(mob/user, port_ref, mode, target_id)
	var/datum/overmap_object/ship/self = get_overmap_ship()
	if(!self)
		return
	if(self.state == OVERMAP_SHIP_OFFMAP)
		announce("The [self.name] is outside the sector.")
		return
	// A course plotted while spooling up from a stop replaces the spool-up: the ship leaves on the course instead
	self.cancel_spool()
	var/list/waypoints = overmap_waypoints.Copy()
	if(!self.waypoints_in_range(waypoints))
		announce("A waypoint is out of range. Small craft must stay within [self.range] units of the [self.mothership.name].")
		return

	var/datum/overmap_object/O
	if(target_id || overmap_selected != "point")
		O = SSovermap.overmap.find_by_id(target_id || overmap_selected)
		if(!O || O == self || !O.is_visible_to(self))
			announce("No destination selected.")
			return

	// Stopping in deep space: a point on the chart, or a planet's orbit
	var/list/stop_at
	var/stop_name
	if(!O)
		if(!overmap_point)
			return
		stop_at = overmap_point.Copy()
		stop_name = "deep space"
	else if(mode == "orbit")
		if(O.kind != OVERMAP_KIND_PLANET)
			announce("Only planets can be orbited.")
			return
		stop_at = list(O.get_x(), O.get_y())
		stop_name = "orbit of [O.name]"
	if(stop_at)
		if(!self.parking_port)
			announce("The [self.name] cannot stop in deep space.")
			return
		var/stop_flight = self.flight_seconds(stop_at[1], stop_at[2], waypoints)
		if(self.state == OVERMAP_SHIP_TRAVELING)
			if(self.reroute(self.parking_port, stop_at, user, src, waypoints))
				overmap_plotted(stop_flight)
			return
		if(shuttle.current_port == self.parking_port && !waypoints.len && overmap_distance(self.get_x(), self.get_y(), stop_at[1], stop_at[2]) <= OVERMAP_LOCAL_DISTANCE)
			announce("The [self.name] is already there.")
			return
		self.planned_point = stop_at
		self.planned_waypoints = waypoints
		if(shuttle.transit_port)
			shuttle.transit_port.areaname = "transit to [stop_name]"
		send_via_try_move(self.parking_port, user)
		if(shuttle.destination_port == self.parking_port)
			overmap_plotted(stop_flight)
		else // Didn't leave
			self.planned_point = null
			self.planned_waypoints = null
		return

	var/obj/docking_port/destination/D
	if(port_ref)
		D = locate(port_ref) in O.ports_for(shuttle)
	if(!D)
		D = O.resolve_port(shuttle)
	if(!D)
		announce("Unable to find a safe approach vector to [O.name].")
		return

	var/list/pos = self.destination_position(D)
	var/flight = pos ? self.flight_seconds(pos[1], pos[2], waypoints) : 0
	if(self.state == OVERMAP_SHIP_TRAVELING)
		if(self.reroute(D, null, user, src, waypoints))
			overmap_plotted(flight)
		return
	self.planned_waypoints = waypoints
	if(shuttle.transit_port)
		shuttle.transit_port.areaname = "transit to [O.name]"
	send_via_try_move(D, user)
	if(shuttle.destination_port == D)
		overmap_plotted(flight)
	else
		self.planned_waypoints = null

/// A course was plotted: its waypoints now belong to the ship. flight: seconds of overmap flight it takes, for the fuel warning.
/obj/machinery/computer/shuttle_control/proc/overmap_plotted(flight = 0)
	overmap_waypoints.Cut()
	if(overmap_selected == "point")
		overmap_selected = null
		overmap_point = null
	overmap_fuel_warning(flight)

/// Warns, without refusing, when an engine-driven ship hasn't the fuel or charge for `flight` seconds at today's output
/obj/machinery/computer/shuttle_control/proc/overmap_fuel_warning(flight)
	var/datum/overmap_object/ship/self = get_overmap_ship()
	var/list/estimate = self?.fuel_estimate(flight)
	if(!ship_fuel_short(estimate))
		return
	var/list/short = list()
	for(var/list/K in estimate)
		if(K["short"])
			short += "[K["kind"] == SHIP_ENGINE_ION ? "charge" : "gas"] [K["need"]] needed, [K["have"]] aboard"
	announce("Warning: not enough fuel for this course ([jointext(short, "; ")]). The engines may give out on the way.")

/// Sends the shuttle to the inserted coordinates disk's destination
/obj/machinery/computer/shuttle_control/proc/overmap_disk_send(mob/user)
	if(!disk || !shuttle || !disk.compatible(shuttle))
		return
	selected_port = null
	procgen_target = null
	if(istype(disk, /obj/item/weapon/disk/shuttle_coords/procedural))
		var/obj/item/weapon/disk/shuttle_coords/procedural/proc_disk = disk
		if(proc_disk.planet_ref)
			procgen_target = proc_disk.planet_ref.planet_name
		else if(proc_disk.encounter_ref)
			procgen_target = proc_disk.encounter_ref.encounter_name
	if(!procgen_target)
		if(!disk.destination)
			return
		selected_port = disk.destination
	try_move(user)

/// Sends the shuttle to D the same way the old destination list did, so console subtypes' try_move() checks apply
/obj/machinery/computer/shuttle_control/proc/send_via_try_move(obj/docking_port/destination/D, mob/user)
	selected_port = D
	procgen_target = null
	try_move(user)

/// Progress bar data for an overmap trip, or null if the shuttle isn't on one
/obj/machinery/computer/shuttle_control/proc/overmap_progress()
	var/datum/overmap_object/ship/self = get_overmap_ship()
	if(!self || self.state != OVERMAP_SHIP_TRAVELING)
		return null
	if(self.engine_driven)
		return self.helm_progress()
	var/eta = self.get_eta()
	var/elapsed = world.time - self.depart_time
	var/total = elapsed + eta
	return list(
		"phase" = "transit",
		"label" = self.holding ? "Holding near [self.target_name()]" : "En route to [self.target_name()]",
		"value" = total ? min(elapsed / total, 1) : 1,
		"remaining_s" = round(eta / 10),
	)
