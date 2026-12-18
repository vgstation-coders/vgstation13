// Shuttles flying from where they are (A) to another destination (B) and back must come home exactly as they left,
// and leave B as they found it. Every turf of the shuttle and of the ground at B is recorded before the trip and
// compared after it, along with the records kept by turf (day/night, weather, camera chunks, lighting).
// See move_to_dock() and move_area_to() in code/datums/shuttle.dm.
// This test doesn't use the test area: it needs the map's real shuttles and their destinations, and CI runs it on the
// Odyssey, which has a ship and no test area. Every shuttle it moves is put back at the port it started at, and the
// destination port it may make for the ship is deleted. The vLevel that port is in, the parking vLevels and ports made
// for a shuttle docking alongside the ship, and a vox skipjack it loads stay, like those the game makes: vLevels can't
// be given back.

// Most lines logged per field per trip, so a field that differs on every turf doesn't flood the log
#define SHUTTLE_ROUND_TRIP_MAX_LINES 10

// What a set of turfs looked like at one moment: each turf's fields, and the fields of every movable on them.
// Positions are given relative to origin.
/datum/round_trip_snapshot
	var/turf/origin
	var/list/turfs = list() // turf = list(field = value)
	var/list/objects = list() // atom/movable = list(field = value)

/datum/unit_test/shuttle_round_trip
	uses_test_area = FALSE
	// Differences this test already knows about, with the issue that reports each, or "new". They're logged instead of
	// failing the test. Take one off once its fix is merged, so the test catches it coming back. One that no shuttle
	// shows any more is logged too.
	// Each is a field ("turf.icon_state", "object.anchored"), optionally followed by a type it's limited to.
	var/list/expected_failures = list(
		// Turfs left behind are all added to the day/night cycle of the refill area's vLevel, and turfs landed on aren't removed from it
		"turf.daynight" = "new: day/night turfs aren't put back",
		// The Odyssey's outside deck isn't under weather at round start, and is once it moves
		"turf.weather" = "new: weather turfs aren't put back",
		"turf.weather_shown" = "new: weather turfs aren't put back",
		// The ground under a shuttle comes back as the refill area and plane, not what it was
		"turf.area" = "new: ground comes back in the refill area",
		"turf.lighting" = "new: ground comes back in the refill area, lit when it wasn't",
		"turf.plane" = "new: ground loses its plane",
		"object.where /obj/effect/edge_overlay" = "new: edge overlays next to a shuttle are deleted when it leaves",
		// Space loaded with the map skips initialize() (skip_turf_init), so it has no parallax dust. Space a shuttle leaves is new, and has it.
		"turf.overlays /turf/space" = "new: space a shuttle leaves gets parallax dust that map-loaded space doesn't have"
	)
	var/list/start_ports = list() // shuttle = destination port it started at
	var/obj/docking_port/destination/made_port // The destination check_ship() made for the ship, if it made one
	var/list/expected_seen = list() // expected failure = differences found
	var/list/trip_counts = list() // field = differences found during the current trip

/datum/unit_test/shuttle_round_trip/start()
	for(var/datum/shuttle/S in shuttles)
		start_ports[S] = S.current_port

	// Every shuttle on its own, to the first free destination it has with room for it
	var/tested = 0
	for(var/datum/shuttle/S in shuttles.Copy())
		if(!S.linked_port || !S.linked_area || !S.current_port || S.moving)
			world.log << "[type]: skipped [S.name] ([S.type]), it [!S.linked_port ? "has no docking port" : (!S.linked_area ? "isn't on the map" : (!S.current_port ? "isn't docked anywhere" : "is moving"))]"
			continue
		var/list/reasons = list()
		var/obj/docking_port/destination/B = find_destination(S, reasons)
		if(!B)
			world.log << "[type]: skipped [S.name] ([S.type]), it has nowhere free to go[reasons.len ? ": [jointext(reasons, "; ")]" : ""]"
			continue
		round_trip(S, B)
		tested++
	if(!tested)
		world.log << "[type]: no shuttle on [map.nameLong] has a free second destination"

	// The ship, with one shuttle docked aboard that it carries along and another docked alongside it
	check_ship()

	put_everything_back()

	for(var/expected in expected_failures)
		if(expected_seen[expected])
			world.log << "[type]: expected failure [expected] ([expected_failures[expected]]): [expected_seen[expected]] difference\s"
		else
			world.log << "[type]: expected failure [expected] ([expected_failures[expected]]) didn't show up on [map.nameLong]. If it's fixed, take it off the list."

