// Full Body Prosthesis mechanics.

/datum/unit_test/fbp
	var/turf/test_turf

/datum/unit_test/fbp/start()
	return

/datum/unit_test/fbp/New()
	..()
	test_turf = locate(2, 2, 1)

/datum/unit_test/fbp/proc/prefs_for_species(var/species_name)
	var/datum/preferences/P = new()
	var/datum/preference_setting/string/species/S = new(P)
	P.preference_settings_character[/datum/preference_setting/string/species] = S
	S.setting = species_name
	return P

/datum/unit_test/fbp/proc/make_fbp(var/species_name = "Human")
	var/mob/living/carbon/human/H = new(test_turf, species_name)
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
	assert_eq(H.paralysis, 3) //Life ticks; a few seconds, not a minute.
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

// Robotizing must not hijack a routine cable-coil surgery step (clamp bleeders)
// on an open organic chest.
/datum/unit_test/fbp/robotize_does_not_hijack/start()
	var/mob/living/carbon/human/H = new(test_turf)
	var/mob/living/carbon/human/surgeon = new(test_turf)
	var/datum/organ/external/chest = H.get_organ(LIMB_CHEST)
	chest.open = 1
	chest.status |= ORGAN_BLEEDING
	H.sleeping = 1

	var/obj/item/stack/cable_coil/cable = new(test_turf)
	var/datum/surgery_step/chosen
	for(var/datum/surgery_step/S in surgery_steps)
		if(S.tool_quality(cable, surgeon) && S.can_use(surgeon, H, LIMB_CHEST, cable) && S.is_valid_mutantrace(H))
			chosen = S
			break

	ASSERT(chosen)
	ASSERT(chosen.type == /datum/surgery_step/generic/clamp_bleeders)

	qdel(cable)
	qdel(H)
	qdel(surgeon)

// The robotize surgery replaces one limb in place.
/datum/unit_test/fbp/robotize_surgery/start()
	var/mob/living/carbon/human/H = new(test_turf)
	var/datum/organ/external/arm = H.get_organ(LIMB_RIGHT_ARM)
	arm.open = 1

	var/datum/surgery_step/limb/robotize/step = new()
	var/obj/item/robot_parts/r_arm/part = new(test_turf)
	ASSERT(step.can_use(H, H, LIMB_RIGHT_ARM, part))
	step.end_step(H, H, LIMB_RIGHT_ARM, part)
	ASSERT(arm.is_robotic())
	ASSERT(!arm.is_organic())

	qdel(step)
	qdel(H)

// Lesser Form refuses an FBP changeling without spending chemicals.
/datum/unit_test/fbp/lesser_form_blocked/start()
	var/mob/living/carbon/human/H = make_fbp()
	give_identity(H)
	var/datum/role/changeling/C = new(H.mind, null, null, TRUE)
	C.chem_charges = 100

	var/spell/changeling/lesserform/S = new()
	var/chem_before = C.chem_charges
	ASSERT(!S.cast_check(TRUE, H))
	assert_eq(C.chem_charges, chem_before)
	ASSERT(ishuman(H))

	qdel(S)
	qdel(C)
	qdel(H)

// Transform refuses a different species for an FBP, and copies same-species
// DNA cosmetically without rebuilding the body.
/datum/unit_test/fbp/transform_species_gate/start()
	var/mob/living/carbon/human/H = make_fbp()
	var/datum/dna/other = H.dna.Clone()
	other.species = "Unathi"
	other.real_name = "Other Species"

	var/spell/changeling/transform/S = new()
	var/datum/dna/original_dna = H.dna
	var/original_name = H.real_name
	ASSERT(!S.can_assume_dna(H, other))
	assert_eq(H.dna, original_dna)
	assert_eq(H.real_name, original_name)

	var/datum/dna/same = H.dna.Clone()
	same.real_name = "Same Species"
	ASSERT(S.can_assume_dna(H, same))
	ASSERT(S.apply_transform(H, same))
	assert_eq(H.real_name, "Same Species")
	ASSERT(H.is_full_body_prosthetic())

	qdel(S)
	qdel(H)

