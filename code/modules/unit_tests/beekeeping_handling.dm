/datum/unit_test/beekeeping_water_wet/start()
	var/mob/living/carbon/human/target = allocate(/mob/living/carbon/human, get_test_turf(3, 0))
	var/mob/living/simple_animal/bee/adminSpawnedSwarm/swarm = allocate(/mob/living/simple_animal/bee/adminSpawnedSwarm, get_test_turf(0, 0))
	swarm.mood_change(BEE_OUT_FOR_ENEMIES, target)
	var/turf/start_turf = get_turf(swarm)
	var/datum/reagent/water/reagent = allocate(/datum/reagent/water)
	reagent.reaction_animal(swarm, TOUCH, 5)
	TEST_ASSERT(swarm.is_wet(), "Water did not wet the swarm.")
	TEST_ASSERT(!swarm.Move(get_step(swarm, EAST)), "A wet swarm moved.")
	TEST_ASSERT_EQUAL(swarm.loc, start_turf, "A wet swarm left its tile.")
	TEST_ASSERT_EQUAL(swarm.intent, BEE_OUT_FOR_ENEMIES, "Water changed a wet swarm's intent.")
	TEST_ASSERT_EQUAL(swarm.target, target, "Water cleared a wet swarm's target.")
	var/brute_before = target.getBruteLoss()
	swarm.Life()
	TEST_ASSERT_EQUAL(target.getBruteLoss(), brute_before, "A wet swarm stung or moved on its own.")
	TEST_ASSERT_EQUAL(swarm.intent, BEE_OUT_FOR_ENEMIES, "A wet swarm forgot its anger.")
	TEST_ASSERT_EQUAL(swarm.target, target, "A wet swarm forgot its target.")
	swarm.wet_until = world.time - 1
	swarm.Life()
	TEST_ASSERT(!swarm.is_wet(), "The swarm stayed wet after the duration.")
	TEST_ASSERT_EQUAL(swarm.intent, BEE_OUT_FOR_ENEMIES, "The swarm stopped being angry after drying.")

/datum/unit_test/beekeeping_holy_water_calm/start()
	var/mob/living/simple_animal/bee/adminSpawned/bee = allocate(/mob/living/simple_animal/bee/adminSpawned)
	var/datum/reagent/holywater/reagent = allocate(/datum/reagent/holywater)
	reagent.reaction_animal(bee, TOUCH, 5)
	TEST_ASSERT(bee.calmed > 0, "Holy water did not calm the swarm.")
	TEST_ASSERT(!bee.is_wet(), "Holy water wetted the swarm.")

/datum/unit_test/beekeeping_smoke/start()
	var/mob/living/simple_animal/bee/adminSpawned/wet_bee = allocate(/mob/living/simple_animal/bee/adminSpawned, get_test_turf(0, 0))
	var/obj/effect/smoke/chem/wet_smoke = allocate(/obj/effect/smoke/chem, get_turf(wet_bee))
	wet_smoke.reagents.add_reagent(WATER, 10)
	wet_bee.Life()
	TEST_ASSERT(wet_bee.calmed > 0, "Water chem smoke did not calm the swarm.")
	TEST_ASSERT(wet_bee.is_wet(), "Water chem smoke did not wet the swarm.")

	var/mob/living/simple_animal/bee/adminSpawned/dry_bee = allocate(/mob/living/simple_animal/bee/adminSpawned, get_test_turf(4, 0))
	allocate(/obj/effect/smoke, get_turf(dry_bee))
	dry_bee.Life()
	TEST_ASSERT(dry_bee.calmed > 0, "Smoke did not calm the swarm.")
	TEST_ASSERT(!dry_bee.is_wet(), "Smoke without water wetted the swarm.")

/datum/unit_test/beekeeping_wet_net/start()
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human)
	var/mob/living/simple_animal/bee/swarm = allocate(/mob/living/simple_animal/bee/swarm, get_test_turf(0, 0))
	swarm.get_wet()
	var/caught_expected = swarm.bees.len
	var/obj/item/weapon/bee_net/net = allocate(/obj/item/weapon/bee_net)
	net.afterattack(swarm, user, TRUE)
	TEST_ASSERT_EQUAL(net.caught_bees.len, caught_expected, "A wet angry swarm could not be netted.")
	TEST_ASSERT(QDELETED(swarm), "A netted swarm was not deleted.")

