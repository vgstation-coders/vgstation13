/datum/unit_test/stickers
	abstract_type = /datum/unit_test/stickers

/datum/unit_test/stickers/sticks_to_obj/start()
	var/obj/structure/closet/crate/target = allocate(/obj/structure/closet/crate)
	var/obj/item/weapon/sticker/decorative/heart/sticker = allocate(/obj/item/weapon/sticker/decorative/heart)

	sticker.stick_to(target, null)

	TEST_ASSERT_EQUAL(sticker.stuck_to, target, "Sticking a decorative sticker onto an obj did not record stuck_to.")
	TEST_ASSERT_NULL(sticker.loc, "A stuck decorative sticker was not moved into nullspace.")
	TEST_ASSERT(target.stuck_stickers && (sticker in target.stuck_stickers), "Sticking a decorative sticker onto an obj did not register it with the target.")
	TEST_ASSERT(sticker in target.vis_contents, "Sticking a decorative sticker onto an obj did not add it to the obj's vis_contents.")
	TEST_ASSERT_EQUAL(sticker.mouse_opacity, 0, "A stuck decorative sticker could still be clicked directly instead of passing clicks through to its host.")

/datum/unit_test/stickers/non_clickable_sticker_masked_by_host/start()
	var/obj/structure/closet/crate/target = allocate(/obj/structure/closet/crate)
	var/obj/item/weapon/sticker/decorative/heart/sticker = allocate(/obj/item/weapon/sticker/decorative/heart)

	sticker.stick_to(target, null)

	TEST_ASSERT(target.render_target, "Sticking a decorative sticker did not give its host a render target to mask with.")
	TEST_ASSERT_EQUAL(length(sticker.filters), 1, "A stuck decorative sticker was not clipped by an alpha mask of its host.")
	TEST_ASSERT(!(target.appearance_flags & KEEP_TOGETHER), "Sticking a decorative sticker set KEEP_TOGETHER, which pulls the host's other-plane overlays onto its plane.")
	TEST_ASSERT_EQUAL(sticker.mouse_opacity, 0, "A stuck decorative sticker was clickable.")

// A clickable note has to show and catch clicks past its host's outline, so it stays unmasked.
/datum/unit_test/stickers/clickable_note_is_not_masked/start()
	var/obj/structure/closet/crate/target = allocate(/obj/structure/closet/crate)
	var/obj/item/weapon/sticker/note/note = allocate(/obj/item/weapon/sticker/note)

	note.stick_to(target, null)

	TEST_ASSERT(!length(note.filters), "A stuck sticky note was masked to its host.")
	TEST_ASSERT_NULL(target.render_target, "A host with only a clickable note stuck to it got a mask render target.")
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

/datum/unit_test/stickers/triage_one_tag_per_mob/start()
	var/mob/living/carbon/human/subject = allocate(/mob/living/carbon/human)
	var/obj/item/weapon/sticker/note/triage/first = allocate(/obj/item/weapon/sticker/note/triage)
	var/obj/item/weapon/sticker/note/triage/second = allocate(/obj/item/weapon/sticker/note/triage)

	first.set_level_by_name("Minor")
	first.stick_to(subject, null)
	TEST_ASSERT_EQUAL(first.stuck_to, subject, "Sticking a triage tag onto a mob did not record stuck_to.")

	second.set_level_by_name("Immediate")
	second.stick_to(subject, null)

	TEST_ASSERT(QDELETED(second), "Sticking a second triage tag onto an already-tagged mob did not consume the new tag.")
	TEST_ASSERT_EQUAL(first.level_name(), "Immediate", "Sticking a second triage tag onto an already-tagged mob did not update the existing tag's level.")
	TEST_ASSERT_EQUAL(first.icon_state, "triage_immediate", "Updating an existing triage tag's level did not update its icon.")

	var/tag_count = 0
	for(var/obj/item/weapon/sticker/note/triage/T in subject.stuck_stickers)
		tag_count++
	TEST_ASSERT_EQUAL(tag_count, 1, "An already-tagged mob ended up with more than one triage tag.")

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

/datum/unit_test/stickers/triage_examine_shows_level/start()
	var/obj/item/weapon/sticker/note/triage/tag = allocate(/obj/item/weapon/sticker/note/triage)
	tag.set_level_by_name("Immediate")

	var/line = tag.triage_text_line()
	TEST_ASSERT(findtext(line, "Immediate"), "A triage tag's examine text did not show its priority level.")
	TEST_ASSERT(!findtext(line, "triage tag"), "A triage tag's examine text redundantly repeated its own name.")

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

