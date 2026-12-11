/datum/unit_test/roulette_revolver/start()

// Records what a shooter is shown, since a mob without a client discards its messages.
/mob/living/carbon/human/unit_test_message_sink
	var/list/shown_messages = list()

/mob/living/carbon/human/unit_test_message_sink/show_message(msg, type, alt, alt_type, mob/speaker, atom/source)
	shown_messages += msg

// The shooter is told which projectile came out of the roulette, as the removed afterattack() override did.
/datum/unit_test/roulette_revolver/shot_names_the_projectile/start()
	var/turf/centre = locate(100, 100, 1)
	var/turf/target = locate(100, 103, 1)
	var/mob/living/carbon/human/unit_test_message_sink/shooter = new(centre)
	var/obj/item/weapon/gun/projectile/roulette_revolver/revolver = new(centre)
	revolver.bullet_type_override = /obj/item/projectile/bullet/weakbullet
	var/obj/item/projectile/bullet/weakbullet/sample = new(centre)

	assert_eq(revolver.Fire(target, shooter), TRUE)
	assert_eq(revolver.shots_left, initial(revolver.shots_left) - 1)

	var/expected = "You fire \a [sample.name] from your [revolver.name]!"
	var/found = FALSE
	for(var/msg in shooter.shown_messages)
		if(findtext(msg, expected))
			found = TRUE
	assert_eq(found, TRUE)

	qdel(sample)
	qdel(revolver)
	qdel(shooter)

// Dual-wielded roulettes both fire and stay wielded, instead of clicking once and breaking apart.
/datum/unit_test/roulette_revolver/akimbo_pair_fires/start()
	var/turf/centre = locate(100, 100, 1)
	var/turf/target = locate(100, 103, 1)
	var/mob/living/carbon/human/shooter = new(centre)
	var/obj/item/weapon/gun/projectile/roulette_revolver/left = new(centre)
	var/obj/item/weapon/gun/projectile/roulette_revolver/right = new(centre)
	left.bullet_type_override = /obj/item/projectile/bullet/weakbullet
	right.bullet_type_override = /obj/item/projectile/bullet/weakbullet
	var/obj/item/weapon/gun/akimbo/pair = new(centre, left, right)
	shooter.put_in_hands(pair)

	pair.Fire(target, shooter)

	assert_eq(pair.broken, FALSE)
	assert_eq(left.shots_left, initial(left.shots_left) - 1)
	assert_eq(right.shots_left, initial(right.shots_left) - 1)

	qdel(pair)
	qdel(left)
	qdel(right)
	qdel(shooter)

// A shot is spent when it is chambered, once, and an empty or over-drawn cylinder chambers nothing.
/datum/unit_test/roulette_revolver/chambering_spends_a_shot/start()
	var/obj/item/weapon/gun/projectile/roulette_revolver/revolver = new(locate(100, 100, 1))
	revolver.bullet_type_override = /obj/item/projectile/bullet/weakbullet

	assert_eq(revolver.can_discharge(), TRUE)
	assert_eq(revolver.process_chambered(), TRUE)
	assert_eq(revolver.shots_left, initial(revolver.shots_left) - 1)
	assert_eq(revolver.process_chambered(), TRUE)
	assert_eq(revolver.shots_left, initial(revolver.shots_left) - 1)

	QDEL_NULL(revolver.in_chamber)
	revolver.shots_left = 0
	assert_eq(revolver.can_discharge(), FALSE)
	assert_eq(revolver.process_chambered(), FALSE)
	revolver.shots_left = -1
	assert_eq(revolver.can_discharge(), FALSE)
	assert_eq(revolver.process_chambered(), FALSE)
	assert_eq(revolver.in_chamber, null)

	qdel(revolver)

// On harm intent an adjacent mob gets shot point blank, not pistol-whipped.
/datum/unit_test/roulette_revolver/shoots_adjacent_mob/start()
	var/turf/centre = locate(100, 100, 1)
	var/mob/living/carbon/human/shooter = new(centre)
	var/mob/living/carbon/human/victim = new(locate(100, 101, 1))
	var/obj/item/weapon/gun/projectile/roulette_revolver/revolver = new(centre)
	revolver.bullet_type_override = /obj/item/projectile/bullet/weakbullet
	shooter.put_in_hands(revolver)
	shooter.a_intent = I_HURT

	revolver.attack(victim, shooter)

	assert_eq(revolver.shots_left, initial(revolver.shots_left) - 1)
	assert_eq(revolver.in_chamber, null)

	qdel(revolver)
	qdel(victim)
	qdel(shooter)
