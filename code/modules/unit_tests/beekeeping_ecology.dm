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

// A zone an earlier test invalidated makes return_air() overwrite the turf's air on every call, so edits to it are lost.
/datum/unit_test/proc/beekeeping_test_air(var/turf/T)
	for(var/turf/simulated/floor/F in block(run_loc_bottom_left, run_loc_top_right))
		F.update_air_properties()
	return T.return_air()

/datum/unit_test/beekeeping_ecology_temperature/start()
	var/turf/T = get_test_turf(0, 0)
	var/datum/gas_mixture/air = beekeeping_test_air(T)
	var/original_temperature = air.temperature
	var/datum/seed/genome = beekeeping_test_genome()

	air.temperature = genome.ideal_heat + genome.heat_tolerance + 1
	var/mob/living/simple_animal/bee/adminSpawned/hot_bee = beekeeping_ecology_bee(genome, T)
	var/datum/bee/hot_datum = hot_bee.bees[1]
	hot_bee.Life()
	TEST_ASSERT_EQUAL(hot_datum.health, hot_datum.maxHealth - BEE_ENVIRONMENT_DAMAGE, "A bee swarm did not take the named environment damage outside temperature tolerance.")
	TEST_ASSERT_EQUAL(hot_bee.heat_slowdown_fraction, 1, "A bee swarm at the temperature edge did not get the maximum heat slowdown fraction.")
	TEST_ASSERT_EQUAL(hot_bee.get_heat_slowdown_multiplier(), BEE_HEAT_SLOWDOWN_FACTOR, "A bee swarm at the temperature edge did not get the maximum heat slowdown multiplier.")

	air.temperature = genome.ideal_heat
	var/mob/living/simple_animal/bee/adminSpawned/ideal_bee = beekeeping_ecology_bee(genome, get_test_turf(2, 0))
	var/datum/bee/ideal_datum = ideal_bee.bees[1]
	ideal_bee.Life()
	TEST_ASSERT_EQUAL(ideal_datum.health, ideal_datum.maxHealth, "A bee swarm took damage at its ideal temperature.")
	TEST_ASSERT_EQUAL(ideal_bee.heat_slowdown_fraction, 0, "A bee swarm slowed down at its ideal temperature.")
	TEST_ASSERT_EQUAL(ideal_bee.get_heat_slowdown_multiplier(), 1, "A bee swarm got a heat slowdown multiplier at its ideal temperature.")

	air.temperature = genome.ideal_heat + genome.heat_tolerance * (BEE_HEAT_COMFORT_FRACTION + (1 - BEE_HEAT_COMFORT_FRACTION) / 2)
	var/mob/living/simple_animal/bee/adminSpawned/warm_bee = beekeeping_ecology_bee(genome, get_test_turf(4, 0))
	var/datum/bee/warm_datum = warm_bee.bees[1]
	warm_bee.Life()
	TEST_ASSERT_EQUAL(warm_datum.health, warm_datum.maxHealth, "A bee swarm took damage inside its comfort band.")
	TEST_ASSERT(abs(warm_bee.heat_slowdown_fraction - 0.5) < 0.001, "Temperature slowdown is not linear past the comfort band.")
	TEST_ASSERT(abs(warm_bee.get_heat_slowdown_multiplier() - (1 + 0.5 * (BEE_HEAT_SLOWDOWN_FACTOR - 1))) < 0.001, "The heat slowdown multiplier does not share the slowdown fraction.")

	air.temperature = genome.ideal_heat + genome.heat_tolerance + 1
	var/datum/seed/fragile_genome = beekeeping_test_genome()
	fragile_genome.endurance = 50
	var/mob/living/simple_animal/bee/adminSpawned/fragile_bee = beekeeping_ecology_bee(fragile_genome, get_test_turf(6, 0))
	var/datum/bee/fragile_datum = fragile_bee.bees[1]
	fragile_bee.Life()
	TEST_ASSERT_EQUAL(fragile_datum.health, fragile_datum.maxHealth - BEE_ENVIRONMENT_DAMAGE * 2, "Environment damage did not scale with endurance.")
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
	TEST_ASSERT_EQUAL(bee.heat_slowdown_fraction, 0, "Baseline bees slowed down at room temperature.")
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

