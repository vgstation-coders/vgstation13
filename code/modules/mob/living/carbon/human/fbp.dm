// Full Body Prosthesis support: a normal human inside a fully robotic external shell, derived from the external organs.

/// A strong EMP briefly knocks the platform out; paralysis is in Life ticks (roughly two seconds each).
#define FBP_EMP_PARALYSIS_TICKS 3

/proc/species_supports_fbp(var/datum/species/S)
	return S && (S.anatomy_flags & CAN_BE_FBP)

/mob/living/carbon/human/proc/can_be_full_body_prosthetic_species()
	return species_supports_fbp(species)

/// Strips a robotic core from a species that cannot have one, so stale preference data cannot leave a robot-cored body.
/mob/living/carbon/human/proc/normalize_fbp_organs()
	if(can_be_full_body_prosthetic_species())
		return
	for(var/name in list(LIMB_CHEST, LIMB_GROIN, LIMB_HEAD))
		var/datum/organ/external/O = organs_by_name[name]
		if(O && O.is_robotic())
			O.fleshify()
			O.species = null

/mob/living/carbon/human/proc/is_full_body_prosthetic()
	if(!can_be_full_body_prosthetic_species())
		return FALSE
	var/datum/organ/external/chest = organs_by_name[LIMB_CHEST]
	var/datum/organ/external/groin = organs_by_name[LIMB_GROIN]
	var/datum/organ/external/head = organs_by_name[LIMB_HEAD]
	// A destroyed or missing core part does not undo the body plan.
	if(!chest || (chest.is_existing() && !chest.is_robotic()))
		return FALSE
	if(!groin || (groin.is_existing() && !groin.is_robotic()))
		return FALSE
	if(!head || (head.is_existing() && !head.is_robotic()))
		return FALSE
	for(var/datum/organ/external/O in organs)
		if(O.cosmetic_only || !O.is_existing())
			continue
		if(!O.is_robotic())
			return FALSE
	return TRUE

/// Whether a robotic part's damage counts toward health: only the robotic core does; with no argument, whether the body has any robotic core part.
/mob/living/carbon/human/proc/counts_robotic_damage(var/datum/organ/external/O)
	var/static/list/core_names = list(LIMB_CHEST, LIMB_GROIN, LIMB_HEAD)
	if(O)
		return (O.name in core_names) && O.is_robotic()
	for(var/name in core_names)
		var/datum/organ/external/core = organs_by_name[name]
		if(core && core.is_existing() && core.is_robotic())
			return TRUE
	return FALSE

/// Called when a body crosses the "all external parts robotic" line; skin products refuse but the organic internals still yield meat.
/mob/living/carbon/human/proc/refresh_full_body_prosthesis()
	if(!is_full_body_prosthetic())
		return
	sanitize_fbp_mutations()
	updatehealth()
	update_icons()


/// Keeps the per-limb malfunction from human_defense and adds a whole-body knockout; there is no cell to drain.
/mob/living/carbon/human/proc/full_body_prosthetic_emp(var/severity)
	if(!is_full_body_prosthetic() || severity > 1)
		return
	Paralyse(FBP_EMP_PARALYSIS_TICKS)


/// Mutations that visibly change the organic body or limb shape; M_FAT, M_HUSK and the monkey gene are deliberately left out.
/mob/living/carbon/human/proc/is_body_mutation(var/mutation)
	return mutation in list(M_HULK, M_SKELETON, M_BEAK, M_TALONS, M_CLAWS, M_STONE_SKIN, M_MORPH)

/mob/living/carbon/human/proc/sanitize_fbp_mutations()
	if(!is_full_body_prosthetic())
		return
	for(var/mutation in mutations.Copy())
		if(is_body_mutation(mutation))
			mutations -= mutation

#undef FBP_EMP_PARALYSIS_TICKS
