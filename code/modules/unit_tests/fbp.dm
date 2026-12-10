// Full Body Prosthesis mechanics: a normal human inside a robotic shell.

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
	H.refresh_full_body_prosthesis()
	return H

/datum/unit_test/fbp/proc/give_identity(var/mob/living/carbon/human/H)
	H.ckey = "fbp_test"
	var/datum/mind/M = new /datum/mind(H.ckey)
	M.current = H
	H.mind = M
	return M

// take_damage() moves up to half of a limb hit into an internal organ on a 5% roll, which would
// make the health arithmetic in these tests non-deterministic.  Park the core parts' internals
// for the hit and restore them afterwards.
/datum/unit_test/fbp/proc/park_core_internals(var/mob/living/carbon/human/H)
	var/list/parked = list()
	for(var/name in list(LIMB_CHEST, LIMB_GROIN, LIMB_HEAD))
		var/datum/organ/external/O = H.get_organ(name)
		if(!O)
			continue
		parked[name] = O.internal_organs
		O.internal_organs = null
	return parked

/datum/unit_test/fbp/proc/restore_core_internals(var/mob/living/carbon/human/H, var/list/parked)
	for(var/name in parked)
		var/datum/organ/external/O = H.get_organ(name)
		if(O)
			O.internal_organs = parked[name]

// The shell is robotic; the internals are the normal organic set.
/datum/unit_test/fbp/setup_organs/start()
	var/mob/living/carbon/human/H = make_fbp()

	for(var/datum/organ/external/O in H.organs)
		if(O.cosmetic_only)
			continue
		ASSERT(O.is_robotic())

	assert_eq(H.is_full_body_prosthetic(), TRUE)
	assert_eq(istype(H.get_heart(), /datum/organ/internal/heart/cell), FALSE)
	assert_eq(H.get_lungs().robotic, 0)
	assert_eq(H.get_kidneys().robotic, 0)
	assert_eq(H.get_liver().robotic, 0)
	assert_eq(H.internal_organs_by_name["eyes"].robotic, 0)
	ASSERT(H.internal_organs_by_name["brain"])
	ASSERT(H.internal_organs_by_name["appendix"])
	// The butchering list is not emptied: teeth must stay, while the skin
	// product refuses on an FBP.
	ASSERT(locate(/datum/butchering_product/skin) in H.butchering_drops)
	var/datum/butchering_product/teeth/teeth = locate(/datum/butchering_product/teeth) in H.butchering_drops
	ASSERT(teeth)
	ASSERT(teeth.amount > 0)

	qdel(H)

// The body still breathes, bleeds, has a pulse, catches disease, can be
// injected and can eat.
/datum/unit_test/fbp/organic_biology/start()
	var/mob/living/carbon/human/H = make_fbp()
	var/mob/living/carbon/human/user = new(test_turf)

	ASSERT(H.needs_to_breathe())
	ASSERT(H.vessel.get_reagent_amount(BLOOD) > 0)
	H.life_tick = 5
	H.stat = CONSCIOUS
	ASSERT(H.handle_pulse() != PULSE_NONE)
	ASSERT(H.can_be_infected())

	var/obj/item/weapon/reagent_containers/syringe/S = new(test_turf)
	ASSERT(H.on_syringe_injection(H, S) != INJECTION_RESULT_FAIL)

	var/obj/item/weapon/reagent_containers/food/snacks/snack = new(test_turf)
	snack.reagents.add_reagent(NUTRIMENT, 5)
	snack.consume(H, 0, FALSE)
	// consume() moves the reagents into the eater in a deferred block; that block
	// is guarded by gcDestroyed, so do the same transfer here synchronously
	// instead of waiting a tick.
	snack.reagents.trans_to(H, min(snack.reagents.total_volume, snack.bitesize))
	ASSERT(H.reagents.has_reagent(NUTRIMENT))

	qdel(S)
	qdel(snack)
	qdel(user)
	qdel(H)

// With organic lungs the FBP suffocates in vacuum like any human.
/datum/unit_test/fbp/vacuum_suffocation/start()
	var/mob/living/carbon/human/H = make_fbp()
	H.forceMove(test_turf)

	ASSERT(H.needs_to_breathe())
	var/oxy_before = H.getOxyLoss()
	H.suffocate()
	ASSERT(H.getOxyLoss() > oxy_before)

	qdel(H)

// A destroyed robotic limb leaves robot debris and oil, never human gore.
/datum/unit_test/fbp/robot_limb_explode/start()
	var/mob/living/carbon/human/H = new(test_turf)
	var/datum/organ/external/arm = H.get_organ(LIMB_RIGHT_ARM)
	arm.robotize(FALSE)
	var/turf/T = get_turf(H)

	arm.explode()

	ASSERT(locate(/obj/effect/decal/cleanable/blood/gibs/robot) in T)
	ASSERT(locate(/obj/effect/decal/cleanable/blood/oil) in T)
	for(var/obj/effect/decal/cleanable/blood/gibs/G in T)
		ASSERT(istype(G, /obj/effect/decal/cleanable/blood/gibs/robot))

	qdel(H)

// A drug-path amputation (the hypozine no-heart branch calls droplimb(1,1))
// leaves oil for a robotic limb.
/datum/unit_test/fbp/drug_amputation_oil/start()
	var/mob/living/carbon/human/H = new(test_turf)
	var/datum/organ/external/arm = H.get_organ(LIMB_RIGHT_ARM)
	arm.robotize()
	// Make get_heart() return null so dehypozine takes its deterministic
	// "no heart" limb-drop branch.
	H.internal_organs_by_name["heart"] = null
	// Drop the robotic arm before the head so the limb list mutation cannot
	// skip it.
	H.organs.Remove(arm)
	H.organs.Insert(1, arm)
	var/turf/T = get_turf(H)

	var/datum/reagent/hypozine/R = new()
	R.has_been_hypozined = 1
	R.has_had_heart_explode = 0
	R.dehypozine(H, 30, 1, 1)

	ASSERT(arm.destspawn)
	ASSERT(locate(/obj/effect/decal/cleanable/blood/oil) in T)

	qdel(R)
	qdel(H)

