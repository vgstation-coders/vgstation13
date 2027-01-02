/datum/unit_test/beekeeping_water_wet/start()
	var/mob/living/carbon/human/target = allocate(/mob/living/carbon/human, get_test_turf(3, 0))
	// A lone bee can't split, and the swarm it would split into leaves the test area from this corner and outlives the test.
	var/mob/living/simple_animal/bee/adminSpawned/swarm = allocate(/mob/living/simple_animal/bee/adminSpawned, get_test_turf(0, 0))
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
		chill.wander = FALSE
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

/datum/unit_test/beekeeping_chillgun_hit/start()
	var/mob/living/carbon/human/target = allocate(/mob/living/carbon/human, get_test_turf(1, 0))
	var/obj/item/projectile/bullet/beegun/chillbug/projectile = allocate(/obj/item/projectile/bullet/beegun/chillbug, get_test_turf(0, 0))
	projectile.to_bump(target)
	TEST_ASSERT_EQUAL(target.reagents.get_reagent_amount(CHILLWAX), CHILL_CUDDLE_WAX, "A chillgun hit did not deliver chill wax.")
	TEST_ASSERT_EQUAL(target.getBruteLoss(), 0, "A chillgun hit hurt the target.")
	TEST_ASSERT_EQUAL(target.getToxLoss(), 0, "A chillgun hit poisoned the target.")

/datum/unit_test/beekeeping_wet_merge/start()
	var/mob/living/simple_animal/bee/adminSpawned/dry = allocate(/mob/living/simple_animal/bee/adminSpawned, get_test_turf(0, 0))
	var/mob/living/simple_animal/bee/adminSpawned/wet = allocate(/mob/living/simple_animal/bee/adminSpawned, get_test_turf(1, 0))
	wet.get_wet()
	dry.MergeSwarms(wet)
	TEST_ASSERT(!QDELETED(wet), "A wet swarm was merged into a dry swarm.")
	TEST_ASSERT_EQUAL(dry.bees.len, 1, "A wet swarm added bees to a dry swarm.")
	TEST_ASSERT_EQUAL(wet.bees.len, 1, "A wet swarm lost bees while merging.")
	var/mob/living/simple_animal/bee/adminSpawned/dry_other = allocate(/mob/living/simple_animal/bee/adminSpawned, get_test_turf(2, 0))
	wet.MergeSwarms(dry_other)
	TEST_ASSERT(!QDELETED(dry_other), "A dry swarm was merged into a wet swarm.")
	TEST_ASSERT_EQUAL(wet.bees.len, 1, "A wet swarm absorbed bees.")
	TEST_ASSERT_EQUAL(dry_other.bees.len, 1, "A dry swarm lost bees to a wet swarm.")
	dry.MergeSwarms(dry_other)
	TEST_ASSERT(QDELETED(dry_other), "Two dry swarms did not merge.")
	TEST_ASSERT_EQUAL(dry.bees.len, 2, "Two dry swarms merged to the wrong size.")

/datum/unit_test/beekeeping_campfire_sidestep/start()
	var/mob/living/carbon/human/target = allocate(/mob/living/carbon/human, get_test_turf(5, 3))
	var/mob/living/simple_animal/bee/adminSpawned/bee = allocate(/mob/living/simple_animal/bee/adminSpawned, get_test_turf(3, 3))
	var/obj/machinery/space_heater/campfire/fire = allocate(/obj/machinery/space_heater/campfire, get_test_turf(4, 3))
	fire.on = TRUE
	var/obj/machinery/space_heater/campfire/fire_ne = allocate(/obj/machinery/space_heater/campfire, get_test_turf(4, 4))
	fire_ne.on = TRUE
	var/obj/machinery/space_heater/campfire/fire_se = allocate(/obj/machinery/space_heater/campfire, get_test_turf(4, 2))
	fire_se.on = TRUE
	var/turf/start_turf = get_turf(bee)
	var/start_dist = get_dist(start_turf, get_turf(target))
	bee.move_towards(target)
	var/turf/after_turf = get_turf(bee)
	TEST_ASSERT(after_turf != start_turf, "A bee blocked by a campfire failed to sidestep.")
	TEST_ASSERT_EQUAL(get_dist(after_turf, get_turf(target)), start_dist, "A sidestep changed the bee's distance to its target.")
	TEST_ASSERT(!bee.turf_has_lit_campfire(after_turf), "A sidestep landed on a lit campfire.")

