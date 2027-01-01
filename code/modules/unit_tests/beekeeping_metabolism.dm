/obj/machinery/apiary/beekeeping_meat_hive/wants_meat()
	return TRUE

/datum/unit_test/beekeeping_voracious_pollination/start()
	var/datum/seed/genome = beekeeping_test_genome()
	TEST_ASSERT_EQUAL(genome.voracious, VORACIOUS_NONE, "The test bee genome did not start with no voracious gene.")
	genome.voracious = VORACIOUS_EATER
	var/turf/T = get_test_turf(0, 0)
	var/mob/living/simple_animal/bee/adminSpawned/bee = beekeeping_ecology_bee(genome, T)
	bee.intent = BEE_OUT_FOR_PLANTS
	var/obj/machinery/portable_atmospherics/hydroponics/tray = allocate(/obj/machinery/portable_atmospherics/hydroponics, T)
	tray.seed = beekeeping_test_genome()
	tray.pestlevel = 50
	tray.weedlevel = 50
	bee.target_plant = tray
	bee.pollinating = 1
	bee.Life()
	TEST_ASSERT_EQUAL(tray.get_pestlevel(), 50 - BEE_VORACIOUS_PEST_EAT, "A voracious swarm did not eat the expected pests from the tray.")
	TEST_ASSERT_EQUAL(tray.get_weedlevel(), 50 - BEE_VORACIOUS_WEED_EAT, "A voracious swarm did not eat the expected weeds from the tray.")

/datum/unit_test/beekeeping_carnivore_bite/start()
	var/datum/seed/genome = beekeeping_test_genome()
	genome.voracious = VORACIOUS_CARNIVOROUS
	genome.chems = list(TOMATOJUICE = list(1, 100))
	var/turf/T = get_test_turf(0, 0)
	var/mob/living/carbon/human/target = allocate(/mob/living/carbon/human, get_test_turf(1, 0))
	var/mob/living/simple_animal/bee/adminSpawned/bee = beekeeping_ecology_bee(genome, T)
	bee.target = target
	bee.AttackTarget()
	var/datum/bee/B = bee.bees[1]
	TEST_ASSERT_EQUAL(target.getBruteLoss(), BEE_BITE_DAMAGE, "A carnivorous bite did not deal BEE_BITE_DAMAGE brute.")
	TEST_ASSERT_EQUAL(target.getToxLoss(), 0, "A carnivorous bite dealt toxic damage.")
	TEST_ASSERT_EQUAL(target.reagents.get_reagent_amount(TOMATOJUICE), 0, "A carnivorous bite injected chemicals.")
	TEST_ASSERT(!B.spent, "A carnivorous bite marked the bee spent.")

	var/mob/living/carbon/human/armored = allocate(/mob/living/carbon/human, get_test_turf(4, 0))
	var/obj/item/clothing/suit/bio_suit/beekeeping/suit = allocate(/obj/item/clothing/suit/bio_suit/beekeeping)
	armored.equip_to_slot(suit, slot_wear_suit)
	var/obj/item/clothing/head/bio_hood/beekeeping/hood = allocate(/obj/item/clothing/head/bio_hood/beekeeping)
	armored.equip_to_slot(hood, slot_head)
	var/mob/living/simple_animal/bee/adminSpawned/armored_bee = beekeeping_ecology_bee(genome, get_test_turf(3, 0))
	armored_bee.target = armored
	armored_bee.AttackTarget()
	TEST_ASSERT_EQUAL(armored.getBruteLoss(), 0, "A beekeeping suit did not block a carnivorous bite.")

