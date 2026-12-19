// The pAI exosuit pilot: the card sits in the chassis slot and the pAI mob
// stays inside it, so the pilot is also occupant while a co-pilot is a slotted
// pAI that is not occupant. These tests pin insertion, the derived role, the
// access denial, movement gating, seat changes and every teardown exit.
//
// Most inserts call can_insert_pai()/install_pai() directly to keep the tests
// fast; entry_attackby drives the real attackby() -> try_insert_pai() path,
// including the 4 second do_after(), which a client-less user completes.
// The test pAI overrides only the client check, so production code is not
// weakened for the tests. A headless test cannot create a /client (see
// nanoui_assets.dm), so the client half of pai_pilot_is_active() is supplied by
// test subtypes and the stat half is pinned through them. For the same reason
// /client/Move's key delivery is not exercised; the pAI's own relaymove(),
// which is what /client/Move calls for a pAI, is driven directly by
// pilot_relaymove_drives and copilot_relaymove_stays_in_card.

/mob/living/silicon/pai/pai_mech_test

/mob/living/silicon/pai/pai_mech_test/pai_has_client()
	return TRUE

// A chassis that reports a client for any occupant, so the production
// pai_pilot_is_active() stat check still runs.
/obj/mecha/working/ripley/mk2/pai_mech_active_pilot

/obj/mecha/working/ripley/mk2/pai_mech_active_pilot/pai_pilot_has_client(mob/living/M)
	return !!M

// A selected melee module that only counts action() calls, so click routing is
// observable instead of inferred from damage.
/obj/item/mecha_parts/mecha_equipment/tool/pai_mech_action_recorder
	var/action_count = 0

/obj/item/mecha_parts/mecha_equipment/tool/pai_mech_action_recorder/action(atom/target)
	action_count++
	return TRUE

/datum/unit_test/pai_mech
	abstract_type = /datum/unit_test/pai_mech
	var/turf/centre

/datum/unit_test/pai_mech/New()
	..()
	centre = get_test_centre()

/datum/unit_test/pai_mech/proc/make_pai(turf/where, soft = TRUE)
	var/obj/item/device/paicard/card = allocate(/obj/item/device/paicard, where)
	var/mob/living/silicon/pai/pai = allocate(/mob/living/silicon/pai/pai_mech_test, card)
	card.setPersonality(pai)
	if(soft)
		pai.software += SOFT_MECH
	return pai

/datum/unit_test/pai_mech/proc/make_mech(mech_type = /obj/mecha/working/ripley/mk2, turf/where)
	if(!where)
		where = centre
	var/obj/mecha/M = allocate(mech_type, where)
	return M

// Puts the card in the inserter's hand, then runs the two procs try_insert_pai
// would have run. Returns TRUE when the card is slotted.
/datum/unit_test/pai_mech/proc/insert_pai(obj/mecha/M, mob/user, mob/living/silicon/pai/pai)
	var/obj/item/device/paicard/card = pai.card
	// In the user, like a held card; the hand bookkeeping itself is not under test.
	card.forceMove(user)
	if(!M.can_insert_pai(card, user))
		TEST_FAIL("can_insert_pai refused a card the test expected it to accept.")
		return FALSE
	M.install_pai(card)
	M.state_controls_pai(card)
	return M.integratedpai == card

/datum/unit_test/pai_mech/proc/same_verbs(list/before, list/after)
	if(length(before) != length(after))
		return FALSE
	for(var/verb_path in before)
		if(!(verb_path in after))
			return FALSE
	return TRUE

// The invariants every teardown exit must keep. Failures are recorded on the
// test, so the caller can keep checking the exit-specific state.
/datum/unit_test/pai_mech/proc/assert_clean(obj/mecha/M, mob/living/silicon/pai/pai, obj/item/device/paicard/card, list/pai_verbs, list/mech_verbs, card_deleted = FALSE)
	TEST_ASSERT_NULL(M.integratedpai, "The exosuit kept its card reference after teardown.")
	TEST_ASSERT(M.occupant != pai, "The pAI is still the pilot after teardown.")
	TEST_ASSERT(same_verbs(pai.verbs, pai_verbs), "The pAI's verb list changed across the link.")
	TEST_ASSERT(same_verbs(M.verbs, mech_verbs), "The exosuit's verb list changed across the link.")
	if(card_deleted)
		TEST_ASSERT(QDELETED(card), "The card was not deleted with the exosuit link.")
	else
		TEST_ASSERT(card.loc != M, "The card is still inside the exosuit after teardown.")

/datum/unit_test/pai_mech/insert_refusals/start()
	var/turf/T = get_test_turf(1, 0)
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human, T)

	var/obj/mecha/working/ripley/mk2/M = allocate(/obj/mecha/working/ripley/mk2, centre)

	TEST_ASSERT_EQUAL(M.get_pai_insert_delay(), 40, "pAI card insertion no longer matches the MMI's four-second delay.")

	var/mob/living/silicon/pai/no_soft = make_pai(T, FALSE)
	no_soft.card.forceMove(user)
	TEST_ASSERT_EQUAL(M.can_insert_pai(no_soft.card, user), FALSE, "A pAI without exosuit control software was accepted.")

	var/mob/living/silicon/pai/pai = make_pai(T)
	var/obj/item/device/paicard/card = pai.card
	card.forceMove(user)

	M.dna = user.dna.unique_enzymes
	pai.dna = user.dna
	TEST_ASSERT_EQUAL(M.can_insert_pai(card, user), FALSE, "A DNA-locked exosuit accepted a pAI, even one bound to the lock's owner.")
	TEST_ASSERT(findtext(M.pai_dna_lock_refusal_message(user, card), "recognizes you, but still rejects"), "The DNA-lock owner did not get a clear explanation that their card was refused.")
	var/mob/living/carbon/human/stranger = allocate(/mob/living/carbon/human, get_test_turf(2, 0))
	TEST_ASSERT(stranger.dna.unique_enzymes != M.dna, "The test stranger unexpectedly matches the DNA lock.")
	card.forceMove(stranger)
	TEST_ASSERT_EQUAL(M.can_insert_pai(card, stranger), FALSE, "A DNA-locked exosuit accepted a pAI from a different DNA.")
	TEST_ASSERT(findtext(M.pai_dna_lock_refusal_message(stranger, card), "DNA lock rejects"), "A stranger did not get a clear DNA-lock refusal.")
	card.forceMove(user)
	M.dna = null

	M.state = STATE_BOLTSEXPOSED
	TEST_ASSERT_EQUAL(M.can_insert_pai(card, user), FALSE, "An exosuit with its maintenance panel open accepted a pAI card.")
	M.state = STATE_BOLTSHIDDEN

	pai.stat = DEAD
	TEST_ASSERT_EQUAL(M.can_insert_pai(card, user), FALSE, "A dead pAI was accepted.")
	pai.stat = CONSCIOUS

	TEST_ASSERT_EQUAL(M.can_insert_pai(card, user), TRUE, "A valid pAI card was refused.")

	var/obj/machinery/portable_atmospherics/canister/tank = M.internal_tank

	TEST_ASSERT(tank, "The closed test exosuit did not start with an internal tank.")
	TEST_ASSERT(M.enclosed, "The test exosuit was not enclosed.")
	TEST_ASSERT_EQUAL(M.has_internal_airtank(), TRUE, "A tank inside an enclosed exosuit was not recognized.")

	M.enclosed = FALSE
	TEST_ASSERT_EQUAL(M.has_internal_airtank(), FALSE, "A tank in an open-topped exosuit was reported as usable.")

	M.enclosed = TRUE
	M.internal_tank = null
	TEST_ASSERT_EQUAL(M.has_internal_airtank(), FALSE, "A tankless enclosed exosuit was reported as having a tank.")
	M.internal_tank = tank

	var/obj/mecha/combat/marauder/Marauder = make_mech(/obj/mecha/combat/marauder)
	var/spell/mech/marauder/zoom/zoom_spell = allocate(/spell/mech/marauder/zoom)
	zoom_spell.linked_mech = Marauder

	zoom_spell.cast(list(), null)
	TEST_ASSERT_EQUAL(Marauder.zoom, FALSE, "The Marauder zoom spell changed state with no occupant.")

