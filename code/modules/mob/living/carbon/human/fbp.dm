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

// Whether robotic part damage should count toward health.  This deliberately
// does not require the whole-body trait, so grafting one organic limb cannot
// make the robotic torso's damage disappear.
/mob/living/carbon/human/proc/counts_robotic_damage()
	if(!can_be_full_body_prosthetic_species())
		return FALSE
	var/datum/organ/external/chest = organs_by_name[LIMB_CHEST]
	return chest && chest.is_robotic()

// Replace one internal organ with another type, keeping the organ lists
// consistent (the datum's New() only fills internal_organs, not the by-name
// lookup).
/mob/living/carbon/human/proc/delete_internal_organ(var/organ_tag)
	var/datum/organ/internal/old = internal_organs_by_name[organ_tag]
	if(!old)
		return
	var/datum/organ/external/parent = organs_by_name[old.parent_organ]
	if(parent)
		parent.internal_organs -= old
	internal_organs -= old
	internal_organs_by_name -= organ_tag
	qdel(old)

/mob/living/carbon/human/proc/replace_internal_organ(var/organ_tag, var/organ_type)
	delete_internal_organ(organ_tag)
	var/datum/organ/internal/new_organ = new organ_type(src)
	internal_organs_by_name[organ_tag] = new_organ
	return new_organ

// Called when a body crosses the "all external parts robotic" line.  The
// shell no longer drops organic meat or skin; internals are still removed with
// organ surgery.
/mob/living/carbon/human/proc/refresh_full_body_prosthesis()
	if(!is_full_body_prosthetic())
		return
	sanitize_fbp_mutations()
	butchering_drops = list()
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

// Mutations that change an organic body.  The shell has no organic exterior
// for them to change.
/mob/living/carbon/human/proc/is_body_mutation(var/mutation)
	return mutation in list(M_HULK, M_FAT, M_SKELETON, M_BEAK, M_TALONS, M_CLAWS, M_STONE_SKIN, M_MORPH, M_HUSK)

/mob/living/carbon/human/proc/sanitize_fbp_mutations()
	if(!is_full_body_prosthetic())
		return
	for(var/mutation in mutations.Copy())
		if(is_body_mutation(mutation))
			mutations -= mutation

#undef FBP_EMP_PARALYSIS_TICKS
