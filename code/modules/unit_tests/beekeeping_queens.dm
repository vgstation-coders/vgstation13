/datum/unit_test/beekeeping_queens
	abstract_type = /datum/unit_test/beekeeping_queens

/datum/log/beekeeping_net_user
	var/a_intent = I_GRAB

/datum/unit_test/beekeeping_queens/hornet_larva_unfed/start()
	var/obj/machinery/apiary/hive = allocate(/obj/machinery/apiary, get_test_turf(0, 0))
	hive.species = bees_species[BEESPECIES_HORNET]
	var/datum/seed/genome = beekeeping_test_genome()
	genome.lifespan = 0
	hive.set_genome(genome)
	var/datum/bee_brood/larva = new /datum/bee_brood(BEE_BROOD_STAGES * genome.maturation, FALSE)
	hive.brood.Add(larva)
	hive.nutrilevel = 50
	hive.worker_bees_inside = 1
	var/time_before = larva.time
	for(var/i = 1 to WASP_LARVA_STARVE_CYCLES + 1)
		hive.lastcycle = world.time - hive.cycledelay - 1
		hive.process()
	TEST_ASSERT_EQUAL(hive.brood.len, 1, "An unfed larva died while adult workers were present.")
	TEST_ASSERT_EQUAL(larva.time, time_before, "An unfed larva advanced its hatch countdown while adult workers were present.")
	TEST_ASSERT_EQUAL(larva.starve, 0, "An unfed larva starved while adult workers were present.")

/datum/unit_test/beekeeping_queens/hornet_meat_feeds_larva/start()
	var/obj/machinery/apiary/hive = allocate(/obj/machinery/apiary, get_test_turf(0, 0))
	hive.species = bees_species[BEESPECIES_HORNET]
	var/datum/seed/genome = beekeeping_test_genome()
	hive.set_genome(genome)
	var/datum/bee_brood/larva = new /datum/bee_brood(BEE_BROOD_STAGES * genome.maturation, FALSE)
	hive.brood.Add(larva)
	var/mob/living/carbon/human/target = allocate(/mob/living/carbon/human, get_test_turf(1, 0))
	var/mob/living/simple_animal/bee/adminSpawned_hornet/hornet = allocate(/mob/living/simple_animal/bee/adminSpawned_hornet, get_test_turf(0, 0))
	hornet.home = hive
	hornet.timestopped = TRUE
	hornet.target = target
	hornet.AttackTarget()
	var/datum/bee/B = hornet.bees[1]
	TEST_ASSERT_EQUAL(B.carried_meat, 1, "A hornet bite did not mark the bee as carrying one meat payload.")
	TEST_ASSERT_EQUAL(target.getBruteLoss(), BEE_BITE_DAMAGE, "A hornet whose hive wants meat did not bite.")
	hive.enterHive(B)
	TEST_ASSERT(larva.fed, "Returning with meat did not feed the unfed larva.")

/datum/unit_test/beekeeping_queens/hornet_larva_hatch/start()
	var/obj/machinery/apiary/hive = allocate(/obj/machinery/apiary, get_test_turf(0, 0))
	hive.species = bees_species[BEESPECIES_HORNET]
	var/datum/seed/genome = beekeeping_test_genome()
	genome.lifespan = 0
	hive.set_genome(genome)
	hive.brood.Add(new /datum/bee_brood(1, TRUE))
	hive.nutrilevel = 20
	hive.lastcycle = world.time - hive.cycledelay - 1
	hive.process()
	TEST_ASSERT_EQUAL(hive.brood.len, 0, "A fed larva did not hatch at the end of its countdown.")
	TEST_ASSERT_EQUAL(hive.worker_bees_inside, 1, "A fed larva did not hatch into a worker.")
	var/expected = 20 - (1 / 20) + WASP_LARVA_NUTRIENT
	TEST_ASSERT(abs(hive.nutrilevel - expected) < 0.01, "A fed larva did not add WASP_LARVA_NUTRIENT to the hive's nutrilevel.")

/datum/unit_test/beekeeping_queens/hornet_larva_starve/start()
	var/obj/machinery/apiary/hive = allocate(/obj/machinery/apiary, get_test_turf(0, 0))
	hive.species = bees_species[BEESPECIES_HORNET]
	var/datum/seed/genome = beekeeping_test_genome()
	hive.set_genome(genome)
	hive.brood.Add(new /datum/bee_brood(BEE_BROOD_STAGES * genome.maturation, FALSE))
	hive.nutrilevel = 50
	hive.worker_bees_inside = 0
	for(var/i = 1 to WASP_LARVA_STARVE_CYCLES - 1)
		hive.lastcycle = world.time - hive.cycledelay - 1
		hive.process()
	TEST_ASSERT_EQUAL(hive.brood.len, 1, "An unfed larva starved before WASP_LARVA_STARVE_CYCLES.")
	hive.lastcycle = world.time - hive.cycledelay - 1
	hive.process()
	TEST_ASSERT_EQUAL(hive.brood.len, 0, "An unfed larva did not starve with no workers to feed it.")
	TEST_ASSERT_EQUAL(hive.worker_bees_inside, 0, "A starved larva hatched into a worker.")

