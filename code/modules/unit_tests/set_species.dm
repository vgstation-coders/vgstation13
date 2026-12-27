/datum/unit_test/set_species
	abstract_type = /datum/unit_test/set_species

/// Gear the new species cannot wear has to go. This also used mob_can_equip(),
/// which answers "can this mob put this item on right now?" and therefore ran
/// every per-item override on items that were already worn.
/datum/unit_test/set_species/magboots_stay_without_shoes/start()
	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human)
	var/obj/item/clothing/shoes/magboots/boots = allocate(/obj/item/clothing/shoes/magboots)

	H.equip_to_slot(boots, slot_shoes)
	TEST_ASSERT_EQUAL(H.shoes, boots, "The human could not put on magboots.")

	// The magboots override sees the boots in slot_shoes as shoes in the way. That
	// is about putting them on, not about whether a Skrell can wear them.
	H.set_species("Skrell")
	TEST_ASSERT_EQUAL(H.shoes, boots, "Becoming a Skrell took off magboots a Skrell can wear.")

/// cant_drop items are pinned in place; a species change must not tear them off.
/datum/unit_test/set_species/cant_drop_item_stays/start()
	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human)
	var/obj/item/weapon/katana/hesfast/katana = allocate(/obj/item/weapon/katana/hesfast)

	TEST_ASSERT(katana.cant_drop > 0, "this katana can be dropped, so this test proves nothing")
	H.equip_to_slot(katana, slot_back)
	TEST_ASSERT_EQUAL(H.back, katana, "The human could not wear the katana on their back.")

	H.set_species("Skrell")
	TEST_ASSERT_EQUAL(H.back, katana, "A species change tore off an item that cannot be dropped.")

/// The stun helmet's override stuns-and-refuses clumsy wearers when they try to
/// put it on. A clumsy wearer who already has one keeps it.
/datum/unit_test/set_species/stun_helmet_stays_on_clumsy_mob/start()
	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human)
	var/obj/item/clothing/head/helmet/stun/helmet = allocate(/obj/item/clothing/head/helmet/stun)

	H.mutations |= M_CLUMSY
	TEST_ASSERT(helmet.clumsy_check(H), "the stun helmet does not see the human as clumsy, so this test proves nothing")
	H.equip_to_slot(helmet, slot_head)
	TEST_ASSERT_EQUAL(H.head, helmet, "The human could not wear the stun helmet.")

	H.set_species("Skrell")
	TEST_ASSERT_EQUAL(H.head, helmet, "A species change took a stun helmet off a clumsy wearer.")

/// The mask of morphing refuses any wearer without a client, so SSD wearers used
/// to lose it. It also runs do_after() for connected wearers, which used to make
/// set_species() return null.
/datum/unit_test/set_species/morphing_mask_stays_on_clientless_mob/start()
	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human)
	var/obj/item/clothing/mask/morphing/mask = allocate(/obj/item/clothing/mask/morphing)

	H.equip_to_slot(mask, slot_wear_mask)
	TEST_ASSERT_EQUAL(H.wear_mask, mask, "The human could not wear the mask of morphing.")

	H.set_species("Skrell")
	TEST_ASSERT_EQUAL(H.wear_mask, mask, "A species change took the mask of morphing off a wearer without a client.")

/// The new check must still drop a genuinely species-restricted item.
/datum/unit_test/set_species/species_restricted_item_still_drops/start()
	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human, run_loc_bottom_left, "Vox")
	var/obj/item/clothing/mask/breath/vox/mask = allocate(/obj/item/clothing/mask/breath/vox)

	H.equip_to_slot(mask, slot_wear_mask)
	TEST_ASSERT_EQUAL(H.wear_mask, mask, "The vox could not wear a vox breath mask.")

	H.set_species("Human")
	TEST_ASSERT_NULL(H.wear_mask, "a vox who became human kept wearing a vox-only mask")
	TEST_ASSERT_EQUAL(mask.loc, run_loc_bottom_left, "The vox-only mask did not fall to the floor.")