// Flies S from where it is to B and back, and compares the turfs around its hull and at B with how they were before.
// also_recorded lists shuttles that don't move but sit close enough to be affected, like one docked alongside.
/datum/unit_test/shuttle_round_trip/proc/round_trip(datum/shuttle/S, obj/docking_port/destination/B, list/also_recorded, label)
	var/obj/docking_port/destination/A = S.current_port
	var/turf/home = get_turf(S.linked_port)
	if(!label)
		label = "[S.name] ([S.type]), [A.areaname] to [B.areaname] and back"
	trip_counts = list()

	var/list/carried = carried_shuttles(S)
	var/list/group = list(S) + carried
	if(also_recorded)
		group |= also_recorded
	var/list/hull = list()
	for(var/datum/shuttle/member in group)
		for(var/turf/T in member.hull_turfs())
			hull[T] = TRUE
	var/list/landing = landing_turfs(S, B)
	var/list/here = with_margin(hull, group)
	var/list/there = with_margin(landing, group)
	make_camera_chunks(here)
	make_camera_chunks(there)

	// What's in the way at B is crushed by design, so it isn't compared
	var/list/crushed = list()
	for(var/turf/T in landing)
		for(var/atom/movable/AM in T)
			if(is_recorded(AM))
				crushed[AM] = TRUE

	var/turf/landing_origin = B.get_docking_turf()
	var/list/fixtures = add_fixtures(S)
	var/datum/round_trip_snapshot/here_before = take_snapshot(here, home)
	var/datum/round_trip_snapshot/there_before = take_snapshot(there, landing_origin, null, crushed)
	var/list/carried_names = list()
	for(var/datum/shuttle/C in carried)
		carried_names += C.name
	world.log << "[type]: [label]: [hull.len] hull turfs in [S.linked_areas.len] area\s, [here.len] turfs recorded around them, [there.len] at [B.areaname][carried_names.len ? ", carrying [english_list(carried_names)]" : ""][crushed.len ? ", crushing [crushed.len] thing\s there" : ""]"

	if(!S.move_to_dock(B, ignore_innacuracy = TRUE) || S.current_port != B)
		TEST_FAIL("[label]: couldn't move to [B.areaname]")
		remove_fixtures(fixtures, S, home)
		return
	for(var/datum/shuttle/C in carried)
		if(C.current_port != carried[C] || !S.has_area(get_area(C.current_port)))
			TEST_FAIL("[label]: [C.name] didn't come along to [B.areaname]")
	if(!S.move_to_dock(A, ignore_innacuracy = TRUE) || S.current_port != A)
		TEST_FAIL("[label]: couldn't move back to [A.areaname] from [B.areaname]")
		remove_fixtures(fixtures, S, home)
		return
	if(get_turf(S.linked_port) != home)
		TEST_FAIL("[label]: came back to [describe_turf(get_turf(S.linked_port), home)], not to where it left from ([home.x],[home.y],[home.z])")

	compare(here_before, take_snapshot(here, home, here_before), "[label]: back at [A.areaname]")
	compare(there_before, take_snapshot(there, landing_origin, there_before, crushed), "[label]: left behind at [B.areaname]")
	remove_fixtures(fixtures, S, home)
	var/list/summary = list()
	for(var/field in trip_counts)
		summary += "[field] [trip_counts[field]]"
	world.log << "[type]: [label]: [summary.len ? "differences: [jointext(summary, ", ")]" : "no differences"]"

// Puts a decal and a canister connected to a connector port on a free floor of S, a decal on a plated catwalk if it has
// one, and a bullet hole, an engraving and rot on a wall, so every trip checks that they come back as they left
// (#34109, #18050), whether or not the map has any. Returns what remove_fixtures() takes away.
/datum/unit_test/shuttle_round_trip/proc/add_fixtures(datum/shuttle/S)
	. = list()
	var/turf/simulated/floor/catwalk = free_floor(S, TRUE)
	if(catwalk)
		catwalk.AddDecal(image('icons/effects/floor_decals.dmi', icon_state = "siding", dir = NORTH))
		. += catwalk
	for(var/turf/simulated/wall/W in S.hull_turfs())
		if((W.turf_flags & SHUTTLE_TURF) && !W.bullet_marks && !W.engraving && !W.rotting)
			W.add_bullet_mark("peephole", 0)
			W.engraving = "Depicted on the wall is an image of a shuttle."
			W.engraving_picture = icon('icons/effects/crayondecal.dmi', "guy")
			W.overlays += W.engraving_picture
			W.rot()
			. += W
			break
	var/turf/simulated/floor/F = free_floor(S)
	if(!F)
		world.log << "[type]: [S.name] has no free floor for a decal and a canister"
		return
	F.AddDecal(image('icons/effects/floor_decals.dmi', icon_state = "siding", dir = EAST))
	var/obj/machinery/atmospherics/unary/portables_connector/port = new(F)
	var/obj/machinery/portable_atmospherics/canister/C = new(F)
	if(!C.connect(port))
		TEST_FAIL("Couldn't connect a canister to a connector port on [S.name]")
	. += list(F, port, C)