// A full FBP gibs into robot debris and oil; no human gore.
/datum/unit_test/fbp/fbp_gib/start()
	var/mob/living/carbon/human/H = make_fbp()
	var/turf/T = get_turf(H)

	H.gib()

	ASSERT(locate(/obj/effect/decal/cleanable/blood/gibs/robot) in T)
	ASSERT(locate(/obj/effect/decal/cleanable/blood/oil) in T)
	for(var/obj/effect/decal/cleanable/blood/gibs/G in T)
		ASSERT(istype(G, /obj/effect/decal/cleanable/blood/gibs/robot))

// A plain human still gibs into human gore.
/datum/unit_test/fbp/plain_human_gib/start()
	var/mob/living/carbon/human/H = new(test_turf)
	var/turf/T = get_turf(H)

	H.gib()

	var/human_gibs = FALSE
	for(var/obj/effect/decal/cleanable/blood/gibs/G in T)
		if(!istype(G, /obj/effect/decal/cleanable/blood/gibs/robot))
			human_gibs = TRUE
	ASSERT(human_gibs)
	ASSERT(!locate(/obj/effect/decal/cleanable/blood/gibs/robot) in T)
	ASSERT(!locate(/obj/effect/decal/cleanable/blood/oil) in T)

// Robotic damage counts toward health for an FBP; partial prosthetics keep
// the old accounting.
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

/datum/unit_test/fbp/partial_prosthetic_health_unchanged/start()
	var/mob/living/carbon/human/H = new(test_turf)
	var/datum/organ/external/arm = H.get_organ(LIMB_RIGHT_ARM)
	arm.robotize(FALSE)
	var/health_before = H.health

	H.apply_damage(25, BRUTE, LIMB_RIGHT_ARM)
	H.updatehealth()
	assert_eq(H.health, health_before)

	qdel(H)

// Human-only gate; other species can still have single robotic limbs.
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
	assert_eq(step.can_use(surgeon, U, LIMB_CHEST, new /obj/item/robot_parts/chest(test_turf)), 0)
	ASSERT(chest.is_organic())

	var/datum/organ/external/arm = U.get_organ(LIMB_RIGHT_ARM)
	arm.open = 1
	step.end_step(surgeon, U, LIMB_RIGHT_ARM, new /obj/item/robot_parts/r_arm(test_turf))
	ASSERT(arm.is_robotic())

	qdel(step)
	qdel(U)
	qdel(surgeon)

// Vox cannot become an FBP, through prefs or core robotize surgery.
/datum/unit_test/fbp/vox_cannot_fbp/start()
	var/mob/living/carbon/human/V = new(test_turf, "Vox")
	assert_eq(V.can_be_full_body_prosthetic_species(), FALSE)

	for(var/datum/organ/external/O in V.organs)
		O.robotize(FALSE)
	V.normalize_fbp_organs()
	for(var/name in list(LIMB_CHEST, LIMB_GROIN, LIMB_HEAD))
		ASSERT(V.get_organ(name).is_organic())
	assert_eq(V.is_full_body_prosthetic(), FALSE)

	var/mob/living/carbon/human/surgeon = new(test_turf)
	var/datum/surgery_step/limb/robotize/step = new()
	var/datum/organ/external/chest = V.get_organ(LIMB_CHEST)
	chest.open = 1
	assert_eq(step.can_use(surgeon, V, LIMB_CHEST, new /obj/item/robot_parts/chest(test_turf)), 0)

	qdel(step)
	qdel(surgeon)
	qdel(V)

// A cable coil must not match the robotize step (only robot parts do).
/datum/unit_test/fbp/cable_coil_does_not_match_robotize/start()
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

// A severity-1 EMP briefly paralyses the shell.  There is no cell to drain.
/datum/unit_test/fbp/emp_shutdown/start()
	var/mob/living/carbon/human/H = make_fbp()
	ASSERT(H.get_cell() == null)

	H.emp_act(1)
	assert_eq(H.paralysis, 3)
	ASSERT(H.get_cell() == null)

	qdel(H)

// Defibrillation gates on a present brain and a heart; both are organic.
/datum/unit_test/fbp/defib_gates/start()
	var/mob/living/carbon/human/H = make_fbp()

	assert_eq(H.has_brain(), 1)
	assert_eq(H.has_attached_brain(), 1)
	assert_eq(istype(H.get_heart(), /datum/organ/internal/heart), TRUE)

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

// An FBP clones like any other human; the clone is organic and not an FBP.
/datum/unit_test/fbp/cloning/start()
	var/mob/living/carbon/human/H = make_fbp()
	var/datum/mind/M = give_identity(H)

	var/obj/machinery/cloning/clonepod/pod = new(test_turf)
	var/datum/dna2/record/R = new /datum/dna2/record()
	R.dna = H.dna.Clone()
	R.name = H.real_name
	R.ckey = H.ckey
	R.id = copytext(md5(H.real_name), 2, 6)
	R.types = DNA2_BUF_UI|DNA2_BUF_UE|DNA2_BUF_SE
	R.mind = "\ref[M]"

	var/mob/living/carbon/human/clone = pod.growclone(R, null, TRUE, TRUE, TRUE)
	ASSERT(clone)
	assert_eq(ishuman(clone), TRUE)
	assert_eq(clone.is_full_body_prosthetic(), FALSE)
	assert_eq(istype(clone.get_heart(), /datum/organ/internal/heart/cell), FALSE)

	qdel(clone)
	qdel(pod)
	qdel(H)

// A staff-of-change style monkeyize() turns an FBP into a monkey.
/datum/unit_test/fbp/monkeyize_works/start()
	var/mob/living/carbon/human/H = make_fbp()
	var/obj/structure/closet/C = new(test_turf)
	H.forceMove(C) // avoid the monkeyize animation sleep
	var/mob/living/carbon/monkey/M = H.monkeyize()
	ASSERT(M)
	ASSERT(ismonkey(M))
	qdel(M)
	qdel(C)

