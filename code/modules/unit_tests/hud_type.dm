// Every mob picks its /datum/hud subtype with the hud_type var. These are the mobs the old isX() ladder in
// /datum/hud/proc/instantiate() had a branch for, in the order of that ladder: the first branch that matched won.

/datum/unit_test/hud_type
	abstract_type = /datum/unit_test/hud_type

/// The HUD datum the old ladder gave a mob type, the first match wins. Mobs that matched no branch (the default HUD).
/datum/unit_test/hud_type/proc/expected_hud(mob_type)
	var/static/list/ladder = list(
		/mob/living/carbon/human = /datum/hud/human,
		/mob/living/carbon/monkey = /datum/hud/monkey,
		/mob/living/simple_animal/corgi = /datum/hud/corgi,
		/mob/living/simple_animal/hostile/pulse_demon = /datum/hud/pulsedemon,
		/mob/living/carbon/brain = /datum/hud, // The brain had an empty HUD
		/mob/living/carbon/alien/larva = /datum/hud/larva, // before alien, larva is a type of alien
		/mob/living/carbon/alien = /datum/hud/alien,
		/mob/living/silicon/ai = /datum/hud/ai,
		/mob/living/silicon/robot/mommi = /datum/hud/mommi, // before robot, MoMMI is a type of robot
		/mob/living/silicon/robot = /datum/hud/robot,
		/mob/dead/observer = /datum/hud/ghost,
		/mob/living/carbon/slime = /datum/hud/slime, // both kinds of slime
		/mob/living/simple_animal/slime = /datum/hud/slime,
		/mob/living/simple_animal/borer = /datum/hud/borer,
		/mob/living/simple_animal/construct = /datum/hud/construct,
		/mob/living/simple_animal/shade = /datum/hud/shade,
		/mob/living/simple_animal/hostile/giant_spider = /datum/hud/spider,
		/mob/living/silicon/pai = /datum/hud/pai,
		/mob/living/carbon/complex/martian = /datum/hud/martian,
		/mob/living/simple_animal/hologram/advanced = /datum/hud/hologram,
		/mob/living/simple_animal/hostile/gremlin/grinch = /datum/hud/grinch,
		/mob/living/simple_animal/hostile/grue = /datum/hud/grue,
	)
	for(var/ladder_type in ladder)
		if(ispath(mob_type, ladder_type))
			return ladder[ladder_type]
	return /datum/hud

/// Each branch of the old ladder, including the pairs where the order mattered.
/datum/unit_test/hud_type/ladder_branches/start()
	var/static/list/expected = list(
		/mob/living/carbon/human = /datum/hud/human,
		/mob/living/carbon/monkey = /datum/hud/monkey,
		/mob/living/simple_animal/corgi = /datum/hud/corgi,
		/mob/living/simple_animal/hostile/pulse_demon = /datum/hud/pulsedemon,
		/mob/living/carbon/brain = /datum/hud,
		/mob/living/carbon/alien = /datum/hud/alien,
		/mob/living/carbon/alien/larva = /datum/hud/larva,
		/mob/living/silicon/ai = /datum/hud/ai,
		/mob/living/silicon/robot = /datum/hud/robot,
		/mob/living/silicon/robot/mommi = /datum/hud/mommi,
		/mob/dead/observer = /datum/hud/ghost,
		/mob/living/carbon/slime = /datum/hud/slime,
		/mob/living/simple_animal/slime = /datum/hud/slime,
		/mob/living/simple_animal/borer = /datum/hud/borer,
		/mob/living/simple_animal/construct = /datum/hud/construct,
		/mob/living/simple_animal/shade = /datum/hud/shade,
		/mob/living/simple_animal/hostile/giant_spider = /datum/hud/spider,
		/mob/living/silicon/pai = /datum/hud/pai,
		/mob/living/carbon/complex/martian = /datum/hud/martian,
		/mob/living/simple_animal/hologram/advanced = /datum/hud/hologram,
		/mob/living/simple_animal/hostile/gremlin/grinch = /datum/hud/grinch,
		/mob/living/simple_animal/hostile/grue = /datum/hud/grue,
	)
	for(var/mob_type in expected)
		var/mob/M = mob_type
		TEST_ASSERT_EQUAL(initial(M.hud_type), expected[mob_type], "[mob_type] has the wrong hud_type")

/// Every mob type, not only the ones above, gets the HUD the old ladder gave it. This also covers the subtypes
/// (the nurse spider, the construct kinds...) and the types that have no branch.
/datum/unit_test/hud_type/every_mob_type/start()
	var/checked = 0
	for(var/mob_type in typesof(/mob))
		var/mob/M = mob_type
		checked++
		var/expected = expected_hud(mob_type)
		var/actual = initial(M.hud_type)
		if(actual != expected)
			TEST_FAIL("[mob_type]: hud_type is [actual] but the old ladder gave [expected]")
	TEST_ASSERT(checked > 100, "only [checked] mob types were checked")