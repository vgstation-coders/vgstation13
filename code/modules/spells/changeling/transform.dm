/spell/changeling/transform
	name = "Transform (5)"
	desc = "We take on the appearance and voice of the DNA we have collected."
	abbreviation = "TF"
	hud_state = "transform"

	spell_flags = NEEDSHUMAN

	chemcost = 5
	horrorallowed = 0
	max_genedamage = 0

/spell/changeling/transform/cast_check(skipcharge = 0,mob/user = usr, var/list/targets)
	. = ..()
	if (!.)
		return FALSE

/spell/changeling/transform/cast(var/list/targets, var/mob/living/carbon/human/user)

	var/datum/role/changeling/changeling = user.mind.GetRole(CHANGELING)
	
	var/list/names = list()
	for(var/datum/dna/DNA in changeling.absorbed_dna)
		if(DNA == user.dna)
			continue
		names += "[DNA.real_name]"

	var/S = input("Select the target DNA: ", "Target DNA", null) as null|anything in names
	if(!S)
		return

	var/datum/dna/chosen_dna = changeling.GetDNA(S)
	if(!chosen_dna)
		return

	if(!can_assume_dna(user, chosen_dna))
		to_chat(user, "<span class='warning'>Our metal body cannot take on another species.</span>")
		return

	user.visible_message("<span class='danger'>[user] transforms!</span>")
	playsound(user, 'sound/effects/flesh_squelch.ogg', 30, 1)
	changeling.geneticdamage = 30
	apply_transform(user, chosen_dna)
	feedback_add_details("changeling_powers","TR")

	..()

// A metal body can only copy DNA of its own species; there are no organic
// parts to rebuild for a different one.
/spell/changeling/transform/proc/can_assume_dna(var/mob/living/carbon/human/user, var/datum/dna/chosen_dna)
	if(!user.is_full_body_prosthetic())
		return TRUE
	return chosen_dna.species == user.species.name

/spell/changeling/transform/proc/apply_transform(var/mob/living/carbon/human/user, var/datum/dna/chosen_dna)
	user.dna = chosen_dna.Clone()
	user.real_name = chosen_dna.real_name
	user.flavor_text = chosen_dna.flavor_text
	if(user.is_full_body_prosthetic())
		// Cosmetic only: never call set_species(), which would rebuild the
		// body's organs.
		user.UpdateAppearance()
		return TRUE
	user.set_species(user.dna.species, 1)
	user.UpdateAppearance()
	domutcheck(user, null)
	return TRUE


