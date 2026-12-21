// Showing off a held item (pointing at it, or the Show Held Item verb) flashes the item in front of the user, without the
// hand sprite. IDs, emags and badges keep their hand sprite when they are used in hand.
/datum/unit_test/held_item_flash
	abstract_type = /datum/unit_test/held_item_flash
	var/mob/living/carbon/human/holder
	var/obj/item/shown_item
	var/item_type = /obj/item/weapon/pen

/datum/unit_test/held_item_flash/Destroy()
	// Put back what the tests changed on the holder, so nothing is left on it if it outlives the test
	if(holder)
		holder.object_flash_copy = null
		holder.stunned = 0
		holder.invisibility = 0
		holder.gender = initial(holder.gender)
	holder = null
	shown_item = null
	return ..()

// Puts a human holding an item on the test area
/datum/unit_test/held_item_flash/proc/hold_item()
	holder = allocate(/mob/living/carbon/human)
	shown_item = allocate(item_type)
	holder.put_in_hands(shown_item)
	TEST_ASSERT(holder.is_holding_item(shown_item), "The test item wasn't put in a hand.")

// Whether the holder is being shown flashing the item, either as a copy on its overlays or with the item in its vis_contents
/datum/unit_test/held_item_flash/proc/is_flashed()
	return holder.object_flash_copy || (shown_item in holder.vis_contents)

// A normal held item is shown on the user with no hand sprite, and is put back exactly as it was afterwards
/datum/unit_test/held_item_flash/plain_item/start()
	hold_item()
	var/vis_flags_before = shown_item.vis_flags
	var/screen_loc_before = shown_item.screen_loc
	var/plane_before = shown_item.plane
	var/layer_before = shown_item.layer
	var/overlays_before = holder.overlays.len
	shown_item.showoff(holder)
	// The item is a HUD object, which isn't drawn from vis_contents, so a copy of it is put on the user's overlays
	var/mutable_appearance/copy = holder.object_flash_copy
	TEST_ASSERT_NOTNULL(copy, "A held item that was shown off isn't flashed on the user.")
	TEST_ASSERT(!(shown_item in holder.vis_contents), "The plain flash put the item itself in vis_contents, where a held item isn't drawn.")
	TEST_ASSERT_EQUAL(holder.overlays.len, overlays_before + 1, "The plain flash didn't add exactly one overlay, the copy of the item.")
	TEST_ASSERT_EQUAL(copy.icon, shown_item.icon, "The copy doesn't have the item's icon.")
	TEST_ASSERT_EQUAL(copy.icon_state, shown_item.icon_state, "The copy doesn't have the item's icon state.")
	// Drawn above the body: a floating plane means the user's own plane, and the layer is over the body's
	TEST_ASSERT_EQUAL(copy.plane, FLOAT_PLANE, "The copy isn't on the user's own plane.")
	TEST_ASSERT(copy.layer > holder.layer, "The copy is drawn at layer [copy.layer], not above the user's body at layer [holder.layer].")
	// The item itself is left alone
	TEST_ASSERT_EQUAL(shown_item.vis_flags, vis_flags_before, "The flash changed the item's vis_flags.")
	TEST_ASSERT_EQUAL(shown_item.screen_loc, screen_loc_before, "The flash changed the item's screen_loc.")
	TEST_ASSERT_EQUAL(shown_item.plane, plane_before, "The flash changed the item's plane.")
	TEST_ASSERT_EQUAL(shown_item.layer, layer_before, "The flash changed the item's layer.")
	TEST_ASSERT_EQUAL(shown_item.pixel_x, 0, "The flash moved the item sideways.")
	TEST_ASSERT_EQUAL(shown_item.pixel_y, 0, "The flash moved the item up or down.")
	// The flash ends from a spawn() that a test can't wait for, so run the same cleanup it runs
	end_flash_object_animation(holder, shown_item, null, vis_flags_before, 0, 0, copy)
	TEST_ASSERT_EQUAL(holder.overlays.len, overlays_before, "The copy is still on the user after the flash ended.")
	TEST_ASSERT_NULL(holder.object_flash_copy, "The user still remembers a copy after the flash ended.")
	TEST_ASSERT_EQUAL(shown_item.vis_flags, vis_flags_before, "The end of the flash changed the item's vis_flags.")

