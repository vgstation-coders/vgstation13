// Chart maths that doesn't need a map with an overmap
/datum/unit_test/overmap_placement
	uses_test_area = FALSE // Only datums, nothing on the map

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

	// A secret site gives nothing away: not a ship idle there, nor the course of a ship flying there
	var/datum/overmap_object/poi/site/hideout = new()
	hideout.secret = TRUE
	OM.place(hideout)
	var/datum/overmap_object/ship/raider = new(null)
	OM.add_object(raider)
	raider.anchor = hideout
	if(raider.is_visible_to(mother))
		fail("A ship idle at a secret site was visible to a ship that can't see the site")
	if(!raider.is_visible_to(raider))
		fail("A ship idle at a secret site should still see itself")
	raider.anchor = null
	raider.state = OVERMAP_SHIP_TRAVELING
	raider.target = hideout
	if(!raider.is_visible_to(mother))
		fail("A ship in flight should be visible")
	if(raider.course_visible_to(mother))
		fail("The course of a ship flying to a secret site was visible to a ship that can't see the site")
	if(!raider.course_visible_to(raider))
		fail("A ship should see its own course")

	// A ship that set out from a secret site can't be told apart, and its course gives nothing away, wherever it's headed
	raider.origin = hideout
	raider.target = mother
	if(!raider.is_visible_to(mother))
		fail("A ship in flight from a secret site should still be visible")
	if(raider.identity_visible_to(mother))
		fail("A ship in flight from a secret site was identified by a ship that can't see the site")
	if(raider.course_visible_to(mother))
		fail("The course of a ship flying from a secret site was visible to a ship that can't see the site")
	if(!raider.identity_visible_to(raider) || !raider.course_visible_to(raider))
		fail("A ship should know itself and its own course")
	raider.origin = null
	if(!raider.identity_visible_to(mother) || !raider.course_visible_to(mother))
		fail("A ship in flight from somewhere visible should be identified, with its course")

	// Deep space has no marker, but it's no secret
	var/datum/overmap_object/poi/deep_space/spot = new()
	OM.add_object(spot)
	raider.state = OVERMAP_SHIP_IDLE
	raider.target = null
	raider.anchor = spot
	if(!raider.is_visible_to(mother))
		fail("A ship parked in deep space should be visible")

	// Parked on a planet's spot, the ship is in its orbit and has that planet behind its stars
	var/datum/overmap_object/poi/planet/lava_world = new()
	lava_world.planet = new /datum/planet_type/lava
	OM.place(lava_world)
	spot.owner = raider
	raider.deep_space = spot
	raider.update_orbit_backdrop()
	if(raider.backdrop_planet)
		fail("A ship parked away from every planet has [raider.backdrop_planet.name] behind its stars")
	spot.x = lava_world.x
	spot.y = lava_world.y
	raider.update_orbit_backdrop()
	if(raider.backdrop_planet != lava_world)
		fail("A ship parked on a planet's spot should have the planet behind its stars")
	raider.state = OVERMAP_SHIP_TRAVELING
	raider.update_orbit_backdrop()
	if(raider.backdrop_planet)
		fail("A ship that left a planet's orbit still has the planet behind its stars")
	raider.state = OVERMAP_SHIP_IDLE
	raider.update_orbit_backdrop()
	// Every planet type has art of its own; a planet without gets the moon
	for(var/planet_path in typesof(/datum/planet_type))
		var/datum/planet_type/planet_type = planet_path
		lava_world.planet.icon_state = initial(planet_type.icon_state)
		if(lava_world.backdrop_state() != lava_world.planet.icon_state)
			fail("[planet_path] has no backdrop \"[lava_world.planet.icon_state]\" in icons/turf/planet_backdrops.dmi")
	lava_world.planet.icon_state = "no such planet"
	if(lava_world.backdrop_state() != "moon")
		fail("A planet without art should fall back to the moon, got \"[lava_world.backdrop_state()]\"")
	qdel(lava_world)
	if(raider.backdrop_planet)
		fail("A ship still has a deleted planet behind its stars")

	qdel(spot)
	if(raider.anchor)
		fail("A ship kept its anchor after the anchor left the chart")
	qdel(raider)
	qdel(hideout)

