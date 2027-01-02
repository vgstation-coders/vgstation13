/datum/unit_test/stickers
	abstract_type = /datum/unit_test/stickers
	var/body_problem

/datum/unit_test/stickers/sticks_to_obj/start()
	var/obj/structure/closet/crate/target = allocate(/obj/structure/closet/crate)
	var/obj/item/weapon/sticker/decorative/heart/sticker = allocate(/obj/item/weapon/sticker/decorative/heart)

	sticker.stick_to(target, null)

	TEST_ASSERT_EQUAL(sticker.stuck_to, target, "Sticking a decorative sticker onto an obj did not record stuck_to.")
	TEST_ASSERT_NULL(sticker.loc, "A stuck decorative sticker was not moved into nullspace.")
	TEST_ASSERT(target.stuck_stickers && (sticker in target.stuck_stickers), "Sticking a decorative sticker onto an obj did not register it with the target.")
	TEST_ASSERT(sticker in target.vis_contents, "Sticking a decorative sticker onto an obj did not add it to the obj's vis_contents.")
	TEST_ASSERT_EQUAL(sticker.mouse_opacity, 0, "A stuck decorative sticker could still be clicked directly instead of passing clicks through to its host.")

// KEEP_TOGETHER on the host would pull its other-plane overlays (glowing eyes, lights) onto its plane.
/datum/unit_test/stickers/sticker_leaves_host_appearance_alone/start()
	var/obj/structure/closet/crate/target = allocate(/obj/structure/closet/crate)
	var/obj/item/weapon/sticker/decorative/heart/sticker = allocate(/obj/item/weapon/sticker/decorative/heart)

	sticker.stick_to(target, null)

	TEST_ASSERT(!(target.appearance_flags & KEEP_TOGETHER), "Sticking a decorative sticker set KEEP_TOGETHER on its host.")

/datum/unit_test/stickers/stuck_note_stays_clickable/start()
	var/obj/structure/closet/crate/target = allocate(/obj/structure/closet/crate)
	var/obj/item/weapon/sticker/note/note = allocate(/obj/item/weapon/sticker/note)

	note.stick_to(target, null)

	TEST_ASSERT_EQUAL(note.mouse_opacity, 1, "A stuck sticky note was not clickable.")

/datum/unit_test/stickers/survives_host_update_icon/start()
	var/obj/structure/closet/crate/target = allocate(/obj/structure/closet/crate)
	var/obj/item/weapon/sticker/decorative/heart/sticker = allocate(/obj/item/weapon/sticker/decorative/heart)

	sticker.stick_to(target, null)
	target.update_icon()

	TEST_ASSERT(sticker in target.vis_contents, "A sticker's host calling update_icon() removed it from vis_contents.")

/datum/unit_test/stickers/held_hand_sticking_empties_hand/start()
	var/obj/structure/closet/crate/target = allocate(/obj/structure/closet/crate)
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human)
	var/obj/item/weapon/sticker/decorative/heart/sticker = allocate(/obj/item/weapon/sticker/decorative/heart)

	user.put_in_hands(sticker)
	TEST_ASSERT_EQUAL(user.get_active_hand(), sticker, "Test setup failed to put the sticker in the user's hand.")

	sticker.stick_to(target, user)

	TEST_ASSERT_EQUAL(sticker.stuck_to, target, "Sticking a held sticker did not record stuck_to.")
	TEST_ASSERT_NULL(user.get_active_hand(), "Sticking a sticker from a user's hand did not empty that hand.")

/datum/unit_test/stickers/dispenser_refill/start()
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human)
	var/obj/item/weapon/storage/fancy/sticker_dispenser/sticker_pack/pack = allocate(/obj/item/weapon/storage/fancy/sticker_dispenser/sticker_pack)
	var/obj/item/weapon/sticker/decorative/heart/sticker = allocate(/obj/item/weapon/sticker/decorative/heart)
	pack.take_one(user) // the pack spawns full; free up a slot to refill
	var/slots_before = pack.contents.len

	var/resolved = sticker.preattack(pack, user, 1, null)
	TEST_ASSERT_EQUAL(resolved, 0, "preattack() unexpectedly handled a sticker click onto a dispenser with room to spare.")

	// attackby() itself reads the global usr for an unrelated, pre-existing check (breakable.dm's
	// valid_item_attack) that has no stand-in outside a real click, so this exercises the same tail
	// call (handle_item_insertion) attackby makes once past the dispenser's old blanket sticker refusal.
	TEST_ASSERT(pack.handle_item_insertion(sticker), "Clicking a loose sticker onto its dispenser with room to spare did not insert it.")
	TEST_ASSERT_EQUAL(pack.contents.len, slots_before + 1, "Clicking a loose sticker onto its dispenser did not refill it.")
	TEST_ASSERT_EQUAL(sticker.loc, pack, "Clicking a loose sticker onto its dispenser did not move it into the dispenser's contents.")

/datum/unit_test/stickers/acetone_removal/start()
	var/obj/structure/closet/crate/target = allocate(/obj/structure/closet/crate)
	var/obj/item/weapon/sticker/decorative/heart/sticker = allocate(/obj/item/weapon/sticker/decorative/heart)
	var/obj/item/weapon/reagent_containers/glass/beaker/bottle = allocate(/obj/item/weapon/reagent_containers/glass/beaker)

	sticker.stick_to(target, null)

	bottle.reagents.add_reagent(ACETONE, 10)
	bottle.reagents.reaction(target, TOUCH)

	TEST_ASSERT(QDELETED(sticker), "Acetone did not destroy a sticker stuck to an obj.")
	TEST_ASSERT(!(sticker in target.vis_contents), "Acetone-dissolved sticker left itself behind in the obj's vis_contents.")

/datum/unit_test/stickers/acetone_splash_removes_every_sticker/start()
	var/obj/structure/largecrate/target = allocate(/obj/structure/largecrate)
	var/obj/item/weapon/sticker/decorative/heart/heart = allocate(/obj/item/weapon/sticker/decorative/heart)
	var/obj/item/weapon/sticker/decorative/sun/sun = allocate(/obj/item/weapon/sticker/decorative/sun)
	var/obj/item/weapon/reagent_containers/glass/beaker/beaker = allocate(/obj/item/weapon/reagent_containers/glass/beaker)

	heart.stick_to(target, null)
	sun.stick_to(target, null)
	beaker.reagents.add_reagent(ACETONE, 30)
	splash_sub(beaker.reagents, target, -1)

	TEST_ASSERT(!length(target.stuck_stickers), "Splashing acetone left stickers registered on the crate.")
	TEST_ASSERT(QDELETED(heart), "Splashing acetone did not destroy the first sticker.")
	TEST_ASSERT(QDELETED(sun), "Splashing acetone did not destroy the second sticker.")

/datum/unit_test/stickers/acetone_splash_on_stuck_items_themselves/start()
	var/obj/structure/largecrate/target = allocate(/obj/structure/largecrate)
	var/obj/item/weapon/paper/paper = allocate(/obj/item/weapon/paper)
	var/obj/item/weapon/sticker/note/note = allocate(/obj/item/weapon/sticker/note)
	var/obj/item/weapon/reagent_containers/glass/beaker/beaker = allocate(/obj/item/weapon/reagent_containers/glass/beaker)

	paper.glue_act(1 SECONDS, GLUE_STATE_PERMA)
	paper.stick_to(target, null)
	note.stick_to(target, null)

	beaker.reagents.add_reagent(ACETONE, 30)
	splash_sub(beaker.reagents, paper, 10)
	splash_sub(beaker.reagents, note, 10)

	TEST_ASSERT_NULL(paper.stuck_to, "Splashing acetone on stuck paper did not free it.")
	TEST_ASSERT(!QDELETED(paper), "Splashing acetone on stuck paper deleted it.")
	TEST_ASSERT_EQUAL(paper.current_glue_state, GLUE_STATE_NONE, "Splashing acetone on stuck paper left its glue.")
	TEST_ASSERT_EQUAL(get_turf(paper), get_turf(target), "Acetone-freed paper did not land on its host's turf.")
	TEST_ASSERT(QDELETED(note), "Splashing acetone on a stuck note did not destroy it.")