// Horror Form refuses an FBP with no partial state or chem cost.
/datum/unit_test/fbp/horrorform_blocked/start()
	var/mob/living/carbon/human/H = make_fbp()
	give_identity(H)
	var/datum/role/changeling/C = new(H.mind, null, null, TRUE)
	C.chem_charges = 100
	C.absorbedcount = 1

	var/spell/changeling/horrorform/S = new()
	var/health_before = H.maxHealth
	var/name_before = H.real_name
	ASSERT(!S.cast_check(TRUE, H))
	assert_eq(H.maxHealth, health_before)
	assert_eq(H.real_name, name_before)
	assert_eq(C.chem_charges, 100)

	qdel(S)
	qdel(C)
	qdel(H)

// Shapeshift refuses an FBP.
/datum/unit_test/fbp/shapeshift_blocked/start()
	var/mob/living/carbon/human/H = make_fbp()
	var/spell/shapeshift/S = new()
	ASSERT(!S.cast_check(TRUE, H))
	assert_eq(H.species.name, "Human")

	qdel(S)
	qdel(H)

// A jungle-fever monkey bite skips an FBP instead of dereferencing a null
// monkeyize() result.
/datum/unit_test/fbp/jungle_fever_bite/start()
	var/mob/living/carbon/human/H = make_fbp()
	var/mob/living/carbon/monkey/M = new(test_turf)
	M.viruses += new /datum/disease/jungle_fever

	M.after_unarmed_attack(H, 1, BRUTE, H.get_organ(LIMB_HEAD), 0)
	ASSERT(ishuman(H))
	assert_eq(H.viruses.len, 0)

	qdel(M)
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

// Vox cannot become an FBP, through prefs or through core robotize surgery.
/datum/unit_test/fbp/vox_cannot_fbp/start()
	var/mob/living/carbon/human/V = new(test_turf, "Vox")
	assert_eq(V.can_be_full_body_prosthetic_species(), FALSE)

	// Stale prefs are normalized at spawn.
	for(var/datum/organ/external/O in V.organs)
		O.robotize(FALSE)
	V.normalize_fbp_organs()
	for(var/name in list(LIMB_CHEST, LIMB_GROIN, LIMB_HEAD))
		ASSERT(V.get_organ(name).is_organic())
	assert_eq(V.is_full_body_prosthetic(), FALSE)

	// The core robotize step does not match.
	var/mob/living/carbon/human/surgeon = new(test_turf)
	var/datum/surgery_step/limb/robotize/step = new()
	var/obj/item/robot_parts/chest/part = new(test_turf)
	var/datum/organ/external/chest = V.get_organ(LIMB_CHEST)
	chest.open = 1
	assert_eq(step.can_use(surgeon, V, LIMB_CHEST, part), 0)

	qdel(part)
	qdel(step)
	qdel(surgeon)
	qdel(V)

// An organic head with a robotic chest/groin is a normal human with a large
// prosthesis: organic internals, breathing, blood and no FBP rules.
/datum/unit_test/fbp/mixed_core_not_fbp/start()
	var/mob/living/carbon/human/H = new(test_turf)
	H.get_organ(LIMB_CHEST).robotize(FALSE)
	H.get_organ(LIMB_GROIN).robotize(FALSE)

	assert_eq(H.is_full_body_prosthetic(), FALSE)
	assert_eq(istype(H.get_heart(), /datum/organ/internal/heart/cell), FALSE)
	assert_eq(H.needs_to_breathe(), TRUE)
	ASSERT(H.vessel.get_reagent_amount(BLOOD) > 0)
	ASSERT(H.counts_robotic_damage())

	var/health_before = H.health
	H.apply_damage(40, BRUTE, LIMB_CHEST)
	H.updatehealth()
	ASSERT(H.health < health_before)

	qdel(H)

