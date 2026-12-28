// Tests that make sure items have valid sprites.
// If this test fails then you broke some sprite. Shame on you

/datum/unit_test/icons
	abstract_type = /datum/unit_test/icons

/datum/unit_test/icons/food/start()
	// basically every food item except those who have a special icon handling. We don't test those
	var/types = subtypesof(/obj/item/weapon/reagent_containers/food/snacks) - typesof(/obj/item/weapon/reagent_containers/food/snacks/multispawner)
	types -= typesof(/obj/item/weapon/reagent_containers/food/snacks/customizable)
	types -= /obj/item/weapon/reagent_containers/food/snacks/sliceable
	types -= /obj/item/weapon/reagent_containers/food/snacks/sliceable/pizza
	types -= /obj/item/weapon/reagent_containers/food/snacks/snackbar/nutriment
	types -= /obj/item/weapon/reagent_containers/food/snacks/sushi
	types -= /obj/item/weapon/reagent_containers/food/snacks/meat/animal/grue //because of meat recoloring
	for(var/type in types)
		var/obj/item/weapon/reagent_containers/food/snacks/food = allocate(type)
		if(!has_icon(food.icon, food.icon_state))
			TEST_FAIL("FAILED FOR [type] :: \"[food.name]\" with icon state: \"[food.icon_state]\"")
		qdel(food) // Thousands of them: don't keep them all until the test ends

/datum/unit_test/icons/seeds/start()
	// basically every seed packet
	var/types = subtypesof(/obj/item/seeds)
	for(var/type in types)
		var/obj/item/seeds/seed = allocate(type)
		if(!has_icon(seed.icon, seed.icon_state))
			TEST_FAIL("FAILED FOR [type] :: \"[seed.name]\" with icon: \"[seed.icon]\" and icon_state: \"[seed.icon_state]\"")
		qdel(seed)

/datum/unit_test/icons/monkey_headwear/start()
	var/mob/living/carbon/monkey/wearer = allocate(/mob/living/carbon/monkey)
	for(var/type in list(/obj/item/clothing/mask/gas/respirator, /obj/item/clothing/mask/gas/tactical, /obj/item/clothing/mask/bandana/skull, /obj/item/clothing/mask/bandana/red))
		var/obj/item/clothing/mask/mask = allocate(type)
		wearer.equip_to_slot(mask, slot_wear_mask)
		var/list/worn_states = list(mask.icon_state)
		if(mask.can_flip)
			worn_states += "[mask.icon_state]_up"
		for(var/state in worn_states)
			mask.icon_state = state
			wearer.update_inv_wear_mask()
			var/mutable_appearance/worn = wearer.overlays_standing[FACEMASK_LAYER]
			if(!worn || !has_icon(worn.icon, worn.icon_state))
				TEST_FAIL("A monkey wearing [type] has no \"[state]\" sprite to draw")
		wearer.drop_from_inventory(mask)
	var/obj/item/clothing/head/skullhelmet/helmet = allocate(/obj/item/clothing/head/skullhelmet)
	wearer.equip_to_slot(helmet, slot_head)
	var/mutable_appearance/worn_helmet = wearer.overlays_standing[HEAD_LAYER]
	if(!worn_helmet || !has_icon(worn_helmet.icon, worn_helmet.icon_state))
		TEST_FAIL("A monkey wearing [helmet.type] has no \"[helmet.icon_state]\" sprite to draw")