/datum/unit_test/stickers/note_write_length_limit/start()
	var/obj/item/weapon/sticker/note/note = allocate(/obj/item/weapon/sticker/note)
	var/long_text = ""
	for(var/i in 1 to 40)
		long_text += "0123456789"

	note.set_note_text(long_text)

	TEST_ASSERT(length(note.info) <= 128, "A sticky note's text was not capped to the 128 character budget (got [length(note.info)] characters).")
	TEST_ASSERT_EQUAL(note.icon_state, "postit_writing", "Writing plain text on a sticky note did not switch it to the written icon state.")

/datum/unit_test/stickers/ribbon_label_obj/start()
	var/obj/structure/closet/crate/target = allocate(/obj/structure/closet/crate)
	var/obj/item/weapon/sticker/ribbon/first_place/ribbon = allocate(/obj/item/weapon/sticker/ribbon/first_place)
	target.name = "crate"

	ribbon.stick_to(target, null)
	TEST_ASSERT_EQUAL(target.name, "crate (1st Place)", "Sticking a 1st place ribbon onto an obj did not append its label.")
	TEST_ASSERT_EQUAL(target.sticker_ribbon, ribbon, "Sticking a ribbon onto an obj did not record it as the obj's active ribbon.")

	ribbon.destroy_while_stuck()
	TEST_ASSERT_EQUAL(target.name, "crate", "Removing a ribbon did not restore the obj's original name.")
	TEST_ASSERT_NULL(target.sticker_ribbon, "Removing a ribbon did not clear the obj's active ribbon reference.")
	TEST_ASSERT_NULL(target.labeled, "Removing a ribbon did not clear the obj's labeled var.")

/datum/unit_test/stickers/ribbon_label_human/start()
	var/mob/living/carbon/human/subject = allocate(/mob/living/carbon/human)
	var/obj/item/weapon/sticker/ribbon/first_place/ribbon = allocate(/obj/item/weapon/sticker/ribbon/first_place)

	ribbon.stick_to(subject, null)
	TEST_ASSERT(findtext(subject.name, "(1st Place)"), "Sticking a 1st place ribbon onto a human did not append its label.")

	var/name_after_stick = subject.name
	subject.update_name()
	TEST_ASSERT_EQUAL(subject.name, name_after_stick, "Recomputing a human's name while ribboned lost or doubled the ribbon's label.")

	ribbon.destroy_while_stuck()
	TEST_ASSERT(!findtext(subject.name, "(1st Place)"), "Removing a ribbon from a human left its label in the name.")
	TEST_ASSERT_NULL(subject.sticker_ribbon, "Removing a ribbon from a human did not clear the active ribbon reference.")

/datum/unit_test/stickers/ribbon_second_replaces_first/start()
	var/obj/structure/closet/crate/target = allocate(/obj/structure/closet/crate)
	var/obj/item/weapon/sticker/ribbon/first_place/first = allocate(/obj/item/weapon/sticker/ribbon/first_place)
	var/obj/item/weapon/sticker/ribbon/second_place/second = allocate(/obj/item/weapon/sticker/ribbon/second_place)
	target.name = "crate"

	first.stick_to(target, null)
	second.stick_to(target, null)

	TEST_ASSERT(QDELETED(first), "Sticking a second ribbon did not destroy the first.")
	TEST_ASSERT_EQUAL(target.sticker_ribbon, second, "Sticking a second ribbon did not become the obj's active ribbon.")
	TEST_ASSERT_EQUAL(target.name, "crate (2nd Place)", "Sticking a second ribbon left the first ribbon's label behind.")

/datum/unit_test/stickers/ribbon_remove_label_destroys_ribbon/start()
	var/obj/structure/closet/crate/target = allocate(/obj/structure/closet/crate)
	var/obj/item/weapon/sticker/ribbon/first_place/ribbon = allocate(/obj/item/weapon/sticker/ribbon/first_place)
	target.name = "crate"

	ribbon.stick_to(target, null)
	target.remove_label()

	TEST_ASSERT(QDELETED(ribbon), "Removing a host's label while ribboned did not destroy the ribbon.")
	TEST_ASSERT_NULL(target.sticker_ribbon, "Removing a host's label did not clear the active ribbon reference.")
	TEST_ASSERT_EQUAL(target.name, "crate", "Removing a host's label while ribboned left the label text behind.")

// set_labeled() clears the old label through remove_label() first, which destroys the ribbon;
// the new label is applied right after and must survive that.
/datum/unit_test/stickers/ribbon_relabel_survives_ribbon_removal/start()
	var/obj/structure/closet/crate/target = allocate(/obj/structure/closet/crate)
	var/obj/item/weapon/sticker/ribbon/first_place/ribbon = allocate(/obj/item/weapon/sticker/ribbon/first_place)
	target.name = "crate"

	ribbon.stick_to(target, null)
	target.set_labeled("Spare Parts")

	TEST_ASSERT(QDELETED(ribbon), "Relabeling a ribboned host did not destroy the ribbon.")
	TEST_ASSERT_NULL(target.sticker_ribbon, "Relabeling a ribboned host did not clear the active ribbon reference.")
	TEST_ASSERT_EQUAL(target.name, "crate (Spare Parts)", "Relabeling a ribboned host wiped the new label instead of applying it.")

/datum/unit_test/stickers/ribbon_survives_matching_hand_label/start()
	var/obj/structure/closet/crate/target = allocate(/obj/structure/closet/crate)
	var/obj/item/weapon/sticker/ribbon/first_place/ribbon = allocate(/obj/item/weapon/sticker/ribbon/first_place)
	target.name = "crate"
	target.set_labeled("1st Place")

	ribbon.stick_to(target, null)

	TEST_ASSERT(!QDELETED(ribbon), "A ribbon was destroyed while replacing a hand label with the same text.")
	TEST_ASSERT_EQUAL(target.sticker_ribbon, ribbon, "A ribbon replacing a same-text hand label was not recorded as the active ribbon.")
	TEST_ASSERT_EQUAL(target.name, "crate (1st Place)", "A ribbon replacing a same-text hand label left the wrong name.")

/datum/unit_test/stickers/note_examine_shows_written_text/start()
	var/obj/item/weapon/sticker/note/note = allocate(/obj/item/weapon/sticker/note)
	note.set_note_text("Meet at the bar")

	TEST_ASSERT(findtext(note.note_text_line(), "Meet at the bar"), "A sticky note's examine text did not contain what was written on it.")

/datum/unit_test/stickers/note_second_stamp_refused/start()
	var/obj/item/weapon/sticker/note/note = allocate(/obj/item/weapon/sticker/note)
	var/obj/item/weapon/stamp/denied/first_stamp = allocate(/obj/item/weapon/stamp/denied)
	var/obj/item/weapon/stamp/captain/second_stamp = allocate(/obj/item/weapon/stamp/captain)

	note.stamp_note(first_stamp, null)
	TEST_ASSERT_EQUAL(note.icon_state, "postit_denied", "Stamping a blank sticky note did not set its icon.")

	note.stamp_note(second_stamp, null)
	TEST_ASSERT_EQUAL(note.stamped_with, "DENIED", "Stamping an already-stamped sticky note overwrote its stamp.")
	TEST_ASSERT_EQUAL(note.icon_state, "postit_denied", "Stamping an already-stamped sticky note changed its icon.")

/datum/unit_test/stickers/note_text_no_double_encoding/start()
	var/obj/item/weapon/sticker/note/note = allocate(/obj/item/weapon/sticker/note)

	note.set_note_text("it's a test")
	TEST_ASSERT_EQUAL(html_decode(note.info), "it's a test", "Writing an apostrophe onto a sticky note did not round-trip through encode/decode intact.")

	note.set_note_text(html_decode(note.info))
	TEST_ASSERT_EQUAL(html_decode(note.info), "it's a test", "Re-writing a sticky note with its own decoded text double-encoded the apostrophe.")

