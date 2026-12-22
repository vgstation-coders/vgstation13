/datum/unit_test/mecha_construction_cell
	var/list/built = list()

/// Finishes a frame holding frame_cell, if any, through the given construction.
/datum/unit_test/mecha_construction_cell/proc/finish(construction_type, obj/item/weapon/cell/frame_cell)
	var/obj/item/mecha_parts/chassis/frame = new(get_test_centre())
	frame.installed_cell = frame_cell
	var/datum/construction/reversible/mecha/C = new construction_type(frame)
	var/obj/mecha/M = C.spawn_result(null)
	built += M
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
	for(var/obj/mecha/M in built)
		qdel(M)

/datum/unit_test/mecha_frame_refunds_cell/start()
	var/obj/item/mecha_parts/chassis/frame = new(get_test_centre())
	var/obj/item/weapon/cell/given = allocate(/obj/item/weapon/cell, frame)
	frame.installed_cell = given
	qdel(frame)
	TEST_ASSERT_EQUAL(given.loc, get_test_centre(), "A destroyed frame kept its cell.")
