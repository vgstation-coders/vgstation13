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

// reliability is the chance to work correctly: 100 never critfails, 0 always critfails.
/obj/item/mecha_parts/mecha_equipment/generator/unit_test_critfail_spy
	var/critfails = 0

/obj/item/mecha_parts/mecha_equipment/generator/unit_test_critfail_spy/critfail()
	critfails++

/datum/unit_test/mecha_generator_reliability_roll_direction/start()
	var/obj/mecha/working/ripley/M = allocate(/obj/mecha/working/ripley, get_test_centre())
	var/obj/item/mecha_parts/mecha_equipment/generator/unit_test_critfail_spy/reliable = allocate(/obj/item/mecha_parts/mecha_equipment/generator/unit_test_critfail_spy, M)
	var/datum/global_iterator/mecha_generator/reliable_iterator = reliable.pr_mech_generator
	reliable.fuel.amount = reliable.max_fuel / reliable.fuel.perunit
	reliable.reliability = 100
	reliable.set_active(TRUE)
	M.cell.charge = 0

	var/result = reliable_iterator.process(reliable)
	if(result != 1)
		TEST_FAIL("A generator at 100 reliability did not keep running (process() returned [result]).")
	if(reliable.critfails)
		TEST_FAIL("A generator at 100 reliability critfailed [reliable.critfails] times.")
	if(!reliable.active)
		TEST_FAIL("A generator at 100 reliability switched itself off.")
	if(M.cell.charge <= 0)
		TEST_FAIL("A generator at 100 reliability did not generate any power.")

	var/obj/item/mecha_parts/mecha_equipment/generator/unit_test_critfail_spy/unreliable = allocate(/obj/item/mecha_parts/mecha_equipment/generator/unit_test_critfail_spy, M)
	var/datum/global_iterator/mecha_generator/unreliable_iterator = unreliable.pr_mech_generator
	unreliable.fuel.amount = unreliable.max_fuel / unreliable.fuel.perunit
	unreliable.reliability = 0
	unreliable.set_active(TRUE)
	M.cell.charge = 0

	result = unreliable_iterator.process(unreliable)
	if(result != 0)
		TEST_FAIL("A generator at 0 reliability kept running after its critfail (process() returned [result]).")
	if(unreliable.critfails != 1)
		TEST_FAIL("A generator at 0 reliability critfailed [unreliable.critfails] times instead of once.")
	if(unreliable.active)
		TEST_FAIL("A generator at 0 reliability stayed active after critfailing.")
	if(M.cell.charge != 0)
		TEST_FAIL("A generator at 0 reliability generated power after critfailing.")

// The syringe gun synth holds its reagents under NOREACT until its reliability roll fails.
/datum/unit_test/mech_synth_reliability_roll_direction/start()
	var/obj/mecha/medical/odysseus/M = allocate(/obj/mecha/medical/odysseus, get_test_centre())
	var/obj/item/mecha_parts/mecha_equipment/tool/syringe_gun/reliable = allocate(/obj/item/mecha_parts/mecha_equipment/tool/syringe_gun, M)
	var/datum/global_iterator/mech_synth/reliable_synth = reliable.synth
	reliable.processed_reagents += BICARIDINE
	if(!(reliable.flags & NOREACT))
		TEST_FAIL("The syringe gun did not start holding its reagents under NOREACT.")
	M.cell.charge = M.cell.maxcharge

	reliable.reliability = 100
	var/result = reliable_synth.process(reliable)
	if(result != 1)
		TEST_FAIL("A syringe gun synth at 100 reliability did not process (process() returned [result]).")
	if(!(reliable.flags & NOREACT))
		TEST_FAIL("A syringe gun synth at 100 reliability critfailed and released its reagent stasis.")
	if(!reliable.reagents.total_volume)
		TEST_FAIL("A syringe gun synth at 100 reliability synthesized no reagent.")

	reliable.reliability = 1000
	result = reliable_synth.process(reliable)
	if(result != 1)
		TEST_FAIL("A syringe gun synth at 1000 reliability did not process (process() returned [result]).")
	if(!(reliable.flags & NOREACT))
		TEST_FAIL("A syringe gun synth at 1000 reliability critfailed and released its reagent stasis.")

	var/obj/item/mecha_parts/mecha_equipment/tool/syringe_gun/unreliable = allocate(/obj/item/mecha_parts/mecha_equipment/tool/syringe_gun, M)
	var/datum/global_iterator/mech_synth/unreliable_synth = unreliable.synth
	unreliable.processed_reagents += BICARIDINE
	if(!(unreliable.flags & NOREACT))
		TEST_FAIL("The second syringe gun did not start holding its reagents under NOREACT.")
	unreliable.reliability = 0
	M.cell.charge = M.cell.maxcharge

	result = unreliable_synth.process(unreliable)
	if(result != 1)
		TEST_FAIL("A syringe gun synth at 0 reliability stopped processing (process() returned [result]).")
	if(unreliable.flags & NOREACT)
		TEST_FAIL("A syringe gun synth at 0 reliability never critfailed, so it kept its reagents under NOREACT.")
	if(!unreliable.reagents.total_volume)
		TEST_FAIL("A syringe gun synth at 0 reliability synthesized no reagent.")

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
		// The time it is ready at is compared, not the time left: world.time is rarely a whole number, so the time left is rarely exact
		if(M.equipment_cooldowns["[S.type]"] != world.time + S.equip_cooldown)
			TEST_FAIL("The analysis did not start a full equip cooldown for step [i].")
		if(S.is_ready())
			TEST_FAIL("The syringe gun reported ready during analysis step [i].")
		//Simulate that cooldown elapsing, which is when the scheduled step runs. Only then does a cooldown
		//that is running again show the next reagent started one of its own.
		M.equipment_cooldowns["[S.type]"] = world.time - 1
		S.analyze_reagent_step()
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
	//The last equip cooldown has elapsed too.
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

//A module's cooldown timers only check that it still has a chassis, so one salvaged from a destroyed exosuit must let go of it.
/datum/unit_test/mecha_salvaged_equipment_drops_chassis/start()
	var/turf/T = get_test_centre()
	var/obj/mecha/working/ripley/mk2/firefighter/M = allocate(/obj/mecha/working/ripley/mk2/firefighter, T)
	var/obj/item/mecha_parts/mecha_equipment/tool/extinguisher/E = allocate(/obj/item/mecha_parts/mecha_equipment/tool/extinguisher, M)
	E.action(allocate(/obj/structure/reagent_dispensers/watertank, get_step(T, NORTH)))
	if(!length(E.active_timers))
		TEST_FAIL("The extinguisher did not schedule its callback, so there was nothing pending to check.")
	//Salvage it as the exosuit's Destroy() does, without the salvage roll, then destroy the exosuit.
	var/obj/effect/decal/mecha_wreckage/WR = allocate(/obj/effect/decal/mecha_wreckage, T)
	WR.add_salvagable_equipment(E, 100)
	qdel(M)
	if(E.loc != WR)
		TEST_FAIL("The salvaged extinguisher is not in the wreckage.")
	if(E.chassis)
		TEST_FAIL("The salvaged extinguisher still points at its destroyed exosuit, so its pending callback would run against it.")
	if(E.linked_spell)
		TEST_FAIL("The salvaged extinguisher kept its action button, which points at the destroyed exosuit.")
	for(var/datum/timedevent/event in E.active_timers)
		if(event.callBack && event.callBack.arguments && (M in event.callBack.arguments))
			TEST_FAIL("The salvaged extinguisher has a timer pending with the destroyed exosuit as an argument.")

// Modules that tidy up after themselves on their exosuit when deleted have none to tidy while they lie detached or in a wreck
/datum/unit_test/mecha_equipment_without_chassis_can_be_deleted/start()
	var/turf/T = get_test_centre()
	for(var/equipment_type in list(
		/obj/item/mecha_parts/mecha_equipment/tool/cable_layer,
		/obj/item/mecha_parts/mecha_equipment/repair_droid,
		/obj/item/mecha_parts/mecha_equipment/passive/rack,
	))
		//Detached by hand. A runtime in the module's Destroy() fails the test.
		var/obj/mecha/working/ripley/M = allocate(/obj/mecha/working/ripley, T)
		var/obj/item/mecha_parts/mecha_equipment/detached = allocate(equipment_type, M)
		if(detached.chassis != M)
			TEST_FAIL("[equipment_type] did not fit on a Ripley, so nothing was checked for it.")
			continue
		detached.detach(T)
		qdel(detached)

		//Salvaged from the exosuit's wreck
		var/obj/item/mecha_parts/mecha_equipment/salvaged = allocate(equipment_type, M)
		var/obj/effect/decal/mecha_wreckage/WR = allocate(/obj/effect/decal/mecha_wreckage, T)
		WR.add_salvagable_equipment(salvaged, 100)
		qdel(M)
		if(salvaged.loc == WR && salvaged.chassis)
			TEST_FAIL("[equipment_type] salvaged into a wreck still points at its destroyed exosuit.")
		qdel(salvaged)
		qdel(WR)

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

/// Captures the cockpit messages the mecha equipment sends.
/obj/mecha/working/ripley/unit_test_message_sink
	var/list/shown_messages = list()

/obj/mecha/working/ripley/unit_test_message_sink/occupant_message(message, prevent_spam = FALSE)
	shown_messages += message

// The tests below start equipment actions whose callbacks are timers owned by the equipment. The equipment is
// allocate()d, so it is deleted when the test ends, even one that stopped early, and its timers go with it
// instead of firing during a later test. Deleting the exosuit alone wouldn't do: its wreckage keeps some of it.

