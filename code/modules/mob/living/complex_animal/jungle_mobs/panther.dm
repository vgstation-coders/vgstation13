/mob/living/simple_animal/complex/panther
	name="\improper Panther"
	desc="That's a big kitty!"
	icon_state="panther"
	icon_living = "panther"
	icon_dead = "panther_dead"
	size=SIZE_BIG
	health=55
	maxHealth=55
	armor=list(melee=20,bullet=10,laser=0,energy=0,bomb=0,bio=0,rad=0)
	max_food=100
	food_flags = ANIMAL_CARNIVORE
	melee_damage_upper=45
	melee_damage_lower=35
	behavior_flags = ANIMAL_BEHAVIOR_PREDATORY | ANIMAL_BEHAVIOR_TERRITORIAL | ANIMAL_BEHAVIOR_RETALIATE | ANIMAL_BEHAVIOR_AVOID_CAPTURE
	movespeed=2
	petable=TRUE
	matingcooldown=30
	var/list/mob/affinity_list=list() // stores people we like.

/mob/living/simple_animal/complex/panther/Destroy()
	for(var/mob/M in affinity_list)
		M.unregister_event(/event/destroyed, src, nameof(src::forget_mob()))
	affinity_list=null
	..()

/mob/living/simple_animal/complex/panther/get_idle_sounds()
	if(prob(20))
		var/i=rand(1,3)
		switch(i)
			if(1)
				emote("me", MESSAGE_HEAR, "meows.")
			if(2)
				emote("me", MESSAGE_HEAR, "purrs.")
			if(3)
				emote("me", MESSAGE_HEAR, "hisses.")

/mob/living/simple_animal/complex/panther/get_attack_msg(var/individual)
	var/i=rand(1,3)
	switch(i)
		if(1)
			emote("me", MESSAGE_SEE, "bites \the [individual]!")
		if(2)
			emote("me", MESSAGE_SEE, "swipes at \the [individual]!")
		if(3)
			emote("me", MESSAGE_SEE, "claws \the [individual]!")

/mob/living/simple_animal/complex/panther/is_kin(var/mob/target)
	if(istype(target,/mob/living/simple_animal/cat) && !istype(target,/mob/living/simple_animal/cat/snek))
		return TRUE
	if ((affinity_list[target] || 0) > 10)
		return TRUE
	return ..()


/mob/living/simple_animal/complex/panther/aggro_drawn(var/victim,var/state=ANIMAL_STATE_ATTACKING)
	playsound(loc, 'sound/voice/cathiss.ogg', 50, 1)
	if(behavior_state!=state)
		emote("me", EMOTE_AUDIBLE, "hisses!")
	if(state==ANIMAL_STATE_ATTACKING && istype(victim,/mob))
		modify_affinity(victim,-1.0)
	..()

/mob/living/simple_animal/complex/panther/trypet(mob/living/carbon/human/M)
	..()
	emote("me", MESSAGE_SEE, "purrs.")
	playsound(loc, 'sound/voice/catpurr.ogg', 50, 1)
	modify_affinity(M,0.5)

/mob/living/simple_animal/complex/panther/tryeat(var/victim)
	if(istype(target,/obj/item/weapon/reagent_containers/food/snacks))
		var/obj/item/weapon/reagent_containers/food/snacks/F=target
		if(F.fingerprintslast)
			modify_affinity(get_mob_by_key(F.fingerprintslast),4.5)
	..()

//you can tame the kitty :)
/mob/living/simple_animal/complex/panther/proc/modify_affinity(var/mob/M,var/affinity_change)
	if(QDELETED(M))
		return
	if(!(M in affinity_list))
		affinity_list[M]=0
		M.register_event(/event/destroyed, src, nameof(src::forget_mob()))
	affinity_list[M]+=affinity_change
	var/aff=affinity_list[M]
	if(aff>10 )
		to_chat(M,"<span class='notice'>\the [src] looks like it warmed up to you!</span>")

//deleted mobs would hard delete if we kept them.
/mob/living/simple_animal/complex/panther/proc/forget_mob(datum/thing)
	affinity_list-=thing

/mob/living/simple_animal/complex/panther/get_butchering_products()
	return list(/datum/butchering_product/skin/cat/lots,/datum/butchering_product/teeth/lots)
