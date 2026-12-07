//Cat
/mob/living/simple_animal/cat
	name = "cat"

	desc = "Kitty!!"
	icon_state = "cat2"
	icon_living = "cat2"
	icon_dead = "cat2_dead"
	gender = MALE
	size = SIZE_SMALL
	speak = list("Meow!", "Esp!", "Purr!", "HSSSSS")
	speak_emote = list("purrs", "meows")
	emote_hear = list("meows", "mews")
	emote_see = list("shakes its head", "shivers")
	emote_sound = list("sound/voice/catmeow.ogg")
	speak_chance = 1
	turns_per_move = 5
	see_in_dark = 6

	speak_override = TRUE


	can_breed = 1
	species_type = /mob/living/simple_animal/cat
	childtype = /mob/living/simple_animal/cat/kitten
	holder_type = /obj/item/weapon/holder/animal/cat

	response_help  = "pets"
	response_disarm = "gently pushes aside"
	response_harm   = "kicks"
	min_oxy = 16      // Require atleast 16kPA oxygen
	minbodytemp = 223 // Below -50 Degrees Celcius
	maxbodytemp = 323 // Above 50 Degrees Celcius
	var/kill_verbs = list("splats", "toys with", "worries")
	var/growl_verbs = list("hisses and spits", "mrowls fiercely", "growls")

	held_items = list()

//RUNTIME IS ALIVE! SQUEEEEEEEE~
/mob/living/simple_animal/cat/Runtime
	name = "Runtime"
	desc = "GCAT"
	icon_state = "cat"
	icon_living = "cat"
	icon_dead = "cat_dead"
	gender = FEMALE
	is_pet = TRUE

/mob/living/simple_animal/cat/Runtime/on_reagent_change()
	if(src.icon_living != "original")
		var/m_amount = reagents.get_reagent_amount(METHYLIN)
		if(m_amount >= 4) /* We want 5 units, but we're accounting for metabolism ticks here. */
			reagents.remove_reagent_by_type(METHYLIN, m_amount)
			playsound(src, 'sound/effects/bubbles.ogg', 80, 1)
			for(var/mob/M in view())
				to_chat(M, "<span class='notice'>\The [src]'s fur vibrates and shimmers as a mind-enhancing solution flows through \his... and \she transforms!</span>") /* BYOND doesn't have an equivalent macro for "her"... */
			espify()

/mob/living/simple_animal/cat/Proc
	name = "Proc"

/mob/living/simple_animal/cat/salem
	name = "Salem"
	desc = "Meow."
	icon_state = "salem"
	icon_living= "salem"
	icon_dead= "salem_dead"
	gender = FEMALE
	holder_type = /obj/item/weapon/holder/animal/salem
	is_pet=TRUE

/mob/living/simple_animal/cat/kitten
	name = "kitten"
	desc = "D'aaawwww!"
	icon_state = "kitten"
	icon_living = "kitten"
	icon_dead = "kitten_dead"
	gender = NEUTER
	size = SIZE_TINY

/mob/living/simple_animal/cat/New()
	..()
	// The old Life() splatted an adjacent mouse on every 2 s tick and looked for
	// one to chase (oview 3) every sixth tick; one finder every 2 s covers both.
	use_idle_tree(bt_hunting_idle_tree(/mob/living/simple_animal/mouse, AI_ACTION_INTERVAL))

/// The old hunt walked with start_walk_to(movement_target, 0, 3).
/mob/living/simple_animal/cat/ai_step_delay()
	return 3

// Keep the legacy once-per-Life growl while a mouse is in view; the tree owns
// the actual hunt, but this flavor was not part of the decision layer.
/mob/living/simple_animal/cat/Life()
	. = ..()
	if(!isUnconscious() && !stat)
		for(var/mob/living/simple_animal/mouse/snack in oview(src, 3))
			if(prob(15) && !snack.stat)
				emote("me",, pick("[pick(growl_verbs)] at [snack]!", "eyes [snack] hungrily."))
			break