/datum/unit_test/mecha_drill_timer/start()
	var/turf/T = get_test_centre()
	var/obj/mecha/working/ripley/unit_test_message_sink/M = allocate(/obj/mecha/working/ripley/unit_test_message_sink, T)
	var/obj/item/mecha_parts/mecha_equipment/tool/drill/D = allocate(/obj/item/mecha_parts/mecha_equipment/tool/drill, M)
	var/turf/W = get_step(T, NORTH).ChangeTurf(/turf/simulated/wall)
	D.action(W)
	if(findtext(M.shown_messages.Join(" "), "too durable to drill through"))
		TEST_FAIL("The drill reported before its cooldown elapsed.")
	if(D.is_ready())
		TEST_FAIL("The drill is ready while it is drilling.")
	M.equipment_cooldowns["[D.type]"] = world.time - 1
	D.drill_undrillable_finished(W, M.loc)
	if(!findtext(M.shown_messages.Join(" "), "too durable to drill through"))
		TEST_FAIL("The drill did not report the durable wall after its cooldown.")
	if(!D.is_ready())
		TEST_FAIL("The drill is not ready after its cooldown.")
	var/mob/living/carbon/monkey/K = allocate(/mob/living/carbon/monkey, get_step(T, EAST))
	D.action(K)
	qdel(K)
	M.equipment_cooldowns["[D.type]"] = world.time - 1
	var/before = M.shown_messages.len
	D.drill_target_finished(K, M.loc, M.loc)
	if(M.shown_messages.len != before)
		TEST_FAIL("The drill reported for a target that went away.")
	if(!D.is_ready())
		TEST_FAIL("The drill is not ready after its target went away.")

/datum/unit_test/mecha_hydraulic_clamp_timer/start()
	var/turf/T = get_test_centre()
	var/obj/mecha/working/ripley/M = allocate(/obj/mecha/working/ripley, T)
	var/obj/item/mecha_parts/mecha_equipment/tool/hydraulic_clamp/C = allocate(/obj/item/mecha_parts/mecha_equipment/tool/hydraulic_clamp, M)
	var/obj/structure/closet/crate/O = allocate(/obj/structure/closet/crate, get_step(T, NORTH))
	C.action(O)
	if(O in M.cargo)
		TEST_FAIL("The clamp loaded the crate before its cooldown.")
	if(C.is_ready())
		TEST_FAIL("The clamp is ready while it is loading.")
	M.equipment_cooldowns["[C.type]"] = world.time - 1
	C.clamp_load_finished(O, M.loc)
	if(!(O in M.cargo) || O.loc != M)
		TEST_FAIL("The clamp did not load the crate after its cooldown.")
	if(!C.is_ready())
		TEST_FAIL("The clamp is not ready after its cooldown.")
	var/obj/structure/closet/crate/O2 = allocate(/obj/structure/closet/crate, get_step(T, SOUTH))
	C.action(O2)
	qdel(O2)
	M.equipment_cooldowns["[C.type]"] = world.time - 1
	C.clamp_load_finished(O2, M.loc)
	if(O2 in M.cargo)
		TEST_FAIL("The clamp loaded a crate that went away.")
	if(!C.is_ready())
		TEST_FAIL("The clamp is not ready after its target went away.")

/datum/unit_test/mecha_safety_clamp_timer/start()
	var/turf/T = get_test_centre()
	var/obj/mecha/working/ripley/M = allocate(/obj/mecha/working/ripley, T)
	var/obj/item/mecha_parts/mecha_equipment/tool/safety_clamp/S = allocate(/obj/item/mecha_parts/mecha_equipment/tool/safety_clamp, M)
	var/obj/structure/closet/crate/O = allocate(/obj/structure/closet/crate, get_step(T, NORTH))
	S.action(O)
	if(O in M.cargo)
		TEST_FAIL("The safety clamp loaded the crate before its cooldown.")
	if(S.is_ready())
		TEST_FAIL("The safety clamp is ready while it is loading.")
	M.equipment_cooldowns["[S.type]"] = world.time - 1
	S.safety_clamp_load_finished(O, M.loc)
	if(!(O in M.cargo) || O.loc != M)
		TEST_FAIL("The safety clamp did not load the crate after its cooldown.")
	if(!S.is_ready())
		TEST_FAIL("The safety clamp is not ready after its cooldown.")
	var/obj/structure/closet/crate/O2 = allocate(/obj/structure/closet/crate, get_step(T, SOUTH))
	S.action(O2)
	qdel(O2)
	M.equipment_cooldowns["[S.type]"] = world.time - 1
	S.safety_clamp_load_finished(O2, M.loc)
	if(O2 in M.cargo)
		TEST_FAIL("The safety clamp loaded a crate that went away.")
	if(!S.is_ready())
		TEST_FAIL("The safety clamp is not ready after its target went away.")

/datum/unit_test/mecha_jetpack_timer/start()
	var/turf/T = get_test_centre()
	var/obj/mecha/working/ripley/M = allocate(/obj/mecha/working/ripley, T)
	var/obj/item/mecha_parts/mecha_equipment/jetpack/J = allocate(/obj/item/mecha_parts/mecha_equipment/jetpack, M)
	J.active = TRUE
	J.energy_drain = 0
	//The jetpack only works in space: clear the support around the mech. The runner puts the floor back.
	var/turf/S = get_step(T, WEST)
	for(var/turf/N in orange(1, S))
		N.ChangeTurf(/turf/space)
	S.ChangeTurf(/turf/space)
	M.forceMove(S)
	M.dir = WEST
	J.on_mech_domove(EAST)
	if(!J.wait)
		TEST_FAIL("The jetpack did not start its movement debounce.")
	if(J.action_checks())
		TEST_FAIL("The jetpack accepted another move while waiting.")
	J.jetpack_thrust_finished()
	if(J.wait)
		TEST_FAIL("The jetpack stayed on cooldown after the callback.")
	if(!J.action_checks())
		TEST_FAIL("The jetpack is not usable after its debounce.")
	M.dir = WEST
	J.on_mech_domove(EAST)
	J.detach()
	J.jetpack_thrust_finished()
	if(J.wait)
		TEST_FAIL("The detached jetpack stayed on cooldown.")

/datum/unit_test/mecha_extinguisher_timer/start()
	var/turf/T = get_test_centre()
	var/obj/mecha/working/ripley/mk2/firefighter/M = allocate(/obj/mecha/working/ripley/mk2/firefighter, T)
	var/obj/item/mecha_parts/mecha_equipment/tool/extinguisher/E = allocate(/obj/item/mecha_parts/mecha_equipment/tool/extinguisher, M)
	E.reagents.clear_reagents()
	var/obj/structure/reagent_dispensers/watertank/W = allocate(/obj/structure/reagent_dispensers/watertank, get_step(T, NORTH))
	E.action(W)
	if(E.reagents.total_volume)
		TEST_FAIL("The extinguisher refilled before its cooldown.")
	if(E.is_ready())
		TEST_FAIL("The extinguisher is ready while it is refilling.")
	M.equipment_cooldowns["[E.type]"] = world.time - 1
	E.extinguisher_finished(W)
	if(!E.reagents.total_volume)
		TEST_FAIL("The extinguisher did not refill after its cooldown.")
	if(!E.is_ready())
		TEST_FAIL("The extinguisher is not ready after its cooldown.")
	E.reagents.clear_reagents()
	var/obj/structure/reagent_dispensers/watertank/W2 = allocate(/obj/structure/reagent_dispensers/watertank, get_step(T, SOUTH))
	E.action(W2)
	qdel(W2)
	M.equipment_cooldowns["[E.type]"] = world.time - 1
	E.extinguisher_finished(W2)
	if(E.reagents.total_volume)
		TEST_FAIL("The extinguisher refilled from a tank that went away.")
	if(!E.is_ready())
		TEST_FAIL("The extinguisher is not ready after its target went away.")

/datum/unit_test/mecha_scythe_timer/start()
	var/turf/T = get_test_centre()
	var/obj/mecha/working/ripley/M = allocate(/obj/mecha/working/ripley, T)
	var/obj/item/mecha_parts/mecha_equipment/tool/scythe/S = allocate(/obj/item/mecha_parts/mecha_equipment/tool/scythe, M)
	var/obj/machinery/portable_atmospherics/hydroponics/H = allocate(/obj/machinery/portable_atmospherics/hydroponics, get_step(T, NORTH))
	S.action(H)
	if(QDELETED(H))
		TEST_FAIL("The scythe destroyed the tray before its cooldown.")
	if(S.is_ready())
		TEST_FAIL("The scythe is ready while it is swinging.")
	M.equipment_cooldowns["[S.type]"] = world.time - 1
	S.scythe_tray_finished(H)
	if(!QDELETED(H))
		TEST_FAIL("The scythe did not destroy the tray after its cooldown.")
	if(!S.is_ready())
		TEST_FAIL("The scythe is not ready after its cooldown.")
	var/obj/machinery/portable_atmospherics/hydroponics/H2 = allocate(/obj/machinery/portable_atmospherics/hydroponics, get_step(T, SOUTH))
	S.action(H2)
	qdel(H2)
	M.equipment_cooldowns["[S.type]"] = world.time - 1
	S.scythe_tray_finished(H2)
	if(!S.is_ready())
		TEST_FAIL("The scythe is not ready after its target went away.")

