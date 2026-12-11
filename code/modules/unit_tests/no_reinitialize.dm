// initialize() is the whole constructor now and runs exactly once, from new or from a map load's batch.
// These callers used to call initialize() again to redo part of the setup, which re-ran all of it:
// new wires and cells, emptied storage, and a second registration in the global machine lists.

/datum/unit_test/no_reinitialize/start()

/datum/unit_test/no_reinitialize/New()
	..()
	// Open space on test_tiny, away from the station and from the map edge, where space transitions carry things off to another z-level once a round is on.
	// The base Destroy() deletes what is left in this block.
	run_loc_bottom_left = locate(150, 150, 1)
	run_loc_top_right = locate(154, 154, 1)

/datum/unit_test/no_reinitialize/proc/spot(dx, dy)
	return locate(run_loc_bottom_left.x + dx, run_loc_bottom_left.y + dy, run_loc_bottom_left.z)

/datum/unit_test/no_reinitialize/proc/describe(datum/D)
	if(!D)
		return "null"
	return "[D.type] \ref[D]"

/datum/unit_test/no_reinitialize/proc/count_in(list/L, thing)
	. = 0
	for(var/entry in L)
		if(entry == thing)
			.++

// The guard for every machine below: initialized once, and registered once
/datum/unit_test/no_reinitialize/proc/check_initialized_once(obj/machinery/M, context)
	if(!M.initialized)
		fail("[context]: expected [M.type] initialized, found initialized = [M.initialized]")
	var/count = count_in(all_machines, M)
	if(count != 1)
		fail("[context]: expected [M.type] once in all_machines, found it [count] times")

// A human holding a multitool, for the multitool menu's Topic() handling, which works on usr
/datum/unit_test/no_reinitialize/proc/new_multitool_user()
	var/mob/living/carbon/human/user = new(spot(0, 0))
	var/obj/item/device/multitool/tool = new(spot(0, 0))
	user.put_in_hands(tool)
	return user

// load() used to call initialize() to set up what the mulebot may load
/datum/unit_test/no_reinitialize/mulebot_load/start()
	var/obj/machinery/bot/mulebot/mule = new(spot(1, 1))
	var/datum/wires/old_wires = mule.wires
	var/obj/item/weapon/cell/old_cell = mule.cell
	var/obj/structure/closet/crate/crate = new(spot(2, 1))
	mule.load(crate)

	if(mule.wires != old_wires)
		fail("Mulebot after load(): expected the same wires [describe(old_wires)], found [describe(mule.wires)]")
	if(mule.cell != old_cell)
		fail("Mulebot after load(): expected the same cell [describe(old_cell)], found [describe(mule.cell)]")
	var/cells = 0
	for(var/obj/item/weapon/cell/C in mule)
		cells++
	if(cells != 1)
		fail("Mulebot after load(): expected exactly one cell inside it, found [cells]")
	check_initialized_once(mule, "Mulebot after load()")
	qdel(crate)
	qdel(mule)

// A frequency set from the multitool menu re-registers the machine (MT_REINIT), through multitool_reinit()
/datum/unit_test/no_reinitialize/multitool_reinit/start()
	var/mob/living/carbon/human/user = new_multitool_user()
	usr = user // handle_multitool_topic() and the menus read usr, as they do in a real Topic() call

	var/obj/machinery/mineral/processing_unit/unit = new(spot(1, 1))
	unit.ore.addAmount(MAT_IRON, 5000)
	var/list/old_parts = unit.component_parts
	unit.handle_multitool_topic("set_freq=1367", list("set_freq" = "1367"), user)
	if(unit.frequency != 1367)
		fail("Processing unit: expected the multitool menu to set frequency 1367, found [unit.frequency], so the checks below prove nothing")
	if(unit.ore.getAmount(MAT_IRON) != 5000)
		fail("Processing unit after a multitool frequency change: expected 5000 iron still in it, found [unit.ore.getAmount(MAT_IRON)]")
	if(unit.component_parts != old_parts)
		fail("Processing unit after a multitool frequency change: expected the same component_parts list, found a new one")
	check_initialized_once(unit, "Processing unit after a multitool frequency change")

	var/obj/machinery/conveyor/belt = new(spot(3, 1))
	belt.handle_multitool_topic("set_freq=1367", list("set_freq" = "1367"), user)
	if(belt.frequency != 1367)
		fail("Conveyor: expected the multitool menu to set frequency 1367, found [belt.frequency], so the checks below prove nothing")
	var/count = count_in(fast_machines, belt)
	if(count != 1)
		fail("Conveyor after a multitool frequency change: expected it once in fast_machines, found it [count] times")
	check_initialized_once(belt, "Conveyor after a multitool frequency change")

	usr = null
	qdel(unit)
	qdel(belt)
	qdel(user)

// A loaded away mission resets every gateway, as /datum/map_element/away_mission/initialize() does once it is down
/datum/unit_test/no_reinitialize/gateway_reset/start()
	var/obj/machinery/gateway/gateway = new(spot(1, 1))
	var/obj/machinery/gateway/center/center = new(spot(4, 1)) // Not north of the gateway, which is where its Destroy() looks for one

	var/list/old_destinations = awaydestinations.Copy()
	var/datum/map_element/away_mission/mission = new
	mission.location = spot(1, 1)
	mission.initialize(list())
	existing_away_missions -= mission
	map_elements -= mission
	awaydestinations.Cut()
	awaydestinations += old_destinations

	var/count = count_in(gateways, gateway)
	if(count != 1)
		fail("Gateway after an away mission load: expected it once in gateways, found it [count] times")
	check_initialized_once(gateway, "Gateway after an away mission load")
	count = count_in(gateways, center)
	if(count != 1)
		fail("Gateway center after an away mission load: expected it once in gateways, found it [count] times")
	count = count_in(gateway_centers_station, center)
	if(count != 1)
		fail("Gateway center after an away mission load: expected it once in gateway_centers_station, found it [count] times")
	check_initialized_once(center, "Gateway center after an away mission load")

	// What the away mission calls for each one, directly
	gateway.reset_gateway()
	center.reset_gateway()
	check_initialized_once(gateway, "Gateway after reset_gateway()")
	check_initialized_once(center, "Gateway center after reset_gateway()")
	qdel(gateway)
	qdel(center)
