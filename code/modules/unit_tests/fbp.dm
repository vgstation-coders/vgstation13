// Full Body Prosthesis mechanics.

/datum/unit_test/fbp
	var/turf/test_turf

/datum/unit_test/fbp/start()
	return

/datum/unit_test/fbp/New()
	..()
	test_turf = locate(2, 2, 1)

/datum/unit_test/fbp/proc/make_fbp()
	var/mob/living/carbon/human/H = new(test_turf)
	for(var/datum/organ/external/O in H.organs)
		O.robotize(FALSE)
	H.make_full_body_prosthetic()
	return H

/datum/unit_test/fbp/proc/give_identity(var/mob/living/carbon/human/H)
	H.ckey = "fbp_test"
	var/datum/mind/M = new /datum/mind(H.ckey)
	M.current = H
	H.mind = M
	return M

// The spawn conversion must leave every external part robotic, install the
// robotic internals and use the cell heart.
/datum/unit_test/fbp/setup_organs/start()
	var/mob/living/carbon/human/H = make_fbp()

	for(var/datum/organ/external/O in H.organs)
		if(O.cosmetic_only)
			continue
		ASSERT(O.is_robotic())

	assert_eq(H.is_full_body_prosthetic(), TRUE)
	assert_eq(istype(H.get_heart(), /datum/organ/internal/heart/cell), TRUE)
	assert_eq(H.get_lungs().robotic, 2)
	assert_eq(H.get_kidneys().robotic, 2)
	assert_eq(H.get_liver().robotic, 2)
	assert_eq(H.internal_organs_by_name["eyes"].robotic, 2)
	// The brain stays organic for a character-setup FBP.
	assert_eq(H.has_organic_organ(), TRUE)
	ASSERT(istype(H.internal_organs_by_name["brain"], /datum/organ/internal/brain))
	assert_eq(istype(H.internal_organs_by_name["brain"], /datum/organ/internal/brain/posibrain), FALSE)

	qdel(H)

// Only species with robotic body sprites may use the full conversion; single
// robotic limbs keep working for everyone.
/datum/unit_test/fbp/species_gate/start()
	var/mob/living/carbon/human/H = new(test_turf, "Human")
	ASSERT(H.can_be_full_body_prosthetic_species())
	qdel(H)

	var/mob/living/carbon/human/U = new(test_turf, "Unathi")
	var/mob/living/carbon/human/surgeon = new(test_turf)
	assert_eq(U.can_be_full_body_prosthetic_species(), FALSE)

	var/datum/surgery_step/limb/robotize/step = new()
	var/datum/organ/external/chest = U.get_organ(LIMB_CHEST)
	chest.open = 2
	assert_eq(step.can_use(surgeon, U, LIMB_CHEST, new /obj/item/stack/cable_coil()), 0)
	ASSERT(chest.is_organic())

	var/datum/organ/external/arm = U.get_organ(LIMB_RIGHT_ARM)
	arm.open = 1
	step.end_step(surgeon, U, LIMB_RIGHT_ARM, new /obj/item/stack/cable_coil())
	ASSERT(arm.is_robotic())

	qdel(U)
	qdel(surgeon)

// No breathing, but vacuum pressure still hurts like it does for a human.
/datum/unit_test/fbp/vacuum_pressure/start()
	var/mob/living/carbon/human/H = make_fbp()
	H.forceMove(test_turf)

	assert_eq(H.needs_to_breathe(), FALSE)

	var/datum/gas_mixture/vacuum = new()
	vacuum.volume = CELL_VOLUME
	vacuum.temperature = T20C
	vacuum.update_values()
	var/brute_before = H.getBruteLoss()
	H.handle_environment(vacuum)
	ASSERT(H.getBruteLoss() > brute_before)

	qdel(H)

// Robotic damage must count toward health for an FBP, or it is unkillable.
/datum/unit_test/fbp/damage_counts/start()
	var/mob/living/carbon/human/H = make_fbp()
	var/health_before = H.health

	H.apply_damage(40, BRUTE, LIMB_CHEST)
	H.updatehealth()
	ASSERT(H.health < health_before)

	H.apply_damage(2000, BURN, LIMB_CHEST)
	H.updatehealth()
	assert_eq(H.stat, DEAD)
	assert_eq((M_HUSK in H.mutations), FALSE)

	qdel(H)

// A single robotic limb on an organic human keeps the old health accounting.
/datum/unit_test/fbp/partial_prosthetic_health_unchanged/start()
	var/mob/living/carbon/human/H = new(test_turf)
	var/datum/organ/external/arm = H.get_organ(LIMB_RIGHT_ARM)
	arm.robotize(FALSE)
	var/health_before = H.health

	H.apply_damage(25, BRUTE, LIMB_RIGHT_ARM)
	H.updatehealth()
	assert_eq(H.health, health_before)

	qdel(H)

/datum/unit_test/fbp/no_ingest_or_disease/start()
	var/mob/living/carbon/human/H = make_fbp()

	assert_eq(H.chem_flag_blocked(NO_EAT), TRUE)
	assert_eq(H.chem_flag_blocked(NO_INJECT), TRUE)
	assert_eq(H.chem_flag_blocked(NO_DRINK), TRUE)
	assert_eq(H.can_be_infected(), FALSE)
	assert_eq(H.feels_pain(), FALSE)

	qdel(H)

