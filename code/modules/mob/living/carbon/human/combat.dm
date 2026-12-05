//#define COMBAT_STATS
#ifdef COMBAT_STATS
#define show_combat_stat(x) to_chat(usr, "[x]")
#else
#define show_combat_stat(x) null << x
#endif

/mob/living/carbon/human/grabbed_by(mob/living/grabber)
	if(ishuman(grabber) && w_uniform)
		w_uniform.add_fingerprint(grabber)
	return ..()

/mob/living/carbon/human/disarmed_by(mob/living/disarmer)
	if(ishuman(disarmer) && w_uniform)
		w_uniform.add_fingerprint(disarmer)

	for(var/obj/item/weapon/gun/G in held_items)
		var/index = is_holding_item(G)
		var/chance = (index == active_hand ? 40 : 20)

		if(prob(chance))
			visible_message("<spawn class=danger>[G], held by [src], goes off during struggle!")
			var/list/turfs = list()
			for(var/turf/T in view())
				turfs += T
			var/turf/target = pick(turfs)
			return G.afterattack(target, src, "struggle" = 1)

	return FALSE

/mob/living/carbon/human/disarm_mob(mob/living/target)
	add_logs(src, target, "disarmed", admin = (src.ckey && target.ckey) ? TRUE : FALSE) //Only add this to the server logs if both mobs were controlled by player

	if(ishuman(target))
		var/mob/living/carbon/human/T = target
		var/datum/organ/external/S = target.get_organ(src.zone_sel.selecting)
		var/shushcooldown = 10 SECONDS
		if(!istype(S))
			return 0

		if(src.zone_sel.selecting == "mouth" && !(S.status & ORGAN_DESTROYED) && ishuman(target) && !(T.check_body_part_coverage(MOUTH)) && last_shush + shushcooldown <= world.time)
			last_shush = world.time
			T.forcesay("-")
			visible_message("<span class='danger'>[src] places a hand over [target]'s mouth!</span>")
			return 1

		if(src.zone_sel.selecting == "head" && !(S.status & ORGAN_DESTROYED) && ishuman(target))
			playsound(loc, 'sound/effects/slap1.ogg', 50, 1, -1)
			visible_message("<span class='danger'>[src] slaps [target] in the face!</span>")
			return 1

		if(src.zone_sel.selecting == "head" && !(S.status & ORGAN_DESTROYED) && ishuman(target) && lying) //On the ground = pimp slap
			T.forcesay("-")
			playsound(loc, 'sound/effects/snap.ogg', 50, 1, -1)
			visible_message("<span class='danger'>[src] pimp slaps [target] hard on the cheek!</span>")
			return 1

	if(target.disarmed_by(src))
		return

	if(prob(40)) //40% miss chance
		playsound(loc, 'sound/weapons/punchmiss.ogg', 25, 1, -1)
		visible_message("<span class='danger'>[src] has attempted to disarm [target]!</span>")
		return 0

	do_attack_animation(target, src)

	if(prob(40)) //True chance of something happening per click is hit_chance*event_chance, so in this case the stun chance is actually 0.6*0.4=24%
		target.apply_effect(4, WEAKEN)
		playsound(loc, 'sound/weapons/thudswoosh.ogg', 50, 1, -1)
		visible_message("<span class='danger'>[src] has pushed [target]!</span>")
		add_logs(src, target, "pushed", admin = (src.ckey && target.ckey) ? TRUE : FALSE) //Only add this to the server logs if both mobs were controlled by player
		return 1

	var/talked = 0

	//Disarming breaks pulls
	talked |= break_pulls(target)

	//Disarming also breaks a grab - this will also stop someone being choked, won't it?
	talked |= break_grabs(target)

	if(!talked)
		var/obj/item/dropped_item = target.drop_item()
		if (dropped_item)
			dropped_item.on_disarm_drop(src)
		visible_message("<span class='danger'>[src] has disarmed [target]!</span>")
	playsound(loc, 'sound/weapons/thudswoosh.ogg', 50, 1, -1)
	return 1

