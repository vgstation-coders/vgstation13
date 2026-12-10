/datum/unit_test/human
	abstract_type = /datum/unit_test/human

/datum/unit_test/human/wear_gloves_with_one_hand/start()
	var/mob/living/carbon/human/test_human = allocate(/mob/living/carbon/human)
	var/obj/item/clothing/gloves/yellow/test_gloves = allocate(/obj/item/clothing/gloves/yellow)

	var/datum/organ/external/organ = test_human.get_organ(LIMB_RIGHT_HAND)
	organ.droplimb(1)
	test_human.equip_to_slot_if_possible(test_gloves, slot_gloves)
	TEST_ASSERT_EQUAL(test_human.gloves, test_gloves, "A human missing a hand could not put on gloves.")

	test_human.drop_from_inventory(test_human.gloves)
	TEST_ASSERT_NULL(test_human.gloves, "the gloves could not be taken off")

	organ = test_human.get_organ(LIMB_RIGHT_ARM)
	organ.droplimb(1)
	test_human.equip_to_slot_if_possible(test_gloves, slot_gloves)
	TEST_ASSERT_EQUAL(test_human.gloves, test_gloves, "A human missing an arm could not put on gloves.")

// you CANNOT handcuff a person without both hands. This tests that
/datum/unit_test/human/handcuff_guy_with_one_hand/start()
	var/turf/centre = locate(100, 100, 1)
	var/mob/living/carbon/human/test_human = allocate(/mob/living/carbon/human, centre)
	var/mob/living/carbon/human/test_shitcurity = allocate(/mob/living/carbon/human, centre)
	var/obj/item/weapon/handcuffs/test_handcuffs = allocate(/obj/item/weapon/handcuffs, centre)

	var/datum/organ/external/organ = test_human.get_organ(LIMB_RIGHT_ARM)
	organ.droplimb(1)

	var/can_handcuff = test_handcuffs.attempt_apply_restraints(test_human, test_shitcurity)

	TEST_ASSERT_EQUAL(can_handcuff, FALSE, "A human with one arm was handcuffed.")

// Heads (and other limbs) must keep a snapshot of their donor species. The
// donor's species datum is hard-deleted after its mob is gone, so a live
// reference would silently turn a preserved vox head into a human head.
/datum/unit_test/human/head_reattach_keeps_species/start()
	var/turf/centre = locate(100, 100, 1)
	var/mob/living/carbon/human/donor = allocate(/mob/living/carbon/human, centre, "Vox")
	var/mob/living/carbon/human/recipient = allocate(/mob/living/carbon/human, centre, "Human")

	var/datum/organ/external/head/donor_head = donor.get_organ(LIMB_HEAD)
	var/icon/expected_icon = donor_head.get_icon("m")

	var/obj/item/organ/external/head/head_item = donor_head.droplimb(TRUE, TRUE, TRUE, FALSE)
	TEST_ASSERT(istype(head_item), "the vox head did not come off")

	// Hard-delete the donor's species datum now instead of waiting for the GC.
	var/datum/species/donor_species = donor.species
	donor.species = null
	donor_species.myhuman = null
	donor_species.Destroy()
	del(donor_species)

	var/datum/organ/external/head/recipient_head = recipient.get_organ(LIMB_HEAD)
	recipient_head.attach(head_item)

	// The attached head must still render with the donor's species icon.
	TEST_ASSERT_EQUAL(icon2base64(recipient_head.get_icon("m")), icon2base64(expected_icon), "A vox head attached to a human does not look like a vox head once the donor's species is gone.")