/datum/unit_test/mecha_abductor_timer/start()
	var/turf/T = get_test_centre()
	var/obj/mecha/combat/roswell/M = allocate(/obj/mecha/combat/roswell, T)
	var/obj/item/mecha_parts/mecha_equipment/tool/ayy/abductor/A = allocate(/obj/item/mecha_parts/mecha_equipment/tool/ayy/abductor, M)
	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human, T)
	var/started = A.action(H)
	if(started != 1)
		TEST_FAIL("The abductor action did not return 1 on a successful start ([started]).")
	if(A.occupant)
		TEST_FAIL("The abductor abducted the target before its cooldown.")
	if(A.is_ready())
		TEST_FAIL("The abductor is ready while it is abducting.")
	M.equipment_cooldowns["[A.type]"] = world.time - 1
	A.abductor_finished(H, M.loc, H.loc)
	if(A.occupant != H)
		TEST_FAIL("The abductor did not abduct the target after its cooldown.")
	if(!A.is_ready())
		TEST_FAIL("The abductor is not ready after its cooldown.")
	A.go_out()
	var/mob/living/carbon/human/H2 = allocate(/mob/living/carbon/human, T)
	A.action(H2)
	qdel(H2)
	M.equipment_cooldowns["[A.type]"] = world.time - 1
	A.abductor_finished(H2, M.loc, M.loc)
	if(A.occupant)
		TEST_FAIL("The abductor abducted a target that went away.")
	if(!A.is_ready())
		TEST_FAIL("The abductor is not ready after its target went away.")

/datum/unit_test/mecha_jail_timer/start()
	var/turf/T = get_test_centre()
	var/obj/mecha/combat/gygax/M = allocate(/obj/mecha/combat/gygax, T)
	var/obj/item/mecha_parts/mecha_equipment/tool/jail/J = allocate(/obj/item/mecha_parts/mecha_equipment/tool/jail, M)
	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human, T)
	H.handcuffed = 1
	J.action(H)
	if(H.loc == J)
		TEST_FAIL("The jail loaded the prisoner before its cooldown.")
	if(J.is_ready())
		TEST_FAIL("The jail is ready while it is loading.")
	M.equipment_cooldowns["[J.type]"] = world.time - 1
	J.jail_load_finished(H, M.loc, H.loc)
	if(H.loc != J)
		TEST_FAIL("The jail did not load the prisoner after its cooldown.")
	if(!J.is_ready())
		TEST_FAIL("The jail is not ready after its cooldown.")
	var/mob/living/carbon/human/H2 = allocate(/mob/living/carbon/human, T)
	H2.handcuffed = 1
	J.action(H2)
	qdel(H2)
	M.equipment_cooldowns["[J.type]"] = world.time - 1
	J.jail_load_finished(H2, M.loc, M.loc)
	if(!J.is_ready())
		TEST_FAIL("The jail is not ready after its target went away.")

/datum/unit_test/mecha_sleeper_timer/start()
	var/turf/T = get_test_centre()
	var/obj/mecha/medical/odysseus/M = allocate(/obj/mecha/medical/odysseus, T)
	var/obj/item/mecha_parts/mecha_equipment/tool/sleeper/S = allocate(/obj/item/mecha_parts/mecha_equipment/tool/sleeper, M)
	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human, T)
	S.action(H)
	if(S.occupant)
		TEST_FAIL("The sleeper took the patient before its cooldown.")
	if(S.is_ready())
		TEST_FAIL("The sleeper is ready while it is loading.")
	M.equipment_cooldowns["[S.type]"] = world.time - 1
	S.sleeper_load_finished(H, M.loc, H.loc)
	if(S.occupant != H)
		TEST_FAIL("The sleeper did not take the patient after its cooldown.")
	if(S.is_ready())
		TEST_FAIL("The sleeper is ready while it is occupied.")
	S.go_out()
	if(!S.is_ready())
		TEST_FAIL("The sleeper is not ready after ejecting.")
	var/mob/living/carbon/human/H2 = allocate(/mob/living/carbon/human, T)
	S.action(H2)
	qdel(H2)
	M.equipment_cooldowns["[S.type]"] = world.time - 1
	S.sleeper_load_finished(H2, M.loc, M.loc)
	if(S.occupant)
		TEST_FAIL("The sleeper took a patient that went away.")
	if(!S.is_ready())
		TEST_FAIL("The sleeper is not ready after its target went away.")

/// The waits of the timers an equipment datum currently owns.
/proc/unit_test_mecha_timer_waits(datum/owner)
	var/list/waits = list()
	if(owner.active_timers)
		for(var/datum/timedevent/event in owner.active_timers)
			waits += event.wait
	return waits

/// Deletes the timers an equipment datum currently owns.
/proc/unit_test_mecha_drop_timers(datum/owner)
	if(!owner.active_timers)
		return
	var/list/timers = owner.active_timers.Copy()
	for(var/datum/timedevent/event in timers)
		deltimer(event)

/proc/unit_test_mecha_has_wait(list/waits, want)
	for(var/w in waits)
		if(abs(w - want) <= world.tick_lag)
			return TRUE
	return FALSE

/proc/unit_test_mecha_assert_scheduled(datum/owner, want, what)
	var/list/waits = unit_test_mecha_timer_waits(owner)
	if(!unit_test_mecha_has_wait(waits, want))
		return "[what] scheduled waits [waits.Join(", ")] instead of [want]."
	return null

/datum/unit_test/mecha_timer_wiring/start()
	var/turf/T = get_test_centre()
	//Drill: 15 * 10 for a reinforced wall, 15 * 2 for a wall, 15 * 1/3 rock, 15 * 1/2 sand.
	var/obj/mecha/working/ripley/M = allocate(/obj/mecha/working/ripley, T)
	var/obj/item/mecha_parts/mecha_equipment/tool/drill/diamonddrill/D = allocate(/obj/item/mecha_parts/mecha_equipment/tool/drill/diamonddrill, M)
	D.action(get_step(T, NORTH).ChangeTurf(/turf/simulated/wall/r_wall))
	var/err = unit_test_mecha_assert_scheduled(D, 15 * 10, "The drill reinforced wall")
	if(err)
		TEST_FAIL(err)
	unit_test_mecha_drop_timers(D)
	M.equipment_cooldowns["[D.type]"] = world.time - 1
	D.action(get_step(T, EAST).ChangeTurf(/turf/simulated/wall))
	err = unit_test_mecha_assert_scheduled(D, 15 * 2, "The drill wall")
	if(err)
		TEST_FAIL(err)
	unit_test_mecha_drop_timers(D)
	M.equipment_cooldowns["[D.type]"] = world.time - 1
	M.dir = SOUTH
	D.action(get_step(T, SOUTH).ChangeTurf(/turf/unsimulated/mineral))
	err = unit_test_mecha_assert_scheduled(D, 15 * (1/3), "The drill rock")
	if(err)
		TEST_FAIL(err)
	unit_test_mecha_drop_timers(D)
	M.equipment_cooldowns["[D.type]"] = world.time - 1
	M.dir = WEST
	D.action(get_step(T, WEST).ChangeTurf(/turf/unsimulated/floor/asteroid))
	err = unit_test_mecha_assert_scheduled(D, 15 * (1/2), "The drill sand")
	if(err)
		TEST_FAIL(err)
	unit_test_mecha_drop_timers(D)
	qdel(M) // Each exosuit goes before the next one takes the same turf

	//The rest of the equipment: one cooldown, or the scaled sleep for the sleeper.
	M = allocate(/obj/mecha/working/ripley, T)
	var/obj/item/mecha_parts/mecha_equipment/tool/hydraulic_clamp/C = allocate(/obj/item/mecha_parts/mecha_equipment/tool/hydraulic_clamp, M)
	C.action(allocate(/obj/structure/closet/crate, get_step(T, NORTH)))
	err = unit_test_mecha_assert_scheduled(C, 15, "The hydraulic clamp")
	if(err)
		TEST_FAIL(err)
	unit_test_mecha_drop_timers(C)
	qdel(M)

	M = allocate(/obj/mecha/working/ripley, T)
	var/obj/item/mecha_parts/mecha_equipment/tool/safety_clamp/SC = allocate(/obj/item/mecha_parts/mecha_equipment/tool/safety_clamp, M)
	SC.action(allocate(/obj/structure/closet/crate, get_step(T, NORTH)))
	err = unit_test_mecha_assert_scheduled(SC, 15, "The safety clamp")
	if(err)
		TEST_FAIL(err)
	unit_test_mecha_drop_timers(SC)
	qdel(M)

	var/obj/mecha/working/ripley/mk2/firefighter/FM = allocate(/obj/mecha/working/ripley/mk2/firefighter, T)
	var/obj/item/mecha_parts/mecha_equipment/tool/extinguisher/EX = allocate(/obj/item/mecha_parts/mecha_equipment/tool/extinguisher, FM)
	EX.action(allocate(/obj/structure/reagent_dispensers/watertank, get_step(T, NORTH)))
	err = unit_test_mecha_assert_scheduled(EX, 15, "The extinguisher")
	if(err)
		TEST_FAIL(err)
	unit_test_mecha_drop_timers(EX)
	qdel(FM)

	M = allocate(/obj/mecha/working/ripley, T)
	var/obj/item/mecha_parts/mecha_equipment/tool/scythe/SY = allocate(/obj/item/mecha_parts/mecha_equipment/tool/scythe, M)
	SY.action(allocate(/obj/machinery/portable_atmospherics/hydroponics, get_step(T, NORTH)))
	err = unit_test_mecha_assert_scheduled(SY, 20 * (1/2), "The scythe")
	if(err)
		TEST_FAIL(err)
	unit_test_mecha_drop_timers(SY)
	qdel(M)

	M = allocate(/obj/mecha/working/ripley, T)
	var/obj/item/mecha_parts/mecha_equipment/jetpack/J = allocate(/obj/item/mecha_parts/mecha_equipment/jetpack, M)
	J.active = TRUE
	J.energy_drain = 0
	var/turf/S = get_step(T, WEST)
	for(var/turf/N in orange(1, S))
		N.ChangeTurf(/turf/space)
	S.ChangeTurf(/turf/space)
	M.forceMove(S)
	M.dir = WEST
	J.on_mech_domove(EAST)
	err = unit_test_mecha_assert_scheduled(J, 5, "The jetpack")
	if(err)
		TEST_FAIL(err)
	unit_test_mecha_drop_timers(J)
	qdel(M)
	//That space includes the centre turf: the sections below need the floor back under their exosuits.
	for(var/turf/N in orange(1, S))
		N.ChangeTurf(/turf/simulated/floor)
	S.ChangeTurf(/turf/simulated/floor)

	var/obj/mecha/combat/gygax/GM = allocate(/obj/mecha/combat/gygax, T)
	var/obj/item/mecha_parts/mecha_equipment/tool/jail/JL = allocate(/obj/item/mecha_parts/mecha_equipment/tool/jail, GM)
	var/mob/living/carbon/human/JH = allocate(/mob/living/carbon/human, T)
	JH.handcuffed = 1
	JL.action(JH)
	err = unit_test_mecha_assert_scheduled(JL, 50, "The jail")
	if(err)
		TEST_FAIL(err)
	unit_test_mecha_drop_timers(JL)
	qdel(JH)
	qdel(GM)

	var/obj/mecha/medical/odysseus/OM = allocate(/obj/mecha/medical/odysseus, T)
	var/obj/item/mecha_parts/mecha_equipment/tool/sleeper/SL = allocate(/obj/item/mecha_parts/mecha_equipment/tool/sleeper, OM)
	var/mob/living/carbon/human/SH = allocate(/mob/living/carbon/human, T)
	SL.action(SH)
	err = unit_test_mecha_assert_scheduled(SL, 20 * 2, "The sleeper")
	if(err)
		TEST_FAIL(err)
	unit_test_mecha_drop_timers(SL)
	qdel(SH)
	qdel(OM)

	var/obj/mecha/combat/roswell/RM = allocate(/obj/mecha/combat/roswell, T)
	var/obj/item/mecha_parts/mecha_equipment/tool/ayy/abductor/AB = allocate(/obj/item/mecha_parts/mecha_equipment/tool/ayy/abductor, RM)
	var/mob/living/carbon/human/AH = allocate(/mob/living/carbon/human, T)
	AB.action(AH)
	err = unit_test_mecha_assert_scheduled(AB, 50, "The abductor")
	if(err)
		TEST_FAIL(err)
	unit_test_mecha_drop_timers(AB)
	qdel(AH)
	qdel(RM)

	var/obj/mecha/combat/roswell/PM = allocate(/obj/mecha/combat/roswell, T)
	var/obj/item/mecha_parts/mecha_equipment/tool/ayy/abductor/PA = allocate(/obj/item/mecha_parts/mecha_equipment/tool/ayy/abductor, PM)
	var/obj/item/mecha_parts/mecha_equipment/tool/ayy/prober/PP = allocate(/obj/item/mecha_parts/mecha_equipment/tool/ayy/prober, PM)
	var/mob/living/carbon/human/PH = allocate(/mob/living/carbon/human, T)
	PH.forceMove(PA)
	PA.occupant = PH
	PP.probe_item = allocate(/obj/item/weapon/paper, T)
	PP.action(PM)
	err = unit_test_mecha_assert_scheduled(PP, 20 * 2.5, "The human prober")
	if(err)
		TEST_FAIL(err)
	unit_test_mecha_drop_timers(PP)
	//The runner puts back the turfs the wiring test touched.

