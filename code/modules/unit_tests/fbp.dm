// Full Body Prosthesis mechanics: a normal human inside a robotic shell.

/datum/unit_test/fbp
	abstract_type = /datum/unit_test/fbp

/datum/unit_test/fbp/proc/prefs_for_species(var/species_name)
	var/datum/preferences/P = allocate(/datum/preferences)
	var/datum/preference_setting/string/species/S = allocate(/datum/preference_setting/string/species, P)
	P.preference_settings_character[/datum/preference_setting/string/species] = S
	S.setting = species_name
	return P

/datum/unit_test/fbp/proc/make_fbp(var/species_name = "Human")
	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human, run_loc_bottom_left, species_name)
	for(var/datum/organ/external/O in H.organs)
		O.robotize(FALSE)
	H.refresh_full_body_prosthesis()
	return H

/datum/unit_test/fbp/proc/give_identity(var/mob/living/carbon/human/H)
	H.ckey = "fbp_test"
	// Not allocate()d: /datum/mind/Destroy() treats being deleted as a bug.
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
		TEST_ASSERT(O.is_robotic(), "[O.name] of the shell is not robotic")

	TEST_ASSERT_EQUAL(H.is_full_body_prosthetic(), TRUE, "the shell is not a full body prosthesis")
	TEST_ASSERT_EQUAL(istype(H.get_heart(), /datum/organ/internal/heart/cell), FALSE, "the shell got a cell heart")
	TEST_ASSERT_EQUAL(H.get_lungs().robotic, 0, "the lungs are robotic")
	TEST_ASSERT_EQUAL(H.get_kidneys().robotic, 0, "the kidneys are robotic")
	TEST_ASSERT_EQUAL(H.get_liver().robotic, 0, "the liver is robotic")
	TEST_ASSERT_EQUAL(H.internal_organs_by_name["eyes"].robotic, 0, "the eyes are robotic")
	TEST_ASSERT_NOTNULL(H.internal_organs_by_name["brain"], "the shell has no brain")
	TEST_ASSERT_NOTNULL(H.internal_organs_by_name["appendix"], "the shell has no appendix")
	// The butchering list is not emptied: teeth must stay, while the skin
	// product refuses on an FBP.
	TEST_ASSERT(locate(/datum/butchering_product/skin) in H.butchering_drops, "the skin butchering product was removed")
	var/datum/butchering_product/teeth/teeth = locate(/datum/butchering_product/teeth) in H.butchering_drops
	TEST_ASSERT_NOTNULL(teeth, "the teeth butchering product was removed")
	TEST_ASSERT(teeth.amount > 0, "the teeth butchering product has no teeth")

// The body still breathes, bleeds, has a pulse, catches disease, can be
// injected and can eat.
/datum/unit_test/fbp/organic_biology/start()
	var/mob/living/carbon/human/H = make_fbp()
	allocate(/mob/living/carbon/human)

	TEST_ASSERT(H.needs_to_breathe(), "the shell does not breathe")
	TEST_ASSERT(H.vessel.get_reagent_amount(BLOOD) > 0, "the shell has no blood")
	H.life_tick = 5
	H.stat = CONSCIOUS
	TEST_ASSERT(H.handle_pulse() != PULSE_NONE, "the shell has no pulse")
	TEST_ASSERT(H.can_be_infected(), "the shell cannot catch disease")

	var/obj/item/weapon/reagent_containers/syringe/S = allocate(/obj/item/weapon/reagent_containers/syringe)
	TEST_ASSERT(H.on_syringe_injection(H, S) != INJECTION_RESULT_FAIL, "the shell could not be injected")

	var/obj/item/weapon/reagent_containers/food/snacks/snack = allocate(/obj/item/weapon/reagent_containers/food/snacks)
	snack.reagents.add_reagent(NUTRIMENT, 5)
	snack.consume(H, 0, FALSE)
	// consume() moves the reagents into the eater in a deferred block; that block
	// is guarded by gcDestroyed, so do the same transfer here synchronously
	// instead of waiting a tick.
	snack.reagents.trans_to(H, min(snack.reagents.total_volume, snack.bitesize))
	TEST_ASSERT(H.reagents.has_reagent(NUTRIMENT), "eating did not put nutriment in the shell")

// With organic lungs the FBP suffocates in vacuum like any human.
/datum/unit_test/fbp/vacuum_suffocation/start()
	var/mob/living/carbon/human/H = make_fbp()
	H.forceMove(run_loc_bottom_left)

	TEST_ASSERT(H.needs_to_breathe(), "the shell does not breathe")
	var/oxy_before = H.getOxyLoss()
	H.suffocate()
	TEST_ASSERT(H.getOxyLoss() > oxy_before, "the shell did not take oxygen damage from suffocating")

// A destroyed robotic limb leaves robot debris and oil, never human gore.
/datum/unit_test/fbp/robot_limb_explode/start()
	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human)
	var/datum/organ/external/arm = H.get_organ(LIMB_RIGHT_ARM)
	arm.robotize(FALSE)
	var/turf/T = get_turf(H)

	arm.explode()

	TEST_ASSERT(locate(/obj/effect/decal/cleanable/blood/gibs/robot) in T, "the robotic arm did not leave robot debris")
	TEST_ASSERT(locate(/obj/effect/decal/cleanable/blood/oil) in T, "the robotic arm did not leave oil")
	for(var/obj/effect/decal/cleanable/blood/gibs/G in T)
		TEST_ASSERT(istype(G, /obj/effect/decal/cleanable/blood/gibs/robot), "a robotic arm left non-robot gore: [G.type]")

// A drug-path amputation (the hypozine no-heart branch calls droplimb(1,1))
// leaves oil for a robotic limb.
/datum/unit_test/fbp/drug_amputation_oil/start()
	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human)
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

	var/datum/reagent/hypozine/R = allocate(/datum/reagent/hypozine)
	R.has_been_hypozined = 1
	R.has_had_heart_explode = 0
	R.dehypozine(H, 30, 1, 1)

	TEST_ASSERT(arm.destspawn, "the robotic arm did not drop")
	TEST_ASSERT(locate(/obj/effect/decal/cleanable/blood/oil) in T, "the dropped robotic arm left no oil")

// A full FBP gibs into robot debris and oil; no human gore.
/datum/unit_test/fbp/fbp_gib/start()
	var/mob/living/carbon/human/H = make_fbp()
	var/turf/T = get_turf(H)

	H.gib()

	TEST_ASSERT(locate(/obj/effect/decal/cleanable/blood/gibs/robot) in T, "gibbing the shell left no robot debris")
	TEST_ASSERT(locate(/obj/effect/decal/cleanable/blood/oil) in T, "gibbing the shell left no oil")
	for(var/obj/effect/decal/cleanable/blood/gibs/G in T)
		TEST_ASSERT(istype(G, /obj/effect/decal/cleanable/blood/gibs/robot), "gibbing the shell left non-robot gore: [G.type]")

// A plain human still gibs into human gore.
/datum/unit_test/fbp/plain_human_gib/start()
	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human)
	var/turf/T = get_turf(H)

	H.gib()

	var/human_gibs = FALSE
	for(var/obj/effect/decal/cleanable/blood/gibs/G in T)
		if(!istype(G, /obj/effect/decal/cleanable/blood/gibs/robot))
			human_gibs = TRUE
	TEST_ASSERT(human_gibs, "gibbing a plain human left no human gore")
	TEST_ASSERT(!locate(/obj/effect/decal/cleanable/blood/gibs/robot) in T, "gibbing a plain human left robot debris")
	TEST_ASSERT(!locate(/obj/effect/decal/cleanable/blood/oil) in T, "gibbing a plain human left oil")

// Robotic damage counts toward health for an FBP; partial prosthetics keep
// the old accounting.
/datum/unit_test/fbp/damage_counts/start()
	var/mob/living/carbon/human/H = make_fbp()
	var/health_before = H.health

	H.apply_damage(40, BRUTE, LIMB_CHEST)
	H.updatehealth()
	TEST_ASSERT(H.health < health_before, "robotic chest damage did not count toward health")

	H.apply_damage(2000, BURN, LIMB_CHEST)
	H.updatehealth()
	TEST_ASSERT_EQUAL(H.stat, DEAD, "burning out the robotic chest did not kill the shell")
	TEST_ASSERT_EQUAL((M_HUSK in H.mutations), FALSE, "the shell was husked by burn damage")

