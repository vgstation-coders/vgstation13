/datum/unit_test/proc/beekeeping_ecology_bee(var/datum/seed/genome, var/turf/T)
	var/mob/living/simple_animal/bee/adminSpawned/bee = beekeeping_bee_with_genome(genome, T)
	bee.wander = FALSE
	return bee

/datum/unit_test/proc/beekeeping_ecology_swarm(var/datum/seed/genome, var/turf/T)
	var/mob/living/simple_animal/bee/adminSpawnedSwarm/swarm = allocate(/mob/living/simple_animal/bee/adminSpawnedSwarm, T)
	for(var/datum/bee/B in swarm.bees)
		B.genome = genome
	swarm.wander = FALSE
	return swarm

/datum/unit_test/beekeeping_ecology_temperature/start()
	var/turf/T = get_test_turf(0, 0)
	var/datum/gas_mixture/air = T.return_air()
	var/original_temperature = air.temperature
	var/datum/seed/genome = beekeeping_test_genome()

	air.temperature = genome.ideal_heat + genome.heat_tolerance + 1
	var/mob/living/simple_animal/bee/adminSpawned/hot_bee = beekeeping_ecology_bee(genome, T)
	var/datum/bee/hot_datum = hot_bee.bees[1]
	hot_bee.Life()
	TEST_ASSERT_EQUAL(hot_datum.health, hot_datum.maxHealth - BEE_ENVIRONMENT_DAMAGE, "A bee swarm did not take the named environment damage outside temperature tolerance.")
	TEST_ASSERT_EQUAL(hot_bee.heat_move_delay, BEE_HEAT_SLOWDOWN_MAX, "A bee swarm at the temperature edge did not get the maximum slowdown.")

	air.temperature = genome.ideal_heat
	var/mob/living/simple_animal/bee/adminSpawned/ideal_bee = beekeeping_ecology_bee(genome, get_test_turf(2, 0))
	var/datum/bee/ideal_datum = ideal_bee.bees[1]
	ideal_bee.Life()
	TEST_ASSERT_EQUAL(ideal_datum.health, ideal_datum.maxHealth, "A bee swarm took damage at its ideal temperature.")
	TEST_ASSERT_EQUAL(ideal_bee.heat_move_delay, 0, "A bee swarm slowed down at its ideal temperature.")

	air.temperature = genome.ideal_heat + genome.heat_tolerance * (BEE_HEAT_COMFORT_FRACTION + (1 - BEE_HEAT_COMFORT_FRACTION) / 2)
	var/mob/living/simple_animal/bee/adminSpawned/warm_bee = beekeeping_ecology_bee(genome, get_test_turf(4, 0))
	var/datum/bee/warm_datum = warm_bee.bees[1]
	warm_bee.Life()
	TEST_ASSERT_EQUAL(warm_datum.health, warm_datum.maxHealth, "A bee swarm took damage inside its comfort band.")
	TEST_ASSERT(abs(warm_bee.heat_move_delay - BEE_HEAT_SLOWDOWN_MAX * 0.5) < 0.001, "Temperature slowdown is not linear past the comfort band.")
	air.temperature = original_temperature

/datum/unit_test/beekeeping_ecology_baseline/start()
	var/datum/seed/baseline = SSplant.seeds["honeybee"]
	TEST_ASSERT(baseline.ideal_light - baseline.light_tolerance <= 0, "Baseline insect light tolerance does not cover darkness.")
	TEST_ASSERT(baseline.ideal_light + baseline.light_tolerance >= BEE_LIGHT_LEVEL_MAX, "Baseline insect light tolerance does not cover maximum light.")
	TEST_ASSERT_EQUAL(baseline.toxin_affinity, BEE_TOX_AFFINITY_MIN, "Baseline insect genomes do not start at minimum toxin affinity.")
	TEST_ASSERT_EQUAL(baseline.lowkpa_tolerance, INSECT_GENOME_LOWKPA_TOLERANCE, "Baseline insect low pressure tolerance is not the wide baseline.")
	TEST_ASSERT_EQUAL(baseline.highkpa_tolerance, INSECT_GENOME_HIGHKPA_TOLERANCE, "Baseline insect high pressure tolerance is not the wide baseline.")
	var/turf/T = get_test_turf(0, 0)
	T.return_air().temperature = T20C
	var/datum/seed/genome = beekeeping_test_genome()
	var/mob/living/simple_animal/bee/adminSpawned/bee = beekeeping_ecology_bee(genome, T)
	var/datum/bee/B = bee.bees[1]
	bee.Life()
	TEST_ASSERT_EQUAL(B.health, B.maxHealth, "Baseline bees took temperature or pressure damage at room temperature and station pressure.")
	TEST_ASSERT_EQUAL(bee.heat_move_delay, 0, "Baseline bees slowed down at room temperature.")
	TEST_ASSERT_EQUAL(bee.light_erratic_chance, 0, "Baseline bees moved erratically in baseline lighting.")