/datum/unit_test/pai_mech/install_roles/start()
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human, get_test_turf(1, 0))
	var/mob/living/silicon/pai/pai = make_pai(get_test_turf(0, 0))
	var/obj/mecha/working/ripley/mk2/empty = make_mech()

	TEST_ASSERT(insert_pai(empty, user, pai), "The card was not inserted into the empty exosuit.")
	TEST_ASSERT_EQUAL(empty.occupant, pai, "An empty exosuit did not make the pAI its pilot.")
	TEST_ASSERT_EQUAL(empty.silicon_pilot, TRUE, "The pAI pilot did not set the silicon pilot flag.")
	TEST_ASSERT_EQUAL(empty.pai_role(pai), MECH_PAI_PILOT, "The slotted pAI's role is not pilot.")

	var/mob/living/carbon/human/human_pilot = allocate(/mob/living/carbon/human, get_test_turf(2, 0))
	var/mob/living/silicon/pai/second = make_pai(get_test_turf(0, 1))
	var/obj/mecha/working/ripley/mk2/occupied = make_mech(/obj/mecha/working/ripley/mk2, get_test_turf(4, 0))
	occupied.occupant = human_pilot

	TEST_ASSERT(insert_pai(occupied, user, second), "The card was not inserted into the occupied exosuit.")
	TEST_ASSERT_EQUAL(occupied.occupant, human_pilot, "Inserting a pAI displaced the human pilot.")
	TEST_ASSERT(!occupied.silicon_pilot, "A co-pilot became the silicon pilot.")
	TEST_ASSERT_EQUAL(occupied.pai_role(second), MECH_PAI_COPILOT, "The slotted pAI is not a co-pilot.")
	occupied.occupant = null // Left empty so the test teardown does not eject a deleted body.

/datum/unit_test/pai_mech/access_is_empty/start()
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human, get_test_turf(1, 0))
	var/mob/living/silicon/pai/pai = make_pai(get_test_turf(0, 0))
	var/obj/mecha/working/ripley/mk2/M = make_mech()

	TEST_ASSERT(insert_pai(M, user, pai), "The card was not inserted.")
	TEST_ASSERT_EQUAL(M.occupant, pai, "The pAI is not the pilot.")

	TEST_ASSERT_EQUAL(length(pai.GetAccess()), 0, "A slotted pAI kept the silicon all access.")
	TEST_ASSERT_EQUAL(pai.hasFullAccess(), FALSE, "A slotted pAI still reports full access.")
	TEST_ASSERT_EQUAL(length(M.GetAccess()), 0, "The exosuit passed the pAI's access along to a door check.")

	var/obj/machinery/door/airlock/door = allocate(/obj/machinery/door/airlock, get_test_turf(0, 8))
	door.req_access = list(access_engine_minor)
	TEST_ASSERT_EQUAL(door.allowed(pai), FALSE, "The airlock treated the pAI pilot as having its access.")
	TEST_ASSERT_EQUAL(door.check_access_list(M.operation_req_access), FALSE, "The airlock opened on the exosuit's empty operation keycodes.")
	door.Bumped(M)
	TEST_ASSERT_EQUAL(door.density, TRUE, "The airlock opened for a pAI-piloted exosuit.")

/datum/unit_test/pai_mech/copilot_cannot_move/start()
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human, get_test_turf(1, 0))
	var/mob/living/carbon/human/human_pilot = allocate(/mob/living/carbon/human, get_test_turf(2, 0))
	var/mob/living/silicon/pai/pai = make_pai(get_test_turf(0, 0))
	var/obj/mecha/working/ripley/mk2/M = make_mech()
	M.occupant = human_pilot

	TEST_ASSERT(insert_pai(M, user, pai), "The card was not inserted.")
	TEST_ASSERT_EQUAL(M.pai_role(pai), MECH_PAI_COPILOT, "The second pAI is not a co-pilot.")

	var/turf/start = get_turf(M)
	TEST_ASSERT_EQUAL(M.pAImove(pai, EAST), FALSE, "A co-pilot moved the exosuit.")
	TEST_ASSERT_EQUAL(get_turf(M), start, "The exosuit moved for its co-pilot.")
	TEST_ASSERT_EQUAL(pai.loc, pai.card, "The co-pilot left its card.")
	TEST_ASSERT_EQUAL(pai.card.loc, M, "The co-pilot's card left the exosuit.")

	// The pilot's input reaches relaymove(); a turn is enough and does not
	// depend on a free tile.
	var/mob/living/silicon/pai/pilot = make_pai(get_test_turf(0, 2))
	var/obj/mecha/working/ripley/mk2/piloted = make_mech(/obj/mecha/working/ripley/mk2, get_test_turf(4, 0))
	TEST_ASSERT(insert_pai(piloted, user, pilot), "The second card was not inserted.")
	TEST_ASSERT_EQUAL(piloted.pai_role(pilot), MECH_PAI_PILOT, "The second pAI is not the pilot.")
	piloted.move_cooldown = 0
	TEST_ASSERT_EQUAL(piloted.pAImove(pilot, NORTH), TRUE, "The pilot's movement did not reach the exosuit's relaymove().")
	M.occupant = null // Left empty so the test teardown does not eject a deleted body.

// The live-only report: keys did nothing until the pAI mob was forceMove'd into
// the mech, which would mean something forwards on pai.loc rather than card.loc.
// Drive the pilot's own relaymove() (what /client/Move calls) with the mob still
// inside its card and the card in the mech.
/datum/unit_test/pai_mech/pilot_relaymove_drives/start()
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human, get_test_turf(1, 0))
	var/mob/living/silicon/pai/pai = make_pai(get_test_turf(0, 0))
	var/obj/mecha/working/ripley/mk2/M = make_mech()
	TEST_ASSERT(insert_pai(M, user, pai), "The card was not inserted.")
	TEST_ASSERT_EQUAL(pai.loc, pai.card, "The seated pAI is not inside its card.")
	TEST_ASSERT_EQUAL(pai.card.loc, M, "The seated pAI's card is not inside the exosuit.")
	TEST_ASSERT_EQUAL(M.occupant, pai, "The seated pAI is not the pilot.")
	TEST_ASSERT_EQUAL(pai.canmove, FALSE, "The pAI's own canmove is not the gate; the exosuit walks for it.")
	TEST_ASSERT_EQUAL(pai.incapacitated(), FALSE, "A seated pAI counts as incapacitated, which would block its relaymove().")

	var/move_dir = (M.dir == NORTH) ? SOUTH : NORTH
	M.move_cooldown = 0
	pai.relaymove(move_dir)
	TEST_ASSERT_EQUAL(M.dir, move_dir, "The pAI's own relaymove() did not turn the exosuit.")

	var/turf/before = get_turf(M)
	M.move_cooldown = 0
	pai.relaymove(move_dir)
	TEST_ASSERT_EQUAL(get_turf(M), get_step(before, move_dir), "The pAI's own relaymove() did not step the exosuit.")
	TEST_ASSERT_EQUAL(pai.loc, pai.card, "Driving the exosuit took the pAI out of its card.")
	TEST_ASSERT_EQUAL(pai.card.loc, M, "Driving the exosuit took the card out of the mech.")

/datum/unit_test/pai_mech/copilot_relaymove_stays_in_card/start()
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human, get_test_turf(1, 0))
	var/mob/living/carbon/human/human_pilot = allocate(/mob/living/carbon/human, get_test_turf(2, 0))
	var/mob/living/silicon/pai/pai = make_pai(get_test_turf(0, 0))
	var/obj/mecha/working/ripley/mk2/M = make_mech()
	M.occupant = human_pilot
	TEST_ASSERT(insert_pai(M, user, pai), "The card was not inserted.")
	TEST_ASSERT_EQUAL(M.pai_role(pai), MECH_PAI_COPILOT, "The slotted pAI is not a co-pilot.")

	var/east = (M.dir == EAST) ? WEST : EAST
	var/turf/before = get_turf(M)
	var/dir_before = M.dir
	pai.relaymove(east)
	TEST_ASSERT_EQUAL(get_turf(M), before, "The co-pilot's relaymove() moved the exosuit.")
	TEST_ASSERT_EQUAL(M.dir, dir_before, "The co-pilot's relaymove() turned the exosuit.")
	// /obj/mecha/relaymove() forceMoves a non-occupant user to the mech turf; the
	// pAImove() guard must keep the co-pilot in its card instead.
	TEST_ASSERT_EQUAL(pai.loc, pai.card, "The co-pilot was forceMoved out of its card.")
	TEST_ASSERT_EQUAL(pai.card.loc, M, "The co-pilot's card left the exosuit.")
	M.occupant = null // Left empty so the test teardown does not eject a deleted body.