/datum/unit_test/beekeeping_carnivore_prey/start()
	var/datum/seed/genome = beekeeping_test_genome()
	genome.voracious = VORACIOUS_CARNIVOROUS
	var/mob/living/simple_animal/cockroach/prey = allocate(/mob/living/simple_animal/cockroach, get_test_turf(1, 0))
	prey.health = 1
	var/mob/living/simple_animal/bee/adminSpawned/bee = beekeeping_ecology_bee(genome, get_test_turf(0, 0))
	var/attempts = 0
	while(!QDELETED(prey) && attempts < 20)
		bee.Life()
		attempts++
	TEST_ASSERT(QDELETED(prey), "A carnivorous swarm did not kill a cockroach.")
	TEST_ASSERT_NOTNULL(locate(/obj/effect/decal/cleanable/cockroach_remains) in get_test_turf(1, 0), "A bitten cockroach did not use its normal death.")

/datum/unit_test/beekeeping_carnivore_foreign_swarm/start()
	var/datum/seed/attacker_genome = beekeeping_test_genome()
	attacker_genome.voracious = VORACIOUS_CARNIVOROUS
	attacker_genome.name = "attacker line"
	var/datum/seed/prey_genome = beekeeping_test_genome()
	prey_genome.name = "prey line"
	var/turf/T = get_test_turf(4, 4)
	var/mob/living/simple_animal/bee/adminSpawnedSwarm/attacker = beekeeping_ecology_swarm(attacker_genome, T)
	var/mob/living/simple_animal/bee/adminSpawnedSwarm/prey = allocate(/mob/living/simple_animal/bee/adminSpawnedSwarm, T)
	for(var/datum/bee/B in prey.bees)
		B.genome = prey_genome
	prey.wander = FALSE
	attacker.pollinating = 1
	prey.pollinating = 1
	var/attacker_before = attacker.bees.len
	var/prey_before = prey.bees.len
	attacker.Life()
	TEST_ASSERT_EQUAL(attacker.bees.len, attacker_before, "A foreign swarm ate the carnivorous swarm's bees.")
	TEST_ASSERT_EQUAL(prey.bees.len, prey_before - BEE_CARNIVORE_BEES_EATEN, "A carnivorous swarm did not eat the expected bees from a foreign swarm.")

/datum/unit_test/beekeeping_carnivore_mutual/start()
	var/datum/seed/first_genome = beekeeping_test_genome()
	first_genome.voracious = VORACIOUS_CARNIVOROUS
	first_genome.name = "first line"
	var/datum/seed/second_genome = beekeeping_test_genome()
	second_genome.voracious = VORACIOUS_CARNIVOROUS
	second_genome.name = "second line"
	var/turf/T = get_test_turf(2, 4)
	var/mob/living/simple_animal/bee/adminSpawnedSwarm/first = beekeeping_ecology_swarm(first_genome, T)
	var/mob/living/simple_animal/bee/adminSpawnedSwarm/second = beekeeping_ecology_swarm(second_genome, T)
	first.pollinating = 1
	second.pollinating = 1
	var/first_before = first.bees.len
	var/second_before = second.bees.len
	first.Life()
	second.Life()
	TEST_ASSERT_EQUAL(first.bees.len, first_before - BEE_CARNIVORE_BEES_EATEN, "Two carnivorous swarms did not eat each other.")
	TEST_ASSERT_EQUAL(second.bees.len, second_before - BEE_CARNIVORE_BEES_EATEN, "Two carnivorous swarms did not eat each other.")

/datum/unit_test/beekeeping_carnivore_own_genome/start()
	var/datum/seed/genome = beekeeping_test_genome()
	genome.voracious = VORACIOUS_CARNIVOROUS
	var/turf/T = get_test_turf(0, 4)
	var/mob/living/simple_animal/bee/adminSpawnedSwarm/first = beekeeping_ecology_swarm(genome, T)
	var/mob/living/simple_animal/bee/adminSpawnedSwarm/second = allocate(/mob/living/simple_animal/bee/adminSpawnedSwarm, T)
	for(var/datum/bee/B in second.bees)
		B.genome = genome
	first.pollinating = 1
	second.pollinating = 1
	var/first_before = first.bees.len
	var/second_before = second.bees.len
	first.Life()
	TEST_ASSERT_EQUAL(first.bees.len, first_before, "A swarm ate its own genome.")
	TEST_ASSERT_EQUAL(second.bees.len, second_before, "A swarm ate its own genome.")

