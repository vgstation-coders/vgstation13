// Full Body Prosthesis support.
//
// An FBP is a normal human whose external body has been entirely replaced by
// robotic parts.  It is deliberately not a species: keeping the Human species
// datum leaves clothing restrictions, job whitelists and isjusthuman() checks
// working exactly as they do for everyone else.
//
// The state is derived from the limbs rather than stored in a separate flag:
// a human is an FBP once every existing external organ is robotic and the
// chest, groin and head are robotic too.  Missing limbs do not undo it, so a
// robot that loses an arm stays a robot.

// A strong EMP shuts the whole platform down for a moment and eats into the
// heart cell.  Paralysis is in Life ticks (roughly two seconds each), so this
// is a few seconds of knockout.
#define FBP_EMP_PARALYSIS_TICKS 3
#define FBP_EMP_CELL_DRAIN_FRACTION 0.5

// Only species with robotic body sprites can use the full conversion.
/proc/species_supports_fbp(var/datum/species/S)
	return S && (S.anatomy_flags & CAN_BE_FBP)

/mob/living/carbon/human/proc/can_be_full_body_prosthetic_species()
	return species_supports_fbp(species)

// A non-gated species can still have robotic limbs, but not a robotic core.
// Normalize any stale preference data instead of leaving an FBP-shaped body
// whose damage would not count.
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
	// A destroyed or missing core part does not undo the body plan; it just
	// is not there to check.  This keeps the trait on a decapitated robot.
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
// does not require the whole-body trait: a robot-core body must never reach a
// state where its torso damage is ignored, even if one organic limb was
// grafted on.
/mob/living/carbon/human/proc/counts_robotic_damage()
	if(!can_be_full_body_prosthetic_species())
		return FALSE
	var/datum/organ/external/chest = organs_by_name[LIMB_CHEST]
	return chest && chest.is_robotic()

// True when at least one still-living organ is biological.  Used by cloning:
// any organic part is enough to read the person's DNA the normal way.
/mob/living/carbon/human/proc/has_organic_organ()
	for(var/datum/organ/external/O in organs)
		if(O.is_existing() && O.is_organic())
			return TRUE
	for(var/datum/organ/internal/I in internal_organs)
		if(I.robotic < 2)
			return TRUE
	return FALSE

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

// Turn an ordinary human into an FBP at spawn.  All external parts must
// already be robotic; this installs the matching robotic internals (the brain
// is left alone, so an organic brain is fine) and strips the organic-only
// body fluids.
/mob/living/carbon/human/proc/make_full_body_prosthetic()
	if(!is_full_body_prosthetic())
		return FALSE

	replace_internal_organ("heart", /datum/organ/internal/heart/cell)
	replace_internal_organ("lungs", /datum/organ/internal/lungs/filter)
	replace_internal_organ("kidneys", /datum/organ/internal/kidney/filter)
	var/datum/organ/internal/liver/liver = replace_internal_organ("liver", /datum/organ/internal/liver)
	liver?.mechanize()
	var/datum/organ/internal/eyes/eyes = replace_internal_organ("eyes", /datum/organ/internal/eyes)
	eyes?.mechanize()
	// The appendix is vestigial; a fully mechanical body simply does not have
	// one, and leaving it organic would keep the whole body clonable.
	delete_internal_organ("appendix")

	// Cosmetic external organs (for example a Vox tail) use the existing
	// robotic tail states.
	for(var/datum/organ/external/cosmetic in cosmetic_organs)
		cosmetic.robotize(FALSE)
	for(var/datum/organ/external/tail/tail_organ in cosmetic_organs)
		tail_organ.update_tail(src)

	sanitize_fbp_mutations()
	strip_organic_fluids()
	updatehealth()
	update_icons()
	return TRUE

// Called whenever a body may have just crossed the "all limbs robotic" line
// (spawn conversion or the robotize surgery).
/mob/living/carbon/human/proc/refresh_full_body_prosthesis()
	if(is_full_body_prosthetic())
		sanitize_fbp_mutations()
		strip_organic_fluids()
		updatehealth()
		update_icons()

