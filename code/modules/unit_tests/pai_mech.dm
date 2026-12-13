// The pAI exosuit pilot: the card sits in the chassis slot and the pAI mob
// stays inside it, so the pilot is also occupant while a co-pilot is a slotted
// pAI that is not occupant. These tests pin insertion, the derived role, the
// access denial, movement gating, seat changes and every teardown exit.
//
// can_insert_pai()/install_pai() are called directly to skip the do_after(),
// and the test pAI overrides only the client check, so production code is not
// weakened for the tests.

/mob/living/silicon/pai/pai_mech_test

/mob/living/silicon/pai/pai_mech_test/pai_has_client()
	return TRUE

// A chassis that always reports an active pilot, to pin the refusal without a
// real client (which a headless test cannot have).
/obj/mecha/working/ripley/mk2/pai_mech_active_pilot

/obj/mecha/working/ripley/mk2/pai_mech_active_pilot/pai_pilot_is_active(mob/living/M)
	return !!M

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

	var/mob/living/silicon/pai/no_soft = make_pai(T, FALSE)
	no_soft.card.forceMove(user)
	TEST_ASSERT_EQUAL(M.can_insert_pai(no_soft.card, user), FALSE, "A pAI without exosuit control software was accepted.")

	var/mob/living/silicon/pai/pai = make_pai(T)
	var/obj/item/device/paicard/card = pai.card
	card.forceMove(user)

	M.dna = user.dna.unique_enzymes
	pai.dna = user.dna
	TEST_ASSERT_EQUAL(M.can_insert_pai(card, user), FALSE, "A DNA-locked exosuit accepted a pAI, even one bound to the lock's owner.")
	M.dna = null

	M.state = STATE_BOLTSEXPOSED
	TEST_ASSERT_EQUAL(M.can_insert_pai(card, user), FALSE, "An exosuit with its maintenance panel open accepted a pAI card.")
	M.state = STATE_BOLTSHIDDEN

	pai.stat = DEAD
	TEST_ASSERT_EQUAL(M.can_insert_pai(card, user), FALSE, "A dead pAI was accepted.")
	pai.stat = CONSCIOUS

	TEST_ASSERT_EQUAL(M.can_insert_pai(card, user), TRUE, "A valid pAI card was refused.")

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

	var/mob/living/simple_animal/hostile/carp/target = allocate(/mob/living/simple_animal/hostile/carp, get_test_turf(6, 6))
	var/health_before = target.health
	M.click_action(target, pai)
	TEST_ASSERT_EQUAL(target.health, health_before, "The co-pilot attacked through the exosuit.")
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
	TEST_ASSERT_EQUAL(busy.pai_can_take_seat(busy_pai), FALSE, "A co-pilot could displace a live pilot.")
	TEST_ASSERT_EQUAL(busy.pai_take_seat(busy_pai), FALSE, "pai_take_seat() displaced a live pilot.")
	TEST_ASSERT_EQUAL(busy.occupant, active, "The live pilot was displaced.")

	// An empty seat is taken.
	var/mob/living/silicon/pai/free_pai = make_pai(get_test_turf(0, 1))
	var/obj/mecha/working/ripley/mk2/free = make_mech(/obj/mecha/working/ripley/mk2, get_test_turf(4, 4))
	TEST_ASSERT(insert_pai(free, user, free_pai), "The card was not inserted into the free exosuit.")
	TEST_ASSERT(free.pai_relinquish(free_pai), "The pilot could not relinquish the seat.")
	TEST_ASSERT(free.pai_can_take_seat(free_pai), "An empty seat could not be taken.")
	TEST_ASSERT(free.pai_take_seat(free_pai), "pai_take_seat() refused an empty seat.")
	TEST_ASSERT_EQUAL(free.occupant, free_pai, "Taking the empty seat did not make the pAI the pilot.")

	// A dead pilot's body is ejected to a turf.
	var/mob/living/carbon/human/dead_pilot = allocate(/mob/living/carbon/human, get_test_turf(2, 1))
	dead_pilot.stat = DEAD
	var/mob/living/silicon/pai/dead_mech_pai = make_pai(get_test_turf(0, 2))
	var/obj/mecha/working/ripley/mk2/dead_mech = make_mech(/obj/mecha/working/ripley/mk2, get_test_turf(4, 6))
	dead_mech.occupant = dead_pilot
	TEST_ASSERT(insert_pai(dead_mech, user, dead_mech_pai), "The card was not inserted into the dead pilot's exosuit.")
	TEST_ASSERT(dead_mech.pai_take_seat(dead_mech_pai), "The co-pilot could not take a dead pilot's seat.")
	TEST_ASSERT_EQUAL(dead_mech.occupant, dead_mech_pai, "The pAI did not become the pilot of the dead pilot's exosuit.")
	TEST_ASSERT(dead_pilot.loc != dead_mech, "The dead pilot stayed inside the exosuit.")
	TEST_ASSERT(isturf(dead_pilot.loc), "The dead pilot did not end up on a turf.")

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
	TEST_ASSERT(mmi_mech.pai_take_seat(mmi_pai), "The co-pilot could not take a client-less MMI's seat.")
	TEST_ASSERT_EQUAL(mmi_mech.occupant, mmi_pai, "The pAI did not become the pilot of the MMI's exosuit.")
	TEST_ASSERT(isturf(mmi.loc), "The MMI did not end up on a turf.")
	TEST_ASSERT_EQUAL(mmi.mecha, null, "The ejected MMI still points at the exosuit.")
	TEST_ASSERT_EQUAL(brainmob.loc, mmi, "The brain did not stay inside its MMI.")

	// A DNA lock refuses the seat even for a co-pilot that was slotted before it.
	var/mob/living/carbon/human/dna_pilot = allocate(/mob/living/carbon/human, get_test_turf(2, 3))
	var/mob/living/silicon/pai/dna_pai = make_pai(get_test_turf(1, 3))
	var/obj/mecha/working/ripley/mk2/dna_mech = make_mech(/obj/mecha/working/ripley/mk2, get_test_turf(6, 4))
	dna_mech.occupant = dna_pilot
	TEST_ASSERT(insert_pai(dna_mech, user, dna_pai), "The card was not inserted into the DNA-locked exosuit.")
	dna_mech.dna = dna_pilot.dna.unique_enzymes
	dna_pai.dna = dna_pilot.dna
	TEST_ASSERT_EQUAL(dna_mech.pai_can_take_seat(dna_pai), FALSE, "A DNA-locked exosuit offered the seat to a pAI.")
	TEST_ASSERT_EQUAL(dna_mech.pai_take_seat(dna_pai), FALSE, "A DNA-locked exosuit let a pAI take the seat.")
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

	usr = human_pilot
	M.remove_pai()
	usr = null
	TEST_ASSERT_EQUAL(M.integratedpai, card, "A pAI card was pulled out without exposing the maintenance bolts.")
	TEST_ASSERT_EQUAL(card.loc, M, "The card left the exosuit without exposing the maintenance bolts.")

	M.state = STATE_BOLTSEXPOSED
	usr = human_pilot
	M.remove_pai()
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