/datum/unit_test/beekeeping_carnivore_new_line_swarms/start()
	var/datum/seed/attacker_genome = beekeeping_test_genome()
	attacker_genome.voracious = VORACIOUS_CARNIVOROUS
	var/datum/seed/prey_genome = beekeeping_test_genome()
	TEST_ASSERT_EQUAL(attacker_genome.name, "new line", "The test attacker genome is no longer an unspliced new line.")
	TEST_ASSERT_EQUAL(prey_genome.name, "new line", "The test prey genome is no longer an unspliced new line.")
	TEST_ASSERT(attacker_genome != prey_genome, "Two separate test genomes shared a datum.")
	var/turf/T = get_test_turf(4, 4)
	var/mob/living/simple_animal/bee/adminSpawnedSwarm/attacker = beekeeping_ecology_swarm(attacker_genome, T)
	var/mob/living/simple_animal/bee/adminSpawnedSwarm/prey = beekeeping_ecology_swarm(prey_genome, T)
	attacker.pollinating = 1
	prey.pollinating = 1
	var/prey_before = prey.bees.len
	attacker.Life()
	TEST_ASSERT_EQUAL(prey.bees.len, prey_before - BEE_CARNIVORE_BEES_EATEN, "Two distinct new-line genomes were not treated as foreign swarms.")

/datum/unit_test/beekeeping_carnivore_dead_target_cleared/start()
	var/datum/seed/genome = beekeeping_test_genome()
	genome.voracious = VORACIOUS_CARNIVOROUS
	var/turf/T = get_test_turf(4, 4)
	var/mob/living/simple_animal/cockroach/prey = allocate(/mob/living/simple_animal/cockroach, get_test_turf(1, 0))
	prey.stat = DEAD
	var/mob/living/simple_animal/bee/adminSpawnedSwarm/attacker = beekeeping_ecology_swarm(genome, T)
	attacker.pollinating = 1
	attacker.target = prey
	attacker.Life()
	TEST_ASSERT_NULL(attacker.target, "A dead target was kept when the prey scan found nothing.")

/datum/unit_test/beekeeping_carnivore_plain_packets/start()
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human)
	var/obj/machinery/apiary/first_hive = allocate(/obj/machinery/apiary, get_test_turf(0, 5))
	var/obj/item/queen_bee/hornet/first_packet = allocate(/obj/item/queen_bee/hornet)
	first_hive.attackby(first_packet, user)
	var/obj/machinery/apiary/second_hive = allocate(/obj/machinery/apiary, get_test_turf(2, 5))
	var/obj/item/queen_bee/hornet/second_packet = allocate(/obj/item/queen_bee/hornet)
	second_hive.attackby(second_packet, user)
	TEST_ASSERT(first_hive.genome != second_hive.genome, "Separate plain packets shared a genome datum.")
	TEST_ASSERT_EQUAL(first_hive.genome.name, second_hive.genome.name, "Separate plain packets did not keep the baseline line name.")
	var/turf/T = get_test_turf(4, 4)
	var/mob/living/simple_animal/bee/first = allocate(/mob/living/simple_animal/bee, T)
	first.addBee(new /datum/bee/hornet(first_hive))
	first.addBee(new /datum/bee/hornet(first_hive))
	first.wander = FALSE
	first.pollinating = 1
	var/mob/living/simple_animal/bee/second = allocate(/mob/living/simple_animal/bee, T)
	second.addBee(new /datum/bee/hornet(second_hive))
	second.addBee(new /datum/bee/hornet(second_hive))
	second.wander = FALSE
	second.pollinating = 1
	first.Life()
	second.Life()
	TEST_ASSERT_EQUAL(first.bees.len, 2, "A plain-packet hornet swarm ate another plain-packet hornet swarm.")
	TEST_ASSERT_EQUAL(second.bees.len, 2, "A plain-packet hornet swarm ate another plain-packet hornet swarm.")

