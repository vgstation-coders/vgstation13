// Objects that a map load wires up to each other.
//
// The map loader defers every loaded atom's initialize() to one batch once the whole map is down, runs
// LateInitialize() for the atoms that asked for it, then connects the loaded atmos machines with
// setup_loaded_atmos(). Within the batch, atoms initialize in the order they were created: tile by tile,
// top row first, and in each tile in the order the map lists them. The test map puts each object before
// the one it has to find, so an object that looks for its neighbours in its own initialize() finds nothing.
// Map: maps/unit_tests/map_load_wiring.dmm. Column and row numbers below count from its top left tile.

/area/vault/unit_test_map_load
	name = "map load unit test"

/area/vault/unit_test_map_load/rnd
	name = "map load unit test R&D"

// One APC per area: each APC tile is its own area, with no APC of its own yet.
/area/vault/unit_test_map_load/apc_cable_first
	name = "map load unit test APC, cable first"

/area/vault/unit_test_map_load/apc_first
	name = "map load unit test APC first"

/datum/map_element/unit_test_map_load_wiring
	name = "map load wiring unit test"
	file_path = "maps/unit_tests/map_load_wiring.dmm"

/datum/unit_test/map_load_wiring
	uses_test_area = FALSE // It loads its map in a vLevel of its own, and cleans that up in Destroy()
	var/datum/map_element/unit_test_map_load_wiring/element
	var/list/spawned

/datum/unit_test/map_load_wiring/start()
	// A vLevel of its own, as dungeons and away missions get
	element = new
	element.assign_dimensions()
	var/datum/virtual_z/vz = map.addMapElementVLevel(element, buffer_size = 1)
	spawned = element.load(vz.x_min, vz.y_min, vz.parent_z.z)
	if(!length(spawned))
		fail("Expected [element.file_path] to load, nothing was loaded")
		return

	check_rnd_console()
	check_vehicle_keys()
	check_ladders()
	check_airlocks()
	check_reagent_container()
	check_apc(1, 4, "APC listed after the cable node on its tile")
	check_apc(3, 4, "APC listed before the cable node on its tile")
	check_pressure_tank()
	check_pipe_networks()

/datum/unit_test/map_load_wiring/Destroy()
	if(element)
		map_elements -= element
		if(element.location)
			var/turf/bottom_left = element.location
			var/turf/top_right = locate(bottom_left.x + element.width - 1, bottom_left.y + element.height - 1, bottom_left.z)
			// Twice: a deleted pressure tank leaves metal sheets behind
			for(var/pass in 1 to 2)
				for(var/turf/T in block(bottom_left, top_right))
					for(var/obj/O in T)
						qdel(O)
					for(var/mob/living/L in T)
						qdel(L)
	spawned = null
	..()

// The turf at a tile of the test map, counted from its top left tile
/datum/unit_test/map_load_wiring/proc/tile(column, row)
	var/turf/bottom_left = element.location
	return locate(bottom_left.x + column - 1, bottom_left.y + element.height - row, bottom_left.z)

/datum/unit_test/map_load_wiring/proc/find(type, column, row)
	var/atom/found = locate(type) in tile(column, row)
	if(!found)
		fail("Expected a [type] on map tile ([column], [row]), found none")
	return found

/datum/unit_test/map_load_wiring/proc/describe(datum/D)
	if(!D)
		return "null"
	return "[D.type] \ref[D][D.gcDestroyed ? " (deleted)" : ""]"

// The console comes first, so its own initialize() runs before the protolathe and the analyzer are in
// rnd_machines. It syncs with them in LateInitialize().
/datum/unit_test/map_load_wiring/proc/check_rnd_console()
	var/obj/machinery/computer/rdconsole/console = find(/obj/machinery/computer/rdconsole, 1, 1)
	var/obj/machinery/r_n_d/destructive_analyzer/analyzer = find(/obj/machinery/r_n_d/destructive_analyzer, 1, 1)
	var/obj/machinery/r_n_d/fabricator/protolathe/lathe = find(/obj/machinery/r_n_d/fabricator/protolathe, 2, 1)
	if(!console || !analyzer || !lathe)
		return
	if(!console.linked_machines.len)
		fail("R&D console: expected it to link the protolathe and destructive analyzer in its area, found linked_machines empty")
		return
	if(!(analyzer in console.linked_machines))
		fail("R&D console: expected the destructive analyzer on its tile in linked_machines, found [console.linked_machines.len] other machines")
	if(!(lathe in console.linked_machines))
		fail("R&D console: expected the protolathe on the next tile in linked_machines, found [console.linked_machines.len] other machines")

// A key with a VIN pairs with the vehicle of the same VIN, whichever of the two comes first
/datum/unit_test/map_load_wiring/proc/check_vehicle_keys()
	check_key_pair(1, 2, 2, 2, "key listed before its vehicle")
	check_key_pair(5, 2, 4, 2, "vehicle listed before its key")

/datum/unit_test/map_load_wiring/proc/check_key_pair(key_column, key_row, vehicle_column, vehicle_row, label)
	var/obj/item/key/key = find(/obj/item/key, key_column, key_row)
	var/obj/structure/bed/chair/vehicle/vehicle = find(/obj/structure/bed/chair/vehicle, vehicle_column, vehicle_row)
	if(!key || !vehicle)
		return
	if(vehicle.mykey != key)
		fail("[label]: expected the vehicle's mykey to be [describe(key)], found [describe(vehicle.mykey)]")
	if(key.paired_to != vehicle)
		fail("[label]: expected the key's paired_to to be [describe(vehicle)], found [describe(key.paired_to)]")