/datum/unit_test/proc/beekeeping_ecology_splice_plant(var/datum/seed/genome, var/ideal_heat, var/heat_tolerance, var/lowkpa, var/highkpa)
	var/datum/seed/plant = SSplant.seeds["tomato"].diverge(1)
	plant.ideal_heat = ideal_heat
	plant.heat_tolerance = heat_tolerance
	plant.ideal_light = INSECT_GENOME_IDEAL_LIGHT
	plant.light_tolerance = INSECT_GENOME_LIGHT_TOLERANCE
	plant.lowkpa_tolerance = lowkpa
	plant.highkpa_tolerance = highkpa
	genome.apply_gene(plant.get_gene(GENE_ECOLOGY), GENEGUN_MODE_PURGE)
	return genome

/datum/unit_test/proc/beekeeping_ecology_hive(var/datum/seed/genome, var/turf/T)
	var/obj/machinery/apiary/hive = allocate(/obj/machinery/apiary, T)
	hive.species = bees_species[BEESPECIES_NORMAL]
	genome.lifespan = 0
	hive.set_genome(genome)
	hive.queen_bees_inside = 1
	hive.worker_bees_inside = genome.production
	hive.nutrilevel = 100
	hive.lastcycle = world.time - hive.cycledelay - 1
	return hive

/datum/unit_test/beekeeping_ecology_air
	abstract_type = /datum/unit_test/beekeeping_ecology_air
	var/datum/gas_mixture/saved_air = null
	var/list/saved_gas = null
	var/saved_temperature = null

/datum/unit_test/beekeeping_ecology_air/proc/save_air(var/turf/T)
	saved_air = beekeeping_test_air(T)
	saved_gas = saved_air.gas.Copy()
	saved_temperature = saved_air.temperature
	return saved_air

// The runner calls this even when a test failed or runtimed, and before it deletes the hives that sent the workers out.
/datum/unit_test/beekeeping_ecology_air/delete_allocated()
	for(var/obj/machinery/apiary/hive in allocated)
		for(var/datum/bee/B in hive.bees_outside_hive)
			if(B.mob)
				qdel(B.mob)
		for(var/obj/effect/decal/cleanable/bee/corpse in get_turf(hive))
			qdel(corpse)
	if(saved_air)
		saved_air.gas = saved_gas
		saved_air.temperature = saved_temperature
		saved_air.update_values()
		saved_air = null
	..()

/datum/unit_test/beekeeping_ecology_air/spliced_vacuum/start()
	var/turf/T = get_test_turf(0, 0)
	save_air(T)
	beekeeping_xeno_set_air(T, list())

	var/datum/seed/baseline_genome = beekeeping_test_genome()
	var/mob/living/simple_animal/bee/adminSpawned/baseline_bee = beekeeping_ecology_bee(baseline_genome, T)
	var/datum/bee/baseline_datum = baseline_bee.bees[1]
	baseline_bee.Life()
	TEST_ASSERT_EQUAL(baseline_datum.health, baseline_datum.maxHealth, "A baseline bee took damage in a vacuum.")

	var/datum/seed/pressured_genome = beekeeping_ecology_splice_plant(beekeeping_test_genome(), T20C, 100, 25, 200)
	var/mob/living/simple_animal/bee/adminSpawned/pressured_bee = beekeeping_ecology_bee(pressured_genome, get_test_turf(2, 0))
	var/datum/bee/pressured_datum = pressured_bee.bees[1]
	pressured_bee.Life()
	TEST_ASSERT_EQUAL(pressured_datum.health, pressured_datum.maxHealth - BEE_ENVIRONMENT_DAMAGE, "A bee carrying an ordinary plant's pressure range did not take damage in a vacuum.")

	var/datum/seed/vacuum_genome = beekeeping_ecology_splice_plant(beekeeping_test_genome(), T20C, 100, 25, 200)
	beekeeping_ecology_splice_plant(vacuum_genome, T20C, 100, 0, 200)
	TEST_ASSERT_EQUAL(vacuum_genome.lowkpa_tolerance, 0, "Splicing a vacuum-tolerant plant's ecology did not lower the low pressure tolerance.")
	var/mob/living/simple_animal/bee/adminSpawned/vacuum_bee = beekeeping_ecology_bee(vacuum_genome, get_test_turf(4, 0))
	var/datum/bee/vacuum_datum = vacuum_bee.bees[1]
	vacuum_bee.Life()
	TEST_ASSERT_EQUAL(vacuum_datum.health, vacuum_datum.maxHealth, "A bee spliced with a vacuum-tolerant plant's ecology took damage in a vacuum.")

	var/obj/machinery/apiary/pressured_hive = beekeeping_ecology_hive(beekeeping_ecology_splice_plant(beekeeping_test_genome(), T20C, 100, 25, 200), get_test_turf(0, 2))
	var/pressured_workers = pressured_hive.worker_bees_inside
	pressured_hive.process()
	TEST_ASSERT_EQUAL(pressured_hive.bees_outside_hive.len, 0, "A hive whose bees need air sent workers out into a vacuum.")
	TEST_ASSERT_EQUAL(pressured_hive.worker_bees_inside, pressured_workers - ceil(pressured_workers * BEE_HIVE_AIR_DEATH_FRACTION), "A hive whose bees need air did not lose workers in a vacuum.")

	var/obj/machinery/apiary/vacuum_hive = beekeeping_ecology_hive(vacuum_genome, get_test_turf(2, 2))
	var/vacuum_workers = vacuum_hive.worker_bees_inside
	vacuum_hive.process()
	TEST_ASSERT_EQUAL(vacuum_hive.bees_outside_hive.len, 1, "A hive spliced with a vacuum-tolerant plant's ecology did not send a worker out into a vacuum.")
	TEST_ASSERT_EQUAL(vacuum_hive.worker_bees_inside, vacuum_workers - 1, "A hive spliced with a vacuum-tolerant plant's ecology lost workers in a vacuum.")

