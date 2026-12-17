/mob/living/simple_animal/complex/capybara_wild
	name="\improper Wild Capybara"
	desc="The capybara is the largest of the rodents. This one is unaccustomed to human contact."
	icon_state="capybara"
	icon_living = "capybara"
	icon_dead = "capybara-dead"
	size=SIZE_SMALL
	health=25
	maxHealth=25
	max_food=30
	food_flags = ANIMAL_HERBIVORE
	animal_flags = ANIMAL_FLAG_IMMORTAL
	behavior_flags = ANIMAL_BEHAVIOR_PACK_DYNAMICS | ANIMAL_BEHAVIOR_AVOID_CAPTURE
	movespeed=1
	pacify_aura = TRUE
	melee_damage_upper=7
	melee_damage_lower=3
	petable=TRUE

/mob/living/simple_animal/complex/capybara_wild/complex_idle_action(seconds_per_tick)
	..()
	if(SPT_PROB_PER(33, 2, seconds_per_tick))
		visible_message("\The [src] starts resting.")
		special_mode = TRUE
		icon_state="capybara-rest"
		ai_stop_moving()

/mob/living/simple_animal/complex/capybara_wild/complex_special_action(seconds_per_tick)
	icon_state="capybara-rest"
	if(SPT_PROB_PER(20, 2, seconds_per_tick))
		special_mode = FALSE
		icon_state="capybara"
		visible_message("\The [src] gets back up.")
	return special_mode

// Life() calls update_icon() every tick; keep the rest sprite while resting.
/mob/living/simple_animal/complex/capybara_wild/update_icon()
	..()
	if(special_mode && stat != DEAD)
		icon_state = "capybara-rest"

/mob/living/simple_animal/complex/capybara_wild/complex_flee_tick(seconds_per_tick)
	if(SPT_PROB_PER(33, 2, seconds_per_tick))
		visible_message("\The [src] forgives \the [flee_target].")
		return TRUE
	return FALSE


/mob/living/simple_animal/complex/capybara_wild/determine_isthreat(var/mob/individual)
	return FALSE

/mob/living/simple_animal/complex/capybara_wild/get_flee_msg(var/individual)
	..()
	icon_state="capybara"


/mob/living/simple_animal/complex/capybara_wild/get_idle_sounds(seconds_per_tick)
	return

//no predators, so leaving this out is probably a bad idea.
/mob/living/simple_animal/complex/capybara_wild/can_offspring(var/mob/living/simple_animal/complex/mate)
	return FALSE

/mob/living/simple_animal/complex/capybara_wild/get_attack_msg(var/individual)
	var/i=rand(1,2)
	switch(i)
		if(1)
			emote("me", MESSAGE_SEE, "nibbles \the [individual]!")
		if(2)
			emote("me", MESSAGE_SEE, "scratches \the [individual]!")


/mob/living/simple_animal/complex/capybara_wild/trypet(mob/living/carbon/human/M)
	..()
	emote("me", MESSAGE_SEE, "closes its eyes for a moment and looks content.")