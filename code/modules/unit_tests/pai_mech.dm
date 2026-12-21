/mob/living/silicon/pai/pai_mech_test

/mob/living/silicon/pai/pai_mech_test/pai_has_client()
	return TRUE

/obj/mecha/working/ripley/mk2/pai_mech_active_pilot

/obj/mecha/working/ripley/mk2/pai_mech_active_pilot/pai_pilot_has_client(mob/living/M)
	return !!M

/obj/item/mecha_parts/mecha_equipment/tool/pai_mech_action_recorder
	var/action_count = 0

/obj/item/mecha_parts/mecha_equipment/tool/pai_mech_action_recorder/action(atom/target)
	action_count++
	return TRUE

/datum/unit_test/pai_mech
	abstract_type = /datum/unit_test/pai_mech
	var/turf/centre
	var/mob/living/carbon/human/user
	var/mob/living/carbon/human/human_pilot
	var/mob/living/silicon/pai/pai
	var/obj/mecha/M
	var/obj/item/device/paicard/card
	var/obj/item/mecha_parts/mecha_equipment/tool/drill/drill
	var/list/pai_verbs
	var/list/mech_verbs

/datum/unit_test/pai_mech/New()
	..()
	centre = get_test_centre()

/datum/unit_test/pai_mech/proc/make_pai(turf/where, soft = TRUE)
	var/obj/item/device/paicard/pai_card = allocate(/obj/item/device/paicard, where)
	var/mob/living/silicon/pai/new_pai = allocate(/mob/living/silicon/pai/pai_mech_test, pai_card)
	pai_card.setPersonality(new_pai)
	if(soft)
		new_pai.software += SOFT_MECH
	return new_pai

/datum/unit_test/pai_mech/proc/make_mech(mech_type = /obj/mecha/working/ripley/mk2)
	return allocate(mech_type, centre)

// Teardown would eject the occupant, and a test body may already be deleted.
/datum/unit_test/pai_mech/proc/clear_occupant(obj/mecha/mech)
	mech.occupant = null

/datum/unit_test/pai_mech/proc/insert_pai(obj/mecha/mech, mob/inserter, mob/living/silicon/pai/inserted)
	var/obj/item/device/paicard/inserted_card = inserted.card
	// Not equipped; the tests don't need the card in a hand.
	inserted_card.forceMove(inserter)
	if(!mech.can_insert_pai(inserted_card, inserter))
		TEST_FAIL("can_insert_pai refused a card the test expected it to accept.")
		return FALSE
	mech.install_pai(inserted_card)
	mech.state_controls_pai(inserted_card)
	return mech.integratedpai == inserted_card

// A pAI in a fresh exosuit with a drill: its pilot, or its co-pilot when a human holds the seat.
/datum/unit_test/pai_mech/proc/setup_link(copilot = FALSE, mech_type = /obj/mecha/working/ripley/mk2, insert = TRUE)
	user = allocate(/mob/living/carbon/human, get_test_turf(1, 0))
	pai = make_pai(get_test_turf(0, 0))
	card = pai.card
	M = make_mech(mech_type)
	drill = allocate(/obj/item/mecha_parts/mecha_equipment/tool/drill, M)
	if(copilot)
		human_pilot = allocate(/mob/living/carbon/human, get_test_turf(2, 0))
		M.occupant = human_pilot
	pai_verbs = pai.verbs.Copy()
	mech_verbs = M.verbs.Copy()
	if(insert)
		TEST_ASSERT(insert_pai(M, user, pai), "The card was not inserted.")

/datum/unit_test/pai_mech/proc/pai_topic(list/params)
	usr = pai
	pai.Topic("", params)
	usr = null

/datum/unit_test/pai_mech/proc/same_verbs(list/before, list/after)
	if(length(before) != length(after))
		return FALSE
	for(var/verb_path in before)
		if(!(verb_path in after))
			return FALSE
	return TRUE

