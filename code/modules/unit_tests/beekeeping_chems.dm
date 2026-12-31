/datum/unit_test/proc/beekeeping_test_genome(var/potency = INSECT_GENOME_POTENCY)
	var/datum/seed/genome = SSplant.seeds["honeybee"].diverge()
	genome.potency = potency
	genome.chems = list()
	genome.thorny = FALSE
	genome.stinging = FALSE
	genome.ligneous = FALSE
	genome.juicy = PLANT_JUICY_NONE
	genome.biolum = FALSE
	genome.biolum_colour = null
	genome.noreact = FALSE
	return genome

/datum/unit_test/proc/beekeeping_bee_with_genome(var/datum/seed/genome, var/turf/T)
	var/mob/living/simple_animal/bee/adminSpawned/bee = allocate(/mob/living/simple_animal/bee/adminSpawned, T)
	bee.bees[1].genome = genome
	return bee

/datum/unit_test/proc/beekeeping_comb_overlay_color(var/obj/item/weapon/reagent_containers/food/snacks/honeycomb/comb)
	for(var/thing in comb.extra_food_overlay.overlays)
		if(thing:icon_state == "honeycomb-color")
			return thing:color
	for(var/thing in comb.overlays)
		if(thing:icon_state == "honeycomb-color")
			return thing:color
	return null

/obj/item/weapon/reagent_containers/food/snacks/grown/unit_test_small
	volume = 11 // Small enough to exercise the grown max_volume coefficient.

/datum/unit_test/beekeeping_baseline_chems/start()
	var/datum/seed/bee = SSplant.seeds["honeybee"]
	var/datum/seed/hornet = SSplant.seeds["hornet"]
	var/datum/seed/chill = SSplant.seeds["chill bug"]
	TEST_ASSERT(bee.chems && bee.chems[APITOXIN], "The honeybee genome has no apitoxin.")
	TEST_ASSERT(hornet.chems && hornet.chems[APITOXIN], "The hornet genome has no apitoxin.")
	TEST_ASSERT(!chill.chems || !chill.chems.len, "The chill bug genome has chemicals.")
	var/bee_amount = bee.get_grown_chem_amounts(INSECT_GENOME_POTENCY)[APITOXIN]
	var/hornet_amount = hornet.get_grown_chem_amounts(INSECT_GENOME_POTENCY)[APITOXIN]
	TEST_ASSERT_EQUAL(round(hornet_amount, 0.1), round(bee_amount * HORNET_APITOXIN_RATIO, 0.1), "Hornet apitoxin is not 20 times bee apitoxin.")
	TEST_ASSERT(abs(bee_amount * BEE_STING_CHEM_FRACTION - 0.05) < 0.001, "A potency 100 bee stinger does not inject 0.05u of apitoxin.")
	TEST_ASSERT(abs(hornet_amount * BEE_STING_CHEM_FRACTION - 1) < 0.001, "A potency 100 hornet stinger does not inject 1u of apitoxin.")

/datum/unit_test/beekeeping_sting_chems/start()
	var/datum/seed/low_genome = beekeeping_test_genome(50)
	low_genome.chems = list(TOMATOJUICE = list(1, 100))
	var/datum/seed/high_genome = beekeeping_test_genome(150)
	high_genome.chems = list(TOMATOJUICE = list(1, 100))
	var/mob/living/carbon/human/low_target = allocate(/mob/living/carbon/human, get_test_turf(1, 0))
	var/mob/living/carbon/human/high_target = allocate(/mob/living/carbon/human, get_test_turf(4, 0))
	var/mob/living/simple_animal/bee/adminSpawned/low_bee = beekeeping_bee_with_genome(low_genome, get_test_turf(0, 0))
	var/mob/living/simple_animal/bee/adminSpawned/high_bee = beekeeping_bee_with_genome(high_genome, get_test_turf(3, 0))
	low_bee.target = low_target
	low_bee.AttackTarget()
	high_bee.target = high_target
	high_bee.AttackTarget()
	var/low_expected = low_genome.get_grown_chem_amounts(50)[TOMATOJUICE] * BEE_STING_CHEM_FRACTION
	var/high_expected = high_genome.get_grown_chem_amounts(150)[TOMATOJUICE] * BEE_STING_CHEM_FRACTION
	TEST_ASSERT_EQUAL(round(low_target.reagents.get_reagent_amount(TOMATOJUICE), 0.01), round(low_expected, 0.01), "Potency 50 injected the wrong amount of chemicals.")
	TEST_ASSERT_EQUAL(round(high_target.reagents.get_reagent_amount(TOMATOJUICE), 0.01), round(high_expected, 0.01), "Potency 150 injected the wrong amount of chemicals.")
	TEST_ASSERT(high_expected > low_expected, "Sting chemical volume did not scale with potency.")