/datum/unit_test/beekeeping_carnivore_hive_born_vs_spawnerless/start()
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human)
	var/obj/machinery/apiary/hive = allocate(/obj/machinery/apiary, get_test_turf(0, 5))
	var/obj/item/queen_bee/hornet/packet = allocate(/obj/item/queen_bee/hornet)
	hive.attackby(packet, user)
	var/turf/T = get_test_turf(4, 4)
	var/mob/living/simple_animal/bee/hive_born = allocate(/mob/living/simple_animal/bee, T)
	hive_born.addBee(new /datum/bee/hornet(hive))
	hive_born.addBee(new /datum/bee/hornet(hive))
	hive_born.wander = FALSE
	hive_born.pollinating = 1
	var/mob/living/simple_animal/bee/spawnerless = allocate(/mob/living/simple_animal/bee, T)
	spawnerless.addBee(new /datum/bee/hornet())
	spawnerless.addBee(new /datum/bee/hornet())
	spawnerless.wander = FALSE
	spawnerless.pollinating = 1
	TEST_ASSERT(hive_born.bees[1].genome != spawnerless.bees[1].genome, "Hive-born and spawnerless hornets shared a genome datum.")
	TEST_ASSERT_EQUAL(hive_born.bees[1].genome.name, spawnerless.bees[1].genome.name, "Hive-born and spawnerless hornets did not keep the baseline line name.")
	hive_born.Life()
	spawnerless.Life()
	TEST_ASSERT_EQUAL(hive_born.bees.len, 2, "A hive-born hornet swarm ate a spawnerless hornet swarm.")
	TEST_ASSERT_EQUAL(spawnerless.bees.len, 2, "A spawnerless hornet swarm ate a hive-born hornet swarm.")

/datum/unit_test/beekeeping_carnivore_spliced_line/start()
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human)
	var/obj/machinery/apiary/plain_hive = allocate(/obj/machinery/apiary, get_test_turf(0, 5))
	var/obj/item/queen_bee/hornet/plain_packet = allocate(/obj/item/queen_bee/hornet)
	plain_hive.attackby(plain_packet, user)
	var/datum/seed/spliced_genome = SSplant.seeds["hornet"].diverge(1)
	spliced_genome.add_newline_to_controller()
	var/spliced_line = spliced_genome.name
	SSplant.seeds -= spliced_line
	var/obj/machinery/apiary/spliced_hive = allocate(/obj/machinery/apiary, get_test_turf(2, 5))
	spliced_hive.species = bees_species[BEESPECIES_HORNET]
	spliced_hive.set_genome(spliced_genome)
	TEST_ASSERT(spliced_line != plain_hive.genome.name, "A spliced hornet line kept the plain line name.")
	var/turf/T = get_test_turf(4, 4)
	var/mob/living/simple_animal/bee/plain_swarm = allocate(/mob/living/simple_animal/bee, T)
	plain_swarm.addBee(new /datum/bee/hornet(plain_hive))
	plain_swarm.addBee(new /datum/bee/hornet(plain_hive))
	plain_swarm.wander = FALSE
	plain_swarm.pollinating = 1
	var/mob/living/simple_animal/bee/spliced_swarm = allocate(/mob/living/simple_animal/bee, T)
	spliced_swarm.addBee(new /datum/bee/hornet(spliced_hive))
	spliced_swarm.addBee(new /datum/bee/hornet(spliced_hive))
	spliced_swarm.wander = FALSE
	spliced_swarm.pollinating = 1
	plain_swarm.Life()
	spliced_swarm.Life()
	var/plain_left = plain_swarm.bees.len
	var/spliced_left = spliced_swarm.bees.len
	TEST_ASSERT_EQUAL(plain_left, 1, "A plain hornet swarm did not eat a spliced hornet swarm.")
	TEST_ASSERT_EQUAL(spliced_left, 1, "A spliced hornet swarm did not eat a plain hornet swarm.")