/datum/unit_test/stickers/postit_pad_refill/start()
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human)
	var/obj/item/weapon/storage/fancy/sticker_dispenser/postit_pad/pad = allocate(/obj/item/weapon/storage/fancy/sticker_dispenser/postit_pad)
	var/obj/item/weapon/sticker/note/note = allocate(/obj/item/weapon/sticker/note)
	pad.take_one(user) // the pad spawns full; free up a slot to refill
	var/slots_before = pad.contents.len

	TEST_ASSERT(pad.handle_item_insertion(note), "Clicking a loose sticky note onto its pad with room to spare did not insert it.")
	TEST_ASSERT_EQUAL(pad.contents.len, slots_before + 1, "Clicking a loose sticky note onto its pad did not refill it.")
	TEST_ASSERT_EQUAL(note.loc, pad, "Clicking a loose sticky note onto its pad did not move it into the pad's contents.")

/datum/unit_test/stickers/postit_pad_accepts_near_full_refill/start()
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human)
	var/obj/item/weapon/storage/fancy/sticker_dispenser/postit_pad/pad = allocate(/obj/item/weapon/storage/fancy/sticker_dispenser/postit_pad)

	pad.take_one(user) // pad is now at 19/20; user holds the 20th note
	var/obj/item/weapon/sticker/note/note = user.get_active_hand()
	TEST_ASSERT_EQUAL(pad.contents.len, 19, "Test setup failed to bring the pad down to 19/20 notes.")

	TEST_ASSERT(pad.can_be_inserted(note, 1), "A sticky note pad at 19/20 refused accepting its 20th note back.")
	TEST_ASSERT(pad.handle_item_insertion(note), "Clicking a loose sticky note onto a pad at 19/20 did not insert it.")
	TEST_ASSERT_EQUAL(pad.contents.len, 20, "Inserting the 20th note into a pad at 19/20 did not fill it back up.")

/datum/unit_test/stickers/refuses_sticking_onto_stuck_paper/start()
	var/obj/structure/closet/crate/target = allocate(/obj/structure/closet/crate)
	var/obj/item/weapon/paper/host_paper = allocate(/obj/item/weapon/paper)
	var/obj/item/weapon/sticker/decorative/heart/sticker = allocate(/obj/item/weapon/sticker/decorative/heart)

	host_paper.stick_to(target, null)
	var/refusal = sticker.get_stick_refusal(host_paper, null)

	TEST_ASSERT(refusal, "A sticker was not refused when clicked onto an already-stuck paper.")

/datum/unit_test/stickers/cap_refuses_ninth/start()
	var/obj/structure/closet/crate/target = allocate(/obj/structure/closet/crate)
	for(var/i in 1 to 8)
		var/obj/item/weapon/sticker/decorative/heart/sticker = allocate(/obj/item/weapon/sticker/decorative/heart)
		sticker.stick_to(target, null)

	var/obj/item/weapon/sticker/decorative/heart/ninth = allocate(/obj/item/weapon/sticker/decorative/heart)
	var/refusal = ninth.get_stick_refusal(target, null)

	TEST_ASSERT(refusal, "A host already at the 8-sticker cap did not refuse a 9th sticker.")
	TEST_ASSERT_EQUAL(length(target.stuck_stickers), 8, "A host's sticker count changed while probing the cap with a refused sticker.")

/datum/unit_test/stickers/host_qdel_deletes_stickers/start()
	var/obj/structure/closet/crate/target = allocate(/obj/structure/closet/crate)
	var/obj/item/weapon/sticker/decorative/heart/sticker = allocate(/obj/item/weapon/sticker/decorative/heart)

	sticker.stick_to(target, null)
	qdel(target)

	TEST_ASSERT(QDELETED(sticker), "Deleting a sticker's host did not delete the sticker stuck to it.")

/datum/unit_test/stickers/changeturf_clears_stickers/start()
	var/turf/target = get_test_centre()
	var/obj/item/weapon/sticker/decorative/heart/sticker = allocate(/obj/item/weapon/sticker/decorative/heart)

	sticker.stick_to(target, null)
	target.ChangeTurf(target.type)

	TEST_ASSERT(QDELETED(sticker), "ChangeTurf on a turf with a stuck sticker did not destroy the sticker.")

/datum/unit_test/stickers/host_qdel_leaves_paperwork_on_turf/start()
	var/obj/structure/closet/crate/target = allocate(/obj/structure/closet/crate)
	var/turf/target_turf = get_turf(target)
	var/obj/item/weapon/paper/paper = allocate(/obj/item/weapon/paper)

	paper.stick_to(target, null)
	qdel(target)

	TEST_ASSERT(!QDELETED(paper), "Deleting a paper's host deleted the paper instead of leaving it behind.")
	TEST_ASSERT_NULL(paper.stuck_to, "Deleting a paper's host left the paper still recorded as stuck.")
	TEST_ASSERT_EQUAL(get_turf(paper), target_turf, "Deleting a paper's host did not leave the paper on the host's turf.")

/datum/unit_test/stickers/changeturf_leaves_paperwork_on_turf/start()
	var/turf/target = get_test_centre()
	var/obj/item/weapon/paper/paper = allocate(/obj/item/weapon/paper)

	paper.stick_to(target, null)
	target.ChangeTurf(target.type)

	TEST_ASSERT(!QDELETED(paper), "ChangeTurf on a turf with a stuck paper deleted the paper instead of leaving it behind.")
	TEST_ASSERT_NULL(paper.stuck_to, "ChangeTurf on a turf with a stuck paper left the paper still recorded as stuck.")
	TEST_ASSERT_EQUAL(get_turf(paper), target, "ChangeTurf on a turf with a stuck paper did not leave the paper on the turf.")

// KEEP_TOGETHER on a turf makes BYOND stop drawing its vis_contents.
/datum/unit_test/stickers/turf_host_renders_without_keep_together/start()
	var/turf/target = get_test_centre()
	var/obj/item/weapon/sticker/decorative/heart/sticker = allocate(/obj/item/weapon/sticker/decorative/heart)

	sticker.stick_to(target, null)

	TEST_ASSERT_EQUAL(sticker.layer, FLOAT_LAYER, "A sticker stuck to a turf did not float above the turf's own layer.")
	TEST_ASSERT(sticker.vis_flags & VIS_INHERIT_PLANE, "A sticker stuck to a turf did not inherit the turf's plane.")
	TEST_ASSERT(!(target.appearance_flags & KEEP_TOGETHER), "Sticking a sticker onto a turf set KEEP_TOGETHER on it, which makes BYOND drop the sticker from rendering.")
	TEST_ASSERT(sticker in target.vis_contents, "Sticking a sticker onto a turf did not add it to the turf's vis_contents.")

/datum/unit_test/stickers/heat_destroys_stuck_stickers/start()
	var/turf/target = get_test_centre()
	var/obj/item/weapon/sticker/decorative/heart/sticker = allocate(/obj/item/weapon/sticker/decorative/heart)

	sticker.stick_to(target, null)
	target.destroy_heat_stuck_stickers(T0C + 20)
	TEST_ASSERT(!QDELETED(sticker), "A sticker was destroyed by heat well below the 120C threshold.")

	target.destroy_heat_stuck_stickers(T0C + 121)
	TEST_ASSERT(QDELETED(sticker), "Calling the turf heat hook above 120C did not destroy a sticker stuck to the turf.")

// Heat destroys everything stuck to the turf outright, paperwork included, unlike a host's plain destruction/retyping.
/datum/unit_test/stickers/heat_destroys_stuck_paperwork/start()
	var/turf/target = get_test_centre()
	var/obj/item/weapon/paper/paper = allocate(/obj/item/weapon/paper)

	paper.stick_to(target, null)
	target.destroy_heat_stuck_stickers(T0C + 121)

	TEST_ASSERT(QDELETED(paper), "Calling the turf heat hook above 120C did not destroy a paper stuck to the turf.")

