// Showing off a held item (pointing at it, or the Show Held Item verb) flashes the item in front of the user, without the
// hand sprite. IDs, emags and badges keep their hand sprite when they are used in hand.
/datum/unit_test/held_item_flash
	abstract_type = /datum/unit_test/held_item_flash
	var/mob/living/carbon/human/holder
	var/obj/item/shown_item
	var/item_type = /obj/item/weapon/pen

/datum/unit_test/held_item_flash/Destroy()
	holder = null
	shown_item = null
	return ..()

// Puts a human holding an item on the test area
/datum/unit_test/held_item_flash/proc/hold_item()
	holder = allocate(/mob/living/carbon/human)
	shown_item = allocate(item_type)
	holder.put_in_hands(shown_item)
	TEST_ASSERT(holder.is_holding_item(shown_item), "The test item wasn't put in a hand.")

// A normal held item is shown on the user with no hand sprite, and is put back exactly as it was afterwards
/datum/unit_test/held_item_flash/plain_item/start()
	hold_item()
	var/vis_flags_before = shown_item.vis_flags
	var/overlays_before = holder.overlays.len
	shown_item.showoff(holder)
	TEST_ASSERT(shown_item in holder.vis_contents, "A held item that was shown off isn't flashed on the user.")
	TEST_ASSERT_EQUAL(holder.overlays.len, overlays_before, "The flash of a plain item added an overlay, which would be the hand sprite.")
	TEST_ASSERT_EQUAL(shown_item.pixel_x, 0, "The flash moved the item sideways.")
	TEST_ASSERT_EQUAL(shown_item.pixel_y, 0, "The flash moved the item up or down.")
	// The flash ends from a spawn() that a test can't wait for, so run the same cleanup it runs
	end_flash_object_animation(holder, shown_item, null, vis_flags_before, 0, 0)
	TEST_ASSERT(!(shown_item in holder.vis_contents), "The item is still flashed on the user after the flash ended.")
	TEST_ASSERT_EQUAL(shown_item.vis_flags, vis_flags_before, "The flash didn't restore the item's vis_flags.")

// The item can be in either hand
/datum/unit_test/held_item_flash/other_hand/start()
	hold_item()
	holder.swap_hand()
	TEST_ASSERT(holder.is_holding_item(shown_item), "The item left the hand when the hands were swapped.")
	TEST_ASSERT_NOTEQUAL(holder.get_active_hand(), shown_item, "The test needs the item in the inactive hand.")
	shown_item.showoff(holder)
	TEST_ASSERT(shown_item in holder.vis_contents, "An item in the inactive hand isn't flashed.")

// Pointing at a held item goes through showoff() and flashes it, with the same 0.7 second gate as any point
/datum/unit_test/held_item_flash/pointing/start()
	hold_item()
	var/mob/old_usr = usr
	usr = holder
	holder.pointed(shown_item)
	usr = old_usr
	TEST_ASSERT(shown_item in holder.vis_contents, "Pointing at a held item doesn't flash it.")
	TEST_ASSERT(holder.attack_delayer.blocked(), "Pointing at a held item didn't start the point delay.")
	// The second point is refused by the delay, so it must not flash again or touch the item
	var/pixel_x_before = shown_item.pixel_x
	usr = holder
	holder.pointed(shown_item)
	usr = old_usr
	TEST_ASSERT_EQUAL(shown_item.pixel_x, pixel_x_before, "A second point during the delay flashed the item again.")

// Pointing at an ID is the plain flash, not the one with hands
/datum/unit_test/held_item_flash/id_pointed
	item_type = /obj/item/weapon/card/id

/datum/unit_test/held_item_flash/id_pointed/start()
	hold_item()
	var/overlays_before = holder.overlays.len
	shown_item.showoff(holder)
	TEST_ASSERT(shown_item in holder.vis_contents, "A held ID that was shown off isn't flashed.")
	TEST_ASSERT_EQUAL(holder.overlays.len, overlays_before, "Showing off an ID added the hand sprite; only using it in hand should.")

// Control: using an ID in hand still gives the flash with the hand sprite, as before
/datum/unit_test/held_item_flash/id_in_hand
	item_type = /obj/item/weapon/card/id

/datum/unit_test/held_item_flash/id_in_hand/start()
	hold_item()
	var/overlays_before = holder.overlays.len
	shown_item.attack_self(holder)
	TEST_ASSERT(shown_item in holder.vis_contents, "Using an ID in hand doesn't flash it.")
	TEST_ASSERT_EQUAL(holder.overlays.len, overlays_before + 1, "Using an ID in hand lost its hand sprite.")
	TEST_ASSERT_NOTEQUAL(shown_item.pixel_x, 0, "Using an ID in hand lost the offset that lines it up with the hand.")

/datum/unit_test/held_item_flash/emag_in_hand
	item_type = /obj/item/weapon/card/emag

/datum/unit_test/held_item_flash/emag_in_hand/start()
	hold_item()
	var/overlays_before = holder.overlays.len
	shown_item.attack_self(holder)
	TEST_ASSERT(shown_item in holder.vis_contents, "Using an emag in hand doesn't flash it.")
	TEST_ASSERT_EQUAL(holder.overlays.len, overlays_before + 1, "Using an emag in hand lost its hand sprite.")

// Someone who is stunned or restrained can't flash an item, but the old chat line still goes out
/datum/unit_test/held_item_flash/stunned/start()
	hold_item()
	holder.stunned = 5
	TEST_ASSERT(holder.incapacitated(), "The test mob isn't incapacitated.")
	shown_item.showoff(holder)
	TEST_ASSERT(!(shown_item in holder.vis_contents), "A stunned mob flashed an item.")

/datum/unit_test/held_item_flash/restrained/start()
	hold_item()
	holder.equip_to_slot(allocate(/obj/item/clothing/suit/strait_jacket), slot_wear_suit)
	TEST_ASSERT(holder.restrained(), "The test mob isn't restrained.")
	shown_item.showoff(holder)
	TEST_ASSERT(!(shown_item in holder.vis_contents), "A restrained mob flashed an item.")

// Abstract items (grabs, offhand objects) aren't real things to show
/datum/unit_test/held_item_flash/abstract_item/start()
	hold_item()
	shown_item.abstract = TRUE
	shown_item.showoff(holder)
	TEST_ASSERT(!(shown_item in holder.vis_contents), "An abstract item was flashed.")

// An invisible item would flash as nothing while its name is announced
/datum/unit_test/held_item_flash/invisible_item/start()
	hold_item()
	shown_item.invisibility = INVISIBILITY_MAXIMUM
	shown_item.showoff(holder)
	TEST_ASSERT(!(shown_item in holder.vis_contents), "An invisible item was flashed.")

// An invisible user would be given away by the flash and its sound
/datum/unit_test/held_item_flash/invisible_user/start()
	hold_item()
	holder.invisibility = INVISIBILITY_MAXIMUM
	shown_item.showoff(holder)
	TEST_ASSERT(!(shown_item in holder.vis_contents), "An invisible user flashed an item.")

