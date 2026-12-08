// Full Body Prosthesis support.
//
// An FBP is a normal human inside a fully robotic external shell.  The species
// stays Human, so clothing restrictions, job whitelists and isjusthuman()
// checks keep working; the internals stay organic unless organ surgery swaps
// them for printable cyber organs.
//
// The state is derived from the external organs rather than stored in a flag:
// all existing external organs must be robotic, including the chest, groin and
// head.  Missing limbs do not undo it.

// A strong EMP briefly knocks the platform out.  Paralysis is in Life ticks
// (roughly two seconds each).
#define FBP_EMP_PARALYSIS_TICKS 3

// Only species with robotic body sprites can use the full conversion.
/proc/species_supports_fbp(var/datum/species/S)
	return S && (S.anatomy_flags & CAN_BE_FBP)

/mob/living/carbon/human/proc/can_be_full_body_prosthetic_species()
	return species_supports_fbp(species)

// A non-gated species can still have robotic limbs, but not a robotic core.
// Normalize stale preference data instead of leaving a robot-cored body.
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

// Whether a robotic part's damage should count toward health.
// Robotic core parts (chest, groin, head) always count, for every species.
// Robotic limbs count only when the chest is robotic, so a single prosthetic
// arm on an organic chest stays cosmetic as before.  With no argument, this
// reports whether the body has any robotic core part at all (used to key the
// no-husk rule).
/mob/living/carbon/human/proc/counts_robotic_damage(var/datum/organ/external/O)
	if(O)
		if(O.name in list(LIMB_CHEST, LIMB_GROIN, LIMB_HEAD))
			return O.is_robotic()
		var/datum/organ/external/chest = organs_by_name[LIMB_CHEST]
		return O.is_robotic() && chest && chest.is_robotic()
	for(var/name in list(LIMB_CHEST, LIMB_GROIN, LIMB_HEAD))
		var/datum/organ/external/core = organs_by_name[name]
		if(core && core.is_existing() && core.is_robotic())
			return TRUE
	return FALSE

// Called when a body crosses the "all external parts robotic" line.  The skin
// product refuses, but meat from the organic internals is still available;
// internals are still removed with organ surgery.
/mob/living/carbon/human/proc/refresh_full_body_prosthesis()
	if(!is_full_body_prosthetic())
		return
	sanitize_fbp_mutations()
	updatehealth()
	update_icons()

// -- EMP ------------------------------------------------------------------

// Keep the per-limb malfunction from human_defense, then add the whole-body
// knockout.  There is no cell to drain; the internals are organic.
/mob/living/carbon/human/proc/full_body_prosthetic_emp(var/severity)
	if(!is_full_body_prosthetic() || severity > 1)
		return
	Paralyse(FBP_EMP_PARALYSIS_TICKS)

// -- Mutation gate ---------------------------------------------------------

// Mutations that visibly change the organic body or limb shape.  The shell has
// no organic exterior for them to change.  M_FAT and M_HUSK are deliberately
// not stripped: fat can be a roundstart disability (re-adding it every tick
// would spam), and husk is changeling absorb state.  The monkey gene is a
// transformation (monkeyize), not a body mutation, so it is absent too.
/mob/living/carbon/human/proc/is_body_mutation(var/mutation)
	return mutation in list(M_HULK, M_SKELETON, M_BEAK, M_TALONS, M_CLAWS, M_STONE_SKIN, M_MORPH)

/mob/living/carbon/human/proc/sanitize_fbp_mutations()
	if(!is_full_body_prosthetic())
		return
	for(var/mutation in mutations.Copy())
		if(is_body_mutation(mutation))
			mutations -= mutation

#undef FBP_EMP_PARALYSIS_TICKS
