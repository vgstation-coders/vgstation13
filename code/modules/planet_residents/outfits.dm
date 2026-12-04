// Outfits for planet residents. Species is forced by the theme, so every outfit only needs a "Default" list.

/datum/outfit/special/planet_resident
	outfit_name = "Planet Resident"
	/// Items put straight into the resident's hands once they're dressed
	var/list/hand_items = list()

/datum/outfit/special/planet_resident/post_equip(var/mob/living/carbon/human/H)
	..()
	for(var/item_type in hand_items)
		var/obj/item/I = new item_type(get_turf(H))
		H.put_in_hands(I)
	for(var/obj/item/weapon/crossbow/bow in H.held_items)
		nock_crossbow(bow)

/datum/outfit/special/planet_resident/proc/nock_crossbow(var/obj/item/weapon/crossbow/bow)
	if(bow.arrow)
		return
	bow.arrow = new /obj/item/weapon/arrow(bow)
	bow.icon_state = "crossbow-nocked"

// ----- Grey surveyor (unknown planet)

/datum/outfit/special/planet_resident/grey
	outfit_name = "Planet Resident - Grey Surveyor"
	items_to_spawn = list(
		"Default" = list(
			slot_w_uniform_str = /obj/item/clothing/under/grey/grey_scout,
			slot_shoes_str = /obj/item/clothing/shoes/jackboots/mothership,
			slot_gloves_str = /obj/item/clothing/gloves/black,
			slot_l_store_str = /obj/item/device/flashlight,
		),
	)
	hand_items = list(/obj/item/weapon/gun/energy/smalldisintegrator)

// ----- Jungle tribal

/datum/outfit/special/planet_resident/tribal
	outfit_name = "Planet Resident - Jungle Tribal"
	items_to_spawn = list(
		"Default" = list(
			slot_w_uniform_str = /obj/item/clothing/under/leather_rags,
			slot_shoes_str = /obj/item/clothing/shoes/sandal,
			slot_wear_suit_str = /obj/item/clothing/suit/unathi/mantle,
			slot_back_str = /obj/item/weapon/spear/wooden,
			slot_l_store_str = /obj/item/weapon/kitchen/utensil/knife/skinning,
		),
	)

// ----- Grass tribal hunter

/datum/outfit/special/planet_resident/tribal/hunter
	outfit_name = "Planet Resident - Tribal Hunter"
	items_to_spawn = list(
		"Default" = list(
			slot_w_uniform_str = /obj/item/clothing/under/leather_rags,
			slot_shoes_str = /obj/item/clothing/shoes/sandal,
			slot_wear_suit_str = /obj/item/clothing/suit/leather/deer,
			slot_head_str = /obj/item/clothing/head/wolfpelt,
			slot_l_store_str = /obj/item/weapon/kitchen/utensil/knife/skinning,
		),
	)
	hand_items = list(/obj/item/weapon/melee/bone_club, /obj/item/weapon/crossbow)

// ----- Islander (beach planet)

/datum/outfit/special/planet_resident/islander
	outfit_name = "Planet Resident - Islander"
	items_to_spawn = list(
		"Default" = list(
			slot_w_uniform_str = /obj/item/clothing/under/shorts/blue,
			slot_shoes_str = /obj/item/clothing/shoes/sandal,
			slot_head_str = /obj/item/clothing/head/hairflower,
			slot_back_str = /obj/item/weapon/spear/wooden,
			slot_l_store_str = /obj/item/weapon/kitchen/utensil/knife/skinning,
		),
	)
	hand_items = list(/obj/item/weapon/harpoon)

/datum/outfit/special/planet_resident/islander/pre_equip(var/mob/living/carbon/human/H)
	var/list/default_items = items_to_spawn["Default"]
	default_items[slot_w_uniform_str] = pick(
		/obj/item/clothing/under/shorts/blue,
		/obj/item/clothing/under/shorts/green,
		/obj/item/clothing/under/shorts/red,
		/obj/item/clothing/under/swimsuit/blue,
		/obj/item/clothing/under/swimsuit/green,
		/obj/item/clothing/under/swimsuit/red)

// ----- Desert nomad

/datum/outfit/special/planet_resident/nomad
	outfit_name = "Planet Resident - Desert Nomad"
	backpack_types = list(
		BACKPACK_STRING = /obj/item/weapon/storage/backpack/satchel,
		SATCHEL_NORM_STRING = /obj/item/weapon/storage/backpack/satchel,
		SATCHEL_ALT_STRING = /obj/item/weapon/storage/backpack/satchel,
		MESSENGER_BAG_STRING = /obj/item/weapon/storage/backpack/satchel,
	)
	items_to_spawn = list(
		"Default" = list(
			slot_w_uniform_str = /obj/item/clothing/under/color/black,
			slot_shoes_str = /obj/item/clothing/shoes/workboots,
			slot_wear_suit_str = /obj/item/clothing/suit/poncho,
			slot_wear_mask_str = /obj/item/clothing/mask/scarf/linen,
			slot_head_str = /obj/item/clothing/head/bandana,
			slot_glasses_str = /obj/item/clothing/glasses/sunglasses,
			slot_l_store_str = /obj/item/weapon/hatchet,
		),
	)
	items_to_collect = list(
		/obj/item/weapon/arrow,
		/obj/item/weapon/arrow,
	)
	hand_items = list(/obj/item/weapon/crossbow)