// The cat's kill is a splat, not a punch; the hunt leaf calls this hook.
/mob/living/simple_animal/cat/ai_hunt_kill(atom/target)
	if(istype(target, /mob/living/simple_animal/mouse))
		var/mob/living/simple_animal/mouse/M = target
		// Legacy cat Life() refused to splat a mouse locked in a critter cage
		// (cat.dm:92 at a60da86c3a1); keep the same last line of defense.
		if(M.locked_to && istype(M.locked_to, /obj/item/critter_cage))
			return FALSE
		M.splat()
		visible_message("<span class='warning'>\The [name] [pick(kill_verbs)] \the [M]!</span>")
		return TRUE
	return ..()

/mob/living/simple_animal/cat/attack_hand(mob/living/carbon/human/M)
	. = ..()
	react_to_touch(M)
	M.delayNextAttack(2 SECONDS)

/mob/living/simple_animal/cat/get_butchering_products()
	return list(/datum/butchering_product/skin/cat)

/mob/living/simple_animal/cat/proc/react_to_touch(mob/M)
	if(M && !isUnconscious())
		switch(M.a_intent)
			if(I_HELP)
				var/image/heart = image('icons/mob/animal.dmi',src,"heart-ani2")
				heart.plane = ABOVE_HUMAN_PLANE
				flick_overlay(heart, list(M.client), 20)
				emote("me", EMOTE_AUDIBLE, "purrs.")
				playsound(loc, 'sound/voice/catpurr.ogg', 50, 1)
			if(I_HURT)
				playsound(loc, 'sound/voice/cathiss.ogg', 50, 1)
				emote("me", EMOTE_AUDIBLE, "hisses.")

/mob/living/simple_animal/cat/proc/espify()
	desc = "The product of irresponsible chemistry. She's acutely aware of your presence."
	icon_state = "original"
	icon_living = "original"
	icon_dead = "original_dead"

/mob/living/simple_animal/cat/snek/react_to_touch(mob/M)
	return 0 // SNAKES DO NOT MEOW. WHY ARE THEY A CAT SUBTYPE?

/mob/living/simple_animal/cat/snek
	name = "snake"
	desc = "sssSSSSsss"
	icon_state = "snek"
	icon_living = "snek"
	icon_dead = "snek_dead"
	gender = NEUTER
	speak = list("SssssSSSS.", "Slirp.","HSSSSS")
	speak_emote = list("hisses")
	emote_hear = list("hisses")
	emote_see = list("slithers")
	emote_sound = list() // stops snakes purring
	kill_verbs = list("strikes at", "splats", "bites", "lunges at")
	growl_verbs = list("hisses")

	species_type = /mob/living/simple_animal/cat/snek
	butchering_drops = null
	childtype = null
	holder_type = /obj/item/weapon/holder/animal/snek

/mob/living/simple_animal/cat/snek/corpus
	name = "Corpus"
	density = 0
	is_pet=TRUE

var/list/wizard_snakes = list()

/mob/living/simple_animal/cat/snek/wizard
	health = 5
	maxHealth = 5

/mob/living/simple_animal/cat/snek/wizard/New(turf/T, var/spell_holder)	//For the snake spell
	..(T)
	if(spell_holder)
		wizard_snakes[src] = spell_holder

/mob/living/simple_animal/cat/snek/wizard/death(var/gibbed = FALSE)
	..(TRUE)
	if(!transmogrify())
		visible_message("<span class='notice'>\The [src] vanishes!</span>")
		qdel(src)

/mob/living/simple_animal/cat/snek/wizard/Destroy()
	wizard_snakes[src] = null
	wizard_snakes -= src
	..()

/mob/living/simple_animal/cat/snek/pudge
	name = "Pudge"
	desc = "You've never seen a snake like this before. It is quite chubby!"
	icon_state = "pudge"
	icon_living = "pudge"
	icon_dead = "pudge_dead"
	gender = NEUTER
	speak = list("Meep!", "Chirp!","Mweeeb!")
	speak_emote = list("squeaks")
	emote_hear = list("squeaks")
	emote_see = list("slithers")
	emote_sound = list() // stops snakes purring
	kill_verbs = list("strikes at", "splats", "bites", "lunges at")
	growl_verbs = list("squeaks")

	species_type = /mob/living/simple_animal/cat/snek
	butchering_drops = null
	childtype = null
	holder_type = /obj/item/weapon/holder/animal/snek