/datum/unit_test/mecha_prober_cattle_occupant/start()
	var/turf/T = get_test_centre()
	var/obj/mecha/combat/roswell/M = allocate(/obj/mecha/combat/roswell, T)
	var/obj/item/mecha_parts/mecha_equipment/tool/ayy/abductor/A = allocate(/obj/item/mecha_parts/mecha_equipment/tool/ayy/abductor, M)
	var/obj/item/mecha_parts/mecha_equipment/tool/ayy/prober/P = allocate(/obj/item/mecha_parts/mecha_equipment/tool/ayy/prober, M)
	var/mob/living/simple_animal/cow/C = allocate(/mob/living/simple_animal/cow, T)
	A.occupant = C
	C.forceMove(A)
	//The occupant is ejected before the scheduled callback runs.
	A.occupant = null
	var/health_before = C.health
	P.probe_cattle_finished(C, A)
	if(C.health != health_before)
		TEST_FAIL("The prober hurt a cow that was no longer in the abductor.")
	if(P.probing)
		TEST_FAIL("The prober left its probing flag set after the occupant went away.")

/datum/unit_test/mecha_drill_callbacks/start()
	var/turf/T = get_test_centre()
	var/obj/mecha/working/ripley/unit_test_message_sink/M = allocate(/obj/mecha/working/ripley/unit_test_message_sink, T)
	var/obj/item/mecha_parts/mecha_equipment/tool/drill/diamonddrill/D = allocate(/obj/item/mecha_parts/mecha_equipment/tool/drill/diamonddrill, M)
	var/turf/W = get_step(T, NORTH).ChangeTurf(/turf/simulated/wall)
	D.action(W)
	M.equipment_cooldowns["[D.type]"] = world.time - 1
	D.drill_wall_finished(W, M.loc)
	if(!findtext(M.shown_messages.Join(" "), "tears through the last"))
		TEST_FAIL("The drill wall callback did not report the wall.")
	get_step(T, NORTH).ChangeTurf(/turf/simulated/floor)
	var/obj/structure/girder/G = allocate(/obj/structure/girder, get_step(T, EAST))
	D.drill_girder_finished(G, M.loc)
	if(!findtext(M.shown_messages.Join(" "), "Your drill destroys"))
		TEST_FAIL("The drill girder callback did not report the girder.")
	qdel(G)
	var/turf/MT = get_step(T, SOUTH).ChangeTurf(/turf/unsimulated/mineral)
	M.dir = SOUTH
	D.action(MT)
	M.equipment_cooldowns["[D.type]"] = world.time - 1
	D.drill_mineral_finished(MT, M.loc)
	if(istype(MT, /turf/unsimulated/mineral))
		TEST_FAIL("The drill mineral callback did not dig the rock.")
	var/turf/unsimulated/floor/asteroid/ST = get_step(T, WEST).ChangeTurf(/turf/unsimulated/floor/asteroid)
	M.dir = WEST
	D.action(ST)
	M.equipment_cooldowns["[D.type]"] = world.time - 1
	D.drill_sand_finished(ST, M.loc)
	if(!ST.dug)
		TEST_FAIL("The drill sand callback did not dig the sand.")

/datum/unit_test/mecha_clamp_unload/start()
	var/turf/T = get_test_centre()
	var/obj/mecha/working/ripley/M = allocate(/obj/mecha/working/ripley, T)
	var/obj/item/mecha_parts/mecha_equipment/tool/hydraulic_clamp/C = allocate(/obj/item/mecha_parts/mecha_equipment/tool/hydraulic_clamp, M)
	var/obj/structure/rack/crate_shelf/S = allocate(/obj/structure/rack/crate_shelf, get_step(T, NORTH))
	var/obj/structure/closet/crate/O = allocate(/obj/structure/closet/crate, M)
	M.cargo += O
	C.clamp_unload_finished(S, O)
	if(O in M.cargo)
		TEST_FAIL("The clamp unload callback left the crate in the cargo hold.")
	if(O.loc != S)
		TEST_FAIL("The clamp unload callback did not move the crate onto the shelf.")

/datum/unit_test/mecha_prober_callbacks/start()
	var/turf/T = get_test_centre()
	var/obj/mecha/combat/roswell/M = allocate(/obj/mecha/combat/roswell, T)
	var/obj/item/mecha_parts/mecha_equipment/tool/ayy/abductor/A = allocate(/obj/item/mecha_parts/mecha_equipment/tool/ayy/abductor, M)
	var/obj/item/mecha_parts/mecha_equipment/tool/ayy/prober/P = allocate(/obj/item/mecha_parts/mecha_equipment/tool/ayy/prober, M)
	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human, T)
	H.forceMove(A)
	A.occupant = H
	var/datum/organ/external/chest/affected = H.get_organ(LIMB_CHEST)
	var/obj/item/weapon/paper/I = allocate(/obj/item/weapon/paper, T)
	P.probe_item = I
	P.probe_human_finished(H, affected, A)
	if(P.probe_item)
		TEST_FAIL("The human probe callback did not consume the probe item.")
	if(affected.hidden != I)
		TEST_FAIL("The human probe callback did not hide the probe item.")
	if(P.probing)
		TEST_FAIL("The human probe callback left its probing flag set.")
	if(A.occupant)
		TEST_FAIL("The human probe callback did not eject the crew.")
	var/mob/living/simple_animal/cow/C = allocate(/mob/living/simple_animal/cow, T)
	A.occupant = C
	C.forceMove(A)
	var/health_before = C.health
	P.probe_cattle_finished(C, A)
	if(C.health >= health_before)
		TEST_FAIL("The cattle probe callback did not hurt the cow.")