/datum/unit_test/stickers/glued_paper_sticks_to_obj_and_leaves_hand/start()
	var/obj/structure/closet/crate/target = allocate(/obj/structure/closet/crate)
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human)
	var/obj/item/weapon/paper/paper = allocate(/obj/item/weapon/paper)

	user.put_in_hands(paper)
	paper.glue_act(1 SECONDS, GLUE_STATE_TEMP)
	TEST_ASSERT_EQUAL(paper.current_glue_state, GLUE_STATE_TEMP, "Test setup failed to glue the paper.")
	TEST_ASSERT(paper.cant_drop, "Test setup failed to make the glued paper stick to the user's hand.")

	var/resolved = paper.preattack(target, user, 1, null)

	TEST_ASSERT(resolved, "Clicking a glued paper onto a closet did not report the click as handled.")
	TEST_ASSERT_EQUAL(paper.stuck_to, target, "Clicking a glued paper onto a closet did not stick it.")
	TEST_ASSERT(paper in target.stuck_stickers, "Sticking a glued paper onto a closet did not register it with the target.")
	TEST_ASSERT_NULL(user.get_active_hand(), "Sticking a glued paper did not leave the user's hand.")
	TEST_ASSERT(!paper.cant_drop, "A paper stuck to a host still reported cant_drop.")

/datum/unit_test/stickers/unglued_paper_click_does_not_stick/start()
	var/obj/structure/closet/crate/target = allocate(/obj/structure/closet/crate)
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human)
	var/obj/item/weapon/paper/paper = allocate(/obj/item/weapon/paper)

	user.put_in_hands(paper)
	var/resolved = paper.preattack(target, user, 1, null)

	TEST_ASSERT(!resolved, "preattack() on an unglued paper unexpectedly claimed to handle a click.")
	TEST_ASSERT_NULL(paper.stuck_to, "An unglued paper stuck to a target it was merely clicked onto.")
	TEST_ASSERT_EQUAL(user.get_active_hand(), paper, "Clicking a target with an unglued paper removed it from the user's hand.")

/datum/unit_test/stickers/glued_photo_sticks_and_peels/start()
	var/obj/structure/closet/crate/target = allocate(/obj/structure/closet/crate)
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human)
	var/obj/item/weapon/photo/photo = allocate(/obj/item/weapon/photo)

	user.put_in_hands(photo)
	photo.glue_act(1 SECONDS, GLUE_STATE_TEMP)
	var/resolved = photo.preattack(target, user, 1, null)

	TEST_ASSERT(resolved, "Clicking a glued photo onto a closet did not report the click as handled.")
	TEST_ASSERT_EQUAL(photo.stuck_to, target, "Clicking a glued photo onto a closet did not stick it.")
	TEST_ASSERT(photo in target.stuck_stickers, "Sticking a glued photo onto a closet did not register it with the target.")

	user.a_intent = I_HELP
	photo.attack_hand(user)

	TEST_ASSERT_NULL(photo.stuck_to, "A help-intent empty-hand click did not peel a temp-glued photo off its host.")
	TEST_ASSERT_EQUAL(user.get_active_hand(), photo, "Peeling a temp-glued photo did not put it back in the user's hand.")
	TEST_ASSERT_EQUAL(photo.current_glue_state, GLUE_STATE_NONE, "Peeling a temp-glued photo did not consume its glue.")

/datum/unit_test/stickers/temp_glued_paper_peels_and_consumes_glue/start()
	var/obj/structure/closet/crate/target = allocate(/obj/structure/closet/crate)
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human)
	var/obj/item/weapon/paper/paper = allocate(/obj/item/weapon/paper)

	paper.glue_act(1 SECONDS, GLUE_STATE_TEMP)
	paper.stick_to(target, null)
	user.a_intent = I_HELP

	paper.attack_hand(user)

	TEST_ASSERT_NULL(paper.stuck_to, "A help-intent empty-hand click did not peel a temp-glued paper off its host.")
	TEST_ASSERT_EQUAL(user.get_active_hand(), paper, "Peeling a temp-glued paper did not put it back in the user's hand.")
	TEST_ASSERT_EQUAL(paper.current_glue_state, GLUE_STATE_NONE, "Peeling a temp-glued paper did not consume its glue.")

/datum/unit_test/stickers/perma_glued_paper_refuses_to_peel/start()
	var/obj/structure/closet/crate/target = allocate(/obj/structure/closet/crate)
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human)
	var/obj/item/weapon/paper/paper = allocate(/obj/item/weapon/paper)

	paper.glue_act(-1, GLUE_STATE_PERMA)
	paper.stick_to(target, null)
	user.a_intent = I_HELP

	paper.attack_hand(user)

	TEST_ASSERT_EQUAL(paper.stuck_to, target, "A help-intent click peeled a perma-glued paper off its host.")
	TEST_ASSERT_EQUAL(paper.current_glue_state, GLUE_STATE_PERMA, "Attempting to peel a perma-glued paper changed its glue state.")

/datum/unit_test/stickers/acetone_unsticks_paper_without_deleting_it/start()
	var/obj/structure/closet/crate/target = allocate(/obj/structure/closet/crate)
	var/obj/item/weapon/paper/paper = allocate(/obj/item/weapon/paper)
	var/obj/item/weapon/reagent_containers/glass/beaker/bottle = allocate(/obj/item/weapon/reagent_containers/glass/beaker)

	paper.glue_act(-1, GLUE_STATE_PERMA)
	paper.stick_to(target, null)

	bottle.reagents.add_reagent(ACETONE, 10)
	bottle.reagents.reaction(target, TOUCH)

	TEST_ASSERT(!QDELETED(paper), "Acetone deleted a stuck paper instead of just unsticking it.")
	TEST_ASSERT_NULL(paper.stuck_to, "Acetone did not detach a stuck paper from its host.")
	TEST_ASSERT_EQUAL(paper.current_glue_state, GLUE_STATE_NONE, "Acetone did not remove the glue from an unstuck paper.")
	TEST_ASSERT_EQUAL(get_turf(paper), get_turf(target), "Acetone-unstuck paper was not left on its host's turf.")

/datum/unit_test/stickers/stuck_paper_still_writable_by_pen/start()
	var/obj/structure/closet/crate/target = allocate(/obj/structure/closet/crate)
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human)
	var/mob/living/carbon/human/far_user = allocate(/mob/living/carbon/human, run_loc_top_right)
	var/obj/item/weapon/paper/paper = allocate(/obj/item/weapon/paper)
	var/obj/item/weapon/pen/pen = allocate(/obj/item/weapon/pen)

	paper.glue_act(1 SECONDS, GLUE_STATE_TEMP)
	paper.stick_to(target, null)

	paper.attackby(pen, user)

	TEST_ASSERT_EQUAL(paper.stuck_to, target, "Writing on a stuck paper with a pen detached it from its host.")
	TEST_ASSERT(paper.Adjacent(user, 1), "A stuck paper's Adjacent() check refused an adjacent user, which blocks the write Topic gate.")
	TEST_ASSERT(!paper.Adjacent(far_user, 1), "A stuck paper's Adjacent() check allowed a user several tiles away to pass the write Topic gate.")

// examine() used to always report a stuck paper as too far away, since it checked Adjacent() against
// get_turf(src), which is null for a nullspace item.
/datum/unit_test/stickers/can_read_paper_range_check_uses_host/start()
	var/obj/structure/closet/crate/target = allocate(/obj/structure/closet/crate)
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human)
	var/mob/living/carbon/human/far_user = allocate(/mob/living/carbon/human, run_loc_top_right)
	var/obj/item/weapon/paper/paper = allocate(/obj/item/weapon/paper)

	paper.stick_to(target, null)

	TEST_ASSERT(user.can_read_paper(paper.stuck_to || paper), "An adjacent user could not read a stuck paper using the fixed range check.")
	TEST_ASSERT(!user.can_read_paper(paper), "can_read_paper() unexpectedly succeeded against a stuck paper's own (nullspace) location.")
	TEST_ASSERT(!far_user.can_read_paper(paper.stuck_to || paper), "A user several tiles away could read a stuck paper.")

/datum/unit_test/stickers/paper_transform_reset_after_unstick/start()
	var/obj/structure/closet/crate/target = allocate(/obj/structure/closet/crate)
	var/obj/item/weapon/paper/paper = allocate(/obj/item/weapon/paper)

	paper.stick_to(target, null)
	TEST_ASSERT_EQUAL(paper.transform.a, 0.5, "Sticking a paper onto a host did not apply its half-scale transform.")

	paper.detach_from_host()
	// BYOND returns a fresh identity matrix instead of null once transform has been set, so check scale instead.
	TEST_ASSERT_EQUAL(paper.transform.a, 1, "Detaching a stuck paper did not reset its transform.")