/datum/unit_test/beekeeping_queens/wild_hornet_hive/start()
	var/obj/machinery/apiary/wild/angry/hornet/hive = allocate(/obj/machinery/apiary/wild/angry/hornet, get_test_turf(0, 0))
	hive.queen_bees_inside = 1
	hive.worker_bees_inside = 5
	hive.bees_outside_hive.Cut()
	hive.genome.lifespan = 0
	hive.lastcycle = world.time - hive.cycledelay - 1
	hive.process()
	TEST_ASSERT_EQUAL(hive.worker_bees_inside, 6, "A wild angry hornet hive did not keep its direct refill.")
	TEST_ASSERT_EQUAL(hive.brood.len, 0, "A wild angry hornet hive started using larva.")

/datum/unit_test/beekeeping_queens/raid_larva/start()
	var/turf/T = get_test_turf(0, 0)
	var/obj/machinery/apiary/hive = allocate(/obj/machinery/apiary, T)
	hive.species = bees_species[BEESPECIES_HORNET]
	var/datum/seed/genome = beekeeping_test_genome()
	hive.set_genome(genome)
	hive.reagents.add_reagent(HONEY, 50)
	for(var/i = 1 to WASP_LARVA_PER_RAID + 2)
		hive.brood.Add(new /datum/bee_brood(1, FALSE))
	hive.harvest_honeycombs()
	TEST_ASSERT_EQUAL(hive.brood.len, 2, "Raid did not take WASP_LARVA_PER_RAID larva.")
	var/larva_count = 0
	var/obj/item/weapon/reagent_containers/food/snacks/wasp_larva/sample = null
	for(var/obj/item/weapon/reagent_containers/food/snacks/wasp_larva/L in T)
		larva_count++
		sample = L
	TEST_ASSERT_EQUAL(larva_count, WASP_LARVA_PER_RAID, "Raiding did not yield wasp larva items.")
	TEST_ASSERT_NOTNULL(sample, "Raiding did not leave a wasp larva to grind.")
	var/turf/G = get_test_turf(2, 0)
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human, G)
	var/obj/machinery/reagentgrinder/grinder = allocate(/obj/machinery/reagentgrinder, G)
	grinder.attackby(sample, user)
	grinder.grind()
	TEST_ASSERT_EQUAL(round(grinder.beaker.reagents.get_reagent_amount(NUTRIMENT), 0.1), round(WASP_LARVA_NUTRIENT, 0.1), "A wasp larva did not grind into 5 nutriment.")

	var/turf/W = get_test_turf(4, 0)
	var/obj/machinery/apiary/wild/angry/hornet/wild = allocate(/obj/machinery/apiary/wild/angry/hornet, W)
	wild.queen_bees_inside = 0
	wild.worker_bees_inside = 0
	for(var/i = 1 to WASP_LARVA_PER_RAID + 1)
		wild.brood.Add(new /datum/bee_brood(1, FALSE))
	wild.health = 0
	wild.updateHealth()
	var/wild_larva = 0
	for(var/obj/item/weapon/reagent_containers/food/snacks/wasp_larva/L in W)
		wild_larva++
	TEST_ASSERT_EQUAL(wild_larva, WASP_LARVA_PER_RAID, "Breaking a wild hornet hive did not yield wasp larva items.")

/datum/unit_test/beekeeping_queens/grab_takes_only_queen/start()
	var/turf/T = get_test_turf(0, 0)
	var/turf/U = get_test_turf(1, 0)
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human, U)
	user.a_intent = I_GRAB
	var/mob/living/simple_animal/bee/adminSpawned/swarm = allocate(/mob/living/simple_animal/bee/adminSpawned, T)
	var/datum/bee/queen_bee/queen = new /datum/bee/queen_bee()
	swarm.addBee(queen)
	swarm.timestopped = TRUE
	swarm.wander = FALSE
	var/obj/item/weapon/bee_net/net = allocate(/obj/item/weapon/bee_net, U)
	net.afterattack(swarm, user, TRUE)
	TEST_ASSERT_EQUAL(net.caught_bees.len, 1, "Sorting with grab intent caught more than the queen.")
	TEST_ASSERT_EQUAL(net.caught_bees[1], queen, "Sorting with grab intent did not catch the queen.")
	TEST_ASSERT_EQUAL(swarm.bees.len, 1, "Sorting with grab intent removed the workers from the swarm.")
	TEST_ASSERT_EQUAL(user.getBruteLoss(), 0, "A bee swarm stung while being sorted.")
	TEST_ASSERT_EQUAL(user.getToxLoss(), 0, "A bee swarm poisoned while being sorted.")

/datum/unit_test/beekeeping_queens/grab_no_queen_message/start()
	var/turf/T = get_test_turf(0, 0)
	var/mob/living/simple_animal/bee/adminSpawned/swarm = allocate(/mob/living/simple_animal/bee/adminSpawned, T)
	swarm.timestopped = TRUE
	var/datum/log/beekeeping_net_user/user = new
	var/obj/item/weapon/bee_net/net = allocate(/obj/item/weapon/bee_net, T)
	net.afterattack(swarm, user, TRUE)
	TEST_ASSERT(findtext(user.log, "no queen"), "A grab-intent net swing on a queenless swarm gave no message, saw \"[user.log]\".")
	TEST_ASSERT_EQUAL(net.caught_bees.len, 0, "A net caught a worker from a queenless swarm on grab intent.")