/datum/unit_test/pai_mech/proc/assert_clean(card_deleted = FALSE)
	TEST_ASSERT_NULL(M.integratedpai, "The exosuit kept its card reference after teardown.")
	TEST_ASSERT(M.occupant != pai, "The pAI is still the pilot after teardown.")
	TEST_ASSERT(same_verbs(pai.verbs, pai_verbs), "The pAI's verb list changed across the link.")
	TEST_ASSERT(same_verbs(M.verbs, mech_verbs), "The exosuit's verb list changed across the link.")
	if(card_deleted)
		TEST_ASSERT(QDELETED(card), "The card was not deleted with the exosuit link.")
	else
		TEST_ASSERT(card.loc != M, "The card is still inside the exosuit after teardown.")

/datum/unit_test/pai_mech/proc/set_refusal(case, on)
	switch(case)
		if("no software")
			if(on)
				pai.software -= SOFT_MECH
			else
				pai.software += SOFT_MECH
		if("dna lock")
			M.dna = on ? user.dna.unique_enzymes : null
		if("open panel")
			M.state = on ? STATE_BOLTSEXPOSED : STATE_BOLTSHIDDEN
		if("dead pai")
			pai.stat = on ? DEAD : CONSCIOUS
		if("access lock")
			M.operation_req_access = on ? list(access_syndicate) : list()

/datum/unit_test/pai_mech/insert_refusals/start()
	setup_link(insert = FALSE)
	card.forceMove(user)
	TEST_ASSERT(M.can_insert_pai(card, user), "A valid card was refused.")
	for(var/case in list("no software", "dna lock", "open panel", "dead pai", "access lock"))
		set_refusal(case, TRUE)
		TEST_ASSERT(!M.can_insert_pai(card, user), "A card was accepted despite: [case].")
		set_refusal(case, FALSE)

/datum/unit_test/pai_mech/install_roles/start()
	setup_link()
	TEST_ASSERT_EQUAL(M.occupant, pai, "An empty exosuit did not make the pAI its pilot.")
	TEST_ASSERT_EQUAL(M.pai_role(pai), MECH_PAI_PILOT, "The slotted pAI's role is not pilot.")

	setup_link(copilot = TRUE)
	TEST_ASSERT_EQUAL(M.occupant, human_pilot, "Inserting a pAI displaced the human pilot.")
	TEST_ASSERT_EQUAL(M.pai_role(pai), MECH_PAI_COPILOT, "The slotted pAI is not a co-pilot.")
	M.go_out()
	TEST_ASSERT_EQUAL(M.integratedpai, card, "The co-pilot's card left with the human pilot.")
	TEST_ASSERT_EQUAL(card.loc, M, "The co-pilot's card left the exosuit with the human pilot.")

/datum/unit_test/pai_mech/entry_attackby/start()
	setup_link(insert = FALSE)
	user.forceMove(get_test_turf(4, 3))
	card.forceMove(user)
	user.put_in_hands(card)
	M.attackby(card, user)
	TEST_ASSERT_EQUAL(M.integratedpai, card, "attackby() did not insert the card.")
	TEST_ASSERT_EQUAL(M.occupant, pai, "The attackby() insertion did not seat the pAI in the empty exosuit.")
	M.eject_integratedpai_if_present()

/datum/unit_test/pai_mech/pilot_has_no_access/start()
	setup_link()
	TEST_ASSERT_EQUAL(length(pai.GetAccess()), 0, "A slotted pAI kept the silicon all access.")
	TEST_ASSERT_EQUAL(pai.hasFullAccess(), FALSE, "A slotted pAI still reports full access.")
	TEST_ASSERT_EQUAL(length(M.GetAccess()), 0, "The exosuit passed the pAI's access along to a door check.")
	var/obj/machinery/door/airlock/door = allocate(/obj/machinery/door/airlock, get_test_turf(0, 8))
	door.req_access = list(access_engine_minor)
	door.Bumped(M)
	TEST_ASSERT_EQUAL(door.density, TRUE, "The airlock opened for a pAI-piloted exosuit.")

