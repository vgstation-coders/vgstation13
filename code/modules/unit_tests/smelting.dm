/datum/unit_test/smelting
	abstract_type = /datum/unit_test/smelting

/datum/unit_test/smelting/forge/start()
	var/turf/centre = locate(101, 101, 1)

	var/obj/item/stack/ore/gold/gold = allocate(/obj/item/stack/ore/gold, centre, 20)
	var/mob/living/carbon/human/human = allocate(/mob/living/carbon/human, centre)
	var/obj/structure/forge/forge = allocate(/obj/structure/forge, centre)

	human.put_in_active_hand(gold)
	TEST_ASSERT_EQUAL(forge.attackby(gold, human), 1, "The forge did not take the gold ore.")
	TEST_ASSERT_EQUAL(gold.loc, forge, "The gold ore is not in the forge.")

	forge.fuel_time = 100
	forge.current_temp = TEMPERATURE_PLASMA
	forge.toggle_lit()
	TEST_ASSERT_EQUAL(forge.status, TRUE, "The forge did not light.")
	TEST_ASSERT_EQUAL(forge.heating, gold, "The lit forge is not heating the gold ore.")

	forge.process()
	var/obj/item/stack/sheet/mineral/gold/bars = locate() in centre
	if(bars)
		allocated += bars // Made by the forge, not allocate()d
	TEST_ASSERT_NULL(forge.heating, "the forge is still heating the gold ore after smelting it")
	TEST_ASSERT(QDELETED(gold), "the gold ore was not used up by smelting")
	TEST_ASSERT_NOTNULL(bars, "smelting gold ore in a forge made no gold bars")
