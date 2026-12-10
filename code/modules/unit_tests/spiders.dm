/datum/unit_test/spiders
	abstract_type = /datum/unit_test/spiders

// Silicon and other bloodless mobs are cocooned but do not feed the spider.
/datum/unit_test/spiders/bloodless_cocoon_does_not_feed/start()
	var/turf/centre = locate(100, 100, 1)
	var/mob/living/simple_animal/hostile/giant_spider/nurse/queen_spider/queen = allocate(/mob/living/simple_animal/hostile/giant_spider/nurse/queen_spider, centre)
	var/fed_before = queen.fed

	var/mob/living/silicon/robot/borg = allocate(/mob/living/silicon/robot, centre)
	var/obj/effect/spider/cocoon/borg_cocoon = allocate(/obj/effect/spider/cocoon, centre)
	TEST_ASSERT_EQUAL(queen.can_digest(borg), FALSE, "A spider can digest a cyborg.")
	TEST_ASSERT_EQUAL(queen.cocoon_mob(borg, borg_cocoon), FALSE, "Cocooning a cyborg fed the spider.")
	TEST_ASSERT_EQUAL(borg.loc, borg_cocoon, "The cyborg was not wrapped in the cocoon.")

	// Golems have NO_BLOOD, so they wrap but do not feed.
	var/mob/living/carbon/human/golem = allocate(/mob/living/carbon/human, centre, "Golem")
	var/obj/effect/spider/cocoon/golem_cocoon = allocate(/obj/effect/spider/cocoon, centre)
	TEST_ASSERT_EQUAL(queen.can_digest(golem), FALSE, "A spider can digest a golem.")
	TEST_ASSERT_EQUAL(queen.cocoon_mob(golem, golem_cocoon), FALSE, "Cocooning a golem fed the spider.")
	TEST_ASSERT_EQUAL(golem.loc, golem_cocoon, "The golem was not wrapped in the cocoon.")

	// Mechanical simple animals are not blooded either.
	var/mob/living/simple_animal/hostile/hivebot/hivebot = allocate(/mob/living/simple_animal/hostile/hivebot, centre)
	var/obj/effect/spider/cocoon/hivebot_cocoon = allocate(/obj/effect/spider/cocoon, centre)
	TEST_ASSERT_EQUAL(queen.can_digest(hivebot), FALSE, "A spider can digest a hivebot.")
	TEST_ASSERT_EQUAL(queen.cocoon_mob(hivebot, hivebot_cocoon), FALSE, "Cocooning a hivebot fed the spider.")
	TEST_ASSERT_EQUAL(hivebot.loc, hivebot_cocoon, "The hivebot was not wrapped in the cocoon.")

	// No meat, no viscera.
	var/mob/living/simple_animal/hostile/mining_drone/mining_drone = allocate(/mob/living/simple_animal/hostile/mining_drone, centre)
	TEST_ASSERT_EQUAL(queen.can_digest(mining_drone), FALSE, "A spider can digest a mining drone.")

	TEST_ASSERT_EQUAL(queen.fed, fed_before, "Cocooning bloodless mobs fed the spider.")

// Bloodless flesh still feeds the spider: the enzyme digests meat, not blood.
/datum/unit_test/spiders/bloodless_flesh_cocoon_feeds/start()
	var/turf/centre = locate(100, 100, 1)
	var/mob/living/simple_animal/hostile/giant_spider/nurse/queen_spider/queen = allocate(/mob/living/simple_animal/hostile/giant_spider/nurse/queen_spider, centre)
	var/mob/living/carbon/human/plasmaman = allocate(/mob/living/carbon/human, centre, "Plasmaman")
	var/obj/effect/spider/cocoon/cocoon = allocate(/obj/effect/spider/cocoon, centre)

	var/fed_before = queen.fed
	TEST_ASSERT(plasmaman.species.anatomy_flags & NO_BLOOD, "plasmamen are no longer bloodless, so this test proves nothing")
	TEST_ASSERT_EQUAL(queen.can_digest(plasmaman), TRUE, "A spider cannot digest a plasmaman.")
	TEST_ASSERT_EQUAL(queen.cocoon_mob(plasmaman, cocoon), TRUE, "Cocooning a plasmaman did not feed the spider.")
	TEST_ASSERT_EQUAL(queen.fed, fed_before + 1, "Cocooning a plasmaman did not feed the spider once.")
	TEST_ASSERT_EQUAL(plasmaman.loc, cocoon, "The plasmaman was not wrapped in the cocoon.")

// Organic mobs still feed the spider.
/datum/unit_test/spiders/organic_cocoon_feeds/start()
	var/turf/centre = locate(100, 100, 1)
	var/mob/living/simple_animal/hostile/giant_spider/nurse/queen_spider/queen = allocate(/mob/living/simple_animal/hostile/giant_spider/nurse/queen_spider, centre)
	var/mob/living/carbon/monkey/monkey = allocate(/mob/living/carbon/monkey, centre)
	var/obj/effect/spider/cocoon/cocoon = allocate(/obj/effect/spider/cocoon, centre)

	var/fed_before = queen.fed
	TEST_ASSERT_EQUAL(queen.can_digest(monkey), TRUE, "A spider cannot digest a monkey.")
	TEST_ASSERT_EQUAL(queen.cocoon_mob(monkey, cocoon), TRUE, "Cocooning a monkey did not feed the spider.")
	TEST_ASSERT_EQUAL(queen.fed, fed_before + 1, "Cocooning a monkey did not feed the spider once.")
	TEST_ASSERT_EQUAL(monkey.loc, cocoon, "The monkey was not wrapped in the cocoon.")