/datum/unit_test/stickers/deleting_stuck_paper_cleans_host/start()
	var/obj/structure/closet/crate/target = allocate(/obj/structure/closet/crate)
	var/obj/item/weapon/paper/paper = allocate(/obj/item/weapon/paper)

	paper.stick_to(target, null)
	qdel(paper)

	TEST_ASSERT(!length(target.stuck_stickers), "Deleting a stuck paper left it in its host's stuck_stickers.")
	TEST_ASSERT(!(paper in target.vis_contents), "Deleting a stuck paper left it in its host's vis_contents.")

/datum/unit_test/stickers/burning_stuck_paper_ashes_on_host_turf/start()
	var/obj/structure/closet/crate/target = allocate(/obj/structure/closet/crate)
	var/obj/item/weapon/paper/paper = allocate(/obj/item/weapon/paper)
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human)
	var/ashtype = paper.ashtype()

	paper.stick_to(target, null)
	var/ash_before = 0
	for(var/atom/A in get_turf(target))
		if(istype(A, ashtype))
			ash_before++
	paper.ashify_item(user)

	var/ash_after = 0
	for(var/atom/A in get_turf(target))
		if(istype(A, ashtype))
			ash_after++
	TEST_ASSERT(QDELETED(paper), "Burning a stuck paper did not destroy it.")
	TEST_ASSERT_EQUAL(ash_after - ash_before, 1, "Burning a stuck paper did not leave ashes on its host's turf.")

/datum/unit_test/stickers/cutting_stuck_id_photo_drops_photos_on_host_turf/start()
	var/obj/structure/closet/crate/target = allocate(/obj/structure/closet/crate)
	var/obj/item/weapon/photo/id/id_photo = allocate(/obj/item/weapon/photo/id)
	var/obj/item/tool/wirecutters/cutters = allocate(/obj/item/tool/wirecutters)
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human)

	id_photo.stick_to(target, null)
	var/photos_before = 0
	for(var/obj/item/weapon/photo/P in get_turf(target))
		photos_before++
	id_photo.attackby(cutters, user)

	var/photos_after = 0
	for(var/obj/item/weapon/photo/P in get_turf(target))
		photos_after++
	TEST_ASSERT_EQUAL(photos_after - photos_before, length(cardinal), "Cutting a stuck ID photo did not drop one photo per side on its host's turf.")

/datum/unit_test/stickers/stuck_envelope_ignores_items/start()
	var/obj/structure/closet/crate/target = allocate(/obj/structure/closet/crate)
	var/obj/item/weapon/paper/envelope/envelope = allocate(/obj/item/weapon/paper/envelope)
	var/obj/item/weapon/paper/letter = allocate(/obj/item/weapon/paper)
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human)

	envelope.stick_to(target, null)
	envelope.attackby(letter, user)

	TEST_ASSERT_NULL(envelope.contained_item, "Clicking a stuck envelope with an item put the item inside it.")

// A stuck note is in nullspace, so a shot or throw aimed at it has to go to its host instead.
/datum/unit_test/stickers/far_click_on_stuck_note_goes_to_host
	var/atom/clicked

/datum/unit_test/stickers/far_click_on_stuck_note_goes_to_host/proc/record_click(mob/user, list/modifiers, atom/target)
	clicked = target

/datum/unit_test/stickers/far_click_on_stuck_note_goes_to_host/proc/click_note(obj/item/weapon/sticker/note/note, mob/user, params)
	clicked = null
	user.register_event(/event/clickon, src, nameof(src::record_click()))
	usr = user
	note.Click(null, null, params)
	usr = null
	return clicked

/datum/unit_test/stickers/far_click_on_stuck_note_goes_to_host/start()
	var/obj/structure/closet/crate/target = allocate(/obj/structure/closet/crate)
	var/obj/item/weapon/sticker/note/note = allocate(/obj/item/weapon/sticker/note)
	var/mob/living/carbon/human/far_user = allocate(/mob/living/carbon/human, get_test_turf(2, 0))
	var/mob/living/carbon/human/far_reader = allocate(/mob/living/carbon/human, get_test_turf(2, 0))
	var/mob/living/carbon/human/near_user = allocate(/mob/living/carbon/human, get_test_turf(1, 0))
	var/mob/living/carbon/human/thrower = allocate(/mob/living/carbon/human, get_test_turf(1, 0))
	thrower.in_throw_mode = TRUE
	note.stick_to(target, null)

	TEST_ASSERT_EQUAL(click_note(note, far_user), target, "A click on a stuck note from out of reach did not go to the note's host.")
	TEST_ASSERT_EQUAL(click_note(note, thrower), target, "A throw aimed at a stuck note did not go to the note's host.")
	TEST_ASSERT_EQUAL(click_note(note, near_user), note, "A click on a stuck note from next to it did not reach the note.")
	TEST_ASSERT_EQUAL(click_note(note, far_reader, "shift=1"), note, "A shift-click on a stuck note from out of reach did not examine the note.")

/datum/unit_test/stickers/ribbon_keeps_wearer_identity/start()
	var/mob/living/carbon/human/wearer = allocate(/mob/living/carbon/human)
	var/obj/item/weapon/sticker/ribbon/first_place/ribbon = allocate(/obj/item/weapon/sticker/ribbon/first_place)
	var/obj/machinery/bot/secbot/bot = allocate(/obj/machinery/bot/secbot)
	wearer.real_name = "Ribbon Wearer"
	wearer.update_name()
	var/datum/data/record/general = new
	general.fields["name"] = wearer.real_name
	general.fields["id"] = "ribbon_keeps_wearer_identity"
	var/datum/data/record/security = new
	security.fields["id"] = general.fields["id"]
	security.fields["criminal"] = "*Arrest*"
	data_core.general += general
	data_core.security += security

	ribbon.stick_to(wearer, null)
	var/threat = bot.assess_perp(wearer)
	var/alt_name = wearer.get_alt_name()
	data_core.general -= general
	data_core.security -= security

	TEST_ASSERT_EQUAL(threat, PERP_LEVEL_ARREST, "A securitron no longer finds the arrest record of someone wearing a ribbon.")
	TEST_ASSERT_NULL(alt_name, "Someone wearing a ribbon speaks under another name ([alt_name]).")

/datum/unit_test/stickers/shuttle_carries_turf_stickers/start()
	var/turf/old_turf = get_test_turf(0, 0)
	var/turf/new_turf = get_test_turf(1, 0)
	var/obj/item/weapon/sticker/decorative/heart/sticker = allocate(/obj/item/weapon/sticker/decorative/heart)
	var/obj/item/weapon/paper/paper = allocate(/obj/item/weapon/paper)
	paper.current_glue_state = GLUE_STATE_PERMA
	sticker.stick_to(old_turf, null, "icon-x=20;icon-y=12")
	paper.stick_to(old_turf, null)
	var/sticker_x = sticker.pixel_x
	var/sticker_y = sticker.pixel_y

	// What /datum/shuttle_move/proc/move_turfs() does to each turf, then the ground put back where the shuttle was.
	new_turf.ChangeTurf(old_turf.type)
	old_turf.transfer_to(new_turf)
	old_turf.ChangeTurf(old_turf.type)

	TEST_ASSERT(!QDELETED(sticker), "A sticker on a shuttle's turf was destroyed when the shuttle moved.")
	TEST_ASSERT_EQUAL(sticker.stuck_to, new_turf, "A sticker on a shuttle's turf did not move with the shuttle.")
	TEST_ASSERT(sticker in new_turf.vis_contents, "A sticker carried by a shuttle is not shown on its new turf.")
	TEST_ASSERT(sticker.pixel_x == sticker_x && sticker.pixel_y == sticker_y, "A sticker carried by a shuttle moved from where it was stuck.")
	TEST_ASSERT_EQUAL(paper.stuck_to, new_turf, "Glued paper on a shuttle's turf did not move with the shuttle.")
	TEST_ASSERT_EQUAL(paper.current_glue_state, GLUE_STATE_PERMA, "Glued paper on a shuttle's turf lost its glue when the shuttle moved.")
	TEST_ASSERT(!length(old_turf.stuck_stickers), "The ground a shuttle left behind kept the shuttle's stickers.")

