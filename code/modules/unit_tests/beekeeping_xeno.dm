/datum/unit_test/proc/beekeeping_xeno_set_air(var/turf/T, var/list/gases, var/temp = T20C)
	var/datum/gas_mixture/air = beekeeping_test_air(T)
	var/scale = air.volume / CELL_VOLUME
	air.gas = list()
	for(var/gas in gases)
		air.gas[gas] = gases[gas] * scale
	air.temperature = temp
	air.update_values()
	return air

/datum/unit_test/beekeeping_xeno_baseline_breathing/start()
	var/turf/T = get_test_turf(0, 0)
	beekeeping_xeno_set_air(T, list(GAS_OXYGEN = MOLES_O2STANDARD, GAS_NITROGEN = MOLES_N2STANDARD))
	var/mob/living/simple_animal/bee/adminSpawned/station_bee = allocate(/mob/living/simple_animal/bee/adminSpawned, T)
	station_bee.wander = FALSE
	var/station_health = station_bee.health
	station_bee.Life()
	TEST_ASSERT_EQUAL(station_bee.health, station_health, "A baseline bee took breathing damage in station air ([station_health] -> [station_bee.health]).")
	qdel(station_bee)

	beekeeping_xeno_set_air(T, list(GAS_NITROGEN = MOLES_CELLSTANDARD))
	var/mob/living/simple_animal/bee/adminSpawned/nitrogen_bee = allocate(/mob/living/simple_animal/bee/adminSpawned, T)
	nitrogen_bee.wander = FALSE
	var/nitrogen_health = nitrogen_bee.health
	nitrogen_bee.Life()
	TEST_ASSERT(abs((nitrogen_health - nitrogen_bee.health) - nitrogen_bee.unsuitable_atmos_damage * nitrogen_bee.oxy_damage_modifier) < 0.001, "A baseline bee did not take unsuitable-atmos damage in nitrogen-only air ([nitrogen_health] -> [nitrogen_bee.health]).")
	qdel(nitrogen_bee)

	beekeeping_xeno_set_air(T, list(GAS_OXYGEN = MOLES_CELLSTANDARD))
	var/mob/living/simple_animal/bee/adminSpawned_chill/chill_bee = allocate(/mob/living/simple_animal/bee/adminSpawned_chill, T)
	chill_bee.wander = FALSE
	var/chill_health = chill_bee.health
	chill_bee.Life()
	TEST_ASSERT(abs((chill_health - chill_bee.health) - chill_bee.unsuitable_atmos_damage * chill_bee.oxy_damage_modifier) < 0.001, "A chill bug did not take unsuitable-atmos damage in oxygen-only air ([chill_health] -> [chill_bee.health]).")

/datum/unit_test/beekeeping_xeno_spliced_gas/start()
	var/turf/T = get_test_turf(0, 0)
	var/datum/seed/spliced_genome = beekeeping_test_genome()
	spliced_genome.consume_gasses = list(GAS_NITROGEN = BEE_GAS_CONSUME_AMOUNT)
	beekeeping_xeno_set_air(T, list(GAS_NITROGEN = MOLES_CELLSTANDARD))
	var/mob/living/simple_animal/bee/adminSpawned/nitrogen_bee = beekeeping_ecology_bee(spliced_genome, T)
	var/nitrogen_health = nitrogen_bee.health
	nitrogen_bee.Life()
	TEST_ASSERT_EQUAL(nitrogen_bee.health, nitrogen_health, "A spliced nitrogen-breathing bee took damage in nitrogen-only air.")
	qdel(nitrogen_bee)

	beekeeping_xeno_set_air(T, list(GAS_OXYGEN = MOLES_CELLSTANDARD))
	var/mob/living/simple_animal/bee/adminSpawned/oxygen_bee = beekeeping_ecology_bee(spliced_genome, T)
	var/oxygen_health = oxygen_bee.health
	oxygen_bee.Life()
	TEST_ASSERT(abs((oxygen_health - oxygen_bee.health) - oxygen_bee.unsuitable_atmos_damage * oxygen_bee.oxy_damage_modifier) < 0.001, "A spliced nitrogen-breathing bee did not take damage in oxygen-only air ([oxygen_health] -> [oxygen_bee.health]).")