/obj/item/proc/on_disarm_drop(mob/user)
	return

/mob/living/carbon/human/proc/get_organ_species(organ)
	var/datum/organ/external/OE
	if(istext(organ))
		OE = get_organ(OE)
	else if(istype(organ, /datum/organ/external))
		OE = organ

	if(!istype(OE))
		return src.species

	return (OE.species || src.species) //Return either organ's species, or mob's species (organ's species is null if it's the same as the mob's)

/mob/living/carbon/human/proc/get_active_arm_organ()
	var/datum/organ/external/hand = get_active_hand_organ()

	return hand.parent //Return the organ to which the hand is attached

//Returns true if organ (which can be a string ID or a reference) has the mutation
/mob/living/carbon/human/proc/organ_has_mutation(organ, mutation)
	var/found_mutation = FALSE
	if(istype(organ, /datum/organ/external))
		var/datum/organ/external/datum_organ = organ
		if(datum_organ.can_grasp)
			var/obj/item/organ/external/hand_obj_type = new datum_organ.generic_type
			var/list/hand_object_mutations = hand_obj_type.mutations
			found_mutation = hand_object_mutations.Find(mutation)
	var/datum/species/S = get_organ_species(organ)
	if(istype(S))
		found_mutation ||= S.default_mutations.Find(mutation)
	else
		found_mutation ||= mutations.Find(mutation)
	return found_mutation

/mob/living/carbon/human/proc/get_hand_attack_verb()
	var/hand_obj_text
	var/datum/organ/external/active_hand_organ_datum = get_active_hand_organ()
	var/obj/item/organ/external/hand_obj_type = new active_hand_organ_datum.generic_type
	hand_obj_text = hand_obj_type.attack_verb_text
	var/datum/species/hand_species = get_organ_species(active_hand_organ_datum)
	return hand_obj_text || hand_species.attack_verb

/mob/living/carbon/human/proc/get_hand_punch_damage()
	var/hand_obj_damage
	var/datum/organ/external/active_hand_organ_datum = get_active_hand_organ()
	var/obj/item/organ/external/hand_obj_type = new active_hand_organ_datum.generic_type
	hand_obj_damage = hand_obj_type.attack_punch_damage
	var/datum/species/hand_species = get_organ_species(active_hand_organ_datum)
	return hand_obj_damage || hand_species.punch_damage

/mob/living/carbon/human/get_unarmed_verb()
	if(istype(gloves))
		var/obj/item/clothing/gloves/G = gloves
		if(G.attack_verb_override)
			return G.attack_verb_override
	return get_hand_attack_verb()

/mob/living/carbon/human/get_unarmed_hit_sound()
	if(istype(gloves))
		var/obj/item/clothing/gloves/G = gloves
		return G.get_hitsound_added()
	return (get_hand_attack_verb() == "punches" ? "punch" : 'sound/weapons/slice.ogg')

/mob/living/carbon/human/get_unarmed_miss_sound()
	return (get_hand_attack_verb() == "punches" ? 'sound/weapons/punchmiss.ogg' : 'sound/weapons/slashmiss.ogg')

/mob/living/carbon/human/get_unarmed_damage_type(mob/living/target)
	if(ishuman(target) && istype(gloves , /obj/item/clothing/gloves/boxing/hologlove))
		return HALLOSS
	return ..()

/mob/living/carbon/human/get_unarmed_damage(atom/victim)
	var/datum/species/S = get_organ_species(get_active_hand_organ())
	var/damage = rand(0, S.max_hurt_damage)
	damage += get_hand_punch_damage()

	if(mutations.Find(M_HULK))
		damage += 5
	if(organ_has_mutation(get_active_hand_organ(), M_CLAWS) && !istype(gloves))
		damage += 3
	if(istype(gloves))
		var/obj/item/clothing/gloves/G = gloves
		damage += G.get_damage_added() //Increase damage by the gloves' damage modifier

		G.on_punch(src, victim)
	if(is_real_champion(src)) //Wearing championship belt and luchador mask
		damage *= 2

	return damage

