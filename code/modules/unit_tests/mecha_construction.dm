/datum/unit_test/mecha_construction_cell

/// Finishes a frame holding frame_cell, if any, through the given construction.
/datum/unit_test/mecha_construction_cell/proc/finish(construction_type, obj/item/weapon/cell/frame_cell)
	var/obj/item/mecha_parts/chassis/frame = new(get_test_centre())
	frame.installed_cell = frame_cell
	var/datum/construction/reversible/mecha/C = new construction_type(frame)
	C.spawn_result(null)
	for(var/obj/mecha/M in get_test_centre())
		if(!(M in allocated))
			allocated += M
			return M

/datum/unit_test/mecha_construction_cell/start()
	for(var/datum/construction/reversible/mecha/construction_type as anything in subtypesof(/datum/construction/reversible/mecha))
		if(!initial(construction_type.result))
			continue
		var/obj/item/weapon/cell/hyper/given = allocate(/obj/item/weapon/cell/hyper, get_test_centre())
		given.charge = 1234
		var/obj/mecha/with_cell = finish(construction_type, given)
		TEST_ASSERT_EQUAL(with_cell.cell, given, "[construction_type] did not keep the cell fitted to the frame.")
		TEST_ASSERT_EQUAL(given.charge, 1234, "[construction_type] changed the fitted cell's charge.")
		TEST_ASSERT(!(locate(/obj/item/weapon/cell) in (with_cell.contents - given)), "[construction_type] kept a second cell.")
		var/obj/mecha/without = finish(construction_type, null)
		TEST_ASSERT_NULL(without.cell, "[construction_type] built without a cell still has one.")
		TEST_ASSERT(!without.get_charge(), "A cell-less [construction_type] reports charge.")
		var/obj/mecha/spawned = allocate(without.type, get_test_centre())
		TEST_ASSERT_NOTNULL(spawned.cell, "A spawned [without.type] has no cell.")

/datum/unit_test/mecha_frame_refunds_cell/start()
	var/obj/item/mecha_parts/chassis/frame = new(get_test_centre())
	var/obj/item/weapon/cell/given = allocate(/obj/item/weapon/cell, frame)
	frame.installed_cell = given
	qdel(frame)
	TEST_ASSERT_EQUAL(given.loc, get_test_centre(), "A destroyed frame kept its cell.")

/datum/unit_test/mecha_cellless_recharge_floor/start()
	var/obj/machinery/mech_bay_recharge_floor/floor = allocate(/obj/machinery/mech_bay_recharge_floor, get_test_centre())
	var/obj/machinery/mech_bay_recharge_port/port = allocate(/obj/machinery/mech_bay_recharge_port, get_step(floor, EAST))
	port.dir = WEST
	floor.recharge_port = port
	floor.recharge_console = allocate(/obj/machinery/computer/mech_bay_power_console, get_step(floor, NORTH))
	var/obj/mecha/working/ripley/M = allocate(/obj/mecha/working/ripley, get_test_centre())
	M.replace_cell(null)
	floor.recharging_mecha = M
	floor.capacitor_stored = 100
	floor.process()
	TEST_ASSERT_EQUAL(floor.capacitor_stored, 100, "The recharge floor drained its capacitor into a cell-less exosuit.")

/datum/unit_test/mecha_cellless_collector/start()
	var/obj/mecha/working/ripley/M = allocate(/obj/mecha/working/ripley, get_test_centre())
	var/obj/item/mecha_parts/mecha_equipment/tool/collector/module = allocate(/obj/item/mecha_parts/mecha_equipment/tool/collector, M)
	module.collector.P = allocate(/obj/item/weapon/tank/plasma, module.collector)
	module.collector.active = TRUE
	M.replace_cell(null)
	module.collector.receive_pulse(100)