/datum/unit_test/stickers/mask_render_target_cleared_when_empty/start()
	var/obj/structure/closet/crate/target = allocate(/obj/structure/closet/crate)
	var/obj/item/weapon/sticker/decorative/heart/first = allocate(/obj/item/weapon/sticker/decorative/heart)
	var/obj/item/weapon/sticker/decorative/heart/second = allocate(/obj/item/weapon/sticker/decorative/heart)

	first.stick_to(target, null)
	second.stick_to(target, null)
	TEST_ASSERT(target.render_target, "Sticking stickers onto an obj did not set a mask render target.")

	first.destroy_while_stuck()
	TEST_ASSERT(target.render_target, "Removing one of two stuck stickers cleared the mask render target while one sticker was still stuck.")

	second.destroy_while_stuck()
	TEST_ASSERT_NULL(target.render_target, "Removing the last stuck sticker did not clear the mask render target.")
	TEST_ASSERT(!length(second.filters), "A removed sticker kept its mask filter.")

/datum/unit_test/stickers/foreign_render_target_kept/start()
	var/obj/structure/closet/crate/target = allocate(/obj/structure/closet/crate)
	var/obj/item/weapon/sticker/decorative/heart/sticker = allocate(/obj/item/weapon/sticker/decorative/heart)
	target.render_target = "test_target"

	sticker.stick_to(target, null)
	TEST_ASSERT_EQUAL(target.render_target, "test_target", "Sticking a sticker replaced a render target the host already had.")

	sticker.destroy_while_stuck()
	TEST_ASSERT_EQUAL(target.render_target, "test_target", "Removing a sticker cleared a render target it didn't set.")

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

/datum/unit_test/stickers/triage_tagger_updates_capped_host/start()
	var/mob/living/carbon/human/subject = allocate(/mob/living/carbon/human)
	var/mob/living/carbon/human/medic = allocate(/mob/living/carbon/human)
	var/obj/item/weapon/triage_tagger/tagger = allocate(/obj/item/weapon/triage_tagger)
	var/obj/item/weapon/sticker/note/triage/first = allocate(/obj/item/weapon/sticker/note/triage)
	first.set_level_by_name("Minor")
	first.stick_to(subject, null)
	for(var/i in 1 to 7)
		var/obj/item/weapon/sticker/decorative/heart/filler = allocate(/obj/item/weapon/sticker/decorative/heart)
		filler.stick_to(subject, null)
	TEST_ASSERT_EQUAL(length(subject.stuck_stickers), 8, "Test setup failed to bring the subject to the 8-sticker cap.")

	tagger.selected_level_name = "Immediate"
	tagger.afterattack(subject, medic, 1, null)

	TEST_ASSERT_EQUAL(first.level_name(), "Immediate", "The triage tagger did not update an existing tag's level on a host at the sticker cap.")
	TEST_ASSERT_EQUAL(length(subject.stuck_stickers), 8, "Updating an existing triage tag on a capped host changed its sticker count.")

// Can't assert pixels from a unit test; this checks the layer/plane/flag setup that live client testing
// confirmed renders on a turf (critically, no KEEP_TOGETHER on the turf itself, which drops the sticker entirely).
/datum/unit_test/stickers/turf_host_renders_without_keep_together/start()
	var/turf/target = get_test_centre()
	var/obj/item/weapon/sticker/decorative/heart/sticker = allocate(/obj/item/weapon/sticker/decorative/heart)

	sticker.stick_to(target, null)

	TEST_ASSERT_EQUAL(sticker.layer, FLOAT_LAYER, "A sticker stuck to a turf did not float above the turf's own layer.")
	TEST_ASSERT(sticker.vis_flags & VIS_INHERIT_PLANE, "A sticker stuck to a turf did not inherit the turf's plane.")
	TEST_ASSERT_EQUAL(length(sticker.filters), 1, "A sticker stuck to a turf was not clipped by an alpha mask of the turf.")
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

// ashify_item() used to spawn the ash at get_turf(src), which is null for a stuck (nullspace) item.
/datum/unit_test/stickers/burning_stuck_paper_ashes_on_host_turf/start()
	var/obj/structure/closet/crate/target = allocate(/obj/structure/closet/crate)
	var/turf/target_turf = get_turf(target)
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human)
	var/obj/item/weapon/paper/paper = allocate(/obj/item/weapon/paper)

	paper.stick_to(target, null)
	paper.ashify_item(user)

	TEST_ASSERT(QDELETED(paper), "Burning a stuck paper did not consume it.")
	TEST_ASSERT(locate(/obj/effect/decal/cleanable/ash) in target_turf, "Burning a stuck paper did not leave its ashes on the host's turf.")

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