/datum/unit_test/beekeeping_sting_potency_rounding/start()
	var/datum/seed/genome = beekeeping_test_genome(49.6)
	genome.chems = list(TOMATOJUICE = list(1, 100))
	var/mob/living/carbon/human/target = allocate(/mob/living/carbon/human, get_test_turf(1, 0))
	var/mob/living/simple_animal/bee/adminSpawned/bee = beekeeping_bee_with_genome(genome, get_test_turf(0, 0))
	bee.target = target
	bee.AttackTarget(TRUE)
	var/expected = genome.get_grown_chem_amounts(round(genome.potency))[TOMATOJUICE] * BEE_STING_CHEM_FRACTION
	TEST_ASSERT_EQUAL(round(target.reagents.get_reagent_amount(TOMATOJUICE), 0.01), round(expected, 0.01), "A bee sting did not round the genome potency like a grown fruit.")

/datum/unit_test/beekeeping_sting_block_pierce/start()
	var/mob/living/carbon/human/target = allocate(/mob/living/carbon/human, get_test_turf(1, 0))
	var/obj/item/clothing/suit/bio_suit/beekeeping/suit = allocate(/obj/item/clothing/suit/bio_suit/beekeeping)
	target.equip_to_slot(suit, slot_wear_suit)
	var/obj/item/clothing/head/bio_hood/beekeeping/hood = allocate(/obj/item/clothing/head/bio_hood/beekeeping)
	target.equip_to_slot(hood, slot_head)
	var/datum/seed/genome = beekeeping_test_genome()
	genome.chems = list(TOMATOJUICE = list(1, 100))
	var/mob/living/simple_animal/bee/adminSpawned/bee = beekeeping_bee_with_genome(genome, get_test_turf(0, 0))
	bee.target = target
	bee.AttackTarget()
	TEST_ASSERT_EQUAL(target.reagents.get_reagent_amount(TOMATOJUICE), 0, "A blocked sting injected its chemicals.")
	TEST_ASSERT_EQUAL(target.getBruteLoss() + target.getToxLoss(), 0, "A blocked sting hurt the target.")
	target.reagents.clear_reagents()
	bee.AttackTarget(TRUE)
	TEST_ASSERT(target.reagents.get_reagent_amount(TOMATOJUICE) > 0, "A piercing sting did not inject its chemicals.")

/datum/unit_test/beekeeping_pollen_memory/start()
	var/datum/seed/bee_genome = beekeeping_test_genome()
	bee_genome.chems = list(TOMATOJUICE = list(1, 100))
	var/datum/seed/pollen_genome = beekeeping_test_genome()
	pollen_genome.chems = list(CARROTJUICE = list(1, 100))
	var/mob/living/carbon/human/target = allocate(/mob/living/carbon/human, get_test_turf(1, 0))
	var/mob/living/simple_animal/bee/adminSpawned/bee = beekeeping_bee_with_genome(bee_genome, get_test_turf(0, 0))
	var/datum/bee/B = bee.bees[1]
	bee.target = target
	B.last_pollen = pollen_genome
	B.last_pollen_time = world.time
	var/injected = FALSE
	for(var/i = 1 to 20)
		B.spent = 0
		bee.AttackTarget(TRUE)
		if(target.reagents.get_reagent_amount(CARROTJUICE) > 0)
			injected = TRUE
			break
	TEST_ASSERT(injected, "Recent pollen was not injected within the memory window.")
	target.reagents.clear_reagents()
	B.last_pollen_time = world.time - BEE_POLLEN_MEMORY - 1
	for(var/i = 1 to 20)
		B.spent = 0
		bee.AttackTarget(TRUE)
	TEST_ASSERT_EQUAL(target.reagents.get_reagent_amount(CARROTJUICE), 0, "Old pollen was injected after the memory window.")