/datum/unit_test/stickers/stuck_explosive_paper_still_goes_off/start()
	var/obj/structure/closet/crate/target = allocate(/obj/structure/closet/crate)
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human)
	var/obj/item/weapon/paper/explosive/examined = allocate(/obj/item/weapon/paper/explosive)
	var/obj/item/weapon/paper/explosive/clicked = allocate(/obj/item/weapon/paper/explosive)
	user.a_intent = I_HURT
	for(var/obj/item/weapon/paper/explosive/paper in list(examined, clicked))
		paper.info = "Burn after reading."
		paper.fuse_time = 1 HOURS // The test is over, and the paper deleted, long before it would go off
		paper.stick_to(target, null)

	examined.examine(user)
	clicked.attack_hand(user)

	TEST_ASSERT_EQUAL(examined.get_examine_spot(), target, "The Examine verb would measure its distance to a stuck paper in nullspace, not to its host.")
	TEST_ASSERT(examined.detonating, "Examining stuck explosive paper from next to it did not set it off.")
	TEST_ASSERT(clicked.detonating, "Reading stuck explosive paper by clicking it did not set it off.")

/datum/unit_test/stickers/stuck_sticker_follows_host_facing/start()
	var/mob/living/carbon/human/host = allocate(/mob/living/carbon/human)
	var/obj/item/weapon/sticker/note/note = allocate(/obj/item/weapon/sticker/note)
	host.dir = SOUTH
	note.stick_to(host, null, "icon-x=20;icon-y=12")

	TEST_ASSERT_EQUAL(note.pixel_x, 4, "A sticker stuck at a positive offset did not keep its pixel_x while the host faced south.")
	TEST_ASSERT_EQUAL(note.pixel_y, -4, "A sticker stuck at a vertical offset did not keep its pixel_y at stick time.")
	TEST_ASSERT_EQUAL(note.invisibility, initial(note.invisibility), "A front sticker was hidden while its host faced south.")
	TEST_ASSERT_EQUAL(note.mouse_opacity, initial(note.mouse_opacity), "A front sticky note was not clickable while its host faced south.")

	host.change_dir(NORTH)
	TEST_ASSERT_EQUAL(note.invisibility, INVISIBILITY_MAXIMUM, "A sticker stayed visible when its host turned to face north.")
	TEST_ASSERT_EQUAL(note.mouse_opacity, 0, "A sticker stayed clickable while hidden on its host's back.")

	host.change_dir(EAST)
	TEST_ASSERT_EQUAL(note.invisibility, INVISIBILITY_MAXIMUM, "A positive-offset sticker stayed visible when turned past the side to the back.")
	TEST_ASSERT_EQUAL(note.mouse_opacity, 0, "A positive-offset sticker stayed clickable when hidden past the side.")

	host.change_dir(WEST)
	TEST_ASSERT_EQUAL(note.invisibility, initial(note.invisibility), "A positive-offset sticker was hidden when the host turned to the side it wraps toward.")
	TEST_ASSERT(note.pixel_x < 0, "A positive-offset sticker did not wrap to the screen-left side when its host faced west.")
	TEST_ASSERT(sticker_over_body(note, host, WORLD_ICON_SIZE/2 + note.stuck_py), "A sticker wrapped round to the west side of its host is not over the host ([body_problem])")
	TEST_ASSERT_EQUAL(note.mouse_opacity, initial(note.mouse_opacity), "A side-facing sticky note was not clickable again.")

	host.change_dir(SOUTH)
	TEST_ASSERT_EQUAL(note.pixel_x, 4, "A sticker did not return to its original pixel_x when its host faced south again.")
	TEST_ASSERT_EQUAL(note.invisibility, initial(note.invisibility), "A sticker stayed hidden after its host faced south again.")
	TEST_ASSERT(host.has_event(/event/after_move, note, nameof(note::update_stuck_facing())), "A sticker stuck on a mob was not listening for the host's after_move event.")

	note.detach_from_host()
	TEST_ASSERT_EQUAL(note.pixel_x, initial(note.pixel_x), "Detaching a turned sticker did not restore its pixel_x.")
	TEST_ASSERT_EQUAL(note.invisibility, initial(note.invisibility), "Detaching a sticker did not restore its invisibility.")
	TEST_ASSERT_EQUAL(note.mouse_opacity, initial(note.mouse_opacity), "Detaching a sticker did not restore its clickability.")
	TEST_ASSERT(!host.has_event(/event/after_move, note, nameof(note::update_stuck_facing())), "Detaching a sticker left its after_move registration on the host.")
	host.change_dir(NORTH)
	TEST_ASSERT_EQUAL(note.pixel_x, initial(note.pixel_x), "A detached sticker still reacted to its old host turning.")

/datum/unit_test/stickers/stuck_sticker_side_edges/start()
	var/mob/living/carbon/human/host = allocate(/mob/living/carbon/human)
	var/obj/item/weapon/sticker/decorative/heart/heart = allocate(/obj/item/weapon/sticker/decorative/heart)
	host.dir = SOUTH
	heart.stick_to(host, null, "icon-x=16;icon-y=16")

	host.change_dir(EAST)
	TEST_ASSERT_EQUAL(heart.invisibility, initial(heart.invisibility), "A centered sticker was hidden when its host faced east.")
	TEST_ASSERT(heart.pixel_x > 0, "A centered sticker did not move to the screen-right side when its host faced east.")
	TEST_ASSERT(sticker_over_body(heart, host, WORLD_ICON_SIZE/2 + heart.stuck_py), "A centered sticker is not over the body when its host faced east ([body_problem])")
	var/east_x = heart.pixel_x
	host.change_dir(WEST)
	TEST_ASSERT_EQUAL(heart.invisibility, initial(heart.invisibility), "A centered sticker was hidden when its host faced west.")
	TEST_ASSERT(heart.pixel_x < 0, "A centered sticker did not move to the screen-left side when its host faced west.")
	TEST_ASSERT(sticker_over_body(heart, host, WORLD_ICON_SIZE/2 + heart.stuck_py), "A centered sticker is not over the body when its host faced west ([body_problem])")
	TEST_ASSERT_EQUAL(heart.pixel_x, -east_x, "A centered sticker did not sit the same distance from the body on both sides.")
	host.change_dir(NORTH)
	TEST_ASSERT_EQUAL(heart.invisibility, INVISIBILITY_MAXIMUM, "A centered sticker stayed visible when its host turned away.")
	host.change_dir(SOUTH)
	TEST_ASSERT_EQUAL(heart.invisibility, initial(heart.invisibility), "A centered sticker stayed hidden when its host faced south again.")
	TEST_ASSERT_EQUAL(heart.pixel_x, 0, "A centered sticker did not return to center when its host faced south again.")

/datum/unit_test/stickers/stuck_sticker_on_obj_keeps_offset/start()
	var/obj/structure/closet/crate/crate = allocate(/obj/structure/closet/crate)
	var/obj/item/weapon/sticker/decorative/heart/heart = allocate(/obj/item/weapon/sticker/decorative/heart)
	crate.dir = SOUTH
	heart.stick_to(crate, null, "icon-x=20;icon-y=12")

	crate.change_dir(NORTH)
	TEST_ASSERT_EQUAL(heart.pixel_x, 4, "A sticker on a crate moved when the crate's dir changed.")
	TEST_ASSERT_EQUAL(heart.pixel_y, -4, "A sticker on a crate shifted vertically when the crate's dir changed.")
	TEST_ASSERT_EQUAL(heart.invisibility, initial(heart.invisibility), "A sticker on a crate was hidden when the crate's dir changed.")
	crate.change_dir(EAST)
	TEST_ASSERT_EQUAL(heart.pixel_x, 4, "A sticker on a crate moved when the crate's dir changed again.")
	TEST_ASSERT_EQUAL(heart.invisibility, initial(heart.invisibility), "A sticker on a crate was hidden when the crate's dir changed again.")