/mob/living/carbon/human/proc/strip_organic_fluids()
	if(vessel)
		vessel.clear_reagents()
	virus2 = list()
	butchering_drops = list() //No organic meat or skin from a metal body.

// -- Survival rules -------------------------------------------------------
// The rules themselves live as short guards at the original call sites
// (needs_to_breathe, handle_blood, handle_pulse, feels_pain, can_be_infected,
// handle_stomach, handle_chemicals_in_body, undergoing_hypothermia,
// get_body_temperature_damage, on_syringe_injection).  Redefining a proc that
// is already defined on this exact type would replace it instead of wrapping
// it, so the guards are in place rather than duplicated here.

// Viral updates are defined on /mob/living, so this one is a real override.
/mob/living/carbon/human/handle_virus_updates()
	if(is_full_body_prosthetic())
		return
	return ..()

// Food, drink and syringes are blocked at the human level; the species-level
// chem_flags are shared with every other human and cannot be used here.
/mob/living/carbon/human/proc/chem_flag_blocked(var/flag)
	if(species && (species.chem_flags & flag))
		return TRUE
	if(is_full_body_prosthetic() && (flag & (NO_EAT|NO_DRINK|NO_INJECT)))
		return TRUE
	return FALSE

// -- EMP ------------------------------------------------------------------

// Keep the per-limb malfunction from human_defense, then apply the extra
// whole-platform effect: a strong pulse briefly paralyses the body and drains
// the heart cell.
/mob/living/carbon/human/proc/full_body_prosthetic_emp(var/severity)
	if(!is_full_body_prosthetic() || severity > 1)
		return
	Paralyse(FBP_EMP_PARALYSIS_TICKS)
	var/datum/organ/internal/heart/cell/cell_heart = get_heart()
	if(istype(cell_heart) && cell_heart.cell && cell_heart.cell.charge)
		cell_heart.cell.use(cell_heart.cell.charge * FBP_EMP_CELL_DRAIN_FRACTION)

// -- Power ----------------------------------------------------------------

// The existing /datum/organ/internal/heart/cell already charges itself from
// nutrition, and the recharging station charges it directly through get_cell().

// -- Mutation gate ---------------------------------------------------------

// Mutations that change an organic body.  An FBP has no organic body to
// change, so these are stripped whenever they would otherwise be applied.
/mob/living/carbon/human/proc/is_body_mutation(var/mutation)
	return mutation in list(M_HULK, M_FAT, M_SKELETON, M_BEAK, M_TALONS, M_CLAWS, M_STONE_SKIN, M_MORPH, M_HUSK)

/mob/living/carbon/human/proc/sanitize_fbp_mutations()
	if(!is_full_body_prosthetic())
		return
	for(var/mutation in mutations.Copy())
		if(is_body_mutation(mutation))
			mutations -= mutation

// -- Backup DNA ------------------------------------------------------------

// Find a backup disk on (or inside) this body.  Only a disk bound to this
// person's ckey is useful; someone else's disk must not clone the wrong mind.
/mob/living/carbon/human/proc/find_backup_dna_disk()
	for(var/obj/item/weapon/disk/data/disk in get_contents_in_object(src))
		if(disk.buf && disk.buf.dna && disk.buf.ckey == ckey)
			return disk
	return null

// The DNA a cloning scanner should use for this body.  Any organic organ is
// enough to read the live record; a fully mechanical body falls back to a
// matching backup disk.
/mob/living/carbon/human/proc/get_cloning_dna_source()
	if(has_organic_organ())
		return dna
	var/obj/item/weapon/disk/data/backup = find_backup_dna_disk()
	if(backup && backup.buf)
		return backup.buf.dna
	return null