/datum/unit_test/beekeeping_campfire_stove/start()
	var/obj/machinery/apiary/hive = allocate(/obj/machinery/apiary, get_test_turf(0, 0))
	hive.species = bees_species[BEESPECIES_NORMAL]
	var/obj/machinery/space_heater/campfire/stove/stove = allocate(/obj/machinery/space_heater/campfire/stove, get_test_turf(1, 0))
	TEST_ASSERT(!stove.is_lit(), "An unlit stove counted as lit.")
	stove.on = TRUE
	TEST_ASSERT(stove.is_lit(), "A lit stove did not count as lit.")
	TEST_ASSERT(hive.campfire_calms(), "A lit stove in range did not calm the hive.")
	var/obj/machinery/space_heater/campfire/stove/fireplace/fireplace = allocate(/obj/machinery/space_heater/campfire/stove/fireplace, get_test_turf(3, 0))
	TEST_ASSERT(!fireplace.is_lit(), "An unlit fireplace counted as lit.")
	fireplace.on = TRUE
	TEST_ASSERT(fireplace.is_lit(), "A lit fireplace did not count as lit.")
	var/obj/machinery/space_heater/campfire/campfire = allocate(/obj/machinery/space_heater/campfire, get_test_turf(4, 2))
	campfire.cell.charge = 0
	campfire.on = TRUE
	TEST_ASSERT(!campfire.is_lit(), "A campfire with no fuel counted as lit.")
	campfire.cell.charge = campfire.cell.maxcharge
	TEST_ASSERT(campfire.is_lit(), "A burning campfire did not count as lit.")
	campfire.on = FALSE
	TEST_ASSERT(!campfire.is_lit(), "An extinguished campfire counted as lit.")

/datum/unit_test/beekeeping_campfire_process/start()
	var/obj/machinery/apiary/hive = allocate(/obj/machinery/apiary, get_test_turf(0, 0))
	hive.species = bees_species[BEESPECIES_NORMAL]
	var/datum/seed/genome = beekeeping_test_genome()
	genome.lifespan = 0
	hive.set_genome(genome)
	hive.wild = APIARY_WILDERNESS_DANGER
	hive.queen_bees_inside = 1
	hive.worker_bees_inside = 10
	var/obj/machinery/space_heater/campfire/fire = allocate(/obj/machinery/space_heater/campfire, get_test_turf(2, 0))
	fire.on = TRUE
	hive.lastcycle = world.time - hive.cycledelay - 1
	hive.process()
	TEST_ASSERT_EQUAL(hive.bees_outside_hive.len, 1, "The apiary did not send out a bee.")
	var/datum/bee/B = hive.bees_outside_hive[1]
	TEST_ASSERT_NOTNULL(B.mob, "The apiary sent out a bee with no swarm.")
	TEST_ASSERT(B.intent != BEE_OUT_FOR_ENEMIES, "A lit campfire did not stop the apiary from angering a wild bee.")
	TEST_ASSERT(B.mob.intent != BEE_OUT_FOR_ENEMIES, "A lit campfire did not stop the apiary from sending out an angry swarm.")
	hive.wild = 0
	hive.toxic = 100
	hive.worker_bees_inside = 10
	hive.lastcycle = world.time - hive.cycledelay - 1
	hive.process()
	TEST_ASSERT_EQUAL(hive.bees_outside_hive.len, 2, "The apiary did not send out a toxic bee.")
	var/datum/bee/B_toxic = hive.bees_outside_hive[2]
	TEST_ASSERT(B_toxic.intent != BEE_OUT_FOR_ENEMIES, "A lit campfire did not stop the apiary from angering a toxic bee.")
	TEST_ASSERT_NOTNULL(B_toxic.mob, "The toxic bee has no swarm.")
	fire.on = FALSE
	hive.wild = APIARY_WILDERNESS_DANGER
	hive.worker_bees_inside = 10
	hive.lastcycle = world.time - hive.cycledelay - 1
	hive.process()
	TEST_ASSERT_EQUAL(hive.bees_outside_hive.len, 3, "The apiary did not send out a third bee.")
	var/datum/bee/B_angry = hive.bees_outside_hive[3]
	TEST_ASSERT_EQUAL(B_angry.intent, BEE_OUT_FOR_ENEMIES, "An unlit campfire still suppressed the apiary's wild bees.")
	TEST_ASSERT_NOTNULL(B_angry.mob, "The third bee has no swarm.")

/datum/unit_test/beekeeping_campfire_wild_process/start()
	var/obj/machinery/apiary/wild/angry/hive = allocate(/obj/machinery/apiary/wild/angry, get_test_turf(0, 0))
	hive.genome.lifespan = 0
	var/obj/machinery/space_heater/campfire/fire = allocate(/obj/machinery/space_heater/campfire, get_test_turf(2, 0))
	fire.on = TRUE
	hive.worker_bees_inside = 20
	hive.lastcycle = world.time - hive.cycledelay - 1
	hive.process()
	TEST_ASSERT_EQUAL(hive.bees_outside_hive.len, 0, "A lit campfire did not stop the wild hive from sending bees out.")
	TEST_ASSERT_EQUAL(hive.worker_bees_inside, 20, "A lit campfire let a wild hive worker leave the hive.")
	fire.on = FALSE
	hive.worker_bees_inside = 20
	hive.lastcycle = world.time - hive.cycledelay - 1
	hive.process()
	TEST_ASSERT_EQUAL(hive.bees_outside_hive.len, 1, "The wild hive did not send out a bee beside an unlit campfire.")
	var/datum/bee/B_angry = hive.bees_outside_hive[1]
	TEST_ASSERT_EQUAL(B_angry.intent, BEE_OUT_FOR_ENEMIES, "An unlit campfire still suppressed the wild hive's anger.")
	TEST_ASSERT_NOTNULL(B_angry.mob, "The wild bee has no swarm.")