/datum/unit_test/beekeeping_queens/grab_wasp_stings_bare_hands/start()
	var/turf/T = get_test_turf(0, 0)
	var/turf/U = get_test_turf(1, 0)
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human, U)
	user.a_intent = I_GRAB
	var/mob/living/simple_animal/bee/adminSpawned_hornet/swarm = allocate(/mob/living/simple_animal/bee/adminSpawned_hornet, T)
	swarm.addBee(new /datum/bee/queen_bee/hornet())
	swarm.timestopped = TRUE
	swarm.wander = FALSE
	var/obj/item/weapon/bee_net/net = allocate(/obj/item/weapon/bee_net, U)
	net.afterattack(swarm, user, TRUE)
	TEST_ASSERT(user.getBruteLoss() > 0 || user.getToxLoss() > 0, "Sorting a hornet swarm bare-handed did not sting.")
	TEST_ASSERT_EQUAL(net.caught_bees.len, 1, "Sorting a hornet swarm bare-handed did not take the queen.")

	var/turf/T2 = get_test_turf(2, 0)
	var/turf/U2 = get_test_turf(3, 0)
	var/mob/living/carbon/human/gloved = allocate(/mob/living/carbon/human, U2)
	gloved.a_intent = I_GRAB
	var/obj/item/clothing/gloves/white/gloves = allocate(/obj/item/clothing/gloves/white, gloved)
	gloved.equip_to_slot(gloves, slot_gloves)
	var/mob/living/simple_animal/bee/adminSpawned_hornet/swarm2 = allocate(/mob/living/simple_animal/bee/adminSpawned_hornet, T2)
	swarm2.addBee(new /datum/bee/queen_bee/hornet())
	swarm2.timestopped = TRUE
	swarm2.wander = FALSE
	var/obj/item/weapon/bee_net/net2 = allocate(/obj/item/weapon/bee_net, U2)
	net2.afterattack(swarm2, gloved, TRUE)
	TEST_ASSERT_EQUAL(gloved.getBruteLoss(), 0, "Gloves did not prevent a hornet sting while sorting.")
	TEST_ASSERT_EQUAL(gloved.getToxLoss(), 0, "Gloves did not prevent hornet poison while sorting.")
	TEST_ASSERT_EQUAL(net2.caught_bees.len, 1, "Sorting a hornet swarm with gloves did not take the queen.")

/datum/unit_test/beekeeping_queens/repacket_queen/start()
	var/turf/T = get_test_turf(0, 0)
	var/obj/machinery/seed_extractor/extractor = allocate(/obj/machinery/seed_extractor, T)
	var/datum/log/beekeeping_net_user/user = new
	var/datum/seed/genome = beekeeping_test_genome()
	var/obj/item/weapon/bee_net/net = allocate(/obj/item/weapon/bee_net, T)
	var/datum/bee/queen_bee/hornet/queen = new /datum/bee/queen_bee/hornet()
	queen.genome = genome
	net.caught_bees.Add(queen)
	net.current_species = bees_species[BEESPECIES_HORNET]
	extractor.attackby(net, user)
	var/obj/item/queen_bee/hornet/packet = locate(/obj/item/queen_bee/hornet) in T
	TEST_ASSERT_NOTNULL(packet, "A queen net on the seed extractor did not make a hornet queen packet.")
	TEST_ASSERT_EQUAL(packet.seed, genome, "The repacketed queen does not reference the same genome.")
	TEST_ASSERT(packet.species == bees_species[BEESPECIES_HORNET], "The repacketed queen packet has the wrong species.")
	TEST_ASSERT_EQUAL(net.caught_bees.len, 0, "Repacketing a queen did not empty the net.")
	TEST_ASSERT_NULL(net.current_species, "Repacketing a queen did not clear the net's species.")

	var/turf/T2 = get_test_turf(2, 0)
	var/obj/machinery/seed_extractor/extractor2 = allocate(/obj/machinery/seed_extractor, T2)
	var/datum/log/beekeeping_net_user/worker_user = new
	var/obj/item/weapon/bee_net/net2 = allocate(/obj/item/weapon/bee_net, T2)
	var/datum/bee/queen_bee/hornet/queen2 = new /datum/bee/queen_bee/hornet()
	queen2.genome = genome
	net2.caught_bees.Add(queen2)
	net2.caught_bees.Add(new /datum/bee/hornet())
	net2.current_species = bees_species[BEESPECIES_HORNET]
	extractor2.attackby(net2, worker_user)
	TEST_ASSERT(findtext(worker_user.log, "more than just the queen"), "A queen net with workers gave no refusal message, saw \"[worker_user.log]\".")
	TEST_ASSERT_EQUAL(net2.caught_bees.len, 2, "Refusing a net with workers consumed its contents.")
	TEST_ASSERT_NULL(locate(/obj/item/queen_bee) in T2, "A net with workers was repacketed.")

	var/datum/log/beekeeping_net_user/empty_user = new
	var/obj/item/weapon/bee_net/net3 = allocate(/obj/item/weapon/bee_net, T2)
	net3.caught_bees.Add(new /datum/bee/hornet())
	net3.current_species = bees_species[BEESPECIES_HORNET]
	extractor2.attackby(net3, empty_user)
	TEST_ASSERT(findtext(empty_user.log, "no queen"), "A queenless net on the seed extractor gave no refusal message, saw \"[empty_user.log]\".")