/datum/unit_test/beekeeping_stomp/start()
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human, get_test_turf(0, 0))
	var/mob/living/simple_animal/bee/adminSpawnedSwarm/swarm = allocate(/mob/living/simple_animal/bee/adminSpawnedSwarm, get_test_turf(0, 0))
	var/mob/living/simple_animal/bee/adminSpawned/bystander = allocate(/mob/living/simple_animal/bee/adminSpawned, get_test_turf(1, 0))
	swarm.mood_change(BEE_OUT_FOR_ENEMIES, user)
	bystander.intent = BEE_ROAMING
	swarm.get_wet()
	var/before_stomp = swarm.bees.len
	swarm.kick_act(user)
	TEST_ASSERT_EQUAL(swarm.bees.len, before_stomp - BEE_WET_STOMP_COUNT, "A stomp did not kill the expected bees.")
	TEST_ASSERT_EQUAL(bystander.intent, BEE_ROAMING, "Stomping a wet swarm angered nearby bees.")
	var/before_cross = swarm.bees.len
	swarm.Crossed(user)
	TEST_ASSERT_EQUAL(swarm.bees.len, before_cross - BEE_WET_CRUSH_COUNT, "Walking over a wet swarm did not crush the expected bees.")

/datum/unit_test/beekeeping_campfire_hive/start()
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human, get_test_turf(3, 0))
	var/obj/machinery/apiary/hive = allocate(/obj/machinery/apiary, get_test_turf(0, 0))
	hive.species = bees_species[BEESPECIES_NORMAL]
	hive.worker_bees_inside = 5
	var/obj/machinery/space_heater/campfire/fire = allocate(/obj/machinery/space_heater/campfire, get_test_turf(2, 0))
	fire.on = TRUE
	TEST_ASSERT(hive.campfire_calms(), "A lit campfire in range did not calm the hive.")
	hive.angry_swarm(user)
	TEST_ASSERT_EQUAL(hive.worker_bees_inside, 5, "A lit campfire did not suppress angry_swarm.")
	TEST_ASSERT(!hive.bees_outside_hive.len, "A lit campfire still released angry bees.")

	var/mob/living/simple_animal/bee/adminSpawned/calm_bee = allocate(/mob/living/simple_animal/bee/adminSpawned, get_test_turf(1, 0))
	var/mob/living/simple_animal/bee/adminSpawned/source_bee = allocate(/mob/living/simple_animal/bee/adminSpawned, get_test_turf(1, 1))
	calm_bee.home = hive
	source_bee.home = hive
	source_bee.panic_attack(user)
	TEST_ASSERT_EQUAL(calm_bee.intent, BEE_ROAMING, "A lit campfire did not suppress panic_attack.")

	fire.on = FALSE
	hive.angry_swarm(user)
	TEST_ASSERT_EQUAL(hive.worker_bees_inside, 0, "An unlit campfire still suppressed angry_swarm.")
	TEST_ASSERT_EQUAL(hive.bees_outside_hive.len, 5, "An unlit campfire did not release angry bees.")
	source_bee.panic_attack(user)
	TEST_ASSERT_EQUAL(calm_bee.intent, BEE_OUT_FOR_ENEMIES, "An unlit campfire still suppressed panic_attack.")

/datum/unit_test/beekeeping_campfire_death/start()
	var/turf/fire_turf = get_test_turf(3, 3)
	var/obj/machinery/space_heater/campfire/fire = allocate(/obj/machinery/space_heater/campfire, fire_turf)
	fire.on = TRUE
	var/mob/living/simple_animal/bee/adminSpawned/victim = allocate(/mob/living/simple_animal/bee/adminSpawned, get_test_turf(2, 3))
	var/mob/living/simple_animal/bee/adminSpawned/bystander = allocate(/mob/living/simple_animal/bee/adminSpawned, get_test_turf(2, 2))
	var/turf/victim_turf = get_turf(victim)
	TEST_ASSERT(!victim.Move(fire_turf), "A bee moved onto a lit campfire.")
	TEST_ASSERT(QDELETED(victim), "A bee did not die on a lit campfire.")
	TEST_ASSERT_EQUAL(bystander.intent, BEE_ROAMING, "A campfire death angered nearby bees.")
	TEST_ASSERT_NOTNULL(locate(/obj/effect/decal/cleanable/bee) in victim_turf, "A roasted bee left no corpse.")

/datum/unit_test/beekeeping_stinger_count/start()
	var/mob/living/carbon/human/target = allocate(/mob/living/carbon/human, get_test_turf(1, 0))
	var/mob/living/simple_animal/bee/adminSpawnedSwarm/swarm = allocate(/mob/living/simple_animal/bee/adminSpawnedSwarm, get_test_turf(0, 0))
	swarm.target = target
	swarm.AttackTarget()
	var/spent_count = 0
	for(var/datum/bee/B in swarm.bees)
		if(B.spent)
			spent_count++
	TEST_ASSERT(spent_count >= BEE_STING_COUNT_MIN && spent_count <= BEE_STING_COUNT_MAX, "The attack chose [spent_count] stingers, outside the allowed range.")
	TEST_ASSERT(target.getBruteLoss() > 0, "A bee attack dealt no damage.")

