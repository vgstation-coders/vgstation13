/datum/unit_test/held_item_flash
	abstract_type = /datum/unit_test/held_item_flash
	var/mob/living/carbon/human/holder
	var/obj/item/shown_item

/datum/unit_test/held_item_flash/proc/hold_item(item_type = /obj/item/weapon/pen)
	holder = allocate(/mob/living/carbon/human)
	shown_item = allocate(item_type)
	holder.put_in_hands(shown_item)
	TEST_ASSERT(holder.is_holding_item(shown_item), "The test item wasn't put in a hand.")

/datum/unit_test/held_item_flash/plain_flash/start()
	hold_item()
	var/overlays_before = holder.overlays.len
	var/vis_flags_before = shown_item.vis_flags
	var/screen_loc_before = shown_item.screen_loc
	shown_item.showoff(holder)
	var/mutable_appearance/copy = holder.object_flash_copy
	TEST_ASSERT_NOTNULL(copy, "A held item that was shown off isn't flashed.")
	// A held item is a HUD object, which isn't drawn from vis_contents, so the flash is a copy on the overlays
	TEST_ASSERT(!(shown_item in holder.vis_contents), "The plain flash put the item itself in vis_contents.")
	TEST_ASSERT(copy.plane == FLOAT_PLANE && copy.layer > holder.layer, "The copy isn't drawn above the user's body.")
	TEST_ASSERT(shown_item.vis_flags == vis_flags_before && shown_item.screen_loc == screen_loc_before && !shown_item.pixel_x, "The flash changed the item.")
	shown_item.showoff(holder)
	TEST_ASSERT(holder.object_flash_copy == copy && holder.overlays.len == overlays_before + 1, "A second flash stacked another copy.")
	// The flash ends from a spawn() that a test can't wait for, so run its cleanup directly
	end_flash_object_animation(holder, shown_item, null, vis_flags_before, 0, 0, copy)
	TEST_ASSERT(!holder.object_flash_copy && holder.overlays.len == overlays_before, "The copy stayed on the user after the flash ended.")
	TEST_ASSERT(flash_object_sound(TRUE) && !flash_object_sound(FALSE), "Only the flash with hands should make a sound.")

// IDs and emags used in hand keep the hand sprite, but showing them off is the plain flash
/datum/unit_test/held_item_flash/id_hands/start()
	for(var/item_type in list(/obj/item/weapon/card/id, /obj/item/weapon/card/emag))
		hold_item(item_type)
		var/overlays_before = holder.overlays.len
		shown_item.attack_self(holder)
		TEST_ASSERT((shown_item in holder.vis_contents) && holder.overlays.len == overlays_before + 1 && shown_item.pixel_x, "Using [shown_item] in hand lost its flash with the hand sprite.")
		hold_item(item_type)
		shown_item.showoff(holder)
		TEST_ASSERT(holder.object_flash_copy && !(shown_item in holder.vis_contents), "Showing off [shown_item] used the flash with hands.")

/datum/unit_test/held_item_flash/no_flash/start()
	for(var/case in list("stunned", "restrained", "abstract", "invisible item", "invisible user", "borg", "mommi"))
		hold_item()
		var/mob/living/shower = holder
		var/obj/item/tool = shown_item
		switch(case)
			if("stunned")
				holder.stunned = 5
			if("restrained")
				holder.timestopped = TRUE // Makes restrained() true without a restraint dropping the item
			if("abstract")
				tool.abstract = TRUE
			if("invisible item")
				tool.invisibility = INVISIBILITY_MAXIMUM
			if("invisible user")
				holder.invisibility = INVISIBILITY_MAXIMUM
			if("borg")
				var/mob/living/silicon/robot/borg = allocate(/mob/living/silicon/robot)
				tool = allocate(/obj/item/weapon/pen)
				tool.forceMove(borg)
				borg.module_state_1 = tool
				borg.module_active = tool
				shower = borg
			if("mommi")
				var/mob/living/silicon/robot/mommi/chassis = allocate(/mob/living/silicon/robot/mommi)
				chassis.module = new /obj/item/weapon/robot_module/mommi(chassis)
				tool = allocate(/obj/item/weapon/pen)
				tool.forceMove(chassis)
				chassis.tool_state = tool
				chassis.module_active = tool
				shower = chassis
		// Borgs and MoMMIs count their module slots as held, but nothing is in their hands
		TEST_ASSERT(shower.is_holding_item(tool), "The [case] test doesn't hold the item, so it shows nothing.")
		tool.showoff(shower)
		TEST_ASSERT(!shower.object_flash_copy && !(tool in shower.vis_contents), "The [case] case flashed an item.")

