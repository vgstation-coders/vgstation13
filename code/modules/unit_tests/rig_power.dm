// Rigsuit power handling: the helmet light, the EMP shield and the speed module.

/datum/unit_test/rig_power/start()

/datum/unit_test/rig_power/proc/make_helmet()
	var/obj/item/clothing/suit/space/rig/suit = new(run_loc_bottom_left)
	var/obj/item/clothing/head/helmet/space/rig/helmet = new(run_loc_bottom_left)
	helmet.rig = suit
	return helmet

/datum/unit_test/rig_power/helmet_light_refuses_below_its_per_tick_cost/start()
	var/obj/item/clothing/head/helmet/space/rig/helmet = make_helmet()
	var/obj/item/weapon/cell/suit_cell = helmet.rig.get_cell()

	suit_cell.charge = helmet.light_power_usage / 2
	helmet.toggle_light()
	assert_eq(helmet.on, FALSE)

	helmet = make_helmet()
	suit_cell = helmet.rig.get_cell()
	suit_cell.charge = helmet.light_power_usage
	helmet.toggle_light()
	assert_eq(helmet.on, TRUE)

/datum/unit_test/rig_power/helmet_light_goes_out_when_the_cell_is_destroyed/start()
	var/obj/item/clothing/head/helmet/space/rig/helmet = make_helmet()
	helmet.toggle_light()
	assert_eq(helmet.on, TRUE)

	qdel(helmet.rig.cell)
	helmet.process()
	assert_eq(helmet.on, FALSE)

/datum/unit_test/rig_power/emp_shield_ignores_a_destroyed_cell/start()
	var/obj/item/clothing/suit/space/rig/suit = new(run_loc_bottom_left)
	var/obj/item/rig_module/emp_shield/shield = new(suit)
	shield.rig = suit
	shield.activated = TRUE
	assert_eq(shield.emp_act(1), TRUE)

	qdel(suit.cell)
	assert_eq(shield.emp_act(1), FALSE)

/datum/unit_test/rig_power/speed_module_restores_the_previous_slowdown/start()
	var/obj/item/clothing/suit/space/rig/suit = new(run_loc_bottom_left)
	var/obj/item/rig_module/speed_boost/boost = new(suit)
	boost.rig = suit
	suit.slowdown = initial(suit.slowdown) + NO_SLOWDOWN
	var/previous_slowdown = suit.slowdown

	boost.activate()
	assert_eq(boost.activated, TRUE)
	assert_eq(suit.slowdown < previous_slowdown, TRUE)

	boost.deactivate()
	assert_eq(suit.slowdown, previous_slowdown)