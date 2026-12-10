
/datum/unit_test/set_species/start()

/// Gear the new species cannot wear has to go. This also used mob_can_equip(),
/// which answers "can this mob put this item on right now?" and therefore ran
/// every per-item override on items that were already worn.
/datum/unit_test/set_species/magboots_stay_without_shoes/start()
	var/turf/some_place = locate(100, 93, 1)
	var/mob/living/carbon/human/H = new(some_place)
	var/obj/item/clothing/shoes/magboots/boots = new(some_place)

	H.equip_to_slot(boots, slot_shoes)
	assert_eq(H.shoes, boots)

	// The magboots override sees the boots in slot_shoes as shoes in the way. That
	// is about putting them on, not about whether a Skrell can wear them.
	H.set_species("Skrell")
	assert_eq(H.shoes, boots)

	qdel(boots)
	qdel(H)

/// cant_drop items are pinned in place; a species change must not tear them off.
/datum/unit_test/set_species/cant_drop_item_stays/start()
	var/turf/some_place = locate(100, 93, 1)
	var/mob/living/carbon/human/H = new(some_place)
	var/obj/item/weapon/katana/hesfast/katana = new(some_place)

	assert_eq(katana.cant_drop > 0, TRUE)
	H.equip_to_slot(katana, slot_back)
	assert_eq(H.back, katana)

	H.set_species("Skrell")
	assert_eq(H.back, katana)

	qdel(katana)
	qdel(H)

/// The stun helmet's override stuns-and-refuses clumsy wearers when they try to
/// put it on. A clumsy wearer who already has one keeps it.
/datum/unit_test/set_species/stun_helmet_stays_on_clumsy_mob/start()
	var/turf/some_place = locate(100, 93, 1)
	var/mob/living/carbon/human/H = new(some_place)
	var/obj/item/clothing/head/helmet/stun/helmet = new(some_place)

	H.mutations |= M_CLUMSY
	assert_eq(helmet.clumsy_check(H), TRUE)
	H.equip_to_slot(helmet, slot_head)
	assert_eq(H.head, helmet)

	H.set_species("Skrell")
	assert_eq(H.head, helmet)

	qdel(helmet)
	qdel(H)

/// The mask of morphing refuses any wearer without a client, so SSD wearers used
/// to lose it. It also runs do_after() for connected wearers, which used to make
/// set_species() return null.
/datum/unit_test/set_species/morphing_mask_stays_on_clientless_mob/start()
	var/turf/some_place = locate(100, 93, 1)
	var/mob/living/carbon/human/H = new(some_place)
	var/obj/item/clothing/mask/morphing/mask = new(some_place)

	assert_eq(H.client, null)
	H.equip_to_slot(mask, slot_wear_mask)
	assert_eq(H.wear_mask, mask)

	H.set_species("Skrell")
	assert_eq(H.wear_mask, mask)

	qdel(mask)
	qdel(H)

/// The new check must still drop a genuinely species-restricted item.
/datum/unit_test/set_species/species_restricted_item_still_drops/start()
	var/turf/some_place = locate(100, 93, 1)
	var/mob/living/carbon/human/H = new(some_place, "Vox")
	var/obj/item/clothing/mask/breath/vox/mask = new(some_place)

	H.equip_to_slot(mask, slot_wear_mask)
	assert_eq(H.wear_mask, mask)

	H.set_species("Human")
	assert_eq(H.wear_mask, null)
	assert_eq(mask.loc, some_place)

	qdel(mask)
	qdel(H)

/// set_species() is set waitfor = FALSE. Callers that check its result need it to
/// finish before returning, so nothing in the path may sleep.
/datum/unit_test/set_species/returns_synchronously/start()
	var/turf/some_place = locate(100, 93, 1)
	var/mob/living/carbon/human/H = new(some_place)
	var/obj/item/clothing/mask/morphing/mask = new(some_place)
	var/obj/item/clothing/shoes/magboots/boots = new(some_place)
	H.equip_to_slot(mask, slot_wear_mask)
	H.equip_to_slot(boots, slot_shoes)

	assert_eq(H.set_species("Skrell"), 1)
	assert_eq(H.species.name, "Skrell")

	qdel(mask)
	qdel(boots)
	qdel(H)

