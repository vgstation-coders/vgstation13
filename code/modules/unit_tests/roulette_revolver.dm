/datum/unit_test/roulette_revolver
	abstract_type = /datum/unit_test/roulette_revolver

// Records what a shooter is shown, since a mob without a client discards its messages.
/mob/living/carbon/human/unit_test_message_sink
	var/list/shown_messages = list()

/mob/living/carbon/human/unit_test_message_sink/show_message(msg, type, alt, alt_type, mob/speaker, atom/source)
	shown_messages += msg

// The shooter is told which projectile came out of the roulette, as the removed afterattack() override did.
/datum/unit_test/roulette_revolver/shot_names_the_projectile/start()
	var/turf/centre = locate(100, 100, 1)
	var/turf/target = locate(100, 103, 1)
	var/mob/living/carbon/human/unit_test_message_sink/shooter = allocate(/mob/living/carbon/human/unit_test_message_sink, centre)
	var/obj/item/weapon/gun/projectile/roulette_revolver/revolver = allocate(/obj/item/weapon/gun/projectile/roulette_revolver, centre)
	revolver.bullet_type_override = /obj/item/projectile/bullet/weakbullet
	var/obj/item/projectile/bullet/weakbullet/sample = allocate(/obj/item/projectile/bullet/weakbullet, centre)

	TEST_ASSERT_EQUAL(revolver.Fire(target, shooter), TRUE, "The roulette revolver did not fire.")
	TEST_ASSERT_EQUAL(revolver.shots_left, initial(revolver.shots_left) - 1, "Firing did not spend exactly one shot.")

	var/expected = "You fire \a [sample.name] from your [revolver.name]!"
	var/found = FALSE
	for(var/msg in shooter.shown_messages)
		if(findtext(msg, expected))
			found = TRUE
	TEST_ASSERT(found, "the shooter was not told \"[expected]\"")

// Dual-wielded roulettes both fire and stay wielded, instead of clicking once and breaking apart.
/datum/unit_test/roulette_revolver/akimbo_pair_fires/start()
	var/turf/centre = locate(100, 100, 1)
	var/turf/target = locate(100, 103, 1)
	var/mob/living/carbon/human/shooter = allocate(/mob/living/carbon/human, centre)
	var/obj/item/weapon/gun/projectile/roulette_revolver/left = allocate(/obj/item/weapon/gun/projectile/roulette_revolver, centre)
	var/obj/item/weapon/gun/projectile/roulette_revolver/right = allocate(/obj/item/weapon/gun/projectile/roulette_revolver, centre)
	left.bullet_type_override = /obj/item/projectile/bullet/weakbullet
	right.bullet_type_override = /obj/item/projectile/bullet/weakbullet
	var/obj/item/weapon/gun/akimbo/pair = allocate(/obj/item/weapon/gun/akimbo, centre, left, right)
	shooter.put_in_hands(pair)

	pair.Fire(target, shooter)

	TEST_ASSERT_EQUAL(pair.broken, FALSE, "Firing a pair of roulette revolvers broke the pair apart.")
	TEST_ASSERT_EQUAL(left.shots_left, initial(left.shots_left) - 1, "The left roulette revolver of the pair did not fire once.")
	TEST_ASSERT_EQUAL(right.shots_left, initial(right.shots_left) - 1, "The right roulette revolver of the pair did not fire once.")

// A shot is spent when it is chambered, once, and an empty or over-drawn cylinder chambers nothing.
/datum/unit_test/roulette_revolver/chambering_spends_a_shot/start()
	var/obj/item/weapon/gun/projectile/roulette_revolver/revolver = allocate(/obj/item/weapon/gun/projectile/roulette_revolver, locate(100, 100, 1))
	revolver.bullet_type_override = /obj/item/projectile/bullet/weakbullet

	TEST_ASSERT_EQUAL(revolver.can_discharge(), TRUE, "A loaded roulette revolver cannot discharge.")
	TEST_ASSERT_EQUAL(revolver.process_chambered(), TRUE, "A loaded roulette revolver did not chamber a shot.")
	TEST_ASSERT_EQUAL(revolver.shots_left, initial(revolver.shots_left) - 1, "Chambering did not spend exactly one shot.")
	TEST_ASSERT_EQUAL(revolver.process_chambered(), TRUE, "A roulette revolver with a chambered shot reported nothing chambered.")
	TEST_ASSERT_EQUAL(revolver.shots_left, initial(revolver.shots_left) - 1, "Checking an already chambered shot spent another one.")

	QDEL_NULL(revolver.in_chamber)
	revolver.shots_left = 0
	TEST_ASSERT_EQUAL(revolver.can_discharge(), FALSE, "An empty roulette revolver can discharge.")
	TEST_ASSERT_EQUAL(revolver.process_chambered(), FALSE, "An empty roulette revolver chambered a shot.")
	revolver.shots_left = -1
	TEST_ASSERT_EQUAL(revolver.can_discharge(), FALSE, "An over-drawn roulette revolver can discharge.")
	TEST_ASSERT_EQUAL(revolver.process_chambered(), FALSE, "An over-drawn roulette revolver chambered a shot.")
	TEST_ASSERT_NULL(revolver.in_chamber, "an empty roulette revolver has a shot in the chamber")

// On harm intent an adjacent mob gets shot point blank, not pistol-whipped.
/datum/unit_test/roulette_revolver/shoots_adjacent_mob/start()
	var/turf/centre = locate(100, 100, 1)
	var/mob/living/carbon/human/shooter = allocate(/mob/living/carbon/human, centre)
	var/mob/living/carbon/human/victim = allocate(/mob/living/carbon/human, locate(100, 101, 1))
	var/obj/item/weapon/gun/projectile/roulette_revolver/revolver = allocate(/obj/item/weapon/gun/projectile/roulette_revolver, centre)
	revolver.bullet_type_override = /obj/item/projectile/bullet/weakbullet
	shooter.put_in_hands(revolver)
	shooter.a_intent = I_HURT

	revolver.attack(victim, shooter)

	TEST_ASSERT_EQUAL(revolver.shots_left, initial(revolver.shots_left) - 1, "Attacking an adjacent mob on harm intent did not fire a shot.")
	TEST_ASSERT_NULL(revolver.in_chamber, "the shot fired at an adjacent mob is still in the chamber")
