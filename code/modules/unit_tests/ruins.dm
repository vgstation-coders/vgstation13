/datum/unit_test/ruins
	abstract_type = /datum/unit_test/ruins
	uses_test_area = FALSE

// An empty level that passes for a planet with the given base turf
/datum/unit_test/ruins/proc/make_planet(size, base_turf)
	var/datum/virtual_z/vz = map.addVLevel(size)
	var/datum/planet_type/P = new
	P.default_baseturf = base_turf
	P.v = vz
	vz.planet = P
	return vz

// Every placed ruin has areas of its own, so the base turf and vLevel set for one planet don't change the ruins of another.
/datum/unit_test/ruins/own_areas/start()
	var/list/planets = list(
		make_planet(40, /turf/unsimulated/floor/planetary/grass),
		make_planet(40, /turf/unsimulated/floor/planetary/concrete)
	)
	var/list/ruin_areas = list()
	for(var/datum/virtual_z/vz in planets)
		var/list/result = vz.place_ruin(new /datum/map_element/ruin/crashed_tractor)
		TEST_ASSERT(result, "The ruin wasn't placed")
		var/area/exposed_ruin/A = locate() in result["objects"]
		TEST_ASSERT(A, "The ruin has no area")
		if(!(locate(/obj/effect/decal/mecha_wreckage/vehicle/tractor) in A))
			TEST_FAIL("The ruin's tractor isn't in its area")
		ruin_areas += A

	TEST_ASSERT_NOTEQUAL(ruin_areas[1], ruin_areas[2], "Two ruins share an area")
	for(var/i in 1 to 2)
		var/datum/virtual_z/vz = planets[i]
		var/area/A = ruin_areas[i]
		TEST_ASSERT_EQUAL(A.v, vz, "Ruin [i]'s area is on another planet's vLevel")
		TEST_ASSERT_EQUAL(A.base_turf_type, vz.planet.default_baseturf, "Ruin [i]'s area has another planet's base turf")
		if(!(A in vz.areas))
			TEST_FAIL("Ruin [i]'s area isn't registered on its vLevel")

// A ruin that doesn't fit is skipped without a runtime, and a story ruin that was never placed isn't remembered.
/datum/unit_test/ruins/too_big/start()
	var/datum/virtual_z/vz = make_planet(12, /turf/unsimulated/floor/planetary/grass)
	TEST_ASSERT_NULL(vz.place_ruin(new /datum/map_element/ruin/crashed_tractor), "A ruin was placed on a level it doesn't fit on")
	vz.place_story_ruins()
	TEST_ASSERT_NULL(vz.placed_ruin, "The level remembers a story ruin that wasn't placed")

// The story of one ruin (its loot, its disease, its author) mustn't leak into another ruin with the same theme.
/datum/unit_test/ruins/own_story/start()
	var/datum/story_theme/first = get_compatible_story_theme(STORY_NT)
	var/datum/story_theme/second = get_compatible_story_theme(STORY_NT)
	TEST_ASSERT_EQUAL(first.type, second.type, "Expected one Nanotrasen theme")
	TEST_ASSERT_NOTEQUAL(first, second, "Two ruins share a story theme")

// The fast food joint's robots mind the kitchen and dining room of their own ruin.
/datum/unit_test/ruins/cookbot_territory
	uses_test_area = TRUE

/datum/unit_test/ruins/cookbot_territory/start()
	// Two restaurants. The robot belongs to the one that locate() doesn't find.
	var/list/kitchens = list(new /area/vault/fastfood/kitchen, new /area/vault/fastfood/kitchen)
	var/list/dining_rooms = list(new /area/vault/fastfood/dining, new /area/vault/fastfood/dining)
	kitchens -= locate(/area/vault/fastfood/kitchen)
	dining_rooms -= locate(/area/vault/fastfood/dining)
	var/area/kitchen = kitchens[1]
	var/area/dining = dining_rooms[1]
	var/mob/living/simple_animal/hostile/retaliate/cookbot/waiter/W = allocate(/mob/living/simple_animal/hostile/retaliate/cookbot/waiter)
	W.spawned_by_map_element(null, list(kitchen, dining, W))
	var/list/expected = list(
		/datum/component/ai/area_territorial/signal/door = kitchen,
		/datum/component/ai/area_territorial/say/fastfood/intruder = kitchen,
		/datum/component/ai/area_territorial/say/fastfood/welcome = dining
	)
	for(var/component_type in expected)
		var/datum/component/ai/area_territorial/AT = W.get_component(component_type)
		TEST_ASSERT_EQUAL(AT.territory, expected[component_type], "[component_type] watches another restaurant's area")
