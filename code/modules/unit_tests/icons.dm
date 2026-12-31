// Tests that make sure items have valid sprites.
// If this test fails then you broke some sprite. Shame on you

/datum/unit_test/icons
	abstract_type = /datum/unit_test/icons

/datum/unit_test/icons/food/start()
	// basically every food item except those who have a special icon handling. We don't test those
	var/types = subtypesof(/obj/item/weapon/reagent_containers/food/snacks) - typesof(/obj/item/weapon/reagent_containers/food/snacks/multispawner)
	types -= typesof(/obj/item/weapon/reagent_containers/food/snacks/customizable)
	types -= /obj/item/weapon/reagent_containers/food/snacks/sliceable
	types -= /obj/item/weapon/reagent_containers/food/snacks/sliceable/pizza
	types -= /obj/item/weapon/reagent_containers/food/snacks/snackbar/nutriment
	types -= /obj/item/weapon/reagent_containers/food/snacks/sushi
	types -= /obj/item/weapon/reagent_containers/food/snacks/meat/animal/grue //because of meat recoloring
	for(var/type in types)
		var/obj/item/weapon/reagent_containers/food/snacks/food = allocate(type)
		if(!has_icon(food.icon, food.icon_state))
			TEST_FAIL("FAILED FOR [type] :: \"[food.name]\" with icon state: \"[food.icon_state]\"")
		qdel(food) // Thousands of them: don't keep them all until the test ends

/datum/unit_test/icons/seeds/start()
	// basically every seed packet
	var/types = subtypesof(/obj/item/seeds)
	for(var/type in types)
		var/obj/item/seeds/seed = allocate(type)
		if(!has_icon(seed.icon, seed.icon_state))
			TEST_FAIL("FAILED FOR [type] :: \"[seed.name]\" with icon: \"[seed.icon]\" and icon_state: \"[seed.icon_state]\"")
		qdel(seed)

/datum/unit_test/icons/dir_count/start()
	TEST_ASSERT_EQUAL(get_icon_dir_count('icons/obj/storage/storage.dmi', "crate"), 1, "A one-direction state did not report 1 direction.")
	TEST_ASSERT_EQUAL(get_icon_dir_count('icons/mob/slimes.dmi', "grey baby slime"), 1, "A one-direction animated state did not report 1 direction.")
	TEST_ASSERT_EQUAL(get_icon_dir_count('icons/effects/alert.dmi', "red"), 1, "A one-direction four-frame state was mistaken for a four-direction state.")
	TEST_ASSERT_EQUAL(get_icon_dir_count('icons/mob/animal.dmi', "corgi"), 4, "A four-direction state did not report 4 directions.")
	TEST_ASSERT_EQUAL(get_icon_dir_count('icons/mob/monkey.dmi', "monkey1"), 4, "A four-direction mob state did not report 4 directions.")
	TEST_ASSERT_EQUAL(get_icon_dir_count('icons/biocraps.dmi', "livingflesh"), 4, "A four-direction animated state did not report 4 directions.")
	TEST_ASSERT_EQUAL(get_icon_dir_count('icons/effects/beam.dmi', "1-full"), 8, "An eight-direction state did not report 8 directions.")
	TEST_ASSERT_EQUAL(get_icon_dir_count('icons/effects/covershield.dmi', "shield0"), 8, "An eight-direction animated state did not report 8 directions.")
	TEST_ASSERT_EQUAL(get_icon_dir_count('icons/2x2.3d.dmi', "large_engine front"), 0, "A non-32px state was not reported as unknown.")
	TEST_ASSERT_EQUAL(get_icon_dir_count('icons/mob/animal.dmi', "no_such_state"), 0, "A missing icon state was not reported as unknown.")
	var/mob/living/carbon/human/host = allocate(/mob/living/carbon/human)
	host.update_body()
	host.update_icons()
	TEST_ASSERT_EQUAL(get_icon_dir_count(host.icon, host.icon_state), 4, "A human's generated body icon did not resolve to 4 directions.")
