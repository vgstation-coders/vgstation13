// The mechs are put in the middle of the test area: a deleted mech can explode, and that
// must stay inside the area, which is put back after each test.

/datum/unit_test/mecha_generator_button/start()
	var/obj/mecha/working/ripley/M = allocate(/obj/mecha/working/ripley, get_test_centre())
	var/obj/item/mecha_parts/mecha_equipment/generator/G = allocate(/obj/item/mecha_parts/mecha_equipment/generator, M)

	if(M.selected != G)
		TEST_FAIL("The generator did not become selected when attached.")
	M.selected = null

	G.activate()
	if(M.selected != G)
		TEST_FAIL("Pressing the generator's action button did not select it.")
	if(G.active)
		TEST_FAIL("Pressing the generator's action button toggled it on immediately instead of selecting it.")

	G.alt_action()
	if(!G.active)
		TEST_FAIL("Pressing the selected generator's action button did not turn it on.")
	G.alt_action()
	if(G.active)
		TEST_FAIL("Pressing the selected generator's action button again did not turn it off.")

/datum/unit_test/mecha_equipment_cooldown/start()
	var/obj/mecha/working/ripley/M = allocate(/obj/mecha/working/ripley, get_test_centre())
	var/obj/item/mecha_parts/mecha_equipment/generator/A = allocate(/obj/item/mecha_parts/mecha_equipment/generator, M)
	var/obj/item/mecha_parts/mecha_equipment/generator/B = allocate(/obj/item/mecha_parts/mecha_equipment/generator, M)

	A.start_cooldown()
	if(A.is_ready())
		TEST_FAIL("An equipment module reported ready immediately after starting its cooldown.")
	if(B.is_ready())
		TEST_FAIL("A second module of the same type bypassed the chassis cooldown.")
	if(M.get_equipment_cooldown(A.type) <= 0)
		TEST_FAIL("The chassis did not record a cooldown for the equipment type.")

/datum/unit_test/mecha_generator_critfail_deactivates/start()
	var/obj/mecha/working/ripley/M = allocate(/obj/mecha/working/ripley, get_test_centre())
	var/obj/item/mecha_parts/mecha_equipment/generator/G = allocate(/obj/item/mecha_parts/mecha_equipment/generator, M)
	G.fuel.amount = G.max_fuel / G.fuel.perunit
	G.alt_action()
	if(!G.active)
		TEST_FAIL("The generator did not switch on before the critfail.")
	var/datum/global_iterator/mecha_generator/iterator = G.pr_mech_generator
	//Force the critfail shutdown rather than relying on the reliability roll.
	iterator.critfail_shutdown(G)
	if(G.active)
		TEST_FAIL("The generator still reported active after critfailing, so the cockpit would keep offering Deactivate.")
	if(iterator.active())
		TEST_FAIL("The generator's iterator kept running after critfailing.")

/datum/unit_test/mecha_wormhole_lifetime_includes_cooldown/start()
	var/obj/mecha/working/ripley/M = allocate(/obj/mecha/working/ripley, get_test_centre())
	var/obj/item/mecha_parts/mecha_equipment/wormhole_generator/W = allocate(/obj/item/mecha_parts/mecha_equipment/wormhole_generator, M)
	for(var/i in 1 to MECHA_RANDOM_TEST_SAMPLES)
		var/lifetime = W.get_wormhole_lifetime()
		if(lifetime < W.equip_cooldown + WORMHOLE_LIFETIME_MIN || lifetime > W.equip_cooldown + WORMHOLE_LIFETIME_MAX)
			TEST_FAIL("A wormhole lifetime of [lifetime] is outside the equip cooldown plus the base lifetime range.")

/// Captures the cockpit messages the mecha equipment sends: a mech with no
/// occupant drops them before they reach a mob.
/obj/mecha/medical/odysseus/unit_test_message_sink
	var/list/shown_messages = list()