// The recharging station must charge the heart cell without feeding the FBP
// to the borg converter.
/datum/unit_test/fbp/recharge_station/start()
	var/mob/living/carbon/human/H = make_fbp()
	var/obj/machinery/recharge_station/station = new(test_turf)
	station.autoborger = TRUE
	station.occupant = H

	var/obj/item/weapon/cell/cell = H.get_cell()
	ASSERT(istype(cell))
	cell.charge = 0
	station.charge_cell(cell)
	ASSERT(cell.charge > 0)

	station.do_autoborg()
	assert_eq(station.is_borging, FALSE)
	assert_eq(ishuman(H), TRUE)
	assert_eq(H.is_full_body_prosthetic(), TRUE)

	qdel(station)
	qdel(H)

// A severity-1 EMP briefly paralyses the platform and drains the cell.
/datum/unit_test/fbp/emp_shutdown/start()
	var/mob/living/carbon/human/H = make_fbp()
	var/obj/item/weapon/cell/cell = H.get_cell()
	cell.charge = cell.maxcharge

	H.emp_act(1)
	ASSERT(H.paralysis > 0)
	ASSERT(cell.charge < cell.maxcharge)

	qdel(H)

// Defibrillation gates on a present brain and a heart; both exist.
/datum/unit_test/fbp/defib_gates/start()
	var/mob/living/carbon/human/H = make_fbp()

	assert_eq(H.has_brain(), 1)
	assert_eq(H.has_attached_brain(), 1)
	ASSERT(istype(H.get_heart(), /datum/organ/internal/heart/cell))

	qdel(H)

// Decapitation moves the mind into the dropped head with the brain.
/datum/unit_test/fbp/decap_moves_mind/start()
	var/mob/living/carbon/human/H = new(test_turf)
	var/datum/mind/M = give_identity(H)

	var/datum/organ/external/head/head_organ = H.get_organ(LIMB_HEAD)
	var/obj/item/organ/external/head/head_item = head_organ.droplimb(TRUE, TRUE, TRUE, FALSE)

	ASSERT(istype(head_item))
	ASSERT(head_item.brainmob)
	assert_eq(head_item.brainmob.mind, M)
	assert_eq(M.current, head_item.brainmob)

	qdel(H)

// A posibrain can stand in for the brain organ, including in a fully
// mechanical body.
/datum/unit_test/fbp/posibrain_brain/start()
	var/mob/living/carbon/human/H = make_fbp()
	give_identity(H)
	H.replace_internal_organ("brain", /datum/organ/internal/brain/posibrain)

	ASSERT(istype(H.internal_organs_by_name["brain"], /datum/organ/internal/brain/posibrain))
	assert_eq(H.has_brain(), 1)
	assert_eq(H.has_attached_brain(), 1)
	assert_eq(H.has_organic_organ(), FALSE)
	assert_eq(H.is_full_body_prosthetic(), TRUE)
	assert_eq(H.get_cloning_dna_source(), null)

	H.give_fbp_backup_dna()
	var/datum/dna/backup = H.get_cloning_dna_source()
	ASSERT(backup)
	assert_eq(backup.real_name, H.dna.real_name)

	qdel(H)

// The robotize surgery replaces one limb in place.
/datum/unit_test/fbp/robotize_surgery/start()
	var/mob/living/carbon/human/H = new(test_turf)
	var/datum/organ/external/arm = H.get_organ(LIMB_RIGHT_ARM)
	arm.open = 1

	var/datum/surgery_step/limb/robotize/step = new()
	step.end_step(H, H, LIMB_RIGHT_ARM, new /obj/item/stack/cable_coil())
	ASSERT(arm.is_robotic())
	ASSERT(!arm.is_organic())

	qdel(H)

// A robot head attached to a body hands its stored identity to the body.
/datum/unit_test/fbp/attach_robot_head_identity/start()
	var/mob/living/carbon/human/H = new(test_turf)
	var/datum/mind/M = give_identity(H)
	var/datum/organ/external/head/head_organ = H.get_organ(LIMB_HEAD)
	head_organ.status |= ORGAN_ATTACHABLE
	H.op_stage.head_reattach = 4

	var/obj/item/robot_parts/head/part = new(test_turf)
	part.brainmob = new /mob/living/carbon/brain(part)
	part.brainmob.mind = M

	var/datum/surgery_step/head/attach_robot/step = new()
	step.end_step(H, H, LIMB_HEAD, part)
	assert_eq(M.current, H)

	qdel(part)
	qdel(H)

// Cloning a fully mechanical body needs a matching disk; the clone itself is
// an ordinary organic human.
/datum/unit_test/fbp/cloning/start()
	var/mob/living/carbon/human/H = make_fbp()
	var/datum/mind/M = give_identity(H)
	H.replace_internal_organ("brain", /datum/organ/internal/brain/posibrain)

	assert_eq(H.get_cloning_dna_source(), null)

	H.give_fbp_backup_dna()
	var/datum/dna/backup = H.get_cloning_dna_source()
	ASSERT(backup)

	var/obj/machinery/cloning/clonepod/pod = new(test_turf)
	var/datum/dna2/record/R = new /datum/dna2/record()
	R.dna = backup.Clone()
	R.name = H.real_name
	R.ckey = H.ckey
	R.id = copytext(md5(H.real_name), 2, 6)
	R.types = DNA2_BUF_UI|DNA2_BUF_UE|DNA2_BUF_SE
	R.mind = "\ref[M]"

	var/mob/living/carbon/human/clone = pod.growclone(R, null, TRUE, TRUE, TRUE)
	ASSERT(clone)
	assert_eq(ishuman(clone), TRUE)
	assert_eq(clone.is_full_body_prosthetic(), FALSE)
	assert_eq(clone.has_organic_organ(), TRUE)

	qdel(clone)
	qdel(pod)
	qdel(H)