/datum/unit_test/beekeeping_queens/requeen_same_species_displace/start()
	var/turf/T = get_test_turf(0, 0)
	var/obj/machinery/apiary/hive = allocate(/obj/machinery/apiary, T)
	hive.species = bees_species[BEESPECIES_NORMAL]
	var/datum/seed/old_genome = beekeeping_test_genome()
	old_genome.name = "old line"
	old_genome.lifespan = 0
	var/datum/seed/new_genome = beekeeping_test_genome()
	new_genome.name = "new line"
	new_genome.lifespan = 0
	hive.set_genome(old_genome)
	hive.worker_bees_inside = 3
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human, get_test_turf(1, 0))
	var/obj/item/queen_bee/packet = allocate(/obj/item/queen_bee, get_test_turf(1, 0))
	packet.species = bees_species[BEESPECIES_NORMAL]
	packet.seed = new_genome
	hive.attackby(packet, user)
	TEST_ASSERT(hive.genome == new_genome, "The hive genome did not become the new queen's line.")
	TEST_ASSERT_EQUAL(hive.queen_bees_inside, 1, "The new queen did not take the queenless hive.")
	TEST_ASSERT_EQUAL(hive.worker_bees_inside, 0, "Resident workers were not displaced.")
	TEST_ASSERT_EQUAL(hive.foreign_workers.len, 3, "The old workers were not tracked as foreign_workers.")
	TEST_ASSERT_EQUAL(hive.foreign_workers[1].genome, old_genome, "A foreign worker does not carry the old genome.")
	hive.next_foreign_worker_leave = world.time - BEE_DISPLACE_INTERVAL
	hive.lastcycle = world.time - hive.cycledelay - 1
	hive.process()
	TEST_ASSERT_EQUAL(hive.foreign_workers.len, 2, "One foreign worker did not leave per BEE_DISPLACE_INTERVAL.")
	var/mob/living/simple_animal/bee/left = locate(/mob/living/simple_animal/bee) in T
	TEST_ASSERT_NOTNULL(left, "The displaced worker did not spawn as a homeless swarm.")
	TEST_ASSERT_NULL(left.home, "The displaced worker's swarm was not homeless.")
	TEST_ASSERT_EQUAL(left.bees[1].genome, old_genome, "The displaced worker did not carry the old genome.")
	hive.lastcycle = world.time - hive.cycledelay - 1
	hive.process()
	TEST_ASSERT_EQUAL(hive.foreign_workers.len, 2, "A second foreign worker left before the next displacement interval.")

/datum/unit_test/beekeeping_queens/requeen_weaker_cross_species_dies/start()
	var/turf/T = get_test_turf(0, 0)
	var/obj/machinery/apiary/hive = allocate(/obj/machinery/apiary, T)
	hive.species = bees_species[BEESPECIES_HORNET]
	var/datum/seed/resident_genome = beekeeping_test_genome()
	resident_genome.name = "resident hornet line"
	resident_genome.lifespan = 0
	hive.set_genome(resident_genome)
	hive.worker_bees_inside = 2
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human, get_test_turf(1, 0))
	var/obj/item/queen_bee/packet = allocate(/obj/item/queen_bee, get_test_turf(1, 0))
	packet.species = bees_species[BEESPECIES_NORMAL]
	packet.seed = beekeeping_test_genome()
	hive.attackby(packet, user)
	TEST_ASSERT(QDELETED(packet), "A rejected weaker queen packet was not consumed.")
	TEST_ASSERT_EQUAL(hive.queen_bees_inside, 0, "A weaker cross-species queen entered the hive.")
	TEST_ASSERT_EQUAL(hive.worker_bees_inside, 2, "Rejecting a weaker queen displaced the resident workers.")
	TEST_ASSERT(hive.genome == resident_genome, "A rejected weaker queen changed the hive genome.")
	TEST_ASSERT_NOTNULL(locate(/obj/effect/decal/cleanable/bee/queen_bee) in T, "A weaker cross-species queen did not leave a corpse.")

/datum/unit_test/beekeeping_queens/requeen_weaker_cross_species_with_queen_dies/start()
	var/turf/T = get_test_turf(0, 0)
	var/obj/machinery/apiary/hive = allocate(/obj/machinery/apiary, T)
	hive.species = bees_species[BEESPECIES_HORNET]
	var/datum/seed/resident_genome = beekeeping_test_genome()
	resident_genome.name = "resident hornet queen line"
	resident_genome.lifespan = 0
	hive.set_genome(resident_genome)
	hive.queen_bees_inside = 1
	hive.worker_bees_inside = 2
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human, get_test_turf(1, 0))
	var/obj/item/queen_bee/packet = allocate(/obj/item/queen_bee, get_test_turf(1, 0))
	packet.species = bees_species[BEESPECIES_NORMAL]
	packet.seed = beekeeping_test_genome()
	hive.attackby(packet, user)
	TEST_ASSERT(QDELETED(packet), "A rejected weaker cross-species queen packet was not consumed.")
	TEST_ASSERT_EQUAL(hive.queen_bees_inside, 1, "A weaker cross-species queen did not leave the resident queen alone.")
	TEST_ASSERT_EQUAL(hive.rival_queens.len, 0, "A weaker cross-species queen was scheduled as a leaving rival.")
	TEST_ASSERT_EQUAL(hive.worker_bees_inside, 2, "Rejecting a weaker cross-species queen displaced the resident workers.")
	TEST_ASSERT(hive.species == bees_species[BEESPECIES_HORNET], "A weaker cross-species queen changed the hive species.")
	TEST_ASSERT(hive.genome == resident_genome, "A weaker cross-species queen changed the hive genome.")
	TEST_ASSERT_NOTNULL(locate(/obj/effect/decal/cleanable/bee/queen_bee) in T, "A weaker cross-species queen did not leave a corpse when a resident queen was present.")
	TEST_ASSERT_NULL(locate(/obj/effect/decal/cleanable/bee/queen_bee/hornet) in T, "A weaker cross-species queen killed the resident hornet queen.")