/datum/unit_test/fbp/partial_prosthetic_health_unchanged/start()
	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human)
	var/datum/organ/external/arm = H.get_organ(LIMB_RIGHT_ARM)
	arm.robotize(FALSE)
	var/health_before = H.health

	H.apply_damage(25, BRUTE, LIMB_RIGHT_ARM)
	H.updatehealth()
	TEST_ASSERT_EQUAL(H.health, health_before, "a robotic arm on an organic chest counted toward health")

// Human-only gate; other species can still have single robotic limbs.
/datum/unit_test/fbp/species_gate/start()
	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human, run_loc_bottom_left, "Human")
	TEST_ASSERT(H.can_be_full_body_prosthetic_species(), "a Human cannot be a full body prosthesis")

	var/mob/living/carbon/human/U = allocate(/mob/living/carbon/human, run_loc_bottom_left, "Unathi")
	var/mob/living/carbon/human/surgeon = allocate(/mob/living/carbon/human)
	TEST_ASSERT_EQUAL(U.can_be_full_body_prosthetic_species(), FALSE, "an Unathi can be a full body prosthesis")

	var/datum/surgery_step/limb/robotize/step = allocate(/datum/surgery_step/limb/robotize)
	var/datum/organ/external/chest = U.get_organ(LIMB_CHEST)
	chest.open = 2
	TEST_ASSERT_EQUAL(step.can_use(surgeon, U, LIMB_CHEST, allocate(/obj/item/robot_parts/chest)), 0, "the robotize step accepted an Unathi chest")
	TEST_ASSERT(chest.is_organic(), "the refused Unathi chest conversion still robotized the chest")

	var/datum/organ/external/arm = U.get_organ(LIMB_RIGHT_ARM)
	arm.open = 1
	step.end_step(surgeon, U, LIMB_RIGHT_ARM, allocate(/obj/item/robot_parts/r_arm))
	TEST_ASSERT(arm.is_robotic(), "an Unathi arm could not be robotized")

// Vox cannot become an FBP, through prefs or core robotize surgery.
/datum/unit_test/fbp/vox_cannot_fbp/start()
	var/mob/living/carbon/human/V = allocate(/mob/living/carbon/human, run_loc_bottom_left, "Vox")
	TEST_ASSERT_EQUAL(V.can_be_full_body_prosthetic_species(), FALSE, "a Vox can be a full body prosthesis")

	for(var/datum/organ/external/O in V.organs)
		O.robotize(FALSE)
	V.normalize_fbp_organs()
	for(var/name in list(LIMB_CHEST, LIMB_GROIN, LIMB_HEAD))
		TEST_ASSERT(V.get_organ(name).is_organic(), "a Vox kept a robotic [name] after normalize_fbp_organs()")
	TEST_ASSERT_EQUAL(V.is_full_body_prosthetic(), FALSE, "a Vox counted as a full body prosthesis")

	var/mob/living/carbon/human/surgeon = allocate(/mob/living/carbon/human)
	var/datum/surgery_step/limb/robotize/step = allocate(/datum/surgery_step/limb/robotize)
	var/datum/organ/external/chest = V.get_organ(LIMB_CHEST)
	chest.open = 1
	TEST_ASSERT_EQUAL(step.can_use(surgeon, V, LIMB_CHEST, allocate(/obj/item/robot_parts/chest)), 0, "the robotize step accepted a Vox chest")

// A cable coil must not match the robotize step (only robot parts do).
/datum/unit_test/fbp/cable_coil_does_not_match_robotize/start()
	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human)
	var/mob/living/carbon/human/surgeon = allocate(/mob/living/carbon/human)
	var/datum/organ/external/chest = H.get_organ(LIMB_CHEST)
	chest.open = 1
	chest.status |= ORGAN_BLEEDING
	H.sleeping = 1

	var/obj/item/stack/cable_coil/cable = allocate(/obj/item/stack/cable_coil)
	var/datum/surgery_step/chosen
	for(var/datum/surgery_step/S in surgery_steps)
		if(S.tool_quality(cable, surgeon) && S.can_use(surgeon, H, LIMB_CHEST, cable) && S.is_valid_mutantrace(H))
			chosen = S
			break

	TEST_ASSERT_NOTNULL(chosen, "a cable coil matched no surgery step")
	TEST_ASSERT_EQUAL(chosen.type, /datum/surgery_step/generic/clamp_bleeders, "a cable coil matched [chosen.type] instead of clamping bleeders")

// The robotize surgery replaces one limb in place.
/datum/unit_test/fbp/robotize_surgery/start()
	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human)
	var/datum/organ/external/arm = H.get_organ(LIMB_RIGHT_ARM)
	arm.open = 1

	var/datum/surgery_step/limb/robotize/step = allocate(/datum/surgery_step/limb/robotize)
	var/obj/item/robot_parts/r_arm/part = allocate(/obj/item/robot_parts/r_arm)
	TEST_ASSERT(step.can_use(H, H, LIMB_RIGHT_ARM, part), "the robotize step refused an open organic arm")
	step.end_step(H, H, LIMB_RIGHT_ARM, part)
	TEST_ASSERT(arm.is_robotic(), "the arm was not robotized")
	TEST_ASSERT(!arm.is_organic(), "the arm is still organic")

// A severity-1 EMP briefly paralyses the shell.  There is no cell to drain.
/datum/unit_test/fbp/emp_shutdown/start()
	var/mob/living/carbon/human/H = make_fbp()
	TEST_ASSERT_NULL(H.get_cell(), "the shell has a cell")

	H.emp_act(1)
	TEST_ASSERT_EQUAL(H.paralysis, 3, "a severity-1 EMP did not paralyse the shell for 3 ticks")
	TEST_ASSERT_NULL(H.get_cell(), "the EMP gave the shell a cell")

// Defibrillation gates on a present brain and a heart; both are organic.
/datum/unit_test/fbp/defib_gates/start()
	var/mob/living/carbon/human/H = make_fbp()

	TEST_ASSERT_EQUAL(H.has_brain(), 1, "the shell has no brain")
	TEST_ASSERT_EQUAL(H.has_attached_brain(), 1, "the shell's brain is not attached")
	TEST_ASSERT_EQUAL(istype(H.get_heart(), /datum/organ/internal/heart), TRUE, "the shell has no organic heart")

// Decapitation moves the mind into the dropped head with the brain.
/datum/unit_test/fbp/decap_moves_mind/start()
	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human)
	var/datum/mind/M = give_identity(H)

	var/datum/organ/external/head/head_organ = H.get_organ(LIMB_HEAD)
	var/obj/item/organ/external/head/head_item = head_organ.droplimb(TRUE, TRUE, TRUE, FALSE)

	TEST_ASSERT(istype(head_item), "the head did not come off as an item")
	TEST_ASSERT_NOTNULL(head_item.brainmob, "the dropped head has no brainmob")
	TEST_ASSERT_EQUAL(head_item.brainmob.mind, M, "the mind did not move into the dropped head")
	TEST_ASSERT_EQUAL(M.current, head_item.brainmob, "the mind's current mob is not the dropped brain")

// An FBP clones like any other human; the clone is organic and not an FBP.
/datum/unit_test/fbp/cloning/start()
	var/mob/living/carbon/human/H = make_fbp()
	var/datum/mind/M = give_identity(H)

	var/obj/machinery/cloning/clonepod/pod = allocate(/obj/machinery/cloning/clonepod)
	var/datum/dna2/record/R = allocate(/datum/dna2/record)
	R.dna = H.dna.Clone()
	R.name = H.real_name
	R.ckey = H.ckey
	R.id = copytext(md5(H.real_name), 2, 6)
	R.types = DNA2_BUF_UI|DNA2_BUF_UE|DNA2_BUF_SE
	R.mind = "\ref[M]"

	var/mob/living/carbon/human/clone = pod.growclone(R, null, TRUE, TRUE, TRUE)
	TEST_ASSERT_NOTNULL(clone, "the clonepod did not grow a clone of the shell")
	TEST_ASSERT_EQUAL(ishuman(clone), TRUE, "the clone is not a human")
	TEST_ASSERT_EQUAL(clone.is_full_body_prosthetic(), FALSE, "the clone is a full body prosthesis")
	TEST_ASSERT_EQUAL(istype(clone.get_heart(), /datum/organ/internal/heart/cell), FALSE, "the clone got a cell heart")