/datum/unit_test/pai_mech/copilot_operator_actions/start()
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human, get_test_turf(1, 0))
	var/mob/living/carbon/human/human_pilot = allocate(/mob/living/carbon/human, get_test_turf(2, 0))
	var/mob/living/silicon/pai/pai = make_pai(get_test_turf(0, 0))
	var/obj/mecha/working/ripley/mk2/M = make_mech()
	M.occupant = human_pilot
	TEST_ASSERT(insert_pai(M, user, pai), "The card was not inserted.")

	TEST_ASSERT_EQUAL(M.is_mech_operator(pai), TRUE, "The co-pilot is not an operator.")
	var/lights_before = M.lights
	usr = pai
	M.toggle_lights()
	usr = null
	TEST_ASSERT_EQUAL(M.lights, !lights_before, "The co-pilot could not toggle the lights.")

	// A selected melee module and an adjacent, in-direction target: the pilot's
	// click must reach it, so the co-pilot's no-click is not vacuous.
	var/obj/item/mecha_parts/mecha_equipment/tool/pai_mech_action_recorder/R = allocate(/obj/item/mecha_parts/mecha_equipment/tool/pai_mech_action_recorder, M)
	M.selected = R
	var/mob/living/simple_animal/hostile/carp/target = allocate(/mob/living/simple_animal/hostile/carp, get_step(M, SOUTH))
	M.click_action(target, pai)
	TEST_ASSERT_EQUAL(R.action_count, 0, "The co-pilot used the selected equipment.")
	M.click_action(target, human_pilot)
	TEST_ASSERT_EQUAL(R.action_count, 1, "The pilot could not use the selected equipment, so the co-pilot assertion would be vacuous.")
	M.occupant = null // Left empty so the test teardown does not eject a deleted body.

/datum/unit_test/pai_mech/takeover/start()
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human, get_test_turf(1, 0))

	// A live pilot with a client is never displaced. A headless test cannot make
	// a real client, so a chassis subtype reports one.
	var/mob/living/carbon/human/active = allocate(/mob/living/carbon/human, get_test_turf(2, 0))
	var/mob/living/silicon/pai/busy_pai = make_pai(get_test_turf(0, 0))
	var/obj/mecha/working/ripley/mk2/pai_mech_active_pilot/busy = make_mech(/obj/mecha/working/ripley/mk2/pai_mech_active_pilot, get_test_turf(5, 0))
	busy.occupant = active
	TEST_ASSERT(insert_pai(busy, user, busy_pai), "The card was not inserted into the busy exosuit.")
	TEST_ASSERT_EQUAL(busy.pai_can_take_control(busy_pai), FALSE, "A co-pilot could displace a live pilot.")
	TEST_ASSERT_EQUAL(busy.pai_take_control(busy_pai), FALSE, "pai_take_control() displaced a live pilot.")
	TEST_ASSERT_EQUAL(busy.occupant, active, "The live pilot was displaced.")

	// An empty seat is taken.
	var/mob/living/silicon/pai/free_pai = make_pai(get_test_turf(0, 1))
	var/obj/mecha/working/ripley/mk2/free = make_mech(/obj/mecha/working/ripley/mk2, get_test_turf(4, 4))
	TEST_ASSERT(insert_pai(free, user, free_pai), "The card was not inserted into the free exosuit.")
	TEST_ASSERT(free.pai_relinquish(free_pai), "The pilot could not relinquish the seat.")
	TEST_ASSERT(free.pai_can_take_control(free_pai), "An empty seat could not be taken.")
	TEST_ASSERT(free.pai_take_control(free_pai), "pai_take_control() refused an empty seat.")
	TEST_ASSERT_EQUAL(free.occupant, free_pai, "Taking the empty seat did not make the pAI the pilot.")

	// A dead pilot's body is ejected to a turf.
	var/mob/living/carbon/human/dead_pilot = allocate(/mob/living/carbon/human, get_test_turf(2, 1))
	dead_pilot.stat = DEAD
	var/mob/living/silicon/pai/dead_mech_pai = make_pai(get_test_turf(0, 2))
	var/obj/mecha/working/ripley/mk2/dead_mech = make_mech(/obj/mecha/working/ripley/mk2, get_test_turf(4, 6))
	dead_mech.occupant = dead_pilot
	TEST_ASSERT(insert_pai(dead_mech, user, dead_mech_pai), "The card was not inserted into the dead pilot's exosuit.")
	TEST_ASSERT(dead_mech.pai_take_control(dead_mech_pai), "The co-pilot could not take a dead pilot's seat.")
	TEST_ASSERT_EQUAL(dead_mech.occupant, dead_mech_pai, "The pAI did not become the pilot of the dead pilot's exosuit.")
	TEST_ASSERT(dead_pilot.loc != dead_mech, "The dead pilot stayed inside the exosuit.")
	TEST_ASSERT(isturf(dead_pilot.loc), "The dead pilot did not end up on a turf.")
	TEST_ASSERT_EQUAL(dead_mech_pai.card.loc, dead_mech, "The pAI's card left the exosuit during the dead-pilot takeover.")
	TEST_ASSERT_EQUAL(dead_mech_pai.get_mecha(), dead_mech, "The taken-over exosuit is not the pAI's mech.")
	TEST_ASSERT_EQUAL(length(dead_mech_pai.GetAccess()), 0, "The pAI pilot regained silicon all access after the takeover.")
	TEST_ASSERT_EQUAL(dead_mech_pai.hasFullAccess(), FALSE, "The pAI pilot regained full access after the takeover.")
	TEST_ASSERT_EQUAL(length(dead_mech.GetAccess()), 0, "The taken-over exosuit passed on the pAI's all access.")
	dead_mech.move_cooldown = 0
	dead_mech_pai.relaymove(NORTH)
	TEST_ASSERT_EQUAL(dead_mech.dir, NORTH, "The pAI pilot could not drive the exosuit after the takeover.")

	// A client-less MMI is ejected to the turf with its brain inside.
	var/obj/item/device/mmi/mmi = allocate(/obj/item/device/mmi, get_test_turf(2, 2))
	var/mob/living/carbon/brain/brainmob = allocate(/mob/living/carbon/brain, mmi)
	mmi.brainmob = brainmob
	brainmob.container = mmi
	var/mob/living/silicon/pai/mmi_pai = make_pai(get_test_turf(0, 3))
	var/obj/mecha/working/ripley/mk2/mmi_mech = make_mech(/obj/mecha/working/ripley/mk2, get_test_turf(6, 6))
	mmi_mech.occupant = brainmob
	mmi_mech.mech_parts.Add(mmi)
	mmi.mecha = mmi_mech
	TEST_ASSERT(insert_pai(mmi_mech, user, mmi_pai), "The card was not inserted into the MMI's exosuit.")
	TEST_ASSERT(mmi_mech.pai_take_control(mmi_pai), "The co-pilot could not take a client-less MMI's seat.")
	TEST_ASSERT_EQUAL(mmi_mech.occupant, mmi_pai, "The pAI did not become the pilot of the MMI's exosuit.")
	TEST_ASSERT(isturf(mmi.loc), "The MMI did not end up on a turf.")
	TEST_ASSERT_EQUAL(mmi.mecha, null, "The ejected MMI still points at the exosuit.")
	TEST_ASSERT_EQUAL(brainmob.loc, mmi, "The brain did not stay inside its MMI.")
	TEST_ASSERT_EQUAL(mmi_pai.card.loc, mmi_mech, "The pAI's card left the exosuit during the MMI takeover.")
	TEST_ASSERT_EQUAL(mmi_pai.get_mecha(), mmi_mech, "The taken-over exosuit is not the pAI's mech.")

	// A DNA lock refuses the seat even for a co-pilot that was slotted before it.
	var/mob/living/carbon/human/dna_pilot = allocate(/mob/living/carbon/human, get_test_turf(2, 3))
	var/mob/living/silicon/pai/dna_pai = make_pai(get_test_turf(1, 3))
	var/obj/mecha/working/ripley/mk2/dna_mech = make_mech(/obj/mecha/working/ripley/mk2, get_test_turf(6, 4))
	dna_mech.occupant = dna_pilot
	TEST_ASSERT(insert_pai(dna_mech, user, dna_pai), "The card was not inserted into the DNA-locked exosuit.")
	dna_mech.dna = dna_pilot.dna.unique_enzymes
	dna_pai.dna = dna_pilot.dna
	TEST_ASSERT_EQUAL(dna_mech.pai_can_take_control(dna_pai), FALSE, "A DNA-locked exosuit offered the seat to a pAI.")
	TEST_ASSERT_EQUAL(dna_mech.pai_take_control(dna_pai), FALSE, "A DNA-locked exosuit let a pAI take control.")
	TEST_ASSERT_EQUAL(dna_mech.occupant, dna_pilot, "A DNA-locked exosuit displaced its pilot.")
	busy.occupant = null // Left empty so the test teardown does not eject a deleted body.
	dna_mech.occupant = null

