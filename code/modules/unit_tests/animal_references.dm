// Life() stops for dead and paused animals, so whatever an animal still holds after it would be held for good, and hard delete.
/datum/unit_test/animal_references/start()
	var/mob/living/simple_animal/complex/bear/animal = allocate(/mob/living/simple_animal/complex/bear)
	animal.wander = FALSE
	// Next to the animal, as it doesn't see far in the dark
	var/obj/item/weapon/reagent_containers/food/snacks/meat/food = allocate(/obj/item/weapon/reagent_containers/food/snacks/meat, get_test_turf(1, 0))

	animal.nutrition = animal.max_food * 0.3
	animal.Life() // Gets hungry
	animal.Life() // Looks for food
	TEST_ASSERT_EQUAL(vars_holding(animal, food), "target", "Vars of a hungry animal that hold the food it sees")

	animal.death()
	TEST_ASSERT_EQUAL(vars_holding(animal, food), "", "Vars of a dead animal that hold its last target")

// The names of the animal's vars that are the thing or a list with the thing in it. Not refcount(): BYOND itself holds the last view().
/datum/unit_test/animal_references/proc/vars_holding(mob/animal, atom/thing)
	var/list/names = list()
	for(var/name in animal.vars)
		var/value = animal.vars[name]
		if(value == thing || (islist(value) && (thing in value)))
			names += name
	return jointext(names, ", ")