// A staff-of-change style monkeyize() turns an FBP into a monkey.
/datum/unit_test/fbp/monkeyize_works/start()
	var/mob/living/carbon/human/H = make_fbp()
	var/obj/structure/closet/C = allocate(/obj/structure/closet)
	H.forceMove(C) // avoid the monkeyize animation sleep
	var/mob/living/carbon/monkey/M = H.monkeyize()
	TEST_ASSERT_NOTNULL(M, "monkeyize() did not make a monkey")
	TEST_ASSERT(ismonkey(M), "monkeyize() made [M.type]")

// The monkey gene (the mutation roll used by genetics) monkeyizes an FBP
// without a runtime.
/datum/unit_test/fbp/monkey_gene_works/start()
	var/mob/living/carbon/human/H = make_fbp()
	var/obj/structure/closet/C = allocate(/obj/structure/closet)
	H.forceMove(C)
	H.dna.SetSEState(MONKEYBLOCK, TRUE)
	domutcheck(H, null, MUTCHK_FORCED)
	var/mob/living/carbon/monkey/M = locate(/mob/living/carbon/monkey) in C
	TEST_ASSERT_NOTNULL(M, "the monkey gene did not monkeyize the shell")

// Humanize() into another species works; the old shell is discarded.
/datum/unit_test/fbp/humanize_works/start()
	var/mob/living/carbon/human/H = make_fbp()
	var/mob/living/carbon/human/U = H.Humanize("Unathi")
	TEST_ASSERT_NOTNULL(U, "Humanize() returned no mob")
	TEST_ASSERT(ishuman(U), "Humanize() made [U.type]")
	TEST_ASSERT_EQUAL(U.species.name, "Unathi", "Humanize() did not make an Unathi")
	TEST_ASSERT_EQUAL(U.is_full_body_prosthetic(), FALSE, "the Humanized body is still a full body prosthesis")
	// A species rebuild keeps the shell's robotic organs; core damage now
	// counts for any species.
	for(var/name in list(LIMB_CHEST, LIMB_GROIN, LIMB_HEAD, LIMB_LEFT_ARM, LIMB_RIGHT_ARM, LIMB_LEFT_HAND, LIMB_RIGHT_HAND, LIMB_LEFT_LEG, LIMB_RIGHT_LEG, LIMB_LEFT_FOOT, LIMB_RIGHT_FOOT))
		TEST_ASSERT(U.get_organ(name).is_robotic(), "the Humanized body lost the robotic [name]")

// A single robotic arm on an otherwise organic human keeps its robotic status
// across a species change with damage transfer, as upstream.
/datum/unit_test/fbp/partial_robotic_arm_carries_over/start()
	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human)
	H.get_organ(LIMB_RIGHT_ARM).robotize()
	H.set_species("Tajaran", transfer_damage = TRUE)

	TEST_ASSERT_EQUAL(H.species.name, "Tajaran", "the species change did not happen")
	TEST_ASSERT(H.get_organ(LIMB_RIGHT_ARM).is_robotic(), "the robotic arm turned organic in the species change")
	TEST_ASSERT(H.get_organ(LIMB_CHEST).is_organic(), "the organic chest turned robotic in the species change")

// A Human -> Human rebuild with damage transfer keeps the robotic core; only
// non-gated species get the core rebuilt organic.
/datum/unit_test/fbp/same_species_rebuild_keeps_robotic_core/start()
	var/mob/living/carbon/human/H = make_fbp()
	var/mob/living/carbon/human/N = allocate(/mob/living/carbon/human)
	N.set_species("Human", transfer_damage = TRUE, target_override = H)

	TEST_ASSERT(N.is_full_body_prosthetic(), "the rebuilt body is not a full body prosthesis")
	TEST_ASSERT(N.get_organ(LIMB_CHEST).is_robotic(), "the rebuilt body lost its robotic chest")

// Lesser Form works on an FBP changeling.
/datum/unit_test/fbp/lesser_form_works/start()
	var/mob/living/carbon/human/H = make_fbp()
	var/datum/mind/M = give_identity(H)
	var/datum/role/changeling/C = allocate(/datum/role/changeling, M, null, null, TRUE)
	C.chem_charges = 100
	var/obj/structure/closet/closet = allocate(/obj/structure/closet)
	H.forceMove(closet)

	var/spell/changeling/lesserform/S = allocate(/spell/changeling/lesserform)
	TEST_ASSERT(S.cast_check(TRUE, H), "Lesser Form refused the shell")
	S.cast(list(H), H)

	TEST_ASSERT_NOTNULL(M.current, "the mind has no mob after Lesser Form")
	TEST_ASSERT(ismonkey(M.current), "Lesser Form made [M.current.type]")
	TEST_ASSERT(M.GetRole(CHANGELING), "the monkey is not a changeling")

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

	TEST_ASSERT_EQUAL(H.species.name, "Unathi", "the transform did not change the species")
	TEST_ASSERT_EQUAL(H.is_full_body_prosthetic(), FALSE, "the transformed body is still a full body prosthesis")
	TEST_ASSERT(H.get_organ(LIMB_CHEST).is_organic(), "the transformed body kept a robotic chest")

// Visual/limb mutations are stripped; fat and husk are not.
/datum/unit_test/fbp/body_mutations_blocked/start()
	var/mob/living/carbon/human/H = make_fbp()
	H.mutations.Add(M_HULK, M_FAT, M_SKELETON, M_BEAK, M_TALONS, M_CLAWS, M_HUSK)
	H.update_mutations()

	for(var/mutation in list(M_HULK, M_SKELETON, M_BEAK, M_TALONS, M_CLAWS))
		TEST_ASSERT(!(mutation in H.mutations), "the shell kept the body mutation [mutation]")
	TEST_ASSERT(M_FAT in H.mutations, "the shell lost M_FAT")
	TEST_ASSERT(M_HUSK in H.mutations, "the shell lost M_HUSK")

// Radiation-storm mutation rolls reach an FBP; non-body mutations stick and
// body mutations are stripped by sanitize_fbp_mutations.  The storm path calls
// randmutb/randmutg then domutcheck (events/radiation_storm.dm:109).
/datum/unit_test/fbp/radiation_mutation_allowed/start()
	var/mob/living/carbon/human/H = make_fbp()
	H.dna.SetSEState(XRAYBLOCK, TRUE)
	domutcheck(H, null, MUTCHK_FORCED)
	TEST_ASSERT(M_XRAY in H.mutations, "the shell could not get the X-ray mutation")

// Stale FBP prefs on a non-gated species must not leave a robotic core.
/datum/unit_test/fbp/non_gated_species_normalized/start()
	var/mob/living/carbon/human/U = allocate(/mob/living/carbon/human, run_loc_bottom_left, "Unathi")
	for(var/datum/organ/external/O in U.organs)
		O.robotize(FALSE)
	U.normalize_fbp_organs()

	for(var/name in list(LIMB_CHEST, LIMB_GROIN, LIMB_HEAD))
		TEST_ASSERT(U.get_organ(name).is_organic(), "an Unathi kept a robotic [name] after normalize_fbp_organs()")
	TEST_ASSERT_EQUAL(U.is_full_body_prosthetic(), FALSE, "an Unathi counted as a full body prosthesis")

// A destroyed head does not undo the body plan.
/datum/unit_test/fbp/destroyed_head_keeps_trait/start()
	var/mob/living/carbon/human/H = make_fbp()
	var/datum/organ/external/head/head = H.get_organ(LIMB_HEAD)
	head.status |= ORGAN_DESTROYED
	head.destspawn = 1

	TEST_ASSERT(H.is_full_body_prosthetic(), "a destroyed head undid the full body prosthesis trait")

// Grafting one organic limb turns the trait off, but the robotic torso's
// damage must still count.
/datum/unit_test/fbp/grafted_organic_limb_health/start()
	var/mob/living/carbon/human/H = make_fbp()
	var/datum/organ/external/arm = H.get_organ(LIMB_RIGHT_ARM)
	arm.fleshify()
	TEST_ASSERT_EQUAL(H.is_full_body_prosthetic(), FALSE, "a grafted organic arm kept the full body prosthesis trait")

	var/health_before = H.health
	H.apply_damage(40, BRUTE, LIMB_CHEST)
	H.updatehealth()
	TEST_ASSERT(H.health < health_before, "the robotic chest stopped counting toward health after an organic graft")