/datum/unit_test/beekeeping_queens/requeen_stronger_cross_species_takes_over/start()
	var/turf/T = get_test_turf(0, 0)
	var/obj/machinery/apiary/hive = allocate(/obj/machinery/apiary, T)
	hive.species = bees_species[BEESPECIES_NORMAL]
	var/datum/seed/old_genome = beekeeping_test_genome()
	old_genome.name = "old bee line"
	old_genome.lifespan = 0
	var/datum/seed/hornet_genome = beekeeping_test_genome()
	hornet_genome.name = "new hornet line"
	hornet_genome.lifespan = 0
	hive.set_genome(old_genome)
	hive.worker_bees_inside = 2
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human, get_test_turf(1, 0))
	var/obj/item/queen_bee/hornet/packet = allocate(/obj/item/queen_bee/hornet, get_test_turf(1, 0))
	packet.seed = hornet_genome
	hive.attackby(packet, user)
	TEST_ASSERT(hive.species == bees_species[BEESPECIES_HORNET], "A stronger cross-species queen did not take over the hive.")
	TEST_ASSERT(hive.genome == hornet_genome, "A stronger cross-species queen did not set the hive genome.")
	TEST_ASSERT_EQUAL(hive.queen_bees_inside, 1, "A stronger cross-species queen did not enter the hive.")
	TEST_ASSERT_EQUAL(hive.worker_bees_inside, 0, "A stronger cross-species queen did not displace the resident workers.")
	TEST_ASSERT_EQUAL(hive.foreign_workers.len, 2, "The resident workers were not tracked as foreign_workers.")
	TEST_ASSERT(hive.foreign_workers[1].species == bees_species[BEESPECIES_NORMAL], "A displaced worker lost its old species.")

/datum/unit_test/beekeeping_queens/requeen_rival_leaves/start()
	var/turf/T = get_test_turf(0, 0)
	var/obj/machinery/apiary/hive = allocate(/obj/machinery/apiary, T)
	hive.species = bees_species[BEESPECIES_NORMAL]
	var/datum/seed/resident = beekeeping_test_genome()
	resident.name = "resident line"
	resident.lifespan = 0
	var/datum/seed/rival = beekeeping_test_genome()
	rival.name = "rival line"
	rival.lifespan = 0
	hive.set_genome(resident)
	hive.queen_bees_inside = 1
	hive.worker_bees_inside = 2
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human, get_test_turf(1, 0))
	var/obj/item/queen_bee/packet = allocate(/obj/item/queen_bee, get_test_turf(1, 0))
	packet.species = bees_species[BEESPECIES_NORMAL]
	packet.seed = rival
	hive.attackby(packet, user)
	TEST_ASSERT_EQUAL(hive.queen_bees_inside, 2, "A rival queen did not join the hive to wait her turn.")
	TEST_ASSERT_EQUAL(hive.rival_queens.len, 1, "A rival queen was not scheduled to leave.")
	TEST_ASSERT(hive.genome == resident, "A rival queen replaced the resident line immediately.")
	hive.rival_queens[1].rival_leave_time = world.time - BEE_RIVAL_QUEEN_LEAVE_TIME
	hive.lastcycle = world.time - hive.cycledelay - 1
	hive.process()
	TEST_ASSERT_EQUAL(hive.queen_bees_inside, 1, "The weaker rival queen did not leave after BEE_RIVAL_QUEEN_LEAVE_TIME.")
	TEST_ASSERT_EQUAL(hive.rival_queens.len, 0, "The departing rival queen stayed scheduled.")
	var/mob/living/simple_animal/bee/left = locate(/mob/living/simple_animal/bee) in T
	TEST_ASSERT_NOTNULL(left, "The departing rival queen did not become a homeless queen swarm.")
	TEST_ASSERT_NULL(left.home, "The departing rival queen's swarm was not homeless.")
	var/datum/bee/queen_bee/left_queen = locate(/datum/bee/queen_bee) in left.bees
	TEST_ASSERT_NOTNULL(left_queen, "The departing rival swarm has no queen.")
	TEST_ASSERT_EQUAL(left_queen.genome, rival, "The departing rival queen did not keep her genome.")
	TEST_ASSERT_EQUAL(hive.genome, resident, "A losing rival queen changed the hive genome.")