/datum/unit_test/beekeeping_apitoxin/start()
	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human, get_test_turf(0, 0))
	H.reagents.add_reagent(APITOXIN, 5)
	var/datum/reagent/apitoxin/R = null
	for(var/datum/reagent/RE in H.reagents.reagent_list)
		if(RE.id == APITOXIN)
			R = RE
	TEST_ASSERT_NOTNULL(R, "Apitoxin was not added to the human.")
	var/hall_before = H.getHalLoss()
	var/oxy_before = H.getOxyLoss()
	R.on_mob_life(H)
	TEST_ASSERT(H.getHalLoss() > hall_before, "Apitoxin did not cause pain.")
	TEST_ASSERT(H.getOxyLoss() > oxy_before, "Apitoxin did not cause breathlessness.")
	H.reagents.add_reagent(ALBUTEROL, 5)
	hall_before = H.getHalLoss()
	oxy_before = H.getOxyLoss()
	R.on_mob_life(H)
	TEST_ASSERT_EQUAL(H.getHalLoss(), hall_before, "Albuterol did not relieve apitoxin pain.")
	TEST_ASSERT_EQUAL(H.getOxyLoss(), oxy_before, "Albuterol did not relieve apitoxin breathlessness.")
	H.reagents.remove_reagent(ALBUTEROL, 5)
	var/apitoxin_before = H.reagents.get_reagent_amount(APITOXIN)
	H.reagents.metabolize(H)
	TEST_ASSERT(H.reagents.get_reagent_amount(APITOXIN) < apitoxin_before, "Apitoxin did not metabolize.")
	H.reagents.add_reagent(ANTI_TOXIN, 5)
	var/datum/reagent/anti_toxin/AT = null
	for(var/datum/reagent/RE in H.reagents.reagent_list)
		if(RE.id == ANTI_TOXIN)
			AT = RE
	TEST_ASSERT_NOTNULL(AT, "Dylovene was not added to the human.")
	apitoxin_before = H.reagents.get_reagent_amount(APITOXIN)
	AT.on_mob_life(H)
	TEST_ASSERT(H.reagents.get_reagent_amount(APITOXIN) < apitoxin_before, "Dylovene did not purge apitoxin.")

/datum/unit_test/beekeeping_apitoxin_metabolism/start()
	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human, get_test_turf(0, 0))
	H.reagents.add_reagent(APITOXIN, 20)
	var/datum/reagent/apitoxin/R = null
	for(var/datum/reagent/RE in H.reagents.reagent_list)
		if(RE.id == APITOXIN)
			R = RE
	TEST_ASSERT_NOTNULL(R, "Apitoxin was not added to the human.")
	var/ticks = 0
	while(H.reagents.get_reagent_amount(APITOXIN) > 0 && ticks < 1000)
		H.reagents.metabolize(H)
		ticks++
	TEST_ASSERT_EQUAL(ticks, ceil(20 / APITOXIN_METABOLISM), "A 20u apitoxin dose did not clear in the expected number of life ticks.")

/datum/unit_test/beekeeping_honey_chems/start()
	var/datum/seed/genome = beekeeping_test_genome()
	genome.chems = list(TOMATOJUICE = list(1, 100))
	var/obj/machinery/apiary/hive = allocate(/obj/machinery/apiary, get_test_turf(0, 0))
	hive.species = bees_species[BEESPECIES_NORMAL]
	hive.genome = genome
	var/datum/bee/B = new(hive)
	hive.enterHive(B)
	TEST_ASSERT_EQUAL(hive.reagents.get_reagent_amount(TOMATOJUICE), 0, "A bee without pollen added genome chemicals to the hive.")
	var/datum/bee/B_pollen = new(hive)
	B_pollen.pollens = list(beekeeping_test_genome())
	hive.enterHive(B_pollen)
	var/expected = genome.get_grown_chem_amounts(round(genome.potency))[TOMATOJUICE] * BEE_HONEY_CHEM_FRACTION
	TEST_ASSERT_EQUAL(round(hive.reagents.get_reagent_amount(TOMATOJUICE), 0.01), round(expected, 0.01), "enterHive did not add the genome's chemicals for a pollen-carrying bee.")

/datum/unit_test/beekeeping_apitoxin_comb_share/start()
	var/obj/machinery/apiary/hive = allocate(/obj/machinery/apiary, get_test_turf(0, 0))
	hive.species = bees_species[BEESPECIES_NORMAL]
	hive.set_genome(new /datum/seed/insect/bee)
	var/datum/seed/pollen_seed = new /datum/seed/tomato
	var/datum/bee/B = new(hive)
	B.pollens = list(pollen_seed)
	hive.enterHive(B)
	TEST_ASSERT(hive.reagents.get_reagent_amount(APITOXIN) > 0, "A typical hive entry did not add apitoxin.")
	TEST_ASSERT(hive.harvest_honeycombs(), "A typical hive could not harvest a comb.")
	var/obj/item/weapon/reagent_containers/food/snacks/honeycomb/comb = locate(/obj/item/weapon/reagent_containers/food/snacks/honeycomb) in get_test_turf(0, 0)
	TEST_ASSERT_NOTNULL(comb, "A typical hive did not produce a comb.")
	var/apitoxin = comb.reagents.get_reagent_amount(APITOXIN)
	TEST_ASSERT(apitoxin > 0, "A typical comb contains no apitoxin.")
	TEST_ASSERT(apitoxin < comb.reagents.total_volume * 0.1, "Apitoxin is not a small minority of a typical comb.")