// An organic head with a robotic chest/groin is a normal human with a large
// prosthesis: organic internals, breathing, blood and no FBP rules.
/datum/unit_test/fbp/mixed_core_not_fbp/start()
	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human)
	H.get_organ(LIMB_CHEST).robotize(FALSE)
	H.get_organ(LIMB_GROIN).robotize(FALSE)

	TEST_ASSERT_EQUAL(H.is_full_body_prosthetic(), FALSE, "a mixed core counted as a full body prosthesis")
	TEST_ASSERT_EQUAL(istype(H.get_heart(), /datum/organ/internal/heart/cell), FALSE, "a mixed core got a cell heart")
	TEST_ASSERT_EQUAL(H.needs_to_breathe(), TRUE, "a mixed core does not breathe")
	TEST_ASSERT(H.vessel.get_reagent_amount(BLOOD) > 0, "a mixed core has no blood")
	TEST_ASSERT(H.counts_robotic_damage(), "a mixed core does not count robotic damage")

	var/health_before = H.health
	H.apply_damage(40, BRUTE, LIMB_CHEST)
	H.updatehealth()
	TEST_ASSERT(H.health < health_before, "robotic chest damage stopped counting toward health")

// The shortcut and the core rows round-trip through the external organ_data
// keys; internals are never touched.
/datum/unit_test/fbp/full_body_toggle_roundtrip/start()
	var/datum/preferences/P = allocate(/datum/preferences)
	P.set_fbp_organ_data(TRUE)
	TEST_ASSERT(P.is_full_body_prosthesis_pref(), "the shortcut did not turn the whole body prosthesis pref on")
	for(var/name in list(
		LIMB_LEFT_ARM, LIMB_RIGHT_ARM, LIMB_LEFT_HAND, LIMB_RIGHT_HAND,
		LIMB_LEFT_LEG, LIMB_RIGHT_LEG, LIMB_LEFT_FOOT, LIMB_RIGHT_FOOT,
		LIMB_CHEST, LIMB_GROIN, LIMB_HEAD,
	))
		TEST_ASSERT_EQUAL(P.organ_data[name], "cyborg", "the shortcut left [name] non-robotic")
	TEST_ASSERT_EQUAL(P.organ_data[LIMB_HEART], null, "the shortcut touched the heart")
	TEST_ASSERT_EQUAL(P.organ_data[LIMB_LUNG], null, "the shortcut touched the lungs")

	P.set_fbp_organ_data(FALSE)
	TEST_ASSERT_EQUAL(P.is_full_body_prosthesis_pref(), FALSE, "the shortcut did not turn the pref off")
	TEST_ASSERT_EQUAL(P.organ_data[LIMB_CHEST], null, "disabling left the chest robotic")
	TEST_ASSERT_EQUAL(P.organ_data[LIMB_GROIN], null, "disabling left the groin robotic")
	TEST_ASSERT_EQUAL(P.organ_data[LIMB_HEAD], null, "disabling left the head robotic")

// Setting every external part through the pref keys produces an FBP with
// organic internals.
/datum/unit_test/fbp/pref_keys_make_fbp/start()
	var/datum/preferences/P = allocate(/datum/preferences)
	P.set_fbp_organ_data(TRUE)
	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human)
	P.apply_organ_data(H)

	TEST_ASSERT(H.is_full_body_prosthetic(), "the pref keys did not make a full body prosthesis")
	TEST_ASSERT_EQUAL(istype(H.get_heart(), /datum/organ/internal/heart/cell), FALSE, "the pref keys made a cell heart")

// Core parts only accept Normal/Prosthesis; disallowed values sanitize to
// null instead of amputating a chest or peg-leg'ing a head.
/datum/unit_test/fbp/core_values_sanitize/start()
	var/datum/preferences/P = allocate(/datum/preferences)
	var/datum/preference_setting/enum/organ_data/limb_chest/chest = allocate(/datum/preference_setting/enum/organ_data/limb_chest, P)
	var/datum/preference_setting/enum/organ_data/limb_groin/groin = allocate(/datum/preference_setting/enum/organ_data/limb_groin, P)
	var/datum/preference_setting/enum/organ_data/limb_head/head = allocate(/datum/preference_setting/enum/organ_data/limb_head, P)

	for(var/datum/preference_setting/enum/organ_data/setting in list(chest, groin, head))
		for(var/bad in list("amputated", "peg"))
			setting.setting = setting.sanitize_setting(bad)
			TEST_ASSERT_EQUAL(setting.setting, null, "[setting.sql_name] kept the invalid state [bad]")
			TEST_ASSERT_EQUAL(P.organ_data[setting.sql_name], null, "[setting.sql_name] put the invalid state [bad] in organ_data")

	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human)
	for(var/name in list(LIMB_CHEST, LIMB_GROIN, LIMB_HEAD))
		TEST_ASSERT(H.get_organ(name).is_organic(), "[name] is not organic by default")

// A tampered saved value must be sanitized on the load path, not one save
// later.
/datum/unit_test/fbp/core_db_sanitize/start()
	var/datum/preferences/P = allocate(/datum/preferences)
	var/datum/preference_setting/enum/organ_data/limb_chest/chest = allocate(/datum/preference_setting/enum/organ_data/limb_chest, P)

	chest.setting = chest.load_sql("amputated")
	chest.setting = chest.sanitize_setting(chest.setting)
	TEST_ASSERT_EQUAL(P.organ_data[LIMB_CHEST], null, "a tampered chest value survived the load sanitize")

	// Belt and braces: even if a raw value reaches the spawn loop, a core
	// part is Normal.
	P.organ_data[LIMB_CHEST] = "amputated"
	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human)
	P.apply_organ_data(H)
	TEST_ASSERT_NOTNULL(H.get_organ(LIMB_CHEST), "the spawn loop removed the chest")
	TEST_ASSERT(H.get_organ(LIMB_CHEST).is_existing(), "the spawn loop amputated the chest")
	TEST_ASSERT(H.get_organ(LIMB_CHEST).is_organic(), "the spawn loop robotized the chest")

// A non-gated species cannot set the core through the shortcut or the rows,
// and a core row rejects an invalid state for a Human.
/datum/unit_test/fbp/non_gated_core_rows/start()
	var/datum/preferences/P = prefs_for_species("Vox")
	TEST_ASSERT(!P.set_full_body_prosthesis(TRUE), "the shortcut worked for a Vox")
	TEST_ASSERT_EQUAL(P.organ_data[LIMB_CHEST], null, "the Vox shortcut set the chest")
	TEST_ASSERT_EQUAL(P.organ_data[LIMB_GROIN], null, "the Vox shortcut set the groin")
	TEST_ASSERT_EQUAL(P.organ_data[LIMB_HEAD], null, "the Vox shortcut set the head")
	TEST_ASSERT_EQUAL(P.organ_data[LIMB_LEFT_ARM], null, "the Vox shortcut set the left arm")

	var/datum/preferences_subsection/limbs/L = allocate(/datum/preferences_subsection/limbs, P)
	TEST_ASSERT(!L.handle_input(null, list("target_limb" = "Chest", "target_state" = "Prosthesis")), "the Chest row accepted Prosthesis for a Vox")
	TEST_ASSERT_EQUAL(P.organ_data[LIMB_CHEST], null, "the Vox Chest row set the chest")

	var/datum/preferences/H = prefs_for_species("Human")
	var/datum/preferences_subsection/limbs/HL = allocate(/datum/preferences_subsection/limbs, H)
	TEST_ASSERT(!HL.handle_input(null, list("target_limb" = "Chest", "target_state" = "Amputated")), "the Chest row accepted Amputated for a Human")
	TEST_ASSERT_EQUAL(H.organ_data[LIMB_CHEST], null, "the Human Chest row amputated the chest")