/datum/unit_test/beekeeping_ecology_pressure/start()
	var/turf/T = get_test_turf(0, 0)
	T.return_air().temperature = T20C
	var/datum/seed/low_genome = beekeeping_test_genome()
	low_genome.lowkpa_tolerance = 1000
	low_genome.highkpa_tolerance = 2000
	var/mob/living/simple_animal/bee/adminSpawned/low_bee = beekeeping_ecology_bee(low_genome, T)
	var/datum/bee/low_datum = low_bee.bees[1]
	low_bee.Life()
	TEST_ASSERT_EQUAL(low_datum.health, low_datum.maxHealth - BEE_ENVIRONMENT_DAMAGE, "A bee swarm did not take damage below its low pressure tolerance.")

	var/datum/seed/high_genome = beekeeping_test_genome()
	high_genome.lowkpa_tolerance = 0
	high_genome.highkpa_tolerance = 1
	var/mob/living/simple_animal/bee/adminSpawned/high_bee = beekeeping_ecology_bee(high_genome, get_test_turf(2, 0))
	var/datum/bee/high_datum = high_bee.bees[1]
	high_bee.Life()
	TEST_ASSERT_EQUAL(high_datum.health, high_datum.maxHealth - BEE_ENVIRONMENT_DAMAGE, "A bee swarm did not take damage above its high pressure tolerance.")

	var/datum/seed/baseline_genome = beekeeping_test_genome()
	var/mob/living/simple_animal/bee/adminSpawned/baseline_bee = beekeeping_ecology_bee(baseline_genome, get_test_turf(4, 0))
	var/datum/bee/baseline_datum = baseline_bee.bees[1]
	baseline_bee.Life()
	TEST_ASSERT_EQUAL(baseline_datum.health, baseline_datum.maxHealth, "Baseline bees took pressure damage at station pressure.")

/datum/unit_test/beekeeping_ecology_light/start()
	var/datum/seed/baseline_genome = beekeeping_test_genome()
	var/mob/living/simple_animal/bee/adminSpawned/baseline_bee = beekeeping_ecology_bee(baseline_genome, get_test_turf(0, 0))
	baseline_bee.Life()
	TEST_ASSERT_EQUAL(baseline_bee.light_erratic_chance, 0, "Baseline bees moved erratically in baseline lighting.")

	var/datum/seed/erratic_genome = beekeeping_test_genome()
	erratic_genome.ideal_light = BEE_LIGHT_LEVEL_MAX * 2
	erratic_genome.light_tolerance = 0
	var/mob/living/simple_animal/bee/adminSpawned/erratic_bee = beekeeping_ecology_bee(erratic_genome, get_test_turf(2, 2))
	erratic_bee.Life()
	TEST_ASSERT_EQUAL(erratic_bee.light_erratic_chance, BEE_LIGHT_ERRATIC_MAX_CHANCE, "A swarm far out of light tolerance did not reach the erratic movement cap.")
	erratic_bee.light_erratic_chance = 100
	var/turf/start_turf = get_turf(erratic_bee)
	erratic_bee.Move(start_turf)
	TEST_ASSERT(get_turf(erratic_bee) != start_turf, "Erratic light movement did not take a random adjacent step.")
	TEST_ASSERT_EQUAL(get_dist(get_turf(erratic_bee), start_turf), 1, "Erratic light movement did not stay adjacent.")

/datum/unit_test/beekeeping_endurance_tiers/start()
	var/list/endurances = list(50, 100, 150)
	var/list/expected_health = list(4, 7, 8)
	for(var/i = 1 to endurances.len)
		var/datum/seed/genome = beekeeping_test_genome()
		genome.endurance = endurances[i]
		var/mob/living/simple_animal/bee/adminSpawned/bee = beekeeping_ecology_bee(genome, get_test_turf((i - 1) * 2, 0))
		var/datum/bee/B = bee.bees[1]
		bee.adjustBruteLoss(3)
		TEST_ASSERT_EQUAL(round(B.health, 0.01), expected_health[i], "Endurance [endurances[i]] gave the wrong brute damage multiplier.")
	var/datum/seed/fire_genome = beekeeping_test_genome()
	fire_genome.endurance = 50
	var/mob/living/simple_animal/bee/adminSpawned/fire_bee = beekeeping_ecology_bee(fire_genome, get_test_turf(0, 1))
	var/datum/bee/fire_datum = fire_bee.bees[1]
	fire_bee.adjustFireLoss(3)
	TEST_ASSERT_EQUAL(round(fire_datum.health, 0.01), 4, "Fire damage did not route through the endurance damage choke point.")

