// Floors burn and sound like the tile that covers them, not like the type they were built as.

#define FLOOR_SURFACE_TEST_LOC locate(108, 100, 1) // An empty spot in the test map's bar

/datum/unit_test/floor_surface/start()
	return

/datum/unit_test/floor_surface/Destroy()
	var/turf/T = FLOOR_SURFACE_TEST_LOC
	for(var/atom/movable/AM in T)
		qdel(AM)
	T.ChangeTurf(/turf/simulated/floor)
	..()

/datum/unit_test/floor_surface/proc/make_floor(var/floor_type)
	var/turf/T = FLOOR_SURFACE_TEST_LOC
	return T.ChangeTurf(floor_type)

/datum/unit_test/floor_surface/retiling/start()
	var/turf/simulated/floor/F = make_floor(/turf/simulated/floor/wood)
	assert_eq(F.flammable, TRUE)
	assert_eq(F.footstep_sound, sounds_wood)

	F.make_plating()
	assert_eq(F.flammable, FALSE)
	assert_eq(F.footstep_sound, sounds_floor)

	F.make_tiled_floor(new /obj/item/stack/tile/metal(F))
	assert_eq(F.flammable, FALSE)
	assert_eq(F.footstep_sound, sounds_floor)

	F = make_floor(/turf/simulated/floor)
	F.make_plating()
	F.make_tiled_floor(new /obj/item/stack/tile/carpet(F))
	assert_eq(F.flammable, TRUE)
	assert_eq(F.footstep_sound, sounds_carpet)
	if(!istype(F.thermal_material, /datum/thermal_material/fabric))
		fail("Carpet laid on a metal floor burns like [F.thermal_material ? F.thermal_material.type : "nothing"] instead of fabric.")

/datum/unit_test/floor_surface/deck/start()
	var/turf/simulated/floor/F = make_floor(/turf/simulated/floor/plating/deck)
	assert_eq(F.flammable, TRUE)

	F.make_tiled_floor(new /obj/item/stack/tile/metal(F))
	assert_eq(F.flammable, FALSE)

	F.make_plating()
	assert_eq(F.flammable, TRUE)

/datum/unit_test/floor_surface/fireproof/start()
	var/turf/simulated/floor/F = make_floor(/turf/simulated/floor/wood)
	F.fireproof = TRUE
	F.update_surface()
	assert_eq(F.flammable, FALSE)

	F.make_plating()
	F.make_tiled_floor(new /obj/item/stack/tile/wood(F))
	assert_eq(F.flammable, FALSE)

/datum/unit_test/floor_surface/burning/start()
	var/turf/simulated/floor/F = make_floor(/turf/simulated/floor/wood)
	F.on_fire = TRUE
	F.burntime = 10 SECONDS
	F.make_plating()
	assert_eq(F.on_fire, FALSE)
	assert_eq(F.burntime, 0)

	F.make_tiled_floor(new /obj/item/stack/tile/wood(F))
	assert_eq(F.flammable, TRUE)
	assert_eq(F.on_fire, FALSE)
	assert_eq(F.thermal_mass, 5)

/datum/unit_test/floor_surface/debris/start()
	var/mob/living/carbon/human/user = new(FLOOR_SURFACE_TEST_LOC)
	user.a_intent = I_HELP
	var/obj/item/tool/crowbar/crowbar = new(FLOOR_SURFACE_TEST_LOC)

	var/turf/simulated/floor/F = make_floor(/turf/simulated/floor/wood)
	F.burn_tile()
	F.attackby(crowbar, user)
	assert_eq(F.is_plating(), TRUE)
	if(locate(/obj/item/trash/scrap) in F)
		fail("A burnt wooden floor left scraps when pried up.")

	F = make_floor(/turf/simulated/floor)
	F.burn_tile()
	F.attackby(crowbar, user)
	var/obj/item/trash/scrap/scraps = locate() in F
	if(!scraps)
		fail("A burnt metal floor left no scraps when pried up.")
		return
	assert_eq(scraps.sheet_material, MAT_IRON)
	var/iron = scraps.materials.getAmount(MAT_IRON)
	if(iron < 375 || iron > 628)
		fail("A burnt metal floor left [iron] cm3 of iron scraps, expected 375 to 628.")

#undef FLOOR_SURFACE_TEST_LOC