// B1: a robotic groin over its cap must not detach or instantly kill.
/datum/unit_test/fbp/core_groin_overcap/start()
	var/old_limbs = config.limbs_can_break
	config.limbs_can_break = 1
	var/mob/living/carbon/human/H = make_fbp()
	var/datum/organ/external/groin = H.get_organ(LIMB_GROIN)
	groin.take_damage(300, 0)
	config.limbs_can_break = old_limbs

	TEST_ASSERT(groin.is_existing(), "the over-damaged robotic groin was removed")
	TEST_ASSERT(!groin.destspawn, "the over-damaged robotic groin was marked destroyed")
	TEST_ASSERT(H.stat != DEAD, "the over-damaged robotic groin killed the shell")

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

	TEST_ASSERT(!chest.destspawn, "the robotic chest exploded")
	TEST_ASSERT(!groin.destspawn, "the robotic groin exploded")
	TEST_ASSERT(H.stat != DEAD, "exploding the robotic core killed the shell")
	TEST_ASSERT(!locate(/obj/effect/decal/cleanable/blood/gibs/robot) in T, "the robotic core left robot debris")

// B1: the robotic head still explodes as upstream.
/datum/unit_test/fbp/head_explode_upstream/start()
	var/mob/living/carbon/human/H = make_fbp()
	var/datum/organ/external/head/head = H.get_organ(LIMB_HEAD)
	head.explode()
	TEST_ASSERT(head.destspawn, "the robotic head did not explode")

// B2: the husk must survive update_body, or absorb's no-double check misses it.
/datum/unit_test/fbp/absorb_twice_refused/start()
	var/mob/living/carbon/human/H = make_fbp()
	give_identity(H)
	var/mob/living/carbon/human/U = allocate(/mob/living/carbon/human)
	give_identity(U)
	var/datum/role/changeling/C = allocate(/datum/role/changeling, U.mind, null, null, TRUE)
	C.chem_charges = 100

	H.ChangeToHusk()
	H.update_body()
	TEST_ASSERT(M_HUSK in H.mutations, "the husk was lost in update_body")

	var/obj/item/weapon/grab/G = allocate(/obj/item/weapon/grab, U, H)
	G.state = GRAB_KILL
	U.put_in_active_hand(G)
	TEST_ASSERT_EQUAL(U.get_active_hand(), G, "the grab is not in the changeling's hand")
	var/spell/changeling/absorbdna/S = allocate(/spell/changeling/absorbdna)
	TEST_ASSERT(!S.cast_check(TRUE, U, list(H)), "absorb accepted a body that is already a husk")

// B3: M_FAT is allowed on an FBP, so the overeat path does not re-add and
// message every tick.
/datum/unit_test/fbp/fat_not_stripped/start()
	var/mob/living/carbon/human/H = make_fbp()
	H.overeatduration = 600
	H.handle_chemicals_in_body()
	TEST_ASSERT(M_FAT in H.mutations, "the shell did not get M_FAT from overeating")
	H.handle_chemicals_in_body()
	TEST_ASSERT(M_FAT in H.mutations, "the shell lost M_FAT on the next tick")

// I1: teeth and biting survive; the skin entry cannot be harvested.
/datum/unit_test/fbp/butchering_teeth_not_skin/start()
	var/mob/living/carbon/human/H = make_fbp()
	var/datum/butchering_product/skin/S = locate(/datum/butchering_product/skin) in H.butchering_drops
	var/datum/butchering_product/teeth/T = locate(/datum/butchering_product/teeth) in H.butchering_drops
	TEST_ASSERT_NOTNULL(S, "the shell has no skin butchering product")
	TEST_ASSERT_NOTNULL(T, "the shell has no teeth butchering product")
	TEST_ASSERT(T.amount > 0, "the shell's teeth butchering product has no teeth")

	var/turf/bt = get_turf(H)
	for(var/obj/item/stack/sheet/animalhide/A in bt)
		qdel(A)
	S.spawn_result(bt, H)
	TEST_ASSERT(!locate(/obj/item/stack/sheet/animalhide) in bt, "butchering the shell's skin product made a hide")

	var/mob/living/carbon/human/V = allocate(/mob/living/carbon/human)
	TEST_ASSERT(H.can_bite(V), "the shell cannot bite")

	H.stat = DEAD
	H.init_butchering_list()
	TEST_ASSERT(S in H.butchering_drops, "the skin product was lost in init_butchering_list")
	TEST_ASSERT(T in H.butchering_drops, "the teeth product was lost in init_butchering_list")
	var/obj/item/stack/teeth/teeth_item = T.spawn_result(bt, H)
	TEST_ASSERT_NOTNULL(teeth_item, "butchering the shell made no teeth")

// I3: a chest-only beating can push past the chest cap and kill an FBP.
/datum/unit_test/fbp/chest_overcap_kills/start()
	var/old_limbs = config.limbs_can_break
	config.limbs_can_break = 1
	var/mob/living/carbon/human/H = make_fbp()
	var/datum/organ/external/chest = H.get_organ(LIMB_CHEST)
	for(var/i in 1 to 10)
		chest.take_damage(0, 300)
	config.limbs_can_break = old_limbs
	TEST_ASSERT_EQUAL(H.stat, DEAD, "the shell survived a beating that should push the chest past its cap")

// D2: robotic core damage counts for every species.
/datum/unit_test/fbp/robotic_core_counts_all_species/start()
	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human, run_loc_bottom_left, "Unathi")
	var/datum/organ/external/chest = H.get_organ(LIMB_CHEST)
	chest.robotize(FALSE)
	TEST_ASSERT(H.counts_robotic_damage(), "an Unathi's robotic chest does not count robotic damage")
	var/health_before = H.health
	chest.take_damage(50, 0)
	H.updatehealth()
	TEST_ASSERT(H.health < health_before, "an Unathi's robotic chest damage did not count toward health")

// D2: an existing robotic head now counts too.
/datum/unit_test/fbp/robotic_head_counts/start()
	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human)
	var/datum/organ/external/head/head = H.get_organ(LIMB_HEAD)
	head.robotize(FALSE)
	TEST_ASSERT(H.counts_robotic_damage(), "a robotic head does not count robotic damage")
	var/health_before = H.health
	head.take_damage(50, 0)
	H.updatehealth()
	TEST_ASSERT(H.health < health_before, "robotic head damage did not count toward health")

// I5: a partial robotize refreshes health/icons without free-healing.
/datum/unit_test/fbp/partial_robotize_refreshes/start()
	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human)
	var/datum/organ/external/arm = H.get_organ(LIMB_RIGHT_ARM)
	arm.createwound(BRUISE, 30)
	arm.update_damages()
	H.updatehealth()
	arm.open = 1
	var/obj/item/robot_parts/r_arm/part = allocate(/obj/item/robot_parts/r_arm)
	var/datum/surgery_step/limb/robotize/S = allocate(/datum/surgery_step/limb/robotize)
	S.end_step(H, H, LIMB_RIGHT_ARM, part)
	TEST_ASSERT(arm.is_robotic(), "the arm was not robotized")
	TEST_ASSERT(abs(arm.brute_dam - 30) <= 1, "the conversion changed the arm's damage from 30 to [arm.brute_dam]")

// A fresh part must not free-heal existing real wounds; totals are recomputed
// from the wounds, and a later hit adds the robotic-scaled damage.
/datum/unit_test/fbp/robotize_preserves_real_wounds/start()
	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human)
	var/datum/organ/external/arm = H.get_organ(LIMB_RIGHT_ARM)
	arm.open = 1
	arm.createwound(BRUISE, 60)
	arm.update_damages()
	H.updatehealth()
	var/brute_before = arm.brute_dam
	TEST_ASSERT(brute_before >= 59 && brute_before <= 61, "the 60 brute wound left [brute_before] damage")

	var/obj/item/robot_parts/r_arm/part = allocate(/obj/item/robot_parts/r_arm)
	var/datum/surgery_step/limb/robotize/S = allocate(/datum/surgery_step/limb/robotize)
	S.end_step(H, H, LIMB_RIGHT_ARM, part)
	TEST_ASSERT(arm.is_robotic(), "the arm was not robotized")
	TEST_ASSERT(abs(arm.brute_dam - brute_before) <= 0.1, "the conversion free-healed the arm from [brute_before] to [arm.brute_dam]")
	var/brute_after_conversion = arm.brute_dam
	arm.take_damage(5, 0)
	TEST_ASSERT(abs(arm.brute_dam - (brute_after_conversion + 3.3)) <= 0.5, "a robotic arm took [arm.brute_dam - brute_after_conversion] from 5 brute instead of 3.3")