/datum/unit_test/beekeeping_noreact_queen_insert/start()
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human)
	var/obj/machinery/apiary/hive = allocate(/obj/machinery/apiary)
	var/obj/item/queen_bee/packet = allocate(/obj/item/queen_bee)
	var/datum/seed/genome = new /datum/seed/insect/bee
	genome.noreact = TRUE
	packet.seed = genome
	hive.attackby(packet, user)
	TEST_ASSERT_EQUAL(hive.genome, genome, "Inserting a queen packet did not set the empty hive's genome.")
	TEST_ASSERT(hive.flags & NOREACT, "Inserting a noreact queen into an empty hive did not set the NOREACT flag.")

/datum/unit_test/beekeeping_hive_reaction/start()
	var/datum/seed/genome = beekeeping_test_genome()
	genome.chems = list(ANTI_TOXIN = list(1, 100), INAPROVALINE = list(1, 100))
	var/obj/machinery/apiary/hive = allocate(/obj/machinery/apiary, get_test_turf(0, 0))
	hive.species = bees_species[BEESPECIES_NORMAL]
	hive.genome = genome
	var/datum/bee/B = new(hive)
	B.pollens = list(beekeeping_test_genome())
	hive.enterHive(B)
	TEST_ASSERT(hive.reagents.get_reagent_amount(TRICORDRAZINE) > 0, "The hive did not react dylovene and inaprovaline.")

	var/datum/seed/noreact_genome = beekeeping_test_genome()
	noreact_genome.chems = list(ANTI_TOXIN = list(1, 100), INAPROVALINE = list(1, 100))
	noreact_genome.noreact = TRUE
	var/obj/machinery/apiary/noreact_hive = allocate(/obj/machinery/apiary, get_test_turf(4, 0))
	noreact_hive.species = bees_species[BEESPECIES_NORMAL]
	noreact_hive.genome = noreact_genome
	var/datum/bee/B_noreact = new(noreact_hive)
	B_noreact.pollens = list(beekeeping_test_genome())
	noreact_hive.enterHive(B_noreact)
	TEST_ASSERT_EQUAL(noreact_hive.reagents.get_reagent_amount(TRICORDRAZINE), 0, "A noreact hive reacted its reagents.")
	TEST_ASSERT(noreact_hive.flags & NOREACT, "A noreact hive did not get the NOREACT flag.")
	TEST_ASSERT(noreact_hive.harvest_honeycombs(), "A noreact hive could not harvest a comb.")
	var/obj/item/weapon/reagent_containers/food/snacks/honeycomb/comb = locate(/obj/item/weapon/reagent_containers/food/snacks/honeycomb) in get_test_turf(4, 0)
	TEST_ASSERT_NOTNULL(comb, "A noreact hive did not produce a comb.")
	TEST_ASSERT(comb.flags & NOREACT, "A noreact comb did not get the NOREACT flag.")

/datum/unit_test/beekeeping_hornet_comb/start()
	var/datum/seed/genome = SSplant.seeds["hornet"].diverge()
	var/datum/seed/pollen_genome = beekeeping_test_genome()
	pollen_genome.chems = list(TOMATOJUICE = list(1, 100))
	var/obj/machinery/apiary/hive = allocate(/obj/machinery/apiary, get_test_turf(0, 0))
	hive.species = bees_species[BEESPECIES_HORNET]
	hive.genome = genome
	var/datum/bee/hornet/B = new(hive)
	B.pollens = list(pollen_genome)
	hive.enterHive(B)
	TEST_ASSERT(hive.reagents.get_reagent_amount(APITOXIN) > 0, "A hornet did not add apitoxin to the hive.")
	TEST_ASSERT_EQUAL(hive.reagents.get_reagent_amount(HONEY), 0, "A hornet added honey to the hive.")
	TEST_ASSERT_EQUAL(hive.reagents.get_reagent_amount(TOMATOJUICE), 0, "A hornet added pollen chemicals to the hive.")
	TEST_ASSERT(hive.harvest_honeycombs(), "A hornet hive could not harvest a comb.")
	var/obj/item/weapon/reagent_containers/food/snacks/honeycomb/comb = locate(/obj/item/weapon/reagent_containers/food/snacks/honeycomb) in get_test_turf(0, 0)
	TEST_ASSERT_NOTNULL(comb, "A hornet hive did not produce a comb.")
	TEST_ASSERT(comb.reagents.get_reagent_amount(APITOXIN) > 0, "A hornet comb contains no apitoxin.")
	TEST_ASSERT_EQUAL(comb.reagents.get_reagent_amount(HONEY), 0, "A hornet comb contains honey.")
	TEST_ASSERT_EQUAL(comb.reagents.get_reagent_amount(TOMATOJUICE), 0, "A hornet comb contains pollen chemicals.")
	TEST_ASSERT_EQUAL(comb.reagents.get_reagent_amount(SUGAR), 0, "A hornet comb contains sugar.")
	TEST_ASSERT_EQUAL(round(comb.reagents.get_reagent_amount(NUTRIMENT), 0.01), 0.5, "A hornet comb lost its base nutriment.")