// The monkey gene (the mutation roll used by genetics) monkeyizes an FBP
// without a runtime.
/datum/unit_test/fbp/monkey_gene_works/start()
	var/mob/living/carbon/human/H = make_fbp()
	var/obj/structure/closet/C = new(test_turf)
	H.forceMove(C)
	H.dna.SetSEState(MONKEYBLOCK, TRUE)
	domutcheck(H, null, MUTCHK_FORCED)
	var/mob/living/carbon/monkey/M = locate(/mob/living/carbon/monkey) in C
	ASSERT(M)
	qdel(M)
	qdel(C)

// Humanize() into another species works; the old shell is discarded.
/datum/unit_test/fbp/humanize_works/start()
	var/mob/living/carbon/human/H = make_fbp()
	var/mob/living/carbon/human/U = H.Humanize("Unathi")
	ASSERT(U)
	ASSERT(ishuman(U))
	assert_eq(U.species.name, "Unathi")
	assert_eq(U.is_full_body_prosthetic(), FALSE)
	// A species rebuild keeps the shell's robotic organs; core damage now
	// counts for any species.
	for(var/name in list(LIMB_CHEST, LIMB_GROIN, LIMB_HEAD, LIMB_LEFT_ARM, LIMB_RIGHT_ARM, LIMB_LEFT_HAND, LIMB_RIGHT_HAND, LIMB_LEFT_LEG, LIMB_RIGHT_LEG, LIMB_LEFT_FOOT, LIMB_RIGHT_FOOT))
		ASSERT(U.get_organ(name).is_robotic())
	qdel(U)

// A single robotic arm on an otherwise organic human keeps its robotic status
// across a species change with damage transfer, as upstream.
/datum/unit_test/fbp/partial_robotic_arm_carries_over/start()
	var/mob/living/carbon/human/H = new(test_turf)
	H.get_organ(LIMB_RIGHT_ARM).robotize()
	H.set_species("Tajaran", transfer_damage = TRUE)

	assert_eq(H.species.name, "Tajaran")
	ASSERT(H.get_organ(LIMB_RIGHT_ARM).is_robotic())
	ASSERT(H.get_organ(LIMB_CHEST).is_organic())

	qdel(H)

// A Human -> Human rebuild with damage transfer keeps the robotic core; only
// non-gated species get the core rebuilt organic.
/datum/unit_test/fbp/same_species_rebuild_keeps_robotic_core/start()
	var/mob/living/carbon/human/H = make_fbp()
	var/mob/living/carbon/human/N = new(test_turf)
	N.set_species("Human", transfer_damage = TRUE, target_override = H)

	ASSERT(N.is_full_body_prosthetic())
	ASSERT(N.get_organ(LIMB_CHEST).is_robotic())

	qdel(N)
	qdel(H)

// Lesser Form works on an FBP changeling.
/datum/unit_test/fbp/lesser_form_works/start()
	var/mob/living/carbon/human/H = make_fbp()
	var/datum/mind/M = give_identity(H)
	var/datum/role/changeling/C = new(M, null, null, TRUE)
	C.chem_charges = 100
	var/obj/structure/closet/closet = new(test_turf)
	H.forceMove(closet)

	var/spell/changeling/lesserform/S = new()
	ASSERT(S.cast_check(TRUE, H))
	S.cast(list(H), H)

	ASSERT(M.current)
	ASSERT(ismonkey(M.current))
	ASSERT(M.GetRole(CHANGELING))

	qdel(M.current)
	qdel(closet)
	qdel(S)
	qdel(C)

// Transform's post-input body works on an FBP changeling: the target species
// rebuilds the body as upstream.
/datum/unit_test/fbp/transform_works/start()
	var/mob/living/carbon/human/H = make_fbp()
	var/datum/dna/other = H.dna.Clone()
	other.species = "Unathi"
	other.real_name = "Other Species"

	H.dna = other.Clone()
	H.real_name = other.real_name
	H.flavor_text = other.flavor_text
	H.set_species(H.dna.species, 1)
	H.UpdateAppearance()
	domutcheck(H, null)

	assert_eq(H.species.name, "Unathi")
	assert_eq(H.is_full_body_prosthetic(), FALSE)
	ASSERT(H.get_organ(LIMB_CHEST).is_organic())

	qdel(H)

// Visual/limb mutations are stripped; fat and husk are not.
/datum/unit_test/fbp/body_mutations_blocked/start()
	var/mob/living/carbon/human/H = make_fbp()
	H.mutations.Add(M_HULK, M_FAT, M_SKELETON, M_BEAK, M_TALONS, M_CLAWS, M_HUSK)
	H.update_mutations()

	for(var/mutation in list(M_HULK, M_SKELETON, M_BEAK, M_TALONS, M_CLAWS))
		ASSERT(!(mutation in H.mutations))
	ASSERT(M_FAT in H.mutations)
	ASSERT(M_HUSK in H.mutations)

	qdel(H)

// Radiation-storm mutation rolls reach an FBP; non-body mutations stick and
// body mutations are stripped by sanitize_fbp_mutations.  The storm path calls
// randmutb/randmutg then domutcheck (events/radiation_storm.dm:109).
/datum/unit_test/fbp/radiation_mutation_allowed/start()
	var/mob/living/carbon/human/H = make_fbp()
	H.dna.SetSEState(XRAYBLOCK, TRUE)
	domutcheck(H, null, MUTCHK_FORCED)
	ASSERT(M_XRAY in H.mutations)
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

// The shortcut and the core rows round-trip through the external organ_data
// keys; internals are never touched.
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
	assert_eq(P.organ_data[LIMB_HEART], null)
	assert_eq(P.organ_data[LIMB_LUNG], null)

	P.set_fbp_organ_data(FALSE)
	assert_eq(P.is_full_body_prosthesis_pref(), FALSE)
	assert_eq(P.organ_data[LIMB_CHEST], null)
	assert_eq(P.organ_data[LIMB_GROIN], null)
	assert_eq(P.organ_data[LIMB_HEAD], null)

	qdel(P)