/datum/unit_test/pai_mech/pilot_drives_and_uses_equipment/start()
	setup_link()
	var/obj/item/mecha_parts/mecha_equipment/tool/pai_mech_action_recorder/rec = allocate(/obj/item/mecha_parts/mecha_equipment/tool/pai_mech_action_recorder, M)
	M.equipment += rec
	M.selected = rec
	M.on_integrated_pai_click(pai, allocate(/obj/item/weapon/card/id, user))
	TEST_ASSERT_EQUAL(rec.action_count, 0, "The pAI pilot fired equipment at an inventory item.")
	M.on_integrated_pai_click(pai, get_step(M, SOUTH))
	TEST_ASSERT_EQUAL(rec.action_count, 1, "The pAI pilot could not use the selected equipment.")

	var/move_dir = (M.dir == NORTH) ? SOUTH : NORTH
	M.move_cooldown = 0
	pai.relaymove(move_dir)
	TEST_ASSERT_EQUAL(M.dir, move_dir, "The pAI's relaymove() did not turn the exosuit.")
	var/turf/before = get_turf(M)
	M.move_cooldown = 0
	pai.relaymove(move_dir)
	TEST_ASSERT_EQUAL(get_turf(M), get_step(before, move_dir), "The pAI's relaymove() did not step the exosuit.")
	TEST_ASSERT_EQUAL(pai.loc, card, "Driving the exosuit took the pAI out of its card.")

/datum/unit_test/pai_mech/copilot_cannot_drive_or_use_equipment/start()
	setup_link(copilot = TRUE)
	var/turf/start = get_turf(M)
	var/dir_before = M.dir
	TEST_ASSERT_EQUAL(M.pAImove(pai, EAST), FALSE, "A co-pilot moved the exosuit.")
	pai.relaymove((M.dir == EAST) ? WEST : EAST)
	TEST_ASSERT_EQUAL(get_turf(M), start, "The co-pilot's relaymove() moved the exosuit.")
	TEST_ASSERT_EQUAL(M.dir, dir_before, "The co-pilot's relaymove() turned the exosuit.")
	TEST_ASSERT_EQUAL(pai.loc, card, "The co-pilot was moved out of its card.")

	var/obj/item/mecha_parts/mecha_equipment/tool/pai_mech_action_recorder/rec = allocate(/obj/item/mecha_parts/mecha_equipment/tool/pai_mech_action_recorder, M)
	M.selected = rec
	var/mob/living/simple_animal/hostile/carp/target = allocate(/mob/living/simple_animal/hostile/carp, get_step(M, SOUTH))
	M.click_action(target, pai)
	TEST_ASSERT_EQUAL(rec.action_count, 0, "The co-pilot used the selected equipment.")
	M.click_action(target, human_pilot)
	TEST_ASSERT_EQUAL(rec.action_count, 1, "The human pilot could not use the selected equipment, so the co-pilot check proves nothing.")
	clear_occupant(M)

/datum/unit_test/pai_mech/take_control_rules/start()
	var/list/takeable = list("disconnected pilot" = TRUE, "dead pilot" = TRUE, "live pilot" = FALSE, "dna lock" = FALSE, "open panel" = FALSE, "locked controls" = FALSE)
	for(var/case in takeable)
		var/mech_type = (case == "live pilot" || case == "dead pilot") ? /obj/mecha/working/ripley/mk2/pai_mech_active_pilot : /obj/mecha/working/ripley/mk2
		setup_link(TRUE, mech_type)
		switch(case)
			if("dead pilot")
				human_pilot.stat = DEAD
			if("dna lock")
				M.dna = human_pilot.dna.unique_enzymes
			if("open panel")
				M.state = STATE_BOLTSEXPOSED
			if("locked controls")
				M.lock_controls = TRUE
		var/expected = takeable[case]
		TEST_ASSERT_EQUAL(M.pai_take_control(pai), expected, "Taking control against a [case] gave the wrong result.")
		TEST_ASSERT_EQUAL(M.occupant == pai, expected, "The seat holder is wrong after taking control against a [case].")
		if(expected)
			TEST_ASSERT(human_pilot.loc != M, "The old pilot stayed inside the exosuit after a [case] takeover.")
		else
			clear_occupant(M)