// The shortcut and the core rows round-trip through the same organ_data keys.
/datum/unit_test/fbp/full_body_toggle_roundtrip/start()
	var/datum/preferences/P = new()
	P.set_fbp_organ_data(TRUE)
	ASSERT(P.is_full_body_prosthesis_pref())
	for(var/name in list(
		LIMB_LEFT_ARM, LIMB_RIGHT_ARM, LIMB_LEFT_HAND, LIMB_RIGHT_HAND,
		LIMB_LEFT_LEG, LIMB_RIGHT_LEG, LIMB_LEFT_FOOT, LIMB_RIGHT_FOOT,
		LIMB_CHEST, LIMB_GROIN, LIMB_HEAD,
	))
		assert_eq(P.organ_data[name], "cyborg")

	P.set_fbp_organ_data(FALSE)
	assert_eq(P.is_full_body_prosthesis_pref(), FALSE)
	assert_eq(P.organ_data[LIMB_CHEST], null)
	assert_eq(P.organ_data[LIMB_GROIN], null)
	assert_eq(P.organ_data[LIMB_HEAD], null)

	qdel(P)

// Setting every part through the pref keys produces the same FBP as the
// shortcut.
/datum/unit_test/fbp/pref_keys_make_fbp/start()
	var/datum/preferences/P = new()
	P.set_fbp_organ_data(TRUE)
	var/mob/living/carbon/human/H = new(test_turf)
	for(var/name in list(
		LIMB_LEFT_ARM, LIMB_RIGHT_ARM, LIMB_LEFT_HAND, LIMB_RIGHT_HAND,
		LIMB_LEFT_LEG, LIMB_RIGHT_LEG, LIMB_LEFT_FOOT, LIMB_RIGHT_FOOT,
		LIMB_CHEST, LIMB_GROIN, LIMB_HEAD,
	))
		if(P.organ_data[name] == "cyborg")
			H.get_organ(name).robotize(FALSE)
	H.make_full_body_prosthetic()

	ASSERT(H.is_full_body_prosthetic())
	assert_eq(istype(H.get_heart(), /datum/organ/internal/heart/cell), TRUE)

	qdel(H)
	qdel(P)

// Core parts only accept Normal/Prosthesis; disallowed values sanitize to
// null instead of amputating a chest or peg-leg'ing a head.
/datum/unit_test/fbp/core_values_sanitize/start()
	var/datum/preferences/P = new()
	var/datum/preference_setting/enum/organ_data/limb_chest/chest = new(P)
	var/datum/preference_setting/enum/organ_data/limb_groin/groin = new(P)
	var/datum/preference_setting/enum/organ_data/limb_head/head = new(P)

	for(var/datum/preference_setting/enum/organ_data/setting in list(chest, groin, head))
		for(var/bad in list("amputated", "peg"))
			setting.setting = setting.sanitize_setting(bad)
			assert_eq(setting.setting, null)
			assert_eq(P.organ_data[setting.sql_name], null)

	var/mob/living/carbon/human/H = new(test_turf)
	for(var/name in list(LIMB_CHEST, LIMB_GROIN, LIMB_HEAD))
		var/datum/organ/external/O = H.get_organ(name)
		ASSERT(O.is_organic())

	qdel(chest)
	qdel(groin)
	qdel(head)
	qdel(H)
	qdel(P)

// A non-gated species cannot set the core through the shortcut or the rows,
// and a core row rejects an invalid state for a Human.
/datum/unit_test/fbp/non_gated_core_rows/start()
	var/datum/preferences/P = prefs_for_species("Vox")
	ASSERT(!P.set_full_body_prosthesis(TRUE))
	assert_eq(P.organ_data[LIMB_CHEST], null)
	assert_eq(P.organ_data[LIMB_GROIN], null)
	assert_eq(P.organ_data[LIMB_HEAD], null)
	assert_eq(P.organ_data[LIMB_LEFT_ARM], null)

	var/datum/preferences_subsection/limbs/L = new(P)
	ASSERT(!L.handle_input(null, list("target_limb" = "Chest", "target_state" = "Prosthesis")))
	assert_eq(P.organ_data[LIMB_CHEST], null)
	qdel(L)
	qdel(P)

	var/datum/preferences/H = prefs_for_species("Human")
	var/datum/preferences_subsection/limbs/HL = new(H)
	ASSERT(!HL.handle_input(null, list("target_limb" = "Chest", "target_state" = "Amputated")))
	assert_eq(H.organ_data[LIMB_CHEST], null)
	qdel(HL)
	qdel(H)

