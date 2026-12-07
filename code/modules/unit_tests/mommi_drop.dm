// Glued (cant_drop) items must not be forced out of a hand by the MoMMI power cell insertion or the drop key.

/datum/unit_test/mommi_drop/start()

/datum/unit_test/mommi_drop/proc/make_mommi()
	var/mob/living/silicon/robot/mommi/chassis = new(run_loc_bottom_left)
	chassis.module = new /obj/item/weapon/robot_module/mommi(chassis)
	chassis.inv_tool = new /obj/abstract/screen(chassis)
	return chassis

/datum/unit_test/mommi_drop/proc/make_glued_cell(mob/holder)
	var/obj/item/weapon/cell/glued_cell = new(holder.loc)
	glued_cell.cant_drop = TRUE
	holder.put_in_hands(glued_cell)
	return glued_cell

/datum/unit_test/mommi_drop/human_cannot_insert_glued_cell_into_mommi/start()
	var/mob/living/silicon/robot/mommi/chassis = make_mommi()
	var/mob/living/carbon/human/user = new(run_loc_bottom_left)
	chassis.clear_cell()
	chassis.opened = TRUE
	chassis.wiresexposed = FALSE
	var/obj/item/weapon/cell/glued_cell = make_glued_cell(user)
	assert_eq(glued_cell.loc, user)

	chassis.attackby(glued_cell, user)

	assert_eq(glued_cell.loc, user)
	assert_eq(chassis.get_cell(), null)

/datum/unit_test/mommi_drop/human_cannot_insert_glued_cell_into_sammi/start()
	var/mob/living/silicon/robot/mommi/sammi/chassis = new(run_loc_bottom_left)
	var/mob/living/carbon/human/user = new(run_loc_bottom_left)
	chassis.clear_cell()
	chassis.cellhold = null
	chassis.opened = TRUE
	chassis.wiresexposed = FALSE
	var/obj/item/weapon/cell/glued_cell = make_glued_cell(user)
	assert_eq(glued_cell.loc, user)

	chassis.attackby(glued_cell, user)

	assert_eq(glued_cell.loc, user)
	assert_eq(chassis.cellhold, null)
	assert_eq(chassis.get_cell(), null)

/datum/unit_test/mommi_drop/drop_key_keeps_glued_item/start()
	var/mob/living/silicon/robot/mommi/chassis = make_mommi()
	var/obj/item/tool/wrench/glued_wrench = new(run_loc_bottom_left)
	glued_wrench.cant_drop = TRUE
	chassis.put_in_hands(glued_wrench)
	assert_eq(glued_wrench.loc, chassis)

	chassis.drop_item_v()
	assert_eq(glued_wrench.loc, chassis)

	glued_wrench.cant_drop = FALSE
	chassis.drop_item_v()
	assert_eq(glued_wrench.loc, chassis.loc)