// A second flash while the first one is still showing doesn't add a second copy, and ending the first one leaves nothing behind
/datum/unit_test/held_item_flash/second_flash_does_not_stack/start()
	hold_item()
	var/overlays_before = holder.overlays.len
	shown_item.showoff(holder)
	var/mutable_appearance/first_copy = holder.object_flash_copy
	shown_item.showoff(holder)
	TEST_ASSERT_EQUAL(holder.overlays.len, overlays_before + 1, "A second flash stacked another copy on the user.")
	TEST_ASSERT_EQUAL(holder.object_flash_copy, first_copy, "A second flash replaced the first copy.")
	end_flash_object_animation(holder, shown_item, null, shown_item.vis_flags, 0, 0, first_copy)
	TEST_ASSERT_EQUAL(holder.overlays.len, overlays_before, "A copy is left on the user after the flashes ended.")
	// And a new flash can start again
	shown_item.showoff(holder)
	TEST_ASSERT_NOTNULL(holder.object_flash_copy, "The user can't flash again after the first flash ended.")

// The item can be in either hand
/datum/unit_test/held_item_flash/other_hand/start()
	hold_item()
	holder.swap_hand()
	TEST_ASSERT(holder.is_holding_item(shown_item), "The item left the hand when the hands were swapped.")
	TEST_ASSERT_NOTEQUAL(holder.get_active_hand(), shown_item, "The test needs the item in the inactive hand.")
	shown_item.showoff(holder)
	TEST_ASSERT(holder.object_flash_copy, "An item in the inactive hand isn't flashed.")

// Points the holder at an item the way the verb is run, which reads the global usr. usr is put back even if the verb runtimes.
/datum/unit_test/held_item_flash/proc/point_as_holder(atom/target)
	var/mob/old_usr = usr
	usr = holder
	try
		holder.pointed(target)
	catch(var/exception/e)
		usr = old_usr
		throw e
	usr = old_usr

// Pointing at a held item goes through showoff() and flashes it, with the same 0.7 second gate as any point
/datum/unit_test/held_item_flash/pointing/start()
	hold_item()
	point_as_holder(shown_item)
	TEST_ASSERT(holder.object_flash_copy, "Pointing at a held item doesn't flash it.")
	TEST_ASSERT(holder.attack_delayer.blocked(), "Pointing at a held item didn't start the point delay.")
	// The second point is refused by the delay, so it must not flash again or touch the item
	var/pixel_x_before = shown_item.pixel_x
	point_as_holder(shown_item)
	TEST_ASSERT_EQUAL(shown_item.pixel_x, pixel_x_before, "A second point during the delay flashed the item again.")

// Pointing at an ID is the plain flash, not the one with hands
/datum/unit_test/held_item_flash/id_pointed
	item_type = /obj/item/weapon/card/id

/datum/unit_test/held_item_flash/id_pointed/start()
	hold_item()
	var/overlays_before = holder.overlays.len
	shown_item.showoff(holder)
	TEST_ASSERT(holder.object_flash_copy, "A held ID that was shown off isn't flashed.")
	TEST_ASSERT_EQUAL(holder.overlays.len, overlays_before + 1, "Showing off an ID didn't add exactly the plain copy; only using it in hand adds the hand sprite too.")
	TEST_ASSERT(!(shown_item in holder.vis_contents), "Showing off an ID used the hand flash.")
	TEST_ASSERT_EQUAL(shown_item.pixel_x, 0, "Showing off an ID moved it to line up with a hand.")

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
	TEST_ASSERT(!is_flashed(), "A stunned mob flashed an item.")