/datum/unit_test/pai_mech/relinquish/start()
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human, get_test_turf(1, 0))
	var/mob/living/silicon/pai/pai = make_pai(get_test_turf(0, 0))
	var/obj/mecha/working/ripley/mk2/M = make_mech()
	TEST_ASSERT(insert_pai(M, user, pai), "The card was not inserted.")
	TEST_ASSERT_EQUAL(M.icon_state, M.silicon_icon_state, "The pAI pilot icon was not applied.")

	TEST_ASSERT(M.pai_relinquish(pai), "The pilot could not relinquish the seat.")
	TEST_ASSERT_EQUAL(M.occupant, null, "Relinquishing left an occupant.")
	TEST_ASSERT_EQUAL(M.silicon_pilot, FALSE, "Relinquishing left the silicon pilot flag set.")
	TEST_ASSERT_EQUAL(M.pai_role(pai), MECH_PAI_COPILOT, "The relinquished pAI is not a co-pilot.")
	TEST_ASSERT_EQUAL(M.integratedpai, pai.card, "Relinquishing dropped the card.")
	TEST_ASSERT_EQUAL(pai.card.loc, M, "Relinquishing ejected the card.")
	TEST_ASSERT_EQUAL(M.icon_state, M.initial_icon + "-open", "The cabin did not open after relinquishing.")

/datum/unit_test/pai_mech/teardown_disconnect/start()
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human, get_test_turf(1, 0))
	var/mob/living/silicon/pai/pai = make_pai(get_test_turf(0, 0))
	var/obj/mecha/working/ripley/mk2/M = make_mech()
	var/list/pai_verbs = pai.verbs.Copy()
	var/list/mech_verbs = M.verbs.Copy()
	TEST_ASSERT(insert_pai(M, user, pai), "The card was not inserted.")
	var/obj/item/device/paicard/card = pai.card

	usr = pai
	pai.Topic("", list("software" = SOFT_MECH, "mech_disconnect" = "1"))
	usr = null

	assert_clean(M, pai, card, pai_verbs, mech_verbs)
	TEST_ASSERT(isturf(card.loc), "The disconnected card is not on a turf.")

/datum/unit_test/pai_mech/teardown_eject_link/start()
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human, get_test_turf(1, 0))
	var/mob/living/carbon/human/human_pilot = allocate(/mob/living/carbon/human, get_test_turf(2, 0))
	var/mob/living/silicon/pai/pai = make_pai(get_test_turf(0, 0))
	var/obj/mecha/working/ripley/mk2/M = make_mech()
	M.occupant = human_pilot
	var/list/pai_verbs = pai.verbs.Copy()
	var/list/mech_verbs = M.verbs.Copy()
	TEST_ASSERT(insert_pai(M, user, pai), "The card was not inserted.")
	var/obj/item/device/paicard/card = pai.card

	usr = human_pilot
	M.Topic("", list("eject_pai" = "1"))
	usr = null

	assert_clean(M, pai, card, pai_verbs, mech_verbs)
	TEST_ASSERT_EQUAL(M.occupant, human_pilot, "Ejecting the pAI card ejected the human pilot too.")
	TEST_ASSERT(isturf(card.loc), "The ejected card is not on a turf.")
	M.occupant = null // Left empty so the test teardown does not eject a deleted body.

/datum/unit_test/pai_mech/teardown_remove_pai_in_maintenance/start()
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human, get_test_turf(1, 0))
	var/mob/living/carbon/human/human_pilot = allocate(/mob/living/carbon/human, get_test_turf(2, 0))
	var/mob/living/silicon/pai/pai = make_pai(get_test_turf(0, 0))
	var/obj/mecha/working/ripley/mk2/M = make_mech()
	M.occupant = human_pilot
	var/list/pai_verbs = pai.verbs.Copy()
	var/list/mech_verbs = M.verbs.Copy()
	TEST_ASSERT(insert_pai(M, user, pai), "The card was not inserted.")
	var/obj/item/device/paicard/card = pai.card

	var/turf/next_to_mech = get_step(M, WEST)
	human_pilot.forceMove(next_to_mech)
	M.state = STATE_BOLTSEXPOSED
	usr = human_pilot
	M.remove_pai()
	usr = null

	assert_clean(M, pai, card, pai_verbs, mech_verbs)
	TEST_ASSERT_EQUAL(card.loc, human_pilot, "The removed card did not end up in the operator's hand.")
	M.occupant = null // Left empty so the test teardown does not eject a deleted body.

/datum/unit_test/pai_mech/teardown_go_out/start()
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human, get_test_turf(1, 0))
	var/mob/living/silicon/pai/pai = make_pai(get_test_turf(0, 0))
	var/obj/mecha/working/ripley/mk2/M = make_mech()
	var/list/pai_verbs = pai.verbs.Copy()
	var/list/mech_verbs = M.verbs.Copy()
	TEST_ASSERT(insert_pai(M, user, pai), "The card was not inserted.")
	var/obj/item/device/paicard/card = pai.card

	M.go_out()

	assert_clean(M, pai, card, pai_verbs, mech_verbs)
	TEST_ASSERT(isturf(card.loc), "go_out() did not leave the card on a turf.")

/datum/unit_test/pai_mech/teardown_mech_qdel/start()
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human, get_test_turf(1, 0))
	var/mob/living/silicon/pai/pai = make_pai(get_test_turf(0, 0))
	var/obj/mecha/working/ripley/mk2/M = make_mech()
	var/list/pai_verbs = pai.verbs.Copy()
	var/list/mech_verbs = M.verbs.Copy()
	TEST_ASSERT(insert_pai(M, user, pai), "The card was not inserted.")
	var/obj/item/device/paicard/card = pai.card

	qdel(M)

	TEST_ASSERT(QDELETED(M), "The exosuit was not deleted.")
	assert_clean(M, pai, card, pai_verbs, mech_verbs)
	TEST_ASSERT(isturf(card.loc), "Deleting the exosuit did not leave the card on a turf.")
	TEST_ASSERT_EQUAL(card.pai, pai, "Deleting the exosuit emptied the card.")
	TEST_ASSERT(!QDELETED(pai), "Deleting the exosuit killed the pAI inside the card.")

/datum/unit_test/pai_mech/teardown_pai_qdel/start()
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human, get_test_turf(1, 0))
	var/mob/living/silicon/pai/pai = make_pai(get_test_turf(0, 0))
	var/obj/mecha/working/ripley/mk2/M = make_mech()
	var/list/pai_verbs = pai.verbs.Copy()
	var/list/mech_verbs = M.verbs.Copy()
	TEST_ASSERT(insert_pai(M, user, pai), "The card was not inserted.")
	var/obj/item/device/paicard/card = pai.card

	qdel(pai)

	TEST_ASSERT(QDELETED(pai), "The pAI was not deleted.")
	assert_clean(M, pai, card, pai_verbs, mech_verbs)
	TEST_ASSERT(isturf(card.loc), "Deleting the pAI did not leave its card on a turf.")
	TEST_ASSERT_NULL(card.pai, "Deleting the pAI left the card pointing at it.")

/datum/unit_test/pai_mech/teardown_card_qdel/start()
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human, get_test_turf(1, 0))
	var/mob/living/silicon/pai/pai = make_pai(get_test_turf(0, 0))
	var/obj/mecha/working/ripley/mk2/M = make_mech()
	var/list/pai_verbs = pai.verbs.Copy()
	var/list/mech_verbs = M.verbs.Copy()
	TEST_ASSERT(insert_pai(M, user, pai), "The card was not inserted.")
	var/obj/item/device/paicard/card = pai.card

	qdel(card)

	assert_clean(M, pai, card, pai_verbs, mech_verbs, TRUE)
	TEST_ASSERT(QDELETED(pai), "Deleting the card did not kill the pAI inside it.")

/datum/unit_test/pai_mech/remove_pai_gate/start()
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human, get_test_turf(1, 0))
	var/mob/living/carbon/human/human_pilot = allocate(/mob/living/carbon/human, get_test_turf(2, 0))
	var/mob/living/silicon/pai/pai = make_pai(get_test_turf(0, 0))
	var/obj/mecha/working/ripley/mk2/M = make_mech()
	M.occupant = human_pilot
	TEST_ASSERT(insert_pai(M, user, pai), "The card was not inserted.")
	var/obj/item/device/paicard/card = pai.card

	var/turf/next_to_mech = get_step(M, WEST)
	human_pilot.forceMove(next_to_mech)

	// A player's "Remove pAI" verb is registered as this exact proc path in
	// M.verbs. call() runs that path with src = M, the way verb dispatch does,
	// instead of the polymorphic override a direct M.remove_pai() would pick.
	var/verb_path = /atom/movable/proc/remove_pai
	TEST_ASSERT(verb_path in M.verbs, "The mech does not offer the Remove pAI verb.")

	usr = human_pilot
	call(M, verb_path)()
	usr = null
	TEST_ASSERT_EQUAL(M.integratedpai, card, "A pAI card was pulled out without exposing the maintenance bolts.")
	TEST_ASSERT_EQUAL(card.loc, M, "The card left the exosuit without exposing the maintenance bolts.")

	M.state = STATE_BOLTSEXPOSED
	usr = human_pilot
	call(M, verb_path)()
	usr = null
	TEST_ASSERT_NULL(M.integratedpai, "The pAI card was not removed with the maintenance bolts exposed.")
	TEST_ASSERT_EQUAL(card.loc, human_pilot, "The removed card did not end up in the operator's hand.")
	M.occupant = null // Left empty so the test teardown does not eject a deleted body.