/// A fat mob keeps the fat mutation on a species that cannot be fat, so going back
/// to a fat-capable species makes them fat again instead of silently curing them.
/datum/unit_test/set_species/fat_mutation_survives_round_trip/start()
	var/turf/some_place = locate(100, 93, 1)
	var/mob/living/carbon/human/H = new(some_place)

	H.mutations |= M_FAT
	H.overeatduration = 1000
	assert_eq(!!H.is_fat(), TRUE)

	H.set_species("Vox")
	assert_eq(!!(M_FAT in H.mutations), TRUE)
	assert_eq(H.overeatduration, 1000)
	assert_eq(H.is_fat(), FALSE) // Vox cannot be fat, so it does not show or count

	H.set_species("Human")
	assert_eq(!!H.is_fat(), TRUE)

	qdel(H)

/// Fatness only blocks clothing on species that can be fat. A species change used
/// to leave the mutation behind and keep refusing uniforms on the new species.
/datum/unit_test/set_species/fat_does_not_block_clothing_on_species_that_cannot_be_fat/start()
	var/turf/some_place = locate(100, 93, 1)
	var/mob/living/carbon/human/H = new(some_place, "Vox")
	var/obj/item/clothing/under/color/grey/uniform = new(some_place)

	// Strip the one-size flag so the fatness rule is the only thing left to trip.
	uniform.clothing_flags &= ~ONESIZEFITSALL
	H.mutations |= M_FAT

	assert_eq(uniform.mob_can_equip(H, slot_w_uniform), CAN_EQUIP)

	qdel(uniform)
	qdel(H)

/// ...but it still blocks it on species that can be fat.
/datum/unit_test/set_species/fat_still_blocks_clothing_on_species_that_can_be_fat/start()
	var/turf/some_place = locate(100, 93, 1)
	var/mob/living/carbon/human/H = new(some_place)
	var/obj/item/clothing/under/color/grey/uniform = new(some_place)

	uniform.clothing_flags &= ~ONESIZEFITSALL
	H.mutations |= M_FAT

	assert_eq(uniform.mob_can_equip(H, slot_w_uniform), CANNOT_EQUIP)

	qdel(uniform)
	qdel(H)

/// Bulk follows the body species: a bulky species cannot keep a normal-cut item.
/datum/unit_test/set_species/bulky_species_drops_normal_clothing/start()
	var/turf/some_place = locate(100, 93, 1)
	var/mob/living/carbon/human/H = new(some_place)
	var/obj/item/clothing/mask/gas/mask = new(some_place)

	// Golem is the only species with the bulky build.
	mask.clothing_flags &= ~ONESIZEFITSALL
	H.equip_to_slot(mask, slot_wear_mask)
	assert_eq(H.wear_mask, mask)

	H.set_species("Golem")
	assert_eq(H.wear_mask, null)

	qdel(mask)
	qdel(H)

/// Mouth items need a mouth. Mushroom is the species without one.
/datum/unit_test/set_species/mouth_item_drops_on_mouthless_species/start()
	var/turf/some_place = locate(100, 93, 1)
	var/mob/living/carbon/human/H = new(some_place)
	var/obj/item/clothing/mask/cigarette/cig = new(some_place)

	assert_eq(cig.goes_in_mouth, TRUE)
	assert_eq(H.hasmouth(), TRUE)
	H.equip_to_slot(cig, slot_wear_mask)
	assert_eq(H.wear_mask, cig)

	H.set_species("Mushroom")
	assert_eq(H.hasmouth(), FALSE)
	assert_eq(H.wear_mask, null)

	qdel(cig)
	qdel(H)