/datum/unit_test/beekeeping_hornet_meat_rule/start()
	TEST_ASSERT(!bees_species[BEESPECIES_NORMAL].feeds_larva_meat, "Normal bees are marked as feeding larva meat.")
	TEST_ASSERT(bees_species[BEESPECIES_HORNET].feeds_larva_meat, "Hornets are not marked as feeding larva meat.")
	var/obj/machinery/apiary/base_hive = allocate(/obj/machinery/apiary, get_test_turf(4, 2))
	TEST_ASSERT(!base_hive.wants_meat(), "The base apiary wants meat.")
	var/obj/machinery/apiary/beekeeping_meat_hive/meat_hive = allocate(/obj/machinery/apiary/beekeeping_meat_hive, get_test_turf(4, 3))
	TEST_ASSERT(meat_hive.wants_meat(), "The test meat hive does not want meat.")

	var/mob/living/carbon/human/stung_target = allocate(/mob/living/carbon/human, get_test_turf(1, 0))
	var/mob/living/simple_animal/bee/adminSpawned_hornet/hornet = allocate(/mob/living/simple_animal/bee/adminSpawned_hornet, get_test_turf(0, 0))
	hornet.home = base_hive
	hornet.target = stung_target
	hornet.AttackTarget()
	TEST_ASSERT(stung_target.reagents.get_reagent_amount(APITOXIN) > 0, "A hornet whose hive does not want meat did not sting.")

	var/mob/living/carbon/human/bitten_target = allocate(/mob/living/carbon/human, get_test_turf(3, 0))
	var/mob/living/simple_animal/bee/adminSpawned_hornet/biting_hornet = allocate(/mob/living/simple_animal/bee/adminSpawned_hornet, get_test_turf(2, 0))
	biting_hornet.home = meat_hive
	biting_hornet.target = bitten_target
	biting_hornet.AttackTarget()
	TEST_ASSERT_EQUAL(bitten_target.getBruteLoss(), BEE_BITE_DAMAGE, "A hornet whose hive wants meat did not bite for BEE_BITE_DAMAGE brute.")
	TEST_ASSERT_EQUAL(bitten_target.getToxLoss(), 0, "A hornet bite dealt toxic damage.")
	TEST_ASSERT_EQUAL(bitten_target.reagents.get_reagent_amount(APITOXIN), 0, "A hornet bite injected chemicals.")

/datum/unit_test/beekeeping_hematophage/start()
	var/obj/machinery/apiary/hive = allocate(/obj/machinery/apiary, get_test_turf(4, 0))
	hive.species = bees_species[BEESPECIES_NORMAL]
	var/datum/seed/genome = beekeeping_test_genome()
	genome.hematophage = TRUE
	genome.chems = list(TOMATOJUICE = list(1, 100))
	hive.set_genome(genome)
	var/mob/living/carbon/human/target = allocate(/mob/living/carbon/human, get_test_turf(1, 0))
	var/blood_before = target.vessel.get_reagent_amount(BLOOD)
	var/mob/living/simple_animal/bee/adminSpawned/bee = beekeeping_ecology_bee(genome, get_test_turf(0, 0))
	bee.home = hive
	var/datum/bee/B = bee.bees[1]
	B.home = hive
	bee.target = target
	bee.AttackTarget()
	TEST_ASSERT(abs(target.vessel.get_reagent_amount(BLOOD) - (blood_before - BEE_HEMATOPHAGE_BLOOD)) < 0.01, "A hematophage attack did not draw the expected blood.")
	TEST_ASSERT_NOTNULL(B.carried_blood, "A hematophage bee did not carry the blood it drew.")
	TEST_ASSERT(!B.spent, "A hematophage attack marked the bee spent.")
	TEST_ASSERT_EQUAL(target.getBruteLoss(), 0, "A hematophage attack dealt brute damage.")
	TEST_ASSERT_EQUAL(target.getToxLoss(), 0, "A hematophage attack dealt toxic damage.")
	TEST_ASSERT_EQUAL(target.reagents.get_reagent_amount(TOMATOJUICE), 0, "A hematophage attack injected chemicals.")
	var/reagents_before = hive.reagents.get_reagent_amount(BLOOD)
	hive.enterHive(B)
	TEST_ASSERT_EQUAL(round(hive.reagents.get_reagent_amount(BLOOD) - reagents_before, 0.01), BEE_HEMATOPHAGE_BLOOD, "Blood carried by a bee did not end up in the hive.")