/datum/unit_test/pai_mech/dna_lock_ignores_pai/start()
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human, get_test_turf(1, 0))
	var/mob/living/silicon/pai/pai = make_pai(get_test_turf(0, 0))
	var/obj/mecha/working/ripley/mk2/M = make_mech()
	TEST_ASSERT(insert_pai(M, user, pai), "The card was not inserted.")

	usr = pai
	M.Topic("", list("dna_lock" = "1"))
	usr = null
	TEST_ASSERT_NULL(M.dna, "The DNA-lock sampled an unbound pAI.")

	pai.dna = user.dna
	usr = pai
	M.Topic("", list("dna_lock" = "1"))
	usr = null
	TEST_ASSERT_NULL(M.dna, "The DNA-lock sampled a bound pAI's master DNA.")

/datum/unit_test/pai_mech/uninstall_refused_while_slotted/start()
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human, get_test_turf(1, 0))
	var/mob/living/silicon/pai/pai = make_pai(get_test_turf(0, 0))
	var/obj/mecha/working/ripley/mk2/M = make_mech()
	TEST_ASSERT(insert_pai(M, user, pai), "The card was not inserted.")
	TEST_ASSERT(SOFT_MECH in pai.software, "The pAI does not have the exosuit control software.")
	pai.ram = 50

	usr = pai
	pai.Topic("", list("software" = SOFT_UN, "sub" = "1", "uninstall" = SOFT_MECH))
	usr = null

	TEST_ASSERT(SOFT_MECH in pai.software, "The slotted pAI uninstalled its exosuit control software.")
	TEST_ASSERT_EQUAL(pai.ram, 50, "The refused uninstall refunded RAM.")
	TEST_ASSERT_EQUAL(pai.uninstallprogress, -1, "The refused uninstall started an uninstall loop.")

/datum/unit_test/pai_mech/mech_destroy_keeps_cards/start()
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human, get_test_turf(1, 0))
	var/mob/living/silicon/pai/pilot = make_pai(get_test_turf(0, 0))
	var/obj/mecha/working/ripley/mk2/pilot_mech = make_mech()
	TEST_ASSERT(insert_pai(pilot_mech, user, pilot), "The pilot's card was not inserted.")
	var/obj/item/device/paicard/pilot_card = pilot.card
	qdel(pilot_mech)

	TEST_ASSERT(QDELETED(pilot_mech), "The pilot's exosuit was not deleted.")
	TEST_ASSERT(isturf(pilot_card.loc), "The pilot's card is not on a turf after the exosuit was destroyed.")
	TEST_ASSERT_EQUAL(pilot_card.pai, pilot, "The pilot's card was emptied by the exosuit's destruction.")
	TEST_ASSERT(!QDELETED(pilot), "The pilot was deleted with the exosuit.")

	var/mob/living/carbon/human/human_pilot = allocate(/mob/living/carbon/human, get_test_turf(2, 0))
	var/mob/living/silicon/pai/copilot = make_pai(get_test_turf(0, 1))
	var/obj/mecha/working/ripley/mk2/copilot_mech = make_mech(/obj/mecha/working/ripley/mk2, get_test_turf(4, 0))
	copilot_mech.occupant = human_pilot
	TEST_ASSERT(insert_pai(copilot_mech, user, copilot), "The co-pilot's card was not inserted.")
	var/obj/item/device/paicard/copilot_card = copilot.card
	qdel(copilot_mech)

	TEST_ASSERT(QDELETED(copilot_mech), "The co-pilot's exosuit was not deleted.")
	TEST_ASSERT(isturf(copilot_card.loc), "The co-pilot's card is not on a turf after the exosuit was destroyed.")
	TEST_ASSERT_EQUAL(copilot_card.pai, copilot, "The co-pilot's card was emptied by the exosuit's destruction.")
	TEST_ASSERT(!QDELETED(copilot), "The co-pilot was deleted with the exosuit.")

/datum/unit_test/pai_mech/copilot_persists_after_human_exit/start()
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human, get_test_turf(1, 0))
	var/mob/living/carbon/human/human_pilot = allocate(/mob/living/carbon/human, get_test_turf(2, 0))
	var/mob/living/silicon/pai/pai = make_pai(get_test_turf(0, 0))
	var/obj/mecha/working/ripley/mk2/M = make_mech()
	M.occupant = human_pilot
	TEST_ASSERT(insert_pai(M, user, pai), "The card was not inserted.")
	var/obj/item/device/paicard/card = pai.card

	M.go_out()

	TEST_ASSERT_NULL(M.occupant, "The human pilot did not leave the exosuit.")
	TEST_ASSERT_EQUAL(M.integratedpai, card, "Leaving the seat dropped the co-pilot's card from the slot.")
	TEST_ASSERT_EQUAL(card.loc, M, "The co-pilot's card left the exosuit with the human pilot.")
	TEST_ASSERT_EQUAL(pai.get_mecha(), M, "The slotted co-pilot lost its mech when the human left.")
	TEST_ASSERT_EQUAL(M.pai_role(pai), MECH_PAI_COPILOT, "The card is slotted but the pAI is not a co-pilot.")

/datum/unit_test/pai_mech/copilot_port_with_empty_seat/start()
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human, get_test_turf(1, 0))
	var/mob/living/silicon/pai/pai = make_pai(get_test_turf(0, 0))
	var/obj/mecha/working/ripley/mk2/M = make_mech()
	TEST_ASSERT(insert_pai(M, user, pai), "The card was not inserted.")
	TEST_ASSERT(M.pai_relinquish(pai), "The pilot could not relinquish the seat.")
	TEST_ASSERT_NULL(M.occupant, "The seat is not empty.")

	var/obj/machinery/atmospherics/unary/portables_connector/port = allocate(/obj/machinery/atmospherics/unary/portables_connector, M.loc)
	usr = pai
	pai.Topic("", list("software" = SOFT_MECH, "mech_port" = "1"))
	usr = null
	TEST_ASSERT_EQUAL(M.connected_port, port, "A co-pilot with an empty seat could not connect the exosuit to a port.")
	TEST_ASSERT_EQUAL(port.connected_device, M, "The port did not record the exosuit connection.")

	usr = pai
	pai.Topic("", list("software" = SOFT_MECH, "mech_port" = "1"))
	usr = null
	TEST_ASSERT_NULL(M.connected_port, "A co-pilot with an empty seat could not disconnect the exosuit from the port.")

/datum/unit_test/pai_mech/pai_pilot_is_active_predicate/start()
	var/mob/living/carbon/human/alive = allocate(/mob/living/carbon/human, get_test_turf(1, 0))
	var/mob/living/carbon/human/dead = allocate(/mob/living/carbon/human, get_test_turf(2, 0))
	dead.stat = DEAD

	// No client: false whatever the stat is.
	var/obj/mecha/working/ripley/mk2/plain = make_mech()
	TEST_ASSERT(!plain.pai_pilot_is_active(alive), "An occupant without a client counted as an active pilot.")
	TEST_ASSERT(!plain.pai_pilot_is_active(dead), "A dead occupant without a client counted as an active pilot.")
	TEST_ASSERT(!plain.pai_pilot_is_active(null), "No occupant at all counted as an active pilot.")

	// The hook supplies the client, so the production stat check is what these
	// two assertions see.
	var/obj/mecha/working/ripley/mk2/pai_mech_active_pilot/hooked = make_mech(/obj/mecha/working/ripley/mk2/pai_mech_active_pilot, get_test_turf(4, 0))
	TEST_ASSERT(hooked.pai_pilot_is_active(alive), "A live pilot this chassis reports a client for was not active.")
	TEST_ASSERT(!hooked.pai_pilot_is_active(dead), "A dead pilot this chassis reports a client for was active.")