/datum/unit_test/beekeeping_queens/requeen_stronger_cross_species_kills_resident/start()
	var/turf/T = get_test_turf(0, 0)
	var/obj/machinery/apiary/hive = allocate(/obj/machinery/apiary, T)
	hive.species = bees_species[BEESPECIES_NORMAL]
	var/datum/seed/resident = beekeeping_test_genome()
	resident.name = "resident bee line"
	resident.lifespan = 0
	var/datum/seed/rival = beekeeping_test_genome()
	rival.name = "rival hornet line"
	rival.lifespan = 0
	hive.set_genome(resident)
	hive.queen_bees_inside = 1
	hive.worker_bees_inside = 2
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human, get_test_turf(1, 0))
	var/obj/item/queen_bee/hornet/packet = allocate(/obj/item/queen_bee/hornet, get_test_turf(1, 0))
	packet.seed = rival
	hive.attackby(packet, user)
	TEST_ASSERT(hive.species == bees_species[BEESPECIES_HORNET], "A stronger cross-species queen did not take over the hive species.")
	TEST_ASSERT(hive.genome == rival, "A stronger cross-species queen did not set the hive genome.")
	TEST_ASSERT_EQUAL(hive.queen_bees_inside, 1, "A stronger cross-species queen did not replace the resident queen.")
	TEST_ASSERT_EQUAL(hive.rival_queens.len, 0, "A stronger cross-species queen scheduled the resident queen as a leaving rival.")
	TEST_ASSERT_EQUAL(hive.worker_bees_inside, 0, "A stronger cross-species queen did not displace the resident workers.")
	TEST_ASSERT_EQUAL(hive.foreign_workers.len, 2, "A stronger cross-species queen did not track the resident workers as foreign_workers.")
	TEST_ASSERT_NOTNULL(locate(/obj/effect/decal/cleanable/bee/queen_bee) in T, "A stronger cross-species queen did not leave a resident queen corpse.")
	TEST_ASSERT_NULL(locate(/obj/effect/decal/cleanable/bee/queen_bee/hornet) in T, "A stronger cross-species queen left a hornet corpse instead of the resident bee corpse.")

/datum/unit_test/beekeeping_queens/requeen_stronger_cross_species_kills_multiple_residents/start()
	var/turf/T = get_test_turf(0, 0)
	var/obj/machinery/apiary/hive = allocate(/obj/machinery/apiary, T)
	hive.species = bees_species[BEESPECIES_NORMAL]
	var/datum/seed/resident = beekeeping_test_genome()
	resident.name = "resident bee line"
	resident.lifespan = 0
	var/datum/seed/rival = beekeeping_test_genome()
	rival.name = "invading hornet line"
	rival.lifespan = 0
	hive.set_genome(resident)
	hive.queen_bees_inside = 2
	hive.worker_bees_inside = 2
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human, get_test_turf(1, 0))
	var/obj/item/queen_bee/hornet/packet = allocate(/obj/item/queen_bee/hornet, get_test_turf(1, 0))
	packet.seed = rival
	hive.attackby(packet, user)
	TEST_ASSERT(hive.species == bees_species[BEESPECIES_HORNET], "A stronger invading queen did not take over a hive with several resident queens.")
	TEST_ASSERT(hive.genome == rival, "A stronger invading queen did not set the genome of a hive with several resident queens.")
	TEST_ASSERT_EQUAL(hive.queen_bees_inside, 1, "A stronger invading queen did not leave exactly one hornet queen in the hive.")
	TEST_ASSERT_EQUAL(hive.rival_queens.len, 0, "A stronger invading queen scheduled a resident queen as a leaving rival.")
	TEST_ASSERT_EQUAL(hive.worker_bees_inside, 0, "A stronger invading queen did not displace the resident workers.")
	TEST_ASSERT_EQUAL(hive.foreign_workers.len, 2, "A stronger invading queen did not track the resident workers as foreign_workers.")
	TEST_ASSERT_NOTNULL(locate(/obj/effect/decal/cleanable/bee/queen_bee) in T, "A stronger invading queen left no corpse.")

/datum/unit_test/beekeeping_queens/requeen_stronger_cross_species_kills_pending_rival/start()
	var/turf/T = get_test_turf(0, 0)
	var/obj/machinery/apiary/hive = allocate(/obj/machinery/apiary, T)
	hive.species = bees_species[BEESPECIES_NORMAL]
	var/datum/seed/resident = beekeeping_test_genome()
	resident.name = "resident bee line"
	resident.lifespan = 0
	hive.set_genome(resident)
	hive.queen_bees_inside = 1
	hive.worker_bees_inside = 2
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human, get_test_turf(1, 0))
	var/datum/seed/rival_line = beekeeping_test_genome()
	rival_line.name = "rival bee line"
	rival_line.lifespan = 0
	var/obj/item/queen_bee/rival_packet = allocate(/obj/item/queen_bee, get_test_turf(1, 0))
	rival_packet.seed = rival_line
	hive.attackby(rival_packet, user)
	TEST_ASSERT_EQUAL(hive.rival_queens.len, 1, "A same-species queen of another line was not scheduled as a leaving rival.")
	var/datum/seed/invader = beekeeping_test_genome()
	invader.name = "invading hornet line"
	invader.lifespan = 0
	var/obj/item/queen_bee/hornet/hornet_packet = allocate(/obj/item/queen_bee/hornet, get_test_turf(1, 0))
	hornet_packet.seed = invader
	hive.attackby(hornet_packet, user)
	TEST_ASSERT_EQUAL(hive.queen_bees_inside, 1, "A stronger invading queen did not leave exactly one queen when a rival was pending.")
	TEST_ASSERT_EQUAL(hive.rival_queens.len, 0, "A pending rival survived a stronger cross-species takeover.")
	hive.lastcycle = world.time - hive.cycledelay - 1
	hive.process()
	TEST_ASSERT_EQUAL(hive.queen_bees_inside, 1, "A killed rival still left the hive after a takeover and took the new queen's place.")