/datum/unit_test/stickers/stuck_sticker_edge_clamped_hidden_behind/start()
	var/mob/living/carbon/human/host = allocate(/mob/living/carbon/human)
	var/obj/item/weapon/sticker/note/note = allocate(/obj/item/weapon/sticker/note)
	host.dir = SOUTH
	note.stick_to(host, null, "icon-x=32;icon-y=16")

	var/edge_x = note.pixel_x
	TEST_ASSERT(edge_x > 0 && edge_x <= note.stuck_px, "An edge-clamped sticker did not stop at the edge of its host (pixel_x [edge_x]).")
	TEST_ASSERT(sticker_over_body(note, host, WORLD_ICON_SIZE/2 + note.stuck_py), "An edge-clamped sticker is not over its host. ([body_problem])")
	TEST_ASSERT_EQUAL(note.invisibility, initial(note.invisibility), "An edge-clamped sticker was hidden on the front of its host.")
	host.change_dir(NORTH)
	TEST_ASSERT_EQUAL(note.invisibility, INVISIBILITY_MAXIMUM, "An edge-clamped sticker stayed visible on the host's back.")
	TEST_ASSERT_EQUAL(note.mouse_opacity, 0, "An edge-clamped sticky note stayed clickable on the host's back.")
	host.change_dir(SOUTH)
	TEST_ASSERT_EQUAL(note.invisibility, initial(note.invisibility), "An edge-clamped sticker stayed hidden after its host faced south again.")
	TEST_ASSERT_EQUAL(note.pixel_x, edge_x, "An edge-clamped sticker did not return to the edge when its host faced south again.")

/datum/unit_test/stickers/stuck_sticker_facing_east_then_south/start()
	var/mob/living/carbon/human/host = allocate(/mob/living/carbon/human)
	var/obj/item/weapon/sticker/note/note = allocate(/obj/item/weapon/sticker/note)
	host.dir = EAST
	note.stick_to(host, null, "icon-x=19;icon-y=16")
	TEST_ASSERT_EQUAL(note.pixel_x, note.stuck_px, "A sticker stuck on the body of an east-facing host did not stay where it was clicked.")

	host.change_dir(SOUTH)
	TEST_ASSERT(sticker_over_body(note, host, WORLD_ICON_SIZE/2 + note.stuck_py), "A sticker stuck on the chest of an east-facing host is not over the body when the host faced south ([body_problem])")
	TEST_ASSERT_EQUAL(note.invisibility, initial(note.invisibility), "A sticker stuck while facing east was hidden when the host faced south.")
	host.change_dir(WEST)
	TEST_ASSERT_EQUAL(note.invisibility, INVISIBILITY_MAXIMUM, "A sticker stuck while facing east stayed visible when the host turned to face west.")
	TEST_ASSERT_EQUAL(note.mouse_opacity, 0, "A sticker stuck while facing east stayed clickable when the host turned to face west.")

/datum/unit_test/stickers/glued_paper_turns_with_host/start()
	var/mob/living/carbon/human/host = allocate(/mob/living/carbon/human)
	var/obj/item/weapon/paper/paper = allocate(/obj/item/weapon/paper)
	host.dir = SOUTH
	paper.glue_act(1 SECONDS, GLUE_STATE_TEMP)
	paper.stick_to(host, null, "icon-x=16;icon-y=16")

	TEST_ASSERT_EQUAL(paper.pixel_x, 0, "A centred glued paper did not start at the centre of its host.")
	host.change_dir(EAST)
	TEST_ASSERT_EQUAL(paper.invisibility, initial(paper.invisibility), "A glued paper was hidden when its host faced east.")
	TEST_ASSERT(paper.pixel_x > 0, "A glued paper did not move to the screen-right side when its host faced east.")
	TEST_ASSERT(sticker_over_body(paper, host, WORLD_ICON_SIZE/2 + paper.stuck_py), "A glued paper is not over the body when its host faced east ([body_problem])")
	host.change_dir(WEST)
	TEST_ASSERT_EQUAL(paper.invisibility, initial(paper.invisibility), "A glued paper was hidden when its host faced west.")
	TEST_ASSERT(paper.pixel_x < 0, "A glued paper did not move to the screen-left side when its host faced west.")
	TEST_ASSERT(sticker_over_body(paper, host, WORLD_ICON_SIZE/2 + paper.stuck_py), "A glued paper is not over the body when its host faced west ([body_problem])")
	host.change_dir(NORTH)
	TEST_ASSERT_EQUAL(paper.invisibility, INVISIBILITY_MAXIMUM, "A glued paper stayed visible on its host's back.")
	host.change_dir(SOUTH)
	TEST_ASSERT_EQUAL(paper.invisibility, initial(paper.invisibility), "A glued paper stayed hidden after its host faced south again.")
	TEST_ASSERT_EQUAL(paper.pixel_x, 0, "A glued paper did not return to the centre when its host faced south again.")

/datum/unit_test/stickers/stuck_sticker_one_direction_host/start()
	var/mob/living/simple_animal/slime/host = allocate(/mob/living/simple_animal/slime)
	var/obj/item/weapon/sticker/note/note = allocate(/obj/item/weapon/sticker/note)
	host.dir = SOUTH
	note.stick_to(host, null, "icon-x=20;icon-y=12")

	TEST_ASSERT(!note.stuck_follows_facing, "A sticker on a one-direction host was set to follow facing.")
	TEST_ASSERT_EQUAL(note.pixel_x, 4, "A sticker on a one-direction host did not start at its stuck offset.")
	host.change_dir(NORTH)
	TEST_ASSERT_EQUAL(note.pixel_x, 4, "A sticker on a one-direction host moved when the host faced north.")
	TEST_ASSERT_EQUAL(note.invisibility, initial(note.invisibility), "A sticker on a one-direction host was hidden when the host faced north.")
	TEST_ASSERT_EQUAL(note.mouse_opacity, initial(note.mouse_opacity), "A sticky note on a one-direction host stopped being clickable when the host faced north.")
	host.change_dir(EAST)
	TEST_ASSERT_EQUAL(note.pixel_x, 4, "A sticker on a one-direction host moved when the host faced east.")
	TEST_ASSERT_EQUAL(note.invisibility, initial(note.invisibility), "A sticker on a one-direction host was hidden when the host faced east.")


// West shows the east view mirrored, so the mirrored columns are the ones to compare against.
/datum/unit_test/stickers/proc/sticker_over_body(obj/item/weapon/stuck_item, atom/host, row)
	var/list/extent = opaque_columns(get_icon_frame(host.icon, host.icon_state, host.dir == WEST ? EAST : host.dir), row)
	var/first = extent[1] - 1
	var/last = extent[2]
	if(host.dir == WEST)
		first = extent[3] - extent[2]
		last = extent[3] - extent[1] + 1
	var/center = WORLD_ICON_SIZE/2 + stuck_item.pixel_x
	var/rounding_slack = 1 // pixel_x is rounded to whole pixels
	body_problem = "column [center] is outside the body columns [first]-[last] of row [row] facing [dir2text(host.dir)]"
	return extent[1] && center >= first - rounding_slack && center <= last + rounding_slack