/datum/unit_test/pai_mech/destroy_under_lock_controls/start()
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human, get_test_turf(1, 0))

	// The pAI pilot's go_out() bails on the lock; Destroy()'s pai_release must
	// still put the card on the turf.
	var/mob/living/silicon/pai/pilot = make_pai(get_test_turf(0, 0))
	var/obj/mecha/working/ripley/mk2/pilot_mech = make_mech()
	TEST_ASSERT(insert_pai(pilot_mech, user, pilot), "The pilot's card was not inserted.")
	var/obj/item/device/paicard/pilot_card = pilot.card
	pilot_mech.lock_controls = TRUE
	qdel(pilot_mech)

	TEST_ASSERT(QDELETED(pilot_mech), "The locked pilot's exosuit was not deleted.")
	TEST_ASSERT(isturf(pilot_card.loc), "The locked pilot's card is not on a turf after destruction.")
	TEST_ASSERT_EQUAL(pilot_card.pai, pilot, "The locked pilot's card was emptied by the destruction.")
	TEST_ASSERT(!QDELETED(pilot), "The locked pilot was deleted with the exosuit.")
	TEST_ASSERT_NULL(pilot_mech.occupant, "The deleted exosuit still has a pilot.")

	// A slotted co-pilot under the same lock is released by Destroy() too.
	var/mob/living/carbon/human/human_pilot = allocate(/mob/living/carbon/human, get_test_turf(2, 0))
	var/mob/living/silicon/pai/copilot = make_pai(get_test_turf(0, 1))
	var/obj/mecha/working/ripley/mk2/copilot_mech = make_mech(/obj/mecha/working/ripley/mk2, get_test_turf(4, 0))
	copilot_mech.occupant = human_pilot
	TEST_ASSERT(insert_pai(copilot_mech, user, copilot), "The co-pilot's card was not inserted.")
	var/obj/item/device/paicard/copilot_card = copilot.card
	copilot_mech.lock_controls = TRUE
	qdel(copilot_mech)

	TEST_ASSERT(QDELETED(copilot_mech), "The locked co-pilot's exosuit was not deleted.")
	TEST_ASSERT(isturf(copilot_card.loc), "The locked co-pilot's card is not on a turf after destruction.")
	TEST_ASSERT_EQUAL(copilot_card.pai, copilot, "The locked co-pilot's card was emptied by the destruction.")
	TEST_ASSERT(!QDELETED(copilot), "The locked co-pilot was deleted with the exosuit.")

/datum/unit_test/pai_mech/entry_attackby/start()
	var/turf/T = get_test_turf(4, 3)
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human, T)
	var/mob/living/silicon/pai/pai = make_pai(T)
	var/obj/item/device/paicard/card = pai.card
	card.forceMove(user)
	user.put_in_hands(card)
	var/obj/mecha/working/ripley/mk2/M = make_mech(/obj/mecha/working/ripley/mk2, centre)

	M.attackby(card, user)

	TEST_ASSERT_EQUAL(M.integratedpai, card, "attackby() did not insert the card through try_insert_pai().")
	TEST_ASSERT_EQUAL(card.loc, M, "The card attackby() inserted is not inside the exosuit.")
	TEST_ASSERT_EQUAL(M.occupant, pai, "The attackby() insertion did not seat the pAI in the empty exosuit.")
	TEST_ASSERT_EQUAL(M.pai_role(pai), MECH_PAI_PILOT, "The attackby() insertion made the pAI a co-pilot.")
	M.eject_integratedpai_if_present()

/datum/unit_test/pai_mech/entry_attackby_refusal/start()
	var/turf/T = get_test_turf(4, 3)
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human, T)
	var/mob/living/silicon/pai/pai = make_pai(T, FALSE)
	var/obj/item/device/paicard/card = pai.card
	card.forceMove(user)
	user.put_in_hands(card)
	var/obj/mecha/working/ripley/mk2/M = make_mech(/obj/mecha/working/ripley/mk2, centre)

	M.attackby(card, user)

	TEST_ASSERT_NULL(M.integratedpai, "attackby() inserted a pAI without the exosuit control software.")
	TEST_ASSERT_EQUAL(card.loc, user, "The refused card left the user's hand.")

/datum/unit_test/pai_mech/screen_routing/start()
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human, get_test_turf(1, 0))
	var/mob/living/silicon/pai/pai = make_pai(get_test_turf(0, 0))
	var/obj/mecha/working/ripley/mk2/M = make_mech()
	TEST_ASSERT(insert_pai(M, user, pai), "The card was not inserted.")

	usr = pai
	pai.Topic("", list("software" = SOFT_MECH, "mech_relinquish" = "1"))
	usr = null
	TEST_ASSERT_NULL(M.occupant, "The screen's relinquish action did not empty the seat.")
	TEST_ASSERT_EQUAL(M.pai_role(pai), MECH_PAI_COPILOT, "The screen's relinquish action did not make the pAI a co-pilot.")

	var/lights_before = M.lights
	usr = pai
	pai.Topic("", list("software" = SOFT_MECH, "mech_lights" = "1"))
	usr = null
	TEST_ASSERT_EQUAL(M.lights, !lights_before, "The screen's lights action did not toggle the lights.")

	var/obj/machinery/atmospherics/unary/portables_connector/port = allocate(/obj/machinery/atmospherics/unary/portables_connector, M.loc)
	usr = pai
	pai.Topic("", list("software" = SOFT_MECH, "mech_port" = "1"))
	usr = null
	TEST_ASSERT_EQUAL(M.connected_port, port, "The screen's port action did not connect the exosuit.")
	usr = pai
	pai.Topic("", list("software" = SOFT_MECH, "mech_port" = "1"))
	usr = null
	TEST_ASSERT_NULL(M.connected_port, "The screen's port action did not disconnect the exosuit.")

	usr = pai
	pai.Topic("", list("software" = SOFT_MECH, "mech_take_control" = "1"))
	usr = null
	TEST_ASSERT_EQUAL(M.occupant, pai, "The screen's take-control action did not seat the pAI.")
	TEST_ASSERT_EQUAL(M.pai_role(pai), MECH_PAI_PILOT, "The screen's take-control action did not make the pAI the pilot.")

/datum/unit_test/pai_mech/dna_lock_link_hidden_for_pai/start()
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human, get_test_turf(1, 0))
	var/mob/living/silicon/pai/pai = make_pai(get_test_turf(0, 0))
	var/obj/mecha/working/ripley/mk2/M = make_mech()
	TEST_ASSERT(insert_pai(M, user, pai), "The card was not inserted.")
	TEST_ASSERT(!findtext(M.get_commands(), "dna_lock=1"), "The stats HTML offers the DNA-lock to a pAI pilot.")
	M.eject_integratedpai_if_present()

	var/mob/living/carbon/human/human_pilot = allocate(/mob/living/carbon/human, get_test_turf(2, 0))
	var/obj/mecha/working/ripley/mk2/human_mech = make_mech(/obj/mecha/working/ripley/mk2, get_test_turf(4, 0))
	human_mech.occupant = human_pilot
	TEST_ASSERT(findtext(human_mech.get_commands(), "dna_lock=1"), "The stats HTML hides the DNA-lock from a human pilot.")
	human_mech.occupant = null // Left empty so the test teardown does not eject a deleted body.

/datum/unit_test/pai_mech/screen_charge_uses_relay/start()
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human, get_test_turf(1, 0))
	var/mob/living/silicon/pai/pai = make_pai(get_test_turf(0, 0))
	var/obj/mecha/working/ripley/mk2/M = make_mech()
	TEST_ASSERT(insert_pai(M, user, pai), "The card was not inserted.")

	var/obj/item/mecha_parts/mecha_equipment/tesla_energy_relay/R = allocate(/obj/item/mecha_parts/mecha_equipment/tesla_energy_relay, M)
	var/area/A = get_area(M)
	var/power_equip = A.power_equip
	A.power_equip = 1
	R.set_active(TRUE)
	M.cell.charge = 0
	var/charge = M.get_charge()
	TEST_ASSERT_EQUAL(charge, 1000, "The relay did not override the charge, so the test proves nothing.")
	var/expected = round(charge / M.cell.maxcharge * 100)
	TEST_ASSERT(expected != 0, "The relay charge rounded to 0%, so the test proves nothing.")
	TEST_ASSERT(findtext(pai.mechControl(), "[expected]%"), "The exosuit screen did not show the overridden [expected]% charge.")
	A.power_equip = power_equip