/// set_species() is set waitfor = FALSE. Callers that check its result need it to
/// finish before returning, so nothing in the path may sleep.
/datum/unit_test/set_species/returns_synchronously/start()
	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human)
	var/obj/item/clothing/mask/morphing/mask = allocate(/obj/item/clothing/mask/morphing)
	var/obj/item/clothing/shoes/magboots/boots = allocate(/obj/item/clothing/shoes/magboots)
	H.equip_to_slot(mask, slot_wear_mask)
	H.equip_to_slot(boots, slot_shoes)

	TEST_ASSERT_EQUAL(H.set_species("Skrell"), 1, "set_species() did not finish before returning.")
	TEST_ASSERT_EQUAL(H.species.name, "Skrell", "set_species() did not change the species.")

/// A fat mob keeps the fat mutation on a species that cannot be fat, so going back
/// to a fat-capable species makes them fat again instead of silently curing them.
/datum/unit_test/set_species/fat_mutation_survives_round_trip/start()
	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human)

	H.mutations |= M_FAT
	H.overeatduration = 1000
	TEST_ASSERT(H.is_fat(), "a human with the fat mutation is not fat")

	H.set_species("Vox")
	TEST_ASSERT(M_FAT in H.mutations, "becoming a vox removed the fat mutation")
	TEST_ASSERT_EQUAL(H.overeatduration, 1000, "Becoming a vox changed overeatduration.")
	TEST_ASSERT(!H.is_fat(), "a vox counts as fat, but vox cannot be fat")

	H.set_species("Human")
	TEST_ASSERT(H.is_fat(), "a fat human who was a vox for a while is no longer fat")

/// Fatness only blocks clothing on species that can be fat. A species change used
/// to leave the mutation behind and keep refusing uniforms on the new species.
/datum/unit_test/set_species/fat_does_not_block_clothing_on_species_that_cannot_be_fat/start()
	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human, run_loc_bottom_left, "Vox")
	var/obj/item/clothing/under/color/grey/uniform = allocate(/obj/item/clothing/under/color/grey)

	// Strip the one-size flag so the fatness rule is the only thing left to trip.
	uniform.clothing_flags &= ~ONESIZEFITSALL
	H.mutations |= M_FAT

	TEST_ASSERT_EQUAL(uniform.mob_can_equip(H, slot_w_uniform), CAN_EQUIP, "A leftover fat mutation keeps a vox out of a uniform.")

/// ...but it still blocks it on species that can be fat.
/datum/unit_test/set_species/fat_still_blocks_clothing_on_species_that_can_be_fat/start()
	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human)
	var/obj/item/clothing/under/color/grey/uniform = allocate(/obj/item/clothing/under/color/grey)

	uniform.clothing_flags &= ~ONESIZEFITSALL
	H.mutations |= M_FAT

	TEST_ASSERT_EQUAL(uniform.mob_can_equip(H, slot_w_uniform), CANNOT_EQUIP, "A fat human can put on a uniform that is not one size fits all.")

/// Bulk follows the body species: a bulky species cannot keep a normal-cut item.
/datum/unit_test/set_species/bulky_species_drops_normal_clothing/start()
	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human)
	var/obj/item/clothing/mask/gas/mask = allocate(/obj/item/clothing/mask/gas)

	// Golem is the only species with the bulky build.
	mask.clothing_flags &= ~ONESIZEFITSALL
	H.equip_to_slot(mask, slot_wear_mask)
	TEST_ASSERT_EQUAL(H.wear_mask, mask, "The human could not wear the gas mask.")

	H.set_species("Golem")
	TEST_ASSERT_NULL(H.wear_mask, "a golem kept wearing a normal-cut gas mask")