// Setting every external part through the pref keys produces an FBP with
// organic internals.
/datum/unit_test/fbp/pref_keys_make_fbp/start()
	var/datum/preferences/P = new()
	P.set_fbp_organ_data(TRUE)
	var/mob/living/carbon/human/H = new(test_turf)
	P.apply_organ_data(H)

	ASSERT(H.is_full_body_prosthetic())
	assert_eq(istype(H.get_heart(), /datum/organ/internal/heart/cell), FALSE)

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
		ASSERT(H.get_organ(name).is_organic())

	qdel(chest)
	qdel(groin)
	qdel(head)
	qdel(H)
	qdel(P)

// A tampered saved value must be sanitized on the load path, not one save
// later.
/datum/unit_test/fbp/core_db_sanitize/start()
	var/datum/preferences/P = new()
	var/datum/preference_setting/enum/organ_data/limb_chest/chest = new(P)

	chest.setting = chest.load_sql("amputated")
	chest.setting = chest.sanitize_setting(chest.setting)
	assert_eq(P.organ_data[LIMB_CHEST], null)

	// Belt and braces: even if a raw value reaches the spawn loop, a core
	// part is Normal.
	P.organ_data[LIMB_CHEST] = "amputated"
	var/mob/living/carbon/human/H = new(test_turf)
	P.apply_organ_data(H)
	ASSERT(H.get_organ(LIMB_CHEST))
	ASSERT(H.get_organ(LIMB_CHEST).is_existing())
	ASSERT(H.get_organ(LIMB_CHEST).is_organic())

	qdel(H)
	qdel(chest)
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

// B1: a robotic groin over its cap must not detach or instantly kill.
/datum/unit_test/fbp/core_groin_overcap/start()
	var/old_limbs = config.limbs_can_break
	config.limbs_can_break = 1
	var/mob/living/carbon/human/H = make_fbp()
	var/datum/organ/external/groin = H.get_organ(LIMB_GROIN)
	groin.take_damage(300, 0)
	config.limbs_can_break = old_limbs

	ASSERT(groin.is_existing())
	ASSERT(!groin.destspawn)
	ASSERT(H.stat != DEAD)
	qdel(H)

// B1: the EMP/sabotage explode path is a no-op on chest and groin.
/datum/unit_test/fbp/core_explode_noop/start()
	var/mob/living/carbon/human/H = make_fbp()
	var/turf/T = get_turf(H)
	for(var/obj/effect/decal/cleanable/D in T)
		qdel(D)
	var/datum/organ/external/chest = H.get_organ(LIMB_CHEST)
	var/datum/organ/external/groin = H.get_organ(LIMB_GROIN)

	chest.explode()
	groin.explode()

	ASSERT(!chest.destspawn)
	ASSERT(!groin.destspawn)
	ASSERT(H.stat != DEAD)
	ASSERT(!locate(/obj/effect/decal/cleanable/blood/gibs/robot) in T)
	qdel(H)

// B1: the robotic head still explodes as upstream.
/datum/unit_test/fbp/head_explode_upstream/start()
	var/mob/living/carbon/human/H = make_fbp()
	var/datum/organ/external/head/head = H.get_organ(LIMB_HEAD)
	head.explode()
	ASSERT(head.destspawn)
	qdel(H)

// B2: the husk must survive update_body, or absorb's no-double check misses it.
/datum/unit_test/fbp/absorb_twice_refused/start()
	var/mob/living/carbon/human/H = make_fbp()
	give_identity(H)
	var/mob/living/carbon/human/U = new(test_turf)
	give_identity(U)
	var/datum/role/changeling/C = new(U.mind, null, null, TRUE)
	C.chem_charges = 100

	H.ChangeToHusk()
	H.update_body()
	ASSERT(M_HUSK in H.mutations)

	var/obj/item/weapon/grab/G = new /obj/item/weapon/grab(U, H)
	G.state = GRAB_KILL
	U.put_in_active_hand(G)
	ASSERT(U.get_active_hand() == G)
	var/spell/changeling/absorbdna/S = new()
	ASSERT(!S.cast_check(TRUE, U, list(H)))

	qdel(S)
	qdel(G)
	qdel(C)
	qdel(U)
	qdel(H)

// B3: M_FAT is allowed on an FBP, so the overeat path does not re-add and
// message every tick.
/datum/unit_test/fbp/fat_not_stripped/start()
	var/mob/living/carbon/human/H = make_fbp()
	H.overeatduration = 600
	H.handle_chemicals_in_body()
	ASSERT(M_FAT in H.mutations)
	H.handle_chemicals_in_body()
	ASSERT(M_FAT in H.mutations)
	qdel(H)

// I1: teeth and biting survive; the skin entry cannot be harvested.
/datum/unit_test/fbp/butchering_teeth_not_skin/start()
	var/mob/living/carbon/human/H = make_fbp()
	var/datum/butchering_product/skin/S = locate(/datum/butchering_product/skin) in H.butchering_drops
	var/datum/butchering_product/teeth/T = locate(/datum/butchering_product/teeth) in H.butchering_drops
	ASSERT(S)
	ASSERT(T)
	ASSERT(T.amount > 0)

	var/turf/bt = get_turf(H)
	for(var/obj/item/stack/sheet/animalhide/A in bt)
		qdel(A)
	S.spawn_result(bt, H)
	ASSERT(!locate(/obj/item/stack/sheet/animalhide) in bt)

	var/mob/living/carbon/human/V = new(test_turf)
	ASSERT(H.can_bite(V))

	H.stat = DEAD
	H.init_butchering_list()
	ASSERT(S in H.butchering_drops)
	ASSERT(T in H.butchering_drops)
	var/obj/item/stack/teeth/teeth_item = T.spawn_result(bt, H)
	ASSERT(teeth_item)

	qdel(teeth_item)
	qdel(V)
	qdel(H)

// I3: a chest-only beating can push past the chest cap and kill an FBP.
/datum/unit_test/fbp/chest_overcap_kills/start()
	var/old_limbs = config.limbs_can_break
	config.limbs_can_break = 1
	var/mob/living/carbon/human/H = make_fbp()
	var/datum/organ/external/chest = H.get_organ(LIMB_CHEST)
	for(var/i = 1 to 10)
		chest.take_damage(0, 300)
	config.limbs_can_break = old_limbs
	ASSERT(H.stat == DEAD)
	qdel(H)