/datum/unit_test/held_item_flash/restrained/start()
	hold_item()
	holder.equip_to_slot(allocate(/obj/item/clothing/suit/strait_jacket), slot_wear_suit)
	TEST_ASSERT(holder.restrained(), "The test mob isn't restrained.")
	shown_item.showoff(holder)
	TEST_ASSERT(!is_flashed(), "A restrained mob flashed an item.")

// Abstract items (grabs, offhand objects) aren't real things to show
/datum/unit_test/held_item_flash/abstract_item/start()
	hold_item()
	shown_item.abstract = TRUE
	shown_item.showoff(holder)
	TEST_ASSERT(!is_flashed(), "An abstract item was flashed.")

// An invisible item would flash as nothing while its name is announced
/datum/unit_test/held_item_flash/invisible_item/start()
	hold_item()
	shown_item.invisibility = INVISIBILITY_MAXIMUM
	shown_item.showoff(holder)
	TEST_ASSERT(!is_flashed(), "An invisible item was flashed.")

// An invisible user would be given away by the flash and its sound
/datum/unit_test/held_item_flash/invisible_user/start()
	hold_item()
	holder.invisibility = INVISIBILITY_MAXIMUM
	shown_item.showoff(holder)
	TEST_ASSERT(!is_flashed(), "An invisible user flashed an item.")


// An item that is deleted while it is being flashed must not runtime when the flash ends, and must leave the user clean
/datum/unit_test/held_item_flash/deleted_mid_flash/start()
	hold_item()
	shown_item.showoff(holder)
	var/mutable_appearance/copy = holder.object_flash_copy
	TEST_ASSERT_NOTNULL(copy, "The item wasn't flashed.")
	qdel(shown_item)
	// Deleting the item also takes its in-hand sprite off the user, so count the overlays after that
	var/overlays_with_copy = holder.overlays.len
	// The cleanup is given the deleted item, as in real use where the reference is still there until it is garbage collected
	TEST_ASSERT_NOTNULL(shown_item, "The test lost its reference to the deleted item.")
	end_flash_object_animation(holder, shown_item, null, 0, 0, 0, copy)
	TEST_ASSERT_EQUAL(holder.overlays.len, overlays_with_copy - 1, "The copy is still on the user after the flash of a deleted item ended.")
	TEST_ASSERT_NULL(holder.object_flash_copy, "The user still remembers the copy of a deleted item.")
	TEST_ASSERT_EQUAL(holder.vis_contents.len, 0, "The user's vis_contents holds something after the flash of a deleted item.")

// The user can be deleted before the flash ends: the cleanup must not runtime
/datum/unit_test/held_item_flash/deleted_user_mid_flash/start()
	hold_item()
	shown_item.showoff(holder)
	var/mutable_appearance/copy = holder.object_flash_copy
	TEST_ASSERT_NOTNULL(copy, "The item wasn't flashed.")
	// A deleted mob is still a non-null reference when the cleanup runs, until it is garbage collected
	qdel(holder)
	TEST_ASSERT_NOTNULL(holder, "The test lost its reference to the deleted user.")
	end_flash_object_animation(holder, shown_item, null, shown_item.vis_flags, 0, 0, copy)
	TEST_ASSERT_NULL(holder.object_flash_copy, "The deleted user still remembers the copy after the cleanup.")
	TEST_ASSERT_EQUAL(shown_item.pixel_x, 0, "The cleanup for a deleted user moved the item.")

// Borgs and MoMMIs count their module slots as held, but nothing is in their hands, so nothing is flashed
/datum/unit_test/held_item_flash/mommi_tool/start()
	var/mob/living/silicon/robot/mommi/chassis = allocate(/mob/living/silicon/robot/mommi)
	chassis.module = new /obj/item/weapon/robot_module/mommi(chassis)
	var/obj/item/tool = allocate(/obj/item/weapon/pen)
	tool.forceMove(chassis)
	chassis.tool_state = tool
	chassis.module_active = tool
	TEST_ASSERT(chassis.is_holding_item(tool), "The MoMMI doesn't count its tool as held, so this test shows nothing.")
	tool.showoff(chassis)
	TEST_ASSERT(!(tool in chassis.vis_contents) && !chassis.object_flash_copy, "A MoMMI's tool was flashed.")

