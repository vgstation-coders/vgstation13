//Items worn in the slots F12 hides have to stay hidden when they're redrawn, and come back with the rest of the HUD.
/datum/unit_test/hidden_hud/start()
	var/mob/living/carbon/human/wearer = EASY_ALLOCATE()
	wearer.hud_used = new /datum/hud/human(wearer) //Login() makes it, and nobody is connected.
	var/list/outfit = list(
		list(slot_back, /obj/item/weapon/storage/backpack, ui_back),
		list(slot_belt, /obj/item/weapon/storage/belt/utility, ui_belt),
		list(slot_wear_id, /obj/item/device/pda, ui_id),
		list(slot_l_store, /obj/item/weapon/pen, ui_storage1),
		list(slot_r_store, /obj/item/weapon/pen, ui_storage2),
		//A soul blade has its own place in the box.
		list(slot_s_store, /obj/item/weapon/melee/soulblade, "WEST+2:[-6*PIXEL_MULTIPLIER],SOUTH:[-11*PIXEL_MULTIPLIER]"),
		list(slot_w_uniform, /obj/item/clothing/under/color/grey, ui_iclothing),
		list(slot_wear_suit, /obj/item/clothing/suit/armor/vest, ui_oclothing),
		list(slot_head, /obj/item/clothing/head/soft, ui_head),
		list(slot_wear_mask, /obj/item/clothing/mask/cigarette, ui_mask),
		list(slot_gloves, /obj/item/clothing/gloves/yellow, ui_gloves),
		list(slot_shoes, /obj/item/clothing/shoes/black, ui_shoes),
		list(slot_glasses, /obj/item/clothing/glasses/sunglasses, ui_glasses),
		list(slot_ears, /obj/item/device/radio/headset, ui_ears),
	)

	wearer.hud_used.hud_shown = FALSE
	for(var/list/slot in outfit)
		wearer.equip_to_slot(allocate(slot[2]), slot[1])
	check_slots(wearer, outfit, FALSE, "being put on")
	redraw_slots(wearer)
	check_slots(wearer, outfit, FALSE, "a redraw of its slot alone")

	wearer.hud_used.hud_shown = TRUE
	wearer.update_icons()
	check_slots(wearer, outfit, TRUE, "a full redraw")
	redraw_slots(wearer)
	check_slots(wearer, outfit, TRUE, "a redraw of its slot alone")

//Showers, fire and lighters redraw a slot without calling update_icons() after it.
/datum/unit_test/hidden_hud/proc/redraw_slots(mob/living/carbon/human/wearer)
	wearer.update_inv_back(FALSE)
	wearer.update_inv_belt(FALSE)
	wearer.update_inv_wear_id(FALSE)
	wearer.update_inv_pockets(FALSE)
	wearer.update_inv_s_store(FALSE)
	wearer.update_inv_w_uniform(FALSE)
	wearer.update_inv_wear_suit(FALSE)
	wearer.update_inv_head(FALSE)
	wearer.update_inv_wear_mask(FALSE)
	wearer.update_inv_gloves(FALSE)
	wearer.update_inv_shoes(FALSE)
	wearer.update_inv_glasses(FALSE)
	wearer.update_inv_ears(FALSE)

/datum/unit_test/hidden_hud/proc/check_slots(mob/living/carbon/human/wearer, list/outfit, shown, after)
	for(var/list/slot in outfit)
		var/obj/item/worn = wearer.get_item_by_slot(slot[1])
		TEST_ASSERT_NOTNULL(worn, "[slot[2]] isn't worn.")
		TEST_ASSERT_EQUAL(worn.screen_loc, shown ? slot[3] : null, "[worn] is in the wrong place on the screen after [after], with the HUD [shown ? "shown" : "hidden"].")

//Mobs without a HUD of their own still get a box for each hand they grow.
/datum/unit_test/mouse_hand_boxes/start()
	var/mob/living/simple_animal/mouse/common/mouse = allocate(/mob/living/simple_animal/mouse/common)
	mouse.hud_used = new /datum/hud(mouse)
	mouse.set_hand_amount(3)
	mouse.hud_used.init_hand_icons() //update_hand_icons() only calls it for a player.
	TEST_ASSERT_EQUAL(length(mouse.hud_used.hand_hud_objects), 3, "The mouse has the wrong number of hand boxes.")
	TEST_ASSERT_EQUAL(length(mouse.hud_used.adding), 3, "The HUD's list has the wrong number of hand boxes.")