/mob/living/carbon/human/get_unarmed_sharpness(mob/living/victim)
	var/datum/species/S = get_organ_species(get_active_hand_organ())

	var/sharpness = S.punch_sharpness
	if(organ_has_mutation(get_active_hand_organ(), M_CLAWS) && !istype(gloves))
		sharpness = max(sharpness, 1.5)
	if(istype(gloves))
		var/obj/item/clothing/gloves/G = gloves
		sharpness = G.get_sharpness_added()

	return sharpness

/mob/living/carbon/human/proc/get_knockout_chance(mob/living/victim)
	var/base_chance = 8

	base_chance += min(reagents.get_sportiness(),5)
	if(mutations.Find(M_HULK))
		base_chance += 12
	if(istype(gloves))
		var/obj/item/clothing/gloves/G = gloves
		base_chance += G.bonus_knockout

	base_chance *= victim.knockout_chance_modifier()

	return base_chance

/mob/living/carbon/human/knockout_chance_modifier()
	return 1

/mob/living/carbon/human/after_unarmed_attack(mob/living/target, damage, damage_type, organ, armor)
	if (ishuman(target))
		var/mob/living/carbon/human/H = target
		H.attack_hand_contact_diseases(src,organ)
	else if (target.can_be_infected())
		var/touch_zone = get_part_from_limb(zone_sel.selecting)
		var/block = 0
		var/bleeding = 0
		if ( target.check_contact_sterility(HANDS) || check_contact_sterility(touch_zone))//only one side has to wear protective clothing to prevent contact infection
			block = 1
		if ( target.check_bodypart_bleeding(HANDS) && check_bodypart_bleeding(touch_zone))//both sides have to be bleeding to allow for blood infections
			bleeding = 1
		share_contact_diseases(target,block,bleeding)

	var/knockout_chance = get_knockout_chance(target)

	show_combat_stat("Knockout chance: [knockout_chance]")
	if(prob(knockout_chance))
		visible_message("<span class='danger'>[src] has knocked down \the [target]!</span>")
		target.apply_effect(2, WEAKEN, armor)

	//Hand transplants increase punch damage
	//However, arm transplants are needed to send people flying through punches
	var/datum/species/arm_species = get_organ_species(get_active_arm_organ())
	if(arm_species.punch_throw_range && prob(25))
		target.visible_message("<span class='danger'>[target] is thrown by the force of the assault!</span>")
		var/turf/T = get_turf(target)
		var/turf/destination
		if(istype(T, /turf/space)) // if ended in space, then range is unlimited
			destination = get_edge_target_turf(T, src.dir)
		else						// otherwise limit to 10 tiles
			destination = get_ranged_target_turf(T, src.dir, arm_species.punch_throw_range)
		target.throw_at(destination, 100, arm_species.punch_throw_speed)

/mob/living/carbon/human/unarmed_attacked(mob/living/attacker, damage, damage_type, zone)
	if(ishuman(attacker) && w_uniform)
		w_uniform.add_fingerprint(attacker)

	if(zone == "head")
		var/chance = 0.5 * damage
		if(attacker.mutations.Find(M_HULK))
			chance += 50
		if(prob(chance))
			knock_out_teeth(attacker)

	if(isrambler(src) && !(attacker == src)) //Redundant check for punching a soul rambler. Kicking is in carbon/human/human_attackhand.dm
		attacker.say(pick("Take that!", "Taste the pain!"))

	if(species)
		species.on_unarmed_attacked(src, attacker, damage, damage_type, zone)

	..()