// Takes the fixtures away again. Their turfs are only S's while it sits at home, where add_fixtures() found them: with S
// stranded elsewhere by a failed trip, they're the ground it left, whose own decals and holes stay.
/datum/unit_test/shuttle_round_trip/proc/remove_fixtures(list/fixtures, datum/shuttle/S, turf/home)
	var/at_home = get_turf(S.linked_port) == home
	for(var/atom/thing in fixtures)
		if(isturf(thing))
			if(!at_home)
				continue
			var/turf/T = thing
			T.ClearDecals()
			T.remove_bullet_marks()
			if(istype(T, /turf/simulated/wall))
				var/turf/simulated/wall/W = T
				W.overlays -= W.engraving_picture
				W.engraving = null
				W.engraving_picture = null
				W.remove_rot()
		else if(!QDELETED(thing))
			qdel(thing)

// A floor of S that moves with it and has no decals: a plated catwalk if catwalk is set, and otherwise any other floor
// with no pipes, portable atmospherics or anything dense on it
/datum/unit_test/shuttle_round_trip/proc/free_floor(datum/shuttle/S, catwalk = FALSE)
	for(var/turf/simulated/floor/F in S.hull_turfs())
		if(!(F.turf_flags & SHUTTLE_TURF) || F.is_plated_catwalk() != catwalk || length(F.turfdecals))
			continue
		if(catwalk)
			return F
		var/free = TRUE
		for(var/atom/movable/AM in F)
			if(AM.density || istype(AM, /obj/machinery/atmospherics) || istype(AM, /obj/machinery/portable_atmospherics))
				free = FALSE
				break
		if(free)
			return F

// A free destination S can fly to and come back from, other than the one it's at. Ones it lands on nothing at come
// first, then ones on a planet, as their ground has the most to put back (weather, day and night).
// Adds why each other destination won't do to reasons.
/datum/unit_test/shuttle_round_trip/proc/find_destination(datum/shuttle/S, list/reasons)
	var/list/clear = list()
	var/list/crushing = list()
	var/list/carried = carried_shuttles(S)
	for(var/obj/docking_port/destination/D in S.docking_ports)
		if(QDELETED(D) || !D.loc || D == S.current_port || (D in S.temporary_destinations))
			continue
		if(D.docked_with)
			reasons += "[D.areaname] is taken"
			continue
		// Docking aboard another shuttle isn't a trip on its own: check_ship() covers it. The shuttle may also refuse to
		// stay, like the Odyssey's transfer shuttle, which goes straight home unless the ship is parked in deep space.
		var/datum/shuttle/host
		for(var/datum/shuttle/other in shuttles)
			if(other != S && other.has_area(get_area(D)))
				host = other
				break
		if(host)
			reasons += "[D.areaname] is aboard [host.name]"
			continue
		// move_to_dock() casts off a docked shuttle with no room to follow us there, so it wouldn't come along
		var/datum/shuttle/left_behind
		for(var/datum/shuttle/C in carried)
			if(!S.docked_shuttle_can_follow(C, carried[C], D))
				left_behind = C
				break
		if(left_behind)
			reasons += "[D.areaname]: [left_behind.name] couldn't come along"
			continue
		var/list/landing = landing_turfs(S, D)
		var/problem = landing_problem(S, landing)
		if(problem)
			reasons += "[D.areaname]: [problem]"
			continue
		var/list/pick_from = clear
		for(var/turf/T in landing)
			for(var/atom/movable/AM in T)
				if(is_recorded(AM))
					pick_from = crushing
					break
			if(pick_from == crushing)
				break
		var/datum/virtual_z/vz = D.get_virtual_z()
		if(vz?.level_type == VZ_PLANET)
			pick_from.Insert(1, D)
		else
			pick_from += D
	if(clear.len)
		return clear[1]
	if(crushing.len)
		return crushing[1]