/obj/mecha/medical/odysseus/unit_test_message_sink/occupant_message(message, prevent_spam = FALSE)
	shown_messages += message

/datum/unit_test/mecha_syringe_analysis_is_paced/start()
	var/turf/T = get_test_centre()
	var/obj/mecha/medical/odysseus/unit_test_message_sink/M = allocate(/obj/mecha/medical/odysseus/unit_test_message_sink, T)
	var/obj/item/mecha_parts/mecha_equipment/tool/syringe_gun/S = allocate(/obj/item/mecha_parts/mecha_equipment/tool/syringe_gun, M)
	var/obj/item/weapon/reagent_containers/glass/beaker/B = allocate(/obj/item/weapon/reagent_containers/glass/beaker, T)
	// Not dupeable: reported at once and costs no cooldown. Then an already-known
	// reagent and two new ones: one cooldown each.
	B.reagents.add_reagent(COMNANOBOTS, 1)
	B.reagents.add_reagent(INAPROVALINE, 1)
	B.reagents.add_reagent(BICARIDINE, 1)
	B.reagents.add_reagent(KELOTANE, 1)
	S.analyze_reagents(B)
	if(length(M.shown_messages) != 2)
		TEST_FAIL("Expected the analysis header and the non-analysable failure at once, got [length(M.shown_messages)] messages.")
	else
		if(!findtext(M.shown_messages[1], "Analyzing reagents..."))
			TEST_FAIL("The first message was [M.shown_messages[1]].")
		if(!findtext(M.shown_messages[2], "Analysis of Combat Nanobots failed"))
			TEST_FAIL("The non-analysable reagent was not reported at once: [M.shown_messages[2]].")
	if(S.is_ready())
		TEST_FAIL("The syringe gun reported ready before the first analysable reagent's cooldown.")
	//Three analysable reagents (the known one plus the two new ones) cost three
	//cooldowns; the non-analysable one cost none.
	for(var/i in 1 to 3)
		// world.time is rarely a whole number, so what is left of a cooldown that has just started can be a rounding error short of it
		var/cooldown_left = M.get_equipment_cooldown(S.type)
		if(cooldown_left < S.equip_cooldown - 0.01)
			TEST_FAIL("The analysis held the gun for [cooldown_left] instead of its full equip cooldown of [S.equip_cooldown] at step [i].")
		S.analyze_reagent_step()
		if(S.is_ready())
			TEST_FAIL("The syringe gun reported ready during analysis step [i].")
	var/list/expected = list(
		"Analyzing reagents...",
		"Analysis of Combat Nanobots failed",
		"Analysis of Inaprovaline failed",
		"Reagent analyzed, identified as Bicaridine",
		"Reagent analyzed, identified as Kelotane",
		"Analysis complete.",
	)
	if(length(M.shown_messages) != length(expected))
		TEST_FAIL("Expected [length(expected)] messages, got [length(M.shown_messages)]: [jointext(M.shown_messages, " | ")]")
	else
		for(var/i in 1 to length(expected))
			if(!findtext(M.shown_messages[i], expected[i]))
				TEST_FAIL("Message [i] was [M.shown_messages[i]], expected [expected[i]].")
	if(S.analysis_pending)
		TEST_FAIL("The analysis chain did not finish after three cooldowns.")
	//Simulate the last equip cooldown elapsing.
	M.equipment_cooldowns["[S.type]"] = world.time - 1
	if(!S.is_ready())
		TEST_FAIL("The syringe gun stayed busy after the analysis chain finished.")