/mob/living/carbon/human/proc/perform_cpr(mob/living/target)
	if(target == src)
		return 0
	if(!get_lungs())
		to_chat(src, "<span class='notice'><B>You have no lungs with which to perform CPR!</B></span>")
		return 0
	if(src.species && src.species.flags & NO_BREATHE)
		to_chat(src, "<span class='notice'><B>You don't breathe, so you can't help \the [target]!</B></span>")
		return 0
	if(!hasmouth())
		to_chat(src, "<span class='notice'><B>You don't have a mouth!</B></span>")
		return 0
	if(iscarbon(target))
		var/mob/living/carbon/C = target
		if(!C.hasmouth())
			to_chat(src, "<span class='notice'><B>They don't have a mouth!</B></span>")
			return 0
	if(src.check_body_part_coverage(MOUTH))
		var/obj/item/I = src.get_body_part_coverage(MOUTH)
		to_chat(src, "<span class='notice'><B>Remove your [I.name]!</B></span>")
		return 0
	if(ishuman(target))
		var/mob/living/carbon/human/H = target
		if(H.check_body_part_coverage(MOUTH))
			var/obj/item/I = H.get_body_part_coverage(MOUTH)
			to_chat(src, "<span class='notice'><B>Remove their [I.name]!</B></span>")
			return 0

	if(!target.cpr_time)
		return 0

	src.visible_message("<span class='danger'>\The [src] is trying perform CPR on \the [target]!</span>")

	target.cpr_time = 0
	if(do_after(src, target, 3 SECONDS))
		target.adjustOxyLoss(-min(target.getOxyLoss(), 7))
		src.visible_message("<span class='danger'>\The [src] performs CPR on \the [target]!</span>")
		to_chat(target, "<span class='notice'>You feel a breath of fresh air enter your lungs. It feels good.</span>")
		to_chat(src, "<span class='warning'>Repeat at least every 7 seconds.</span>")
	target.cpr_time = 1

/mob/living/carbon/human/on_dodge(attacker, attacking_object)
	if(isninja(src))
		emote("smirks", message = TRUE)

//Tackle procs//////

/mob/living/carbon/human/bonusTackleForce(var/tF = 0)
	for(var/obj/item/clothing/C in get_all_slots())
		if(istype(C))
			tF += C.offenseTackleBonus()
	if(species)
		tF += species.tacklePower
	if(reagents.has_reagent(SQUASH))
		tF *= 1.5
	return tF

/mob/living/carbon/human/bonusTackleDefense(var/tD = 0)
	for(var/obj/item/clothing/C in get_all_slots())
		if(istype(C))
			tD += C.defenseTackleBonus()
	if(species)
		tD += species.tacklePower
	if(reagents.has_reagent(SQUASH))
		tD *= 1.5
	return tD

/mob/living/carbon/human/bonusTackleRange(var/tR = 0)
	for(var/obj/item/clothing/C in get_all_slots())
		if(istype(C))
			tR += C.rangeTackleBonus()
	if(species)
		tR += species.tackleRange
	if(wear_suit)
		var/obj/item/slowSuit = wear_suit
		if(slowSuit.slowdown > NO_SLOWDOWN)
			tR -= 1
	if(reagents.has_reagent(SQUASH))
		tR *= 2
	if(reagents.get_sportiness()>=5)
		tR += 1
	return max(0, tR)

/mob/living/carbon/human/tackleGetHurt(var/hurtAmount = 0, var/knockAmount = 0, var/hurtSound = "trayhit")
	if(!hurtAmount)
		hurtAmount = rand(5,15)
	if(!knockAmount)
		knockAmount = hurtAmount/2
	if(hurtAmount >= 10)
		knock_out_teeth()
	..(hurtAmount, knockAmount, hurtSound)

/mob/living/carbon/human/get_attacker_accuracy_increase()
	var/accuracy_bonus = 0
	if(isninja(src)) //Ninjas are expert combatants
		accuracy_bonus = 50
	return accuracy_bonus

/mob/living/carbon/human/get_defender_accuracy_decrease()
	var/accuracy = 0
	return accuracy
