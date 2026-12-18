// Rigsuit power handling: the helmet light, the EMP shield and the speed module.

/datum/unit_test/rig_power
	abstract_type = /datum/unit_test/rig_power

/datum/unit_test/rig_power/proc/make_helmet()
	var/obj/item/clothing/suit/space/rig/suit = allocate(/obj/item/clothing/suit/space/rig)
	var/obj/item/clothing/head/helmet/space/rig/helmet = allocate(/obj/item/clothing/head/helmet/space/rig)
	helmet.rig = suit
	return helmet

/datum/unit_test/rig_power/helmet_light_refuses_below_its_per_tick_cost/start()
	var/obj/item/clothing/head/helmet/space/rig/helmet = make_helmet()
	var/obj/item/weapon/cell/suit_cell = helmet.rig.get_cell()

	suit_cell.charge = helmet.light_power_usage / 2
	helmet.toggle_light()
	TEST_ASSERT_EQUAL(helmet.on, FALSE, "The helmet light turned on with less charge than one tick of it costs.")

	helmet = make_helmet()
	suit_cell = helmet.rig.get_cell()
	suit_cell.charge = helmet.light_power_usage
	helmet.toggle_light()
	TEST_ASSERT_EQUAL(helmet.on, TRUE, "The helmet light did not turn on with exactly the charge one tick of it costs.")

/datum/unit_test/rig_power/helmet_light_goes_out_when_the_cell_is_destroyed/start()
	var/obj/item/clothing/head/helmet/space/rig/helmet = make_helmet()
	helmet.toggle_light()
	TEST_ASSERT_EQUAL(helmet.on, TRUE, "The helmet light did not turn on.")

	qdel(helmet.rig.cell)
	helmet.process()
	TEST_ASSERT_EQUAL(helmet.on, FALSE, "The helmet light stayed on after the suit's cell was destroyed.")

/datum/unit_test/rig_power/emp_shield_ignores_a_destroyed_cell/start()
	var/obj/item/clothing/suit/space/rig/suit = EASY_ALLOCATE()
	var/obj/item/rig_module/emp_shield/shield = allocate(/obj/item/rig_module/emp_shield, suit)
	shield.rig = suit
	shield.activated = TRUE
	TEST_ASSERT_EQUAL(shield.emp_act(1), TRUE, "An active EMP shield with a charged cell did not block an EMP.")

	qdel(suit.cell)
	TEST_ASSERT_EQUAL(shield.emp_act(1), FALSE, "An EMP shield blocked an EMP with its suit's cell destroyed.")

/datum/unit_test/rig_power/speed_module_restores_the_base_slowdown/start()
	var/obj/item/clothing/suit/space/rig/suit = EASY_ALLOCATE()
	var/obj/item/rig_module/speed_boost/boost = allocate(/obj/item/rig_module/speed_boost, suit)
	TEST_ASSERT_EQUAL(suit.install_module(boost, null, TRUE), TRUE, "The rigsuit did not install the speed module with its checks bypassed.")
	var/base_slowdown = suit.slowdown

	boost.activate()
	TEST_ASSERT_EQUAL(boost.activated, TRUE, "The speed module did not activate.")
	TEST_ASSERT(suit.slowdown < base_slowdown, "the active speed module did not lower the suit's slowdown")

	boost.deactivate()
	TEST_ASSERT_EQUAL(suit.slowdown, base_slowdown, "Deactivating the speed module did not restore the suit's base slowdown.")
