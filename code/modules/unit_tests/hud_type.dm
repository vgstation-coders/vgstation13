// The hud_type of a mob must be the HUD of the first matching row of the table below, which mirrors the is* macros in __DEFINES/_macros.dm.

/datum/unit_test/hud_type
	abstract_type = /datum/unit_test/hud_type

/// The HUD datum of a mob type, the first match wins. Mobs that match no row get the default HUD.
/datum/unit_test/hud_type/proc/expected_hud(mob_type)
	var/static/list/ladder = list(
		/mob/living/carbon/human = /datum/hud/human,
		/mob/living/carbon/monkey = /datum/hud/monkey,
		/mob/living/simple_animal/corgi = /datum/hud/corgi,
		/mob/living/simple_animal/hostile/pulse_demon = /datum/hud/pulsedemon,
		/mob/living/carbon/brain = /datum/hud, // The brain has the empty default HUD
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

/// Every mob type, so the subtypes and the types without a row are covered too.
/datum/unit_test/hud_type/every_mob_type/start()
	var/checked = 0
	for(var/mob_type in typesof(/mob))
		var/mob/M = mob_type
		checked++
		var/expected = expected_hud(mob_type)
		var/actual = initial(M.hud_type)
		if(actual != expected)
			TEST_FAIL("[mob_type]: hud_type is [actual] but the table gives [expected]")
	TEST_ASSERT(checked > 100, "only [checked] mob types were checked")
