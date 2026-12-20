//Refer to life.dm for caller
/mob/living/carbon/human/get_breath_from_internal(volume_needed)
	if(internal)
		if(!contents.Find(internal))
			if(wear_suit && isrig(wear_suit)) //But what if he's wearing a rigsuit?
				var/obj/item/clothing/suit/space/rig/rig = wear_suit
				if(!rig.T) //But if the rig has no internal tank...
					internal = null
			else
				internal = null
		if(!wear_mask || !(wear_mask.clothing_flags & MASKINTERNALS))
			internal = null
		update_internals()
		if(internal)
			return internal.remove_air_volume(volume_needed)
	return null

/mob/living/carbon/human/needs_to_breathe()
	if(undergoing_hypothermia() == PROFOUND_HYPOTHERMIA) // we're not breathing. see handle_hypothermia.dm for details.
		return FALSE
	if (species && (species.flags & NO_BREATHE))
		return FALSE
	return ..()

/mob/living/carbon/human/handle_species_environment(var/datum/gas_mixture/environment)
	if(species)
		species.handle_environment(environment, src)

/mob/living/carbon/human/check_breath_block(var/flag_check = BLOCK_BREATHING)
	var/list/blockers = list(wear_mask,glasses,head)
	for (var/item in blockers)
		var/obj/item/I = item
		if (!istype(I))
			continue
		if (I.clothing_flags & flag_check)
			return TRUE
	return FALSE

/mob/living/carbon/human/check_environment_breath(var/datum/gas_mixture/breath)
	var/datum/organ/internal/lungs/L = get_lungs()
	if(!L)
		return
	var/current_breath_moles = 0
	if(breath)
		current_breath_moles = breath.total_moles
	var/differential_damage = 0
	//to_chat(src,"Current breath moles: [current_breath_moles]")
	//to_chat(src,"Last breath moles: [last_breath_moles]")
	//to_chat(src,"Breath mole difference: [current_breath_moles - last_breath_moles]")
	// if the air pressure is below a fifth of average or above five times average
	// and the differential between the last breath's pressure basically instantly goes to it from average
	if(current_breath_moles < BREATH_MOLES / 5 && current_breath_moles - last_breath_moles < (BREATH_MOLES * -4) / 5)
		//to_chat(src,"<span class='danger'>Low breath pressure damage.</span>")
		differential_damage = unmix(current_breath_moles - last_breath_moles,-BREATH_MOLES,(BREATH_MOLES * -4) / 5)
	else if(current_breath_moles > BREATH_MOLES * 5 && current_breath_moles - last_breath_moles > BREATH_MOLES * 4)
		//to_chat(src,"<span class='danger'>High breath pressure damage.</span>")
		differential_damage = unmix(current_breath_moles - last_breath_moles,BREATH_MOLES * 5,BREATH_MOLES * 4)
	//to_chat(src,"Air breath pressure differential damage: [differential_damage]")
	if(differential_damage)
		L.take_damage(differential_damage,differential_damage)
		if(!L.is_ruptured() && L.damage > 2)
			var/chance_break = (L.damage / L.min_broken_damage)*100
			if(prob(chance_break))
				L.rupture()
	last_breath_moles = breath ? breath.total_moles : 0

/mob/living/carbon/human/breathe_lungs()
	var/datum/organ/internal/lungs/L = get_lungs()
	if(L)
		L.process() //Ideally lungs would handle breathing, but right now we're just sanitizing
		return TRUE
	return FALSE

// Damage from getting no usable breath, whether from having no lungs or breathing nothing.
/mob/living/carbon/human/proc/suffocate()
	if(reagents?.has_any_reagents(list(INAPROVALINE,PRESLOMITE)))
		return
	if(mind?.suiciding)
		adjustOxyLoss(2) //If you are suiciding, you should die a little bit faster
		failed_last_breath = 1
		oxygen_alert = 1
		return
	if(health > config.health_threshold_crit)
		adjustOxyLoss(HUMAN_MAX_OXYLOSS)
	else
		adjustOxyLoss(HUMAN_CRIT_MAX_OXYLOSS)
	failed_last_breath = 1
	oxygen_alert = 1

/mob/living/carbon/human/handle_breath(var/datum/gas_mixture/breath)
	if((status_flags & GODMODE) || (flags & INVULNERABLE))
		return FALSE
	var/datum/organ/internal/lungs/L = get_lungs()
	if(!L)
		suffocate()
		return FALSE
	// Lungs now handle processing atmos shit.
	L.handle_breath(breath)
	return TRUE