/datum/unit_test/mecha_clamp_detach/start()
	var/turf/T = get_test_centre()
	var/obj/mecha/working/ripley/M = allocate(/obj/mecha/working/ripley, T)
	var/obj/item/mecha_parts/mecha_equipment/tool/hydraulic_clamp/C = allocate(/obj/item/mecha_parts/mecha_equipment/tool/hydraulic_clamp, M)
	var/obj/structure/closet/crate/O = allocate(/obj/structure/closet/crate, get_step(T, NORTH))
	C.action(O)
	C.detach()
	M.equipment_cooldowns["[C.type]"] = world.time - 1
	C.clamp_load_finished(O, M.loc)
	if(O.anchored)
		TEST_FAIL("The detached clamp did not restore the crate's anchored state.")
	if(O in M.cargo)
		TEST_FAIL("The detached clamp moved the crate.")
	var/obj/mecha/working/ripley/M2 = allocate(/obj/mecha/working/ripley, T)
	var/obj/item/mecha_parts/mecha_equipment/tool/safety_clamp/S = allocate(/obj/item/mecha_parts/mecha_equipment/tool/safety_clamp, M2)
	var/obj/structure/closet/crate/O2 = allocate(/obj/structure/closet/crate, get_step(T, SOUTH))
	S.action(O2)
	S.detach()
	M2.equipment_cooldowns["[S.type]"] = world.time - 1
	S.safety_clamp_load_finished(O2, M2.loc)
	if(O2.anchored)
		TEST_FAIL("The detached safety clamp did not restore the crate's anchored state.")
	if(O2 in M2.cargo)
		TEST_FAIL("The detached safety clamp moved the crate.")

//The loading timer is deleted with the clamp, so the clamp has to let go by itself.
/datum/unit_test/mecha_clamp_destroyed_mid_load/start()
	var/turf/T = get_test_centre()
	var/obj/mecha/working/ripley/M = allocate(/obj/mecha/working/ripley, T)
	var/obj/item/mecha_parts/mecha_equipment/tool/hydraulic_clamp/C = allocate(/obj/item/mecha_parts/mecha_equipment/tool/hydraulic_clamp, M)
	var/obj/structure/closet/crate/O = allocate(/obj/structure/closet/crate, get_step(T, NORTH))
	C.action(O)
	if(!O.anchored)
		TEST_FAIL("The clamp did not hold the crate while loading it.")
	qdel(C)
	if(O.anchored)
		TEST_FAIL("A clamp destroyed while loading left the crate anchored.")
	var/obj/item/mecha_parts/mecha_equipment/tool/safety_clamp/S = allocate(/obj/item/mecha_parts/mecha_equipment/tool/safety_clamp, M)
	S.action(O)
	if(!O.anchored)
		TEST_FAIL("The safety clamp did not hold the crate while loading it.")
	qdel(S)
	if(O.anchored)
		TEST_FAIL("A safety clamp destroyed while loading left the crate anchored.")

/datum/unit_test/mecha_clamp_failed_load_releases/start()
	var/turf/T = get_test_centre()
	var/obj/mecha/working/ripley/M = allocate(/obj/mecha/working/ripley, T)
	var/obj/item/mecha_parts/mecha_equipment/tool/hydraulic_clamp/C = allocate(/obj/item/mecha_parts/mecha_equipment/tool/hydraulic_clamp, M)
	//Someone climbs into the locker while it is being lifted.
	var/obj/structure/closet/L = allocate(/obj/structure/closet, get_step(T, NORTH))
	var/mob/living/carbon/monkey/K = allocate(/mob/living/carbon/monkey, get_step(T, NORTH))
	C.action(L)
	K.forceMove(L)
	M.equipment_cooldowns["[C.type]"] = world.time - 1
	C.clamp_load_finished(L, M.loc)
	if(L in M.cargo)
		TEST_FAIL("The clamp loaded a locker with someone inside.")
	if(L.anchored)
		TEST_FAIL("The clamp left a locker anchored after someone climbed into it.")
	qdel(K)
	qdel(L)
	//A girder is anchored by default. One that was loose when lifted goes back to loose.
	var/obj/structure/girder/G = allocate(/obj/structure/girder, get_step(T, NORTH))
	G.anchored = 0
	C.action(G)
	M.equipment_cooldowns["[C.type]"] = world.time - 1
	C.clamp_load_finished(G, null)
	if(G.anchored)
		TEST_FAIL("An aborted lift anchored an object that was loose.")
	var/obj/item/mecha_parts/mecha_equipment/tool/safety_clamp/S = allocate(/obj/item/mecha_parts/mecha_equipment/tool/safety_clamp, M)
	S.action(G)
	M.equipment_cooldowns["[S.type]"] = world.time - 1
	S.safety_clamp_load_finished(G, null)
	if(G.anchored)
		TEST_FAIL("An aborted safety clamp lift anchored an object that was loose.")

/datum/unit_test/mecha_drill_invulnerable_wall/start()
	var/turf/T = get_test_centre()
	var/obj/mecha/working/ripley/M = allocate(/obj/mecha/working/ripley, T)
	var/obj/item/mecha_parts/mecha_equipment/tool/drill/D = allocate(/obj/item/mecha_parts/mecha_equipment/tool/drill, M)
	var/turf/W = get_step(T, NORTH).ChangeTurf(/turf/simulated/wall/invulnerable)
	D.action(W)
	M.equipment_cooldowns["[D.type]"] = world.time - 1
	if(!D.is_ready())
		TEST_FAIL("The drill stayed busy after hitting a wall it cannot drill.")

/datum/unit_test/mecha_drill_pilot_left/start()
	var/turf/T = get_test_centre()
	var/obj/mecha/working/ripley/M = allocate(/obj/mecha/working/ripley, T)
	var/obj/item/mecha_parts/mecha_equipment/tool/drill/D = allocate(/obj/item/mecha_parts/mecha_equipment/tool/drill, M)
	var/mob/living/carbon/human/pilot = allocate(/mob/living/carbon/human, T)
	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human, get_step(T, EAST))
	//The pilot who started drilling has climbed out by the time the drill finishes.
	D.drill_target_finished(H, M.loc, H.loc, pilot)
	if(!H.getBruteLoss())
		TEST_FAIL("The drill did not finish on its target after the pilot left.")
	if(!length(pilot.attack_log))
		TEST_FAIL("The drill did not log the attack for the pilot who started it.")

/datum/unit_test/mecha_abductor_called_off/start()
	var/turf/T = get_test_centre()
	var/obj/mecha/combat/roswell/M = allocate(/obj/mecha/combat/roswell, T)
	var/obj/item/mecha_parts/mecha_equipment/tool/ayy/abductor/A = allocate(/obj/item/mecha_parts/mecha_equipment/tool/ayy/abductor, M)
	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human, T)
	A.action(H)
	if(!M.pixel_y || !H.pixel_y || !M.underlays.len)
		TEST_FAIL("The abduction did not lift the ship and its target.")
	A.detach()
	if(M.pixel_y || M.underlays.len)
		TEST_FAIL("Detaching the abductor mid-abduction left the ship raised with its beam.")
	if(H.pixel_y)
		TEST_FAIL("Detaching the abductor mid-abduction left its target in the air.")
	A.abductor_finished(H, T, T)
	if(A.occupant)
		TEST_FAIL("A called-off abduction still took its target.")
	//The abduction timer is deleted with the abductor.
	A.attach(M)
	M.equipment_cooldowns["[A.type]"] = world.time - 1
	A.action(H)
	qdel(A)
	if(H.pixel_y)
		TEST_FAIL("An abductor destroyed mid-abduction left its target in the air.")
	if(M.pixel_y || M.underlays.len)
		TEST_FAIL("An abductor destroyed mid-abduction left the ship raised with its beam.")

/datum/unit_test/mecha_prober_ejected_human/start()
	var/turf/T = get_test_centre()
	var/obj/mecha/combat/roswell/M = allocate(/obj/mecha/combat/roswell, T)
	var/obj/item/mecha_parts/mecha_equipment/tool/ayy/abductor/A = allocate(/obj/item/mecha_parts/mecha_equipment/tool/ayy/abductor, M)
	var/obj/item/mecha_parts/mecha_equipment/tool/ayy/prober/P = allocate(/obj/item/mecha_parts/mecha_equipment/tool/ayy/prober, M)
	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human, T)
	var/datum/organ/external/affected = H.get_organ(LIMB_GROIN)
	var/obj/item/weapon/paper/I = allocate(/obj/item/weapon/paper, P)
	P.probe_item = I
	//The human was ejected and someone else abducted before the probe finished.
	var/mob/living/carbon/human/H2 = allocate(/mob/living/carbon/human, T)
	H2.forceMove(A)
	A.occupant = H2
	P.probe_human_finished(H, affected, A)
	if(affected.hidden)
		TEST_FAIL("The prober implanted a human who had left the abductor.")
	if(P.probe_item != I)
		TEST_FAIL("The failed probe lost its item.")
	if(A.occupant != H2)
		TEST_FAIL("The failed probe ejected the abductor's new occupant.")
	if(P.probing)
		TEST_FAIL("The failed probe left its probing flag set.")
	A.go_out()

/// TRUE when the pixel is inside the inclusive box.
/proc/unit_test_mecha_pixel_in_box(var/px, var/py, var/x1, var/y1, var/x2, var/y2)
	return (px >= x1) && (px <= x2) && (py >= y1) && (py <= y2)

/// Describes the first non-zero pixel outside every box, or null when the icon only drew inside them.
/proc/unit_test_mecha_stray_pixel(var/icon/probe, var/list/boxes)
	for(var/px in 1 to WORLD_ICON_SIZE)
		for(var/py in 1 to WORLD_ICON_SIZE)
			if(!probe.GetPixel(px, py))
				continue
			var/allowed = FALSE
			for(var/list/box in boxes)
				if(unit_test_mecha_pixel_in_box(px, py, box[1], box[2], box[3], box[4]))
					allowed = TRUE
					break
			if(!allowed)
				return "[px],[py]"
	return null