/// Mouth items need a mouth. Mushroom is the species without one.
/datum/unit_test/set_species/mouth_item_drops_on_mouthless_species/start()
	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human)
	var/obj/item/clothing/mask/cigarette/cig = allocate(/obj/item/clothing/mask/cigarette)

	TEST_ASSERT(cig.goes_in_mouth, "cigarettes no longer go in the mouth, so this test proves nothing")
	TEST_ASSERT(H.hasmouth(), "a human has no mouth")
	H.equip_to_slot(cig, slot_wear_mask)
	TEST_ASSERT_EQUAL(H.wear_mask, cig, "The human could not put a cigarette in their mouth.")

	H.set_species("Mushroom")
	TEST_ASSERT(!H.hasmouth(), "a mushroom person has a mouth")
	TEST_ASSERT_NULL(H.wear_mask, "a mushroom person kept a cigarette in a mouth they do not have")

/// mob_can_equip() builds on the same species rules as fits_species(), so the two
/// must never disagree. This is the drift guard for the shared helpers.
/datum/unit_test/set_species/mob_can_equip_matches_fits_species/start()
	var/mob/living/carbon/human/human = allocate(/mob/living/carbon/human)
	var/mob/living/carbon/human/vox = allocate(/mob/living/carbon/human, run_loc_bottom_left, "Vox")
	var/mob/living/carbon/human/mouthless = allocate(/mob/living/carbon/human, run_loc_bottom_left, "Mushroom")
	var/mob/living/carbon/human/fat = allocate(/mob/living/carbon/human)
	fat.mutations |= M_FAT

	var/obj/item/clothing/under/color/grey/uniform = allocate(/obj/item/clothing/under/color/grey)
	uniform.clothing_flags &= ~ONESIZEFITSALL
	var/obj/item/clothing/mask/breath/vox/vox_mask = allocate(/obj/item/clothing/mask/breath/vox)
	var/obj/item/clothing/mask/cigarette/cig = allocate(/obj/item/clothing/mask/cigarette)
	var/obj/item/clothing/mask/gas/mask = allocate(/obj/item/clothing/mask/gas)

	// Plain, restricted and mouthless species.
	TEST_ASSERT(uniform.fits_species(human, slot_w_uniform), "a plain uniform does not fit a human")
	TEST_ASSERT_EQUAL(uniform.mob_can_equip(human, slot_w_uniform), CAN_EQUIP, "A human cannot put on a plain uniform.")
	TEST_ASSERT(!vox_mask.fits_species(human, slot_wear_mask), "a vox-only mask fits a human")
	TEST_ASSERT_EQUAL(vox_mask.mob_can_equip(human, slot_wear_mask), CANNOT_EQUIP, "A human can put on a vox-only mask.")
	TEST_ASSERT(vox_mask.fits_species(vox, slot_wear_mask), "a vox mask does not fit a vox")
	TEST_ASSERT_EQUAL(vox_mask.mob_can_equip(vox, slot_wear_mask), CAN_EQUIP, "A vox cannot put on a vox mask.")
	TEST_ASSERT(!cig.fits_species(mouthless, slot_wear_mask), "a cigarette fits a mouthless species")
	TEST_ASSERT_EQUAL(cig.mob_can_equip(mouthless, slot_wear_mask), CANNOT_EQUIP, "A mouthless species can put a cigarette in.")

	// Fatness.
	TEST_ASSERT(!uniform.fits_species(fat, slot_w_uniform), "a normal-cut uniform fits a fat human")
	TEST_ASSERT_EQUAL(uniform.mob_can_equip(fat, slot_w_uniform), CANNOT_EQUIP, "A fat human can put on a normal-cut uniform.")

	// A bulky grafted limb is bulky for both checks too.
	var/datum/organ/external/head/head = human.get_organ(LIMB_HEAD)
	head.species = all_species["Golem"]
	var/fits_with_golem_head = mask.fits_species(human, slot_wear_mask)
	var/can_equip_with_golem_head = mask.mob_can_equip(human, slot_wear_mask)
	head.species = null
	TEST_ASSERT(!fits_with_golem_head, "a normal-cut gas mask fits a human with a golem head")
	TEST_ASSERT_EQUAL(can_equip_with_golem_head, CANNOT_EQUIP, "A human with a golem head can put on a normal-cut gas mask.")
	TEST_ASSERT(mask.fits_species(human, slot_wear_mask), "a gas mask does not fit a human whose head is their own again")
	TEST_ASSERT_EQUAL(mask.mob_can_equip(human, slot_wear_mask), CAN_EQUIP, "A human whose head is their own again cannot put on a gas mask.")

