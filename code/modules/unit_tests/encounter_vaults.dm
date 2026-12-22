// Scanner encounters are standalone vlevels with no /area/random_vault, so vaults that need one
// (like the keycard vault, which scatters its keycards into it) must never be picked for them.
/datum/unit_test/encounter_vaults/start()
	// Checked on the types, so it holds whichever map the vaults are filtered for
	for(var/path in typesof(/datum/map_element/vault/keycards))
		var/datum/map_element/vault/keycards/K = path
		if(initial(K.encounter_eligible))
			TEST_FAIL("[path] is encounter_eligible, but its keycards can't spawn outside /area/random_vault")

	// A vault that may only spawn once must leave the pool once it exists
	var/list/pool = SSmapping.get_encounter_vaults()
	var/datum/map_element/vault/sample
	for(var/datum/map_element/vault/V in pool)
		if(V.only_spawn_once)
			sample = V
			break
	if(!sample)
		return // This map has no such vault in the pool, nothing more to check
	existing_vaults += sample
	pool = SSmapping.get_encounter_vaults()
	existing_vaults -= sample
	for(var/datum/map_element/vault/V in pool)
		if(V.type == sample.type)
			TEST_FAIL("[sample.type] already exists, but is still in the scanner encounter vault pool")
			break

// Every shuttle gets a landing zone of its own in an encounter, clear of the vaults, the other shuttles and the edges.
/datum/unit_test/encounter_landing_zones
	uses_test_area = FALSE

/datum/unit_test/encounter_landing_zones/start()
	var/list/ships = list()
	for(var/datum/shuttle/S in shuttles)
		var/list/size = S.linked_port && S.linked_area && S.get_size()
		if(size && max(size[1], size[2]) <= 30)
			ships += S
		if(ships.len == 3)
			break
	TEST_ASSERT(ships.len >= 2, "Found only [ships.len] shuttle\s small enough to share an encounter")

	var/datum/virtual_z/vz = map.addVLevel(145, 145, TRUE)
	for(var/i in 1 to 10)
		var/datum/encounter/enc = new
		enc.v = vz
		enc.placed_bounds = list(list(vz.x_min + 60, vz.y_min + 60, vz.x_min + 80, vz.y_min + 80))
		var/list/taken = enc.placed_bounds.Copy()
		for(var/datum/shuttle/S in ships)
			var/obj/docking_port/destination/dock = enc.get_shuttle_docking_port(S)
			if(!dock)
				TEST_FAIL("[S.name] found no landing zone")
				continue
			if(enc.get_shuttle_docking_port(S) != dock)
				TEST_FAIL("[S.name] was given a second landing zone")
			var/list/size = S.get_size()
			var/list/offsets = S.get_docking_port_offset()
			var/turf/port_turf = get_step(dock, dock.dir)
			var/x1 = port_turf.x - offsets[1]
			var/y1 = port_turf.y - offsets[2]
			var/list/bounds = list(x1, y1, x1 + size[1] - 1, y1 + size[2] - 1)
			if(bounds[1] <= vz.x_min + TRANSITIONEDGE || bounds[2] <= vz.y_min + TRANSITIONEDGE || bounds[3] >= vz.x_max - TRANSITIONEDGE || bounds[4] >= vz.y_max - TRANSITIONEDGE)
				TEST_FAIL("[S.name] would land in the transition edge, at [json_encode(bounds)]")
			for(var/list/other in taken)
				if(bounds[1] <= other[3] && bounds[3] >= other[1] && bounds[2] <= other[4] && bounds[4] >= other[2])
					TEST_FAIL("[S.name] would land at [json_encode(bounds)], on top of [json_encode(other)]")
			taken += list(bounds)
			S.remove_dock(dock)
			qdel(dock)

		// A deleted shuttle leaves no port behind, and its zone stays taken only if it was in it
		var/datum/shuttle/gone = ships[1]
		for(var/docked in list(FALSE, TRUE))
			var/obj/docking_port/destination/dock = enc.get_shuttle_docking_port(gone)
			var/zones = enc.placed_bounds.len
			var/old_port = gone.current_port
			if(docked)
				gone.current_port = dock
			enc.forget_shuttle(gone)
			gone.current_port = old_port
			if((gone in enc.shuttle_docking_ports) || (gone in enc.shuttle_reservations) || dock?.loc)
				TEST_FAIL("[gone.name] was deleted, but the encounter still has its port or landing zone")
			if(enc.placed_bounds.len != zones + docked)
				TEST_FAIL("[gone.name] was deleted [docked ? "in" : "away from"] its landing zone, which is [docked ? "free" : "still taken"]")

// A rotated map element fills the vLevel made for it exactly, whichever way it's turned.
/datum/unit_test/map_element_rotation
	uses_test_area = FALSE

/datum/unit_test/map_element_rotation/start()
	for(var/rotation in list(0, 90, 180, 270))
		var/datum/map_element/ME = new
		ME.file_path = "maps/randomvaults/mining/crashed_pod.dmm" // Not square, and spawns something on every corner
		ME.can_rotate = TRUE
		ME.assign_dimensions()
		TEST_ASSERT(ME.width != ME.height, "The test map must not be square")
		var/datum/virtual_z/vz = map.addMapElementVLevel(ME, rotation, buffer_size = 0)
		var/list/objects = ME.load(vz.x_min - 1, vz.y_min - 1, vz.z(), rotation)
		TEST_ASSERT(length(objects), "The test map didn't load rotated by [rotation]")

		var/x1 = INFINITY
		var/y1 = INFINITY
		var/x2 = 0
		var/y2 = 0
		for(var/turf/T in objects)
			x1 = min(x1, T.x)
			y1 = min(y1, T.y)
			x2 = max(x2, T.x)
			y2 = max(y2, T.y)
		if(x1 != vz.x_min || y1 != vz.y_min || x2 != vz.x_max || y2 != vz.y_max)
			TEST_FAIL("Rotated by [rotation], it covers [x1],[y1] to [x2],[y2] instead of its vLevel's [vz.x_min],[vz.y_min] to [vz.x_max],[vz.y_max]")
