/datum/unit_test/autolathe
	abstract_type = /datum/unit_test/autolathe

// A diamond pickaxe is refused by the autolathe, which only takes a few materials,
// and recycled by the protolathe and the ammolathe, which take anything.
/datum/unit_test/autolathe/test_recycling/start()
	var/turf/centre = locate(100, 100, 1) // A powered spot on the station
	var/mob/living/carbon/human/test_subject = allocate(/mob/living/carbon/human, centre)
	var/obj/machinery/r_n_d/fabricator/mechanic_fab/autolathe/autolathe = allocate(/obj/machinery/r_n_d/fabricator/mechanic_fab/autolathe, centre)
	var/obj/machinery/r_n_d/fabricator/mechanic_fab/autolathe/ammolathe/ammolathe = allocate(/obj/machinery/r_n_d/fabricator/mechanic_fab/autolathe/ammolathe, centre)
	var/obj/machinery/r_n_d/fabricator/protolathe/protolathe = allocate(/obj/machinery/r_n_d/fabricator/protolathe, centre)

	var/obj/item/weapon/pickaxe/diamond/test_object = allocate(/obj/item/weapon/pickaxe/diamond, centre)
	TEST_ASSERT(test_subject.put_in_hands(test_object), "the test subject could not pick up the pickaxe")
	autolathe.attackby(test_object, test_subject)
	TEST_ASSERT_EQUAL(test_object.loc, test_subject, "The autolathe took a diamond pickaxe out of the user's hand.")
	TEST_ASSERT_EQUAL(autolathe.materials.getVolume(), 0, "The autolathe gained materials from a diamond pickaxe it should refuse.")

	protolathe.attackby(test_object, test_subject)
	TEST_ASSERT(QDELETED(test_object), "The protolathe did not recycle a diamond pickaxe.")
	TEST_ASSERT(protolathe.materials.getVolume() > 0, "The protolathe recycled a diamond pickaxe but gained no materials.")

	test_object = allocate(/obj/item/weapon/pickaxe/diamond, centre)
	TEST_ASSERT(test_subject.put_in_hands(test_object), "the test subject could not pick up the second pickaxe")
	ammolathe.attackby(test_object, test_subject)
	TEST_ASSERT(QDELETED(test_object), "The ammolathe did not recycle a diamond pickaxe.")
	TEST_ASSERT(ammolathe.materials.getVolume() > 0, "The ammolathe recycled a diamond pickaxe but gained no materials.")