/datum/unit_test/beekeeping_ecology_air/burn_chamber/start()
	var/turf/T = get_test_turf(0, 0)
	var/datum/gas_mixture/air = save_air(T)
	var/burn_temperature = INSECT_BEE_MAX_TEMPERATURE * 3
	air.temperature = burn_temperature

	var/datum/seed/baseline_genome = beekeeping_test_genome()
	TEST_ASSERT(burn_temperature > baseline_genome.ideal_heat + baseline_genome.heat_tolerance, "The test burn chamber is not hotter than the baseline limit.")
	var/obj/machinery/apiary/baseline_hive = beekeeping_ecology_hive(baseline_genome, T)
	var/baseline_workers = baseline_hive.worker_bees_inside
	baseline_hive.process()
	TEST_ASSERT_EQUAL(baseline_hive.bees_outside_hive.len, 0, "A baseline hive sent a worker out into a burn chamber.")
	TEST_ASSERT_EQUAL(baseline_hive.worker_bees_inside, baseline_workers - ceil(baseline_workers * BEE_HIVE_AIR_DEATH_FRACTION), "A baseline hive did not lose workers in a burn chamber.")
	TEST_ASSERT_NOTNULL(locate(/obj/effect/decal/cleanable/bee) in T, "Workers killed by a burn chamber left no corpses.")

	var/datum/seed/hot_genome = beekeeping_ecology_splice_plant(beekeeping_test_genome(), burn_temperature, 100, 0, INSECT_GENOME_HIGHKPA_TOLERANCE)
	var/obj/machinery/apiary/hot_hive = beekeeping_ecology_hive(hot_genome, get_test_turf(2, 0))
	var/hot_workers = hot_hive.worker_bees_inside
	hot_hive.process()
	TEST_ASSERT_EQUAL(hot_hive.bees_outside_hive.len, 1, "A hive spliced with a heat-loving plant's ecology did not send a worker out into a burn chamber.")
	TEST_ASSERT_EQUAL(hot_hive.worker_bees_inside, hot_workers - 1, "A hive spliced with a heat-loving plant's ecology lost workers in a burn chamber.")

	air.temperature = T20C
	var/obj/machinery/apiary/room_hive = beekeeping_ecology_hive(beekeeping_test_genome(), get_test_turf(4, 0))
	var/room_workers = room_hive.worker_bees_inside
	room_hive.process()
	TEST_ASSERT_EQUAL(room_hive.bees_outside_hive.len, 1, "A baseline hive did not send a worker out at room temperature.")
	TEST_ASSERT_EQUAL(room_hive.worker_bees_inside, room_workers - 1, "A baseline hive lost workers at room temperature.")