// A fully mechanical platform has no DNA left to scan, so it carries a cloning
// data disk with a copy of its original record.  The disk is a normal item:
// it can be lost, stolen or destroyed, which is the intended tradeoff.
/mob/living/carbon/human/proc/give_fbp_backup_dna()
	if(!is_full_body_prosthetic() || !mind || !dna)
		return
	for(var/obj/item/weapon/disk/data/existing in get_contents_in_object(src))
		if(existing.buf && existing.buf.ckey == ckey)
			return

	var/obj/item/weapon/disk/data/disk = new /obj/item/weapon/disk/data(get_turf(src))
	disk.buf = new /datum/dna2/record()
	disk.buf.dna = dna.Clone()
	disk.buf.name = real_name
	disk.buf.id = copytext(md5(real_name), 2, 6)
	disk.buf.ckey = ckey
	disk.buf.mind = "\ref[mind]"
	disk.buf.types = DNA2_BUF_UI|DNA2_BUF_UE|DNA2_BUF_SE
	disk.buf.languages = languages.Copy()
	disk.buf.attack_log = attack_log.Copy()
	disk.buf.default_language = default_language
	disk.buf.times_cloned = times_cloned
	disk.buf.clown = (M_CLUMSY in mutations)
	disk.name = "data disk - '[real_name]'"
	equip_or_collect(disk, slot_in_backpack)

// -- Positronic brain adapter ---------------------------------------------

// Minimal adapter so a posibrain can serve as the brain organ in an otherwise
// human body.  It is a normal brain subtype, so has_brain(), defib and the
// death checks keep working; only extraction needs to hand the mind back to a
// real posibrain item.
/datum/organ/internal/brain/posibrain
	name = "positronic brain"
	robotic = 2
	removed_type = /obj/item/device/mmi/posibrain

/datum/organ/internal/brain/posibrain/remove(var/mob/user, var/quiet = 0)
	var/mob/living/carbon/human/H = owner
	var/turf/T = H ? get_turf(H) : get_turf(user)
	var/obj/item/device/mmi/posibrain/P = new /obj/item/device/mmi/posibrain(T)
	if(H)
		P.brainmob.name = H.real_name
		P.brainmob.real_name = H.real_name
		if(H.dna)
			P.brainmob.dna = H.dna.Clone()
		if(H.mind)
			H.mind.transfer_to(P.brainmob)
		else
			P.brainmob.key = H.key
		P.brainmob.container = P
		P.name = "positronic brain ([P.brainmob.name])"
		P.icon_state = "posibrain-occupied"
		// Unlink here so the caller does not depend on an organ item.
		if(H.internal_organs_by_name[organ_type] == src)
			H.internal_organs_by_name -= organ_type
		H.internal_organs -= src
		var/datum/organ/external/parent = H.organs_by_name[parent_organ]
		if(parent)
			parent.internal_organs -= src
		owner = null
	P.organ_data = src
	return P

// Move a brain mob (for example the mind held by a severed head) into a
// posibrain item.
/obj/item/device/mmi/posibrain/proc/absorb_brainmob(var/mob/living/carbon/brain/BM)
	if(!BM)
		return
	if(!brainmob)
		brainmob = new(src)
	brainmob.name = BM.real_name
	brainmob.real_name = BM.real_name
	if(BM.dna)
		brainmob.dna = BM.dna.Clone()
	brainmob.timeofhostdeath = BM.timeofhostdeath
	if(BM.mind)
		BM.mind.transfer_to(brainmob)
	else
		brainmob.key = BM.key
	brainmob.container = src
	brainmob.stat = 0
	name = "positronic brain ([brainmob.name])"
	icon_state = "posibrain-occupied"

// -- Status ---------------------------------------------------------------

/mob/living/carbon/human/proc/fbp_status_line()
	var/obj/item/weapon/cell/C = get_cell()
	if(!istype(C))
		return "Power: no cell"
	return "Power: [round(C.charge)] / [C.maxcharge]"

#undef FBP_EMP_PARALYSIS_TICKS
#undef FBP_EMP_CELL_DRAIN_FRACTION