// D2: robotic core damage counts for every species.
/datum/unit_test/fbp/robotic_core_counts_all_species/start()
	var/mob/living/carbon/human/H = new(test_turf, "Unathi")
	var/datum/organ/external/chest = H.get_organ(LIMB_CHEST)
	chest.robotize(FALSE)
	ASSERT(H.counts_robotic_damage())
	var/health_before = H.health
	chest.take_damage(50, 0)
	H.updatehealth()
	ASSERT(H.health < health_before)
	qdel(H)

// D2: an existing robotic head now counts too.
/datum/unit_test/fbp/robotic_head_counts/start()
	var/mob/living/carbon/human/H = new(test_turf)
	var/datum/organ/external/head/head = H.get_organ(LIMB_HEAD)
	head.robotize(FALSE)
	ASSERT(H.counts_robotic_damage())
	var/health_before = H.health
	head.take_damage(50, 0)
	H.updatehealth()
	ASSERT(H.health < health_before)
	qdel(H)

// I5: a partial robotize refreshes health/icons without free-healing.
/datum/unit_test/fbp/partial_robotize_refreshes/start()
	var/mob/living/carbon/human/H = new(test_turf)
	var/datum/organ/external/arm = H.get_organ(LIMB_RIGHT_ARM)
	arm.createwound(BRUISE, 30)
	arm.update_damages()
	H.updatehealth()
	arm.open = 1
	var/obj/item/robot_parts/r_arm/part = new(test_turf)
	var/datum/surgery_step/limb/robotize/S = new()
	S.end_step(H, H, LIMB_RIGHT_ARM, part)
	ASSERT(arm.is_robotic())
	ASSERT(abs(arm.brute_dam - 30) <= 1)
	qdel(S)
	qdel(H)

// A fresh part must not free-heal existing real wounds; totals are recomputed
// from the wounds, and a later hit adds the robotic-scaled damage.
/datum/unit_test/fbp/robotize_preserves_real_wounds/start()
	var/mob/living/carbon/human/H = new(test_turf)
	var/datum/organ/external/arm = H.get_organ(LIMB_RIGHT_ARM)
	arm.open = 1
	arm.createwound(BRUISE, 60)
	arm.update_damages()
	H.updatehealth()
	var/brute_before = arm.brute_dam
	ASSERT(brute_before >= 59 && brute_before <= 61)

	var/obj/item/robot_parts/r_arm/part = new(test_turf)
	var/datum/surgery_step/limb/robotize/S = new()
	S.end_step(H, H, LIMB_RIGHT_ARM, part)
	ASSERT(arm.is_robotic())
	ASSERT(abs(arm.brute_dam - brute_before) <= 0.1)
	var/brute_after_conversion = arm.brute_dam
	arm.take_damage(5, 0)
	ASSERT(abs(arm.brute_dam - (brute_after_conversion + 3.3)) <= 0.5)
	qdel(S)
	qdel(H)

// The part's damage goes only to the target, as real wounds.
/datum/unit_test/fbp/robotize_part_damage_target_only/start()
	var/mob/living/carbon/human/H = new(test_turf)
	var/datum/organ/external/arm = H.get_organ(LIMB_RIGHT_ARM)
	var/datum/organ/external/hand = H.get_organ(LIMB_RIGHT_HAND)
	arm.open = 1
	var/obj/item/robot_parts/r_arm/part = new(test_turf)
	part.brute_dam = 30
	var/datum/surgery_step/limb/robotize/S = new()
	S.end_step(H, H, LIMB_RIGHT_ARM, part)
	ASSERT(arm.is_robotic())
	ASSERT(hand.is_robotic())
	ASSERT(abs(arm.brute_dam - 30) <= 0.1)
	ASSERT(hand.brute_dam == 0)
	qdel(S)
	qdel(H)

// The part's sabotage goes only to the target, not the covered hand.
/datum/unit_test/fbp/robotize_sabotage_target_only/start()
	var/mob/living/carbon/human/H = new(test_turf)
	var/datum/organ/external/arm = H.get_organ(LIMB_RIGHT_ARM)
	var/datum/organ/external/hand = H.get_organ(LIMB_RIGHT_HAND)
	arm.open = 1
	var/obj/item/robot_parts/r_arm/part = new(test_turf)
	part.sabotaged = 1
	var/datum/surgery_step/limb/robotize/S = new()
	S.end_step(H, H, LIMB_RIGHT_ARM, part)
	ASSERT(arm.sabotaged)
	ASSERT(!hand.sabotaged)
	qdel(S)
	qdel(H)

// I6: robotize takes the part's sabotage and damage like attach().
/datum/unit_test/fbp/robotize_attach_parity/start()
	var/mob/living/carbon/human/H = new(test_turf)
	var/datum/organ/external/arm = H.get_organ(LIMB_RIGHT_ARM)
	arm.open = 1
	var/obj/item/robot_parts/r_arm/part = new(test_turf)
	part.sabotaged = 1
	part.brute_dam = 10
	part.burn_dam = 5
	var/datum/surgery_step/limb/robotize/S = new()
	S.end_step(H, H, LIMB_RIGHT_ARM, part)
	ASSERT(arm.is_robotic())
	assert_eq(arm.sabotaged, 1)
	assert_eq(arm.brute_dam, 10)
	assert_eq(arm.burn_dam, 5)
	qdel(S)
	qdel(H)

// I6: part contents (chest cell/head flashes) drop instead of being deleted.
/datum/unit_test/fbp/robotize_drops_part_contents/start()
	var/mob/living/carbon/human/H = new(test_turf)
	var/datum/organ/external/chest = H.get_organ(LIMB_CHEST)
	chest.open = 1
	var/obj/item/robot_parts/chest/part = new(test_turf)
	var/obj/item/weapon/cell/cell = new /obj/item/weapon/cell(part)
	cell.forceMove(part)
	var/datum/surgery_step/limb/robotize/S = new()
	S.end_step(H, H, LIMB_CHEST, part)
	ASSERT(!QDELETED(cell))
	ASSERT(cell.loc == get_turf(H))
	qdel(cell)
	qdel(S)
	qdel(H)