/datum/unit_test/beekeeping_ecology_air/angry_nest/start()
	var/turf/T = get_test_turf(0, 0)
	var/datum/gas_mixture/air = save_air(T)
	var/burn_temperature = INSECT_BEE_MAX_TEMPERATURE * 3
	air.temperature = burn_temperature

	var/obj/machinery/apiary/wild/angry/baseline_nest = allocate(/obj/machinery/apiary/wild/angry, T)
	baseline_nest.genome.lifespan = 0
	baseline_nest.worker_bees_inside = 20
	baseline_nest.lastcycle = world.time - baseline_nest.cycledelay - 1
	baseline_nest.process()
	TEST_ASSERT_EQUAL(baseline_nest.bees_outside_hive.len, 0, "A baseline angry nest sent a swarm out into a burn chamber.")
	TEST_ASSERT_EQUAL(baseline_nest.worker_bees_inside, 20 - ceil(20 * BEE_HIVE_AIR_DEATH_FRACTION), "A baseline angry nest did not lose workers in a burn chamber.")

	var/obj/machinery/apiary/wild/angry/hot_nest = allocate(/obj/machinery/apiary/wild/angry, get_test_turf(2, 0))
	var/datum/seed/hot_genome = beekeeping_ecology_splice_plant(beekeeping_test_genome(), burn_temperature, 100, 0, INSECT_GENOME_HIGHKPA_TOLERANCE)
	hot_genome.lifespan = 0
	hot_nest.set_genome(hot_genome)
	hot_nest.worker_bees_inside = 20
	hot_nest.lastcycle = world.time - hot_nest.cycledelay - 1
	hot_nest.process()
	TEST_ASSERT_EQUAL(hot_nest.bees_outside_hive.len, 1, "An angry nest spliced with a heat-loving plant's ecology did not send a swarm out into a burn chamber.")
	TEST_ASSERT_EQUAL(hot_nest.worker_bees_inside, 19, "An angry nest spliced with a heat-loving plant's ecology lost workers in a burn chamber.")

/datum/unit_test/beekeeping_ecology_air/forage_range/start()
	var/turf/T = get_test_turf(0, 0)
	var/datum/gas_mixture/air = save_air(get_test_turf(1, 0))
	var/burn_temperature = INSECT_BEE_MAX_TEMPERATURE * 3
	air.temperature = burn_temperature

	var/obj/machinery/portable_atmospherics/hydroponics/tray = allocate(/obj/machinery/portable_atmospherics/hydroponics, get_test_turf(1, 0))
	tray.seed = SSplant.seeds["tomato"].diverge(1)
	tray.plant_health = tray.seed.endurance

	var/mob/living/simple_animal/bee/adminSpawned/baseline_bee = beekeeping_ecology_bee(beekeeping_test_genome(), T)
	baseline_bee.mood_change(BEE_OUT_FOR_PLANTS)
	baseline_bee.Life()
	TEST_ASSERT_NULL(baseline_bee.target_plant, "A baseline swarm went for a plant in air outside its range.")

	var/datum/seed/hot_genome = beekeeping_ecology_splice_plant(beekeeping_test_genome(), burn_temperature, 100, 0, INSECT_GENOME_HIGHKPA_TOLERANCE)
	var/mob/living/simple_animal/bee/adminSpawned/hot_bee = beekeeping_ecology_bee(hot_genome, get_test_turf(0, 1))
	hot_bee.mood_change(BEE_OUT_FOR_PLANTS)
	hot_bee.Life()
	TEST_ASSERT_EQUAL(hot_bee.target_plant, tray, "A swarm spliced with a heat-loving plant's ecology did not go for a plant in a burn chamber.")

	air.temperature = T20C
	var/mob/living/simple_animal/bee/adminSpawned/room_bee = beekeeping_ecology_bee(beekeeping_test_genome(), get_test_turf(2, 0))
	room_bee.mood_change(BEE_OUT_FOR_PLANTS)
	room_bee.Life()
	TEST_ASSERT_EQUAL(room_bee.target_plant, tray, "A baseline swarm did not go for a plant at room temperature.")