// The part's damage goes only to the target, as real wounds.
/datum/unit_test/fbp/robotize_part_damage_target_only/start()
	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human)
	var/datum/organ/external/arm = H.get_organ(LIMB_RIGHT_ARM)
	var/datum/organ/external/hand = H.get_organ(LIMB_RIGHT_HAND)
	arm.open = 1
	var/obj/item/robot_parts/r_arm/part = allocate(/obj/item/robot_parts/r_arm)
	part.brute_dam = 30
	var/datum/surgery_step/limb/robotize/S = allocate(/datum/surgery_step/limb/robotize)
	S.end_step(H, H, LIMB_RIGHT_ARM, part)
	TEST_ASSERT(arm.is_robotic(), "the arm was not robotized")
	TEST_ASSERT(hand.is_robotic(), "the hand was not robotized")
	TEST_ASSERT(abs(arm.brute_dam - 30) <= 0.1, "the part's 30 brute became [arm.brute_dam] on the arm")
	TEST_ASSERT(hand.brute_dam == 0, "the part's damage leaked to the hand ([hand.brute_dam])")

// The part's sabotage goes only to the target, not the covered hand.
/datum/unit_test/fbp/robotize_sabotage_target_only/start()
	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human)
	var/datum/organ/external/arm = H.get_organ(LIMB_RIGHT_ARM)
	var/datum/organ/external/hand = H.get_organ(LIMB_RIGHT_HAND)
	arm.open = 1
	var/obj/item/robot_parts/r_arm/part = allocate(/obj/item/robot_parts/r_arm)
	part.sabotaged = 1
	var/datum/surgery_step/limb/robotize/S = allocate(/datum/surgery_step/limb/robotize)
	S.end_step(H, H, LIMB_RIGHT_ARM, part)
	TEST_ASSERT(arm.sabotaged, "the part's sabotage did not reach the arm")
	TEST_ASSERT(!hand.sabotaged, "the part's sabotage leaked to the hand")

// I6: robotize takes the part's sabotage and damage like attach().
/datum/unit_test/fbp/robotize_attach_parity/start()
	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human)
	var/datum/organ/external/arm = H.get_organ(LIMB_RIGHT_ARM)
	arm.open = 1
	var/obj/item/robot_parts/r_arm/part = allocate(/obj/item/robot_parts/r_arm)
	part.sabotaged = 1
	part.brute_dam = 10
	part.burn_dam = 5
	var/datum/surgery_step/limb/robotize/S = allocate(/datum/surgery_step/limb/robotize)
	S.end_step(H, H, LIMB_RIGHT_ARM, part)
	TEST_ASSERT(arm.is_robotic(), "the arm was not robotized")
	TEST_ASSERT_EQUAL(arm.sabotaged, 1, "the part's sabotage did not reach the arm")
	TEST_ASSERT_EQUAL(arm.brute_dam, 10, "the part's brute damage did not reach the arm")
	TEST_ASSERT_EQUAL(arm.burn_dam, 5, "the part's burn damage did not reach the arm")

// I6: part contents (chest cell/head flashes) drop instead of being deleted.
/datum/unit_test/fbp/robotize_drops_part_contents/start()
	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human)
	var/datum/organ/external/chest = H.get_organ(LIMB_CHEST)
	chest.open = 1
	var/obj/item/robot_parts/chest/part = allocate(/obj/item/robot_parts/chest)
	var/obj/item/weapon/cell/cell = allocate(/obj/item/weapon/cell, part)
	cell.forceMove(part)
	var/datum/surgery_step/limb/robotize/S = allocate(/datum/surgery_step/limb/robotize)
	S.end_step(H, H, LIMB_CHEST, part)
	TEST_ASSERT(!QDELETED(cell), "the part's cell was deleted with the part")
	TEST_ASSERT_EQUAL(cell.loc, get_turf(H), "the part's cell did not drop on the floor")

// D4: one chest part covers the chest and the groin.
/datum/unit_test/fbp/chest_conversion_covers_groin/start()
	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human)
	var/datum/organ/external/chest = H.get_organ(LIMB_CHEST)
	var/datum/organ/external/groin = H.get_organ(LIMB_GROIN)
	chest.open = 1
	var/obj/item/robot_parts/chest/part = allocate(/obj/item/robot_parts/chest)
	var/datum/surgery_step/limb/robotize/S = allocate(/datum/surgery_step/limb/robotize)
	S.end_step(H, H, LIMB_CHEST, part)
	TEST_ASSERT(chest.is_robotic(), "the chest was not robotized")
	TEST_ASSERT(groin.is_robotic(), "the groin was not robotized with the chest")
	TEST_ASSERT_EQUAL(groin.open, 0, "the groin was left open")
	TEST_ASSERT_EQUAL(groin.cavity, 0, "the groin was left with its cavity open")
	TEST_ASSERT(!H.op_stage.current_organ, "the operation left current_organ set")
	TEST_ASSERT(H.internal_organs_by_name["appendix"], "the chest conversion removed the appendix")

// D4: one arm part covers the arm and the hand.
/datum/unit_test/fbp/arm_conversion_covers_hand/start()
	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human)
	var/datum/organ/external/arm = H.get_organ(LIMB_RIGHT_ARM)
	var/datum/organ/external/hand = H.get_organ(LIMB_RIGHT_HAND)
	arm.open = 1
	var/obj/item/robot_parts/r_arm/part = allocate(/obj/item/robot_parts/r_arm)
	var/datum/surgery_step/limb/robotize/S = allocate(/datum/surgery_step/limb/robotize)
	S.end_step(H, H, LIMB_RIGHT_ARM, part)
	TEST_ASSERT(arm.is_robotic(), "the arm was not robotized")
	TEST_ASSERT(hand.is_robotic(), "the hand was not robotized with the arm")

// D4: an amputated hand is not regenerated by the arm conversion.
/datum/unit_test/fbp/amputated_hand_stays/start()
	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human)
	var/datum/organ/external/arm = H.get_organ(LIMB_RIGHT_ARM)
	var/datum/organ/external/hand = H.get_organ(LIMB_RIGHT_HAND)
	hand.amputated = 1
	hand.destspawn = 1
	hand.status |= ORGAN_DESTROYED
	arm.open = 1
	var/obj/item/robot_parts/r_arm/part = allocate(/obj/item/robot_parts/r_arm)
	var/datum/surgery_step/limb/robotize/S = allocate(/datum/surgery_step/limb/robotize)
	S.end_step(H, H, LIMB_RIGHT_ARM, part)
	TEST_ASSERT(arm.is_robotic(), "the arm was not robotized")
	TEST_ASSERT(!hand.is_robotic(), "the arm conversion robotized the amputated hand")
	TEST_ASSERT(!hand.is_existing(), "the arm conversion regenerated the amputated hand")

// D4: an already-robotic hand is skipped (its damage state is not reset).
/datum/unit_test/fbp/robotic_hand_skipped/start()
	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human)
	var/datum/organ/external/arm = H.get_organ(LIMB_RIGHT_ARM)
	var/datum/organ/external/hand = H.get_organ(LIMB_RIGHT_HAND)
	hand.robotize(FALSE)
	hand.status |= ORGAN_BROKEN
	arm.open = 1
	var/obj/item/robot_parts/r_arm/part = allocate(/obj/item/robot_parts/r_arm)
	var/datum/surgery_step/limb/robotize/S = allocate(/datum/surgery_step/limb/robotize)
	S.end_step(H, H, LIMB_RIGHT_ARM, part)
	TEST_ASSERT(hand.is_robotic(), "the hand is not robotic")
	TEST_ASSERT(hand.status & ORGAN_BROKEN, "the arm conversion reset the robotic hand's broken state")

// D4: targeting a hand alone still converts just the hand.
/datum/unit_test/fbp/hand_only_targeting/start()
	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human)
	var/datum/organ/external/arm = H.get_organ(LIMB_RIGHT_ARM)
	var/datum/organ/external/hand = H.get_organ(LIMB_RIGHT_HAND)
	hand.open = 1
	var/obj/item/robot_parts/r_arm/part = allocate(/obj/item/robot_parts/r_arm)
	var/datum/surgery_step/limb/robotize/S = allocate(/datum/surgery_step/limb/robotize)
	S.end_step(H, H, LIMB_RIGHT_HAND, part)
	TEST_ASSERT(hand.is_robotic(), "the hand was not robotized")
	TEST_ASSERT(arm.is_organic(), "the hand conversion robotized the arm too")