// Shuttles move_to_dock() carries along with S, each associated with the port aboard S that it's docked to
/datum/unit_test/shuttle_round_trip/proc/carried_shuttles(datum/shuttle/S)
	. = list()
	for(var/obj/docking_port/destination/dock in S.docking_ports_aboard)
		var/datum/shuttle/C = S.carried_shuttle_at(dock)
		if(C && S.will_carry_along(C))
			.[C] = dock

// The turfs S lands on at D, along with the shuttles it carries, worked out as move_to_dock() and move_area_to() do.
// Null if any is off the map.
/datum/unit_test/shuttle_round_trip/proc/landing_turfs(datum/shuttle/S, obj/docking_port/destination/D)
	var/rotation = 0
	if(S.can_rotate && S.linked_port.dir != turn(D.dir, 180))
		rotation = dir2angle(turn(D.dir, 180)) - dir2angle(S.linked_port.dir)
		if(rotation < 0)
			rotation += 360
	var/list/result = list()
	if(!add_landing_turfs(result, S, get_turf(S.linked_port), D.get_docking_turf(), rotation))
		return null
	return result

/datum/unit_test/shuttle_round_trip/proc/add_landing_turfs(list/result, datum/shuttle/S, turf/old_pivot, turf/new_pivot, rotation)
	if(!old_pivot || !new_pivot)
		return FALSE
	var/c = round(cos(rotation), 1)
	var/s = round(sin(rotation), 1)
	for(var/turf/T in S.hull_turfs())
		var/dx = T.x - old_pivot.x
		var/dy = T.y - old_pivot.y
		var/turf/N = locate(new_pivot.x + c * dx + s * dy, new_pivot.y - s * dx + c * dy, new_pivot.z)
		if(!N)
			return FALSE
		result[N] = S
	var/list/carried = carried_shuttles(S)
	for(var/datum/shuttle/C in carried)
		var/list/carried_landing = S.carried_landing(C, carried[C], old_pivot, new_pivot, rotation)
		if(!carried_landing || !add_landing_turfs(result, C, get_turf(C.linked_port), carried_landing[1], carried_landing[2]))
			return FALSE
	return TRUE

// Why S can't land on these turfs (each associated with the shuttle landing on it), or null if it can
/datum/unit_test/shuttle_round_trip/proc/landing_problem(datum/shuttle/S, list/landing)
	if(!landing)
		return "off the map"
	var/list/shuttle_areas = list()
	for(var/datum/shuttle/other in shuttles)
		for(var/area/A in other.linked_areas)
			shuttle_areas[A] = other
	for(var/turf/T in landing)
		var/datum/shuttle/lander = landing[T]
		var/area/A = T.loc
		if(shuttle_areas[A])
			var/datum/shuttle/other = shuttle_areas[A]
			return "[other == lander ? "overlaps where it is now" : "[other.name] is there"] ([T.x],[T.y],[T.z])"
		if(!A.shuttle_can_crush && !lander.destroy_everything)
			return "it can't crush [A.type] ([T.x],[T.y],[T.z])"

// The turfs given and every turf next to them, except those of shuttles outside the group, which may come and go
/datum/unit_test/shuttle_round_trip/proc/with_margin(list/core, list/group)
	var/list/others = list()
	for(var/datum/shuttle/other in shuttles)
		if(other in group)
			continue
		for(var/area/A in other.linked_areas)
			others[A] = TRUE
	var/list/result = list()
	for(var/turf/T in core)
		for(var/turf/N in range(1, T))
			if(!others[N.loc])
				result[N] = TRUE
	return result

// Camera chunks only exist once an AI looks at them. Make every chunk over these turfs, so cameras are registered with them.
/datum/unit_test/shuttle_round_trip/proc/make_camera_chunks(list/turfs)
	for(var/turf/T in turfs)
		if(!cameranet.chunkGenerated(T.x, T.y, T.z))
			cameranet.getCameraChunk(T.x, T.y, T.z)

// Lighting overlays and landing zone markers come and go with the turfs and flights; they aren't anyone's state
/datum/unit_test/shuttle_round_trip/proc/is_recorded(atom/movable/AM)
	return !istype(AM, /atom/movable/lighting_overlay) && !istype(AM, /obj/effect/landing_zone)