/datum/unit_test/beekeeping_thorny_crossing/start()
	var/datum/seed/genome = beekeeping_test_genome()
	genome.thorny = TRUE
	var/mob/living/simple_animal/bee/adminSpawnedSwarm/swarm = allocate(/mob/living/simple_animal/bee/adminSpawnedSwarm, get_test_turf(0, 0))
	for(var/datum/bee/B in swarm.bees)
		B.genome = genome
	var/mob/living/carbon/human/barefoot = allocate(/mob/living/carbon/human, get_test_turf(2, 0))
	swarm.intent = BEE_ROAMING
	swarm.Crossed(barefoot)
	TEST_ASSERT(barefoot.getBruteLoss() > 0, "A thorny swarm did not hurt a barefoot human.")
	TEST_ASSERT(swarm.intent != BEE_OUT_FOR_ENEMIES, "Crossing a thorny swarm angered it.")
	var/brute_before_second_crossing = barefoot.getBruteLoss()
	var/next_thorny_message = swarm.next_thorny_message
	swarm.Crossed(barefoot)
	TEST_ASSERT(barefoot.getBruteLoss() > brute_before_second_crossing, "The thorny message cooldown stopped the damage.")
	TEST_ASSERT_EQUAL(swarm.next_thorny_message, next_thorny_message, "A second crossing refreshed the thorny message cooldown.")
	var/mob/living/carbon/human/shod = allocate(/mob/living/carbon/human, get_test_turf(3, 0))
	var/obj/item/clothing/shoes/black/shoes = allocate(/obj/item/clothing/shoes/black)
	shod.equip_to_slot(shoes, slot_shoes)
	swarm.Crossed(shod)
	TEST_ASSERT_EQUAL(shod.getBruteLoss(), 0, "Shoes did not protect against a thorny swarm.")

/datum/unit_test/beekeeping_juicy_sting/start()
	var/datum/seed/normal_genome = beekeeping_test_genome()
	normal_genome.chems = list(TOMATOJUICE = list(1, 100))
	var/datum/seed/juicy_genome = beekeeping_test_genome()
	juicy_genome.chems = list(TOMATOJUICE = list(1, 100))
	juicy_genome.juicy = PLANT_JUICY_SPLATTER
	var/mob/living/carbon/human/normal_target = allocate(/mob/living/carbon/human, get_test_turf(1, 0))
	var/mob/living/carbon/human/juicy_target = allocate(/mob/living/carbon/human, get_test_turf(4, 0))
	var/mob/living/simple_animal/bee/adminSpawned/normal_bee = beekeeping_bee_with_genome(normal_genome, get_test_turf(0, 0))
	var/mob/living/simple_animal/bee/adminSpawned/juicy_bee = beekeeping_bee_with_genome(juicy_genome, get_test_turf(3, 0))
	normal_bee.target = normal_target
	normal_bee.AttackTarget(TRUE)
	juicy_bee.target = juicy_target
	juicy_bee.AttackTarget(TRUE)
	var/expected = normal_genome.get_grown_chem_amounts(normal_genome.potency)[TOMATOJUICE] * BEE_STING_CHEM_FRACTION
	TEST_ASSERT_EQUAL(round(normal_target.reagents.get_reagent_amount(TOMATOJUICE), 0.01), round(expected, 0.01), "A normal sting injected the wrong amount.")
	TEST_ASSERT_EQUAL(round(juicy_target.reagents.get_reagent_amount(TOMATOJUICE), 0.01), round(expected * BEE_JUICY_CHEM_MULT, 0.01), "A juicy sting did not inject double chemicals.")
	TEST_ASSERT(QDELETED(juicy_bee), "A juicy bee did not burst and die immediately.")
	TEST_ASSERT_NOTNULL(locate(juicy_genome.splat_type) in get_test_turf(4, 0), "A juicy bee left no splat.")
	TEST_ASSERT_NOTNULL(locate(/obj/effect/decal/cleanable/bee) in get_test_turf(3, 0), "A juicy bee left no corpse decal.")