// A real trip on a map whose ship flies its overmap (the Odyssey). Skips elsewhere, like on CI's test map.
/datum/unit_test/overmap_ship_trip
	uses_test_area = FALSE // It flies the map's real ship, and the Odyssey has no test area

/datum/unit_test/overmap_ship_trip/start()
	var/datum/overmap/OM = SSovermap?.overmap
	var/datum/shuttle/S = map.ship_shuttle
	var/datum/overmap_object/ship/ship = S?.overmap_ship
	if(!OM?.navigable || !ship)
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

	// This checks courses that fly themselves. Ships on engines are flown by hand, see shuttle_helm.dm.
	var/old_engine_driven = ship.engine_driven
	var/old_speed = ship.speed
	if(ship.engine_driven)
		ship.engine_driven = FALSE
		ship.speed = ship.rated_speed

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
		ship.engine_driven = old_engine_driven
		ship.speed = old_speed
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
	ship.depart_time -= flown // Or the min_travel_time floor would still count from the real departure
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

	// Course changes make the checks travel_to() makes
	S.lockdown = TRUE
	if(ship.reroute(target_port, null))
		fail("[S.name] changed course while locked down")
	S.lockdown = FALSE
	var/obj/docking_port/destination/off_chart
	var/obj/docking_port/destination/not_ours
	for(var/obj/docking_port/destination/D in all_docking_ports)
		if(!D.loc || D.docked_with)
			continue
		if(!ship.destination_position(D))
			off_chart = off_chart || D
		else if(!(D in S.docking_ports) && !D.require_admin_permission)
			not_ours = not_ours || D
	if(off_chart && ship.reroute(off_chart, null))
		fail("[S.name] changed course to [off_chart.areaname], which isn't on the star map")
	var/obj/machinery/computer/shuttle_control/helm = locate() in S.control_consoles
	if(helm && !helm.allow_selecting_all && !helm.disk && not_ours && ship.reroute(not_ours, null, null, helm))
		fail("[S.name]'s helm changed course to [not_ours.areaname], which isn't one of its destinations")
	if(ship.target != start_anchor || S.destination_port != start_port)
		fail("A refused course change still changed course")

	// The destination is deleted on the way: stop in deep space instead
	if(ship.parking_port)
		S.destination_port = null // What deleting the port does (see /obj/docking_port/Destroy())
		ship.travel_tick()
		if(ship.state != OVERMAP_SHIP_TRAVELING || S.destination_port != ship.parking_port)
			fail("[S.name] didn't head for deep space when its destination was deleted")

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

	// Something else moves the ship out of hyperspace mid-flight: the trip ends and the helm is free again
	if(ship.state != OVERMAP_SHIP_TRAVELING && !target_port.docked_with)
		S.destination_port = target_port
		S.moving = 1
		S.pre_flight()
	if(ship.state == OVERMAP_SHIP_TRAVELING && !start_port.docked_with)
		S.move_to_dock(start_port)
		ship.travel_tick()
		if(ship.state == OVERMAP_SHIP_TRAVELING)
			fail("[S.name] kept travelling after something moved it out of hyperspace")
		if(S.destination_port || S.moving)
			fail("[S.name] still has a destination ([S.destination_port]) or is still moving ([S.moving]) after its trip was cut short")
		for(var/obj/structure/shuttle/engine/propulsion/odyssey/E in S.shuttle_contents())
			if(E.hyperspace_firing)
				fail("[S.name]'s engines kept firing after its trip was cut short")
				break

	// Put everything back
	if(ship.state == OVERMAP_SHIP_TRAVELING)
		ship.cancel_travel()
	S.destination_port = null
	S.moving = 0
	if(!start_port.docked_with)
		S.move_to_dock(start_port)
	ship.engine_driven = old_engine_driven
	ship.speed = old_speed
	ship.refresh_anchor()
	if(ship.anchor != start_anchor)
		fail("[S.name] didn't get back to [start_anchor.name]")