/datum/unit_test/pai_mech/copilot_message_throttle/start()
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human, get_test_turf(1, 0))
	var/mob/living/silicon/pai/pai = make_pai(get_test_turf(0, 0))
	var/obj/mecha/working/ripley/mk2/M = make_mech()
	TEST_ASSERT(insert_pai(M, user, pai), "The card was not inserted.")
	TEST_ASSERT(M.pai_relinquish(pai), "The pilot could not relinquish the seat.")
	TEST_ASSERT_NULL(M.occupant, "The seat is not empty.")

	M.last_message = 0
	M.occupant_message("throttle me", TRUE)
	TEST_ASSERT(M.last_message != 0, "A co-pilot-only message did not update the spam throttle.")
	var/sent_at = M.last_message
	M.occupant_message("throttle me again", TRUE)
	TEST_ASSERT_EQUAL(M.last_message, sent_at, "A second co-pilot-only message bypassed the spam throttle.")

/datum/unit_test/pai_mech/locked_controls_block_disconnect_and_relinquish/start()
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human, get_test_turf(1, 0))
	var/mob/living/silicon/pai/pai = make_pai(get_test_turf(0, 0))
	var/obj/mecha/working/ripley/mk2/M = make_mech()
	TEST_ASSERT(insert_pai(M, user, pai), "The card was not inserted.")
	var/obj/item/device/paicard/card = pai.card

	M.lock_controls = TRUE
	usr = pai
	pai.Topic("", list("software" = SOFT_MECH, "mech_disconnect" = "1"))
	usr = null
	TEST_ASSERT_EQUAL(M.integratedpai, card, "The pAI disconnected while the controls were locked.")
	TEST_ASSERT_EQUAL(M.occupant, pai, "The locked controls let the pAI leave the seat.")
	TEST_ASSERT_EQUAL(M.pai_relinquish(pai), FALSE, "The pAI relinquished the seat while the controls were locked.")

	M.lock_controls = FALSE
	TEST_ASSERT(M.pai_relinquish(pai), "The pAI could not relinquish after the controls unlocked.")

/datum/unit_test/pai_mech/emp_hits_slotted_pilot/start()
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human, get_test_turf(1, 0))
	var/mob/living/silicon/pai/pai = make_pai(get_test_turf(0, 0))
	pai.software += SOFT_RT // Deterministic 15 s silence and no death roll.
	var/obj/mecha/working/ripley/mk2/M = make_mech()
	TEST_ASSERT(insert_pai(M, user, pai), "The card was not inserted.")
	var/obj/item/device/paicard/card = pai.card
	TEST_ASSERT_EQUAL(pai.silence_time, null, "The pAI started out silenced.")

	M.emp_act(2)

	TEST_ASSERT(pai.silence_time && pai.silence_time > world.time, "The exosuit EMP did not reach the slotted pilot.")
	TEST_ASSERT_EQUAL(M.integratedpai, card, "The EMP unslotted the pilot's card.")
	TEST_ASSERT_EQUAL(card.loc, M, "The EMP moved the card out of the exosuit.")
	TEST_ASSERT_EQUAL(pai.loc, card, "The EMP moved the pilot out of its card.")

/datum/unit_test/pai_mech/emp_hits_slotted_copilot/start()
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human, get_test_turf(1, 0))
	var/mob/living/carbon/human/human_pilot = allocate(/mob/living/carbon/human, get_test_turf(2, 0))
	var/mob/living/silicon/pai/pai = make_pai(get_test_turf(0, 0))
	pai.software += SOFT_RT
	var/obj/mecha/working/ripley/mk2/M = make_mech()
	M.occupant = human_pilot
	TEST_ASSERT(insert_pai(M, user, pai), "The card was not inserted.")
	TEST_ASSERT_EQUAL(M.pai_role(pai), MECH_PAI_COPILOT, "The slotted pAI is not a co-pilot.")
	var/obj/item/device/paicard/card = pai.card
	TEST_ASSERT_EQUAL(pai.silence_time, null, "The pAI started out silenced.")

	M.emp_act(2)

	TEST_ASSERT(pai.silence_time && pai.silence_time > world.time, "The exosuit EMP did not reach the slotted co-pilot.")
	TEST_ASSERT_EQUAL(M.integratedpai, card, "The EMP unslotted the co-pilot's card.")
	TEST_ASSERT_EQUAL(card.loc, M, "The EMP moved the co-pilot's card out of the exosuit.")
	TEST_ASSERT_EQUAL(M.pai_role(pai), MECH_PAI_COPILOT, "The EMP changed the co-pilot's role.")
	M.occupant = null // Left empty so the test teardown does not eject a deleted body.

/datum/unit_test/pai_mech/emp_without_a_card/start()
	var/obj/mecha/working/ripley/mk2/M = make_mech()
	TEST_ASSERT_NULL(M.integratedpai, "The card-free exosuit started with a card.")

	M.emp_act(2)

	TEST_ASSERT_NULL(M.integratedpai, "The card-free exosuit gained a pAI card from the EMP.")
	TEST_ASSERT(!QDELETED(M), "The EMP deleted the card-free exosuit.")
	TEST_ASSERT(M.health < initial(M.health), "The card-free exosuit did not take the cell/equipment EMP path.")

// The mech equipment buttons are the equipment's linked mech spell, granted to
// the occupant by refresh_spells(). A bare mech has no buttons for anyone; this
// pins that a pAI pilot gets the same buttons as a human when equipment exists.
/datum/unit_test/pai_mech/pilot_gets_equipment_spells/start()
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human, get_test_turf(1, 0))
	var/mob/living/silicon/pai/pai = make_pai(get_test_turf(0, 0))
	var/obj/mecha/working/ripley/mk2/M = make_mech()
	var/obj/item/mecha_parts/mecha_equipment/tool/drill/D = allocate(/obj/item/mecha_parts/mecha_equipment/tool/drill, M)
	TEST_ASSERT_NOTNULL(D.linked_spell, "The drill has no linked mech spell, so the test would prove nothing.")
	TEST_ASSERT(insert_pai(M, user, pai), "The card was not inserted.")
	TEST_ASSERT(D.linked_spell in pai.spell_list, "The pAI pilot did not receive the drill's mech spell.")

	var/has_mech_master = FALSE
	if(pai.spell_masters)
		for(var/obj/abstract/screen/movable/spell_master/SM in pai.spell_masters)
			if(istype(SM, /obj/abstract/screen/movable/spell_master/mech))
				has_mech_master = TRUE
				break
	TEST_ASSERT(has_mech_master, "The pAI pilot did not get a mech spell master for the equipment button.")

	// Parity control: a human pilot on the same kind of chassis and equipment.
	var/mob/living/carbon/human/human_pilot = allocate(/mob/living/carbon/human, get_test_turf(2, 0))
	var/obj/mecha/working/ripley/mk2/human_mech = make_mech(/obj/mecha/working/ripley/mk2, get_test_turf(4, 0))
	var/obj/item/mecha_parts/mecha_equipment/tool/drill/human_drill = allocate(/obj/item/mecha_parts/mecha_equipment/tool/drill, human_mech)
	human_mech.occupant = human_pilot
	human_mech.refresh_spells()
	TEST_ASSERT(human_drill.linked_spell in human_pilot.spell_list, "A human pilot did not receive the drill's mech spell.")
	human_mech.occupant = null // Left empty so the test teardown does not eject a deleted body.

	// A co-pilot shares the card but not the controls, so no mech spells.
	var/mob/living/carbon/human/copilot_driver = allocate(/mob/living/carbon/human, get_test_turf(2, 1))
	var/mob/living/silicon/pai/copilot = make_pai(get_test_turf(0, 1))
	var/obj/mecha/working/ripley/mk2/copilot_mech = make_mech(/obj/mecha/working/ripley/mk2, get_test_turf(4, 2))
	var/obj/item/mecha_parts/mecha_equipment/tool/drill/copilot_drill = allocate(/obj/item/mecha_parts/mecha_equipment/tool/drill, copilot_mech)
	copilot_mech.occupant = copilot_driver
	copilot_mech.refresh_spells()
	TEST_ASSERT(insert_pai(copilot_mech, user, copilot), "The co-pilot's card was not inserted.")
	TEST_ASSERT_EQUAL(copilot_mech.pai_role(copilot), MECH_PAI_COPILOT, "The slotted pAI is not a co-pilot.")
	TEST_ASSERT(!(copilot_drill.linked_spell in copilot.spell_list), "The co-pilot received the pilot's mech spells.")
	TEST_ASSERT(copilot_drill.linked_spell in copilot_driver.spell_list, "The human pilot lost the mech spell when the co-pilot was slotted.")
	copilot_mech.occupant = null

	// Relinquishing must take the buttons away with the controls.
	TEST_ASSERT(M.pai_relinquish(pai), "The pilot could not relinquish the seat.")
	TEST_ASSERT(!(D.linked_spell in pai.spell_list), "Relinquishing left the mech spell on the pAI.")