/datum/unit_test/mecha_syringe_analysis_abort_restores_ready/start()
	var/turf/T = get_test_centre()
	var/obj/mecha/medical/odysseus/M = allocate(/obj/mecha/medical/odysseus, T)
	var/obj/item/mecha_parts/mecha_equipment/tool/syringe_gun/S = allocate(/obj/item/mecha_parts/mecha_equipment/tool/syringe_gun, M)
	var/obj/item/weapon/reagent_containers/glass/beaker/B = allocate(/obj/item/weapon/reagent_containers/glass/beaker, T)
	B.reagents.add_reagent(BICARIDINE, 1)
	B.reagents.add_reagent(KELOTANE, 1)
	S.analyze_reagents(B)
	S.analyze_reagent_step() //learns Bicaridine and starts the next cooldown
	if(!S.analysis_success)
		TEST_FAIL("The first analysable reagent was not learned.")
	qdel(B)
	//The scheduled step has come due; the beaker is gone.
	M.equipment_cooldowns["[S.type]"] = world.time - 1
	S.analyze_reagent_step()
	if(!S.equip_ready)
		TEST_FAIL("The aborted analysis left the gun not ready.")
	if(S.cooldown_active)
		TEST_FAIL("The aborted analysis left the gun's cooldown flag set.")
	if(S.analysis_success)
		TEST_FAIL("The aborted analysis left the success flag set.")
	if(S.analysis_pending)
		TEST_FAIL("The aborted analysis left the chain pending.")
	if(!S.is_ready())
		TEST_FAIL("The gun is not ready after the aborted analysis.")

/datum/unit_test/mecha_collector_starts_inactive/start()
	var/obj/item/mecha_parts/mecha_equipment/tool/collector/C = EASY_ALLOCATE()
	if(C.active)
		TEST_FAIL("The radiation collector module started with its switch on.")

/datum/unit_test/mecha_chassis_abilities_cast/start()
	var/turf/T = get_test_centre()
	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human, T)
	for(var/mech_type in list(
		/obj/mecha/combat/gygax,
		/obj/mecha/combat/durand,
		/obj/mecha/combat/phazon,
		/obj/mecha/combat/marauder,
	))
		var/obj/mecha/M = allocate(mech_type, T)
		M.occupant = H
		if(!M.intrinsic_spells || !M.intrinsic_spells.len)
			TEST_FAIL("[M.type] has no chassis abilities to check.")
		for(var/spell/mech/S in M.intrinsic_spells)
			if(!S.cast_check(0, H))
				TEST_FAIL("[S.type] on [M.type] refused to cast for its pilot.")

		if(istype(M, /obj/mecha/combat/gygax))
			var/obj/mecha/combat/gygax/G = M
			var/spell/mech/gygax/overload/O = locate(/spell/mech/gygax/overload) in M.intrinsic_spells
			var/initial_step = G.step_in
			O.cast(list(H), H)
			if(!G.overload || G.step_in >= initial_step)
				TEST_FAIL("Gygax overload did not turn on and shorten the step time.")
			O.cast(list(H), H)
			if(G.overload || G.step_in != initial_step)
				TEST_FAIL("Gygax overload did not turn back off and restore the step time.")

		M.occupant = null
		qdel(M) // Each exosuit goes before the next one is checked with the same pilot

	//An ability that does belong to a module must still require that module to be fitted.
	var/obj/mecha/working/ripley/M = allocate(/obj/mecha/working/ripley, T)
	var/obj/item/mecha_parts/mecha_equipment/generator/G = allocate(/obj/item/mecha_parts/mecha_equipment/generator, M)
	M.occupant = H
	if(!G.linked_spell.cast_check(0, H))
		TEST_FAIL("A fitted module's ability stopped casting for its pilot.")
	G.detach(T)
	M.occupant = null

/datum/unit_test/mecha_detached_jetpack_switches_off/start()
	var/turf/T = get_test_centre()
	var/obj/mecha/working/ripley/M = allocate(/obj/mecha/working/ripley, T)
	var/obj/item/mecha_parts/mecha_equipment/jetpack/J = allocate(/obj/item/mecha_parts/mecha_equipment/jetpack, M)
	J.turn_on()
	if(!J.active)
		TEST_FAIL("The jetpack did not switch on before it was detached.")
	J.detach(T)
	if(J.active)
		TEST_FAIL("A detached jetpack stayed switched on.")