/datum/unit_test/beekeeping_xeno_gas_exchange/start()
	var/turf/T = get_test_turf(0, 0)
	var/datum/seed/genome = beekeeping_test_genome()
	var/datum/gas_mixture/air = beekeeping_xeno_set_air(T, list(GAS_OXYGEN = MOLES_O2STANDARD, GAS_NITROGEN = MOLES_N2STANDARD))
	var/oxygen_before = air[GAS_OXYGEN]
	var/carbon_before = air[GAS_CARBON]
	var/total_before = air.total_moles
	var/mob/living/simple_animal/bee/adminSpawnedSwarm/swarm = beekeeping_ecology_swarm(genome, T)
	swarm.pollinating = 1
	swarm.Life()
	var/expected = BEE_GAS_CONSUME_AMOUNT * swarm.bees.len * BEE_GAS_EXCHANGE_SCALE
	TEST_ASSERT(abs((oxygen_before - air[GAS_OXYGEN]) - expected) < expected * 0.05, "Gas exchange removed [oxygen_before - air[GAS_OXYGEN]] oxygen instead of [expected] (bees [swarm.bees.len], total [total_before], air volume [air.volume]).")
	TEST_ASSERT(abs((air[GAS_CARBON] - carbon_before) - expected) < expected * 0.05, "Gas exchange exuded [air[GAS_CARBON] - carbon_before] carbon dioxide instead of [expected].")
	TEST_ASSERT(expected < total_before * 0.01, "Gas exchange moved too much gas in one Life.")

/datum/unit_test/beekeeping_xeno_gas_absorb/start()
	var/turf/T = get_test_turf(0, 0)
	var/datum/seed/genome = beekeeping_test_genome()
	genome.gas_absorb = TRUE
	var/datum/gas_mixture/air = beekeeping_xeno_set_air(T, list(GAS_OXYGEN = MOLES_O2STANDARD, GAS_NITROGEN = MOLES_N2STANDARD))
	var/oxygen_before = air[GAS_OXYGEN]
	var/carbon_before = air[GAS_CARBON]
	var/mob/living/simple_animal/bee/adminSpawnedSwarm/swarm = beekeeping_ecology_swarm(genome, T)
	swarm.pollinating = 1
	swarm.Life()
	var/expected_consume = 2 * BEE_GAS_CONSUME_AMOUNT * swarm.bees.len * BEE_GAS_EXCHANGE_SCALE
	var/expected_exude = BEE_GAS_EXUDE_AMOUNT * swarm.bees.len * BEE_GAS_EXCHANGE_SCALE
	TEST_ASSERT(abs((oxygen_before - air[GAS_OXYGEN]) - expected_consume) < expected_consume * 0.05, "gas_absorb removed [oxygen_before - air[GAS_OXYGEN]] oxygen instead of [expected_consume].")
	TEST_ASSERT(abs((air[GAS_CARBON] - carbon_before) - expected_exude) < expected_exude * 0.05, "gas_absorb exuded [air[GAS_CARBON] - carbon_before] carbon dioxide instead of [expected_exude].")

/datum/unit_test/beekeeping_xeno_alter_temp/start()
	var/turf/T = get_test_turf(0, 0)
	var/datum/seed/altered_genome = beekeeping_test_genome()
	altered_genome.alter_temp = TRUE
	var/inside_temp = altered_genome.ideal_heat + 50
	var/datum/gas_mixture/air = beekeeping_xeno_set_air(T, list(GAS_OXYGEN = MOLES_O2STANDARD, GAS_NITROGEN = MOLES_N2STANDARD), inside_temp)
	var/mob/living/simple_animal/bee/adminSpawnedSwarm/swarm = beekeeping_ecology_swarm(altered_genome, T)
	swarm.pollinating = 1
	swarm.Life()
	TEST_ASSERT(abs(air.temperature - inside_temp) < 0.001, "A swarm with alter_temp changed air temperature inside its heat tolerance.")
	var/outside_temp = altered_genome.ideal_heat + altered_genome.heat_tolerance + 10
	air.temperature = outside_temp
	air.update_values()
	swarm.Life()
	TEST_ASSERT(air.temperature < outside_temp, "A swarm with alter_temp did not cool the air toward its ideal temperature outside its heat tolerance.")
	TEST_ASSERT(air.temperature >= altered_genome.ideal_heat, "A swarm with alter_temp cooled the air past its ideal temperature.")