// ignored: movables to leave out, like those crushed by design
/datum/unit_test/shuttle_round_trip/proc/take_snapshot(list/turfs, turf/origin, datum/round_trip_snapshot/previous, list/ignored)
	var/datum/round_trip_snapshot/snap = new
	snap.origin = origin

	// Records kept by turf, indexed once rather than searched for every turf
	var/list/daynight = list()
	for(var/datum/virtual_z/vz in map.getAllVLevels())
		for(var/turf/T in vz.daynight_turfs)
			if(turfs[T])
				daynight[T] = daynight[T] ? "[daynight[T]], vZ-[vz.id]" : "vZ-[vz.id]"
	var/list/camera_chunks = list()
	for(var/key in cameranet.chunks)
		var/datum/camerachunk/chunk = cameranet.chunks[key]
		for(var/obj/machinery/camera/C in chunk.cameras)
			if(!camera_chunks[C])
				camera_chunks[C] = list()
			camera_chunks[C] += key

	for(var/turf/T in turfs)
		snap.turfs[T] = record_turf(T, daynight[T])
		for(var/atom/movable/AM in T)
			if(is_recorded(AM) && !(ignored && ignored[AM]))
				snap.objects[AM] = record_object(AM, origin, camera_chunks)
	// Whatever was there before and isn't any more, to say where it went
	if(previous)
		for(var/atom/movable/AM in previous.objects)
			if(!snap.objects[AM])
				snap.objects[AM] = record_object(AM, origin, camera_chunks)
	return snap

/datum/unit_test/shuttle_round_trip/proc/record_turf(turf/T, daynight)
	var/list/R = list()
	R["type"] = "[T.type]"
	R["icon"] = "[T.icon]"
	if(!istype(T, /turf/space)) // Space picks a random icon_state whenever it's made
		R["icon_state"] = T.icon_state
	R["dir"] = T.dir
	R["color"] = T.color
	R["plane"] = T.plane
	R["layer"] = T.layer
	R["overlays"] = T.overlays.len
	R["underlays"] = T.underlays.len
	R["bullet_marks"] = T.bullet_marks
	R["paint"] = describe_paint(T.paint_overlay, T)
	var/list/decals = list()
	for(var/image/decal in T.turfdecals)
		decals += "[decal.icon_state] dir [decal.dir][decal.color ? " [decal.color]" : ""]"
	R["decals"] = decals.len ? jointext(sortList(decals), ", ") : "none"
	R["area"] = "[T.loc.type]"
	R["vlevel"] = T.v ? "vZ-[T.v.id]" : "none"
	R["shuttle_turf"] = T.turf_flags & SHUTTLE_TURF ? "yes" : "no"
	if(istype(T, /turf/simulated/floor))
		var/turf/simulated/floor/F = T
		R["floor_tile"] = F.floor_tile ? "[F.floor_tile.type]" : "none"
		R["intact"] = F.intact
		R["broken"] = F.broken
		R["burnt"] = F.burnt
		R["icon_regular_floor"] = F.icon_regular_floor
		R["plating_paint"] = describe_paint(F.plating_paint, T)
		if(istype(F, /turf/simulated/floor/plated_catwalk))
			R["catwalk_hatch"] = "[F.hatch_installed ? (F.hatch_open ? "open" : "closed") : "none"], suffix \"[F.catwalk_suffix]\""
	if(istype(T, /turf/simulated/wall))
		var/turf/simulated/wall/W = T
		R["engraving"] = W.engraving || "none"
		R["rotting"] = W.rotting
		if(istype(W, /turf/simulated/wall/r_wall))
			var/turf/simulated/wall/r_wall/RW = W
			R["d_state"] = RW.d_state

	// Records kept by turf
	R["daynight"] = daynight || "none"
	var/list/weather = list()
	var/list/weather_shown = list()
	for(var/datum/climate/C in climates)
		if(C.weather_turfs[T])
			weather += C.vlevel_label()
		if(C.weather_image && (C.weather_image in T.vis_contents))
			weather_shown += C.vlevel_label()
	R["weather"] = weather.len ? jointext(weather, ", ") : "none"
	R["weather_shown"] = weather_shown.len ? jointext(weather_shown, ", ") : "none"
	if(!T.lighting_overlay)
		R["lighting"] = "no overlay"
	else if(T.lighting_overlay.loc != T)
		R["lighting"] = "overlay on another turf"
	else
		R["lighting"] = "overlay"
	// Corners are made the first time a turf needs them and kept from then on, so only losing some counts (see compare())
	var/corners = 0
	for(var/datum/lighting_corner/corner in T.corners)
		corners++
	R["lighting_corners"] = corners
	return R