/datum/unit_test/beekeeping_nutrition_drain/start()
	var/datum/seed/baseline = beekeeping_test_genome()
	TEST_ASSERT_EQUAL(round((baseline.nutrient_consumption + baseline.fluid_consumption) / 2, 0.01), round(INSECT_GENOME_NUTRITION_REFERENCE, 0.01), "The baseline insect nutrition does not match the reference.")
	var/datum/seed/low = beekeeping_test_genome()
	low.nutrient_consumption = 4
	low.fluid_consumption = 3
	var/datum/seed/high = beekeeping_test_genome()
	high.nutrient_consumption = 10
	high.fluid_consumption = 10
	var/datum/seed/minimum = beekeeping_test_genome()
	minimum.nutrient_consumption = 0
	minimum.fluid_consumption = 0
	var/datum/seed/maximum = beekeeping_test_genome()
	maximum.nutrient_consumption = 100
	maximum.fluid_consumption = 100
	var/list/genomes = list(baseline, low, high, minimum, maximum)
	var/list/multipliers = list(1, 3.5 / INSECT_GENOME_NUTRITION_REFERENCE, 10 / INSECT_GENOME_NUTRITION_REFERENCE, BEE_NUTRITION_MIN_FACTOR, BEE_NUTRITION_MAX_FACTOR)
	for(var/i = 1 to genomes.len)
		var/datum/seed/genome = genomes[i]
		genome.lifespan = 0
		var/obj/machinery/apiary/hive = allocate(/obj/machinery/apiary, get_test_turf((i - 1) * 2, 0))
		hive.species = bees_species[BEESPECIES_NORMAL]
		hive.set_genome(genome)
		hive.queen_bees_inside = 1
		hive.worker_bees_inside = 9
		hive.nutrilevel = 50
		hive.lastcycle = world.time - hive.cycledelay - 1
		hive.process()
		var/expected_drain = (9 / 20 + 1 / 5) * multipliers[i]
		TEST_ASSERT(abs((50 - hive.nutrilevel) - expected_drain) < 0.01, "Nutrition multiplier [i] did not scale the hive drain correctly.")

/datum/unit_test/beekeeping_brood_yield/start()
	var/datum/seed/genome = beekeeping_test_genome()
	genome.yield = 3
	genome.lifespan = 0
	var/obj/machinery/apiary/hive = allocate(/obj/machinery/apiary, get_test_turf(0, 0))
	hive.species = bees_species[BEESPECIES_NORMAL]
	hive.set_genome(genome)
	hive.queen_bees_inside = 1
	hive.worker_bees_inside = 0
	hive.nutrilevel = 100
	hive.lastcycle = world.time - hive.cycledelay - 1
	hive.process()
	TEST_ASSERT_EQUAL(hive.brood.len, 3, "A yield 3 hive did not lay three eggs in one cycle.")
	TEST_ASSERT_EQUAL(hive.worker_bees_inside, 0, "A hive turned eggs into workers immediately.")
	var/datum/bee_brood/first_egg = hive.brood[1]
	TEST_ASSERT_EQUAL(first_egg.time, BEE_BROOD_STAGES * genome.maturation, "A new egg has the wrong maturation time.")
	TEST_ASSERT(first_egg.fed, "A non-wasp egg did not start fed.")

