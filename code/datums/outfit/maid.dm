// -- Maid outfit. Assembled from the existing maid clothing items
// (uniform + apron + headband; no dedicated maid shoes exist, so knee-high socks stand in for them).
/datum/outfit/maid
	outfit_name = "Maid"
	items_to_spawn = list(
		"Default" = list(
			slot_w_uniform_str = /obj/item/clothing/under/maid,
			slot_wear_suit_str = /obj/item/clothing/suit/maidapron,
			slot_head_str = /obj/item/clothing/head/maidhat,
			slot_shoes_str = /obj/item/clothing/shoes/kneesocks,
		),
	)
