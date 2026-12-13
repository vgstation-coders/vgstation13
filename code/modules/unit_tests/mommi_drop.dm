// Glued (cant_drop) items must not be forced out of a hand by the MoMMI power cell insertion or the drop key.

/datum/unit_test/mommi_drop
	abstract_type = /datum/unit_test/mommi_drop

// These MoMMIs never had a client, so they have no HUD. Several tests end with a tool still in the claw,
// so deleting the MoMMI during cleanup also checks that unequipping without a HUD does not runtime.

/datum/unit_test/mommi_drop/proc/make_mommi()
	var/mob/living/silicon/robot/mommi/chassis = allocate(/mob/living/silicon/robot/mommi)
	chassis.module = new /obj/item/weapon/robot_module/mommi(chassis)
	chassis.inv_tool = new /obj/abstract/screen(chassis)
	return chassis

/datum/unit_test/mommi_drop/proc/make_glued_cell(mob/holder)
	var/obj/item/weapon/cell/glued_cell = allocate(/obj/item/weapon/cell, holder.loc)
	glued_cell.cant_drop = TRUE
	holder.put_in_hands(glued_cell)
	return glued_cell

/datum/unit_test/mommi_drop/human_cannot_insert_glued_cell_into_mommi/start()
	var/mob/living/silicon/robot/mommi/chassis = make_mommi()
	var/mob/living/carbon/human/user = EASY_ALLOCATE()
	chassis.clear_cell()
	chassis.opened = TRUE
	chassis.wiresexposed = FALSE
	var/obj/item/weapon/cell/glued_cell = make_glued_cell(user)
	TEST_ASSERT_EQUAL(glued_cell.loc, user, "The human could not pick up the glued cell.")

	chassis.attackby(glued_cell, user)

	TEST_ASSERT_EQUAL(glued_cell.loc, user, "A glued cell left the human's hand.")
	TEST_ASSERT_NULL(chassis.get_cell(), "a glued cell was put into the MoMMI")

/datum/unit_test/mommi_drop/human_cannot_insert_glued_cell_into_sammi/start()
	var/mob/living/silicon/robot/mommi/sammi/chassis = EASY_ALLOCATE()
	var/mob/living/carbon/human/user = EASY_ALLOCATE()
	chassis.clear_cell()
	chassis.cellhold = null
	chassis.opened = TRUE
	chassis.wiresexposed = FALSE
	var/obj/item/weapon/cell/glued_cell = make_glued_cell(user)
	TEST_ASSERT_EQUAL(glued_cell.loc, user, "The human could not pick up the glued cell.")

	chassis.attackby(glued_cell, user)

	TEST_ASSERT_EQUAL(glued_cell.loc, user, "A glued cell left the human's hand.")
	TEST_ASSERT_NULL(chassis.cellhold, "a glued cell was put into the SAMMI's cell holder")
	TEST_ASSERT_NULL(chassis.get_cell(), "a glued cell was put into the SAMMI")

/datum/unit_test/mommi_drop/drop_key_keeps_glued_item/start()
	var/mob/living/silicon/robot/mommi/chassis = make_mommi()
	var/obj/item/tool/wrench/glued_wrench = EASY_ALLOCATE()
	glued_wrench.cant_drop = TRUE
	chassis.put_in_hands(glued_wrench)
	TEST_ASSERT_EQUAL(glued_wrench.loc, chassis, "The MoMMI could not pick up the wrench.")

	chassis.drop_item_v()
	TEST_ASSERT_EQUAL(glued_wrench.loc, chassis, "The drop key dropped a glued wrench.")

	glued_wrench.cant_drop = FALSE
	chassis.drop_item_v()
	TEST_ASSERT_EQUAL(glued_wrench.loc, chassis.loc, "The drop key did not drop a wrench that is no longer glued.")

// A deployed switchtool module is glued to the switchtool: clicking a table must not drop it out.
/datum/unit_test/mommi_drop/switchtool_module_survives_table_click/start()
	var/mob/living/silicon/robot/mommi/chassis = make_mommi()
	var/obj/structure/table/table = EASY_ALLOCATE()
	var/obj/item/weapon/switchtool/switchtool = EASY_ALLOCATE()
	chassis.put_in_hands(switchtool)
	switchtool.deploy("/obj/item/tool/screwdriver:screwdriver", chassis)
	switchtool.edit_deploy(TRUE)
	var/obj/item/deployed = switchtool.deployed
	TEST_ASSERT_NOTNULL(deployed, "the switchtool did not deploy its screwdriver")
	TEST_ASSERT_EQUAL(deployed.loc, switchtool, "The deployed screwdriver is not in the switchtool.")

	switchtool.preattack(table, chassis, TRUE)

	TEST_ASSERT_EQUAL(deployed.loc, switchtool, "Clicking a table dropped the deployed screwdriver out of the switchtool.")
	TEST_ASSERT_EQUAL(switchtool.deployed, deployed, "Clicking a table undeployed the screwdriver.")
	TEST_ASSERT_EQUAL(chassis.tool_state, switchtool, "Clicking a table took the switchtool out of the MoMMI's claw.")

// An item the MoMMI can't take because its claw holds a glued item must land on the floor, not stay inside it.
/datum/unit_test/mommi_drop/glued_claw_refuses_item_to_floor/start()
	var/mob/living/silicon/robot/mommi/chassis = make_mommi()
	var/obj/item/tool/wrench/glued_wrench = EASY_ALLOCATE()
	chassis.put_in_hands(glued_wrench)
	glued_wrench.cant_drop = TRUE
	var/obj/item/tool/crowbar/crowbar = allocate(/obj/item/tool/crowbar, chassis)

	TEST_ASSERT_EQUAL(chassis.put_in_hands(crowbar), FALSE, "The MoMMI took a crowbar while its claw holds a glued wrench.")

	TEST_ASSERT_EQUAL(chassis.tool_state, glued_wrench, "The glued wrench left the MoMMI's claw.")
	TEST_ASSERT_EQUAL(crowbar.loc, chassis.loc, "The refused crowbar did not land on the floor.")

// Quick-equip must not move a glued item from the claw to the head.
/datum/unit_test/mommi_drop/quick_equip_keeps_glued_hat_in_claw/start()
	var/mob/living/silicon/robot/mommi/chassis = make_mommi()
	var/obj/item/clothing/head/hardhat/hat = EASY_ALLOCATE()
	chassis.put_in_hands(hat)
	hat.cant_drop = TRUE

	chassis.quick_equip()

	TEST_ASSERT_NULL(chassis.head_state, "quick-equip moved a glued hat to the MoMMI's head")
	TEST_ASSERT_EQUAL(chassis.tool_state, hat, "Quick-equip took a glued hat out of the MoMMI's claw.")
	TEST_ASSERT_EQUAL(hat.loc, chassis, "Quick-equip moved a glued hat out of the MoMMI.")