// The lower ladder initializes first and finds nothing; the upper one links both and must update both icons
/datum/unit_test/map_load_wiring/proc/check_ladders()
	var/obj/structure/ladder/lower = find(/obj/structure/ladder, 1, 3)
	var/obj/structure/ladder/upper = find(/obj/structure/ladder, 2, 3)
	if(!lower || !upper)
		return
	if(lower.up != upper)
		fail("Ladders: expected the height 0 ladder's up to be the height 1 ladder, found [describe(lower.up)]")
	if(upper.down != lower)
		fail("Ladders: expected the height 1 ladder's down to be the height 0 ladder, found [describe(upper.down)]")
	if(lower.icon_state == "ladder00")
		fail("Ladders: expected the height 0 ladder to show its link up, found icon_state \"[lower.icon_state]\"")
	if(upper.icon_state == "ladder00")
		fail("Ladders: expected the height 1 ladder to show its link down, found icon_state \"[upper.icon_state]\"")

/datum/unit_test/map_load_wiring/proc/check_airlocks()
	var/obj/machinery/door/airlock/first = find(/obj/machinery/door/airlock, 4, 3)
	var/obj/machinery/door/airlock/second = find(/obj/machinery/door/airlock, 5, 3)
	if(!first || !second)
		return
	if(first.closeOther != second)
		fail("Airlocks sharing a closeOtherId: expected the first one's closeOther to be the second, found [describe(first.closeOther)]")
	if(second.closeOther != first)
		fail("Airlocks sharing a closeOtherId: expected the second one's closeOther to be the first, found [describe(second.closeOther)]")

// The map sets volume = 100 on a container whose type has 60
/datum/unit_test/map_load_wiring/proc/check_reagent_container()
	var/obj/item/weapon/reagent_containers/container = find(/obj/item/weapon/reagent_containers, 7, 3)
	if(!container)
		return
	if(container.volume != 100)
		fail("Reagent container with a mapped volume of 100: expected volume 100, found [container.volume]")
	if(!container.reagents)
		fail("Reagent container with a mapped volume of 100: expected a reagent holder, found none")
	else if(container.reagents.maximum_volume != 100)
		fail("Reagent container with a mapped volume of 100: expected reagents.maximum_volume 100, found [container.reagents.maximum_volume]")

// An APC on a tile with a cable node: its terminal must end up on the cable's powernet whichever initializes first
/datum/unit_test/map_load_wiring/proc/check_apc(column, row, label)
	var/obj/machinery/power/apc/apc = find(/obj/machinery/power/apc, column, row)
	var/obj/structure/cable/cable = find(/obj/structure/cable, column, row)
	if(!apc || !cable)
		return
	if(!apc.terminal)
		fail("[label]: expected the APC to have a terminal, found none")
		return
	if(!cable.powernet)
		fail("[label]: expected the cable node to have a powernet, found none")
		return
	if(apc.terminal.powernet != cable.powernet)
		fail("[label]: expected the APC terminal on the cable's powernet [describe(cable.powernet)], found [describe(apc.terminal.powernet)]")

// A pressure tank with a pipe facing it. Tanks don't process, but they still have to be connected.
/datum/unit_test/map_load_wiring/proc/check_pressure_tank()
	var/obj/machinery/atmospherics/unary/tank/tank = find(/obj/machinery/atmospherics/unary/tank, 5, 4)
	var/obj/machinery/atmospherics/pipe/simple/pipe = find(/obj/machinery/atmospherics/pipe/simple, 5, 5)
	if(!tank || !pipe)
		return
	if(tank.node1 != pipe)
		fail("Pressure tank: expected node1 to be the pipe south of it, found [describe(tank.node1)]")
	if(!tank.network)
		fail("Pressure tank: expected a pipe network, found none")
	if(tank in atmos_machines)
		fail("Pressure tank: expected it out of atmos_machines, found it listed")

// A straight pipe with nothing to connect to deletes itself in atmos_init(). No pipe network may be built around it.
/datum/unit_test/map_load_wiring/proc/check_pipe_networks()
	var/obj/machinery/atmospherics/pipe/simple/connected = locate() in tile(5, 5)
	var/obj/machinery/atmospherics/pipe/simple/isolated
	for(var/obj/machinery/atmospherics/pipe/simple/P in spawned)
		if(P != connected)
			isolated = P
	if(!isolated)
		fail("Expected the map's isolated pipe among the loaded atoms, found none")
	else if(!isolated.gcDestroyed)
		fail("Isolated pipe: expected it to delete itself for lack of nodes, found it still at [isolated.x], [isolated.y], [isolated.z], so the check below proves nothing")

	for(var/datum/pipe_network/network in pipe_networks)
		for(var/datum/member in network.normal_members)
			if(member.gcDestroyed)
				fail("Pipe network [describe(network)]: expected no deleted machines in normal_members, found [describe(member)]")
		for(var/datum/pipeline/line in network.line_members)
			for(var/datum/member in line.members)
				if(member.gcDestroyed)
					fail("Pipe network [describe(network)]: expected no deleted pipes in its pipelines, found [describe(member)] in [describe(line)]")