/datum/unit_test/shuttle_round_trip/proc/describe_paint(datum/paint_overlay/P, turf/T)
	if(!P)
		return "none"
	return "[P.main_color], [P.sub_overlays.len] layer\s[P.my_turf != T ? ", belongs to another turf" : ""]"

/datum/unit_test/shuttle_round_trip/proc/record_object(atom/movable/AM, turf/origin, list/camera_chunks)
	var/list/R = list()
	R["where"] = where(AM, origin)
	if(QDELETED(AM))
		return R
	R["anchored"] = AM.anchored
	R["dir"] = AM.dir
	R["pixel_x"] = AM.pixel_x
	R["pixel_y"] = AM.pixel_y
	R["layer"] = AM.layer
	R["plane"] = AM.plane
	R["icon_state"] = AM.icon_state
	R["invisibility"] = AM.invisibility
	R["density"] = AM.density
	if(istype(AM, /obj/machinery/portable_atmospherics))
		var/obj/machinery/portable_atmospherics/P = AM
		R["connected_port"] = P.connected_port ? where(P.connected_port, origin) : "none"
	if(istype(AM, /obj/machinery/atmospherics))
		var/nodes = 0
		for(var/i in 1 to 4)
			if(("node[i]" in AM.vars) && AM.vars["node[i]"])
				nodes++
		R["pipe_nodes"] = nodes
	if(istype(AM, /obj/structure/cable))
		var/obj/structure/cable/C = AM
		R["powernet"] = C.get_powernet() ? "yes" : "none" // Moved cables mark their powernet for a rebuild, which this does now
	if(istype(AM, /obj/machinery/camera))
		var/list/keys = camera_chunks[AM]
		R["camera_chunks"] = keys ? jointext(sortList(keys), "; ") : "none"
	return R

/datum/unit_test/shuttle_round_trip/proc/where(atom/movable/AM, turf/origin)
	if(QDELETED(AM))
		return "deleted"
	if(!AM.loc)
		return "nowhere"
	if(!isturf(AM.loc))
		return "inside [AM.loc.type]"
	return describe_turf(AM.loc, origin)

/datum/unit_test/shuttle_round_trip/proc/describe_turf(turf/T, turf/origin)
	var/offset = ""
	if(origin && T.z == origin.z)
		offset = "([T.x - origin.x >= 0 ? "+" : ""][T.x - origin.x],[T.y - origin.y >= 0 ? "+" : ""][T.y - origin.y]) "
	return "[offset][T.x],[T.y],[T.z]"

// Reports every difference between two snapshots of the same turfs
/datum/unit_test/shuttle_round_trip/proc/compare(datum/round_trip_snapshot/before, datum/round_trip_snapshot/after, context)
	for(var/turf/T in before.turfs)
		var/list/was = before.turfs[T]
		var/list/now = after.turfs[T]
		for(var/field in was)
			if(was[field] == now[field] || (field == "lighting_corners" && now[field] > was[field]))
				continue
			difference("turf.[field]", T, "[context]: turf [describe_turf(T, before.origin)] ([was["type"]], [was["area"]]): [field]: [was[field]] -> [now[field]]")
	for(var/atom/movable/AM in before.objects)
		var/list/was = before.objects[AM]
		var/list/now = after.objects[AM]
		if(was["where"] != now["where"])
			difference("object.where", AM, "[context]: [AM.type] at [was["where"]]: where: [was["where"]] -> [now["where"]]")
			continue
		for(var/field in was)
			if(was[field] != now[field])
				difference("object.[field]", AM, "[context]: [AM.type] at [was["where"]]: [field]: [was[field]] -> [now[field]]")
	for(var/atom/movable/AM in after.objects)
		if(!before.objects[AM])
			var/list/now = after.objects[AM]
			difference("object.where", AM, "[context]: [AM.type] at [now["where"]]: where: not there -> [now["where"]]")

/datum/unit_test/shuttle_round_trip/proc/difference(field, atom/thing, line)
	trip_counts[field] = (trip_counts[field] || 0) + 1
	var/count = trip_counts[field]
	var/expected = expected_failure(field, thing)
	if(expected)
		expected_seen[expected] = (expected_seen[expected] || 0) + 1
		if(count <= SHUTTLE_ROUND_TRIP_MAX_LINES)
			world.log << "[type]: expected ([expected_failures[expected]]): [line]"
		return
	if(count <= SHUTTLE_ROUND_TRIP_MAX_LINES)
		TEST_FAIL(line)
	else if(count == SHUTTLE_ROUND_TRIP_MAX_LINES + 1)
		TEST_FAIL("... more [field] differences on this trip aren't listed")