// D4: one chest part covers the chest and the groin.
/datum/unit_test/fbp/chest_conversion_covers_groin/start()
	var/mob/living/carbon/human/H = new(test_turf)
	var/datum/organ/external/chest = H.get_organ(LIMB_CHEST)
	var/datum/organ/external/groin = H.get_organ(LIMB_GROIN)
	chest.open = 1
	var/obj/item/robot_parts/chest/part = new(test_turf)
	var/datum/surgery_step/limb/robotize/S = new()
	S.end_step(H, H, LIMB_CHEST, part)
	ASSERT(chest.is_robotic())
	ASSERT(groin.is_robotic())
	assert_eq(groin.open, 0)
	assert_eq(groin.cavity, 0)
	ASSERT(!H.op_stage.current_organ)
	ASSERT(H.internal_organs_by_name["appendix"])
	qdel(S)
	qdel(H)

// D4: one arm part covers the arm and the hand.
/datum/unit_test/fbp/arm_conversion_covers_hand/start()
	var/mob/living/carbon/human/H = new(test_turf)
	var/datum/organ/external/arm = H.get_organ(LIMB_RIGHT_ARM)
	var/datum/organ/external/hand = H.get_organ(LIMB_RIGHT_HAND)
	arm.open = 1
	var/obj/item/robot_parts/r_arm/part = new(test_turf)
	var/datum/surgery_step/limb/robotize/S = new()
	S.end_step(H, H, LIMB_RIGHT_ARM, part)
	ASSERT(arm.is_robotic())
	ASSERT(hand.is_robotic())
	qdel(S)
	qdel(H)

// D4: an amputated hand is not regenerated by the arm conversion.
/datum/unit_test/fbp/amputated_hand_stays/start()
	var/mob/living/carbon/human/H = new(test_turf)
	var/datum/organ/external/arm = H.get_organ(LIMB_RIGHT_ARM)
	var/datum/organ/external/hand = H.get_organ(LIMB_RIGHT_HAND)
	hand.amputated = 1
	hand.destspawn = 1
	hand.status |= ORGAN_DESTROYED
	arm.open = 1
	var/obj/item/robot_parts/r_arm/part = new(test_turf)
	var/datum/surgery_step/limb/robotize/S = new()
	S.end_step(H, H, LIMB_RIGHT_ARM, part)
	ASSERT(arm.is_robotic())
	ASSERT(!hand.is_robotic())
	ASSERT(!hand.is_existing())
	qdel(S)
	qdel(H)

// D4: an already-robotic hand is skipped (its damage state is not reset).
/datum/unit_test/fbp/robotic_hand_skipped/start()
	var/mob/living/carbon/human/H = new(test_turf)
	var/datum/organ/external/arm = H.get_organ(LIMB_RIGHT_ARM)
	var/datum/organ/external/hand = H.get_organ(LIMB_RIGHT_HAND)
	hand.robotize(FALSE)
	hand.status |= ORGAN_BROKEN
	arm.open = 1
	var/obj/item/robot_parts/r_arm/part = new(test_turf)
	var/datum/surgery_step/limb/robotize/S = new()
	S.end_step(H, H, LIMB_RIGHT_ARM, part)
	ASSERT(hand.is_robotic())
	ASSERT(hand.status & ORGAN_BROKEN)
	qdel(S)
	qdel(H)

// D4: targeting a hand alone still converts just the hand.
/datum/unit_test/fbp/hand_only_targeting/start()
	var/mob/living/carbon/human/H = new(test_turf)
	var/datum/organ/external/arm = H.get_organ(LIMB_RIGHT_ARM)
	var/datum/organ/external/hand = H.get_organ(LIMB_RIGHT_HAND)
	hand.open = 1
	var/obj/item/robot_parts/r_arm/part = new(test_turf)
	var/datum/surgery_step/limb/robotize/S = new()
	S.end_step(H, H, LIMB_RIGHT_HAND, part)
	ASSERT(hand.is_robotic())
	ASSERT(arm.is_organic())
	qdel(S)
	qdel(H)

// D4: six parts complete the whole body.
/datum/unit_test/fbp/full_conversion_six_parts/start()
	var/mob/living/carbon/human/H = new(test_turf)
	var/list/zones = list(LIMB_CHEST, LIMB_HEAD, LIMB_LEFT_ARM, LIMB_RIGHT_ARM, LIMB_LEFT_LEG, LIMB_RIGHT_LEG)
	var/list/part_types = list(/obj/item/robot_parts/chest, /obj/item/robot_parts/head, /obj/item/robot_parts/l_arm, /obj/item/robot_parts/r_arm, /obj/item/robot_parts/l_leg, /obj/item/robot_parts/r_leg)
	var/datum/surgery_step/limb/robotize/S = new()
	for(var/i = 1 to 6)
		var/datum/organ/external/O = H.get_organ(zones[i])
		O.open = 1
		var/part_type = part_types[i]
		var/obj/item/robot_parts/part = new part_type(test_turf)
		S.end_step(H, H, zones[i], part)
	for(var/datum/organ/external/O in H.organs)
		if(O.cosmetic_only)
			continue
		ASSERT(O.is_robotic())
	ASSERT(H.is_full_body_prosthetic())
	qdel(S)
	qdel(H)