/datum/unit_test/beekeeping_queens/grab_two_sorters_one_queen/start()
	var/turf/T = get_test_turf(0, 0)
	var/turf/U = get_test_turf(1, 0)
	var/mob/living/carbon/human/first = allocate(/mob/living/carbon/human, U)
	first.a_intent = I_GRAB
	var/mob/living/carbon/human/second = allocate(/mob/living/carbon/human, U)
	second.a_intent = I_GRAB
	var/mob/living/simple_animal/bee/adminSpawned/swarm = allocate(/mob/living/simple_animal/bee/adminSpawned, T)
	swarm.addBee(new /datum/bee/queen_bee())
	swarm.timestopped = TRUE
	swarm.wander = FALSE
	var/obj/item/weapon/bee_net/first_net = allocate(/obj/item/weapon/bee_net, U)
	var/obj/item/weapon/bee_net/second_net = allocate(/obj/item/weapon/bee_net, U)
	spawn(0)
		first_net.afterattack(swarm, first, TRUE)
	spawn(0)
		second_net.afterattack(swarm, second, TRUE)
	sleep(BEE_QUEEN_SORT_TIME + 5)
	TEST_ASSERT_EQUAL(first_net.caught_bees.len + second_net.caught_bees.len, 1, "Two sorters on one swarm did not end with exactly one queen.")
	TEST_ASSERT(first_net.caught_bees.len != second_net.caught_bees.len, "Both sorters ended up with the queen.")
	TEST_ASSERT_EQUAL(swarm.sorting, 0, "The sorting counter was not cleared after both sorters finished.")

/datum/unit_test/beekeeping_queens/queen_packet_on_insertion/start()
	var/turf/T = get_test_turf(0, 0)
	var/turf/U = get_test_turf(1, 0)
	var/mob/living/carbon/human/first_user = allocate(/mob/living/carbon/human, U)
	var/mob/living/carbon/human/second_user = allocate(/mob/living/carbon/human, U)
	var/obj/machinery/apiary/hive = allocate(/obj/machinery/apiary, T)
	var/datum/seed/first_genome = beekeeping_test_genome()
	first_genome.name = "first hornet line"
	first_genome.lifespan = 0
	var/obj/item/queen_bee/hornet/first_packet = allocate(/obj/item/queen_bee/hornet, U)
	first_packet.seed = first_genome
	hive.attackby(first_packet, first_user)
	TEST_ASSERT_EQUAL(hive.faction, "\ref[first_user]", "An installed hornet queen did not run on_insertion.")
	TEST_ASSERT_EQUAL(hive.queen_bees_inside, 1, "An installed hornet queen did not enter the empty hive.")
	var/datum/seed/second_genome = beekeeping_test_genome()
	second_genome.name = "second hornet line"
	second_genome.lifespan = 0
	var/obj/item/queen_bee/hornet/second_packet = allocate(/obj/item/queen_bee/hornet, U)
	second_packet.seed = second_genome
	hive.attackby(second_packet, second_user)
	TEST_ASSERT_EQUAL(hive.rival_queens.len, 1, "A second hornet line did not become a leaving rival.")
	TEST_ASSERT_EQUAL(hive.faction, "\ref[first_user]", "A leaving rival hornet queen ran on_insertion.")

	var/turf/T2 = get_test_turf(2, 0)
	var/obj/machinery/apiary/rejecting = allocate(/obj/machinery/apiary, T2)
	var/datum/bee_species/high_rank_species = allocate(/datum/bee_species)
	high_rank_species.queen_rank = BEE_QUEEN_RANK_HORNET + 1
	rejecting.species = high_rank_species
	rejecting.set_genome(beekeeping_test_genome())
	rejecting.worker_bees_inside = 1
	rejecting.faction = "original"
	var/obj/item/queen_bee/hornet/rejected_packet = allocate(/obj/item/queen_bee/hornet, U)
	rejected_packet.seed = beekeeping_test_genome()
	rejecting.attackby(rejected_packet, second_user)
	TEST_ASSERT_EQUAL(rejecting.queen_bees_inside, 0, "A rejected weaker hornet queen entered the hive.")
	TEST_ASSERT_EQUAL(rejecting.faction, "original", "A rejected hornet queen ran on_insertion.")

/datum/unit_test/beekeeping_queens/nuke_act_clears_queen_queues/start()
	var/turf/T = get_test_turf(0, 0)
	var/obj/machinery/apiary/hive = allocate(/obj/machinery/apiary, T)
	hive.species = bees_species[BEESPECIES_NORMAL]
	hive.set_genome(beekeeping_test_genome())
	var/datum/bee/foreign = new /datum/bee()
	var/datum/bee/queen_bee/rival = new /datum/bee/queen_bee()
	hive.foreign_workers.Add(foreign)
	hive.rival_queens.Add(rival)
	hive.next_foreign_worker_leave = world.time + BEE_DISPLACE_INTERVAL
	var/mob/living/simple_animal/bee/adminSpawned/bee = allocate(/mob/living/simple_animal/bee/adminSpawned, T)
	bee.home = hive
	bee.nuke_act()
	TEST_ASSERT(QDELETED(foreign), "nuke_act did not clear foreign_workers.")
	TEST_ASSERT(QDELETED(rival), "nuke_act did not clear rival_queens.")
	TEST_ASSERT_EQUAL(hive.foreign_workers.len, 0, "nuke_act left foreign_workers behind.")
	TEST_ASSERT_EQUAL(hive.rival_queens.len, 0, "nuke_act left rival_queens behind.")
	TEST_ASSERT_EQUAL(hive.next_foreign_worker_leave, 0, "nuke_act did not clear the displacement timer.")