/datum/unit_test/pai_mech/relinquish_and_copilot_controls/start()
	setup_link()
	M.lock_controls = TRUE
	TEST_ASSERT_EQUAL(M.pai_relinquish(pai), FALSE, "The pAI relinquished the seat while the controls were locked.")
	pai_topic(list("software" = SOFT_MECH, "mech_disconnect" = "1"))
	TEST_ASSERT_EQUAL(M.integratedpai, card, "The pAI disconnected while the controls were locked.")
	M.lock_controls = FALSE

	pai_topic(list("software" = SOFT_MECH, "mech_relinquish" = "1"))
	TEST_ASSERT_NULL(M.occupant, "Relinquishing left an occupant.")
	TEST_ASSERT_EQUAL(M.pai_role(pai), MECH_PAI_COPILOT, "The relinquished pAI is not a co-pilot.")
	TEST_ASSERT_EQUAL(card.loc, M, "Relinquishing ejected the card.")
	TEST_ASSERT(!(drill.linked_spell in pai.spell_list), "Relinquishing left the mech spell on the pAI.")

	var/lights_before = M.lights
	pai_topic(list("software" = SOFT_MECH, "mech_lights" = "1"))
	TEST_ASSERT_EQUAL(M.lights, !lights_before, "The co-pilot could not toggle the lights.")
	var/obj/machinery/atmospherics/unary/portables_connector/port = allocate(/obj/machinery/atmospherics/unary/portables_connector, M.loc)
	pai_topic(list("software" = SOFT_MECH, "mech_port" = "1"))
	TEST_ASSERT_EQUAL(M.connected_port, port, "The co-pilot could not connect the exosuit to a port.")
	pai_topic(list("software" = SOFT_MECH, "mech_port" = "1"))
	TEST_ASSERT_NULL(M.connected_port, "The co-pilot could not disconnect the exosuit from the port.")

	pai_topic(list("software" = SOFT_MECH, "mech_take_control" = "1"))
	TEST_ASSERT_EQUAL(M.occupant, pai, "The take-control action did not seat the pAI.")
	TEST_ASSERT(drill.linked_spell in pai.spell_list, "The pAI pilot did not get the drill's mech spell.")

/datum/unit_test/pai_mech/tankless_mech_has_no_port/start()
	setup_link(mech_type = /obj/mecha/working/ripley)
	var/obj/machinery/atmospherics/unary/portables_connector/port = allocate(/obj/machinery/atmospherics/unary/portables_connector, centre)
	TEST_ASSERT(!findtext(pai.mechControl(), "mech_port"), "Exosuit Control offered a port connection on a tankless mech.")
	TEST_ASSERT_EQUAL(M.connect(port), FALSE, "Connecting a tankless mech to a port succeeded.")
	TEST_ASSERT_NULL(M.connected_port, "A failed port connect left connected_port set.")

/datum/unit_test/pai_mech/outsiders_cannot_unload_cargo/start()
	setup_link(copilot = TRUE)
	var/obj/mecha/working/W = M
	var/obj/item/weapon/card/id/cargo_item = allocate(/obj/item/weapon/card/id, W)
	W.cargo += cargo_item
	usr = user
	W.Topic("", list("drop_from_cargo" = "\ref[cargo_item]"))
	usr = null
	TEST_ASSERT(cargo_item in W.cargo, "An outsider unloaded the cargo through a forged link.")
	usr = human_pilot
	W.Topic("", list("drop_from_cargo" = "\ref[cargo_item]"))
	usr = null
	TEST_ASSERT(!(cargo_item in W.cargo), "The pilot could not unload the cargo.")
	clear_occupant(M)

/datum/unit_test/pai_mech/pai_pilot_cannot_be_dragged_out/start()
	setup_link()
	pai.stat = UNCONSCIOUS
	var/turf/exit = get_step(M, WEST)
	usr = user
	M.MouseDropFrom(exit, M.loc, exit, null, null, "")
	usr = null
	TEST_ASSERT_EQUAL(M.occupant, pai, "A pAI pilot was dragged out of the exosuit.")