/datum/unit_test/beekeeping_juicy_combined/start()
	var/datum/seed/juicy_genome = beekeeping_test_genome()
	juicy_genome.chems = list(TOMATOJUICE = list(1, 100))
	juicy_genome.juicy = PLANT_JUICY_SPLATTER
	for(var/list/coords in list(list(0, 0), list(3, 0), list(0, 3)))
		var/turf/swarm_turf = get_test_turf(coords[1], coords[2])
		var/turf/target_turf = get_test_turf(coords[1] + 1, coords[2])
		var/mob/living/carbon/human/target = allocate(/mob/living/carbon/human, target_turf)
		var/mob/living/simple_animal/bee/adminSpawnedSwarm/swarm = allocate(/mob/living/simple_animal/bee/adminSpawnedSwarm, swarm_turf)
		for(var/datum/bee/B in swarm.bees)
			B.genome = juicy_genome
		swarm.target = target
		swarm.AttackTarget(TRUE)
		TEST_ASSERT_EQUAL(count_by_type(target_turf.contents, juicy_genome.splat_type), 1, "Multiple juicy stingers in one attack left more than one splat decal.")
		TEST_ASSERT_NOTNULL(locate(/obj/effect/decal/cleanable/bee) in swarm_turf, "A juicy swarm attack left no corpse decals.")

/datum/unit_test/beekeeping_slippery_net/start()
	var/datum/seed/slippery_genome = beekeeping_test_genome()
	slippery_genome.chems = list(TOMATOJUICE = list(1, 100))
	slippery_genome.juicy = PLANT_JUICY_SLIPPERY
	var/mob/living/carbon/human/target = allocate(/mob/living/carbon/human, get_test_turf(1, 0))
	var/mob/living/simple_animal/bee/adminSpawned/bee = beekeeping_bee_with_genome(slippery_genome, get_test_turf(0, 0))
	bee.target = target
	bee.AttackTarget(TRUE)
	var/expected = slippery_genome.get_grown_chem_amounts(slippery_genome.potency)[TOMATOJUICE] * BEE_STING_CHEM_FRACTION * BEE_SLIPPERY_CHEM_MULT
	TEST_ASSERT_EQUAL(round(target.reagents.get_reagent_amount(TOMATOJUICE), 0.01), round(expected, 0.01), "A slippery sting did not inject quadruple chemicals.")
	TEST_ASSERT(QDELETED(bee), "A slippery bee did not burst on stinging.")

	var/datum/seed/normal_genome = beekeeping_test_genome()
	var/mob/living/simple_animal/bee/adminSpawned/swarm = allocate(/mob/living/simple_animal/bee/adminSpawned, get_test_turf(3, 0))
	var/datum/bee/slippery_bee = swarm.bees[1]
	slippery_bee.genome = slippery_genome
	var/datum/bee/normal_bee = new /datum/bee()
	normal_bee.genome = normal_genome
	swarm.addBee(normal_bee)
	swarm.get_wet()
	swarm.calmed = 3
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human, get_test_turf(4, 0))
	var/obj/item/weapon/bee_net/net = allocate(/obj/item/weapon/bee_net)
	net.afterattack(swarm, user, TRUE)
	TEST_ASSERT_EQUAL(net.caught_bees.len, 1, "A net did not catch exactly the non-slippery bee.")
	TEST_ASSERT_EQUAL(net.caught_bees[1], normal_bee, "A net caught the slippery bee.")
	TEST_ASSERT(!QDELETED(swarm), "A slippery bee's swarm was deleted by a net.")
	TEST_ASSERT_EQUAL(swarm.bees.len, 1, "A slippery bee did not stay on the turf.")
	TEST_ASSERT_EQUAL(swarm.bees[1], slippery_bee, "The slippery bee did not stay in the swarm.")
	TEST_ASSERT_EQUAL(swarm.calmed, 3, "A net swing made a calm slippery swarm lose its calm.")
	TEST_ASSERT(swarm.intent != BEE_OUT_FOR_ENEMIES, "A net swing angered a calm slippery swarm.")

