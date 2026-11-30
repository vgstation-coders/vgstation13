// No shuttle may get stuck because of a landing zone conflict. For every pair of shuttles that can fly to
// planets: shuttle A plots a course to a planet, then shuttle B lands right where A planned to land.
// When A arrives it must still land on the planet instead of being stranded in transit.
/datum/unit_test/shuttle_landing_conflict

/datum/unit_test/shuttle_landing_conflict/start()
	// Shuttles that fly through transit, i.e. the ones that land on planets
	var/list/flyers = list()
	for(var/datum/shuttle/S in shuttles)
		if(S.transit_port && S.linked_port && S.linked_area && S.current_port)
			flyers += S
	if(flyers.len < 2)
		return

	var/list/start_ports = list()
	for(var/datum/shuttle/S in flyers)
		start_ports[S] = S.current_port

	for(var/datum/shuttle/A in flyers)
		for(var/datum/shuttle/B in flyers)
			if(A != B)
				check_pair(A, B)

	// Put everything back where it was
	for(var/datum/shuttle/S in start_ports)
		var/obj/docking_port/destination/D = start_ports[S]
		if(S.current_port != D && !D.docked_with)
			S.move_to_dock(D)

/datum/unit_test/shuttle_landing_conflict/proc/check_pair(datum/shuttle/A, datum/shuttle/B)
	var/list/size_a = A.get_size()
	var/list/size_b = B.get_size()
	var/datum/virtual_z/planet_vz = make_flat_planet(max(size_a[1], size_a[2]), max(size_b[1], size_b[2]))

	// A plots a course to the planet, as the shuttle console does
	var/obj/docking_port/destination/planet_surface/a_port = planet_vz.get_shuttle_landing_zone(A, size_a)
	if(!a_port)
		fail("[A.name] couldn't find a landing zone on an empty planet")
		return
	a_port.link_to_shuttle(A)

	// A heads into transit
	if(A.current_port != A.transit_port)
		A.move_to_dock(A.transit_port)
	A.destination_port = a_port
	A.moving = 1

	// B lands exactly where A planned to land
	var/obj/docking_port/destination/b_port = new(get_turf(a_port))
	b_port.dir = a_port.dir
	if(!B.move_to_dock(b_port))
		fail("Couldn't land [B.name] in [A.name]'s landing zone to set up the test")
		A.destination_port = null
		A.moving = 0
		return

	// A arrives
	A.complete_flight()

	if(A.moving || A.destination_port)
		fail("[A.name] is still flying after arriving at a planet where [B.name] blocked its landing zone")
	if(A.current_port == A.transit_port)
		fail("[A.name] got stuck in transit because [B.name] landed in its landing zone")
	else if(A.current_port?.get_virtual_z() != planet_vz)
		fail("[A.name] didn't land on the planet after [B.name] landed in its landing zone")

	// Leave the planet so the next pair starts clean
	B.move_to_dock(B.transit_port)
	if(A.current_port != A.transit_port)
		A.move_to_dock(A.transit_port)
	qdel(b_port)

// Makes a flat, empty planet with room for both shuttles to land side by side. It's surrounded by a ring of
// space as wide as the blocker is long, so the blocker stays inside this level whichever way it faces.
/datum/unit_test/shuttle_landing_conflict/proc/make_flat_planet(span_a, span_b)
	var/ring = span_b + 2
	var/surface = 2 * (span_a + span_b) + 2 * LANDING_ZONE_EDGE_BUFFER + 10
	var/size = surface + 2 * ring
	var/datum/virtual_z/vz = map.addVLevel(size)
	var/datum/planet_type/P = new
	P.default_baseturf = /turf/unsimulated/floor/planetary/concrete
	P.v = vz
	vz.planet = P
	vz.name = P.planet_name
	vz.level_type = VZ_PLANET
	var/area/planet/A = new
	A.planet = P
	A.v = vz
	for(var/turf/T in vz.get_turfs())
		var/rel_x = T.x - vz.x_min
		var/rel_y = T.y - vz.y_min
		if(rel_x < ring || rel_y < ring || rel_x >= size - ring || rel_y >= size - ring)
			continue
		T.ChangeTurf(/turf/unsimulated/floor/planetary/concrete)
		var/turf/new_turf = locate(T.x, T.y, T.z)
		A.contents += new_turf
		CHECK_TICK
	return vz
