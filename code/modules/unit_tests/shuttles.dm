// Shuttles loaded from their own DMM by /datum/map_element/shuttle. See code/modules/randomMaps/shuttle_loader.dm.

// Fixture: the vox skipjack, so the loader gets a real shuttle to load even on maps that list no shuttle elements.
// Maps that already have the skipjack mapped in skip it.
/datum/map_element/shuttle/unit_test_vox
	name = "unit test vox skipjack"
	file_path = "maps/misc/voxshuttle.dmm"
	shuttle_datum_path = /datum/shuttle/vox

/datum/unit_test/shuttles/start()

// Every shuttle element: the ones in map.load_shuttles must have loaded at init, and every other one must load mid-round.
// Each must end up docked in a parking vLevel of its own, survive a round trip through transit, and refuse to load twice.
/datum/unit_test/shuttles/load_all/start()
	var/list/checked_types = list()

	for(var/entry in map.load_shuttles)
		var/datum/map_element/shuttle/loaded
		for(var/datum/map_element/shuttle/ME in loaded_shuttle_elements)
			if(ME == entry || ME.type == entry)
				loaded = ME
				break
		if(!loaded)
			fail("[entry] is in map.load_shuttles but didn't load")
			continue
		checked_types |= loaded.type
		check_loaded_shuttle(loaded)

	for(var/element_type in subtypesof(/datum/map_element/shuttle))
		if(element_type in checked_types)
			continue
		var/datum/map_element/shuttle/element_path = element_type
		if(!initial(element_path.file_path))
			continue // Abstract parent
		var/shuttle_path = initial(element_path.shuttle_datum_path)
		if(!shuttle_path)
			fail("[element_type] has a file_path but no shuttle_datum_path")
			continue
		var/datum/shuttle/S = find_shuttle_datum(shuttle_path)
		if(!S)
			fail("[element_type]: no /datum/shuttle of type [shuttle_path] exists")
			continue
		if(shuttle_on_map(S))
			// A shuttle type can only exist once. This map already has it, or another element loaded it.
			world.log << "[type]: skipped [element_type], [S.name] is already on this map"
			continue

		var/datum/map_element/shuttle/ME = new element_type
		var/datum/shuttle/loaded_shuttle = load_shuttle(ME)
		if(loaded_shuttle != S)
			fail("[element_type]: load_shuttle() returned [loaded_shuttle ? loaded_shuttle.type : "null"] instead of [shuttle_path]")
			continue
		checked_types |= element_type
		check_loaded_shuttle(ME)

/datum/unit_test/shuttles/load_all/proc/shuttle_on_map(datum/shuttle/S)
	S.resolve_linked_areas()
	for(var/area/A in S.linked_areas)
		if(A.contents.len)
			return TRUE
	return FALSE

/datum/unit_test/shuttles/load_all/proc/count_turfs(datum/shuttle/S)
	var/count = 0
	for(var/turf/T in S.shuttle_contents())
		count++
	return count

