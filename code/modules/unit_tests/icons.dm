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
	TEST_ASSERT_EQUAL(get_icon_dir_count('icons/mob/AI.dmi', "ai"), 1, "A one-direction 15-frame state was read as having more directions.")
	TEST_ASSERT_EQUAL(get_icon_dir_count('icons/mob/AI.dmi', "ai-fabulous"), 1, "A one-direction 99-frame state was read as having more directions.")
	TEST_ASSERT_EQUAL(get_icon_dir_count('icons/mob/arachnid.dmi', "arachnid"), 4, "A 64 pixel wide four-direction state did not report 4 directions.")
	TEST_ASSERT_EQUAL(get_icon_dir_count('icons/mob/arachnid.dmi', "arachnid_dead"), 1, "A 64 pixel wide one-direction state did not report 1 direction.")
	TEST_ASSERT_EQUAL(get_icon_dir_count('icons/mob/giantmobs.dmi', "queen_s"), 4, "A 64 pixel wide queen state did not report 4 directions.")
	TEST_ASSERT_EQUAL(get_icon_dir_count('icons/mob/animal.dmi', "no_such_state"), 0, "A missing icon state was not reported as unknown.")
	var/mob/living/carbon/human/host = allocate(/mob/living/carbon/human)
	host.update_body()
	host.update_icons()
	TEST_ASSERT_EQUAL(get_icon_dir_count(host.icon, host.icon_state), 4, "A human's generated body icon did not resolve to 4 directions.")

// A diagonal dir on a four-direction state is blank, so flattening has to fall back to south for wide states as well.
/datum/unit_test/icons/flat_icon_wide_mob_diagonal/start()
	var/mob/living/simple_animal/hostile/warriorbug/bug = allocate(/mob/living/simple_animal/hostile/warriorbug)
	bug.dir = SOUTH
	var/icon/south = getFlatIconDeluxe(sort_image_datas(get_content_image_datas(bug)), large_canvas = TRUE)
	bug.dir = NORTHEAST
	var/icon/diagonal = getFlatIconDeluxe(sort_image_datas(get_content_image_datas(bug)), large_canvas = TRUE)
	var/opaque_pixels = 0
	for(var/x in 1 to south.Width())
		for(var/y in 1 to south.Height())
			var/south_pixel = south.GetPixel(x, y)
			TEST_ASSERT_EQUAL(diagonal.GetPixel(x, y), south_pixel, "A wide mob facing a diagonal was not flattened like one facing south (pixel [x],[y]).")
			if(south_pixel)
				opaque_pixels++
	TEST_ASSERT(opaque_pixels, "Flattening a wide mob produced a blank picture.")

// The opaque columns of one row (1 is the bottom) of a frame: list(first, last, width), both 0 when the row is empty.
/datum/unit_test/proc/opaque_columns(icon/frame, row)
	var/first = 0
	var/last = 0
	for(var/x in 1 to frame.Width())
		if(frame.GetPixel(x, row))
			if(!first)
				first = x
			last = x
	return list(first, last, frame.Width())

/datum/unit_test/icons/row_extent/start()
	var/mob/living/simple_animal/corgi/corgi = allocate(/mob/living/simple_animal/corgi)
	var/list/south = opaque_columns(get_icon_frame(corgi.icon, corgi.icon_state, SOUTH), 10)
	TEST_ASSERT_EQUAL(south[1], 11, "The first opaque column of the corgi's south view on row 10 is not 11.")
	TEST_ASSERT_EQUAL(south[2], 23, "The last opaque column of the corgi's south view on row 10 is not 23.")
	TEST_ASSERT_EQUAL(south[3], WORLD_ICON_SIZE, "The width of the corgi's south frame is not a tile.")
	var/list/east = opaque_columns(get_icon_frame(corgi.icon, corgi.icon_state, EAST), 10)
	TEST_ASSERT_EQUAL(east[1], 5, "The first opaque column of the corgi's east view on row 10 is not 5.")
	TEST_ASSERT_EQUAL(east[2], 26, "The last opaque column of the corgi's east view on row 10 is not 26.")
	TEST_ASSERT_EQUAL(opaque_columns(get_icon_frame(corgi.icon, corgi.icon_state, SOUTH), WORLD_ICON_SIZE)[1], 0, "An empty row did not report no opaque column.")
	var/icon/missing = get_icon_frame(corgi.icon, "no_such_state", SOUTH)
	TEST_ASSERT_EQUAL(missing.Width(), WORLD_ICON_SIZE, "A missing state did not fall back to a tile-sized frame.")
	TEST_ASSERT_EQUAL(missing.Height(), WORLD_ICON_SIZE, "A missing state did not fall back to a tile-sized frame.")