/datum/unit_test/held_item_flash/borg_module/start()
	var/mob/living/silicon/robot/borg = allocate(/mob/living/silicon/robot)
	var/obj/item/tool = allocate(/obj/item/weapon/pen)
	tool.forceMove(borg)
	borg.module_state_1 = tool
	borg.module_active = tool
	TEST_ASSERT(borg.is_holding_item(tool), "The borg doesn't count its module as held, so this test shows nothing.")
	tool.showoff(borg)
	TEST_ASSERT(!(tool in borg.vis_contents) && !borg.object_flash_copy, "A borg's module was flashed.")

// A mob that records what it would be shown. A unit test mob has no client to receive runechat or chat.
/mob/living/carbon/human/runechat_probe
	var/sees_runechat = TRUE
	var/list/runechats = list()
	var/list/chat_lines = list()

/mob/living/carbon/human/runechat_probe/wants_runechat_on_map()
	return sees_runechat

/mob/living/carbon/human/runechat_probe/create_chat_message(atom/movable/speaker, datum/language/message_language, raw_message, mode, list/existing_extra_classes)
	runechats += raw_message

/mob/living/carbon/human/runechat_probe/show_message(msg, type, alt, alt_type, mob/speaker, atom/source)
	chat_lines += msg

/datum/unit_test/held_item_flash/runechat
	abstract_type = /datum/unit_test/held_item_flash/runechat
	var/mob/living/carbon/human/runechat_probe/viewer

/datum/unit_test/held_item_flash/runechat/Destroy()
	viewer = null
	return ..()

/datum/unit_test/held_item_flash/runechat/hold_item()
	..()
	viewer = allocate(/mob/living/carbon/human/runechat_probe)

// A viewer who has runechat on gets the blurb, worded like the chat line: a common item gets "the", with no "the the"
/datum/unit_test/held_item_flash/runechat/viewer_with_preference/start()
	hold_item()
	shown_item.showoff(holder)
	TEST_ASSERT_EQUAL(viewer.runechats.len, 1, "A viewer with runechat on didn't get exactly one blurb.")
	TEST_ASSERT_EQUAL(viewer.runechats[1], "holds up the pen", "The blurb isn't the expected text.")
	TEST_ASSERT(findtext(viewer.chat_lines[1], "holds up the pen."), "The blurb is worded differently from the chat line.")

// A flash that is refused because one is already showing sends no blurb either
/datum/unit_test/held_item_flash/runechat/refused_flash_sends_no_blurb/start()
	hold_item()
	shown_item.showoff(holder)
	TEST_ASSERT_EQUAL(viewer.runechats.len, 1, "The first flash didn't send a blurb.")
	TEST_ASSERT(!flash_object_animation(holder, shown_item, show_hands = FALSE), "A second plain flash wasn't refused while one is showing.")
	shown_item.showoff(holder)
	TEST_ASSERT_EQUAL(viewer.runechats.len, 1, "A refused flash still sent a blurb.")

// A proper noun gets no "the"
/datum/unit_test/held_item_flash/runechat/proper_noun/start()
	hold_item()
	shown_item.name = "Captain's pen"
	shown_item.showoff(holder)
	TEST_ASSERT_EQUAL(viewer.runechats[1], "holds up Captain's pen", "The blurb isn't the expected text for a proper noun.")
	TEST_ASSERT(findtext(viewer.chat_lines[1], "holds up Captain's pen."), "The blurb is worded differently from the chat line.")