// A limb reattached to its own body must keep using the body's live species
// datum, so updatespeciescolor() still recolors it.
/datum/unit_test/human/limb_reattach_same_body_uses_live_species/start()
	var/turf/centre = locate(100, 100, 1)
	var/mob/living/carbon/human/vox = allocate(/mob/living/carbon/human, centre, "Vox")

	var/datum/organ/external/l_arm/arm = vox.get_organ(LIMB_LEFT_ARM)
	var/obj/item/organ/external/l_arm/arm_item = arm.droplimb(TRUE, TRUE, TRUE, FALSE)
	TEST_ASSERT(istype(arm_item), "the vox arm did not come off")

	arm.attach(arm_item)

	vox.my_appearance.s_tone = VOXPLUCKED
	vox.update_mutantrace()
	var/icon/expected_arm_icon = icon('icons/mob/human_races/vox/r_voxplucked.dmi', "l_arm")
	TEST_ASSERT_EQUAL(icon2base64(arm.get_icon()), icon2base64(expected_arm_icon), "An arm reattached to its own vox body was not recoloured with the body.")

// Copy() must preserve runtime species changes so cross-species grafts keep
// the donor's damage modifiers, flags and colors.
/datum/unit_test/species_copy_runtime_state/start()
	var/datum/species/test_species = allocate(/datum/species/human)
	test_species.flags |= RAD_GLOW
	test_species.anatomy_flags |= NO_BLOOD
	test_species.chem_flags = 123
	test_species.brute_mod = 0.5
	test_species.burn_mod = 2
	test_species.tox_mod = 3
	test_species.blood_color = "#112233"
	test_species.flesh_color = "#445566"
	test_species.punch_damage = 7
	test_species.max_hurt_damage = 9
	test_species.breath_type = GAS_NITROGEN
	test_species.damage_overlays = list("brute")
	test_species.attack_verb = "claws"
	test_species.fireloss_mult = 1.5
	test_species.default_language = LANGUAGE_VOX

	var/datum/species/test_copy = test_species.Copy()
	allocated += test_copy // Made by Copy(), not allocate()d
	TEST_ASSERT(test_copy.flags & RAD_GLOW, "Copy() lost a flag")
	TEST_ASSERT(test_copy.anatomy_flags & NO_BLOOD, "Copy() lost an anatomy flag")
	TEST_ASSERT_EQUAL(test_copy.chem_flags, 123, "Copy() lost chem_flags.")
	TEST_ASSERT_EQUAL(test_copy.brute_mod, 0.5, "Copy() lost brute_mod.")
	TEST_ASSERT_EQUAL(test_copy.burn_mod, 2, "Copy() lost burn_mod.")
	TEST_ASSERT_EQUAL(test_copy.tox_mod, 3, "Copy() lost tox_mod.")
	TEST_ASSERT_EQUAL(test_copy.blood_color, "#112233", "Copy() lost blood_color.")
	TEST_ASSERT_EQUAL(test_copy.flesh_color, "#445566", "Copy() lost flesh_color.")
	TEST_ASSERT_EQUAL(test_copy.punch_damage, 7, "Copy() lost punch_damage.")
	TEST_ASSERT_EQUAL(test_copy.max_hurt_damage, 9, "Copy() lost max_hurt_damage.")
	TEST_ASSERT_EQUAL(test_copy.breath_type, GAS_NITROGEN, "Copy() lost breath_type.")
	TEST_ASSERT_EQUAL(length(test_copy.damage_overlays), 1, "Copy() lost damage_overlays.")
	TEST_ASSERT_EQUAL(test_copy.damage_overlays[1], "brute", "Copy() lost damage_overlays.")
	TEST_ASSERT_EQUAL(test_copy.attack_verb, "claws", "Copy() lost attack_verb.")
	TEST_ASSERT_EQUAL(test_copy.fireloss_mult, 1.5, "Copy() lost fireloss_mult.")
	TEST_ASSERT_EQUAL(test_copy.default_language, LANGUAGE_VOX, "Copy() lost default_language.")