/datum/unit_test/beekeeping_ligneous_pierce/start()
	var/list/traits = list("ligneous", "thorny")
	for(var/i = 1 to traits.len)
		var/datum/seed/genome = beekeeping_test_genome()
		genome.chems = list(TOMATOJUICE = list(1, 100))
		if(traits[i] == "ligneous")
			genome.ligneous = TRUE
		else
			genome.thorny = TRUE
		var/mob/living/carbon/human/target = allocate(/mob/living/carbon/human, get_test_turf((i - 1) * 3, 0))
		var/obj/item/clothing/suit/bio_suit/beekeeping/suit = allocate(/obj/item/clothing/suit/bio_suit/beekeeping)
		target.equip_to_slot(suit, slot_wear_suit)
		var/obj/item/clothing/head/bio_hood/beekeeping/hood = allocate(/obj/item/clothing/head/bio_hood/beekeeping)
		target.equip_to_slot(hood, slot_head)
		var/mob/living/simple_animal/bee/adminSpawned/bee = beekeeping_bee_with_genome(genome, get_test_turf((i - 1) * 3 + 1, 0))
		bee.target = target
		bee.AttackTarget()
		TEST_ASSERT(target.reagents.get_reagent_amount(TOMATOJUICE) > 0, "A [traits[i]] genome did not pierce a beekeeping suit.")

/datum/unit_test/beekeeping_biolum_swarm/start()
	var/datum/seed/genome = beekeeping_test_genome()
	genome.biolum = TRUE
	genome.biolum_colour = "#00FF00"
	var/mob/living/simple_animal/bee/adminSpawned/bee = beekeeping_bee_with_genome(genome, get_test_turf(0, 0))
	bee.update_icon()
	TEST_ASSERT_EQUAL(bee.light_range, genome.get_biolum(), "A bioluminescent swarm has the wrong light range.")
	TEST_ASSERT_EQUAL(bee.light_color, genome.biolum_colour, "A bioluminescent swarm has the wrong light colour.")

/datum/unit_test/beekeeping_biolum_comb/start()
	var/datum/seed/plain_genome = beekeeping_test_genome()
	plain_genome.biolum = TRUE
	plain_genome.biolum_colour = "#00FF00"
	plain_genome.chems = list()
	var/obj/machinery/apiary/hive = allocate(/obj/machinery/apiary, get_test_turf(0, 0))
	hive.species = bees_species[BEESPECIES_NORMAL]
	hive.genome = plain_genome
	hive.reagents.add_reagent(HONEY, 10)
	TEST_ASSERT_EQUAL(hive.get_comb_colour(), plain_genome.biolum_colour, "A bioluminescent hive without chems did not colour its comb with its biolum colour.")
	TEST_ASSERT(hive.harvest_honeycombs(), "A bioluminescent hive could not harvest a comb.")
	var/obj/item/weapon/reagent_containers/food/snacks/honeycomb/plain_comb = locate(/obj/item/weapon/reagent_containers/food/snacks/honeycomb) in get_test_turf(0, 0)
	TEST_ASSERT_NOTNULL(plain_comb, "A bioluminescent hive did not produce a comb.")
	TEST_ASSERT_EQUAL(lowertext(beekeeping_comb_overlay_color(plain_comb)), lowertext(plain_genome.biolum_colour), "A cheml-free bioluminescent comb has the wrong colour.")

	var/datum/seed/chem_genome = beekeeping_test_genome()
	chem_genome.biolum = TRUE
	chem_genome.biolum_colour = "#00FF00"
	chem_genome.chems = list(TOMATOJUICE = list(1, 100))
	var/obj/machinery/apiary/chem_hive = allocate(/obj/machinery/apiary, get_test_turf(4, 0))
	chem_hive.species = bees_species[BEESPECIES_NORMAL]
	chem_hive.genome = chem_genome
	chem_hive.reagents.add_reagent(HONEY, 10)
	chem_hive.reagents.add_reagent(TOMATOJUICE, 10)
	var/expected = BlendRGB(chem_genome.biolum_colour, mix_color_from_reagents(chem_hive.reagents.reagent_list), BEE_COMB_COLOR_BLEND)
	TEST_ASSERT_EQUAL(chem_hive.get_comb_colour(), expected, "A bioluminescent hive with chems did not average its comb colour.")
	TEST_ASSERT(chem_hive.harvest_honeycombs(), "A bioluminescent hive with chems could not harvest a comb.")
	var/obj/item/weapon/reagent_containers/food/snacks/honeycomb/chem_comb = locate(/obj/item/weapon/reagent_containers/food/snacks/honeycomb) in get_test_turf(4, 0)
	TEST_ASSERT_NOTNULL(chem_comb, "A bioluminescent hive with chems did not produce a comb.")
	var/chem_comb_colour = beekeeping_comb_overlay_color(chem_comb)
	TEST_ASSERT_NOTNULL(chem_comb_colour, "A bioluminescent comb with chems has no colour.")
	TEST_ASSERT_EQUAL(GetRedPart(chem_comb_colour), GetRedPart(expected), "A bioluminescent comb with chems has the wrong red channel.")
	TEST_ASSERT_EQUAL(GetGreenPart(chem_comb_colour), GetGreenPart(expected), "A bioluminescent comb with chems has the wrong green channel.")
	TEST_ASSERT_EQUAL(GetBluePart(chem_comb_colour), GetBluePart(expected), "A bioluminescent comb with chems has the wrong blue channel.")