// Small craft on a map whose ships fly its overmap (the Odyssey's transfer shuttle). Skips elsewhere, like on CI's test map.
/datum/unit_test/overmap_small_craft
	uses_test_area = FALSE // It reads the map's real shuttles, and the Odyssey has no test area

/datum/unit_test/overmap_small_craft/start()
	var/datum/overmap/OM = SSovermap?.overmap
	var/datum/overmap_object/ship/mother = map.ship_shuttle?.overmap_ship
	if(!OM?.navigable || !mother)
		return
	var/datum/overmap_object/ship/craft
	for(var/datum/overmap_object/ship/S in OM.ships)
		if(S.mothership == mother && S.range > 0 && S.home_port && S.shuttle)
			craft = S
			break
	if(!craft)
		return

	// The way home is open however far the mothership is, and the chart says so
	var/datum/overmap_object/home = OM.object_for_port(craft.home_port)
	if(!home)
		fail("[craft.name]'s home port isn't on the chart")
		return
	var/datum/overmap_object/old_anchor = mother.anchor
	var/old_state = mother.state
	var/old_x = mother.x
	var/old_y = mother.y
	mother.anchor = null
	mother.state = OVERMAP_SHIP_IDLE
	mother.x = home.get_x() > OM.width / 2 ? 0 : OM.width
	mother.y = home.get_y() > OM.height / 2 ? 0 : OM.height
	if(craft.in_range(home.get_x(), home.get_y()))
		fail("Moving [mother.name] to a far corner should have put [home.name] out of [craft.name]'s range")
	if(!craft.can_reach(craft.home_port))
		fail("[craft.name] couldn't fly home to [home.name] with [mother.name] out of range")
	if(!craft.always_reachable(home))
		fail("The chart should show [home.name] as reachable for [craft.name] wherever [mother.name] is")
	if(!craft.always_reachable(mother))
		fail("The chart should show [mother.name] as reachable for [craft.name]")
	mother.anchor = old_anchor
	mother.state = old_state
	mother.x = old_x
	mother.y = old_y
	mother.refresh_anchor()

	// A small craft heading for its mothership turns back unless the mothership is parked in deep space
	var/obj/docking_port/destination/park = mother.parking_port
	if(park && mother.shuttle.current_port != park && !mother.shuttle.moving)
		if(!craft.shuttle.overmap_stop_chasing(mother))
			fail("[craft.name] would keep flying to [mother.name], which isn't parked in deep space")

// A ship parked in a planet's orbit shows that planet behind the stars of its parking vLevel.
// Skips on maps without an overmap, like CI's test map.
/datum/unit_test/overmap_orbit_backdrop
	uses_test_area = FALSE // It parks the map's real ship, and the Odyssey has no test area