// A splash only cleans the items in the hands it reaches. A feet-only splash
// must not unglue a held item, but washing the hands or the whole body must.
/datum/unit_test/human/clean_act_held_items_respect_zones/start()
	var/turf/centre = locate(100, 100, 1)
	var/mob/living/carbon/human/test_human = allocate(/mob/living/carbon/human, centre)
	var/obj/item/weapon/pen/test_pen = allocate(/obj/item/weapon/pen, centre)
	TEST_ASSERT(test_human.put_in_l_hand(test_pen), "the human could not pick up the pen")

	test_pen.glue_act(1 SECONDS, GLUE_STATE_TEMP)
	TEST_ASSERT_EQUAL(test_pen.cant_drop, TRUE, "Glue did not stick the pen to the hand.")

	test_human.clean_act(CLEANLINESS_WATER, list(LIMB_LEFT_FOOT))
	TEST_ASSERT_EQUAL(test_pen.cant_drop, TRUE, "Splashing the feet unglued a pen held in the hand.")

	test_human.clean_act(CLEANLINESS_WATER, list(LIMB_LEFT_HAND))
	TEST_ASSERT_EQUAL(test_pen.cant_drop, FALSE, "Splashing the hand did not unglue the pen it holds.")

	test_pen.glue_act(1 SECONDS, GLUE_STATE_TEMP)
	TEST_ASSERT_EQUAL(test_pen.cant_drop, TRUE, "Glue did not stick the pen to the hand again.")

	test_human.clean_act(CLEANLINESS_WATER, ALL_LIMBS)
	TEST_ASSERT_EQUAL(test_pen.cant_drop, FALSE, "Splashing the whole body did not unglue the held pen.")

// A splash must also clean the worn items it reaches when they cover nothing the
// splash can match. Items that cover no body part at all (body_parts_covered == 0,
// or only flags like HIDETAIL) are cleaned by the slot they are worn in: headwear
// by a head splash, gloves by a hand splash, a suit or uniform by a torso splash.
// Water splashed right at them used to leave them glued. A suit that covers some
// other body part is still left alone by a splash that does not reach it.
/datum/unit_test/human/clean_act_uncovered_worn_items/start()
	var/turf/centre = locate(100, 100, 1)
	var/mob/living/carbon/human/test_human = allocate(/mob/living/carbon/human, centre)
	var/obj/item/clothing/head/kitty/test_ears = allocate(/obj/item/clothing/head/kitty, centre)			//HIDETAIL, no HEAD/FACE bit
	var/obj/item/clothing/suit/suspenders/test_suspenders = allocate(/obj/item/clothing/suit/suspenders, centre)	//body_parts_covered = 0
	var/obj/item/clothing/under/swimsuit/black/test_swimsuit = allocate(/obj/item/clothing/under/swimsuit/black, centre)	//body_parts_covered = 0
	var/obj/item/clothing/suit/red_suit/test_sleeves = allocate(/obj/item/clothing/suit/red_suit, centre)		//body_parts_covered = 0, made arms-only below

	// Body-part flags: an arms-only suit covers ARMS, which is in FULL_BODY.
	test_sleeves.body_parts_covered = ARMS

	TEST_ASSERT(test_human.equip_to_slot_if_possible(test_ears, slot_head), "the human could not put on the kitty ears")
	TEST_ASSERT(test_human.equip_to_slot_if_possible(test_suspenders, slot_wear_suit), "the human could not put on the suspenders")
	TEST_ASSERT(test_human.equip_to_slot_if_possible(test_swimsuit, slot_w_uniform), "the human could not put on the swimsuit")

	// The items must cover what the comments above say, or this test proves nothing.
	TEST_ASSERT_EQUAL(test_ears.body_parts_covered, HIDETAIL, "The kitty ears no longer cover only HIDETAIL.")
	TEST_ASSERT_EQUAL(test_suspenders.body_parts_covered, 0, "The suspenders now cover a body part.")
	TEST_ASSERT_EQUAL(test_swimsuit.body_parts_covered, 0, "The swimsuit now covers a body part.")

	// Headwear that only covers hair, splashed at the head.
	test_ears.glue_act(1 SECONDS, GLUE_STATE_TEMP)
	TEST_ASSERT_EQUAL(test_ears.canremove, FALSE, "Glue did not stick the kitty ears on.")
	test_human.clean_act(CLEANLINESS_WATER, list(LIMB_HEAD))
	TEST_ASSERT_EQUAL(test_ears.canremove, TRUE, "Splashing the head did not unglue headwear that covers no body part.")

	// A suit with no coverage, splashed at the chest.
	test_suspenders.glue_act(1 SECONDS, GLUE_STATE_TEMP)
	TEST_ASSERT_EQUAL(test_suspenders.canremove, FALSE, "Glue did not stick the suspenders on.")
	test_human.clean_act(CLEANLINESS_WATER, list(LIMB_CHEST))
	TEST_ASSERT_EQUAL(test_suspenders.canremove, TRUE, "Splashing the chest did not unglue a suit that covers no body part.")

	// A uniform with no coverage, splashed at the groin.
	test_swimsuit.glue_act(1 SECONDS, GLUE_STATE_TEMP)
	TEST_ASSERT_EQUAL(test_swimsuit.canremove, FALSE, "Glue did not stick the swimsuit on.")
	test_human.clean_act(CLEANLINESS_WATER, list(LIMB_GROIN))
	TEST_ASSERT_EQUAL(test_swimsuit.canremove, TRUE, "Splashing the groin did not unglue a uniform that covers no body part.")

	// A suit that does cover a body part keeps the old rule: an arms-only suit is
	// not cleaned by a chest-only splash, because the chest is not what it covers.
	test_human.drop_from_inventory(test_suspenders)
	TEST_ASSERT_NULL(test_human.wear_suit, "the suspenders could not be taken off")
	TEST_ASSERT(test_human.equip_to_slot_if_possible(test_sleeves, slot_wear_suit, TRUE), "the human could not put on the arms-only suit")
	test_sleeves.glue_act(1 SECONDS, GLUE_STATE_TEMP)
	TEST_ASSERT_EQUAL(test_sleeves.canremove, FALSE, "Glue did not stick the arms-only suit on.")
	test_human.clean_act(CLEANLINESS_WATER, list(LIMB_CHEST))
	TEST_ASSERT_EQUAL(test_sleeves.canremove, FALSE, "Splashing the chest unglued a suit that only covers the arms.")