/// Counts the lit pixels in a health column, bottom to top from y=5 to y=27.
/// Returns -1 when a lit pixel sits above an unlit one (the fill must have no holes).
/proc/unit_test_mecha_bar_fill(var/icon/probe, var/px, var/colour)
	var/count = 0
	var/gap = FALSE
	for(var/py in 5 to 27)
		if(probe.GetPixel(px, py) == colour)
			if(gap)
				return -1
			count++
		else
			gap = TRUE
	return count

/// Counts the lit 2x2 battery segments (rows 5-6, 8-9, ... 26-27) from the bottom up.
/// Returns -1 when a segment is only partly lit, or a lit one sits above an unlit one.
/proc/unit_test_mecha_cell_segments(var/icon/probe, var/colour)
	var/count = 0
	var/gap = FALSE
	for(var/segment in 1 to 8)
		var/py = 5 + (segment - 1) * 3
		var/lit = 0
		for(var/px in 30 to 31)
			for(var/row in py to py + 1)
				if(probe.GetPixel(px, row) == colour)
					lit++
		if(lit && lit != 4)
			return -1
		if(lit)
			if(gap)
				return -1
			count++
		else
			gap = TRUE
	return count

/datum/unit_test/mecha_master_readout_health/start()
	var/turf/T = get_test_centre()
	var/obj/mecha/working/ripley/mk2/M = allocate(/obj/mecha/working/ripley/mk2, T)
	var/mob/living/carbon/human/pilot = allocate(/mob/living/carbon/human, T)
	M.occupant = pilot
	var/obj/item/mecha_parts/mecha_equipment/tool/drill/D = allocate(/obj/item/mecha_parts/mecha_equipment/tool/drill, M)
	var/obj/abstract/screen/movable/spell_master/mech/master
	for(var/obj/abstract/screen/movable/spell_master/mech/candidate in pilot.spell_masters)
		master = candidate
	if(!master)
		TEST_FAIL("Attaching mech equipment did not register the Mech Modules master.")
		return
	if(master.get_linked_mech() != M)
		TEST_FAIL("The master did not find the linked mech through its spell button.")
	if(!master.is_current_mech_pilot(pilot) || master.is_current_mech_pilot(null))
		TEST_FAIL("The master pilot check did not accept only the seated pilot.")

	M.health = initial(M.health)
	master.update_mech_readout()
	var/icon/readout = master.mech_readout_icon
	if(isnull(readout))
		TEST_FAIL("The healthy mech produced no master readout icon.")
		return
	if(readout.Width() != WORLD_ICON_SIZE || readout.Height() != WORLD_ICON_SIZE)
		TEST_FAIL("The master readout is [readout.Width()]x[readout.Height()], not [WORLD_ICON_SIZE]x[WORLD_ICON_SIZE].")

	// Only two side strips are drawn: x 2..4 (health) and x 29..31 (battery), rows 5..27.
	var/stray = unit_test_mecha_stray_pixel(readout, list(
		list(2, 5, 4, 27),
		list(29, 5, 31, 27),
	))
	if(stray)
		TEST_FAIL("The master readout drew a pixel outside its two side bars at [stray].")
	// The middle columns (the sprite area) and the 1 px edge inset stay empty.
	for(var/py in 1 to WORLD_ICON_SIZE)
		for(var/px in 5 to 28)
			if(readout.GetPixel(px, py))
				TEST_FAIL("The master readout covered the sprite area at [px],[py].")
				break
		if(readout.GetPixel(1, py) || readout.GetPixel(WORLD_ICON_SIZE, py))
			TEST_FAIL("The master readout touched the button edge at row [py].")
			break

	// Full health: a 2 px bright bar on x 2..3 over rows 5..27, with a dark column at x=4.
	var/health_pixel = readout.GetPixel(2, 5)
	var/health_shadow = readout.GetPixel(4, 5)
	if(!health_pixel || !health_shadow || health_pixel == health_shadow)
		TEST_FAIL("The full health bar or its dark backing is missing.")
	for(var/py in 5 to 27)
		if(readout.GetPixel(2, py) != health_pixel || readout.GetPixel(3, py) != health_pixel)
			TEST_FAIL("The full health bar is broken at row [py].")
			break
		if(readout.GetPixel(4, py) != health_shadow)
			TEST_FAIL("The health bar's dark backing is broken at row [py].")
			break
	if(unit_test_mecha_bar_fill(readout, 2, health_pixel) != 23)
		TEST_FAIL("The full health bar is not 23 px tall.")
	if(readout.GetPixel(2, 4) || readout.GetPixel(2, 28) || readout.GetPixel(4, 4) || readout.GetPixel(4, 28))
		TEST_FAIL("The health bar ran past rows 5..27.")

	var/overlay_count = master.overlays.len
	master.update_mech_readout()
	if(master.overlays.len != overlay_count)
		TEST_FAIL("Repeated master refreshes accumulated readout overlays.")

	if(master.readout_integrity_percent(M) != 100)
		TEST_FAIL("A healthy mech did not report 100% integrity.")
	if(!isnull(master.readout_integrity_percent(null)))
		TEST_FAIL("A missing chassis was reported as a numeric integrity value.")

	// 0%: an empty track (no bright pixel) between the same dark backing.
	M.health = -initial(M.health)
	if(master.readout_integrity_percent(M) != 0)
		TEST_FAIL("Negative mech health was not clamped to 0%.")
	master.update_mech_readout()
	readout = master.mech_readout_icon
	var/health_track = readout.GetPixel(2, 5)
	if(!health_track || health_track == health_pixel || health_track == health_shadow)
		TEST_FAIL("0% integrity did not leave an empty track colour in the health bar.")
	for(var/py in 5 to 27)
		if(readout.GetPixel(2, py) != health_track || readout.GetPixel(3, py) != health_track)
			TEST_FAIL("The empty health bar is not all track colour at row [py].")
			break

	// 25%: critical colour, filled from the bottom up (23 rows x 25% = 5.75, drawn as 5 rows).
	M.health = initial(M.health) * 0.25
	if(master.readout_integrity_percent(M) != 25)
		TEST_FAIL("25% health was not read as 25% integrity.")
	master.update_mech_readout()
	readout = master.mech_readout_icon
	var/critical_pixel = readout.GetPixel(2, 5)
	if(!critical_pixel || critical_pixel == health_pixel || critical_pixel == health_track)
		TEST_FAIL("A 25% bar did not change to the critical colour.")
	if(unit_test_mecha_bar_fill(readout, 2, critical_pixel) != 5 || unit_test_mecha_bar_fill(readout, 3, critical_pixel) != 5)
		TEST_FAIL("A 25% health bar is not 5 px of fill from the bottom (x=2: [unit_test_mecha_bar_fill(readout, 2, critical_pixel)], x=3: [unit_test_mecha_bar_fill(readout, 3, critical_pixel)]).")
	if(readout.GetPixel(2, 12) != health_track || readout.GetPixel(2, 27) != health_track)
		TEST_FAIL("The part of a 25% health bar above the fill is not the track colour.")
	if(readout.GetPixel(4, 5) != health_shadow || readout.GetPixel(4, 27) != health_shadow)
		TEST_FAIL("A damaged bar lost its dark backing.")

	// 50%: warning colour (23 rows x 50% = 11.5, drawn as 11 rows).
	M.health = initial(M.health) * 0.5
	if(master.readout_integrity_percent(M) != 50)
		TEST_FAIL("50% health was not read as 50% integrity.")
	master.update_mech_readout()
	readout = master.mech_readout_icon
	var/warning_pixel = readout.GetPixel(2, 5)
	if(!warning_pixel || warning_pixel == health_pixel || warning_pixel == critical_pixel || warning_pixel == health_track)
		TEST_FAIL("The 50% warning colour was not distinct from full, critical and empty.")
	if(unit_test_mecha_bar_fill(readout, 2, warning_pixel) != 11)
		TEST_FAIL("A 50% health bar is not 11 px of fill from the bottom (x=2: [unit_test_mecha_bar_fill(readout, 2, warning_pixel)]).")
	M.health = initial(M.health) * 0.26
	master.update_mech_readout()
	if(master.mech_readout_icon.GetPixel(2, 5) != warning_pixel)
		TEST_FAIL("Just above the 25% critical threshold did not use the warning colour.")
	M.health = initial(M.health) * 0.51
	master.update_mech_readout()
	if(master.mech_readout_icon.GetPixel(2, 5) != health_pixel)
		TEST_FAIL("Above the 50% warning threshold did not return to the normal health colour.")

	// Any non-zero health shows at least 1 px.
	M.health = initial(M.health) * 0.01
	if(master.readout_integrity_percent(M) < 1)
		TEST_FAIL("1% health was not read as a non-zero integrity.")
	master.update_mech_readout()
	if(unit_test_mecha_bar_fill(master.mech_readout_icon, 2, critical_pixel) < 1)
		TEST_FAIL("A tiny non-zero health value did not show at least 1 px.")

	M.health = initial(M.health) * 2
	if(master.readout_integrity_percent(M) != 100)
		TEST_FAIL("Integrity above full health was not clamped to 100%.")
	M.health = initial(M.health)

	M.Exited(pilot)
	D.detach()

