// Roaches and spiders are counted per vLevel, so the ones in a vault and the ones on the station don't hold each other back.
/datum/unit_test/animal_caps
	abstract_type = /datum/unit_test/animal_caps

// A turf on a small vLevel of the tests' own, made once and shared, since a vLevel can't be deleted
/datum/unit_test/animal_caps/proc/get_vault_turf()
	var/global/datum/virtual_z/vault_level
	if(!vault_level)
		vault_level = map.addVLevel(30)
	return locate(vault_level.x_min + 15, vault_level.y_min + 15, vault_level.z())

/datum/unit_test/animal_caps/proc/fill(var/animal_type, var/turf/T, var/amount)
	for(var/i in 1 to amount)
		allocate(animal_type, T)

// Whether a cockroach egg that is ready to hatch does so on the turf
/datum/unit_test/animal_caps/proc/egg_hatches(var/turf/T)
	var/obj/item/weapon/reagent_containers/food/snacks/roach_eggs/egg = allocate(/obj/item/weapon/reagent_containers/food/snacks/roach_eggs, T)
	var/roaches_before = animal_count[/mob/living/simple_animal/cockroach]
	egg.fertilize()
	egg.amount_grown = 100
	egg.process()
	return animal_count[/mob/living/simple_animal/cockroach] > roaches_before

// Whether a nurse becomes a queen. It has a 10% chance per try when there are enough spiders.
/datum/unit_test/animal_caps/proc/nurse_evolves(var/mob/living/simple_animal/hostile/giant_spider/nurse/nurse)
	for(var/i in 1 to 300)
		if(nurse.check_evolve())
			return TRUE
	return FALSE

/datum/unit_test/animal_caps/roaches/start()
	var/turf/station = get_test_centre()
	var/turf/vault = get_vault_turf()
	fill(/mob/living/simple_animal/cockroach, vault, ANIMAL_CHILD_CAP)

	TEST_ASSERT(egg_hatches(station), "A cockroach egg doesn't hatch on the station when a vault is full of cockroaches.")
	TEST_ASSERT(!egg_hatches(vault), "A cockroach egg hatches in a vault that is full of cockroaches.")

	// The world as a whole has a cap too
	var/roaches = animal_count[/mob/living/simple_animal/cockroach]
	animal_count[/mob/living/simple_animal/cockroach] = ANIMAL_CHILD_CAP * ANIMAL_WORLD_CAP_FACTOR
	var/hatched = egg_hatches(station)
	animal_count[/mob/living/simple_animal/cockroach] = roaches + (hatched ? 1 : 0)
	TEST_ASSERT(!hatched, "A cockroach egg hatches when the world is full of cockroaches.")

/datum/unit_test/animal_caps/roaches/Destroy()
	for(var/mob/living/simple_animal/cockroach/C in get_vault_turf())
		qdel(C)
	return ..()

// The station's spiders don't make a queen of a nurse in a vault, like the ones on the salvage shuttle
/datum/unit_test/animal_caps/spiders_elsewhere/start()
	fill(/mob/living/simple_animal/hostile/giant_spider/hunter, get_test_centre(), 12)
	var/mob/living/simple_animal/hostile/giant_spider/nurse/nurse = allocate(/mob/living/simple_animal/hostile/giant_spider/nurse, get_vault_turf())
	TEST_ASSERT(!nurse_evolves(nurse), "A nurse in a vault becomes a queen because of the spiders on the station.")

// A vault's queen doesn't raise the number of spiders the station needs for its first
/datum/unit_test/animal_caps/queen_elsewhere/start()
	allocate(/mob/living/simple_animal/hostile/giant_spider/nurse/queen_spider, get_vault_turf())
	fill(/mob/living/simple_animal/hostile/giant_spider/hunter, get_test_centre(), 9)
	var/mob/living/simple_animal/hostile/giant_spider/nurse/nurse = allocate(/mob/living/simple_animal/hostile/giant_spider/nurse, get_test_centre())
	TEST_ASSERT(nurse_evolves(nurse), "A nurse with 9 other spiders on the station doesn't become a queen while there is one in a vault.")

	nurse = allocate(/mob/living/simple_animal/hostile/giant_spider/nurse, get_test_centre())
	TEST_ASSERT(!nurse_evolves(nurse), "11 spiders on the station are enough for a second queen.")

// Taking queens off to another level makes room for more, but only up to a point
/datum/unit_test/animal_caps/queen_army/start()
	fill(/mob/living/simple_animal/hostile/giant_spider/nurse/queen_spider, get_vault_turf(), 10)
	fill(/mob/living/simple_animal/hostile/giant_spider/hunter, get_test_centre(), 9)
	var/mob/living/simple_animal/hostile/giant_spider/nurse/nurse = allocate(/mob/living/simple_animal/hostile/giant_spider/nurse, get_test_centre())
	TEST_ASSERT(!nurse_evolves(nurse), "10 spiders are enough for another queen when 10 queens were taken to another level.")