// The entry of expected_failures that covers this difference, if any
/datum/unit_test/shuttle_round_trip/proc/expected_failure(field, atom/thing)
	if(expected_failures[field])
		return field
	for(var/expected in expected_failures)
		var/list/parts = splittext(expected, " ")
		if(parts.len == 2 && parts[1] == field && istype(thing, text2path(parts[2])))
			return expected

// The ship (map.ship_shuttle, like the Odyssey), with a shuttle docked to a port aboard it that it carries along
// (like a vox raid at a breach), and another docked alongside it by Dynamic Docking. The ship releases that one when
// it moves (see code/datums/docking.dm), so it stays put, and must still be untouched when the ship comes back.
/datum/unit_test/shuttle_round_trip/proc/check_ship()
	var/datum/shuttle/ship = map.ship_shuttle
	if(!ship)
		world.log << "[type]: skipped the ship trip, [map.nameLong] has no ship shuttle"
		return
	if(!ship.parking_port)
		TEST_FAIL("[ship.name] has no parking port")
		return
	if(ship.current_port != ship.parking_port && !ship.move_to_dock(ship.parking_port, ignore_innacuracy = TRUE))
		TEST_FAIL("[ship.name] couldn't move to its parking port")
		return

	var/list/aboard = find_shuttle_aboard(ship)
	if(!aboard && !vox_shuttle.linked_port)
		// The skipjack only exists once a vox raid loads it. It docks at the ship's breaches, if the map has them.
		load_dungeon(/datum/map_element/dungeon/vox_shuttle, 0, TRUE)
		vox_shuttle.initialize()
		// So put_everything_back() takes it home too, however this ends
		start_ports[vox_shuttle] = vox_shuttle.current_port
		aboard = find_shuttle_aboard(ship)
	var/datum/shuttle/carried
	var/obj/docking_port/destination/carried_home
	if(!aboard)
		world.log << "[type]: no shuttle docks aboard [ship.name] and comes along, so it carries none"
	else
		carried = aboard[1]
		carried_home = carried.current_port
		var/obj/docking_port/destination/carry_port = aboard[2]
		if(!carried.move_to_dock(carry_port, ignore_innacuracy = TRUE) || ship.carried_shuttle_at(carry_port) != carried)
			TEST_FAIL("[carried.name] couldn't dock aboard [ship.name] at [carry_port.areaname]")
			// If it moved anyway, take it back off the ship, or the ship's trip would carry it along uncounted
			if(carried.current_port != carried_home && (!carried_home || QDELETED(carried_home) || !carried.move_to_dock(carried_home, ignore_innacuracy = TRUE)))
				TEST_FAIL("Couldn't put [carried.name] back where it started after it failed to dock aboard [ship.name], so the ship's trip may carry it along")
			carried = null

	var/datum/shuttle/alongside
	var/obj/docking_port/destination/alongside_home
	for(var/datum/shuttle/S in shuttles)
		if(S == ship || S == carried || S.dockability == SHUTTLE_DOCKING_PROHIBITED || !S.linked_port || !S.current_port || S.moving || !has_port_pair(S, ship))
			continue
		alongside_home = S.current_port
		if(!dock_alongside(S, ship))
			continue
		alongside = S
		break
	if(!alongside)
		world.log << "[type]: no shuttle could dock alongside [ship.name]"

	var/list/reasons = list()
	var/obj/docking_port/destination/B = find_destination(ship, reasons)
	if(!B)
		// None of the ship's destinations has room for what it carries: make one that does
		world.log << "[type]: none of [ship.name]'s destinations has room for it[carried ? " and [carried.name]" : ""] ([jointext(reasons, "; ")]), so it flies to a test vLevel"
		var/list/ship_size = ship.get_size()
		var/side = 2 * (max(ship_size[1], ship_size[2]) + TRANSITIONEDGE + 2)
		if(carried)
			var/list/carried_size = carried.get_size()
			side += 2 * max(carried_size[1], carried_size[2])
		side = min(ALLOCATION_FULL, side)
		var/datum/virtual_z/vz = create_parking_vlevel(ship, side, side, "round trip test")
		B = create_destination_port_facing(locate(vz.x_min + round(side / 2), vz.y_min + round(side / 2), vz.z()), ship.linked_port.dir, "round trip test")
		if(!B)
			TEST_FAIL("Couldn't make a destination for [ship.name] in a [side]x[side] test vLevel")
			return // put_everything_back() takes every shuttle home
		made_port = B
	var/label = "[ship.name] ([ship.type]), [ship.current_port.areaname] to [B.areaname] and back"
	if(carried)
		label += ", carrying [carried.name]"
	if(alongside)
		label += ", with [alongside.name] docked alongside"
	round_trip(ship, B, alongside ? list(alongside) : null, label)
	if(alongside && alongside.active_dock)
		TEST_FAIL("[label]: [alongside.name] is still docked to [ship.name], which left and came back")

	// Undock both, the carried shuttle first so the ship doesn't take it along later
	if(carried && carried_home && !QDELETED(carried_home) && carried.current_port != carried_home && !carried.move_to_dock(carried_home, ignore_innacuracy = TRUE))
		TEST_FAIL("Couldn't put [carried.name] back at [carried_home.areaname]")
	if(alongside && alongside_home && !QDELETED(alongside_home) && alongside.current_port != alongside_home && !alongside.move_to_dock(alongside_home, ignore_innacuracy = TRUE))
		TEST_FAIL("Couldn't put [alongside.name] back at [alongside_home.areaname]")