/datum/unit_test/mecha_detached_cable_layer_switches_off/start()
	var/turf/T = get_test_centre()
	var/obj/mecha/working/ripley/M = allocate(/obj/mecha/working/ripley, T)
	var/obj/mecha/working/ripley/M2 = allocate(/obj/mecha/working/ripley, T)
	var/obj/item/mecha_parts/mecha_equipment/tool/cable_layer/C = allocate(/obj/item/mecha_parts/mecha_equipment/tool/cable_layer, M)
	C.cable.amount = 5
	C.set_active(TRUE)
	C.detach()
	if(C.active)
		TEST_FAIL("A detached cable layer stayed switched on.")
	C.attach(M2)
	if(C.active)
		TEST_FAIL("A reattached cable layer came back switched on.")
	C.alt_action()
	if(!C.active)
		TEST_FAIL("A reattached cable layer could no longer be switched on.")

/datum/unit_test/mecha_salvaged_relay_switches_off/start()
	var/turf/T = get_test_centre()
	var/obj/mecha/working/ripley/M = allocate(/obj/mecha/working/ripley, T)
	var/obj/item/mecha_parts/mecha_equipment/tesla_energy_relay/R = allocate(/obj/item/mecha_parts/mecha_equipment/tesla_energy_relay, M)
	R.set_active(TRUE)
	var/obj/effect/decal/mecha_wreckage/WR = allocate(/obj/effect/decal/mecha_wreckage, T)
	WR.add_salvagable_equipment(R, 100)
	if(R.active)
		TEST_FAIL("A relay salvaged from a wreck stayed switched on.")
	//A relay that is off must not hand out its free charge to a mech with an empty cell.
	var/area/A = get_area(M)
	var/power_equip = A.power_equip
	A.power_equip = 1
	M.cell.charge = 0
	if(M.get_charge())
		TEST_FAIL("A mech with an empty cell and an off relay reported [M.get_charge()] charge.")
	A.power_equip = power_equip
	R.detach()

/datum/unit_test/mecha_relay_without_cell/start()
	var/obj/mecha/working/ripley/M = allocate(/obj/mecha/working/ripley, get_test_centre())
	var/obj/item/mecha_parts/mecha_equipment/tesla_energy_relay/R = allocate(/obj/item/mecha_parts/mecha_equipment/tesla_energy_relay, M)
	var/area/A = get_area(M)
	var/power_equip = A.power_equip
	A.power_equip = 1
	R.set_active(TRUE)
	QDEL_NULL(M.cell)
	if(!isnull(M.get_charge()))
		TEST_FAIL("A mech with an active relay and no cell reported [M.get_charge()] charge instead of none.")
	if(M.use_power(1))
		TEST_FAIL("A mech with no cell reported using power.")
	if(M.give_power(1))
		TEST_FAIL("A mech with no cell reported gaining power.")
	A.power_equip = power_equip

/datum/unit_test/mecha_relay_with_cell_overrides_charge/start()
	var/obj/mecha/working/ripley/M = allocate(/obj/mecha/working/ripley, get_test_centre())
	var/obj/item/mecha_parts/mecha_equipment/tesla_energy_relay/R = allocate(/obj/item/mecha_parts/mecha_equipment/tesla_energy_relay, M)
	var/area/A = get_area(M)
	var/power_equip = A.power_equip
	A.power_equip = 1
	R.set_active(TRUE)
	M.cell.charge = 0
	var/relay_charge = R.get_mecha_charge()
	if(isnull(relay_charge))
		TEST_FAIL("An active relay in a powered area reported no charge.")
	if(M.get_charge() != relay_charge)
		TEST_FAIL("A mech with an active relay used the cell's [M.cell.charge] instead of the relay's [relay_charge].")
	A.power_equip = power_equip