/datum/unit_test/pai_mech/uninstall_refused_while_slotted/start()
	setup_link()
	pai.ram = 50
	pai_topic(list("software" = SOFT_UN, "sub" = "1", "uninstall" = SOFT_MECH))
	TEST_ASSERT(SOFT_MECH in pai.software, "The slotted pAI uninstalled its exosuit control software.")
	TEST_ASSERT_EQUAL(pai.ram, 50, "The refused uninstall refunded RAM.")

/datum/unit_test/pai_mech/teardown_paths/start()
	var/verb_path = /atom/movable/proc/remove_pai
	for(var/case in list("disconnect", "eject_pai", "remove_pai", "go_out", "qdel_mech", "qdel_mech_locked", "qdel_pai", "qdel_card", "external_exit"))
		var/copilot = (case == "eject_pai" || case == "remove_pai")
		setup_link(copilot)
		switch(case)
			if("disconnect")
				pai_topic(list("software" = SOFT_MECH, "mech_disconnect" = "1"))
			if("eject_pai")
				usr = human_pilot
				M.Topic("", list("eject_pai" = "1"))
				usr = null
			if("remove_pai")
				human_pilot.forceMove(get_step(M, WEST))
				usr = human_pilot
				call(M, verb_path)()
				TEST_ASSERT_EQUAL(M.integratedpai, card, "The card was pulled out without exposing the maintenance bolts.")
				M.state = STATE_BOLTSEXPOSED
				call(M, verb_path)()
				usr = null
				TEST_ASSERT_EQUAL(card.loc, human_pilot, "The removed card did not end up in the operator's hand.")
			if("go_out")
				M.go_out()
			if("qdel_mech")
				qdel(M)
			if("qdel_mech_locked")
				M.lock_controls = TRUE
				qdel(M)
			if("qdel_pai")
				qdel(pai)
			if("qdel_card")
				qdel(card)
			if("external_exit")
				card.forceMove(get_test_turf(2, 0))
		assert_clean(case == "qdel_card")
		if(case == "qdel_pai" || case == "qdel_card")
			TEST_ASSERT(QDELETED(pai), "The pAI survived the loss of its [case == "qdel_pai" ? "self" : "card"].")
		else
			TEST_ASSERT(!QDELETED(pai) && card.pai == pai, "The [case] teardown lost the pAI inside the card.")
		if(copilot)
			TEST_ASSERT_EQUAL(M.occupant, human_pilot, "The [case] teardown ejected the human pilot too.")
			clear_occupant(M)
		else if(!QDELETED(M))
			TEST_ASSERT(!M.silicon_pilot, "The [case] teardown left silicon_pilot set.")
			TEST_ASSERT(!(drill.linked_spell in pai.spell_list), "The [case] teardown left mech spells on the pAI.")

/datum/unit_test/pai_mech/nullspace_eject_keeps_the_link/start()
	setup_link()
	M.forceMove(null)
	TEST_ASSERT_EQUAL(M.eject_integratedpai_if_present(), FALSE, "Ejecting in nullspace succeeded without a turf.")
	TEST_ASSERT_EQUAL(M.integratedpai, card, "A failed nullspace eject cleared integratedpai.")
	TEST_ASSERT_EQUAL(M.occupant, pai, "A failed nullspace eject vacated the occupant.")
	M.forceMove(centre)

/datum/unit_test/pai_mech/emp_reaches_the_card/start()
	for(var/copilot in list(FALSE, TRUE))
		setup_link(copilot)
		pai.software += SOFT_RT // Redundant Threading: the EMP silences for a fixed 15 seconds and cannot kill the pAI
		M.emp_act(2)
		TEST_ASSERT(pai.silence_time && pai.silence_time > world.time, "The exosuit EMP did not reach the slotted pAI.")
		TEST_ASSERT_EQUAL(card.loc, M, "The EMP moved the card out of the exosuit.")
		if(copilot)
			clear_occupant(M)
