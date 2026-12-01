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