/datum/unit_test/beekeeping_xeno_bluespace_teleport/start()
	var/turf/target_turf = get_test_turf(4, 4)
	var/turf/start_turf = get_test_turf(0, 0)
	var/mob/living/carbon/human/target = allocate(/mob/living/carbon/human, target_turf)
	var/datum/seed/genome = beekeeping_test_genome()
	genome.teleporting = TRUE
	genome.potency = BEE_BLUESPACE_PRECISE_POTENCY
	var/mob/living/simple_animal/bee/adminSpawnedSwarm/swarm = beekeeping_ecology_swarm(genome, start_turf)
	swarm.pollinating = 1
	swarm.mood_change(BEE_OUT_FOR_ENEMIES, target)
	swarm.Life()
	TEST_ASSERT_EQUAL(get_dist(swarm, target), 1, "A precise bluespace swarm did not land adjacent to its target.")
	TEST_ASSERT_NULL(locate(/obj/effect/sparks, get_turf(swarm)), "A bluespace teleport left sparks.")

/datum/unit_test/beekeeping_xeno_bluespace_no_los/start()
	var/turf/target_turf = get_test_turf(4, 4)
	var/turf/start_turf = get_test_turf(0, 4)
	var/mob/living/carbon/human/target = allocate(/mob/living/carbon/human, target_turf)
	var/datum/seed/genome = beekeeping_test_genome()
	genome.teleporting = TRUE
	genome.potency = BEE_BLUESPACE_PRECISE_POTENCY
	var/mob/living/simple_animal/bee/adminSpawnedSwarm/swarm = beekeeping_ecology_swarm(genome, start_turf)
	swarm.pollinating = 1
	allocate(/obj/structure/window/full/reinforced/tinted, get_test_turf(2, 4))
	TEST_ASSERT(!(target in view(swarm, 7)), "The tinted window did not block line of sight.")
	swarm.mood_change(BEE_OUT_FOR_ENEMIES, target)
	swarm.Life()
	TEST_ASSERT_EQUAL(swarm.loc, start_turf, "A bluespace swarm teleported without line of sight.")

/datum/unit_test/beekeeping_xeno_bluespace_cooldown/start()
	var/turf/target_turf = get_test_turf(4, 4)
	var/turf/start_turf = get_test_turf(0, 0)
	var/mob/living/carbon/human/target = allocate(/mob/living/carbon/human, target_turf)
	var/datum/seed/genome = beekeeping_test_genome()
	genome.teleporting = TRUE
	genome.potency = BEE_BLUESPACE_PRECISE_POTENCY
	var/mob/living/simple_animal/bee/adminSpawnedSwarm/swarm = beekeeping_ecology_swarm(genome, start_turf)
	swarm.pollinating = 1
	swarm.mood_change(BEE_OUT_FOR_ENEMIES, target)
	swarm.Life()
	TEST_ASSERT_EQUAL(get_dist(swarm, target), 1, "A bluespace swarm did not teleport before its cooldown test.")
	swarm.forceMove(start_turf)
	swarm.wander = FALSE
	swarm.Life()
	TEST_ASSERT(get_dist(swarm, target) > 1, "A bluespace swarm teleported while its cooldown was running.")

	var/mob/living/simple_animal/bee/adminSpawnedSwarm/wet_swarm = beekeeping_ecology_swarm(genome, start_turf)
	wet_swarm.pollinating = 1
	wet_swarm.mood_change(BEE_OUT_FOR_ENEMIES, target)
	wet_swarm.get_wet()
	wet_swarm.Life()
	TEST_ASSERT_EQUAL(wet_swarm.loc, start_turf, "A wet bluespace swarm teleported.")

/datum/unit_test/beekeeping_xeno_bluespace_campfire/start()
	var/turf/target_turf = get_test_turf(4, 4)
	var/turf/start_turf = get_test_turf(0, 0)
	var/mob/living/carbon/human/target = allocate(/mob/living/carbon/human, target_turf)
	for(var/dx in -1 to 1)
		for(var/dy in -1 to 1)
			if(!dx && !dy)
				continue
			var/obj/machinery/space_heater/campfire/fire = allocate(/obj/machinery/space_heater/campfire, get_test_turf(4 + dx, 4 + dy))
			fire.on = TRUE
	var/datum/seed/genome = beekeeping_test_genome()
	genome.teleporting = TRUE
	genome.potency = BEE_BLUESPACE_PRECISE_POTENCY
	var/mob/living/simple_animal/bee/adminSpawnedSwarm/swarm = beekeeping_ecology_swarm(genome, start_turf)
	swarm.pollinating = 1
	swarm.mood_change(BEE_OUT_FOR_ENEMIES, target)
	swarm.Life()
	TEST_ASSERT(!swarm.turf_has_lit_campfire(get_turf(swarm)), "A bluespace swarm landed on a lit campfire.")
	TEST_ASSERT(get_dist(swarm, target) > 1, "A bluespace swarm teleported when the only adjacent tiles were lit campfires.")
	TEST_ASSERT(swarm.next_bluespace_teleport > world.time, "A failed bluespace teleport did not start its cooldown.")