// A same-species graft must keep the donor's snapshot after being removed and
// reattached: the recipient's DNA is not proof that the limb came from it.
/datum/unit_test/human/limb_regraft_keeps_donor_species/start()
	var/turf/centre = locate(100, 100, 1)
	var/mob/living/carbon/human/donor = allocate(/mob/living/carbon/human, centre, "Vox")
	var/mob/living/carbon/human/recipient = allocate(/mob/living/carbon/human, centre, "Vox")

	// A body created without a name gets its DNA from a random first name, so
	// the donor and the recipient could occasionally roll the same name and end
	// up with identical unique_enzymes, which attach() treats as the same body.
	// Name them explicitly so the graft always has two distinct bodies.
	donor.real_name = "Donor Vox"
	donor.dna.ready_dna(donor)
	recipient.real_name = "Recipient Vox"
	recipient.dna.ready_dna(recipient)

	donor.my_appearance.s_tone = VOXEMERALD
	donor.update_mutantrace()
	recipient.my_appearance.s_tone = VOXAZURE
	recipient.update_mutantrace()

	var/datum/organ/external/l_arm/donor_arm = donor.get_organ(LIMB_LEFT_ARM)
	var/obj/item/organ/external/l_arm/arm_item = donor_arm.droplimb(TRUE, TRUE, TRUE, FALSE)
	TEST_ASSERT(istype(arm_item), "the donor's arm did not come off")

	var/datum/organ/external/l_arm/recipient_arm = recipient.get_organ(LIMB_LEFT_ARM)
	recipient_arm.attach(arm_item)

	// Remove it from the recipient and put it back. This regraft used to make
	// the limb adopt the recipient's colours.
	var/obj/item/organ/external/l_arm/regraft_item = recipient_arm.droplimb(TRUE, TRUE, TRUE, FALSE)
	TEST_ASSERT(istype(regraft_item), "the grafted arm did not come off again")
	recipient_arm.attach(regraft_item)

	var/icon/expected = icon('icons/mob/human_races/vox/r_voxemrl.dmi', "l_arm")
	TEST_ASSERT_EQUAL(icon2base64(recipient_arm.get_icon()), icon2base64(expected), "A regrafted vox arm took the recipient's colours instead of keeping the donor's.")