/datum/unit_test/overmap_orbit_backdrop/start()
	var/datum/overmap/OM = SSovermap?.overmap
	var/datum/shuttle/S = map.ship_shuttle
	var/datum/overmap_object/ship/ship = S?.overmap_ship
	var/obj/docking_port/destination/start_port = S?.current_port
	if(!OM || !ship?.parking_port || !ship.deep_space || !start_port)
		return
	var/datum/overmap_object/start_anchor = ship.anchor
	var/datum/virtual_z/vz = ship.parking_port.get_virtual_z()
	var/list/old_point = list(ship.deep_space.x, ship.deep_space.y)
	if(vz.orbit_backdrop())
		fail("[S.name]'s parking vLevel shows a planet before the ship is parked in an orbit")

	// A planet of our own (the map's planets may still be generating), away from everything else on the chart
	var/datum/overmap_object/poi/planet/P = new()
	P.name = "Backdrop Test Planet"
	P.planet = new /datum/planet_type/lava
	OM.place(P)

	// Park on its spot
	ship.deep_space.x = P.x
	ship.deep_space.y = P.y
	S.move_to_dock(ship.parking_port)
	ship.refresh_anchor()
	if(ship.backdrop_planet != P)
		fail("[S.name] parked on [P.name]'s spot, but the planet behind its stars is [ship.backdrop_planet ? ship.backdrop_planet.name : "nothing"]")
	if(vz.orbit_backdrop() != "lava")
		fail("A lava planet's backdrop should be \"lava\", got \"[vz.orbit_backdrop()]\"")

	// Leaving across the overmap takes the planet away
	if(!ship.wants_transit(start_port))
		fail("A trip from [P.name] to [start_anchor?.name] should cross the overmap")
	else
		S.destination_port = start_port
		S.moving = 1
		S.pre_flight()
		if(ship.state != OVERMAP_SHIP_TRAVELING)
			fail("[S.name] didn't start travelling")
		if(ship.backdrop_planet || vz.orbit_backdrop())
			fail("[S.name] left [P.name]'s orbit, but its parking vLevel still shows the planet")
		ship.cancel_travel()
		S.move_to_dock(ship.parking_port)
		ship.refresh_anchor()
		if(ship.backdrop_planet != P)
			fail("[S.name] came back to [P.name]'s orbit, but the planet didn't come back")

	// So does deleting the planet
	qdel(P)
	if(ship.backdrop_planet || vz.orbit_backdrop())
		fail("[S.name]'s parking vLevel still shows a planet that was deleted")

	// Put everything back
	ship.deep_space.x = old_point[1]
	ship.deep_space.y = old_point[2]
	S.destination_port = null
	S.moving = 0
	if(!start_port.docked_with)
		S.move_to_dock(start_port)
	ship.refresh_anchor()
	if(ship.anchor != start_anchor)
		fail("[S.name] didn't get back to [start_anchor?.name]")

// BYOND shrinks the whole map to fit a screen icon that reaches past the view. The planet hangs from the view's bottom left tile,
// so nothing in it can be bigger than the view.
/datum/unit_test/planet_backdrop_fits_view
	uses_test_area = FALSE

/datum/unit_test/planet_backdrop_fits_view/start()
	var/obj/abstract/screen/parallax/planet/P = new()
	P.set_planet("lava")
	if(!P.overlays.len)
		fail("The lava planet has no surface")
	if(!P.vis_contents.len)
		fail("The lava planet has no moving parts")
	var/list/drawn = list(P)
	drawn += P.overlays
	drawn += P.vis_contents
	for(var/image/I as anything in drawn)
		var/icon/drawn_icon = icon(I.icon, I.icon_state)
		if(max(drawn_icon.Width(), drawn_icon.Height()) > 15 * WORLD_ICON_SIZE)
			fail("The planet draws a [drawn_icon.Width()]x[drawn_icon.Height()] icon on the screen, which shrinks the map")
	qdel(P)

// Chart-only sectors (every station map's): ships are drawn on their way, but shuttles fly as they always did
/datum/unit_test/overmap_chart_only
	uses_test_area = FALSE // Datums, and the map's own chart

