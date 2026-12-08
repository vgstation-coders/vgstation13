// Chart maths that doesn't need a map with an overmap
/datum/unit_test/overmap_placement/start()
	var/datum/overmap/OM = new()
	OM.width = 40
	OM.height = 40
	OM.min_spacing = 5
	OM.edge_margin = 2

	var/list/sites = list()
	for(var/i = 1 to 8)
		var/datum/overmap_object/poi/site/S = new()
		S.name = "site [i]"
		OM.place(S)
		sites += S
		if(S.x < OM.edge_margin || S.x > OM.width - OM.edge_margin || S.y < OM.edge_margin || S.y > OM.height - OM.edge_margin)
			fail("[S.name] was placed off the chart at [S.x],[S.y]")

	for(var/i = 1 to sites.len)
		for(var/j = i + 1 to sites.len)
			var/datum/overmap_object/A = sites[i]
			var/datum/overmap_object/B = sites[j]
			if(A.distance_to(B) < OM.min_spacing)
				fail("[A.name] and [B.name] are [A.distance_to(B)] apart, closer than [OM.min_spacing]")
			if(A.id == B.id)
				fail("[A.name] and [B.name] share the id [A.id]")

	var/datum/overmap_object/poi/site/anchored = new()
	OM.place(anchored, list(10, 10, 12, 12))
	if(anchored.x < 10 || anchored.x > 12 || anchored.y < 10 || anchored.y > 12)
		fail("Anchored site landed outside its region at [anchored.x],[anchored.y]")

	// Ships without shuttles: speed, minimum trip time and small craft range
	var/datum/overmap_object/ship/mother = new(null)
	OM.add_object(mother)
	mother.x = 20
	mother.y = 20
	var/datum/overmap_object/ship/craft = new(null)
	OM.add_object(craft)
	craft.x = 20
	craft.y = 20
	craft.speed = 0.5
	craft.mothership = mother
	craft.range = 10

	if(craft.travel_time_to(20.2, 20) != 0)
		fail("A hop shorter than OVERMAP_LOCAL_DISTANCE should be local")
	if(craft.travel_time_to(21, 20) != OM.min_travel_time)
		fail("Short trips should take min_travel_time, got [craft.travel_time_to(21, 20)]")
	if(craft.travel_time_to(40, 20) != 400) // 20 units at 0.5 u/s = 40 s
		fail("A 20 unit trip at 0.5 u/s should take 400 ds, got [craft.travel_time_to(40, 20)]")
	if(!craft.in_range(28, 20))
		fail("A point 8 units from the mothership should be in range")
	if(craft.in_range(31, 20))
		fail("A point 11 units from the mothership should be out of range")

	// Waypoints: the course bends through each one, and its time follows the whole path
	var/list/detour = list(list(30, 20), list(30, 30))
	if(overmap_path_length(20, 20, detour, 40, 30) != 30)
		fail("A course through (30,20) and (30,30) to (40,30) should be 30 units, got [overmap_path_length(20, 20, detour, 40, 30)]")
	if(craft.course_time(40, 30, detour) != 600) // 30 units at 0.5 u/s = 60 s
		fail("A 30 unit course at 0.5 u/s should take 600 ds, got [craft.course_time(40, 30, detour)]")
	if(!craft.waypoints_in_range(list(list(25, 20))))
		fail("A waypoint 5 units from the mothership should be in range")
	if(craft.waypoints_in_range(detour))
		fail("A waypoint 14 units from the mothership should be out of range")

	if(OM.find_by_id(craft.id) != craft)
		fail("find_by_id didn't find the craft")
	qdel(craft)
	if(craft in OM.ships)
		fail("A deleted ship stayed on the chart")