/datum/unit_test/stickers/stuck_sticker_stays_on_human_head/start()
	var/mob/living/carbon/human/host = allocate(/mob/living/carbon/human)
	var/obj/item/weapon/sticker/decorative/heart/east_stuck = allocate(/obj/item/weapon/sticker/decorative/heart)
	var/obj/item/weapon/sticker/decorative/heart/south_stuck = allocate(/obj/item/weapon/sticker/decorative/heart)
	host.update_body()
	host.update_icons()
	var/head_row = WORLD_ICON_SIZE - east_stuck.stick_art_halfsize
	var/list/east = opaque_columns(get_icon_frame(host.icon, host.icon_state, EAST), head_row)
	TEST_ASSERT(east[1], "Test setup: the human's east view has no pixels on row [head_row].")
	var/chest_row = WORLD_ICON_SIZE/2 + 4
	var/list/chest_south = opaque_columns(get_icon_frame(host.icon, host.icon_state, SOUTH), chest_row)
	var/list/chest_east = opaque_columns(get_icon_frame(host.icon, host.icon_state, EAST), chest_row)
	TEST_ASSERT(chest_east[2] - chest_east[1] < chest_south[2] - chest_south[1], "Test setup: the human's east view is as wide as its south view on the chest, so the side was not measured.")

	host.dir = EAST
	east_stuck.stick_to(host, null, "icon-x=[east[2]];icon-y=[head_row]")
	TEST_ASSERT(east_stuck.stuck_follows_facing, "A sticker on a human did not follow its facing.")
	TEST_ASSERT(sticker_over_body(east_stuck, host, head_row), "A head sticker stuck facing east is not over the head ([body_problem])")
	host.change_dir(SOUTH)
	TEST_ASSERT_EQUAL(east_stuck.invisibility, initial(east_stuck.invisibility), "A sticker on the front edge of an east-facing head was hidden when the host turned south.")
	TEST_ASSERT(sticker_over_body(east_stuck, host, head_row), "A head sticker stuck facing east floated off the head when the host turned south ([body_problem])")

	host.dir = SOUTH
	south_stuck.stick_to(host, null, "icon-x=[WORLD_ICON_SIZE / 2];icon-y=[head_row]")
	for(var/turned in list(EAST, WEST, SOUTH))
		host.change_dir(turned)
		TEST_ASSERT_EQUAL(south_stuck.invisibility, initial(south_stuck.invisibility), "A sticker on the front of a head was hidden when the host faced [dir2text(turned)].")
		TEST_ASSERT(sticker_over_body(south_stuck, host, head_row), "A head sticker floated off the head when the host faced [dir2text(turned)] ([body_problem])")

/datum/unit_test/stickers/stuck_sticker_turns_when_host_falls/start()
	var/mob/living/carbon/human/host = allocate(/mob/living/carbon/human)
	var/obj/item/weapon/sticker/decorative/heart/heart = allocate(/obj/item/weapon/sticker/decorative/heart)
	host.dir = EAST
	heart.stick_to(host, null, "icon-x=21;icon-y=16")
	TEST_ASSERT_EQUAL(heart.stuck_face_dir, EAST, "Test setup: the sticker did not record the host facing east.")

	host.lying = TRUE
	host.update_transform()

	TEST_ASSERT(host.dir == NORTH || host.dir == SOUTH, "Test setup: falling over did not turn the east-facing host to north or south.")
	TEST_ASSERT_EQUAL(heart.stuck_face_dir, host.dir, "A sticker kept its old facing after its host fell over and turned.")

/datum/unit_test/stickers/stuck_sticker_stops_turning_on_corpse/start()
	var/mob/living/simple_animal/corgi/host = allocate(/mob/living/simple_animal/corgi)
	var/mob/living/simple_animal/corgi/untouched = allocate(/mob/living/simple_animal/corgi)
	var/obj/item/weapon/sticker/note/note = allocate(/obj/item/weapon/sticker/note)
	var/obj/item/weapon/sticker/note/untouched_note = allocate(/obj/item/weapon/sticker/note)
	host.dir = SOUTH
	untouched.dir = SOUTH
	note.stick_to(host, null, "icon-x=18;icon-y=16")
	untouched_note.stick_to(untouched, null, "icon-x=18;icon-y=16")
	TEST_ASSERT(note.stuck_follows_facing, "Test setup: a sticker on a living corgi did not follow its facing.")
	host.change_dir(NORTH)
	TEST_ASSERT_EQUAL(note.invisibility, INVISIBILITY_MAXIMUM, "Test setup: a sticker on a corgi's back was not hidden.")

	host.death()

	TEST_ASSERT(!note.stuck_follows_facing, "A sticker kept turning with a corgi whose corpse sprite has one direction.")
	TEST_ASSERT_EQUAL(note.pixel_x, note.stuck_px, "A sticker on a dead corgi did not return to where it was stuck.")
	TEST_ASSERT_EQUAL(note.invisibility, initial(note.invisibility), "A sticker hidden on a living corgi's back stayed hidden after the corgi died.")
	host.change_dir(EAST)
	TEST_ASSERT_EQUAL(note.pixel_x, note.stuck_px, "A sticker on a dead corgi moved when the corpse turned.")

	host.health = host.maxHealth
	host.Life()

	TEST_ASSERT(note.stuck_follows_facing, "A sticker did not start turning again when its corgi came back to life.")
	for(var/turned in list(SOUTH, EAST, NORTH, WEST))
		host.change_dir(turned)
		untouched.change_dir(turned)
		TEST_ASSERT_EQUAL(note.pixel_x, untouched_note.pixel_x, "A sticker moved on a revived corgi facing [dir2text(turned)] compared with one on a corgi that never died.")
		TEST_ASSERT_EQUAL(note.invisibility, untouched_note.invisibility, "A sticker's visibility changed on a revived corgi facing [dir2text(turned)] compared with one on a corgi that never died.")

/datum/unit_test/stickers/stuck_sticker_on_wide_mob/start()
	var/mob/living/simple_animal/hostile/warriorbug/host = allocate(/mob/living/simple_animal/hostile/warriorbug)
	var/obj/item/weapon/sticker/decorative/heart/heart = allocate(/obj/item/weapon/sticker/decorative/heart)
	var/body_row = 36
	host.dir = SOUTH
	heart.stick_to(host, null, "icon-x=48;icon-y=[body_row]")

	TEST_ASSERT(heart.stuck_follows_facing, "A sticker on a 64 pixel wide four-direction mob did not follow its facing.")
	TEST_ASSERT_EQUAL(heart.stuck_px, 48 - WORLD_ICON_SIZE/2, "A click on the right half of a wide mob was clamped to its first tile.")
	TEST_ASSERT(sticker_over_body(heart, host, body_row), "A sticker stuck on the right half of a wide mob is not over its body ([body_problem])")
	host.change_dir(EAST)
	TEST_ASSERT(sticker_over_body(heart, host, body_row), "A sticker on a wide mob left its body when the mob faced east ([body_problem])")
	host.change_dir(WEST)
	TEST_ASSERT(sticker_over_body(heart, host, body_row), "A sticker on a wide mob left its body when the mob faced west ([body_problem])")
	host.change_dir(NORTH)
	TEST_ASSERT_EQUAL(heart.invisibility, INVISIBILITY_MAXIMUM, "A sticker on the front of a wide mob stayed visible when the mob faced north.")

/datum/unit_test/stickers/stuck_sticker_offset_matches_click_in_every_facing/start()
	var/mob/living/carbon/human/host = allocate(/mob/living/carbon/human)
	var/obj/item/weapon/sticker/decorative/heart/heart = allocate(/obj/item/weapon/sticker/decorative/heart)
	host.update_body()
	host.update_icons()
	var/row = WORLD_ICON_SIZE/2 + 4
	for(var/facing in list(SOUTH, EAST, NORTH, WEST))
		host.dir = facing
		var/list/extent = opaque_columns(get_icon_frame(host.icon, host.icon_state, facing == EAST || facing == WEST ? EAST : SOUTH), row)
		var/first = extent[1]
		var/last = extent[2]
		if(facing == WEST)
			first = extent[3] + 1 - extent[2]
			last = extent[3] + 1 - extent[1]
		for(var/click in first to last)
			heart.stick_to(host, null, "icon-x=[click];icon-y=[row]")
			TEST_ASSERT_EQUAL(heart.pixel_x, heart.stuck_px, "A sticker stuck facing [dir2text(facing)] at icon-x [click] did not sit where it was clicked.")
			heart.detach_from_host()
/datum/unit_test/stickers/stuck_sticker_on_host_without_sprite/start()
	var/obj/structure/closet/crate/crate = allocate(/obj/structure/closet/crate)
	var/obj/item/weapon/sticker/decorative/heart/heart = allocate(/obj/item/weapon/sticker/decorative/heart)
	crate.icon_state = "no_such_state"
	heart.stick_to(crate, null, "icon-x=32;icon-y=32")
	var/limit = WORLD_ICON_SIZE/2 - heart.stick_art_halfsize
	TEST_ASSERT_EQUAL(heart.stuck_px, limit, "A sticker on a host with no sprite was not clamped to the tile.")
	TEST_ASSERT_EQUAL(heart.stuck_py, limit, "A sticker on a host with no sprite was not clamped to the tile.")