/datum/unit_test/pai_mech/pilot_click_respects_attack_delayer_and_turf_guard/start()
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human, get_test_turf(1, 0))
	var/mob/living/silicon/pai/pai = make_pai(get_test_turf(0, 0))
	var/obj/mecha/working/ripley/mk2/M = make_mech()
	var/turf/target_turf = get_step(M, SOUTH)
	var/obj/item/mecha_parts/mecha_equipment/tool/pai_mech_action_recorder/rec = allocate(/obj/item/mecha_parts/mecha_equipment/tool/pai_mech_action_recorder, M)
	M.equipment += rec
	M.selected = rec

	TEST_ASSERT(insert_pai(M, user, pai), "The card was not inserted.")

	// Click on an item stored inside a mob's inventory must be blocked.
	var/obj/item/weapon/card/id/held = allocate(/obj/item/weapon/card/id, user)
	M.on_integrated_pai_click(pai, held)
	TEST_ASSERT_EQUAL(rec.action_count, 0, "The pAI pilot fired equipment at an inventory item not on a turf.")

	// Normal turf click fires once, then attack_delayer blocks immediate repeat.
	M.on_integrated_pai_click(pai, target_turf)
	TEST_ASSERT_EQUAL(rec.action_count, 1, "The pAI pilot could not click an open turf.")
	pai.delayNextAttack(MECHA_MELEE_DELAY)
	M.on_integrated_pai_click(pai, target_turf)
	TEST_ASSERT_EQUAL(rec.action_count, 1, "The pAI pilot bypassed attack_delayer on a consecutive click.")

/datum/unit_test/pai_mech/open_topped_mech_refuses_airtank_and_port/start()
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human, get_test_turf(1, 0))
	var/mob/living/silicon/pai/pai = make_pai(get_test_turf(0, 0))
	var/obj/mecha/working/ripley/M = make_mech(/obj/mecha/working/ripley)
	var/obj/machinery/atmospherics/unary/portables_connector/port = allocate(/obj/machinery/atmospherics/unary/portables_connector, centre)

	TEST_ASSERT_EQUAL(M.has_internal_airtank(), FALSE, "An open-topped Ripley reported an internal airtank.")
	TEST_ASSERT(insert_pai(M, user, pai), "The card was not inserted into the open-topped Ripley.")

	var/html = pai.mechControl()
	TEST_ASSERT(!findtext(html, "mech_port"), "Exosuit Control offered port connection on a tankless mech.")
	TEST_ASSERT(!findtext(html, "mech_airtank"), "Exosuit Control offered air tank toggle on a tankless mech.")
	TEST_ASSERT_EQUAL(M.connect(port), FALSE, "Connecting a tankless mech to a port succeeded.")
	TEST_ASSERT_NULL(M.connected_port, "Failed port connect left connected_port set on a tankless mech.")

/datum/unit_test/pai_mech/external_card_exit_tears_down_pilot/start()
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human, get_test_turf(1, 0))
	var/mob/living/silicon/pai/pai = make_pai(get_test_turf(0, 0))
	var/obj/mecha/working/ripley/mk2/M = make_mech()
	var/obj/item/mecha_parts/mecha_equipment/tool/drill/D = allocate(/obj/item/mecha_parts/mecha_equipment/tool/drill, M)
	var/list/pai_verbs = pai.verbs.Copy()
	var/list/mech_verbs = M.verbs.Copy()
	var/obj/item/device/paicard/card = pai.card

	TEST_ASSERT(insert_pai(M, user, pai), "The card was not inserted.")
	TEST_ASSERT_EQUAL(M.occupant, pai, "The pAI did not become the pilot.")

	// Simulate teleport / external forceMove of the slotted card.
	card.forceMove(get_test_turf(2, 0))

	assert_clean(M, pai, card, pai_verbs, mech_verbs)
	TEST_ASSERT_EQUAL(M.silicon_pilot, FALSE, "External card exit left silicon_pilot set.")
	TEST_ASSERT(!(D.linked_spell in pai.spell_list), "External card exit left mech spells on the pAI.")
	TEST_ASSERT_NULL(M.occupant, "External card exit left occupant pointing at the pAI.")

/datum/unit_test/pai_mech/marauder_zoom_clears_on_pai_relinquish_and_release/start()
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human, get_test_turf(1, 0))
	var/mob/living/silicon/pai/pai = make_pai(get_test_turf(0, 0))
	var/obj/mecha/combat/marauder/M = make_mech(/obj/mecha/combat/marauder)
	M.operation_req_access = list()

	TEST_ASSERT(insert_pai(M, user, pai), "The card was not inserted into the Marauder.")
	M.zoom = TRUE
	TEST_ASSERT(M.pai_relinquish(pai), "The pAI could not relinquish the Marauder.")
	TEST_ASSERT_EQUAL(M.zoom, FALSE, "Relinquishing a zoomed Marauder left zoom enabled.")

	TEST_ASSERT(M.pai_take_control(pai), "The pAI could not retake control of the Marauder.")
	M.zoom = TRUE
	TEST_ASSERT(M.pai_release(get_test_turf(1, 0)), "The pAI could not release from the Marauder.")
	TEST_ASSERT_EQUAL(M.zoom, FALSE, "Releasing from a zoomed Marauder left zoom enabled.")

/datum/unit_test/pai_mech/access_locked_mech_checks_inserter_access/start()
	var/turf/T = get_test_turf(1, 0)
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human, T)
	var/mob/living/silicon/pai/pai = make_pai(get_test_turf(0, 0))
	var/obj/mecha/working/ripley/mk2/M = make_mech()
	M.operation_req_access = list(access_syndicate)
	pai.card.forceMove(user)

	TEST_ASSERT_EQUAL(M.can_insert_pai(pai.card, user), FALSE, "An access-locked exosuit accepted a pAI card from an unauthorized user.")

	var/obj/item/weapon/card/id/syndie_id = allocate(/obj/item/weapon/card/id, user)
	syndie_id.access = list(access_syndicate)
	TEST_ASSERT(user.put_in_hands(syndie_id), "Test human could not hold the syndicate ID card.")
	TEST_ASSERT_EQUAL(M.can_insert_pai(pai.card, user), TRUE, "An access-locked exosuit refused a pAI card from an authorized user.")

/datum/unit_test/pai_mech/copilot_stats_and_zero_maxcharge_safety/start()
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human, get_test_turf(1, 0))
	var/mob/living/carbon/human/human_pilot = allocate(/mob/living/carbon/human, get_test_turf(2, 0))
	var/mob/living/silicon/pai/pai = make_pai(get_test_turf(0, 0))
	var/obj/mecha/working/ripley/mk2/M = make_mech()
	M.occupant = human_pilot
	TEST_ASSERT(insert_pai(M, user, pai), "The co-pilot card was not inserted.")

	var/copilot_cmds = M.get_commands(pai)
	TEST_ASSERT(!findtext(copilot_cmds, "dna_lock"), "Co-pilot stats commands exposed DNA-lock.")
	TEST_ASSERT(!findtext(copilot_cmds, "eject_pai"), "Co-pilot stats commands exposed Eject pAI card.")
	TEST_ASSERT(!findtext(copilot_cmds, "change_name"), "Co-pilot stats commands exposed Change exosuit name.")
	TEST_ASSERT(findtext(copilot_cmds, "toggle_lights"), "Co-pilot stats commands omitted Toggle Lights.")

	// Short-circuit draining cell.maxcharge to 0 must not divide by zero.
	var/orig_maxcharge = M.cell.maxcharge
	M.cell.maxcharge = 0
	var/html = pai.mechControl()
	M.cell.maxcharge = orig_maxcharge
	TEST_ASSERT(findtext(html, "No powercell installed"), "mechControl() did not fall back cleanly when cell.maxcharge was zero.")

	M.occupant = null

/datum/unit_test/pai_mech/nullspace_eject_does_not_teardown_prematurely/start()
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human, get_test_turf(1, 0))
	var/mob/living/silicon/pai/pai = make_pai(get_test_turf(0, 0))
	var/obj/mecha/working/ripley/mk2/M = make_mech()
	var/obj/item/device/paicard/card = pai.card

	TEST_ASSERT(insert_pai(M, user, pai), "The card was not inserted.")
	M.forceMove(null)
	TEST_ASSERT_EQUAL(M.eject_integratedpai_if_present(), FALSE, "Ejecting in nullspace succeeded without a turf.")
	TEST_ASSERT_EQUAL(M.integratedpai, card, "Failed nullspace eject cleared integratedpai.")
	TEST_ASSERT_EQUAL(M.occupant, pai, "Failed nullspace eject prematurely vacated occupant.")
	M.forceMove(centre)