/datum/unit_test/beekeeping_xeno_bluespace_corpse_undroppable/start()
	var/datum/seed/genome = beekeeping_test_genome()
	genome.teleporting = TRUE
	var/turf/T = get_test_turf(0, 0)
	var/mob/living/simple_animal/bee/adminSpawned/bee = allocate(/mob/living/simple_animal/bee/adminSpawned, T)
	bee.bees[1].genome = genome
	bee.bees[1].death()
	var/obj/effect/decal/cleanable/bee/decal = locate() in T
	var/mob/living/carbon/human/cursed_wearer = allocate(/mob/living/carbon/human, get_test_turf(1, 0))
	var/obj/item/clothing/shoes/clown_shoes/stickymagic/cursed_shoes = allocate(/obj/item/clothing/shoes/clown_shoes/stickymagic)
	TEST_ASSERT(!cursed_shoes.canremove, "The test cursed shoes can be removed.")
	cursed_wearer.equip_to_slot(cursed_shoes, slot_shoes)
	decal.Crossed(cursed_wearer)
	TEST_ASSERT_EQUAL(cursed_wearer.shoes, cursed_shoes, "A blue-space corpse removed cursed shoes.")
	TEST_ASSERT(decal.teleporting, "A blue-space corpse lost its charge on cursed shoes.")

	var/turf/T2 = get_test_turf(0, 2)
	var/mob/living/simple_animal/bee/adminSpawned/bee_two = allocate(/mob/living/simple_animal/bee/adminSpawned, T2)
	bee_two.bees[1].genome = genome
	bee_two.bees[1].death()
	var/obj/effect/decal/cleanable/bee/decal_two = locate() in T2
	var/mob/living/carbon/human/nodrop_wearer = allocate(/mob/living/carbon/human, get_test_turf(1, 2))
	var/obj/item/clothing/shoes/black/nodrop_shoes = allocate(/obj/item/clothing/shoes/black)
	nodrop_shoes.cant_drop = TRUE
	nodrop_wearer.equip_to_slot(nodrop_shoes, slot_shoes)
	decal_two.Crossed(nodrop_wearer)
	TEST_ASSERT_EQUAL(nodrop_wearer.shoes, nodrop_shoes, "A blue-space corpse removed NODROP shoes.")
	TEST_ASSERT(decal_two.teleporting, "A blue-space corpse lost its charge on NODROP shoes.")

/datum/unit_test/beekeeping_xeno_bluespace_corpse_merge/start()
	var/turf/T = get_test_turf(0, 0)
	var/turf/T2 = get_test_turf(2, 0)
	allocate(/obj/effect/decal/cleanable/bee, T)
	var/obj/effect/decal/cleanable/bee/second = allocate(/obj/effect/decal/cleanable/bee, T2)
	second.forceMove(T)
	var/datum/seed/genome = beekeeping_test_genome()
	genome.teleporting = TRUE
	var/mob/living/simple_animal/bee/adminSpawned/bee = allocate(/mob/living/simple_animal/bee/adminSpawned, T)
	bee.bees[1].genome = genome
	bee.bees[1].death()
	var/teleporting_decals = 0
	var/obj/effect/decal/cleanable/bee/marked_decal = null
	for(var/obj/effect/decal/cleanable/bee/corpse in T)
		if(corpse.teleporting)
			teleporting_decals++
			marked_decal = corpse
	TEST_ASSERT_EQUAL(teleporting_decals, 1, "A dying teleporting bee marked every corpse decal on the tile.")
	TEST_ASSERT_NOTNULL(marked_decal, "A dying teleporting bee did not mark the surviving merged corpse decal.")
	TEST_ASSERT(!marked_decal.single, "The marked corpse decal was not the one the dying bee merged into.")