/datum/unit_test/beekeeping_campfire_reanger/start()
	var/obj/machinery/apiary/hive = allocate(/obj/machinery/apiary, get_test_turf(0, 0))
	hive.species = bees_species[BEESPECIES_NORMAL]
	var/obj/machinery/space_heater/campfire/fire = allocate(/obj/machinery/space_heater/campfire, get_test_turf(0, 1))
	fire.on = TRUE
	var/mob/living/simple_animal/bee/adminSpawned/bee = allocate(/mob/living/simple_animal/bee/adminSpawned, get_test_turf(2, 0))
	var/datum/bee/B = bee.bees[1]
	B.wild = TRUE
	B.home = hive
	bee.home = hive
	bee.mood_change(BEE_OUT_FOR_ENEMIES)
	bee.calming()
	bee.calmed = 1
	bee.Life()
	TEST_ASSERT(bee.intent != BEE_OUT_FOR_ENEMIES, "A wild bee re-angered beside a lit campfire.")
	TEST_ASSERT(B.intent != BEE_OUT_FOR_ENEMIES, "A wild bee datum re-angered beside a lit campfire.")
	TEST_ASSERT_NULL(bee.target, "A wild bee kept a target beside a lit campfire.")
	fire.on = FALSE
	bee.calmed = 1
	bee.Life()
	TEST_ASSERT_EQUAL(bee.intent, BEE_OUT_FOR_ENEMIES, "A wild bee did not re-anger beside an unlit campfire.")
	TEST_ASSERT_EQUAL(B.intent, BEE_OUT_FOR_ENEMIES, "A wild bee datum did not re-anger beside an unlit campfire.")

/datum/unit_test/beekeeping_campfire_net/start()
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human, get_test_turf(0, 0))
	var/obj/machinery/apiary/hive = allocate(/obj/machinery/apiary, get_test_turf(1, 0))
	hive.species = bees_species[BEESPECIES_NORMAL]
	var/obj/machinery/space_heater/campfire/fire = allocate(/obj/machinery/space_heater/campfire, get_test_turf(2, 0))
	fire.on = TRUE
	var/mob/living/simple_animal/bee/adminSpawnedSwarm/swarm = allocate(/mob/living/simple_animal/bee/adminSpawnedSwarm, get_test_turf(3, 0))
	swarm.home = hive
	for(var/datum/bee/B in swarm.bees)
		B.home = hive
	var/obj/item/weapon/bee_net/net = allocate(/obj/item/weapon/bee_net)
	net.afterattack(swarm, user, TRUE)
	TEST_ASSERT(swarm.intent != BEE_OUT_FOR_ENEMIES, "A failed net swing angered a hive swarm beside a lit campfire.")
	TEST_ASSERT_NULL(swarm.target, "A failed net swing gave a hive swarm a target beside a lit campfire.")
	fire.on = FALSE
	net.afterattack(swarm, user, TRUE)
	TEST_ASSERT_EQUAL(swarm.intent, BEE_OUT_FOR_ENEMIES, "An unlit campfire still suppressed a failed net swing.")
	TEST_ASSERT_EQUAL(swarm.target, user, "A failed net swing did not target the swinger beside an unlit campfire.")

/datum/unit_test/beekeeping_chill_attack_cooldown/start()
	var/mob/living/carbon/human/target = allocate(/mob/living/carbon/human, get_test_turf(1, 0))
	var/mob/living/simple_animal/bee/chillgun/chill = allocate(/mob/living/simple_animal/bee/chillgun, get_test_turf(0, 0))
	chill.target = target
	chill.AttackTarget()
	chill.AttackTarget()
	TEST_ASSERT_EQUAL(target.reagents.get_reagent_amount(CHILLWAX), CHILL_CUDDLE_WAX, "Two non-forced chill attacks delivered more than one cuddle.")
	chill.AttackTarget(TRUE)
	TEST_ASSERT_EQUAL(target.reagents.get_reagent_amount(CHILLWAX), CHILL_CUDDLE_WAX * 2, "A forced chill hit did not cuddle while cooling down.")