// D4: six parts complete the whole body.
/datum/unit_test/fbp/full_conversion_six_parts/start()
	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human)
	var/list/zones = list(LIMB_CHEST, LIMB_HEAD, LIMB_LEFT_ARM, LIMB_RIGHT_ARM, LIMB_LEFT_LEG, LIMB_RIGHT_LEG)
	var/list/part_types = list(/obj/item/robot_parts/chest, /obj/item/robot_parts/head, /obj/item/robot_parts/l_arm, /obj/item/robot_parts/r_arm, /obj/item/robot_parts/l_leg, /obj/item/robot_parts/r_leg)
	var/datum/surgery_step/limb/robotize/S = allocate(/datum/surgery_step/limb/robotize)
	for(var/i = 1 to 6)
		var/datum/organ/external/O = H.get_organ(zones[i])
		O.open = 1
		var/part_type = part_types[i]
		var/obj/item/robot_parts/part = allocate(part_type)
		S.end_step(H, H, zones[i], part)
	for(var/datum/organ/external/O in H.organs)
		if(O.cosmetic_only)
			continue
		TEST_ASSERT(O.is_robotic(), "six parts did not robotize [O.name]")
	TEST_ASSERT(H.is_full_body_prosthetic(), "six parts did not make a full body prosthesis")

// I8: a robot part on an open chest is picked by do_surgery as robotize, not
// cavity/place_item.
/datum/unit_test/fbp/do_surgery_picks_robotize/start()
	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human)
	var/obj/machinery/optable/T = allocate(/obj/machinery/optable)
	var/mob/living/carbon/human/U = allocate(/mob/living/carbon/human)
	H.Paralyse(100)
	H.lying = TRUE
	U.zone_sel = allocate(/obj/abstract/screen/zone_sel)
	U.zone_sel.selecting = LIMB_CHEST
	U.a_intent = I_HELP
	var/datum/organ/external/chest = H.get_organ(LIMB_CHEST)
	chest.open = 1
	var/obj/item/robot_parts/chest/part = allocate(/obj/item/robot_parts/chest)
	U.put_in_active_hand(part)
	var/datum/surgery_step/chosen
	for(var/datum/surgery_step/S in surgery_steps)
		if(S.tool_quality(part, U) && S.can_use(U, H, LIMB_CHEST, part) && S.is_valid_mutantrace(H))
			chosen = S
			break
	TEST_ASSERT_EQUAL("[chosen && chosen.type]", "/datum/surgery_step/limb/robotize", "a robot chest part on an open chest picked [chosen && chosen.type]")
	var/chosen_duration = chosen.duration
	chosen.duration = 1
	TEST_ASSERT(H.lying, "the patient is not lying down")
	TEST_ASSERT(T in H.loc, "the patient is not on the operating table")
	TEST_ASSERT(locate(/obj/machinery/optable) in H.loc, "there is no operating table under the patient")
	TEST_ASSERT(can_operate(H, U, part), "the surgeon cannot operate")
	TEST_ASSERT(do_surgery(H, U, part, SURGERY_SUCCESS_ALWAYS), "the robotize surgery did not succeed")
	chosen.duration = chosen_duration
	TEST_ASSERT_EQUAL(chest.open, 0, "the chest was left open")
	TEST_ASSERT_EQUAL(chest.brute_dam, 0, "the conversion damaged the chest")
	TEST_ASSERT(chest.is_robotic(), "the chest was not robotized")
	TEST_ASSERT_EQUAL(chest.cavity, 0, "the chest was left with its cavity open")

	// With the cavity fully opened, the same part is an explicit cavity item.
	// That is fine: robotize is the open=1 path, and a deliberately opened
	// cavity is the item-insertion state.
	var/mob/living/carbon/human/H2 = allocate(/mob/living/carbon/human)
	allocate(/obj/machinery/optable)
	H2.Paralyse(100)
	H2.lying = TRUE
	var/datum/organ/external/chest2 = H2.get_organ(LIMB_CHEST)
	chest2.open = 3 // encased chest
	chest2.cavity = 1
	var/obj/item/robot_parts/chest/part2 = allocate(/obj/item/robot_parts/chest)
	U.put_in_active_hand(part2)
	var/datum/surgery_step/chosen2
	for(var/datum/surgery_step/S in surgery_steps)
		if(S.tool_quality(part2, U) && S.can_use(U, H2, LIMB_CHEST, part2) && S.is_valid_mutantrace(H2))
			chosen2 = S
			break
	TEST_ASSERT_EQUAL("[chosen2 && chosen2.type]", "/datum/surgery_step/cavity/place_item", "a robot chest part in an opened cavity picked [chosen2 && chosen2.type]")
	var/chosen2_duration = chosen2.duration
	chosen2.duration = 1
	TEST_ASSERT(can_operate(H2, U, part2), "the surgeon cannot operate on the opened cavity")
	TEST_ASSERT(do_surgery(H2, U, part2, SURGERY_SUCCESS_ALWAYS), "the cavity insertion did not succeed")
	chosen2.duration = chosen2_duration
	TEST_ASSERT(!chest2.is_robotic(), "the cavity insertion robotized the chest")
	TEST_ASSERT(chest2.hidden == part2, "the part was not hidden in the cavity")

// west3436 review of #39806, point 1.
// butterfly_skin/on_touch() used to loop on pick(H.organs) until it found a part
// that is neither robotic nor a peg.  A full body prosthesis has none, so the
// loop never ended (BYOND reported "Infinite loop suspected" and the world
// stopped).  It now stops once every part has been tried.
/datum/unit_test/fbp/butterfly_skin_full_shell_no_hang/start()
	var/mob/living/carbon/human/H = make_fbp()
	var/datum/disease2/effect/butterfly_skin/effect = allocate(/datum/disease2/effect/butterfly_skin)
	effect.count = 1
	effect.skip = FALSE
	var/obj/item/weapon/pen/pen = allocate(/obj/item/weapon/pen)
	var/brute_before = H.getBruteLoss()

	// This call used to spin forever on a full shell (stage_3.dm:447-452).
	effect.on_touch(H, H, pen, BUMP)

	// Every part is robotic, so there is no skin to shear and no damage either way.
	TEST_ASSERT(H.getBruteLoss() == brute_before, "the touch damaged a shell with no organic part")

// The "every part tried" exit must not discard an organic part that happened to
// be the last one picked, or one touch in eleven would silently do nothing on a
// body with a single organic limb left.
/datum/unit_test/fbp/butterfly_skin_hits_last_organic_part/start()
	var/mob/living/carbon/human/H = make_fbp()
	var/datum/organ/external/arm = H.get_organ(LIMB_RIGHT_ARM)
	arm.fleshify()
	TEST_ASSERT(arm.is_organic(), "the fleshified arm is not organic")
	var/datum/disease2/effect/butterfly_skin/effect = allocate(/datum/disease2/effect/butterfly_skin)
	effect.count = 1
	effect.skip = FALSE
	var/obj/item/weapon/pen/pen = allocate(/obj/item/weapon/pen)

	// 30 touches would sever a limb that is allowed to break; the damage total is
	// what matters here, so keep the arm attached.
	var/old_limbs = config.limbs_can_break
	config.limbs_can_break = 0

	for(var/i in 1 to 30)
		var/brute_before = arm.brute_dam
		effect.on_touch(H, H, pen, BUMP)
		if(arm.brute_dam <= brute_before)
			TEST_FAIL("stage_3.dm:449: touch [i] of 30 did no damage to the only organic part. The loop exit dropped an organic E because every part had been checked.")
			break

	config.limbs_can_break = old_limbs