/datum/unit_test/beekeeping_grown_chem_formula
	var/datum/seed/registered_seed

/datum/unit_test/beekeeping_grown_chem_formula/start()
	var/datum/seed/seed = new /datum/seed/tomato()
	registered_seed = seed
	seed.name = "beekeeping_grown_formula"
	seed.chems = list(TOMATOJUICE = list(3), CARROTJUICE = list(2, 10))
	seed.potency = 0
	SSplant.seeds[seed.name] = seed
	var/obj/item/weapon/reagent_containers/food/snacks/grown/zero_fruit = allocate(/obj/item/weapon/reagent_containers/food/snacks/grown, get_test_turf(0, 0), seed.name)
	TEST_ASSERT_EQUAL(round(zero_fruit.reagents.get_reagent_amount(TOMATOJUICE), 0.1), 3, "A one-length chem entry at potency 0 has the wrong amount.")
	TEST_ASSERT_EQUAL(round(zero_fruit.reagents.get_reagent_amount(CARROTJUICE), 0.1), 2, "A potency 0 grown fruit has the wrong scaled amount.")
	seed.potency = -5
	var/obj/item/weapon/reagent_containers/food/snacks/grown/negative_fruit = allocate(/obj/item/weapon/reagent_containers/food/snacks/grown, get_test_turf(1, 0), seed.name)
	TEST_ASSERT_EQUAL(round(negative_fruit.reagents.get_reagent_amount(TOMATOJUICE), 0.1), 3, "A one-length chem entry at negative potency has the wrong amount.")
	TEST_ASSERT_EQUAL(round(negative_fruit.reagents.get_reagent_amount(CARROTJUICE), 0.1), 2, "A negative potency grown fruit has the wrong scaled amount.")
	seed.chems = list(TOMATOJUICE = list(1, 100), CARROTJUICE = list(2, 100))
	seed.potency = 70
	var/obj/item/weapon/reagent_containers/food/snacks/grown/scaled_fruit = allocate(/obj/item/weapon/reagent_containers/food/snacks/grown, get_test_turf(2, 0), seed.name)
	TEST_ASSERT_EQUAL(round(scaled_fruit.reagents.get_reagent_amount(TOMATOJUICE), 0.1), 1, "A potency 70 grown fruit has the wrong tomatojuice amount.")
	TEST_ASSERT_EQUAL(round(scaled_fruit.reagents.get_reagent_amount(CARROTJUICE), 0.1), 2, "A potency 70 grown fruit has the wrong carrotjuice amount.")
	seed.chems = list(TOMATOJUICE = list(15, 100), CARROTJUICE = list(5, 100))
	seed.potency = 100
	var/obj/item/weapon/reagent_containers/food/snacks/grown/unit_test_small/capped_fruit = allocate(/obj/item/weapon/reagent_containers/food/snacks/grown/unit_test_small, get_test_turf(3, 0), seed.name)
	TEST_ASSERT_EQUAL(round(capped_fruit.reagents.get_reagent_amount(TOMATOJUICE), 0.1), 8, "The maximum_volume coefficient gave the wrong tomatojuice amount.")
	TEST_ASSERT_EQUAL(round(capped_fruit.reagents.get_reagent_amount(CARROTJUICE), 0.1), 3, "The maximum_volume coefficient gave the wrong carrotjuice amount.")

/datum/unit_test/beekeeping_grown_chem_formula/Destroy()
	if(registered_seed && SSplant)
		SSplant.seeds -= registered_seed.name
		registered_seed = null
	return ..()