/datum/unit_test/beekeeping_xeno_bluespace_corpse/start()
	TEST_ASSERT(!SSplant.seeds["bluespacebanana"].teleporting, "The bluespace banana genome unexpectedly carries the teleporting marker.")
	var/turf/T = get_test_turf(0, 0)
	var/datum/seed/genome = beekeeping_test_genome()
	genome.teleporting = TRUE
	var/mob/living/simple_animal/bee/adminSpawned/bee = allocate(/mob/living/simple_animal/bee/adminSpawned, T)
	bee.bees[1].genome = genome
	bee.bees[1].death()
	var/obj/effect/decal/cleanable/bee/decal = locate() in T
	TEST_ASSERT_NOTNULL(decal, "A teleporting bee left no corpse.")
	TEST_ASSERT(decal.teleporting, "A teleporting bee's corpse did not remember teleporting.")

	var/mob/living/carbon/human/shod = allocate(/mob/living/carbon/human, get_test_turf(1, 0))
	var/obj/item/clothing/shoes/black/shoes = allocate(/obj/item/clothing/shoes/black)
	shod.equip_to_slot(shoes, slot_shoes)
	decal.Crossed(shod)
	TEST_ASSERT_NULL(shod.shoes, "A blue-space corpse did not remove the shoes.")
	TEST_ASSERT(shoes.loc != shod, "The shoes were not teleported off the wearer.")
	TEST_ASSERT(!decal.teleporting, "A blue-space corpse was not used up.")
	TEST_ASSERT(get_dist(shoes, shod) > 1, "The shoes were not teleported far away.")

	var/mob/living/carbon/human/second = allocate(/mob/living/carbon/human, get_test_turf(1, 1))
	var/obj/item/clothing/shoes/black/second_shoes = allocate(/obj/item/clothing/shoes/black)
	second.equip_to_slot(second_shoes, slot_shoes)
	decal.Crossed(second)
	TEST_ASSERT_EQUAL(second.shoes, second_shoes, "A used blue-space corpse took shoes a second time.")

	var/turf/T2 = get_test_turf(0, 2)
	var/mob/living/simple_animal/bee/adminSpawned/bee_second = allocate(/mob/living/simple_animal/bee/adminSpawned, T2)
	bee_second.bees[1].genome = genome
	bee_second.bees[1].death()
	var/obj/effect/decal/cleanable/bee/decal_second = locate() in T2
	var/mob/living/carbon/human/lying = allocate(/mob/living/carbon/human, get_test_turf(1, 2))
	var/obj/item/clothing/shoes/black/lying_shoes = allocate(/obj/item/clothing/shoes/black)
	lying.equip_to_slot(lying_shoes, slot_shoes)
	lying.lying = TRUE
	decal_second.Crossed(lying)
	TEST_ASSERT_EQUAL(lying.shoes, lying_shoes, "A lying human triggered a blue-space corpse.")
	lying.lying = FALSE
	lying.flying = TRUE
	decal_second.Crossed(lying)
	TEST_ASSERT_EQUAL(lying.shoes, lying_shoes, "A flying human triggered a blue-space corpse.")
	lying.flying = FALSE
	var/mob/living/carbon/human/barefoot = allocate(/mob/living/carbon/human, get_test_turf(1, 3))
	decal_second.Crossed(barefoot)
	TEST_ASSERT(decal_second.teleporting, "A barefoot human used up a blue-space corpse.")
	decal_second.Crossed(lying)
	TEST_ASSERT_NULL(lying.shoes, "An upright shod human did not trigger a blue-space corpse.")
	TEST_ASSERT(!decal_second.teleporting, "A blue-space corpse was not used up by an upright shod human.")

	var/turf/T3 = get_test_turf(0, 4)
	var/mob/living/simple_animal/bee/adminSpawned/normal_bee = allocate(/mob/living/simple_animal/bee/adminSpawned, T3)
	normal_bee.bees[1].death()
	var/obj/effect/decal/cleanable/bee/normal_decal = locate() in T3
	TEST_ASSERT(!normal_decal.teleporting, "A non-teleporting bee's corpse remembered teleporting.")
	var/mob/living/carbon/human/normal_shod = allocate(/mob/living/carbon/human, get_test_turf(1, 4))
	var/obj/item/clothing/shoes/black/normal_shoes = allocate(/obj/item/clothing/shoes/black)
	normal_shod.equip_to_slot(normal_shoes, slot_shoes)
	normal_decal.Crossed(normal_shod)
	TEST_ASSERT_EQUAL(normal_shod.shoes, normal_shoes, "A normal bee corpse teleported shoes.")