// west3436 review of #39806, point 2.
// robotize() (organ_external.dm:1093) clears BROKEN/BLEEDING/SPLINTED/CUT_AWAY/
// ATTACHABLE/DESTROYED/PEG/MALFUNCTIONING and sets ORGAN_ROBOT, but never clears
// ORGAN_DEAD or ORGAN_MUTATED.  is_usable() (organ_external.dm:1283) rejects
// both, so a necrotic limb runs through the new in-place conversion and is left
// attached, robotic and unusable, while amputate+attach gives a working limb.
/datum/unit_test/fbp/robotize_necrotic_limb_usable/start()
	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human)
	var/datum/organ/external/arm = H.get_organ(LIMB_LEFT_ARM)
	var/datum/organ/external/hand = H.get_organ(LIMB_LEFT_HAND)

	// Necrosis as an untreated infection leaves it (organ_external.dm:661), plus
	// a mutation, which is_usable() also rejects.
	arm.status |= ORGAN_DEAD
	arm.status |= ORGAN_MUTATED
	hand.status |= ORGAN_DEAD
	TEST_ASSERT(!arm.is_usable(), "a necrotic arm is usable")
	TEST_ASSERT(!hand.is_usable(), "a necrotic hand is usable")

	arm.open = 1
	var/obj/item/robot_parts/l_arm/part = allocate(/obj/item/robot_parts/l_arm)
	var/datum/surgery_step/limb/robotize/S = allocate(/datum/surgery_step/limb/robotize)
	S.end_step(H, H, LIMB_LEFT_ARM, part)

	TEST_ASSERT(arm.is_robotic(), "the arm was not robotized")
	TEST_ASSERT(hand.is_robotic(), "the hand was not robotized")
	TEST_ASSERT(!(arm.status & ORGAN_MUTATED), "the conversion kept ORGAN_MUTATED on the arm")
	if(!arm.is_usable())
		TEST_FAIL("organ_external.dm:1093: robotize() left the converted left arm with ORGAN_DEAD set (status [arm.status]), so is_usable() is false and the arm stays unusable. The ORGAN_DEAD bit should be cleared on conversion.")
	if(!hand.is_usable())
		TEST_FAIL("organ_external.dm:1093: robotize() left the converted left hand with ORGAN_DEAD set (status [hand.status]), so is_usable() is false and the hand cannot hold anything. The ORGAN_DEAD bit should be cleared on conversion.")

// west3436 review of #39806, point 3.
// The species-change gate used to clear the FBP core only when
// is_full_body_prosthesis_pref() was true, i.e. when all 11 parts were robotic.
// With just the chest (or head) set to Prosthesis the robotic core survived a
// switch to a species that cannot be an FBP: the Chest/Groin/Head rows were
// hidden and the preview kept drawing the robotic part.
/datum/unit_test/fbp/partial_core_cleared_on_species_change/start()
	// init_datums() so clear_fbp_core()'s update_preview_icon() has every
	// preference it reads.
	var/datum/preferences/P = allocate(/datum/preferences)
	P.init_datums()
	var/datum/preference_setting/enum/organ_data/limb_chest/chest = P.get_pref_datum(/datum/preference_setting/enum/organ_data/limb_chest)
	var/datum/preference_setting/enum/organ_data/limb_left_arm/l_arm = P.get_pref_datum(/datum/preference_setting/enum/organ_data/limb_left_arm)
	var/datum/preference_setting/enum/organ_data/limb_right_leg/r_leg = P.get_pref_datum(/datum/preference_setting/enum/organ_data/limb_right_leg)
	chest.set_setting("cyborg")
	l_arm.set_setting("cyborg")
	r_leg.set_setting("cyborg")
	TEST_ASSERT_EQUAL(P.organ_data[LIMB_CHEST], "cyborg", "the chest pref was not set")
	TEST_ASSERT_EQUAL(P.is_full_body_prosthesis_pref(), FALSE, "a partial core counted as a full shell")

	// Vox has no CAN_BE_FBP, so the partial core has to go and the limbs stay.
	P.drop_unsupported_fbp_core("Vox")
	TEST_ASSERT_EQUAL(P.organ_data[LIMB_CHEST], null, "a partial robotic chest survived the switch to Vox")
	TEST_ASSERT_EQUAL(P.organ_data[LIMB_GROIN], null, "the groin was not cleared for Vox")
	TEST_ASSERT_EQUAL(P.organ_data[LIMB_HEAD], null, "the head was not cleared for Vox")
	TEST_ASSERT_EQUAL(P.organ_data[LIMB_LEFT_ARM], "cyborg", "the left arm pref was cleared for Vox")
	TEST_ASSERT_EQUAL(P.organ_data[LIMB_RIGHT_LEG], "cyborg", "the right leg pref was cleared for Vox")

	// A species that can be an FBP keeps the partial core as it is.
	var/datum/preferences/H = allocate(/datum/preferences)
	H.init_datums()
	var/datum/preference_setting/enum/organ_data/limb_chest/chest2 = H.get_pref_datum(/datum/preference_setting/enum/organ_data/limb_chest)
	chest2.set_setting("cyborg")
	H.drop_unsupported_fbp_core("Human")
	TEST_ASSERT_EQUAL(H.organ_data[LIMB_CHEST], "cyborg", "a Human lost its partial robotic core")

// west3436 review of #39806, point 5 (the extra issue comment).
// emp_act() is upstream again: 15 brute per robotic part on a severity-1 EMP,
// 9.9 after the 0.66 robotic multiplier at organ_external.dm:190.  Only the
// robotic core parts (chest, groin, head) count toward health, so one grenade
// costs a full shell 3 x 9.9 = 29.7 health instead of 11 x 9.9 = 108.9.
/datum/unit_test/fbp/emp_damage_full_shell/start()
	var/mob/living/carbon/human/H = make_fbp()
	var/health_before = H.health
	TEST_ASSERT_EQUAL(health_before, 100, "the shell does not start at full health")

	// take_damage() can move half of a hit into an internal organ on a 5% roll;
	// parked so the total is deterministic.  This is the flake guard.
	var/list/parked = park_core_internals(H)

	H.emp_act(1)
	// The knockout itself is intended and covered by emp_shutdown.
	TEST_ASSERT_EQUAL(H.paralysis, 3, "the EMP did not paralyse the shell")
	restore_core_internals(H, parked)

	H.updatehealth()
	// 3 core parts x 15 x 0.66 = 29.7, so health lands on 70.3.
	TEST_ASSERT(H.stat != DEAD, "one EMP grenade killed the shell")
	TEST_ASSERT(H.health >= 65 && H.health <= 75, "one EMP grenade took the shell to [H.health] health instead of about 70")

// A robotic limb on an organic chest does not count toward health, so it keeps
// the upstream EMP damage (15 brute, 9.9 after the robotic multiplier).
/datum/unit_test/fbp/emp_damage_organic_chest_limb/start()
	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human)
	var/datum/organ/external/arm = H.get_organ(LIMB_RIGHT_ARM)
	arm.robotize(FALSE)
	TEST_ASSERT(arm.is_robotic(), "the arm is not robotic")
	TEST_ASSERT(!H.counts_robotic_damage(arm), "a robotic limb on an organic chest counts robotic damage")
	TEST_ASSERT_EQUAL(arm.brute_dam, 0, "the robotic arm starts damaged")
	var/health_before = H.health

	H.emp_act(1)

	TEST_ASSERT(abs(arm.brute_dam - 9.9) <= 0.5, "the EMP did [arm.brute_dam] brute to the robotic arm instead of 9.9")
	H.updatehealth()
	TEST_ASSERT(H.health == health_before, "the robotic arm's EMP damage counted toward health")

// Limb damage is the same on a full shell as on anyone else: only the robotic
// core counts toward health.
/datum/unit_test/fbp/robotic_limb_damage_not_in_health/start()
	var/mob/living/carbon/human/H = make_fbp()
	var/datum/organ/external/arm = H.get_organ(LIMB_RIGHT_ARM)
	var/datum/organ/external/chest = H.get_organ(LIMB_CHEST)
	TEST_ASSERT(chest.is_robotic(), "the shell's chest is not robotic")
	var/health_before = H.health

	arm.take_damage(20)
	H.updatehealth()
	TEST_ASSERT(arm.brute_dam > 0, "the robotic arm took no damage")
	TEST_ASSERT_EQUAL(H.health, health_before, "robotic limb damage counted toward the shell's health")

	var/list/parked = park_core_internals(H)
	chest.take_damage(20)
	restore_core_internals(H, parked)
	H.updatehealth()
	TEST_ASSERT(H.health < health_before, "robotic chest damage did not count toward health")
	TEST_ASSERT(abs((health_before - H.health) - 13.2) <= 0.1, "20 brute on the robotic chest cost [health_before - H.health] health instead of 13.2")