/datum/unit_test/overmap_chart_only/start()
	// A cruising ship is drawn going from where it sat to where it's headed, on its shuttle's time
	var/datum/overmap/OM = new()
	OM.navigable = FALSE
	var/datum/overmap_object/poi/site/home_site = new()
	home_site.name = "Here"
	home_site.x = 10
	home_site.y = 10
	OM.add_object(home_site)
	var/datum/overmap_object/poi/site/away_site = new()
	away_site.name = "There"
	away_site.x = 30
	away_site.y = 10
	OM.add_object(away_site)
	var/datum/overmap_object/ship/ship = new(null)
	OM.add_object(ship)
	ship.anchor = home_site
	if(ship.cruise_to(home_site, 100))
		fail("A hop between two ports at [home_site.name] shouldn't be drawn")
	if(!ship.cruise_to(away_site, 100))
		fail("A ship at [home_site.name] wasn't drawn setting out for [away_site.name]")
	else
		ship.cruise_start = world.time - 50 // Halfway there
		if(abs(ship.get_x() - 20) > 0.01 || abs(ship.get_y() - 10) > 0.01)
			fail("Halfway through its trip the ship should be at 20,10, not [ship.get_x()],[ship.get_y()]")
		if(abs(ship.get_eta() - 50) > 0.01)
			fail("Halfway through a 100 ds trip the ETA should be 50 ds, got [ship.get_eta()]")
		if(!ship.in_flight() || !ship.is_visible_to(null))
			fail("A cruising ship should be drawn in flight")
		ship.cruise_start = world.time - 200 // Overdue: drawn at its destination until the shuttle lands
		if(ship.get_x() != 30 || ship.get_eta() != 0)
			fail("An overdue trip should be drawn at [away_site.name] with no ETA, not at [ship.get_x()] with [ship.get_eta()] ds left")
		ship.end_cruise()
		if(ship.state != OVERMAP_SHIP_IDLE || ship.target || ship.origin)
			fail("A ship kept its trip after it ended")
	qdel(ship)
	qdel(home_site)
	qdel(away_site)

	// A wall star map (no ship to see from) shows what the Deep Space Scanner found, unless an admin hid it from the scanner
	var/datum/overmap_object/poi/planet/scanned_planet = new()
	scanned_planet.planet = new /datum/planet_type()
	var/datum/overmap_object/poi/encounter/scanned_encounter = new()
	scanned_encounter.encounter = new /datum/encounter()
	var/datum/overmap_object/ship/lander = new(null)
	lander.anchor = scanned_planet
	if(!scanned_planet.is_visible_to(null) || !scanned_encounter.is_visible_to(null) || !lander.is_visible_to(null))
		fail("A wall star map should show scanned planets and encounters, and ships at them")
	scanned_planet.planet.hidden = TRUE
	scanned_encounter.encounter.hidden = TRUE
	if(scanned_planet.is_visible_to(null) || scanned_encounter.is_visible_to(null))
		fail("A wall star map showed a planet or encounter hidden from the Deep Space Scanner")
	if(lander.is_visible_to(null))
		fail("A ship parked at a planet hidden from the Deep Space Scanner gave it away on a wall star map")
	qdel(lander)
	qdel(scanned_planet)
	qdel(scanned_encounter)

	// The round's own chart: its shuttles keep their trips and consoles
	var/datum/overmap/sector = SSovermap?.overmap
	if(!sector || sector.navigable)
		return // The Odyssey flies its chart; overmap_ship_trip tests that
	for(var/datum/overmap_object/ship/S in sector.ships)
		if(!S.shuttle)
			continue
		for(var/obj/docking_port/destination/D in S.shuttle.docking_ports)
			if(S.wants_transit(D))
				fail("[S.shuttle.name] would cross the chart to [D.areaname] instead of flying on its own time")
				break
		for(var/obj/machinery/computer/shuttle_control/C in S.shuttle.control_consoles)
			if(C.get_overmap_ship())
				fail("[S.shuttle.name]'s console would show a star map instead of its destinations")
				break

	// A station map's chart has the station on it, and a wall map there marks it
	var/datum/overmap/station/station_sector = sector
	if(!istype(station_sector))
		return
	var/datum/overmap_object/poi/site/station = station_sector.station
	if(!station)
		fail("The station isn't on the chart")
		return
	if(station_sector.base_vlevel(map.zMainStation)?.overmap_poi != station)
		fail("The station's z-level doesn't lead to its place on the chart")
	if(!(station.sprite in icon_states('icons/ui/overmap/overmap.dmi')))
		fail("The station's star map sprite \"[station.sprite]\" isn't in icons/ui/overmap/overmap.dmi")
	var/list/payload = overmap_chart_payload(null, here = station)
	if(payload["here_id"] != station.id || payload["self_id"])
		fail("A wall star map on the station should mark the station, and follow no ship")