/datum/unit_test/shuttles/load_all/proc/check_loaded_shuttle(datum/map_element/shuttle/ME)
	var/label = "[ME.type]"
	var/datum/shuttle/S = ME.shuttle
	if(!S)
		fail("[label]: has no shuttle datum")
		return
	if(S != find_shuttle_datum(ME.shuttle_datum_path))
		fail("[label]: loaded [S.type], not [ME.shuttle_datum_path]")
	if(!(S in shuttles))
		fail("[label]: [S.name] isn't in the shuttles list")

	// A parking vLevel of its own
	var/datum/virtual_z/vz = ME.parking_vz
	if(!vz)
		fail("[label]: has no parking vLevel")
		return
	if(map.getVLevel(vz.id) != vz)
		fail("[label]: parking vLevel id [vz.id] resolves to a different vLevel")
	if(vz.linked_shuttle != S)
		fail("[label]: parking vLevel isn't linked to [S.name]")
	for(var/datum/virtual_z/other in map.getAllVLevels())
		if(other == vz)
			continue
		if(other.id == vz.id)
			fail("[label]: parking vLevel shares id [vz.id] with [other.name]")
		if(other.parent_z == vz.parent_z && vz.x_min <= other.x_max && other.x_min <= vz.x_max && vz.y_min <= other.y_max && other.y_min <= vz.y_max)
			fail("[label]: parking vLevel overlaps [other.name]")

	// Docked at its start port if it has one, otherwise at a parking port it can fly back to
	if(!S.linked_port)
		fail("[label]: [S.name] has no docking port")
		return
	if(!ME.parking_port)
		fail("[label]: [S.name] has no parking port")
		return
	if(ME.start_port_type)
		if(!ME.start_port || S.current_port != ME.start_port)
			fail("[label]: [S.name] isn't docked at its start port ([ME.start_port_type])")
			return
		if(!(ME.start_port in S.docking_ports))
			fail("[label]: the start port isn't one of [S.name]'s destinations")
		if(!S.move_to_dock(ME.parking_port, ignore_innacuracy = TRUE) || S.current_port != ME.parking_port)
			fail("[label]: [S.name] couldn't move from its start port to its parking port")
			return
	else if(S.current_port != ME.parking_port)
		fail("[label]: [S.name] isn't docked at its parking port")
		return
	if(!(ME.parking_port in S.docking_ports))
		fail("[label]: the parking port isn't one of [S.name]'s destinations")
	if(ME.parking_port.get_virtual_z() != vz)
		fail("[label]: the parking port isn't in the parking vLevel")

	// Parked there, the whole hull is inside it, far enough from the edges that crew stepping outside don't drift away
	var/turf_count = 0
	var/min_edge = world.maxx
	for(var/turf/T in S.shuttle_contents())
		turf_count++
		if(T.z != vz.z())
			min_edge = -1
			continue
		min_edge = min(min_edge, T.x - vz.x_min, vz.x_max - T.x, T.y - vz.y_min, vz.y_max - T.y)
	if(!turf_count)
		fail("[label]: [S.name] has no turfs")
		return
	if(min_edge < 0)
		fail("[label]: [S.name] has turfs outside its parking vLevel")
	else if(min_edge <= TRANSITIONEDGE)
		fail("[label]: [S.name] is [min_edge] tiles from its parking vLevel's edge, within TRANSITIONEDGE ([TRANSITIONEDGE])")

	// A round trip through transit keeps the whole ship
	if(S.use_transit != NO_TRANSIT)
		if(!S.transit_port)
			fail("[label]: [S.name] has no transit port")
		else if(S.transit_port.get_virtual_z() == vz)
			fail("[label]: [S.name]'s transit port is in its parking vLevel")
		else if(!S.move_to_dock(S.transit_port, ignore_innacuracy = TRUE) || S.current_port != S.transit_port)
			fail("[label]: [S.name] couldn't move into transit")
		else if(!S.move_to_dock(ME.parking_port, ignore_innacuracy = TRUE) || S.current_port != ME.parking_port)
			fail("[label]: [S.name] couldn't move from transit back to its parking port")
		else
			var/turf_count_after = count_turfs(S)
			if(turf_count_after != turf_count)
				fail("[label]: [S.name] had [turf_count] turfs before the round trip and [turf_count_after] after")

	// A second copy is refused without allocating a vLevel
	var/vlevel_count = map.vLevels.len
	if(load_shuttle(ME.type))
		fail("[label]: loaded a second [S.name]")
	if(map.vLevels.len != vlevel_count)
		fail("[label]: a refused load left a vLevel behind")

	// Back where it started, for the tests that run after this one
	if(ME.start_port && (!S.move_to_dock(ME.start_port, ignore_innacuracy = TRUE) || S.current_port != ME.start_port))
		fail("[label]: [S.name] couldn't move back to its start port")