/// mob_can_equip() builds on the same species rules as fits_species(), so the two
/// must never disagree. This is the drift guard for the shared helpers.
/datum/unit_test/set_species/mob_can_equip_matches_fits_species/start()
	var/turf/some_place = locate(100, 93, 1)
	var/mob/living/carbon/human/human = new(some_place)
	var/mob/living/carbon/human/vox = new(some_place, "Vox")
	var/mob/living/carbon/human/mouthless = new(some_place, "Mushroom")
	var/mob/living/carbon/human/fat = new(some_place)
	fat.mutations |= M_FAT

	var/obj/item/clothing/under/color/grey/uniform = new(some_place)
	uniform.clothing_flags &= ~ONESIZEFITSALL
	var/obj/item/clothing/mask/breath/vox/vox_mask = new(some_place)
	var/obj/item/clothing/mask/cigarette/cig = new(some_place)
	var/obj/item/clothing/mask/gas/mask = new(some_place)

	// Plain, restricted and mouthless species.
	assert_eq(uniform.fits_species(human, slot_w_uniform), TRUE)
	assert_eq(uniform.mob_can_equip(human, slot_w_uniform), CAN_EQUIP)
	assert_eq(vox_mask.fits_species(human, slot_wear_mask), FALSE)
	assert_eq(vox_mask.mob_can_equip(human, slot_wear_mask), CANNOT_EQUIP)
	assert_eq(vox_mask.fits_species(vox, slot_wear_mask), TRUE)
	assert_eq(vox_mask.mob_can_equip(vox, slot_wear_mask), CAN_EQUIP)
	assert_eq(cig.fits_species(mouthless, slot_wear_mask), FALSE)
	assert_eq(cig.mob_can_equip(mouthless, slot_wear_mask), CANNOT_EQUIP)

	// Fatness.
	assert_eq(uniform.fits_species(fat, slot_w_uniform), FALSE)
	assert_eq(uniform.mob_can_equip(fat, slot_w_uniform), CANNOT_EQUIP)

	// A bulky grafted limb is bulky for both checks too.
	var/datum/organ/external/head/head = human.get_organ(LIMB_HEAD)
	head.species = all_species["Golem"]
	assert_eq(mask.fits_species(human, slot_wear_mask), FALSE)
	assert_eq(mask.mob_can_equip(human, slot_wear_mask), CANNOT_EQUIP)
	head.species = null
	assert_eq(mask.fits_species(human, slot_wear_mask), TRUE)
	assert_eq(mask.mob_can_equip(human, slot_wear_mask), CAN_EQUIP)

	qdel(uniform)
	qdel(vox_mask)
	qdel(cig)
	qdel(mask)
	qdel(human)
	qdel(vox)
	qdel(mouthless)
	qdel(fat)

/// The issue's leftover fat still slows a species that cannot be fat, because the
/// movement check reads M_FAT directly instead of is_fat() (#15823).
/datum/unit_test/set_species/leftover_fat_does_not_slow_species_that_cannot_be_fat/start()
	var/turf/some_place = locate(100, 93, 1)
	var/mob/living/carbon/human/H = new(some_place)
	H.set_species("Slime")
	var/unfat_multiplier = H.movement_tally_multiplier()

	// A slime person cannot be fat, so a left-over mutation must not count.
	H.mutations |= M_FAT
	assert_eq(H.is_fat(), FALSE)
	assert_eq(H.movement_tally_multiplier(), unfat_multiplier)

	qdel(H)

/// The same leftover mutation is never removed, because the slimming block only
/// runs for CAN_BE_FAT species, so lipozine cannot fix the slime person (#15823).
/datum/unit_test/set_species/leftover_fat_is_removed_on_species_that_cannot_be_fat/start()
	var/turf/some_place = locate(100, 93, 1)
	var/mob/living/carbon/human/H = new(some_place)
	H.set_species("Slime")
	H.mutations |= M_FAT

	// Lipozine has brought overeatduration under 100; the next Life() tick should
	// notice and clear the mutation, as it does for a fat-capable species.
	H.overeatduration = 0
	H.handle_chemicals_in_body()
	assert_eq((M_FAT in H.mutations), FALSE)

	qdel(H)

/// A short stay on a species that cannot be fat must not cure the mutation: it only
/// slims off the normal way, once overeatduration drops below 100 (#15823, #39717).
/datum/unit_test/set_species/leftover_fat_survives_a_short_stay/start()
	var/turf/some_place = locate(100, 93, 1)
	var/mob/living/carbon/human/H = new(some_place)
	H.mutations |= M_FAT
	H.overeatduration = 600

	H.set_species("Vox")
	for(var/i in 1 to 3)
		H.handle_chemicals_in_body()
	assert_eq((M_FAT in H.mutations), TRUE)

	H.set_species("Human")
	assert_eq((M_FAT in H.mutations), TRUE)
	assert_eq(!!H.is_fat(), TRUE)

	qdel(H)
