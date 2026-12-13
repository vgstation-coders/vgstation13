// Floors burn and sound like the tile that covers them, not like the type they were built as.
// Each test changes a turf of the test area into the floor it needs. The runner changes it back,
// and rebuilds it if it was left burnt or broken, after the test.

/datum/unit_test/floor_surface
	abstract_type = /datum/unit_test/floor_surface

/datum/unit_test/floor_surface/proc/make_floor(var/floor_type)
	var/turf/T = get_test_centre()
	return T.ChangeTurf(floor_type)

/datum/unit_test/floor_surface/retiling/start()
	var/turf/simulated/floor/F = make_floor(/turf/simulated/floor/wood)
	TEST_ASSERT_EQUAL(F.flammable, TRUE, "A wooden floor does not burn.")
	TEST_ASSERT_EQUAL(F.footstep_sound, sounds_wood, "A wooden floor does not sound like wood.")

	F.make_plating()
	TEST_ASSERT_EQUAL(F.flammable, FALSE, "A wooden floor pried up to its plating still burns.")
	TEST_ASSERT_EQUAL(F.footstep_sound, sounds_floor, "A wooden floor pried up to its plating still sounds like wood.")

	F.make_tiled_floor(allocate(/obj/item/stack/tile/metal, F))
	TEST_ASSERT_EQUAL(F.flammable, FALSE, "Metal tiles laid on the plating of a wooden floor burn.")
	TEST_ASSERT_EQUAL(F.footstep_sound, sounds_floor, "Metal tiles laid on the plating of a wooden floor do not sound like metal.")

	F = make_floor(/turf/simulated/floor)
	F.make_plating()
	F.make_tiled_floor(allocate(/obj/item/stack/tile/carpet, F))
	TEST_ASSERT_EQUAL(F.flammable, TRUE, "Carpet laid on the plating of a metal floor does not burn.")
	TEST_ASSERT_EQUAL(F.footstep_sound, sounds_carpet, "Carpet laid on the plating of a metal floor does not sound like carpet.")
	if(!istype(F.thermal_material, /datum/thermal_material/fabric))
		TEST_FAIL("Carpet laid on a metal floor burns like [F.thermal_material ? F.thermal_material.type : "nothing"] instead of fabric.")

/datum/unit_test/floor_surface/deck/start()
	var/turf/simulated/floor/F = make_floor(/turf/simulated/floor/plating/deck)
	TEST_ASSERT_EQUAL(F.flammable, TRUE, "A bare wooden deck does not burn.")

	F.make_tiled_floor(allocate(/obj/item/stack/tile/metal, F))
	TEST_ASSERT_EQUAL(F.flammable, FALSE, "A wooden deck covered with metal tiles burns.")

	F.make_plating()
	TEST_ASSERT_EQUAL(F.flammable, TRUE, "A wooden deck whose metal tiles were pried up does not burn again.")

/datum/unit_test/floor_surface/fireproof/start()
	var/turf/simulated/floor/F = make_floor(/turf/simulated/floor/wood)
	F.fireproof = TRUE
	F.update_surface()
	TEST_ASSERT_EQUAL(F.flammable, FALSE, "A fireproof wooden floor burns.")

	F.make_plating()
	F.make_tiled_floor(allocate(/obj/item/stack/tile/wood, F))
	TEST_ASSERT_EQUAL(F.flammable, FALSE, "A fireproof floor burns after it was retiled with wood.")

/datum/unit_test/floor_surface/burning/start()
	var/turf/simulated/floor/F = make_floor(/turf/simulated/floor/wood)
	F.on_fire = TRUE
	F.burntime = 10 SECONDS
	F.make_plating()
	TEST_ASSERT_EQUAL(F.on_fire, FALSE, "A burning wooden floor pried up to its plating is still on fire.")
	TEST_ASSERT_EQUAL(F.burntime, 0, "A burning wooden floor pried up to its plating kept its burn time.")

	F.make_tiled_floor(allocate(/obj/item/stack/tile/wood, F))
	TEST_ASSERT_EQUAL(F.flammable, TRUE, "Wood laid on the plating of a burnt wooden floor does not burn.")
	TEST_ASSERT_EQUAL(F.on_fire, FALSE, "Wood laid on the plating of a burning wooden floor is already on fire.")
	TEST_ASSERT_EQUAL(F.thermal_mass, 5, "Wood laid on the plating of a burning wooden floor is not fresh fuel.")

/datum/unit_test/floor_surface/debris/start()
	var/turf/T = get_test_centre()
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human, T)
	user.a_intent = I_HELP
	var/obj/item/tool/crowbar/crowbar = allocate(/obj/item/tool/crowbar, T)

	var/turf/simulated/floor/F = make_floor(/turf/simulated/floor/wood)
	F.burn_tile()
	F.attackby(crowbar, user)
	TEST_ASSERT_EQUAL(F.is_plating(), TRUE, "Prying up a burnt wooden floor did not leave its plating.")
	if(locate(/obj/item/trash/scrap) in F)
		TEST_FAIL("A burnt wooden floor left scraps when pried up.")

	F = make_floor(/turf/simulated/floor)
	F.burn_tile()
	F.attackby(crowbar, user)
	var/obj/item/trash/scrap/scraps = locate() in F
	TEST_ASSERT_NOTNULL(scraps, "A burnt metal floor left no scraps when pried up.")
	TEST_ASSERT_EQUAL(scraps.sheet_material, MAT_IRON, "The scraps of a burnt metal floor are not iron.")
	var/iron = scraps.materials.getAmount(MAT_IRON)
	if(iron < 375 || iron > 628)
		TEST_FAIL("A burnt metal floor left [iron] cm3 of iron scraps, expected 375 to 628.")