// ----- Stranded miner (lava planet)

/datum/outfit/special/planet_resident/miner
	outfit_name = "Planet Resident - Stranded Miner"
	backpack_types = list(
		BACKPACK_STRING = /obj/item/weapon/storage/backpack/industrial,
		SATCHEL_NORM_STRING = /obj/item/weapon/storage/backpack/industrial,
		SATCHEL_ALT_STRING = /obj/item/weapon/storage/backpack/industrial,
		MESSENGER_BAG_STRING = /obj/item/weapon/storage/backpack/industrial,
	)
	items_to_spawn = list(
		"Default" = list(
			slot_w_uniform_str = /obj/item/clothing/under/rank/miner,
			slot_shoes_str = /obj/item/clothing/shoes/workboots,
			slot_gloves_str = /obj/item/clothing/gloves/mining,
			slot_glasses_str = /obj/item/clothing/glasses/scanner/meson,
			slot_wear_suit_str = /obj/item/clothing/suit/storage/wintercoat/miner,
			slot_belt_str = /obj/item/weapon/pickaxe,
			slot_l_store_str = /obj/item/device/flashlight,
		),
	)
	items_to_collect = list(
		/obj/item/weapon/storage/bag/ore,
	)
	hand_items = list(/obj/item/weapon/gun/energy/kinetic_accelerator)

// ----- Trapper (frozen planet)

/datum/outfit/special/planet_resident/trapper
	outfit_name = "Planet Resident - Trapper"
	backpack_types = list(
		BACKPACK_STRING = /obj/item/weapon/storage/backpack/satchel,
		SATCHEL_NORM_STRING = /obj/item/weapon/storage/backpack/satchel,
		SATCHEL_ALT_STRING = /obj/item/weapon/storage/backpack/satchel,
		MESSENGER_BAG_STRING = /obj/item/weapon/storage/backpack/satchel,
	)
	items_to_spawn = list(
		"Default" = list(
			slot_w_uniform_str = /obj/item/clothing/under/wintercasualwear,
			slot_shoes_str = /obj/item/clothing/shoes/winterboots,
			slot_gloves_str = /obj/item/clothing/gloves/black,
			slot_wear_suit_str = /obj/item/clothing/suit/storage/wintercoat/fur_trapper,
			slot_head_str = /obj/item/clothing/head/russofurhat,
			slot_l_store_str = /obj/item/weapon/kitchen/utensil/knife/skinning,
		),
	)
	items_to_collect = list(
		/obj/item/weapon/arrow,
		/obj/item/weapon/arrow,
	)
	hand_items = list(/obj/item/weapon/crossbow)

// ----- Wastelander (wasteland planet)

/datum/outfit/special/planet_resident/wastelander
	outfit_name = "Planet Resident - Wastelander"
	backpack_types = list(
		BACKPACK_STRING = /obj/item/weapon/storage/backpack/satchel,
		SATCHEL_NORM_STRING = /obj/item/weapon/storage/backpack/satchel,
		SATCHEL_ALT_STRING = /obj/item/weapon/storage/backpack/satchel,
		MESSENGER_BAG_STRING = /obj/item/weapon/storage/backpack/satchel,
	)
	items_to_spawn = list(
		"Default" = list(
			slot_w_uniform_str = /obj/item/clothing/under/overalls,
			slot_shoes_str = /obj/item/clothing/shoes/workboots,
			slot_gloves_str = /obj/item/clothing/gloves/black,
			slot_wear_suit_str = /obj/item/clothing/suit/leather,
			slot_wear_mask_str = /obj/item/clothing/mask/gas,
			slot_l_store_str = /obj/item/weapon/hatchet/tomahawk/pipe,
			slot_r_store_str = /obj/item/weapon/storage/pill_bottle/radiation,
		),
	)
	items_to_collect = list(
		/obj/item/weapon/reagent_containers/glass/fuelcan,
	)
	hand_items = list(/obj/item/weapon/blunderbuss)

/datum/outfit/special/planet_resident/wastelander/post_equip(var/mob/living/carbon/human/H)
	..()
	// Blunderbuss ammo: anything with heft fires, and rods are the easiest thing to scrounge.
	H.equip_or_collect(new /obj/item/stack/rods(H, 10), slot_in_backpack)