/datum/unit_test/beekeeping_ecology_light/start()
	var/datum/seed/baseline_genome = beekeeping_test_genome()
	var/mob/living/simple_animal/bee/adminSpawned/baseline_bee = beekeeping_ecology_bee(baseline_genome, get_test_turf(0, 0))
	baseline_bee.Life()
	TEST_ASSERT_EQUAL(baseline_bee.light_erratic_chance, 0, "Baseline bees moved erratically in baseline lighting.")

	var/turf/T = get_test_turf(6, 6)
	TEST_ASSERT(T.dynamic_lighting, "The test turf is not dynamic-lit, so get_lumcount() cannot be tested.")
	SSlighting.fire(FALSE, FALSE)
	TEST_ASSERT_NOTNULL(T.lighting_overlay, "The test turf has no lighting overlay, so get_lumcount() would not read real lighting.")
	var/lumcount = T.get_lumcount()
	TEST_ASSERT(lumcount > 0, "The test turf is completely dark, so the light test cannot distinguish real lighting.")
	var/datum/seed/actual_genome = beekeeping_test_genome()
	actual_genome.ideal_light = 0
	actual_genome.light_tolerance = 0
	var/mob/living/simple_animal/bee/adminSpawned/actual_bee = beekeeping_ecology_bee(actual_genome, T)
	actual_bee.Life()
	var/expected_chance = min(BEE_LIGHT_ERRATIC_MAX_CHANCE, lumcount * BEE_LIGHT_ERRATIC_MAX_CHANCE)
	TEST_ASSERT_EQUAL(round(actual_bee.light_erratic_chance, 0.01), round(expected_chance, 0.01), "A swarm's erratic chance did not use the turf's get_lumcount() lighting.")

	var/datum/seed/erratic_genome = beekeeping_test_genome()
	erratic_genome.ideal_light = BEE_LIGHT_LEVEL_MAX * 2
	erratic_genome.light_tolerance = 0
	var/turf/erratic_turf = get_test_turf(2, 2)
	var/turf/open_turf = get_step(erratic_turf, EAST)
	for(var/dir in alldirs)
		if(dir == EAST)
			continue
		var/turf/neighbor = get_step(erratic_turf, dir)
		if(neighbor)
			allocate(/obj/structure/closet, neighbor)
	var/mob/living/simple_animal/bee/adminSpawned/erratic_bee = beekeeping_ecology_bee(erratic_genome, erratic_turf)
	erratic_bee.Life()
	TEST_ASSERT_EQUAL(erratic_bee.light_erratic_chance, BEE_LIGHT_ERRATIC_MAX_CHANCE, "A swarm far out of light tolerance did not reach the erratic movement cap.")
	erratic_bee.light_erratic_chance = 100
	erratic_bee.Move(erratic_turf)
	TEST_ASSERT_EQUAL(get_turf(erratic_bee), open_turf, "Erratic light movement did not take the only open adjacent step.")

/datum/unit_test/beekeeping_ecology_light_diagonal/start()
	var/turf/start = get_test_turf(4, 4)
	var/turf/diagonal = get_step(start, NORTHEAST)
	for(var/dir in alldirs)
		if(dir == NORTHEAST)
			continue
		allocate(/obj/structure/closet, get_step(start, dir))
	var/datum/seed/genome = beekeeping_test_genome()
	genome.ideal_light = BEE_LIGHT_LEVEL_MAX * 2
	genome.light_tolerance = 0
	var/mob/living/simple_animal/bee/adminSpawned/bee = beekeeping_ecology_bee(genome, start)
	bee.light_erratic_chance = 100
	bee.Move(start)
	TEST_ASSERT(!is_blocked_turf(diagonal), "The diagonal erratic test target is blocked.")
	TEST_ASSERT_EQUAL(get_turf(bee), start, "Erratic light movement cut the corner between two walls.")

/datum/unit_test/beekeeping_ecology_light_windoor/start()
	var/turf/start = get_test_turf(4, 4)
	for(var/dir in alldirs)
		if(dir == EAST)
			continue
		allocate(/obj/structure/closet, get_step(start, dir))
	var/obj/machinery/door/window/windoor = allocate(/obj/machinery/door/window, start)
	windoor.dir = EAST
	var/datum/seed/genome = beekeeping_test_genome()
	genome.ideal_light = BEE_LIGHT_LEVEL_MAX * 2
	genome.light_tolerance = 0
	var/mob/living/simple_animal/bee/adminSpawned/bee = beekeeping_ecology_bee(genome, start)
	bee.light_erratic_chance = 100
	bee.Move(start)
	TEST_ASSERT_EQUAL(get_turf(bee), start, "Erratic light movement passed through a closed windoor.")