/datum/unit_test/beekeeping_queens/requeen_same_line/start()
	var/turf/T = get_test_turf(0, 0)
	var/obj/machinery/apiary/hive = allocate(/obj/machinery/apiary, T)
	hive.species = bees_species[BEESPECIES_NORMAL]
	var/datum/seed/resident = beekeeping_test_genome()
	resident.name = "same line"
	resident.lifespan = 0
	var/datum/seed/same_line = beekeeping_test_genome()
	same_line.name = "same line"
	same_line.lifespan = 0
	hive.set_genome(resident)
	hive.queen_bees_inside = 1
	hive.worker_bees_inside = 2
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human, get_test_turf(1, 0))
	var/obj/item/queen_bee/packet = allocate(/obj/item/queen_bee, get_test_turf(1, 0))
	packet.species = bees_species[BEESPECIES_NORMAL]
	packet.seed = same_line
	hive.attackby(packet, user)
	TEST_ASSERT(QDELETED(packet), "A same-line queen packet was not consumed.")
	TEST_ASSERT_EQUAL(hive.queen_bees_inside, 2, "A same-line queen did not follow the normal hive rule.")
	TEST_ASSERT_EQUAL(hive.rival_queens.len, 0, "A same-line queen was scheduled as a rival.")
	TEST_ASSERT(hive.genome == resident, "A same-line queen changed the hive genome.")
	TEST_ASSERT_EQUAL(hive.worker_bees_inside, 2, "A same-line queen displaced the resident workers.")

/datum/unit_test/beekeeping_queens/requeen_exile_arrival_takes_over/start()
	var/turf/T = get_test_turf(0, 0)
	var/obj/machinery/apiary/hive = allocate(/obj/machinery/apiary, T)
	hive.species = bees_species[BEESPECIES_NORMAL]
	var/datum/seed/old_genome = beekeeping_test_genome()
	old_genome.name = "old arrival line"
	old_genome.lifespan = 0
	var/datum/seed/hornet_genome = beekeeping_test_genome()
	hornet_genome.name = "hornet arrival line"
	hornet_genome.lifespan = 0
	hive.set_genome(old_genome)
	hive.worker_bees_inside = 2
	var/mob/living/simple_animal/bee/adminSpawned_hornet/swarm = allocate(/mob/living/simple_animal/bee/adminSpawned_hornet, T)
	var/datum/bee/queen_bee/hornet/queen = new /datum/bee/queen_bee/hornet()
	queen.genome = hornet_genome
	swarm.addBee(queen)
	swarm.home = hive
	swarm.intent = BEE_SWARM
	swarm.wander = FALSE
	swarm.Life()
	TEST_ASSERT(hive.species == bees_species[BEESPECIES_HORNET], "A stronger arriving queen did not take over the hive species.")
	TEST_ASSERT(hive.genome == hornet_genome, "A stronger arriving queen did not take over the hive genome.")
	TEST_ASSERT_EQUAL(hive.foreign_workers.len, 2, "A stronger arriving queen did not displace the resident workers.")
	TEST_ASSERT_EQUAL(hive.worker_bees_inside, 1, "The arriving queen's worker did not enter the hive.")
	TEST_ASSERT(QDELETED(swarm), "The arriving swarm was not emptied into the hive.")

/datum/unit_test/beekeeping_queens/requeen_net_dump_displace/start()
	var/turf/T = get_test_turf(0, 0)
	var/obj/machinery/apiary/hive = allocate(/obj/machinery/apiary, T)
	hive.species = bees_species[BEESPECIES_NORMAL]
	var/datum/seed/old_genome = beekeeping_test_genome()
	old_genome.name = "old net line"
	old_genome.lifespan = 0
	var/datum/seed/new_genome = beekeeping_test_genome()
	new_genome.name = "new net line"
	new_genome.lifespan = 0
	hive.set_genome(old_genome)
	hive.worker_bees_inside = 2
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human, get_test_turf(1, 0))
	var/obj/item/weapon/bee_net/net = allocate(/obj/item/weapon/bee_net, get_test_turf(1, 0))
	var/datum/bee/queen_bee/queen = new /datum/bee/queen_bee()
	queen.genome = new_genome
	net.caught_bees.Add(queen)
	net.current_species = bees_species[BEESPECIES_NORMAL]
	hive.attackby(net, user)
	TEST_ASSERT_EQUAL(net.caught_bees.len, 0, "Dumping a queen net into an apiary did not empty the net.")
	TEST_ASSERT(hive.genome == new_genome, "A net-dumped queen did not take over the hive line.")
	TEST_ASSERT_EQUAL(hive.worker_bees_inside, 0, "A net-dumped queen did not displace the resident workers.")
	TEST_ASSERT_EQUAL(hive.foreign_workers.len, 2, "A net-dumped queen did not track foreign_workers.")
