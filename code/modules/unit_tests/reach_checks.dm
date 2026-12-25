// Actions that used to reach further than they should, or hit the wrong thing.

// A thrown chair hits whoever is in its way, but not the mob riding it.
/datum/unit_test/thrown_chair_rider/start()
	var/obj/structure/bed/chair/chair = allocate(/obj/structure/bed/chair, get_test_centre())
	var/mob/living/carbon/human/rider = allocate(/mob/living/carbon/human, chair.loc)
	TEST_ASSERT(chair.lock_atom(rider, chair.mob_lock_type), "Couldn't seat a human on a chair.")
	chair.throwing = 1
	TEST_ASSERT(chair.hit_check(1), "A thrown chair hit its own rider.")
	allocate(/mob/living/carbon/human, chair.loc)
	TEST_ASSERT(!chair.hit_check(1), "A thrown chair flew through someone in its way.")

// Using an item on someone with telekinesis is interrupted when the item leaves them, as it is when an item leaves the hand.
/datum/unit_test/telekinesis_item_moved/start()
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human, get_test_turf(1, 1))
	var/mob/living/carbon/human/target = allocate(/mob/living/carbon/human, get_test_turf(6, 6))
	var/obj/item/weapon/pen/item = allocate(/obj/item/weapon/pen, get_test_turf(6, 7))
	var/obj/item/tk_grab/grab = allocate(/obj/item/tk_grab, user.loc)
	grab.host = user
	grab.focus = item
	TEST_ASSERT(user.put_in_hands(grab), "A human couldn't hold a telekinetic grab.")
	var/tk_item = tk_item_in_reach(target, grab)
	TEST_ASSERT_EQUAL(tk_item, item, "An item held with telekinesis next to its target isn't in reach of it.")
	TEST_ASSERT(do_after_default_checks(user, FALSE, user.loc, target, target.loc, TRUE, grab, tk_item), "Using an item with telekinesis was interrupted when nothing moved.")
	item.forceMove(get_test_turf(6, 4))
	TEST_ASSERT(!do_after_default_checks(user, FALSE, user.loc, target, target.loc, TRUE, grab, tk_item), "Using an item with telekinesis went on after the item was moved away.")

// Whoever breaks out of a present, a parcel or a cocoon comes out where it is by then.
/datum/unit_test/break_out_of_wrapping/start()
	for(var/wrapping_type in list(/obj/structure/strange_present, /obj/item/delivery/large, /obj/effect/spider/cocoon))
		var/atom/movable/wrapping = allocate(wrapping_type, get_test_turf(1, 1))
		var/mob/living/carbon/human/victim = allocate(/mob/living/carbon/human, wrapping.loc)
		victim.forceMove(wrapping)
		wrapping.forceMove(get_test_turf(6, 6))
		victim.break_out_of_wrapping(wrapping)
		TEST_ASSERT_EQUAL(victim.loc, get_test_turf(6, 6), "Breaking out of \a [wrapping_type] that was moved led somewhere else.")
		TEST_ASSERT(wrapping.gcDestroyed, "Breaking out of \a [wrapping_type] left it whole.")

// Clicking an empty slot of an open storage item puts the held item in it, unless the user has been carried away from it.
/datum/unit_test/storage_screen_reach/start()
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human, get_test_turf(1, 4))
	var/obj/item/weapon/storage/backpack/bag = allocate(/obj/item/weapon/storage/backpack, get_test_turf(2, 4))
	var/obj/item/weapon/storage/box/box = allocate(/obj/item/weapon/storage/box, bag)
	usr = user
	var/obj/item/weapon/pen/pen = allocate(/obj/item/weapon/pen, user.loc)
	user.put_in_hands(pen)
	box.boxes.Click()
	TEST_ASSERT_EQUAL(pen.loc, box, "A box in a backpack beside the user didn't take the item they put in it.")

	pen = allocate(/obj/item/weapon/pen, user.loc)
	user.put_in_hands(pen)
	bag.forceMove(get_test_turf(6, 4))
	box.boxes.Click()
	TEST_ASSERT_EQUAL(pen.loc, user, "A box in a backpack far from the user took the item they put in it.")

	// The storage hotkeys reach just as far.
	user.s_active = box
	user.hotkey_box_slot(1)
	TEST_ASSERT_EQUAL(pen.loc, user, "A box in a backpack far from the user took an item through the storage hotkey.")
	user.drop_item(pen, user.loc)
	user.hotkey_box_slot(1)
	TEST_ASSERT_EQUAL(box.contents.len, 1, "The storage hotkey took an item out of a box in a backpack far from the user.")
	user.put_in_hands(pen)

	bag.forceMove(user)
	box.boxes.Click()
	TEST_ASSERT_EQUAL(pen.loc, box, "A box in a backpack the user carries didn't take the item they put in it.")

	user.hotkey_box_slot(1)
	TEST_ASSERT_EQUAL(user.get_active_hand()?.type, /obj/item/weapon/pen, "The storage hotkey didn't take an item out of a box the user carries.")

// Telekinesis can take a painting off its wall, but not bring it to the user.
/datum/unit_test/custom_painting_reach/start()
	var/turf/wall_side = get_test_turf(1, 4)
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human, get_test_turf(6, 4))
	var/obj/structure/painting/custom/painting = allocate(/obj/structure/painting/custom, wall_side)
	painting.attack_hand(user)
	TEST_ASSERT(locate(/obj/item/mounted/frame/painting/custom) in wall_side, "A custom painting taken down from afar didn't fall where it hung.")
	TEST_ASSERT_NULL(user.get_active_hand(), "A custom painting taken down from afar ended up in the user's hand.")

	user.forceMove(get_step(wall_side, EAST))
	painting = allocate(/obj/structure/painting/custom, wall_side)
	painting.attack_hand(user)
	TEST_ASSERT(istype(user.get_active_hand(), /obj/item/mounted/frame/painting/custom), "A custom painting taken down from beside it isn't in the user's hand.")

// The Bound Object spell brings an item to its owner, who still has to be able to lift it.
/datum/unit_test/bound_object_lifting/start()
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human, get_test_turf(1, 4))
	var/spell/targeted/bound_object/spell = allocate(/spell/targeted/bound_object)
	spell.has_object = TRUE
	spell.bound = allocate(/obj/item/anvil, get_test_turf(6, 4))
	spell.before_channel(user)
	TEST_ASSERT_EQUAL(spell.bound.loc, user.loc, "Bound Object didn't bring an anvil to the user's feet.")

	spell = allocate(/spell/targeted/bound_object)
	spell.has_object = TRUE
	spell.bound = allocate(/obj/item/weapon/pen, get_test_turf(6, 4))
	spell.before_channel(user)
	TEST_ASSERT_EQUAL(user.get_active_hand(), spell.bound, "Bound Object didn't put a pen in the user's hand.")

/datum/unit_test/cryopod_ghost_click/start()
	var/obj/machinery/cryopod/pod = allocate(/obj/machinery/cryopod)
	var/mob/dead/observer/ghost = allocate(/mob/dead/observer)
	pod.attack_ghost(ghost)
	TEST_ASSERT(!pod.thawing, "A ghost woke an ancient cryopod by clicking it.")