// I8: a robot part on an open chest is picked by do_surgery as robotize, not
// cavity/place_item.
/datum/unit_test/fbp/do_surgery_picks_robotize/start()
	var/mob/living/carbon/human/H = new(test_turf)
	var/obj/machinery/optable/T = new(H.loc)
	var/mob/living/carbon/human/U = new(test_turf)
	H.Paralyse(100)
	H.lying = TRUE
	U.zone_sel = new /obj/abstract/screen/zone_sel
	U.zone_sel.selecting = LIMB_CHEST
	U.a_intent = I_HELP
	var/datum/organ/external/chest = H.get_organ(LIMB_CHEST)
	chest.open = 1
	var/obj/item/robot_parts/chest/part = new(test_turf)
	U.put_in_active_hand(part)
	var/datum/surgery_step/chosen
	for(var/datum/surgery_step/S in surgery_steps)
		if(S.tool_quality(part, U) && S.can_use(U, H, LIMB_CHEST, part) && S.is_valid_mutantrace(H))
			chosen = S
			break
	assert_eq("[chosen && chosen.type]", "/datum/surgery_step/limb/robotize")
	var/chosen_duration = chosen.duration
	chosen.duration = 1
	ASSERT(H.lying)
	ASSERT(T in H.loc)
	ASSERT(locate(/obj/machinery/optable) in H.loc)
	ASSERT(can_operate(H, U, part))
	ASSERT(do_surgery(H, U, part, SURGERY_SUCCESS_ALWAYS))
	chosen.duration = chosen_duration
	assert_eq(chest.open, 0)
	assert_eq(chest.brute_dam, 0)
	ASSERT(chest.is_robotic())
	assert_eq(chest.cavity, 0)

	// With the cavity fully opened, the same part is an explicit cavity item.
	// That is fine: robotize is the open=1 path, and a deliberately opened
	// cavity is the item-insertion state.
	var/mob/living/carbon/human/H2 = new(test_turf)
	var/obj/machinery/optable/T2 = new(H2.loc)
	H2.Paralyse(100)
	H2.lying = TRUE
	var/datum/organ/external/chest2 = H2.get_organ(LIMB_CHEST)
	chest2.open = 3 // encased chest
	chest2.cavity = 1
	var/obj/item/robot_parts/chest/part2 = new(test_turf)
	U.put_in_active_hand(part2)
	var/datum/surgery_step/chosen2
	for(var/datum/surgery_step/S in surgery_steps)
		if(S.tool_quality(part2, U) && S.can_use(U, H2, LIMB_CHEST, part2) && S.is_valid_mutantrace(H2))
			chosen2 = S
			break
	assert_eq("[chosen2 && chosen2.type]", "/datum/surgery_step/cavity/place_item")
	var/chosen2_duration = chosen2.duration
	chosen2.duration = 1
	ASSERT(can_operate(H2, U, part2))
	ASSERT(do_surgery(H2, U, part2, SURGERY_SUCCESS_ALWAYS))
	chosen2.duration = chosen2_duration
	ASSERT(!chest2.is_robotic())
	ASSERT(chest2.hidden == part2)

	qdel(H)
	qdel(U)
	qdel(T)
	qdel(H2)
	qdel(T2)

// west3436 review of #39806, point 1.
// butterfly_skin/on_touch() used to loop on pick(H.organs) until it found a part
// that is neither robotic nor a peg.  A full body prosthesis has none, so the
// loop never ended (BYOND reported "Infinite loop suspected" and the world
// stopped).  It now stops once every part has been tried.
/datum/unit_test/fbp/butterfly_skin_full_shell_no_hang/start()
	var/mob/living/carbon/human/H = make_fbp()
	var/datum/disease2/effect/butterfly_skin/effect = new()
	effect.count = 1
	effect.skip = FALSE
	var/obj/item/pen = new(test_turf)
	var/brute_before = H.getBruteLoss()

	// This call used to spin forever on a full shell (stage_3.dm:447-452).
	effect.on_touch(H, H, pen, BUMP)

	// Every part is robotic, so there is no skin to shear and no damage either way.
	ASSERT(H.getBruteLoss() == brute_before)

	qdel(pen)
	qdel(effect)
	qdel(H)

// The "every part tried" exit must not discard an organic part that happened to
// be the last one picked, or one touch in eleven would silently do nothing on a
// body with a single organic limb left.
/datum/unit_test/fbp/butterfly_skin_hits_last_organic_part/start()
	var/mob/living/carbon/human/H = make_fbp()
	var/datum/organ/external/arm = H.get_organ(LIMB_RIGHT_ARM)
	arm.fleshify()
	ASSERT(arm.is_organic())
	var/datum/disease2/effect/butterfly_skin/effect = new()
	effect.count = 1
	effect.skip = FALSE
	var/obj/item/pen = new(test_turf)

	// 30 touches would sever a limb that is allowed to break; the damage total is
	// what matters here, so keep the arm attached.
	var/old_limbs = config.limbs_can_break
	config.limbs_can_break = 0

	for(var/i in 1 to 30)
		var/brute_before = arm.brute_dam
		effect.on_touch(H, H, pen, BUMP)
		if(arm.brute_dam <= brute_before)
			fail("stage_3.dm:449: touch [i] of 30 did no damage to the only organic part. The loop exit dropped an organic E because every part had been checked.")
			break

	config.limbs_can_break = old_limbs
	qdel(pen)
	qdel(effect)
	qdel(H)

// west3436 review of #39806, point 2.
// robotize() (organ_external.dm:1093) clears BROKEN/BLEEDING/SPLINTED/CUT_AWAY/
// ATTACHABLE/DESTROYED/PEG/MALFUNCTIONING and sets ORGAN_ROBOT, but never clears
// ORGAN_DEAD or ORGAN_MUTATED.  is_usable() (organ_external.dm:1283) rejects
// both, so a necrotic limb runs through the new in-place conversion and is left
// attached, robotic and unusable, while amputate+attach gives a working limb.
/datum/unit_test/fbp/robotize_necrotic_limb_usable/start()
	var/mob/living/carbon/human/H = new(test_turf)
	var/datum/organ/external/arm = H.get_organ(LIMB_LEFT_ARM)
	var/datum/organ/external/hand = H.get_organ(LIMB_LEFT_HAND)

	// Necrosis as an untreated infection leaves it (organ_external.dm:661), plus
	// a mutation, which is_usable() also rejects.
	arm.status |= ORGAN_DEAD
	arm.status |= ORGAN_MUTATED
	hand.status |= ORGAN_DEAD
	ASSERT(!arm.is_usable())
	ASSERT(!hand.is_usable())

	arm.open = 1
	var/obj/item/robot_parts/l_arm/part = new(test_turf)
	var/datum/surgery_step/limb/robotize/S = new()
	S.end_step(H, H, LIMB_LEFT_ARM, part)

	ASSERT(arm.is_robotic())
	ASSERT(hand.is_robotic())
	ASSERT(!(arm.status & ORGAN_MUTATED))
	if(!arm.is_usable())
		fail("organ_external.dm:1093: robotize() left the converted left arm with ORGAN_DEAD set (status [arm.status]), so is_usable() is false and the arm stays unusable. The ORGAN_DEAD bit should be cleared on conversion.")
	if(!hand.is_usable())
		fail("organ_external.dm:1093: robotize() left the converted left hand with ORGAN_DEAD set (status [hand.status]), so is_usable() is false and the hand cannot hold anything. The ORGAN_DEAD bit should be cleared on conversion.")

	qdel(S)
	qdel(H)