/datum/unit_test/held_item_flash/deleted_mid_flash/start()
	for(var/deleted in list("item", "user"))
		hold_item()
		shown_item.showoff(holder)
		var/mutable_appearance/copy = holder.object_flash_copy
		TEST_ASSERT_NOTNULL(copy, "The item wasn't flashed.")
		var/overlays_with_copy = holder.overlays.len
		qdel(deleted == "item" ? shown_item : holder)
		// A deleted object is still a non-null reference until it is garbage collected, as in real use
		end_flash_object_animation(holder, shown_item, null, 0, 0, 0, copy)
		TEST_ASSERT(!holder.object_flash_copy && !holder.vis_contents.len, "Deleting the [deleted] mid-flash left the flash behind.")
		TEST_ASSERT(deleted == "user" || holder.overlays.len < overlays_with_copy, "The copy stayed on the user after the item was deleted.")

// A unit test mob has no client, so this one records what it would be shown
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

/datum/unit_test/held_item_flash/runechat/start()
	hold_item()
	var/mob/living/carbon/human/runechat_probe/viewer = allocate(/mob/living/carbon/human/runechat_probe)
	var/mob/living/carbon/human/runechat_probe/muted = allocate(/mob/living/carbon/human/runechat_probe)
	muted.sees_runechat = FALSE
	shown_item.showoff(holder)
	TEST_ASSERT_EQUAL(viewer.runechats.len, 1, "A viewer with runechat on didn't get one blurb.")
	TEST_ASSERT_EQUAL(viewer.runechats[1], "holds up the pen", "The blurb isn't worded like the chat line.")
	TEST_ASSERT(findtext(viewer.chat_lines[1], "holds up the pen."), "The chat line isn't worded like the blurb.")
	TEST_ASSERT_EQUAL(muted.runechats.len, 0, "A viewer with runechat off got the blurb.")
	shown_item.showoff(holder)
	TEST_ASSERT_EQUAL(viewer.runechats.len, 1, "A refused flash still sent a blurb.")
	end_flash_object_animation(holder, shown_item, null, 0, 0, 0, holder.object_flash_copy)
	shown_item.name = "Captain's pen"
	shown_item.showoff(holder)
	TEST_ASSERT_EQUAL(viewer.runechats[2], "holds up Captain's pen", "A proper noun got an article.")
	holder.invisibility = INVISIBILITY_MAXIMUM
	holder.runechat_to_viewers("test")
	TEST_ASSERT_EQUAL(viewer.runechats.len, 2, "An invisible user sent a blurb.")
	holder.invisibility = 0
	// A mob inside a locker has no x and y of its own
	holder.forceMove(allocate(/obj/structure/closet))
	holder.runechat_to_viewers("test")
	TEST_ASSERT_EQUAL(viewer.runechats.len, 3, "A user in a locker sent no blurb.")

/datum/unit_test/held_item_flash/invisible_item_joke/start()
	hold_item()
	var/mob/living/carbon/human/runechat_probe/viewer = allocate(/mob/living/carbon/human/runechat_probe)
	holder.gender = MALE
	shown_item.name = "secret widget"
	shown_item.invisibility = INVISIBILITY_MAXIMUM
	shown_item.showoff(holder)
	TEST_ASSERT(findtext(viewer.chat_lines[1], "holds up his empty hand with great confidence."), "The chat line isn't the joke line.")
	TEST_ASSERT(!findtext(viewer.chat_lines[1], "secret widget"), "The chat line names the invisible item.")
	TEST_ASSERT_EQUAL(viewer.runechats[1], "holds up his empty hand with great confidence.", "The blurb isn't the joke line.")
	TEST_ASSERT(!holder.object_flash_copy, "An invisible item was flashed.")