/datum/unit_test/mecha_master_readout_power/start()
	var/turf/T = get_test_centre()
	var/obj/mecha/working/ripley/mk2/M = allocate(/obj/mecha/working/ripley/mk2, T)
	var/mob/living/carbon/human/pilot = allocate(/mob/living/carbon/human, T)
	M.occupant = pilot
	var/obj/item/mecha_parts/mecha_equipment/tool/drill/D = allocate(/obj/item/mecha_parts/mecha_equipment/tool/drill, M)
	var/obj/abstract/screen/movable/spell_master/mech/master
	for(var/obj/abstract/screen/movable/spell_master/mech/candidate in pilot.spell_masters)
		master = candidate
	if(!master)
		TEST_FAIL("Attaching mech equipment did not register the Mech Modules master.")
		return

	// Full: eight 2x2 segments on x 30..31 (rows 5-6, 8-9, ... 26-27), dark gaps between,
	// dark backing at x=29.
	M.cell.charge = M.cell.maxcharge
	if(master.readout_cell_percent(M) != 100)
		TEST_FAIL("A full installed cell did not read 100%.")
	master.update_mech_readout()
	var/icon/readout = master.mech_readout_icon
	if(isnull(readout))
		TEST_FAIL("The powered mech produced no master readout icon.")
		return
	var/shadow = readout.GetPixel(29, 5)
	var/full_cell_pixel = readout.GetPixel(30, 5)
	if(!shadow || !full_cell_pixel || shadow == full_cell_pixel)
		TEST_FAIL("The full battery bar or its dark backing is missing.")
	for(var/py in 5 to 27)
		if(readout.GetPixel(29, py) != shadow)
			TEST_FAIL("The battery bar's dark backing is broken at row [py].")
			break
	if(unit_test_mecha_cell_segments(readout, full_cell_pixel) != 8)
		TEST_FAIL("The full battery bar is not eight lit 2x2 segments.")
	for(var/py in list(7, 10, 13, 16, 19, 22, 25))
		if(readout.GetPixel(30, py) != shadow || readout.GetPixel(31, py) != shadow)
			TEST_FAIL("The gap at row [py] between battery segments is not dark.")
			break
	if(readout.GetPixel(30, 4) || readout.GetPixel(31, 28) || readout.GetPixel(32, 16) || readout.GetPixel(28, 16))
		TEST_FAIL("The battery bar spilled outside x 29..31, rows 5..27.")

	// 0% is an installed empty cell: all segments unlit, and no cross.
	M.cell.charge = 0
	if(master.readout_cell_percent(M) != 0)
		TEST_FAIL("An installed empty cell did not read 0%.")
	master.update_mech_readout()
	readout = master.mech_readout_icon
	var/track_pixel = readout.GetPixel(30, 5)
	if(!track_pixel || track_pixel == shadow || track_pixel == full_cell_pixel)
		TEST_FAIL("An empty cell did not draw the unlit track colour.")
	if(unit_test_mecha_cell_segments(readout, full_cell_pixel) != 0)
		TEST_FAIL("An empty cell still lit a segment.")
	for(var/segment in 1 to 8)
		var/py = 5 + (segment - 1) * 3
		if(readout.GetPixel(30, py) != track_pixel || readout.GetPixel(31, py + 1) != track_pixel)
			TEST_FAIL("An empty cell left segment [segment] in a different unlit state.")
	var/empty_cross_arm = readout.GetPixel(30, 15)
	if(empty_cross_arm != track_pixel || readout.GetPixel(29, 16) != shadow)
		TEST_FAIL("An empty cell was marked with a cross instead of remaining an empty bar.")

	// Fill from the bottom: 50% is 4 segments, 25% is 2.
	M.cell.charge = M.cell.maxcharge * 0.5
	master.update_mech_readout()
	readout = master.mech_readout_icon
	var/warning_cell = readout.GetPixel(30, 5)
	if(!warning_cell || warning_cell == full_cell_pixel || warning_cell == track_pixel)
		TEST_FAIL("A 50% cell did not use the warning colour.")
	if(unit_test_mecha_cell_segments(readout, warning_cell) != 4)
		TEST_FAIL("A 50% cell is not four segments from the bottom.")
	if(readout.GetPixel(30, 14) != warning_cell || readout.GetPixel(30, 17) != track_pixel)
		TEST_FAIL("A 50% cell did not stop between rows 14 and 17.")
	M.cell.charge = M.cell.maxcharge * 0.25
	master.update_mech_readout()
	if(unit_test_mecha_cell_segments(master.mech_readout_icon, warning_cell) != 2)
		TEST_FAIL("A 25% cell is not two segments from the bottom.")

	// Thresholds: <=15 critical, <=50 warning, else the normal cell colour.
	M.cell.charge = M.cell.maxcharge * 0.15
	master.update_mech_readout()
	var/critical_cell = master.mech_readout_icon.GetPixel(30, 5)
	if(!critical_cell || critical_cell == full_cell_pixel || critical_cell == track_pixel || critical_cell == warning_cell)
		TEST_FAIL("A 15% cell did not use the critical segment colour.")
	M.cell.charge = M.cell.maxcharge * 0.16
	master.update_mech_readout()
	if(master.mech_readout_icon.GetPixel(30, 5) != warning_cell)
		TEST_FAIL("A 16% cell did not use the warning segment colour.")
	M.cell.charge = M.cell.maxcharge * 0.51
	master.update_mech_readout()
	if(master.mech_readout_icon.GetPixel(30, 5) != full_cell_pixel)
		TEST_FAIL("A 51% cell did not return to the normal cell colour.")
	M.cell.charge = M.cell.maxcharge * 0.03
	if(master.readout_cell_percent(M) != 3)
		TEST_FAIL("A 3% cell did not read 3%.")
	master.update_mech_readout()
	readout = master.mech_readout_icon
	if(unit_test_mecha_cell_segments(readout, critical_cell) != 1)
		TEST_FAIL("A tiny non-zero charge did not light exactly the first segment.")
	if(readout.GetPixel(30, 8) != track_pixel)
		TEST_FAIL("A tiny non-zero charge lit more than the first segment.")

	// Missing cell: a red cross on a dark bar. The vertical arm is x=30 rows 15..17 and the
	// horizontal arm is x 29..31 on row 16. The rest of the bar is the empty track.
	var/obj/item/weapon/cell/saved_cell = M.cell
	M.cell = null
	if(!isnull(master.readout_cell_percent(M)))
		TEST_FAIL("A missing cell was reported as a numeric charge value.")
	master.update_mech_readout()
	readout = master.mech_readout_icon
	var/cross_pixel = readout.GetPixel(30, 16)
	if(!cross_pixel || cross_pixel == shadow || cross_pixel == track_pixel)
		TEST_FAIL("A missing cell did not draw a visible cross on the battery bar.")
	if(readout.GetPixel(30, 15) != cross_pixel || readout.GetPixel(30, 17) != cross_pixel || readout.GetPixel(29, 16) != cross_pixel || readout.GetPixel(31, 16) != cross_pixel)
		TEST_FAIL("The missing-cell cross is not the five-pixel mark centred on x=30, row 16.")
	if(readout.GetPixel(29, 15) == cross_pixel || readout.GetPixel(31, 15) == cross_pixel || readout.GetPixel(29, 17) == cross_pixel || readout.GetPixel(31, 17) == cross_pixel || readout.GetPixel(30, 14) == cross_pixel || readout.GetPixel(30, 18) == cross_pixel)
		TEST_FAIL("The missing-cell cross spread beyond its five pixels.")
	if(readout.GetPixel(30, 5) != track_pixel || readout.GetPixel(31, 27) != track_pixel || readout.GetPixel(30, 7) != track_pixel)
		TEST_FAIL("The missing-cell bar is not an empty dark track.")
	if(readout.GetPixel(28, 16) || readout.GetPixel(32, 16))
		TEST_FAIL("The missing-cell cross reached the sprite area or the button edge.")

	// A deleted cell must show the same cross without runtiming.
	var/obj/item/weapon/cell/deleted_cell = allocate(/obj/item/weapon/cell, T)
	M.cell = deleted_cell
	qdel(deleted_cell)
	if(!isnull(master.readout_cell_percent(M)))
		TEST_FAIL("A deleted cell was reported as a numeric charge value.")
	master.update_mech_readout()
	if(isnull(master.mech_readout_icon) || master.mech_readout_icon.GetPixel(30, 16) != cross_pixel)
		TEST_FAIL("A deleted cell did not render the missing-cell cross safely.")
	M.cell = saved_cell
	M.cell.charge = M.cell.maxcharge

	M.Exited(pilot)
	D.detach()