/datum/unit_test/beekeeping_brood_hatch/start()
	var/datum/seed/genome = beekeeping_test_genome()
	genome.maturation = 3
	genome.lifespan = 0
	var/obj/machinery/apiary/hive = allocate(/obj/machinery/apiary, get_test_turf(2, 0))
	hive.species = bees_species[BEESPECIES_NORMAL]
	hive.set_genome(genome)
	hive.queen_bees_inside = 1
	hive.worker_bees_inside = 0
	hive.nutrilevel = 100
	hive.lastcycle = world.time - hive.cycledelay - 1
	hive.process()
	TEST_ASSERT_EQUAL(hive.brood.len, 1, "A baseline hive did not lay one egg in its first cycle.")
	hive.queen_bees_inside = 0
	for(var/i = 1 to BEE_BROOD_STAGES * genome.maturation - 1)
		hive.lastcycle = world.time - hive.cycledelay - 1
		hive.process()
	TEST_ASSERT_EQUAL(hive.brood.len, 1, "An egg hatched before its maturation cycles passed.")
	TEST_ASSERT_EQUAL(hive.worker_bees_inside, 0, "A worker appeared before its egg hatched.")
	hive.lastcycle = world.time - hive.cycledelay - 1
	hive.process()
	TEST_ASSERT_EQUAL(hive.brood.len, 0, "An egg did not leave the brood after its maturation cycles.")
	TEST_ASSERT_EQUAL(hive.worker_bees_inside, 1, "An egg did not hatch into a worker after its maturation cycles.")

/datum/unit_test/beekeeping_brood_empty/start()
	var/obj/machinery/apiary/hive = allocate(/obj/machinery/apiary, get_test_turf(4, 0))
	hive.species = bees_species[BEESPECIES_NORMAL]
	hive.brood = list(new /datum/bee_brood(BEE_BROOD_STAGES, TRUE), new /datum/bee_brood(BEE_BROOD_STAGES, TRUE))
	hive.empty_beehive()
	TEST_ASSERT_EQUAL(hive.brood.len, 0, "Emptying a hive did not lose its brood.")

/datum/unit_test/beekeeping_production_threshold/start()
	var/datum/seed/fast_genome = beekeeping_test_genome()
	fast_genome.production = 3
	fast_genome.lifespan = 0
	var/obj/machinery/apiary/fast_hive = allocate(/obj/machinery/apiary, get_test_turf(0, 0))
	fast_hive.species = bees_species[BEESPECIES_NORMAL]
	fast_hive.set_genome(fast_genome)
	fast_hive.queen_bees_inside = 1
	fast_hive.worker_bees_inside = 3
	fast_hive.nutrilevel = 100
	fast_hive.lastcycle = world.time - fast_hive.cycledelay - 1
	fast_hive.process()
	TEST_ASSERT_EQUAL(fast_hive.bees_outside_hive.len, 1, "A production 3 hive did not send a worker out with 3 workers inside.")
	TEST_ASSERT_EQUAL(fast_hive.worker_bees_inside, 2, "A sent-out worker was not removed from the hive.")

	var/datum/seed/baseline_genome = beekeeping_test_genome()
	baseline_genome.lifespan = 0
	var/obj/machinery/apiary/baseline_hive = allocate(/obj/machinery/apiary, get_test_turf(2, 0))
	baseline_hive.species = bees_species[BEESPECIES_NORMAL]
	baseline_hive.set_genome(baseline_genome)
	baseline_hive.queen_bees_inside = 1
	baseline_hive.worker_bees_inside = 3
	baseline_hive.nutrilevel = 100
	baseline_hive.lastcycle = world.time - baseline_hive.cycledelay - 1
	baseline_hive.process()
	TEST_ASSERT_EQUAL(baseline_hive.bees_outside_hive.len, 0, "A baseline hive sent a worker out below the baseline threshold.")