/datum/unit_test/beekeeping_spent_worker/start()
	var/mob/living/carbon/human/target = allocate(/mob/living/carbon/human, get_test_turf(1, 0))
	var/mob/living/simple_animal/bee/adminSpawned/single = allocate(/mob/living/simple_animal/bee/adminSpawned, get_test_turf(0, 0))
	var/datum/bee/B = single.bees[1]
	single.target = target
	single.AttackTarget()
	TEST_ASSERT(B.spent, "A stinging worker was not marked spent.")
	var/datum/log/reader = new
	single.examine(reader)
	TEST_ASSERT(findtext(reader.log, "flying weakly"), "A swarm examine does not mention weak stingers.")
	var/brute_after_first = target.getBruteLoss()
	single.AttackTarget()
	TEST_ASSERT_EQUAL(target.getBruteLoss(), brute_after_first, "A spent worker stung again.")
	var/turf/start_turf = get_turf(single)
	B.spent = world.time - BEE_STING_DEATH_DELAY - 1
	single.Life()
	TEST_ASSERT(QDELETED(single), "A spent worker did not die after the delay.")
	TEST_ASSERT_NOTNULL(locate(/obj/effect/decal/cleanable/bee) in start_turf, "A spent worker left no corpse.")

/datum/unit_test/beekeeping_ligneous_stinger/start()
	var/mob/living/carbon/human/target = allocate(/mob/living/carbon/human, get_test_turf(1, 0))
	var/mob/living/simple_animal/bee/adminSpawned_hornet/hornet = allocate(/mob/living/simple_animal/bee/adminSpawned_hornet, get_test_turf(0, 0))
	var/datum/bee/B = hornet.bees[1]
	TEST_ASSERT(B.genome && B.genome.ligneous, "A hornet does not have a ligneous genome.")
	hornet.target = target
	hornet.AttackTarget()
	TEST_ASSERT(!B.spent, "A ligneous hornet was marked spent after stinging.")
	TEST_ASSERT(B in hornet.bees, "A ligneous hornet died after stinging.")

/datum/unit_test/beekeeping_queen_sting/start()
	var/mob/living/carbon/human/target = allocate(/mob/living/carbon/human, get_test_turf(1, 0))
	var/mob/living/simple_animal/bee/adminSpawnedQueen/queen_mob = allocate(/mob/living/simple_animal/bee/adminSpawnedQueen, get_test_turf(0, 0))
	var/datum/bee/queen_bee/B = queen_mob.bees[1]
	queen_mob.target = target
	for(var/i = 1 to 500)
		queen_mob.AttackTarget()
		if(target.getBruteLoss() >= BEE_QUEEN_STING_DAMAGE)
			break
	TEST_ASSERT_EQUAL(target.getBruteLoss(), BEE_QUEEN_STING_DAMAGE, "A queen sting did not deal the barbed damage.")
	TEST_ASSERT(!B.spent, "The queen was marked spent by stinging.")
	TEST_ASSERT(B in queen_mob.bees, "The queen did not survive stinging.")

/datum/unit_test/beekeeping_chill_cuddle/start()
	var/mob/living/carbon/human/human = allocate(/mob/living/carbon/human, get_test_turf(1, 0))
	var/mob/living/simple_animal/bee/chillgun/chill = allocate(/mob/living/simple_animal/bee/chillgun, get_test_turf(0, 0))
	TEST_ASSERT(!chill.bee_species.can_sting(), "Chill bugs can sting.")
	var/cuddled = FALSE
	for(var/i = 1 to 200)
		chill.wander = 0
		chill.Life()
		if(human.reagents.get_reagent_amount(CHILLWAX) >= CHILL_CUDDLE_WAX)
			cuddled = TRUE
			break
	TEST_ASSERT(cuddled, "A chill bug did not cuddle an adjacent human.")
	TEST_ASSERT_EQUAL(human.reagents.get_reagent_amount(CHILLWAX), CHILL_CUDDLE_WAX, "A chill bug cuddle gave the wrong amount of chill wax.")
	TEST_ASSERT_EQUAL(human.getBruteLoss(), 0, "A chill bug cuddle hurt the human.")
	TEST_ASSERT_EQUAL(human.getToxLoss(), 0, "A chill bug cuddle poisoned the human.")
	chill.target = human
	chill.AttackTarget()
	TEST_ASSERT_EQUAL(human.getBruteLoss(), 0, "A chill bug stung the human.")
	TEST_ASSERT_EQUAL(human.getToxLoss(), 0, "A chill bug poisoned the human.")
