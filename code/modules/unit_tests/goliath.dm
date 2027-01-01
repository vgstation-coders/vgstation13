// A goliath gives whoever it has just noticed one Life() tick to react before its tentacles come up.
// The tests call Life() themselves and never sleep, so SSmob adds no ticks of its own.
/datum/unit_test/goliath
	abstract_type = /datum/unit_test/goliath

// A mob for the goliath to notice, in its sight and too far away for it to simply punch
/datum/unit_test/goliath/proc/make_prey()
	return allocate(/mob/living/simple_animal/mouse, get_test_turf(4, 0))

/datum/unit_test/goliath/proc/make_goliath(goliath_type = /mob/living/simple_animal/hostile/asteroid/goliath)
	var/mob/living/simple_animal/hostile/asteroid/goliath/G = allocate(goliath_type, get_test_turf(0, 0))
	G.wander = FALSE
	G.faction = "mining" // Dave is friendly otherwise
	return G

/datum/unit_test/goliath/proc/tentacles_at(atom/prey)
	return locate(/obj/effect/goliath_tentacle) in get_turf(prey)

/// The tree finds targets and fires on controller passes, not in Life().
/datum/unit_test/goliath/proc/life_tick(mob/living/simple_animal/hostile/asteroid/goliath/G)
	G.Life()
	for(var/pass in 1 to AI_ACTION_INTERVAL / SS_WAIT_AI_CONTROLLERS)
		unit_test_bt_pass(G.ai_controller)

/datum/unit_test/goliath/warns_new_prey/start()
	for(var/goliath_type in list(/mob/living/simple_animal/hostile/asteroid/goliath, /mob/living/simple_animal/hostile/asteroid/goliath/david/dave))
		var/mob/living/prey = make_prey()
		var/mob/living/simple_animal/hostile/asteroid/goliath/G = make_goliath(goliath_type)

		life_tick(G)
		TEST_ASSERT_EQUAL(G.target, prey, "[goliath_type] didn't notice prey in its sight.")
		TEST_ASSERT(!tentacles_at(prey), "[goliath_type] attacked prey with its tentacles as soon as it noticed it.")

		life_tick(G)
		TEST_ASSERT(tentacles_at(prey), "[goliath_type] didn't attack prey with its tentacles the tick after it noticed it.")
		TEST_ASSERT_EQUAL(G.ranged_cooldown, G.ranged_cooldown_cap, "[goliath_type] isn't on its usual cooldown after its first attack.")

		for(var/obj/effect/goliath_tentacle/tentacle in range(2, prey))
			qdel(tentacle)
		delete_allocated()

// A goliath that attacked recently already gives new prey more time than that
/datum/unit_test/goliath/keeps_long_cooldown/start()
	make_prey()
	var/mob/living/simple_animal/hostile/asteroid/goliath/G = make_goliath()
	G.ranged_cooldown = 5
	life_tick(G)
	TEST_ASSERT_NOTNULL(G.target, "The goliath didn't notice prey in its sight.")
	TEST_ASSERT_EQUAL(G.ranged_cooldown, 4, "Noticing prey changed the cooldown of a goliath that had attacked recently.")