/datum/unit_test/beekeeping_spread_nest/start()
	var/datum/seed/genome = beekeeping_test_genome()
	genome.spread = PLANT_SPREAD_CREEPER
	genome.production = 100
	genome.lifespan = 0
	var/obj/machinery/apiary/hive = allocate(/obj/machinery/apiary, get_test_turf(4, 4))
	hive.species = bees_species[BEESPECIES_NORMAL]
	hive.set_genome(genome)
	var/mob/living/simple_animal/bee/new_swarm = null
	for(var/i = 1 to 300)
		hive.queen_bees_inside = 2
		hive.worker_bees_inside = 11
		hive.brood.Cut()
		hive.nutrilevel = 100
		hive.lastcycle = world.time - hive.cycledelay - 1
		hive.process()
		new_swarm = locate(/mob/living/simple_animal/bee, get_turf(hive))
		if(new_swarm)
			break
	TEST_ASSERT_NOTNULL(new_swarm, "A spread genome did not become a homeless queen swarm when no apiary was in range.")
	TEST_ASSERT_NULL(new_swarm.home, "A spread swarm was not homeless.")
	TEST_ASSERT_NOTNULL(locate(/datum/bee/queen_bee) in new_swarm.bees, "A spread swarm has no queen.")
	TEST_ASSERT_EQUAL(new_swarm.bees.len, BEE_EXILE_WORKERS + 1, "A spread swarm left with the wrong number of bees.")

/datum/unit_test/beekeeping_harvest_queens/start()
	var/obj/machinery/apiary/hive = allocate(/obj/machinery/apiary, get_test_turf(2, 4))
	hive.species = bees_species[BEESPECIES_NORMAL]
	var/datum/seed/plain = beekeeping_test_genome()
	plain.harvest_repeat = 0
	plain.lifespan = 0
	var/datum/seed/harvest_one = beekeeping_test_genome()
	harvest_one.harvest_repeat = 1
	harvest_one.lifespan = 0
	var/datum/seed/harvest_two = beekeeping_test_genome()
	harvest_two.harvest_repeat = 2
	harvest_two.lifespan = 0
	var/plain_queens = 0
	var/one_queens = 0
	var/two_queens = 0
	for(var/i = 1 to 300)
		hive.set_genome(plain)
		hive.reagents.clear_reagents()
		hive.queen_bees_inside = 0
		hive.worker_bees_inside = 2
		hive.brood.Cut()
		hive.nutrilevel = 100
		hive.lastcycle = world.time - hive.cycledelay - 1
		hive.process()
		if(hive.queen_bees_inside > 0)
			plain_queens++

		hive.set_genome(harvest_one)
		hive.reagents.clear_reagents()
		hive.queen_bees_inside = 0
		hive.worker_bees_inside = 2
		hive.brood.Cut()
		hive.nutrilevel = 100
		hive.lastcycle = world.time - hive.cycledelay - 1
		hive.process()
		if(hive.queen_bees_inside > 0)
			one_queens++

		hive.set_genome(harvest_two)
		hive.reagents.clear_reagents()
		hive.queen_bees_inside = 0
		hive.worker_bees_inside = 2
		hive.brood.Cut()
		hive.nutrilevel = 100
		hive.lastcycle = world.time - hive.cycledelay - 1
		hive.process()
		if(hive.queen_bees_inside > 0)
			two_queens++
	TEST_ASSERT_EQUAL(plain_queens, 0, "A hive without harvest genes made a queen without royal jelly.")
	TEST_ASSERT(one_queens > 0, "A harvest_repeat 1 hive did not gain any queen chance.")
	TEST_ASSERT(two_queens > 0, "A harvest_repeat 2 hive did not gain any queen chance.")