// An invisible item isn't named in the chat line or the blurb, only joked about, and nothing is flashed
/datum/unit_test/held_item_flash/runechat/invisible_item_joke/start()
	hold_item()
	holder.gender = MALE
	shown_item.name = "secret widget"
	shown_item.invisibility = INVISIBILITY_MAXIMUM
	shown_item.showoff(holder)
	TEST_ASSERT_EQUAL(viewer.chat_lines.len, 1, "The viewer didn't get exactly one chat line.")
	TEST_ASSERT(findtext(viewer.chat_lines[1], "holds up his empty hand with great confidence."), "The chat line isn't the joke line.")
	TEST_ASSERT(!findtext(viewer.chat_lines[1], "secret widget"), "The chat line names the invisible item.")
	TEST_ASSERT(!findtext(viewer.chat_lines[1], "closer look"), "The chat line offers a closer look at the invisible item.")
	TEST_ASSERT_EQUAL(viewer.runechats.len, 1, "The viewer didn't get exactly one blurb.")
	TEST_ASSERT_EQUAL(viewer.runechats[1], "holds up his empty hand with great confidence.", "The blurb isn't the joke line without the name.")
	TEST_ASSERT(!is_flashed(), "An invisible item was flashed.")

// The plain flash is silent and the flash with hands keeps its whip crack
/datum/unit_test/held_item_flash/sound/start()
	TEST_ASSERT_NOTNULL(flash_object_sound(TRUE), "The flash with hands has no sound.")
	TEST_ASSERT_NULL(flash_object_sound(FALSE), "The plain flash makes a sound.")

/datum/unit_test/held_item_flash/runechat/viewer_without_preference/start()
	hold_item()
	viewer.sees_runechat = FALSE
	shown_item.showoff(holder)
	TEST_ASSERT_EQUAL(viewer.runechats.len, 0, "A viewer with runechat off got the blurb.")

/datum/unit_test/held_item_flash/runechat/invisible_user/start()
	hold_item()
	holder.runechat_to_viewers("test")
	TEST_ASSERT_EQUAL(viewer.runechats.len, 1, "The helper didn't send to a viewer of a visible user, so the next check shows nothing.")
	viewer.runechats.Cut()
	holder.invisibility = INVISIBILITY_MAXIMUM
	holder.runechat_to_viewers("test")
	TEST_ASSERT_EQUAL(viewer.runechats.len, 0, "An invisible user sent a blurb.")

// A user inside a locker has no x and y of its own: the viewers are counted from the locker's turf
/datum/unit_test/held_item_flash/runechat/in_container/start()
	hold_item()
	var/obj/structure/closet/locker = allocate(/obj/structure/closet)
	holder.forceMove(locker)
	TEST_ASSERT_EQUAL(holder.x, 0, "The test needs the user to have no coordinates inside the locker.")
	holder.runechat_to_viewers("test")
	TEST_ASSERT_EQUAL(viewer.runechats.len, 1, "A user in a locker sent no blurb to the viewer on the locker's turf.")

// The name is sent as it is: create_chat_message() escapes it once, so escaping it here would show "&lt;" to players
/datum/unit_test/held_item_flash/runechat/name_is_not_pre_escaped/start()
	hold_item()
	shown_item.name = "<b>x"
	shown_item.showoff(holder)
	TEST_ASSERT_EQUAL(viewer.runechats.len, 1, "No blurb for the renamed item.")
	TEST_ASSERT(findtext(viewer.runechats[1], "<b>x"), "The blurb changed the item's name.")
	TEST_ASSERT(!findtext(viewer.runechats[1], "&lt;"), "The blurb was escaped here, and would be escaped again by create_chat_message().")

// Someone stunned or restrained gets no flash or blurb, but the chat line everyone saw before is unchanged
/datum/unit_test/held_item_flash/runechat/stunned_keeps_chat_line/start()
	hold_item()
	holder.stunned = 5
	shown_item.showoff(holder)
	TEST_ASSERT_EQUAL(viewer.chat_lines.len, 1, "A stunned user's old chat line wasn't sent to the viewer.")
	TEST_ASSERT(findtext(viewer.chat_lines[1], "holds up"), "The chat line isn't the old 'holds up' line.")
	TEST_ASSERT_EQUAL(viewer.runechats.len, 0, "A stunned user sent a blurb.")
	TEST_ASSERT(!is_flashed(), "A stunned user flashed an item.")
