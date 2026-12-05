// Star map support for the shuttle control console. The TGUI side is the "Star Map" tab of ShuttleControl.tsx.

/obj/machinery/computer/shuttle_control
	/// Star map selection: an overmap object id, "point" for a spot in deep space, or null
	var/overmap_selected = null
	/// list(x, y) when overmap_selected is "point"
	var/list/overmap_point = null

/obj/machinery/computer/shuttle_control/ui_assets(mob/user)
	if(SSovermap?.overmap)
		return list(/datum/asset/spritesheet/overmap)
	return ..()

/obj/machinery/computer/shuttle_control/proc/get_overmap_ship()
	if(!SSovermap?.overmap || !shuttle)
		return null
	return shuttle.overmap_ship

/obj/machinery/computer/shuttle_control/proc/overmap_payload(mob/user)
	var/datum/overmap_object/ship/self = get_overmap_ship()
	if(!self)
		return null
	var/datum/overmap/OM = SSovermap.overmap
	var/traveling = self.state == OVERMAP_SHIP_TRAVELING

	var/list/objects = list()
	for(var/datum/overmap_object/O in OM.objects)
		if(!O.is_visible_to(self))
			continue
		var/is_self = O == self
		var/list/entry = list(
			"id" = O.id,
			"name" = O.name,
			"kind" = O.kind,
			"subkind" = O.subkind,
			"sprite" = O.sprite,
			"x" = round(O.get_x(), 0.1),
			"y" = round(O.get_y(), 0.1),
			"self" = is_self,
		)
		if(istype(O, /datum/overmap_object/ship))
			var/datum/overmap_object/ship/S = O
			entry["traveling"] = S.state == OVERMAP_SHIP_TRAVELING
			if(S.state == OVERMAP_SHIP_TRAVELING)
				entry["dest_x"] = round(S.target_get_x(), 0.1)
				entry["dest_y"] = round(S.target_get_y(), 0.1)
		if(!is_self)
			var/list/ports = list()
			for(var/obj/docking_port/destination/D in O.ports_for(shuttle))
				ports += list(list(
					"ref" = "\ref[D]",
					"name" = capitalize(D.areaname),
					"in_use" = !!D.docked_with,
				))
			entry["ports"] = ports
			entry["plottable"] = !!O.can_host(shuttle)
			entry["in_range"] = self.in_range(O.get_x(), O.get_y()) || self.mothership == O
			entry["eta_s"] = round(self.travel_time_to(O.get_x(), O.get_y()) / 10)
		objects += list(entry)

	var/list/travel = list(
		"active" = traveling,
		"dest_name" = traveling ? self.target_name() : null,
		"dest_id" = traveling ? self.target?.id : null,
		"dest_x" = traveling ? round(self.target_get_x(), 0.1) : null,
		"dest_y" = traveling ? round(self.target_get_y(), 0.1) : null,
		"eta_s" = traveling ? round(self.get_eta() / 10) : null,
		"holding" = traveling && self.holding,
	)

	var/list/point = null
	if(overmap_selected == "point" && overmap_point)
		point = list(
			"x" = overmap_point[1],
			"y" = overmap_point[2],
			"eta_s" = round(self.travel_time_to(overmap_point[1], overmap_point[2]) / 10),
			"in_range" = self.in_range(overmap_point[1], overmap_point[2]),
		)

	return list(
		"name" = OM.name,
		"width" = OM.width,
		"height" = OM.height,
		"self_id" = self.id,
		"offmap" = self.state == OVERMAP_SHIP_OFFMAP,
		"objects" = objects,
		"travel" = travel,
		"can_reroute" = self.can_reroute,
		"can_stop" = !!self.parking_port,
		"range" = self.range,
		"mothership_id" = self.mothership?.id,
		"selected" = overmap_selected,
		"point" = point,
	)

/// Handles star map actions. Returns TRUE if the action was one of ours.
/obj/machinery/computer/shuttle_control/proc/overmap_act(action, list/params, mob/user)
	switch(action)
		if("overmap_select")
			var/datum/overmap/OM = SSovermap?.overmap
			var/datum/overmap_object/O = OM?.find_by_id(params["id"])
			overmap_selected = O?.id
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
		if("overmap_plot")
			if(!allowed(user))
				to_chat(user, "<span class='red'>Access denied.</span>")
				return TRUE
			overmap_plot(user, params["port"])
			return TRUE
		if("overmap_abort")
			if(!allowed(user))
				to_chat(user, "<span class='red'>Access denied.</span>")
				return TRUE
			var/datum/overmap_object/ship/self = get_overmap_ship()
			self?.abort(user, src)
			return TRUE
	return FALSE

/obj/machinery/computer/shuttle_control/proc/overmap_plot(mob/user, port_ref)
	var/datum/overmap_object/ship/self = get_overmap_ship()
	if(!self)
		return
	if(self.state == OVERMAP_SHIP_OFFMAP)
		announce("The [self.name] is outside the sector.")
		return

	if(overmap_selected == "point")
		if(!self.parking_port)
			announce("The [self.name] cannot stop in deep space.")
			return
		if(!overmap_point)
			return
		if(self.state == OVERMAP_SHIP_TRAVELING)
			self.reroute(self.parking_port, overmap_point.Copy(), user, src)
			return
		self.planned_point = overmap_point.Copy()
		if(shuttle.transit_port)
			shuttle.transit_port.areaname = "transit to deep space"
		send_via_try_move(self.parking_port, user)
		if(shuttle.destination_port != self.parking_port)
			self.planned_point = null // Didn't leave
		return

	var/datum/overmap_object/O = SSovermap.overmap.find_by_id(overmap_selected)
	if(!O || O == self || !O.is_visible_to(self))
		announce("No destination selected.")
		return
	var/obj/docking_port/destination/D
	if(port_ref)
		D = locate(port_ref) in O.ports_for(shuttle)
	if(!D)
		D = O.resolve_port(shuttle)
	if(!D)
		announce("Unable to find a safe approach vector to [O.name].")
		return

	if(self.state == OVERMAP_SHIP_TRAVELING)
		self.reroute(D, null, user, src)
		return
	if(shuttle.transit_port)
		shuttle.transit_port.areaname = "transit to [O.name]"
	send_via_try_move(D, user)

/// Sends the shuttle to D the same way the Destinations tab does, so console subtypes' try_move() checks apply
/obj/machinery/computer/shuttle_control/proc/send_via_try_move(obj/docking_port/destination/D, mob/user)
	selected_port = D
	procgen_target = null
	try_move(user)

/// Progress bar data for an overmap trip, or null if the shuttle isn't on one
/obj/machinery/computer/shuttle_control/proc/overmap_progress()
	var/datum/overmap_object/ship/self = get_overmap_ship()
	if(!self || self.state != OVERMAP_SHIP_TRAVELING)
		return null
	var/eta = self.get_eta()
	var/elapsed = world.time - self.depart_time
	var/total = elapsed + eta
	return list(
		"phase" = "transit",
		"label" = self.holding ? "Holding near [self.target_name()]" : "En route to [self.target_name()]",
		"value" = total ? min(elapsed / total, 1) : 1,
		"remaining_s" = round(eta / 10),
	)
