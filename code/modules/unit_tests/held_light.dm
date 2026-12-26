// A lit item must light the turf it was put down on, not the mob that held it. On OpenDream the light is attached to an atom
// and moves with it, so it has to be given to the right one even when the item only changes hands on the same turf.
/datum/unit_test/held_light
	abstract_type = /datum/unit_test/held_light
	var/turf/start_turf
	var/turf/far_turf
	var/mob/living/carbon/human/holder
	var/obj/item/lit_item
	var/item_type = /obj/item/holocandle

/datum/unit_test/held_light/New()
	..()
	start_turf = get_test_turf(0, 4)
	far_turf = get_test_turf(8, 4)

/datum/unit_test/held_light/Destroy()
	start_turf = null
	far_turf = null
	holder = null
	lit_item = null
	return ..()

// Lights an item in the holder's hand, on start_turf
/datum/unit_test/held_light/proc/light_in_hand()
	holder = allocate(/mob/living/carbon/human, start_turf)
	lit_item = allocate(item_type, start_turf)
	holder.put_in_hands(lit_item)
	lit_item.set_light(3, 2)
	SSlighting.fire(FALSE, FALSE)

// Fails unless lit_item lights the first turf, if given, and not the second one
/datum/unit_test/held_light/proc/check_lit(var/turf/lit, var/turf/unlit, var/when)
	SSlighting.fire(FALSE, FALSE)
	// Up to 10 and not 1, which the lamps of the test area could reach without it, so 0.01 here is a light level of 0.1.
	// OpenDream bounces light off the walls, so a little of it (under 0.03) gets to the other end of the test area.
	var/lit_with = lit?.get_lumcount(0, 10)
	var/unlit_with = unlit.get_lumcount(0, 10)
	lit_item.set_light(0)
	SSlighting.fire(FALSE, FALSE)
	if(lit && lit_with - lit.get_lumcount(0, 10) < 0.01)
		TEST_FAIL("[lit_item] doesn't light the turf it is on [when].")
	if(unlit_with - unlit.get_lumcount(0, 10) > 0.01)
		TEST_FAIL("[lit_item] lights a turf it shouldn't [when].")
	lit_item.set_light(3, 2)

/datum/unit_test/held_light/dropped/start()
	light_in_hand()
	holder.drop_item(lit_item)
	TEST_ASSERT_EQUAL(lit_item.loc, start_turf, "The item wasn't dropped.")
	SSlighting.fire(FALSE, FALSE)
	holder.forceMove(far_turf)
	check_lit(start_turf, far_turf, "after being dropped")

/datum/unit_test/held_light/dropped/candle
	item_type = /obj/item/candle

/datum/unit_test/held_light/dropped/flashlight
	item_type = /obj/item/device/flashlight

/datum/unit_test/held_light/picked_up_again/start()
	light_in_hand()
	holder.drop_item(lit_item)
	SSlighting.fire(FALSE, FALSE)
	holder.put_in_hands(lit_item)
	TEST_ASSERT_EQUAL(lit_item.loc, holder, "The item wasn't picked up.")
	SSlighting.fire(FALSE, FALSE)
	holder.forceMove(far_turf)
	check_lit(far_turf, start_turf, "after being picked up again")

/datum/unit_test/held_light/handed_over/start()
	light_in_hand()
	var/mob/living/carbon/human/receiver = allocate(/mob/living/carbon/human, start_turf)
	holder.drop_item(lit_item, receiver.loc)
	receiver.put_in_hands(lit_item)
	TEST_ASSERT_EQUAL(lit_item.loc, receiver, "The item wasn't handed over.")
	SSlighting.fire(FALSE, FALSE)
	holder.forceMove(far_turf)
	check_lit(start_turf, far_turf, "after being handed over")

/datum/unit_test/held_light/put_in_bag/start()
	light_in_hand()
	var/obj/item/weapon/storage/backpack/bag = allocate(/obj/item/weapon/storage/backpack, start_turf)
	holder.drop_item(lit_item, bag)
	TEST_ASSERT_EQUAL(lit_item.loc, bag, "The item wasn't put in the bag.")
	SSlighting.fire(FALSE, FALSE)
	holder.forceMove(far_turf)
	check_lit(start_turf, far_turf, "after being put in a bag on the floor")

// A light in a bag that is being carried doesn't shine out of it
/datum/unit_test/held_light/put_in_worn_bag/start()
	light_in_hand()
	var/obj/item/weapon/storage/backpack/bag = allocate(/obj/item/weapon/storage/backpack, start_turf)
	holder.equip_to_slot(bag, slot_back)
	holder.drop_item(lit_item, bag)
	TEST_ASSERT_EQUAL(lit_item.loc, bag, "The item wasn't put in the bag.")
	TEST_ASSERT_EQUAL(bag.loc, holder, "The bag isn't worn.")
	check_lit(null, start_turf, "in a worn bag")
	holder.forceMove(far_turf)
	check_lit(null, far_turf, "in a worn bag that moved")
	// And shines again once the bag is put down
	holder.drop_item(bag, force_drop = TRUE)
	TEST_ASSERT_EQUAL(bag.loc, far_turf, "The bag wasn't put down.")
	check_lit(far_turf, start_turf, "in a bag that was put down")

// But one worn on the belt does shine
/datum/unit_test/held_light/worn_on_belt
	item_type = /obj/item/device/flashlight

/datum/unit_test/held_light/worn_on_belt/start()
	light_in_hand()
	holder.u_equip(lit_item, FALSE)
	holder.equip_to_slot(lit_item, slot_belt)
	TEST_ASSERT_EQUAL(holder.get_item_by_slot(slot_belt), lit_item, "The item isn't on the belt.")
	SSlighting.fire(FALSE, FALSE)
	holder.forceMove(far_turf)
	check_lit(far_turf, start_turf, "on a belt")