/datum/unit_test/beekeeping_endurance_tiers/start()
	var/list/endurances = list(50, 100, 150)
	var/list/expected_multipliers = list(2, 1, 0.5)
	var/list/expected_health = list(4, 7, 8.5)
	for(var/i = 1 to endurances.len)
		var/datum/seed/genome = beekeeping_test_genome()
		genome.endurance = endurances[i]
		var/mob/living/simple_animal/bee/adminSpawned/bee = beekeeping_ecology_bee(genome, get_test_turf((i - 1) * 2, 0))
		var/datum/bee/B = bee.bees[1]
		TEST_ASSERT_EQUAL(bee.get_endurance_damage_multiplier(), expected_multipliers[i], "Endurance [endurances[i]] gave the wrong brute damage multiplier.")
		bee.adjustBruteLoss(3)
		TEST_ASSERT_EQUAL(B.health, expected_health[i], "Endurance [endurances[i]] gave the wrong brute damage result.")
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
	for(var/i = 1 to 20)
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
	var/expected_kills = floor(partial_before * abs(partial_genome.toxin_affinity - BEE_TOX_AFFINITY_MID) / (BEE_TOX_AFFINITY_MAX - BEE_TOX_AFFINITY_MID) + BEE_KILL_ROUNDING_EPSILON)
	TEST_ASSERT_EQUAL(partial_before - partial_insect.bees.len, expected_kills, "A partial toxin affinity did not kill the right share.")

/datum/unit_test/beekeeping_water_single_dose/start()
	var/datum/seed/genome = beekeeping_test_genome()
	genome.toxin_affinity = 6
	var/turf/T = get_test_turf(0, 0)
	var/mob/living/simple_animal/bee/adminSpawnedSwarm/swarm = beekeeping_ecology_swarm(genome, T)
	var/before = swarm.bees.len
	var/obj/effect/smoke/chem/water_smoke = allocate(/obj/effect/smoke/chem, T)
	water_smoke.reagents.add_reagent(WATER, 10)
	swarm.Life()
	var/expected_kills = floor(before * (genome.toxin_affinity - BEE_TOX_AFFINITY_MID) / (BEE_TOX_AFFINITY_MAX - BEE_TOX_AFFINITY_MID) + BEE_KILL_ROUNDING_EPSILON)
	TEST_ASSERT_EQUAL(before - swarm.bees.len, expected_kills, "Water did not kill one fraction of a high-affinity swarm on the dry-to-wet transition.")
	TEST_ASSERT(swarm.is_wet(), "Water did not wet the high-affinity swarm.")
	for(var/i = 1 to 3)
		swarm.Life()
	TEST_ASSERT_EQUAL(swarm.bees.len, before - expected_kills, "A wet swarm in water was killed again on later Life ticks.")

/datum/unit_test/beekeeping_insecticide_single_dose/start()
	var/datum/seed/genome = beekeeping_test_genome()
	genome.toxin_affinity = 3
	var/turf/T = get_test_turf(2, 0)
	var/mob/living/simple_animal/bee/adminSpawnedSwarm/swarm = beekeeping_ecology_swarm(genome, T)
	var/before = swarm.bees.len
	swarm.reagent_act(INSECTICIDE, TOUCH, 10)
	var/expected_kills = floor(before * (BEE_TOX_AFFINITY_MID - genome.toxin_affinity) / (BEE_TOX_AFFINITY_MID - BEE_TOX_AFFINITY_MIN) + BEE_KILL_ROUNDING_EPSILON)
	TEST_ASSERT_EQUAL(before - swarm.bees.len, expected_kills, "One insecticide dose did not kill its share.")

/datum/unit_test/beekeeping_campfire_endurance/start()
	var/turf/fire_turf = get_test_turf(6, 6)
	var/obj/machinery/space_heater/campfire/fire = allocate(/obj/machinery/space_heater/campfire, fire_turf)
	fire.on = TRUE
	var/datum/seed/genome = beekeeping_test_genome()
	genome.endurance = 150
	var/turf/swarm_turf = get_test_turf(5, 6)
	var/mob/living/simple_animal/bee/adminSpawnedSwarm/swarm = beekeeping_ecology_swarm(genome, swarm_turf)
	TEST_ASSERT_EQUAL(swarm.get_endurance_damage_multiplier(), 0.5, "An endurance-150 swarm has the wrong damage multiplier.")
	TEST_ASSERT(!swarm.Move(fire_turf), "A swarm moved onto a lit campfire.")
	TEST_ASSERT(QDELETED(swarm), "An endurance-150 swarm did not roast completely on a lit campfire.")
	TEST_ASSERT_NOTNULL(locate(/obj/effect/decal/cleanable/bee) in swarm_turf, "Roasted bees left no corpse.")