/// The issue's leftover fat still slows a species that cannot be fat, because the
/// movement check reads M_FAT directly instead of is_fat() (#15823).
/datum/unit_test/set_species/leftover_fat_does_not_slow_species_that_cannot_be_fat/start()
	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human)
	H.set_species("Slime")
	var/unfat_multiplier = H.movement_tally_multiplier()

	// A slime person cannot be fat, so a left-over mutation must not count.
	H.mutations |= M_FAT
	TEST_ASSERT(!H.is_fat(), "a slime person counts as fat, but slime people cannot be fat")
	TEST_ASSERT_EQUAL(H.movement_tally_multiplier(), unfat_multiplier, "A leftover fat mutation slows a slime person down.")

/// The same leftover mutation is never removed, because the slimming block only
/// runs for CAN_BE_FAT species, so lipozine cannot fix the slime person (#15823).
/datum/unit_test/set_species/leftover_fat_is_removed_on_species_that_cannot_be_fat/start()
	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human)
	H.set_species("Slime")
	H.mutations |= M_FAT

	// Lipozine has brought overeatduration under 100; the next Life() tick should
	// notice and clear the mutation, as it does for a fat-capable species.
	H.overeatduration = 0
	H.handle_chemicals_in_body()
	TEST_ASSERT(!(M_FAT in H.mutations), "a slime person who slimmed down kept the fat mutation")

/// A short stay on a species that cannot be fat must not cure the mutation: it only
/// slims off the normal way, once overeatduration drops below 100 (#15823, #39717).
/datum/unit_test/set_species/leftover_fat_survives_a_short_stay/start()
	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human)
	H.mutations |= M_FAT
	H.overeatduration = 600

	H.set_species("Vox")
	for(var/i in 1 to 3)
		H.handle_chemicals_in_body()
	TEST_ASSERT(M_FAT in H.mutations, "a few seconds as a vox removed the fat mutation")

	H.set_species("Human")
	TEST_ASSERT(M_FAT in H.mutations, "becoming human again removed the fat mutation")
	TEST_ASSERT(H.is_fat(), "a fat human who was briefly a vox is no longer fat")

/// The vessel is filled once, when the mob is made. A species without blood used to
/// keep what the old species had, and health scanners read 100% blood (#35856, #29230).
/datum/unit_test/set_species/blood_follows_species/start()
	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human)
	TEST_ASSERT_EQUAL(H.vessel.get_reagent_amount(BLOOD), 560, "A new human is not full of blood.")

	H.set_species("Plasmaman")
	TEST_ASSERT_EQUAL(H.vessel.get_reagent_amount(BLOOD), 0, "A human who became a plasmaman still has blood.")

	H.set_species("Vox")
	TEST_ASSERT_EQUAL(H.vessel.get_reagent_amount(BLOOD), 560, "A plasmaman who became a vox has the wrong amount of blood.")
	var/datum/reagent/blood/B = get_blood(H.vessel)
	TEST_ASSERT_EQUAL(B.data["blood_colour"], H.species.blood_color, "A plasmaman who became a vox has blood in the wrong colour.")
	TEST_ASSERT_EQUAL(B.data["blood_DNA"], H.dna.unique_enzymes, "A plasmaman who became a vox has somebody else's blood.")