// A supply shuttle with an order_area, like the Odyssey's Cargo Freighter and its warehouse. The warehouse must be sealed
// off from every other vLevel, approved orders must be delivered there, and crew must be able to ride along unharmed.
/datum/unit_test/shuttles/supply_warehouse/start()
	var/datum/shuttle/supply/S = cargo_shuttle
	if(!S?.order_area)
		return // This map's supply shuttle delivers to its own hold

	var/area/order_area = S.order_area
	var/turf/order_turf = locate() in order_area
	if(!order_turf)
		fail("[order_area.type] has no turfs")
		return
	var/datum/virtual_z/vz = order_turf.get_virtual_z()
	if(!vz)
		fail("[order_area.type] isn't in a vLevel")
		return
	if(!S.dock_centcom || S.dock_centcom.get_virtual_z() != vz)
		fail("[S.name]'s Central Command dock isn't in the same vLevel as its order area")

	// Nothing else gets there: no edge transit, no space transit or random teleports, no dynamic docking, no teleporting
	if(!vz.movementJammed)
		fail("[vz.name] isn't movement jammed")
	for(var/channel in accessable_v_levels)
		var/list/channel_levels = accessable_v_levels[channel]
		if(channel_levels && ("[vz.id]" in channel_levels))
			fail("[vz.name] can be reached by edge transit on the [channel] channel")
	if(vz.level_type == VZ_SPACE || vz.level_type == VZ_PARKING)
		fail("[vz.name] is open space, where shuttles can dock and drifting crew can land")
	if(!(vz in map.systemVLevels))
		fail("[vz.name] isn't a hidden system vLevel")
	for(var/turf/T in block_borders(locate(vz.x_min, vz.y_min, vz.z()), locate(vz.x_max, vz.y_max, vz.z())))
		if(!T.density)
			fail("[vz.name] has an open edge at [T.x],[T.y]")
			break
	var/list/area/checked_areas = list()
	for(var/turf/T in vz.get_turfs())
		var/area/A = get_area(T)
		if(!A || (A in checked_areas) || istype(A, /area/shuttle))
			continue
		checked_areas += A
		if(!(A.flags & NO_TELEPORT) || !(A.flags & NO_PORTALS) || A.jammed != SUPER_JAMMED)
			fail("[A.type] in [vz.name] allows teleports or portals")

	// The shuttle flies there and back
	var/obj/docking_port/destination/start_port = S.current_port
	if(!S.go_to_centcom() || S.current_port != S.dock_centcom)
		fail("[S.name] couldn't fly to [S.dock_centcom ? S.dock_centcom.areaname : "its Central Command dock"]")
	else if(start_port && (!S.move_to_dock(start_port, ignore_innacuracy = TRUE) || S.current_port != start_port))
		fail("[S.name] couldn't fly back from its Central Command dock")

	// Approving an order delivers it to the order area at once
	var/datum/supply_packs/pack
	for(var/pack_name in SSsupply_shuttle.supply_packs)
		var/datum/supply_packs/P = SSsupply_shuttle.supply_packs[pack_name]
		if(!P.contraband && !P.hidden)
			pack = P
			break
	var/datum/money_account/cargo_acct = department_accounts["Cargo"]
	if(!pack || !cargo_acct)
		fail("no supply pack or Cargo account to test orders with")
	else
		var/list/before = list()
		for(var/atom/movable/AM in order_area)
			before += AM
		var/datum/supply_order/O = new
		O.ordernum = ++SSsupply_shuttle.ordernum
		O.object = pack
		O.orderedby = "unit test"
		SSsupply_shuttle.requestlist += O
		var/old_requisition = SSsupply_shuttle.requisition
		SSsupply_shuttle.requisition = 1
		cargo_acct.money += pack.cost
		SSsupply_shuttle.confirm_order(O, null, SSsupply_shuttle.requestlist.len)
		SSsupply_shuttle.requisition = old_requisition
		var/list/delivered = list()
		for(var/atom/movable/AM in order_area)
			if(!(AM in before))
				delivered += AM
		if(O in SSsupply_shuttle.shoppinglist)
			fail("an approved order wasn't delivered")
			SSsupply_shuttle.shoppinglist -= O
		else if(!delivered.len)
			fail("an approved order didn't appear in [order_area.type]")
		for(var/atom/movable/AM in delivered)
			qdel(AM)

	// Crew can ride along, and selling the hold leaves them, and anything they're in, alone
	var/turf/hold_turf
	for(var/turf/T in S.trade_contents())
		if(!T.density && !(locate(/obj/structure) in T) && !(locate(/obj/machinery) in T))
			hold_turf = T
			break
	if(!hold_turf)
		fail("[S.name] has no free turf in its hold")
		return
	var/mob/living/carbon/human/rider = new(hold_turf)
	rider.mind = new /datum/mind("unit test rider")
	var/obj/structure/closet/crate/crate = new(hold_turf)
	var/mob/living/carbon/human/stowaway = new(crate)
	stowaway.mind = new /datum/mind("unit test stowaway")

	var/old_moving = SSsupply_shuttle.moving
	SSsupply_shuttle.moving = 0
	if(!SSsupply_shuttle.can_move() && !SSsupply_shuttle.cant_move_reason)
		fail("[S.name] won't move with crew aboard")
	S.carries_passengers = FALSE
	if(SSsupply_shuttle.can_move())
		fail("a supply shuttle without carries_passengers moves with crew aboard")
	S.carries_passengers = TRUE
	SSsupply_shuttle.moving = old_moving

	SSsupply_shuttle.sell()
	if(QDELETED(rider) || rider.loc != hold_turf)
		fail("selling the hold took a rider")
	if(QDELETED(crate) || QDELETED(stowaway) || stowaway.loc != crate)
		fail("selling the hold took a crate with someone inside")
	qdel(stowaway)
	qdel(crate)
	qdel(rider)