// The biggest shuttle that docks at a free destination port aboard the ship and comes along when it moves: list(shuttle, port)
/datum/unit_test/shuttle_round_trip/proc/find_shuttle_aboard(datum/shuttle/ship)
	var/datum/shuttle/found
	var/obj/docking_port/destination/found_port
	var/found_size = 0
	for(var/obj/docking_port/destination/D in ship.docking_ports_aboard)
		if(D.docked_with)
			continue
		for(var/datum/shuttle/S in shuttles)
			if(S == ship || !S.linked_port || S.moving || !(D in S.docking_ports) || !ship.will_carry_along(S))
				continue
			var/list/hull = S.hull_turfs()
			if(!found || hull.len > found_size)
				found = S
				found_port = D
				found_size = hull.len
	if(found)
		return list(found, found_port)

// TRUE if initiator has a pair of dynamic ports to dock at S with, whether or not it can turn
/datum/unit_test/shuttle_round_trip/proc/has_port_pair(datum/shuttle/initiator, datum/shuttle/S)
	for(var/obj/docking_port/shuttle/dynamic/pa in initiator.dynamic_ports)
		for(var/obj/docking_port/shuttle/dynamic/pb in S.dynamic_ports)
			if(pa.allows_shuttle(S) && pb.allows_shuttle(initiator) && !isnull(initiator.dock_rotation(pa, pb)))
				return TRUE
	return FALSE

// Docks S alongside the ship by Dynamic Docking. It has to be parked in open space first.
/datum/unit_test/shuttle_round_trip/proc/dock_alongside(datum/shuttle/S, datum/shuttle/ship)
	if(!S.is_in_dockable_vlevel())
		var/obj/docking_port/destination/parking = S.parking_port || generate_parking_area(S)
		if(!parking)
			return FALSE
		S.add_dock(parking)
		if(!S.move_to_dock(parking, ignore_innacuracy = TRUE))
			return FALSE
	var/code = S.request_docking(ship, null, instant = TRUE)
	if(code != SDR_OK_ACCEPTED || S.active_dock?.state != SDR_STATE_DOCKED)
		world.log << "[type]: [S.name] couldn't dock alongside [ship.name]: [S.dock_request_error_message(code)]"
		return FALSE
	return TRUE

// Every shuttle back at the port it started at, then the port made for the ship deleted. start() calls it however
// the checks ended: a runtime in one of them only stops that proc.
/datum/unit_test/shuttle_round_trip/proc/put_everything_back()
	// A second pass, in case a shuttle's home was taken by one that hadn't gone home yet. Failures are reported on it.
	for(var/pass in 1 to 2)
		for(var/datum/shuttle/S in start_ports)
			var/obj/docking_port/destination/home = start_ports[S]
			if(!home || QDELETED(home) || S.current_port == home)
				continue
			if(home.docked_with && home.docked_with != S.linked_port)
				if(pass == 2)
					TEST_FAIL("Couldn't put [S.name] back at [home.areaname], something else is docked there")
				continue
			if(!S.move_to_dock(home, ignore_innacuracy = TRUE) && pass == 2)
				TEST_FAIL("Couldn't put [S.name] back at [home.areaname]")
	// A shuttle still docked there couldn't be put back, which has failed the test already
	if(made_port && !QDELETED(made_port) && !made_port.docked_with)
		qdel(made_port)
	made_port = null

#undef SHUTTLE_ROUND_TRIP_MAX_LINES