// Body-changing mutations are stripped, including ones added directly.
/datum/unit_test/fbp/body_mutations_blocked/start()
	var/mob/living/carbon/human/H = make_fbp()
	H.mutations.Add(M_HULK, M_FAT, M_SKELETON, M_BEAK, M_TALONS, M_CLAWS)
	H.update_mutations()

	for(var/mutation in list(M_HULK, M_FAT, M_SKELETON, M_BEAK, M_TALONS, M_CLAWS))
		ASSERT(!(mutation in H.mutations))

	qdel(H)

// Species changes, monkeyization and humanization are refused.
/datum/unit_test/fbp/transformations_blocked/start()
	var/mob/living/carbon/human/H = make_fbp()

	assert_eq(H.set_species("Unathi"), FALSE)
	assert_eq(H.species.name, "Human")

	H.monkeyize()
	assert_eq(ishuman(H), TRUE)

	H.Humanize()
	assert_eq(ishuman(H), TRUE)

	qdel(H)

// Genetics works while an organic organ remains, and is refused once nothing
// organic is left.
/datum/unit_test/fbp/genetics_gate/start()
	var/mob/living/carbon/human/surgeon = new(test_turf)
	var/mob/living/carbon/human/organic_brain = make_fbp()
	var/obj/machinery/dna_scannernew/scanner = new(test_turf)
	ASSERT(scanner.put_in(organic_brain, surgeon))
	scanner.go_out()
	qdel(scanner)
	qdel(organic_brain)

	var/mob/living/carbon/human/mechanical = make_fbp()
	mechanical.replace_internal_organ("brain", /datum/organ/internal/brain/posibrain)
	assert_eq(mechanical.has_organic_organ(), FALSE)
	var/obj/machinery/dna_scannernew/refusing_scanner = new(test_turf)
	assert_eq(refusing_scanner.put_in(mechanical, surgeon), FALSE)
	qdel(refusing_scanner)

	var/original_name = mechanical.real_name
	var/obj/item/weapon/dnainjector/injector = new(test_turf)
	injector.inject(mechanical, surgeon)
	assert_eq(mechanical.real_name, original_name)

	qdel(injector)
	qdel(mechanical)
	qdel(surgeon)

// Facehuggers bounce off a completely metal body.
/datum/unit_test/fbp/facehugger_blocked/start()
	var/mob/living/carbon/human/H = make_fbp()
	var/obj/item/clothing/mask/facehugger/hugger = new(test_turf)
	assert_eq(hugger.Attach(H), FALSE)
	assert_eq((H.status_flags & XENO_HOST), 0)

	qdel(hugger)
	qdel(H)

// Stale FBP prefs on a non-gated species must not leave a robotic core.
/datum/unit_test/fbp/non_gated_species_normalized/start()
	var/mob/living/carbon/human/U = new(test_turf, "Unathi")
	for(var/datum/organ/external/O in U.organs)
		O.robotize(FALSE)
	U.normalize_fbp_organs()

	for(var/name in list(LIMB_CHEST, LIMB_GROIN, LIMB_HEAD))
		ASSERT(U.get_organ(name).is_organic())
	assert_eq(U.is_full_body_prosthetic(), FALSE)

	qdel(U)

// A surgery-converted FBP keeps its organic heart; a strong EMP must not
// assume a cell heart.
/datum/unit_test/fbp/surgery_converted_emp/start()
	var/mob/living/carbon/human/H = new(test_turf)
	for(var/datum/organ/external/O in H.organs)
		O.robotize(FALSE)
	H.refresh_full_body_prosthesis()
	ASSERT(H.is_full_body_prosthetic())
	ASSERT(H.get_cell() == null)

	H.emp_act(1)
	ASSERT(H.paralysis > 0)

	qdel(H)