/datum/unit_test/beekeeping_welder_swarm/start()
	var/turf/T = get_test_turf(0, 0)
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human, get_test_turf(1, 0))
	var/obj/item/tool/weldingtool/welder = allocate(/obj/item/tool/weldingtool, get_test_turf(2, 0))
	welder.setWelding(TRUE)
	TEST_ASSERT(welder.welding && welder.damtype == BURN, "The welding tool was not lit with fire damage.")
	var/mob/living/simple_animal/bee/adminSpawnedSwarm/swarm = allocate(/mob/living/simple_animal/bee/adminSpawnedSwarm, T)
	swarm.burn_damage_modifier = 2
	swarm.attackby(welder, user)
	TEST_ASSERT_EQUAL(swarm.bees.len, MAX_BEES_PER_SWARM - 3, "A lit welding tool did not apply burn_damage_modifier before distributing fire damage.")
	for(var/datum/bee/B in swarm.bees)
		TEST_ASSERT_EQUAL(B.health, B.maxHealth, "Welder fire damage left a partially damaged bee when it should have killed three.")
	swarm.mutations.Add(M_RESIST_HEAT)
	swarm.attackby(welder, user)
	TEST_ASSERT_EQUAL(swarm.bees.len, MAX_BEES_PER_SWARM - 3, "M_RESIST_HEAT did not block welder fire damage.")
	swarm.mutations.Remove(M_RESIST_HEAT)
	swarm.register_event(/event/damaged, src, nameof(src::block_burn()))
	swarm.attackby(welder, user)
	swarm.unregister_event(/event/damaged, src, nameof(src::block_burn()))
	TEST_ASSERT_EQUAL(swarm.bees.len, MAX_BEES_PER_SWARM - 3, "The /event/damaged hook did not block welder fire damage.")
	welder.setWelding(FALSE)

/datum/unit_test/beekeeping_welder_swarm/proc/block_burn(var/kind, var/amount)
	return TRUE

/datum/unit_test/beekeeping_heat_slowdown_fast/start()
	var/turf/T = get_test_turf(0, 0)
	var/mob/living/simple_animal/bee/adminSpawned_hornet/hornet = allocate(/mob/living/simple_animal/bee/adminSpawned_hornet, T)
	TEST_ASSERT(!hornet.bee_species.slow, "Hornets are not fast bees.")
	var/mob/living/carbon/human/target = allocate(/mob/living/carbon/human, T)
	hornet.target = target
	hornet.target_turf = get_turf(target)
	hornet.heat_slowdown_fraction = 0
	hornet.MoveToTarget()
	TEST_ASSERT_EQUAL(hornet.fast_walk_lag, BEE_FAST_MOVE_DELAY, "A fast bee at its comfort edge got the wrong walk lag.")
	TEST_ASSERT_EQUAL(hornet.fast_walk_target, target, "A fast bee did not remember its walk target.")
	hornet.heat_slowdown_fraction = 0.5
	hornet.MoveToTarget()
	TEST_ASSERT_EQUAL(hornet.fast_walk_lag, BEE_FAST_MOVE_DELAY, "A one-tick heat lag change restarted the walk.")
	hornet.heat_slowdown_fraction = 1
	hornet.MoveToTarget()
	TEST_ASSERT_EQUAL(hornet.fast_walk_lag, BEE_FAST_MOVE_DELAY * BEE_HEAT_SLOWDOWN_FACTOR, "A fast bee at its tolerance edge got the wrong walk lag.")
	hornet.get_wet()
	TEST_ASSERT_NULL(hornet.fast_walk_target, "Getting wet did not clear the fast walk target.")
	TEST_ASSERT_EQUAL(hornet.fast_walk_lag, 0, "Getting wet did not clear the fast walk lag.")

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
