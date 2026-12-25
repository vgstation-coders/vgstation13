/mob/living/simple_animal/hostile/lizard
	name = "lizard"
	desc = "A cute tiny lizard."
	icon_state = "lizard"
	icon_living = "lizard"
	icon_dead = "lizard_dead"
	speak_emote = list("hisses")
	health = 5
	maxHealth = 5
	attacktext = "bites"
	melee_damage_lower = 1
	melee_damage_upper = 2
	response_help  = "pets"
	response_disarm = "shoos"
	response_harm   = "stomps on"

	size = SIZE_TINY
	mob_property_flags = MOB_NO_PETRIFY //Can't get petrified (nethack references)
	meat_type = /obj/item/weapon/reagent_containers/food/snacks/meat/animal/lizard
	held_items = list()

	stop_automated_movement_when_pulled = TRUE
	environment_smash_flags = 0
	density = FALSE
	pass_flags = PASSTABLE | PASSMOB
	vision_range = 6
	aggro_vision_range = 6
	idle_vision_range = 6
	search_objects = 1

	var/static/list/edibles = list(/mob/living/simple_animal/cockroach, /obj/item/weapon/reagent_containers/food/snacks/roach_eggs, /obj/item/weapon/reagent_containers/food/snacks/egg/snail, /mob/living/simple_animal/bee, /mob/living/simple_animal/snail) //Add bugs to this as they get added in

/mob/living/simple_animal/hostile/lizard/UnarmedAttack(var/atom/A)
	if(is_type_in_list(A, edibles))
		delayNextAttack(10)
		gulp(A)
	else return ..()

/mob/living/simple_animal/hostile/lizard/proc/gulp(var/atom/eat_this)
	if(istype(eat_this,/mob/living/simple_animal/bee)) //Bees are complicated. They don't work like normal mobs.
		var/mob/living/simple_animal/bee/B = eat_this
		visible_message("\The [name] lashes \the [B] with its sticky tongue.", "<span class='notice'>You eat a [B.bee_species].</span>")
		var/datum/bee/victim = pick_n_take(B.bees)
		qdel(victim)
		B.update_icon()
		//The reason we're doing it this way instead of just AdjustBruteLoss is because it doesn't make sense to leave corpses.
	else
		visible_message("\The [name] consumes [eat_this] in a single gulp.", "<span class='notice'>You consume [eat_this] in a single gulp.</span>")
		qdel(eat_this)
	playsound(src,'sound/items/egg_squash.ogg', rand(30,70), 1)
	adjustBruteLoss(-2)

/mob/living/simple_animal/hostile/lizard/LoseAggro()
	..()
	search_objects = 1

/mob/living/simple_animal/hostile/lizard/CanAttack(var/atom/the_target)//Can we actually attack a possible target?
	if(see_invisible < the_target.invisibility)//Target's invisible to us, forget it
		return FALSE
	if(is_type_in_list(the_target, edibles))
		return TRUE
	return FALSE

/mob/living/simple_animal/hostile/lizard/verb/ventcrawl()
	set name = "Crawl through Vent"
	set desc = "Enter an air vent and crawl through the pipe system."
	set category = "Object"
	var/pipe = start_ventcrawl()
	if(pipe)
		handle_ventcrawl(pipe)

/mob/living/simple_animal/hostile/lizard/verb/hide()
	set name = "Hide"
	set desc = "Allows to hide beneath tables or certain items. Toggled on or off."
	set category = "Object"

	if(isUnconscious())
		return

	if (plane != HIDING_MOB_PLANE)
		plane = HIDING_MOB_PLANE
		to_chat(src, "<span class='notice'>You are now hiding.</span>")
	else
		plane = MOB_PLANE
		to_chat(src, "<span class='notice'>You have stopped hiding.</span>")

/mob/living/simple_animal/hostile/lizard/get_butchering_products()
	return list(/datum/butchering_product/skin/lizard)

//freg
/mob/living/simple_animal/hostile/lizard/frog
	species_type = /mob/living/simple_animal/hostile/lizard/frog
	name = "frog"
	desc = "Ribbit."
	icon_state = "smallfrog"
	icon_living = "smallfrog"
	icon_dead = "smallfrog_dead"
	speak_emote = list("ribbits")
	holder_type = /obj/item/weapon/holder/animal/frog

/mob/living/simple_animal/hostile/lizard/frog/attack_hand(mob/living/carbon/human/M)
	. = ..()
	react_to_touch(M)
	M.delayNextAttack(2 SECONDS)

/mob/living/simple_animal/hostile/lizard/frog/proc/react_to_touch(mob/M)
	if(M && !isUnconscious())
		switch(M.a_intent)
			if(I_HELP)
				var/image/heart = image('icons/mob/animal.dmi',src,"heart-ani2")
				heart.plane = relative_plane(ABOVE_HUMAN_PLANE)
				flick_overlay(heart, list(M.client), 20)
				emote("me", EMOTE_AUDIBLE, "croaks.")
				playsound(loc, 'sound/voice/frogcroak.ogg', 50, 1)
			if(I_HURT)
				emote("me", EMOTE_AUDIBLE, "grunts.")

/mob/living/simple_animal/hostile/lizard/frog/get_butchering_products()
	return list(/datum/butchering_product/frog_leg)


/mob/living/simple_animal/hostile/lizard/frog/poison
	species_type = /mob/living/simple_animal/hostile/lizard/frog/poison
	name = "poison dart frog"
	desc = "Poisonous, not venomous."
	icon_state = "poison_dart_frog"
	icon_living = "poison_dart_frog"
	icon_dead = "poison_dart_frog_dead"
	is_poisonous=TRUE
	
/mob/living/simple_animal/hostile/lizard/frog/poison/react_to_touch(mob/M)	
	..()
	if(istype(M,/mob/living/carbon/human)) //don't touch with bare hands.
		var/mob/living/carbon/human/H = M
		if(H.gloves)
			return	
	M.reagents.add_reagent(CARPOTOXIN, 10)
	
/mob/living/simple_animal/hostile/lizard/frog/get_butchering_products()
	return list(/datum/butchering_product/frog_leg)

/mob/living/simple_animal/hostile/lizard/frog/poison/Cross(atom/movable/mover, turf/target, height=1.5, air_group = 0)	
	..()
	if(istype(mover,/mob))
		var/mob/M=mover
		if(istype(M,/mob/living/carbon/human))
			var/mob/living/carbon/human/H = M
			if(!H.shoes) //don't tread on him (without footwear).
				H.reagents.add_reagent(CARPOTOXIN, 10)
		else		
			M.reagents.add_reagent(CARPOTOXIN, 10)