/datum/unit_test/mecha_master_readout_lifecycle/start()
	var/turf/T = get_test_centre()
	var/obj/mecha/working/ripley/mk2/M = allocate(/obj/mecha/working/ripley/mk2, T)
	var/mob/living/carbon/human/pilot = allocate(/mob/living/carbon/human, T)
	M.occupant = pilot
	var/obj/item/mecha_parts/mecha_equipment/tool/drill/D = allocate(/obj/item/mecha_parts/mecha_equipment/tool/drill, M)
	var/obj/abstract/screen/movable/spell_master/mech/master
	for(var/obj/abstract/screen/movable/spell_master/mech/candidate in pilot.spell_masters)
		master = candidate
	if(!master)
		TEST_FAIL("Attaching mech equipment did not register the Mech Modules master.")
		return
	var/spell/mech/mech_spell = D.linked_spell
	if(!mech_spell || master.get_linked_mech() != M)
		TEST_FAIL("The mech spell/master link was not established.")
		return

	// Headless unit tests have no client. The readout timer therefore only starts
	// with a real logged-in holder on screen; this covers the no-client guarded
	// branch only and does not exercise the live client Login/Logout screen path.
	master.toggle_open(2)
	if(!master.showing)
		TEST_FAIL("The Mech Modules master did not open.")
	if(master.action_readout_timer != TIMER_ID_NULL)
		TEST_FAIL("The readout timer started without a client on screen.")
	if(master.open_state != "[M.initial_icon]-open")
		TEST_FAIL("The master open state is [master.open_state], not the chassis open state.")

	// Base toggle_open(2) clears overlays; with an existing timer the start/refresh
	// helper must redraw immediately without replacing or duplicating the timer.
	master.update_mech_readout()
	if(isnull(master.mech_readout_icon))
		TEST_FAIL("The master readout did not draw before the refresh test.")
	var/timer_id = addtimer(new /callback(master, nameof(master::update_action_readouts())), 10 * MECH_READOUT_UPDATE_INTERVAL, TIMER_STOPPABLE)
	master.action_readout_timer = timer_id
	var/expected_overlay_count = master.overlays.len
	master.toggle_open(2)
	if(master.action_readout_timer != timer_id)
		TEST_FAIL("Refreshing with an existing readout timer replaced or duplicated it.")
	if(isnull(master.mech_readout_icon) || master.overlays.len != expected_overlay_count)
		TEST_FAIL("Clearing overlays during toggle_open(2) did not immediately redraw the existing master readout.")
	master.overlays.len = 0
	master.start_action_readout_updates()
	if(master.action_readout_timer != timer_id)
		TEST_FAIL("The start helper replaced an existing readout timer.")
	if(isnull(master.mech_readout_icon) || master.overlays.len != 1)
		TEST_FAIL("The start helper did not redraw the master readout immediately when its timer was already running.")

	// Logout stops the timer and removes the readout overlay.
	var/overlay_count = master.overlays.len
	if(isnull(master.mech_readout_icon) || overlay_count != 1)
		TEST_FAIL("The master readout was not present before logout.")
	master.on_holder_logout(pilot)
	if(master.action_readout_timer != TIMER_ID_NULL)
		TEST_FAIL("Logout left the readout timer running.")
	if(master.mech_readout_icon)
		TEST_FAIL("Logout left the readout icon reference behind.")
	if(master.overlays.len != overlay_count - 1)
		TEST_FAIL("Logout did not remove the readout overlay from the master.")

	// BASE Login() only closes every master with toggle_open(1); the readout patch
	// must preserve that closure on reconnect instead of reopening to keep a timer.
	master.toggle_open(2)
	if(!master.showing)
		TEST_FAIL("The master did not reopen before the BASE login closure check.")
	master.toggle_open(1)
	if(master.showing)
		TEST_FAIL("The BASE login close pass did not leave the Mech Modules master closed on reconnect.")
	if(master.action_readout_timer != TIMER_ID_NULL)
		TEST_FAIL("The BASE login close pass left the readout timer running.")
	if(master.mech_readout_icon)
		TEST_FAIL("The BASE login close pass left the readout overlay behind.")

	// Empty or deleted chassis links are rejected safely and clear an existing overlay.
	master.toggle_open(2)
	master.update_mech_readout()
	if(!master.mech_readout_icon)
		TEST_FAIL("The readout did not draw before the empty-chassis guard test.")
	M.occupant = null
	if(master.is_current_mech_pilot(pilot) || master.is_current_mech_pilot(null))
		TEST_FAIL("An empty mech still matched a pilot.")
	master.update_mech_readout()
	if(master.mech_readout_icon)
		TEST_FAIL("An empty mech left a readout icon behind.")
	M.occupant = pilot

	master.update_mech_readout()
	if(!master.mech_readout_icon)
		TEST_FAIL("The readout did not redraw for the restored pilot.")
	var/obj/mecha/working/ripley/mk2/dummy = allocate(/obj/mecha/working/ripley/mk2, get_step(T, SOUTH))
	var/obj/mecha/saved_mech = mech_spell.linked_mech
	mech_spell.linked_mech = dummy
	qdel(dummy)
	if(!isnull(master.get_linked_mech()) || master.is_current_mech_pilot(pilot))
		TEST_FAIL("A deleted linked mech was still reported as the current chassis.")
	master.update_mech_readout()
	if(master.mech_readout_icon)
		TEST_FAIL("A deleted linked mech left a readout overlay behind.")
	mech_spell.linked_mech = null
	if(!isnull(master.get_linked_mech()))
		TEST_FAIL("A null linked mech was still reported as the current chassis.")
	master.update_mech_readout()
	mech_spell.linked_mech = saved_mech

	// Closing the master stops the timer and clears the overlay.
	master.toggle_open(2)
	if(!master.showing)
		TEST_FAIL("The master did not reopen for the close test.")
	master.action_readout_timer = addtimer(new /callback(master, nameof(master::update_action_readouts())), 10 * MECH_READOUT_UPDATE_INTERVAL, TIMER_STOPPABLE)
	master.update_mech_readout()
	master.toggle_open(1)
	if(master.showing)
		TEST_FAIL("toggle_open closed state did not close the master.")
	if(master.action_readout_timer != TIMER_ID_NULL)
		TEST_FAIL("Closing the master left the readout timer running.")
	if(master.mech_readout_icon)
		TEST_FAIL("Closing the master left the readout overlay behind.")

	// A timer callback arriving while hidden stops itself and cleans its overlay.
	master.action_readout_timer = addtimer(new /callback(master, nameof(master::update_action_readouts())), 10 * MECH_READOUT_UPDATE_INTERVAL, TIMER_STOPPABLE)
	master.update_action_readouts()
	if(master.action_readout_timer != TIMER_ID_NULL)
		TEST_FAIL("A hidden readout timer callback did not stop itself.")
	if(master.mech_readout_icon)
		TEST_FAIL("A hidden readout timer callback left its overlay.")

	// Destroy stops a running timer directly.
	master.toggle_open(2)
	master.action_readout_timer = addtimer(new /callback(master, nameof(master::update_action_readouts())), 10 * MECH_READOUT_UPDATE_INTERVAL, TIMER_STOPPABLE)
	master.update_mech_readout()
	var/obj/abstract/screen/spell/button = mech_spell.connected_button
	qdel(master)
	if(!QDELETED(master))
		TEST_FAIL("The mech master was not deleted.")
	else if(master.action_readout_timer != TIMER_ID_NULL)
		TEST_FAIL("Destroy left the readout timer running.")
	else if(master.mech_readout_icon)
		TEST_FAIL("Destroy left the readout overlay behind.")
	D.detach()
	if(button)
		qdel(button)
	M.Exited(pilot)

/datum/unit_test/mecha_action_readouts_scope/start()
	// Runtime surface: only the master health/battery readout remains.
	if(!isnull(text2path("/obj/abstract/screen/spell/mech_equipment")))
		TEST_FAIL("The discarded equipment screen-button type is still defined.")
	var/turf/T = get_test_centre()
	var/obj/item/mecha_parts/mecha_equipment/E = allocate(/obj/item/mecha_parts/mecha_equipment, T)
	var/obj/abstract/screen/movable/spell_master/mech/SM = allocate(/obj/abstract/screen/movable/spell_master/mech, T)
	var/spell/mech/MS = allocate(/spell/mech)
	if(!hascall(E, "is_ready") || hascall(E, "is_ready_pure"))
		TEST_FAIL("Equipment readiness is not back at BASE (is_ready exists, is_ready_pure does not).")
	if(hascall(SM, "create_spell_button") || hascall(SM, "on_holder_login") || !hascall(SM, "update_mech_readout") || !hascall(SM, "refresh_action_readout"))
		TEST_FAIL("The mech master proc surface does not match the health/battery-only scope.")
	if(hascall(MS, "is_readout_ready") || !hascall(MS, "cast_check"))
		TEST_FAIL("Mech spells still expose the discarded readout readiness helper.")

	// Source-level guard for discarded readout symbols; exact BASE equality is
	// checked separately with git diff, not by these substring checks.
	var/equipment_source = file2text("code/modules/mecha/equipment/mecha_equipment.dm")
	var/spell_source = file2text("code/modules/mecha/mecha_spells.dm")
	var/spell_code_source = file2text("code/modules/spells/spell_code.dm")
	var/screen_source = file2text("code/_onclick/hud/spell_screen_objects.dm")
	if(isnull(equipment_source) || isnull(spell_source) || isnull(spell_code_source) || isnull(screen_source))
		TEST_FAIL("Could not read the production sources for the scope regression check.")
		return
	if(findtext(equipment_source, "is_ready_pure") || findtext(equipment_source, "action_readout") || findtext(equipment_source, "is_readout_ready"))
		TEST_FAIL("Equipment production code still contains discarded readout/readiness additions.")
	if(findtext(spell_source, "is_readout_ready") || findtext(spell_source, "action_readout"))
		TEST_FAIL("Mech spell production code still contains discarded readout/readiness additions.")
	if(findtext(spell_code_source, "is_readout_ready"))
		TEST_FAIL("Spell code still contains the discarded readout helper.")
	if(!findtext(spell_code_source, "/spell/proc/check_charge(var/skipcharge, mob/user)"))
		TEST_FAIL("check_charge no longer has its BASE signature.")
	if(findtext(screen_source, "mech_equipment") || findtext(screen_source, "create_spell_button") || findtext(screen_source, "draw_selection_corner") || findtext(screen_source, "draw_bitmap_text") || findtext(screen_source, "clear_action_readout"))
		TEST_FAIL("The HUD screen code still contains discarded equipment-button readout machinery.")
