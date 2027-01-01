// Walker syndrome kicks whoever is next to the infected, or something that can be kicked if nobody is.
/datum/unit_test/walker_syndrome/start()
	var/turf/centre = get_test_centre()
	var/mob/living/carbon/human/infected = allocate(/mob/living/carbon/human, centre)
	var/obj/structure/walker_test/thing = allocate(/obj/structure/walker_test, get_step(centre, WEST))
	var/datum/disease2/effect/walker/symptom = allocate(/datum/disease2/effect/walker)
	symptom.multiplier = symptom.max_multiplier // Always kicks

	for(var/i in 1 to 10)
		symptom.run_effect(infected)
	TEST_ASSERT_EQUAL(thing.times_kicked, 10, "Alone, they should kick the only thing that can be kicked every time")

	var/mob/living/carbon/human/walker_test/victim = allocate(/mob/living/carbon/human/walker_test, get_step(centre, EAST))
	for(var/i in 1 to 10)
		symptom.run_effect(infected)
	TEST_ASSERT_EQUAL(victim.times_kicked, 10, "They should kick the person next to them every time")

	infected.Knockdown(10)
	symptom.run_effect(infected)
	TEST_ASSERT_EQUAL(victim.times_kicked, 10, "They shouldn't kick anyone while knocked down")

// What they kick may sleep, and the infected may never have had a player.
/datum/unit_test/walker_syndrome/life/start()
	var/turf/centre = get_test_centre()
	var/mob/living/carbon/human/infected = allocate(/mob/living/carbon/human, centre)
	var/datum/disease2/effect/walker/symptom = allocate(/datum/disease2/effect/walker)
	symptom.multiplier = symptom.max_multiplier // Always kicks

	allocate(/obj/structure/walker_test/slow, get_step(centre, WEST))
	var/started = world.time
	symptom.run_effect(infected)
	TEST_ASSERT_EQUAL(world.time, started, "The symptom shouldn't wait for what it kicked")

	TEST_ASSERT_NULL(infected.zone_sel, "The infected should have no zone selector")
	allocate(/mob/living/carbon/human, get_step(centre, EAST))
	for(var/i in 1 to 10)
		symptom.run_effect(infected) // A runtime fails the test
	TEST_ASSERT(infected.attack_log.len, "They should kick the person next to them")

/obj/structure/walker_test
	var/times_kicked = 0

/obj/structure/walker_test/kick_act()
	times_kicked++

/obj/structure/walker_test/slow/kick_act()
	sleep(1)

/mob/living/carbon/human/walker_test
	var/times_kicked = 0

/mob/living/carbon/human/walker_test/kick_act()
	times_kicked++