// A real trip on a map with an overmap (the Odyssey). Skips elsewhere, like on CI's test map.
/datum/unit_test/overmap_ship_trip/start()
	var/datum/overmap/OM = SSovermap?.overmap
	var/datum/shuttle/S = map.ship_shuttle
	var/datum/overmap_object/ship/ship = S?.overmap_ship
	if(!OM || !ship)
		return
	var/obj/docking_port/destination/start_port = S.current_port
	var/datum/overmap_object/start_anchor = ship.anchor
	if(!start_port || !start_anchor)
		fail("[S.name] isn't anchored anywhere at roundstart")
		return

	// Pick the farthest fixed site the ship has a port at (planets would make landing zones)
	var/datum/overmap_object/poi/target
	var/obj/docking_port/destination/target_port
	for(var/datum/overmap_object/poi/site/P in OM.objects)
		if(P == start_anchor)
			continue
		var/obj/docking_port/destination/D = P.resolve_port(S)
		if(!D || D.docked_with)
			continue
		if(!target || ship.distance_to(P) > ship.distance_to(target))
			target = P
			target_port = D
	if(!target)
		fail("No other point of interest has a port for [S.name]")
		return
	if(!ship.wants_transit(target_port))
		fail("A trip from [start_anchor.name] to [target.name] should cross the overmap")
		return

	// Depart through a waypoint off to the side, as if the pre-flight countdown just finished
	var/list/waypoint = list(
		clamp((ship.get_x() + target.get_x()) / 2 + 5, 0, OM.width),
		clamp((ship.get_y() + target.get_y()) / 2 + 5, 0, OM.height),
	)
	ship.planned_waypoints = list(waypoint)
	var/plotted_eta = ship.course_time(target.get_x(), target.get_y(), ship.planned_waypoints)
	S.destination_port = target_port
	S.moving = 1
	S.pre_flight()
	if(ship.state != OVERMAP_SHIP_TRAVELING)
		fail("[S.name] didn't start travelling")
		return
	if(S.current_port != S.transit_port)
		fail("[S.name] didn't enter hyperspace")
	if(ship.route.len != 1)
		fail("[S.name] should fly through 1 waypoint, but its route has [ship.route.len]")
	if(abs(ship.get_eta() - plotted_eta) > 1)
		fail("The ETA on departure ([ship.get_eta()] ds) should match the plotted one ([plotted_eta] ds)")

	// Fly a little past the waypoint: the ETA falls by exactly the time flown
	var/flown = round(overmap_distance(ship.x, ship.y, waypoint[1], waypoint[2]) / ship.speed * 10) + 20
	var/eta_before = ship.get_eta()
	ship.last_tick = world.time - flown
	ship.travel_tick()
	if(ship.route.len)
		fail("[S.name] didn't pass its waypoint after [flown] ds")
	if(abs(ship.get_eta() - (eta_before - flown)) > 1)
		fail("After flying [flown] ds the ETA should be [eta_before - flown] ds, got [ship.get_eta()] ds")

	// Halfway there, change course back home
	ship.x = (ship.x + target.get_x()) / 2
	ship.y = (ship.y + target.get_y()) / 2
	if(!ship.reroute(start_port, null))
		fail("Rerouting back to [start_anchor.name] failed")
	if(ship.target != start_anchor)
		fail("Rerouting didn't change the target to [start_anchor.name]")

	// Drop out where we are
	if(ship.parking_port)
		if(!ship.abort())
			fail("Dropping out to deep space failed")
		else
			ship.depart_time -= OM.min_travel_time
			ship.travel_tick()
			if(S.current_port != ship.parking_port)
				fail("[S.name] didn't stop in deep space after dropping out")
			else if(ship.anchor != ship.deep_space)
				fail("[S.name] isn't anchored to its deep space point after dropping out")
			else if(ship.deep_space.distance_to(start_anchor) < 1)
				fail("The deep space point should be partway along the route, not at [start_anchor.name]")
			else
				// Stopped on a planet's spot, the ship is in its orbit
				var/datum/overmap_object/poi/planet/P = locate() in OM.objects
				if(P?.is_visible_to(ship))
					ship.deep_space.x = P.x
					ship.deep_space.y = P.y
					if(ship.orbiting() != P)
						fail("[S.name] stopped on [P.name]'s spot but isn't orbiting it")

	// Put everything back
	if(ship.state == OVERMAP_SHIP_TRAVELING)
		ship.cancel_travel()
	S.destination_port = null
	S.moving = 0
	if(!start_port.docked_with)
		S.move_to_dock(start_port)
	ship.refresh_anchor()
	if(ship.anchor != start_anchor)
		fail("[S.name] didn't get back to [start_anchor.name]")