// A robotic head still draws the species eye overlay (in the chosen eye
// colour), while hair remains suppressed.
/datum/unit_test/fbp/robotic_head_overlays/start()
	var/mob/living/carbon/human/H = make_fbp()
	H.dir = SOUTH
	H.my_appearance.h_style = "Short Hair"
	H.my_appearance.f_style = null
	H.my_appearance.r_eyes = 255
	H.my_appearance.g_eyes = 0
	H.my_appearance.b_eyes = 0
	H.my_appearance.r_hair = 0
	H.my_appearance.g_hair = 255
	H.my_appearance.b_hair = 0

	H.update_body(FALSE)
	// The red-pixel check assumes eyes are the only tinted overlay in an FBP's
	// stand_icon: makeup is suppressed and hair sits on a separate layer.
	var/red_pixels = 0
	for(var/x = 1 to H.stand_icon.Width())
		for(var/y = 1 to H.stand_icon.Height())
			var/pixel = H.stand_icon.GetPixel(x, y)
			if(!pixel)
				continue
			var/list/rgb = ReadRGB(pixel)
			if(rgb[1] > 180 && rgb[2] < 80 && rgb[3] < 80)
				red_pixels++

	ASSERT(red_pixels > 0) //Eyes are drawn on the robotic head.
	H.update_hair(FALSE)
	ASSERT(H.overlays_standing[HAIR_LAYER] == null) //Hair is still suppressed.

	qdel(H)

// A destroyed head does not undo the body plan.
/datum/unit_test/fbp/destroyed_head_keeps_trait/start()
	var/mob/living/carbon/human/H = make_fbp()
	var/datum/organ/external/head/head = H.get_organ(LIMB_HEAD)
	head.status |= ORGAN_DESTROYED
	head.destspawn = 1

	ASSERT(H.is_full_body_prosthetic())

	qdel(H)

// Grafting one organic limb turns the trait off, but the robotic torso's
// damage must still count.
/datum/unit_test/fbp/grafted_organic_limb_health/start()
	var/mob/living/carbon/human/H = make_fbp()
	var/datum/organ/external/arm = H.get_organ(LIMB_RIGHT_ARM)
	arm.fleshify()
	assert_eq(H.is_full_body_prosthetic(), FALSE)

	var/health_before = H.health
	H.apply_damage(40, BRUTE, LIMB_CHEST)
	H.updatehealth()
	ASSERT(H.health < health_before)

	qdel(H)

// Extracting a posibrain organ must unlink it and hand the mind to the item.
/datum/unit_test/fbp/posibrain_extraction/start()
	var/mob/living/carbon/human/H = make_fbp()
	var/datum/mind/M = give_identity(H)
	H.replace_internal_organ("brain", /datum/organ/internal/brain/posibrain)

	var/datum/organ/internal/brain/posibrain/brain = H.internal_organs_by_name["brain"]
	var/obj/item/device/mmi/posibrain/P = H.remove_internal_organ(H, brain, H.get_organ(LIMB_HEAD))
	ASSERT(istype(P))
	assert_eq(H.has_brain(), 0)
	assert_eq(P.brainmob.mind, M)

	qdel(P)
	qdel(H)

// A decapitated posibrain head hands the mind to a posibrain item.
/datum/unit_test/fbp/posibrain_decap_absorb/start()
	var/mob/living/carbon/human/H = make_fbp()
	var/datum/mind/M = give_identity(H)
	H.replace_internal_organ("brain", /datum/organ/internal/brain/posibrain)

	var/obj/item/organ/external/head/head_item = H.get_organ(LIMB_HEAD).droplimb(TRUE, TRUE, TRUE, FALSE)
	ASSERT(head_item && head_item.brainmob)

	var/obj/item/device/mmi/posibrain/P = new /obj/item/device/mmi/posibrain(test_turf)
	P.absorb_brainmob(head_item.brainmob)
	assert_eq(P.brainmob.mind, M)

	qdel(P)
	qdel(head_item)
	qdel(H)