/datum/unit_test/beekeeping_endurance_toxic/start()
	var/datum/seed/genome = beekeeping_test_genome()
	genome.endurance = 50
	var/mob/living/simple_animal/bee/adminSpawned/bee = beekeeping_ecology_bee(genome, get_test_turf(0, 0))
	var/datum/bee/B = bee.bees[1]
	bee.adjustBruteLoss(3, TRUE)
	TEST_ASSERT_EQUAL(round(B.health, 0.01), 7, "Toxic damage was scaled by endurance.")

/datum/unit_test/beekeeping_old_age/start()
	var/mob/living/simple_animal/bee/adminSpawned/bee = allocate(/mob/living/simple_animal/bee/adminSpawned, get_test_turf(0, 0))
	bee.wander = FALSE
	var/turf/start_turf = get_turf(bee)
	var/datum/bee/B = bee.bees[1]
	B.birth = world.time - B.genome.lifespan * BEE_LIFESPAN_UNIT - 1
	bee.Life()
	TEST_ASSERT(QDELETED(bee), "An old outside bee did not die of old age.")
	TEST_ASSERT_NOTNULL(locate(/obj/effect/decal/cleanable/bee) in start_turf, "An old outside bee left no corpse.")

	var/mob/living/simple_animal/bee/adminSpawnedQueen/queen = allocate(/mob/living/simple_animal/bee/adminSpawnedQueen, get_test_turf(2, 0))
	queen.wander = FALSE
	var/datum/bee/queen_bee/Q = queen.bees[1]
	Q.birth = world.time - Q.genome.lifespan * BEE_LIFESPAN_UNIT - 1
	queen.Life()
	TEST_ASSERT(!QDELETED(queen), "A queen died of old age.")

/datum/unit_test/beekeeping_hive_age/start()
	var/obj/machinery/apiary/hive = allocate(/obj/machinery/apiary, get_test_turf(0, 0))
	hive.species = bees_species[BEESPECIES_NORMAL]
	var/datum/seed/genome = beekeeping_test_genome()
	var/expected_cycles = 9
	genome.lifespan = expected_cycles * hive.cycledelay / BEE_LIFESPAN_UNIT
	hive.set_genome(genome)
	hive.queen_bees_inside = 1
	hive.worker_bees_inside = 9
	hive.nutrilevel = 0
	hive.lastcycle = world.time - hive.cycledelay - 1
	hive.process()
	TEST_ASSERT_EQUAL(hive.worker_bees_inside, 8, "A hive cycle did not remove worker_bees_inside / lifespan_cycles workers.")
	TEST_ASSERT_EQUAL(hive.queen_bees_inside, 1, "A hive cycle removed a queen.")

/datum/unit_test/beekeeping_hive_fed_growth/start()
	var/obj/machinery/apiary/hive = allocate(/obj/machinery/apiary, get_test_turf(0, 0))
	hive.species = bees_species[BEESPECIES_NORMAL]
	hive.set_genome(new /datum/seed/insect/bee)
	hive.queen_bees_inside = 1
	hive.worker_bees_inside = 0
	hive.nutrilevel = 100
	for(var/i = 1 to 10)
		hive.lastcycle = world.time - hive.cycledelay - 1
		hive.process()
	TEST_ASSERT(hive.worker_bees_inside > 5, "A fed baseline hive did not keep growing while its workers aged.")