// west3436 review of #39806, point 3.
// The species-change gate used to clear the FBP core only when
// is_full_body_prosthesis_pref() was true, i.e. when all 11 parts were robotic.
// With just the chest (or head) set to Prosthesis the robotic core survived a
// switch to a species that cannot be an FBP: the Chest/Groin/Head rows were
// hidden and the preview kept drawing the robotic part.
/datum/unit_test/fbp/partial_core_cleared_on_species_change/start()
	// init_datums() so clear_fbp_core()'s update_preview_icon() has every
	// preference it reads.
	var/datum/preferences/P = new()
	P.init_datums()
	var/datum/preference_setting/enum/organ_data/limb_chest/chest = P.get_pref_datum(/datum/preference_setting/enum/organ_data/limb_chest)
	var/datum/preference_setting/enum/organ_data/limb_left_arm/l_arm = P.get_pref_datum(/datum/preference_setting/enum/organ_data/limb_left_arm)
	var/datum/preference_setting/enum/organ_data/limb_right_leg/r_leg = P.get_pref_datum(/datum/preference_setting/enum/organ_data/limb_right_leg)
	chest.set_setting("cyborg")
	l_arm.set_setting("cyborg")
	r_leg.set_setting("cyborg")
	assert_eq(P.organ_data[LIMB_CHEST], "cyborg")
	assert_eq(P.is_full_body_prosthesis_pref(), FALSE)

	// Vox has no CAN_BE_FBP, so the partial core has to go and the limbs stay.
	P.drop_unsupported_fbp_core("Vox")
	assert_eq(P.organ_data[LIMB_CHEST], null)
	assert_eq(P.organ_data[LIMB_GROIN], null)
	assert_eq(P.organ_data[LIMB_HEAD], null)
	assert_eq(P.organ_data[LIMB_LEFT_ARM], "cyborg")
	assert_eq(P.organ_data[LIMB_RIGHT_LEG], "cyborg")

	// A species that can be an FBP keeps the partial core as it is.
	var/datum/preferences/H = new()
	H.init_datums()
	var/datum/preference_setting/enum/organ_data/limb_chest/chest2 = H.get_pref_datum(/datum/preference_setting/enum/organ_data/limb_chest)
	chest2.set_setting("cyborg")
	H.drop_unsupported_fbp_core("Human")
	assert_eq(H.organ_data[LIMB_CHEST], "cyborg")

	qdel(P)
	qdel(H)

// west3436 review of #39806, point 5 (the extra issue comment).
// emp_act() is upstream again: 15 brute per robotic part on a severity-1 EMP,
// 9.9 after the 0.66 robotic multiplier at organ_external.dm:190.  Only the
// robotic core parts (chest, groin, head) count toward health, so one grenade
// costs a full shell 3 x 9.9 = 29.7 health instead of 11 x 9.9 = 108.9.
/datum/unit_test/fbp/emp_damage_full_shell/start()
	var/mob/living/carbon/human/H = make_fbp()
	var/health_before = H.health
	assert_eq(health_before, 100)

	// take_damage() can move half of a hit into an internal organ on a 5% roll;
	// parked so the total is deterministic.  This is the flake guard.
	var/list/parked = park_core_internals(H)

	H.emp_act(1)
	// The knockout itself is intended and covered by emp_shutdown.
	assert_eq(H.paralysis, 3)
	restore_core_internals(H, parked)

	H.updatehealth()
	// 3 core parts x 15 x 0.66 = 29.7, so health lands on 70.3.
	ASSERT(H.stat != DEAD)
	ASSERT(H.health >= 65 && H.health <= 75)

	qdel(H)

// A robotic limb on an organic chest does not count toward health, so it keeps
// the upstream EMP damage (15 brute, 9.9 after the robotic multiplier).
/datum/unit_test/fbp/emp_damage_organic_chest_limb/start()
	var/mob/living/carbon/human/H = new(test_turf)
	var/datum/organ/external/arm = H.get_organ(LIMB_RIGHT_ARM)
	arm.robotize(FALSE)
	ASSERT(arm.is_robotic())
	ASSERT(!H.counts_robotic_damage(arm))
	assert_eq(arm.brute_dam, 0)
	var/health_before = H.health

	H.emp_act(1)

	ASSERT(abs(arm.brute_dam - 9.9) <= 0.5)
	H.updatehealth()
	ASSERT(H.health == health_before)

	qdel(H)

// Limb damage is the same on a full shell as on anyone else: only the robotic
// core counts toward health.
/datum/unit_test/fbp/robotic_limb_damage_not_in_health/start()
	var/mob/living/carbon/human/H = make_fbp()
	var/datum/organ/external/arm = H.get_organ(LIMB_RIGHT_ARM)
	var/datum/organ/external/chest = H.get_organ(LIMB_CHEST)
	ASSERT(chest.is_robotic())
	var/health_before = H.health

	arm.take_damage(20)
	H.updatehealth()
	ASSERT(arm.brute_dam > 0)
	assert_eq(H.health, health_before)

	var/list/parked = park_core_internals(H)
	chest.take_damage(20)
	restore_core_internals(H, parked)
	H.updatehealth()
	ASSERT(H.health < health_before)
	ASSERT(abs((health_before - H.health) - 13.2) <= 0.1)

	qdel(H)