/// Hobos are made as humans first, so insectoid hobos used to bleed red (#31130).
/datum/unit_test/set_species/blood_takes_new_colour/start()
	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human)
	H.vessel.remove_reagent(BLOOD, 200)

	H.set_species("Insectoid")
	var/datum/reagent/blood/B = get_blood(H.vessel)
	TEST_ASSERT_EQUAL(B.data["blood_colour"], INSECT_BLOOD, "A human who became an insectoid has blood in the wrong colour.")
	TEST_ASSERT_EQUAL(H.vessel.get_reagent_amount(BLOOD), 360, "Becoming an insectoid changed the amount of blood in a wounded human.")

/// revive() refills the vessel without going through set_species().
/datum/unit_test/set_species/revive_keeps_bloodless_species_bloodless/start()
	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human, run_loc_bottom_left, "Plasmaman")
	H.revive()
	TEST_ASSERT_EQUAL(H.vessel.get_reagent_amount(BLOOD), 0, "Reviving a plasmaman gave them blood.")

/// A skellington turned into a vox by a virus used to stay a skeleton (#4244).
/datum/unit_test/set_species/species_mutations_leave_with_species/start()
	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human, run_loc_bottom_left, "Skellington")
	H.DeferredSpeciesSetup()
	TEST_ASSERT(M_SKELETON in H.mutations, "a skellington does not have the skeleton mutation, so this test proves nothing")

	H.set_species("Vox")
	H.DeferredSpeciesSetup()
	TEST_ASSERT(!(M_SKELETON in H.mutations), "a skellington who became a vox is still a skeleton")
	TEST_ASSERT(M_BEAK in H.mutations, "a skellington who became a vox did not get a beak")

	H.set_species("Skellington")
	H.DeferredSpeciesSetup()
	TEST_ASSERT(M_SKELETON in H.mutations, "a vox who became a skellington again is not a skeleton")
	TEST_ASSERT(!(M_BEAK in H.mutations), "a vox who became a skellington again kept their beak")

/// Only what the species gave goes away, even when genetics gave the same mutation.
/datum/unit_test/set_species/other_mutations_stay/start()
	var/mob/living/carbon/human/before = allocate(/mob/living/carbon/human)
	before.mutations.Add(M_CLAWS, M_HULK)
	before.set_species("Tajaran")
	before.DeferredSpeciesSetup()
	before.set_species("Human")
	TEST_ASSERT(M_CLAWS in before.mutations, "claws from before becoming a tajaran left with the species")
	TEST_ASSERT(M_HULK in before.mutations, "becoming a tajaran and human again removed the hulk mutation")

	var/mob/living/carbon/human/during = allocate(/mob/living/carbon/human, run_loc_bottom_left, "Tajaran")
	during.DeferredSpeciesSetup()
	during.mutations.Add(M_CLAWS) // The way a gene does it, without checking for one that is there already
	during.set_species("Human")
	TEST_ASSERT(M_CLAWS in during.mutations, "claws gained while a tajaran left with the species")

/// Humans get their teeth when they are made, and so do mushrooms, who are made as
/// humans. They have no mouth to keep them in (#34802).
/datum/unit_test/set_species/teeth_need_a_mouth/start()
	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human)
	var/datum/butchering_product/teeth/T = locate() in H.butchering_drops
	TEST_ASSERT(T?.can_harvest(H), "a human has no teeth to harvest")
	var/teeth = T.amount

	H.set_species("Mushroom")
	TEST_ASSERT(!T.can_harvest(H), "a mushroom person has teeth to harvest")
	H.knock_out_teeth()
	TEST_ASSERT_EQUAL(T.amount, teeth, "Teeth were knocked out of a mushroom person.")

	H.set_species("Human")
	TEST_ASSERT(T.can_harvest(H), "a human who was a mushroom person for a while has no teeth to harvest")
	TEST_ASSERT_EQUAL(T.amount, teeth, "A human who was a mushroom person for a while lost teeth.")