/datum/unit_test/beekeeping_toxin_affinity/start()
	var/datum/reagent/water/water = allocate(/datum/reagent/water)
	var/datum/seed/min_genome = beekeeping_test_genome()
	min_genome.toxin_affinity = BEE_TOX_AFFINITY_MIN
	var/mob/living/simple_animal/bee/adminSpawned/min_bee = beekeeping_ecology_bee(min_genome, get_test_turf(0, 0))
	min_bee.reagent_act(INSECTICIDE, TOUCH, 5)
	TEST_ASSERT(QDELETED(min_bee), "Insecticide did not kill a minimum-affinity swarm.")
	var/mob/living/simple_animal/bee/adminSpawned/min_water = beekeeping_ecology_bee(min_genome, get_test_turf(1, 0))
	water.reaction_animal(min_water, TOUCH, 5)
	TEST_ASSERT(!QDELETED(min_water), "Water killed a minimum-affinity swarm.")
	TEST_ASSERT(min_water.is_wet(), "Water did not wet a minimum-affinity swarm.")

	var/datum/seed/mid_genome = beekeeping_test_genome()
	mid_genome.toxin_affinity = BEE_TOX_AFFINITY_MID
	var/mob/living/simple_animal/bee/adminSpawnedSwarm/mid_insect = beekeeping_ecology_swarm(mid_genome, get_test_turf(0, 2))
	var/mid_before = mid_insect.bees.len
	mid_insect.reagent_act(INSECTICIDE, TOUCH, 5)
	TEST_ASSERT_EQUAL(mid_insect.bees.len, mid_before, "Insecticide killed a midpoint-affinity swarm.")
	TEST_ASSERT(mid_insect.is_wet(), "Insecticide did not wet a midpoint-affinity swarm.")
	var/mob/living/simple_animal/bee/adminSpawnedSwarm/mid_water = beekeeping_ecology_swarm(mid_genome, get_test_turf(2, 2))
	water.reaction_animal(mid_water, TOUCH, 5)
	TEST_ASSERT_EQUAL(mid_water.bees.len, mid_before, "Water killed a midpoint-affinity swarm.")
	TEST_ASSERT(mid_water.is_wet(), "Water did not wet a midpoint-affinity swarm.")

	var/datum/seed/max_genome = beekeeping_test_genome()
	max_genome.toxin_affinity = BEE_TOX_AFFINITY_MAX * 10
	var/mob/living/simple_animal/bee/adminSpawnedSwarm/max_insect = beekeeping_ecology_swarm(max_genome, get_test_turf(4, 0))
	max_insect.reagent_act(INSECTICIDE, TOUCH, 5)
	TEST_ASSERT_EQUAL(max_insect.bees.len, mid_before, "Insecticide killed a maximum-affinity swarm.")
	TEST_ASSERT(max_insect.is_wet(), "Insecticide did not wet a maximum-affinity swarm.")
	var/mob/living/simple_animal/bee/adminSpawnedSwarm/max_water = beekeeping_ecology_swarm(max_genome, get_test_turf(4, 2))
	water.reaction_animal(max_water, TOUCH, 5)
	TEST_ASSERT(QDELETED(max_water), "Water did not kill a maximum-affinity swarm.")

	var/datum/seed/partial_genome = beekeeping_test_genome()
	partial_genome.toxin_affinity = 3
	partial_genome.endurance = 50
	var/mob/living/simple_animal/bee/adminSpawnedSwarm/partial_insect = beekeeping_ecology_swarm(partial_genome, get_test_turf(0, 3))
	var/partial_before = partial_insect.bees.len
	partial_insect.reagent_act(INSECTICIDE, TOUCH, 5)
	var/expected_kills = floor(partial_before * abs(partial_genome.toxin_affinity - BEE_TOX_AFFINITY_MID) / (BEE_TOX_AFFINITY_MAX - BEE_TOX_AFFINITY_MID))
	TEST_ASSERT_EQUAL(partial_before - partial_insect.bees.len, expected_kills, "A partial toxin affinity did not kill the right share.")

/datum/unit_test/beekeeping_waterproof_examine/start()
	var/datum/seed/mid_genome = beekeeping_test_genome()
	mid_genome.toxin_affinity = BEE_TOX_AFFINITY_MID
	var/mob/living/simple_animal/bee/adminSpawned/mid_bee = beekeeping_ecology_bee(mid_genome, get_test_turf(0, 0))
	var/datum/log/reader = new
	mid_bee.examine(reader)
	TEST_ASSERT(findtext(reader.log, "They look oddly waterproof."), "A midpoint-affinity swarm examine did not say they look oddly waterproof.")

	var/datum/seed/dry_genome = beekeeping_test_genome()
	dry_genome.toxin_affinity = BEE_TOX_AFFINITY_MIN
	var/mob/living/simple_animal/bee/adminSpawned/dry_bee = beekeeping_ecology_bee(dry_genome, get_test_turf(2, 0))
	var/datum/log/dry_reader = new
	dry_bee.examine(dry_reader)
	TEST_ASSERT(!findtext(dry_reader.log, "oddly waterproof"), "A non-midpoint swarm examine claimed to be waterproof.")
