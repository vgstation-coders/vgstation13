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

/// The colour of one pixel as lowercase "#rrggbb", or null when it is transparent.
/proc/unit_test_mecha_hex(var/icon/probe, var/px, var/py)
	var/pixel = probe.GetPixel(px, py)
	if(!pixel)
		return null
	return lowertext(copytext(pixel, 1, 8))

/// Counts the pixels of one colour in one line column, from y=5 up to y=27.
/// Returns -1 when a pixel of that colour sits above one that is not (the fill has no holes).
/proc/unit_test_mecha_bar_fill(var/icon/probe, var/px, var/colour)
	var/count = 0
	var/gap = FALSE
	for(var/py in 5 to 27)
		if(unit_test_mecha_hex(probe, px, py) == colour)
			if(gap)
				return -1
			count++
		else
			gap = TRUE
	return count

/// Describes the first pixel of one gauge that is not what it should be, or null when the whole
/// gauge is exact. The gauge is a plate 4 px wide (x plate_x..plate_x+3, rows 4..28) in the plate
/// colour all round, with the 2 px wide line inside it (rows 5..27): the lowest filled_rows rows in
/// the fill colour and the rest in the track colour.
/proc/unit_test_mecha_gauge_break(var/icon/probe, var/plate_x, var/filled_rows, var/fill_colour)
	for(var/px in plate_x to plate_x + 3)
		for(var/py in 4 to 28)
			var/expected = "#575757"
			if(px == plate_x || px == plate_x + 3 || py == 4 || py == 28)
				expected = "#2e2e2e"
			else if(py - 4 <= filled_rows)
				expected = fill_colour
			var/actual = unit_test_mecha_hex(probe, px, py)
			if(actual != expected)
				return "[px],[py] (expected [expected], got [actual])"
	return null

/// Describes the first pixel of the battery gauge that is wrong for a missing cell, or null when it
/// is exact: the plate all round, and the line dashed red and plate colour on alternate rows with
/// red on the lowest row (row 5).
/proc/unit_test_mecha_dash_break(var/icon/probe)
	for(var/px in 28 to 31)
		for(var/py in 4 to 28)
			var/expected = "#2e2e2e"
			if(px >= 29 && px <= 30 && py >= 5 && py <= 27 && ((py - 4) % 2))
				expected = "#9f0000"
			var/actual = unit_test_mecha_hex(probe, px, py)
			if(actual != expected)
				return "[px],[py] (expected [expected], got [actual])"
	return null

/// The readout is drawn on a canvas that is 32x32 and transparent at every pixel.
/datum/unit_test/mecha_readout_canvas/start()
	var/icon/canvas = icon(MECH_READOUT_CANVAS_ICON, MECH_READOUT_CANVAS_STATE)
	if(canvas.Width() != WORLD_ICON_SIZE || canvas.Height() != WORLD_ICON_SIZE)
		TEST_FAIL("The readout canvas is [canvas.Width()]x[canvas.Height()], not [WORLD_ICON_SIZE]x[WORLD_ICON_SIZE].")
		return
	for(var/py in 1 to WORLD_ICON_SIZE)
		for(var/px in 1 to WORLD_ICON_SIZE)
			if(canvas.GetPixel(px, py))
				TEST_FAIL("The readout canvas is not transparent at [px],[py].")
				return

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
	M.cell.charge = M.cell.maxcharge
	master.update_mech_readout()
	var/icon/readout = master.mech_readout_icon
	if(isnull(readout))
		TEST_FAIL("The healthy mech produced no master readout icon.")
		return
	if(readout.Width() != WORLD_ICON_SIZE || readout.Height() != WORLD_ICON_SIZE)
		TEST_FAIL("The master readout is [readout.Width()]x[readout.Height()], not [WORLD_ICON_SIZE]x[WORLD_ICON_SIZE].")

	// Only two plates are drawn: x 2..5 (health) and x 28..31 (battery), rows 4..28.
	var/stray = unit_test_mecha_stray_pixel(readout, list(
		list(2, 4, 5, 28),
		list(28, 4, 31, 28),
	))
	if(stray)
		TEST_FAIL("The master readout drew a pixel outside its two plates at [stray].")
	// The sprite area between the plates (x 6..27) and the edge columns (x 1 and x 32) stay empty.
	for(var/py in 1 to WORLD_ICON_SIZE)
		for(var/px in 6 to 27)
			if(readout.GetPixel(px, py))
				TEST_FAIL("The master readout covered the sprite area at [px],[py].")
				break
		if(readout.GetPixel(1, py) || readout.GetPixel(WORLD_ICON_SIZE, py))
			TEST_FAIL("The master readout touched an edge column at row [py].")
			break

	// Full health: the plate (#2e2e2e) all round x 2..5 and rows 4..28, and the line x 3..4,
	// rows 5..27, filled with all 23 rows of green (#339900).
	var/gauge_break = unit_test_mecha_gauge_break(readout, 2, 23, "#339900")
	if(gauge_break)
		TEST_FAIL("The full health gauge is wrong at [gauge_break].")
	for(var/px in 3 to 4)
		if(unit_test_mecha_bar_fill(readout, px, "#339900") != 23)
			TEST_FAIL("The full health line is not 23 green rows at x=[px].")

	var/overlay_count = master.overlays.len
	master.update_mech_readout()
	if(master.overlays.len != overlay_count)
		TEST_FAIL("Repeated master refreshes accumulated readout overlays.")

	if(!unit_test_mecha_near(master.readout_integrity_percent(M), 100))
		TEST_FAIL("A healthy mech did not report 100% integrity.")
	if(!isnull(master.readout_integrity_percent(null)))
		TEST_FAIL("A missing chassis was reported as a numeric integrity value.")

	// 0%: the whole line is the track colour.
	M.health = -initial(M.health)
	if(master.readout_integrity_percent(M) != 0)
		TEST_FAIL("Negative mech health was not clamped to 0%.")
	master.update_mech_readout()
	readout = master.mech_readout_icon
	gauge_break = unit_test_mecha_gauge_break(readout, 2, 0, "#9f0000")
	if(gauge_break)
		TEST_FAIL("The empty health gauge is wrong at [gauge_break].")

	// 25%: critical red, filled from the bottom up (23 rows x 25% = 5.75, rounded down to 5 rows).
	M.health = initial(M.health) * 0.25
	if(!unit_test_mecha_near(master.readout_integrity_percent(M), 25))
		TEST_FAIL("25% health was not read as 25% integrity.")
	master.update_mech_readout()
	readout = master.mech_readout_icon
	gauge_break = unit_test_mecha_gauge_break(readout, 2, 5, "#9f0000")
	if(gauge_break)
		TEST_FAIL("The 25% health gauge (5 critical rows) is wrong at [gauge_break].")

	// 50%: warning colour, 23 rows x 50% = 11.5, rounded down to 11 rows. 26% is still warning.
	M.health = initial(M.health) * 0.5
	if(!unit_test_mecha_near(master.readout_integrity_percent(M), 50))
		TEST_FAIL("50% health was not read as 50% integrity.")
	master.update_mech_readout()
	gauge_break = unit_test_mecha_gauge_break(master.mech_readout_icon, 2, 11, "#cc6600")
	if(gauge_break)
		TEST_FAIL("The 50% health gauge (11 warning rows) is wrong at [gauge_break].")
	M.health = initial(M.health) * 0.26
	master.update_mech_readout()
	if(unit_test_mecha_hex(master.mech_readout_icon, 3, 5) != "#cc6600")
		TEST_FAIL("Just above the 25% critical threshold did not use the warning colour.")
	M.health = initial(M.health) * 0.51
	master.update_mech_readout()
	if(unit_test_mecha_hex(master.mech_readout_icon, 3, 5) != "#339900")
		TEST_FAIL("Above the 50% warning threshold did not return to green.")

	// Any non-zero health shows at least 1 row.
	M.health = initial(M.health) * 0.01
	if(master.readout_integrity_percent(M) < 1)
		TEST_FAIL("1% health was not read as a non-zero integrity.")
	master.update_mech_readout()
	gauge_break = unit_test_mecha_gauge_break(master.mech_readout_icon, 2, 1, "#9f0000")
	if(gauge_break)
		TEST_FAIL("A tiny non-zero health value does not show exactly 1 critical row ([gauge_break]).")

	// The exact percentage decides the colour and the last row, not a rounded one.
	// 152/300 is 50.67%, above the 50% warning limit, so it is green (rounded down it would be 50%).
	M.health = initial(M.health) * 152 / 300
	master.update_mech_readout()
	if(unit_test_mecha_hex(master.mech_readout_icon, 3, 5) != "#339900")
		TEST_FAIL("152/300 health (50.67%) is not green.")
	// 76/300 is 25.33%, above the 25% critical limit, so it is the warning colour.
	M.health = initial(M.health) * 76 / 300
	master.update_mech_readout()
	if(unit_test_mecha_hex(master.mech_readout_icon, 3, 5) != "#cc6600")
		TEST_FAIL("76/300 health (25.33%) is not the warning colour.")
	// 2/300 is 0.67%, which rounds to 0%, but any health at all still shows one critical row.
	M.health = initial(M.health) * 2 / 300
	if(!(master.readout_integrity_percent(M) > 0))
		TEST_FAIL("2/300 health was read as empty.")
	master.update_mech_readout()
	gauge_break = unit_test_mecha_gauge_break(master.mech_readout_icon, 2, 1, "#9f0000")
	if(gauge_break)
		TEST_FAIL("2/300 health does not show exactly one critical row ([gauge_break]).")

	M.health = initial(M.health) * 2
	if(!unit_test_mecha_near(master.readout_integrity_percent(M), 100))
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

	// Full: the plate x 28..31 and rows 4..28, the line x 29..30 with all 23 rows blue (#10679e).
	// It is smooth: there are no segments or gaps.
	M.health = initial(M.health)
	M.cell.charge = M.cell.maxcharge
	if(!unit_test_mecha_near(master.readout_cell_percent(M), 100))
		TEST_FAIL("A full installed cell did not read 100%.")
	master.update_mech_readout()
	var/icon/readout = master.mech_readout_icon
	if(isnull(readout))
		TEST_FAIL("The powered mech produced no master readout icon.")
		return
	var/gauge_break = unit_test_mecha_gauge_break(readout, 28, 23, "#10679e")
	if(gauge_break)
		TEST_FAIL("The full battery gauge is wrong at [gauge_break].")
	for(var/px in 29 to 30)
		if(unit_test_mecha_bar_fill(readout, px, "#10679e") != 23)
			TEST_FAIL("The full battery line is not 23 unbroken blue rows at x=[px].")
	if(readout.GetPixel(32, 16) || readout.GetPixel(27, 16))
		TEST_FAIL("The battery gauge spilled past its plate.")

	// The filled rows are 23 * charge ratio rounded down, and any charge lights at least one row:
	// 100 -> 23, 83.5 -> 19, 60 -> 13, 51 -> 11, 50 -> 11, 40 -> 9, 25 -> 5, 16.6 -> 3, 16 -> 3,
	// 15 -> 3, 1 -> 1, 0.5 -> 1. Above 50% is blue, 16..50% is warning, 15% and below is critical.
	var/list/cases = list(
		list(100, 23, "#10679e"),
		list(83.5, 19, "#10679e"),
		list(60, 13, "#10679e"),
		list(51, 11, "#10679e"),
		list(50, 11, "#cc6600"),
		list(40, 9, "#cc6600"),
		list(25, 5, "#cc6600"),
		list(16.6, 3, "#cc6600"),
		list(16, 3, "#cc6600"),
		list(15, 3, "#9f0000"),
		list(1, 1, "#9f0000"),
		list(0.5, 1, "#9f0000"),
	)
	for(var/list/case in cases)
		M.cell.charge = M.cell.maxcharge * case[1] / 100
		if(!unit_test_mecha_near(master.readout_cell_percent(M), case[1]))
			TEST_FAIL("A [case[1]]% cell read as [master.readout_cell_percent(M)]%.")
			continue
		master.update_mech_readout()
		gauge_break = unit_test_mecha_gauge_break(master.mech_readout_icon, 28, case[2], case[3])
		if(gauge_break)
			TEST_FAIL("A [case[1]]% cell is not [case[2]] rows of [case[3]]: wrong at [gauge_break].")

	// The exact charge decides the colour and the first row, not a rounded percentage.
	var/saved_maxcharge = M.cell.maxcharge
	M.cell.maxcharge = 30000
	// 1/30000 is 0.003%, which rounds to 0%, but any charge at all lights one critical row.
	M.cell.charge = 1
	if(!(master.readout_cell_percent(M) > 0))
		TEST_FAIL("A cell with 1/30000 charge was read as empty.")
	master.update_mech_readout()
	gauge_break = unit_test_mecha_gauge_break(master.mech_readout_icon, 28, 1, "#9f0000")
	if(gauge_break)
		TEST_FAIL("A cell with 1/30000 charge does not show one critical row ([gauge_break]).")
	// Exactly 15% is critical; 15.01% is the warning colour (rounded it would be critical).
	M.cell.charge = 4500
	master.update_mech_readout()
	gauge_break = unit_test_mecha_gauge_break(master.mech_readout_icon, 28, 3, "#9f0000")
	if(gauge_break)
		TEST_FAIL("A cell with exactly 15% charge is not 3 critical rows ([gauge_break]).")
	M.cell.charge = 4503
	master.update_mech_readout()
	gauge_break = unit_test_mecha_gauge_break(master.mech_readout_icon, 28, 3, "#cc6600")
	if(gauge_break)
		TEST_FAIL("A cell with 15.01% charge is not 3 warning rows ([gauge_break]).")
	// Exactly 50% is the warning colour; 50.01% is blue (rounded it would be warning).
	M.cell.charge = 15000
	master.update_mech_readout()
	gauge_break = unit_test_mecha_gauge_break(master.mech_readout_icon, 28, 11, "#cc6600")
	if(gauge_break)
		TEST_FAIL("A cell with exactly 50% charge is not 11 warning rows ([gauge_break]).")
	M.cell.charge = 15003
	master.update_mech_readout()
	gauge_break = unit_test_mecha_gauge_break(master.mech_readout_icon, 28, 11, "#10679e")
	if(gauge_break)
		TEST_FAIL("A cell with 50.01% charge is not 11 blue rows ([gauge_break]).")
	M.cell.maxcharge = saved_maxcharge

	// 0% is an installed empty cell: an empty track, and no red dashes.
	M.cell.charge = 0
	if(master.readout_cell_percent(M) != 0)
		TEST_FAIL("An installed empty cell did not read 0%.")
	master.update_mech_readout()
	gauge_break = unit_test_mecha_gauge_break(master.mech_readout_icon, 28, 0, "#9f0000")
	if(gauge_break)
		TEST_FAIL("An empty battery is not an empty track at [gauge_break].")

	// Missing cell: the line is dashed red and plate colour, starting with red on the lowest row.
	var/obj/item/weapon/cell/saved_cell = M.cell
	M.cell = null
	if(!isnull(master.readout_cell_percent(M)))
		TEST_FAIL("A missing cell was reported as a numeric charge value.")
	master.update_mech_readout()
	readout = master.mech_readout_icon
	var/dash_break = unit_test_mecha_dash_break(readout)
	if(dash_break)
		TEST_FAIL("The missing-cell battery gauge is wrong at [dash_break].")
	if(readout.GetPixel(27, 16) || readout.GetPixel(32, 16))
		TEST_FAIL("The missing-cell gauge reached the sprite area or the right edge.")
	gauge_break = unit_test_mecha_gauge_break(readout, 2, 23, "#339900")
	if(gauge_break)
		TEST_FAIL("The health gauge changed when the cell went missing ([gauge_break]).")

	// A deleted cell must show the same dashes without runtiming.
	var/obj/item/weapon/cell/deleted_cell = allocate(/obj/item/weapon/cell, T)
	M.cell = deleted_cell
	qdel(deleted_cell)
	if(!isnull(master.readout_cell_percent(M)))
		TEST_FAIL("A deleted cell was reported as a numeric charge value.")
	master.update_mech_readout()
	if(isnull(master.mech_readout_icon) || unit_test_mecha_dash_break(master.mech_readout_icon))
		TEST_FAIL("A deleted cell did not render the missing-cell dashes safely.")
	M.cell = saved_cell
	M.cell.charge = M.cell.maxcharge

	M.Exited(pilot)
	D.detach()

/datum/unit_test/mecha_master_readout_symmetry/start()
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

	// State 0 is full health and a full cell, state 1 is no health and an empty cell.
	// The left gauge (health) must be the mirror image of the right gauge (battery), x <-> 33 - x:
	// the same pixels drawn, the same plate colour, and (when empty) the same track colour.
	// The fill colours differ on purpose (green and blue).
	for(var/state in 0 to 1)
		M.health = state ? -initial(M.health) : initial(M.health)
		M.cell.charge = state ? 0 : M.cell.maxcharge
		master.update_mech_readout()
		var/icon/readout = master.mech_readout_icon
		if(isnull(readout))
			TEST_FAIL("The readout did not draw for symmetry state [state].")
			continue
		for(var/py in 1 to WORLD_ICON_SIZE)
			if(readout.GetPixel(1, py) || readout.GetPixel(WORLD_ICON_SIZE, py))
				TEST_FAIL("State [state]: an edge column pixel is drawn at row [py].")
			for(var/px in 1 to WORLD_ICON_SIZE / 2)
				var/left = unit_test_mecha_hex(readout, px, py)
				var/right = unit_test_mecha_hex(readout, WORLD_ICON_SIZE + 1 - px, py)
				if(isnull(left) != isnull(right))
					TEST_FAIL("State [state]: x=[px] and x=[WORLD_ICON_SIZE + 1 - px] differ in being drawn at row [py] ([left] vs [right]).")
					continue
				if(isnull(left))
					continue
				var/plate_pixel = (px == 2) || (px == 5) || (py == 4) || (py == 28)
				var/track_pixel = state && (px == 3 || px == 4) && (py >= 5 && py <= 27)
				if((plate_pixel || track_pixel) && left != right)
					TEST_FAIL("State [state]: x=[px] and x=[WORLD_ICON_SIZE + 1 - px] have different colours at row [py] ([left] vs [right]).")

	M.health = initial(M.health)
	M.cell.charge = M.cell.maxcharge
	M.Exited(pilot)
	D.detach()

/// The readout is only rebuilt when what it shows changes, and it comes back after the
/// module list is closed and opened again.
/datum/unit_test/mecha_master_readout_cache/start()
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
	M.health = initial(M.health)
	M.cell.charge = M.cell.maxcharge

	master.update_mech_readout()
	var/icon/first = master.mech_readout_icon
	var/overlay_count = master.overlays.len
	if(isnull(first))
		TEST_FAIL("The readout did not draw.")
		return

	// Nothing changed: the same icon is kept and no overlay is added.
	master.update_mech_readout()
	master.update_mech_readout()
	if(master.mech_readout_icon != first || master.overlays.len != overlay_count)
		TEST_FAIL("Refreshing an unchanged readout rebuilt it or changed the overlays.")

	// A change in the health gauge, the battery gauge, or a missing cell rebuilds it, once.
	M.health = initial(M.health) * 0.5
	master.update_mech_readout()
	var/icon/damaged = master.mech_readout_icon
	if(damaged == first || master.overlays.len != overlay_count)
		TEST_FAIL("Damage did not rebuild the readout, or the rebuild left an extra overlay.")
	master.update_mech_readout()
	if(master.mech_readout_icon != damaged)
		TEST_FAIL("An unchanged damaged readout was rebuilt.")
	M.cell.charge = M.cell.maxcharge * 0.4
	master.update_mech_readout()
	var/icon/drained = master.mech_readout_icon
	if(drained == damaged || master.overlays.len != overlay_count)
		TEST_FAIL("A drained battery did not rebuild the readout, or the rebuild left an extra overlay.")
	// A small charge change that fills the same number of rows in the same colour changes nothing
	// (40% and 40.1% are both 9 rows).
	M.cell.charge = M.cell.maxcharge * 0.401
	master.update_mech_readout()
	if(master.mech_readout_icon != drained)
		TEST_FAIL("A charge change that shows the same gauges rebuilt the readout.")
	var/obj/item/weapon/cell/saved_cell = M.cell
	M.cell = null
	master.update_mech_readout()
	var/icon/dashed = master.mech_readout_icon
	if(dashed == drained)
		TEST_FAIL("Losing the cell did not rebuild the readout.")
	M.cell = saved_cell

	// Reopening the module list clears the overlays and puts the same readout back, once.
	master.update_mech_readout()
	var/icon/before_toggle = master.mech_readout_icon
	var/count_before_toggle = master.overlays.len
	master.toggle_open(2)
	if(master.mech_readout_icon != before_toggle || master.overlays.len != count_before_toggle)
		TEST_FAIL("The readout did not stay, once, after the module list was reopened.")
	master.update_mech_readout()
	if(master.mech_readout_icon != before_toggle || master.overlays.len != count_before_toggle)
		TEST_FAIL("A redraw after reopening changed the readout or duplicated it.")

	M.health = initial(M.health)
	M.cell.charge = M.cell.maxcharge
	M.Exited(pilot)
	D.detach()

/// The tooltip of the Mech Modules master explains the two gauges with the exact percentages they
/// draw, written as whole numbers. Without a mech or for anyone but the pilot it is the normal one.
/datum/unit_test/mecha_master_readout_tooltip/start()
	var/turf/T = get_test_centre()
	var/obj/mecha/working/ripley/mk2/M = allocate(/obj/mecha/working/ripley/mk2, T)
	var/mob/living/carbon/human/pilot = allocate(/mob/living/carbon/human, T)
	var/mob/living/carbon/human/bystander = allocate(/mob/living/carbon/human, T)
	M.occupant = pilot
	var/obj/item/mecha_parts/mecha_equipment/tool/drill/D = allocate(/obj/item/mecha_parts/mecha_equipment/tool/drill, M)
	var/obj/abstract/screen/movable/spell_master/mech/master
	for(var/obj/abstract/screen/movable/spell_master/mech/candidate in pilot.spell_masters)
		master = candidate
	if(!master)
		TEST_FAIL("Attaching mech equipment did not register the Mech Modules master.")
		return
	var/hint = "<br>Click and drag while closed to move this around the screen"
	M.cell.maxcharge = 30000

	// Full health and a full cell.
	M.health = initial(M.health)
	M.cell.charge = M.cell.maxcharge
	var/expected = "Left bar: integrity 100%<br>Right bar: power 100%[hint]"
	if(master.mech_readout_tooltip(pilot) != expected)
		TEST_FAIL("The full tooltip is [master.mech_readout_tooltip(pilot)], not [expected].")
	if(master.name != "Mech Modules")
		TEST_FAIL("The master is called [master.name], not Mech Modules.")

	// 60% health and 60% charge.
	M.health = initial(M.health) * 0.6
	M.cell.charge = M.cell.maxcharge * 0.6
	expected = "Left bar: integrity 60%<br>Right bar: power 60%[hint]"
	if(master.mech_readout_tooltip(pilot) != expected)
		TEST_FAIL("The 60/60 tooltip is [master.mech_readout_tooltip(pilot)], not [expected].")

	// A charge that draws one row must not read 0%, and a value just below full must not read 100%.
	M.cell.charge = M.cell.maxcharge * 0.005
	M.health = initial(M.health) * 0.996
	expected = "Left bar: integrity 99%<br>Right bar: power 1%[hint]"
	if(master.mech_readout_tooltip(pilot) != expected)
		TEST_FAIL("The 99.6% health and 0.5% charge tooltip is [master.mech_readout_tooltip(pilot)], not [expected].")
	M.cell.charge = M.cell.maxcharge * 0.996
	M.health = initial(M.health) * 0.005
	expected = "Left bar: integrity 1%<br>Right bar: power 99%[hint]"
	if(master.mech_readout_tooltip(pilot) != expected)
		TEST_FAIL("The 0.5% health and 99.6% charge tooltip is [master.mech_readout_tooltip(pilot)], not [expected].")
	// Rounded to the nearest whole number in between (60.7 to 61, 59.4 to 59), and an empty cell or a wrecked chassis reads 0%.
	M.health = initial(M.health) * 0.607
	M.cell.charge = M.cell.maxcharge * 0.594
	expected = "Left bar: integrity 61%<br>Right bar: power 59%[hint]"
	if(master.mech_readout_tooltip(pilot) != expected)
		TEST_FAIL("The 60.7% health and 59.4% charge tooltip is [master.mech_readout_tooltip(pilot)], not [expected].")
	M.health = -initial(M.health)
	M.cell.charge = 0
	expected = "Left bar: integrity 0%<br>Right bar: power 0%[hint]"
	if(master.mech_readout_tooltip(pilot) != expected)
		TEST_FAIL("The empty tooltip is [master.mech_readout_tooltip(pilot)], not [expected].")
	M.health = initial(M.health)

	// No cell, and a deleted cell.
	var/obj/item/weapon/cell/saved_cell = M.cell
	M.cell = null
	expected = "Left bar: integrity 100%<br>Right bar: no power cell[hint]"
	if(master.mech_readout_tooltip(pilot) != expected)
		TEST_FAIL("The no-cell tooltip is [master.mech_readout_tooltip(pilot)], not [expected].")
	var/obj/item/weapon/cell/deleted_cell = allocate(/obj/item/weapon/cell, T)
	M.cell = deleted_cell
	qdel(deleted_cell)
	if(master.mech_readout_tooltip(pilot) != expected)
		TEST_FAIL("The deleted-cell tooltip is [master.mech_readout_tooltip(pilot)], not [expected].")
	M.cell = saved_cell
	M.cell.charge = M.cell.maxcharge

	// Not the pilot, or no mech: the normal tooltip is used (the proc gives nothing).
	if(!isnull(master.mech_readout_tooltip(bystander)) || !isnull(master.mech_readout_tooltip(null)))
		TEST_FAIL("A viewer who is not the pilot got the readout tooltip.")
	var/spell/mech/mech_spell = D.linked_spell
	var/obj/mecha/saved_mech = mech_spell.linked_mech
	mech_spell.linked_mech = null
	if(!isnull(master.mech_readout_tooltip(pilot)))
		TEST_FAIL("A master with no linked mech gave the readout tooltip.")
	mech_spell.linked_mech = saved_mech
	M.occupant = null
	if(!isnull(master.mech_readout_tooltip(pilot)))
		TEST_FAIL("A mech without a pilot gave the readout tooltip.")
	M.occupant = pilot

	// Only the mech master has the readout tooltip; other spell masters keep theirs.
	var/obj/abstract/screen/movable/spell_master/genetic/other = new /obj/abstract/screen/movable/spell_master/genetic()
	if(hascall(other, "mech_readout_tooltip") || !hascall(master, "mech_readout_tooltip"))
		TEST_FAIL("The readout tooltip is not limited to the Mech Modules master.")
	qdel(other)

	M.cell.maxcharge = initial(M.cell.maxcharge)
	M.Exited(pilot)
	D.detach()

/// The gauges stay on the Mech Modules master whether the module list is open or closed, with one
/// copy of the readout and of the button icon however often it is toggled, and they go away when
/// the pilot leaves the mech.
/datum/unit_test/mecha_master_readout_closed/start()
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
	master.update_mech_readout()
	var/icon/readout = master.mech_readout_icon
	if(!readout)
		TEST_FAIL("The readout did not draw.")
		return

	// Open and closed, in every order, including the forced states login uses. The button icon and the
	// readout are each on the master once, with the readout on top of the icon.
	for(var/state in list(1, 1, 2, 2, 1, 2, 1, 1, 0, 0, 1))
		master.toggle_open(state)
		if(master.mech_readout_icon != readout || master.overlays.len != 2)
			TEST_FAIL("After toggle_open([state]) (open=[master.showing]) the master has [master.overlays.len] overlays instead of the button icon and one readout.")
		else
			// The button icon is the first overlay (it carries the open or closed state) and the readout is
			// the last, so it draws on top.
			var/image/first = master.overlays[1]
			var/image/last = master.overlays[master.overlays.len]
			if(first.icon_state != (master.showing ? master.open_state : master.closed_state) || last.icon_state == first.icon_state)
				TEST_FAIL("After toggle_open([state]) the button icon is not the first overlay, or the readout is not the last (first is [first.icon_state], last is [last.icon_state]).")
	if(master.showing)
		TEST_FAIL("The master should end closed.")

	// Reconnect: the game closes the master twice and it stays closed, with the gauges on it.
	master.toggle_open(1)
	master.toggle_open(1)
	if(master.showing || master.overlays.len != 2 || master.mech_readout_icon != readout)
		TEST_FAIL("After the reconnect closes the master it does not show the gauges.")

	// Changed values are redrawn onto the closed master, still as a single readout.
	M.health = initial(M.health) * 0.25
	master.update_mech_readout()
	if(master.mech_readout_icon == readout || master.overlays.len != 2)
		TEST_FAIL("A change was not redrawn onto the closed master as a single readout.")
	M.health = initial(M.health)

	// The pilot leaves: the gauges and the timer go away.
	master.action_readout_timer = addtimer(new /callback(master, nameof(master::update_action_readouts())), 10 * MECH_READOUT_UPDATE_INTERVAL, TIMER_STOPPABLE)
	pilot.forceMove(M) // so that leaving the mech really is an exit for the pilot
	M.occupant = pilot
	M.go_out(get_step(T, SOUTH))
	if(M.occupant)
		TEST_FAIL("The pilot did not leave the mech.")
	else if(master.mech_readout_icon || master.action_readout_timer != TIMER_ID_NULL)
		TEST_FAIL("Leaving the mech left the gauges or the timer behind.")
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

	// Unit tests have no logged-in player, and the readout timer starts whenever the pilot has the
	// master button on screen, open or closed. So this checks the no-player case; the real
	// login and logout path is not exercised here.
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

	// On login the game only closes every module list with toggle_open(1). The readout
	// must stay closed after that instead of reopening just to keep its timer.
	// The gauges stay on the closed master, so the readout is still there afterwards.
	master.toggle_open(2)
	if(!master.showing)
		TEST_FAIL("The master did not reopen before the close check.")
	master.update_mech_readout()
	master.toggle_open(1)
	if(master.showing)
		TEST_FAIL("Closing the master on reconnect did not leave it closed.")
	if(master.action_readout_timer != TIMER_ID_NULL)
		TEST_FAIL("The readout timer started on reconnect without a client.")
	if(!master.mech_readout_icon || master.overlays.len != 2)
		TEST_FAIL("Closing the master on reconnect did not leave the readout on the button.")

	// An empty or deleted chassis clears the readout and does not cause errors.
	master.toggle_open(2)
	master.update_mech_readout()
	if(!master.mech_readout_icon)
		TEST_FAIL("The readout did not draw before the empty-chassis check.")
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

	// Closing the master keeps the timer and the readout.
	master.toggle_open(2)
	if(!master.showing)
		TEST_FAIL("The master did not reopen for the close test.")
	master.action_readout_timer = addtimer(new /callback(master, nameof(master::update_action_readouts())), 10 * MECH_READOUT_UPDATE_INTERVAL, TIMER_STOPPABLE)
	master.update_mech_readout()
	var/closed_timer = master.action_readout_timer
	master.toggle_open(1)
	if(master.showing)
		TEST_FAIL("toggle_open closed state did not close the master.")
	if(master.action_readout_timer != closed_timer)
		TEST_FAIL("Closing the master stopped or replaced the readout timer.")
	if(!master.mech_readout_icon || master.overlays.len != 2)
		TEST_FAIL("Closing the master removed the readout from the button.")
	deltimer(master.action_readout_timer)
	master.action_readout_timer = TIMER_ID_NULL

	// A timer callback arriving without a client stops itself and cleans its overlay.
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

/// Forces a full redraw of every button on the master (which a pilot's Life tick does not do),
/// then returns the button's icon_state and its number of overlays.
/proc/unit_test_mecha_button_state(var/obj/abstract/screen/spell/button)
	button.spellmaster.update_spells(TRUE)
	return list(button.icon_state, button.overlays.len)

/// Redraws the buttons the way a pilot's Life tick does: a plain refresh with icon updates on,
/// which skips a button when nothing it shows has changed. Returns the button's icon_state and
/// its number of overlays.
/proc/unit_test_mecha_button_life_state(var/obj/abstract/screen/spell/button)
	button.handle_icon_updates = TRUE
	button.spellmaster.update_spells(FALSE)
	return list(button.icon_state, button.overlays.len)

/// TRUE when two cooldown values are equal apart from the float error of world.time.
/proc/unit_test_mecha_near(var/a, var/b)
	return abs(a - b) < 0.05

/// Moves a module type's cooldown deadline so that exactly this many deciseconds remain.
/proc/unit_test_mecha_set_remaining(var/obj/mecha/chassis, var/obj/item/mecha_parts/mecha_equipment/module, var/remaining)
	chassis.equipment_cooldowns["[module.type]"] = world.time + remaining

/// A module's button shows its timed cooldown: the base icon with a fill that follows the
/// chassis cooldown deadline, then the ready icon again.
/datum/unit_test/mecha_equipment_button_cooldown/start()
	var/turf/T = get_test_centre()
	var/obj/mecha/working/ripley/mk2/M = allocate(/obj/mecha/working/ripley/mk2, T)
	var/mob/living/carbon/human/pilot = allocate(/mob/living/carbon/human, T)
	M.occupant = pilot
	var/obj/item/mecha_parts/mecha_equipment/E = allocate(/obj/item/mecha_parts/mecha_equipment, M)
	var/spell/mech/S = E.linked_spell
	if(!S || !S.connected_button)
		TEST_FAIL("The module has no linked spell button.")
		return
	var/obj/abstract/screen/spell/button = S.connected_button
	E.equip_cooldown = 40

	// Ready: ready icon, no fill, and a click is allowed.
	var/list/ready_state = unit_test_mecha_button_state(button)
	if(ready_state[1] != "mech_spell_ready" || !unit_test_mecha_near(S.charge_counter, 0) || !unit_test_mecha_near(S.charge_cooldown_max, 0))
		TEST_FAIL("A module that has not fired does not show a ready button.")
	var/ready_overlays = ready_state[2]
	if(!S.cast_check(0, pilot))
		TEST_FAIL("A ready module button refused a click.")

	// Start: the base icon with an empty fill, and the delay from start_cooldown().
	E.start_cooldown()
	var/list/start_state = unit_test_mecha_button_state(button)
	if(!unit_test_mecha_near(S.charge_cooldown_max, 40) || !unit_test_mecha_near(S.charge_counter, 0))
		TEST_FAIL("A module that just fired shows [S.charge_counter] of [S.charge_cooldown_max], not 0 of 40.")
	if(start_state[1] != "mech_spell_base" || start_state[2] != ready_overlays)
		TEST_FAIL("A module that just fired does not show the empty base button ([start_state[1]], [start_state[2]] overlays).")
	if(!S.cast_check(0, pilot))
		TEST_FAIL("A cooling module button refused a click.")

	// Partway: the fill is the elapsed part of the cooldown. Clicking does not change it.
	unit_test_mecha_set_remaining(M, E, 30)
	var/list/quarter_state = unit_test_mecha_button_state(button)
	if(!unit_test_mecha_near(S.charge_counter, 10) || !unit_test_mecha_near(S.charge_cooldown_max, 40))
		TEST_FAIL("A quarter of the way through, the button shows [S.charge_counter] of [S.charge_cooldown_max], not 10 of 40.")
	if(quarter_state[1] != "mech_spell_base" || quarter_state[2] != ready_overlays + 1)
		TEST_FAIL("A quarter of the way through, the button does not show the base icon with a partial fill ([quarter_state[1]], [quarter_state[2]] overlays).")
	// Read straight after the cast, before anything recalculates the fill.
	S.take_charge(pilot, 0)
	if(!unit_test_mecha_near(S.charge_counter, 10) || !unit_test_mecha_near(S.charge_cooldown_max, 40))
		TEST_FAIL("Casting a cooling button reset its fill to [S.charge_counter] of [S.charge_cooldown_max].")
	unit_test_mecha_button_state(button)
	if(!unit_test_mecha_near(S.charge_counter, 10) || !unit_test_mecha_near(S.charge_cooldown_max, 40))
		TEST_FAIL("Casting a cooling button changed its fill to [S.charge_counter] of [S.charge_cooldown_max].")
	unit_test_mecha_set_remaining(M, E, 10)
	unit_test_mecha_button_state(button)
	if(!unit_test_mecha_near(S.charge_counter, 30))
		TEST_FAIL("Three quarters of the way through, the button shows [S.charge_counter] of 40, not 30.")

	// Cooldown over: ready icon, no fill, no leftover overlay.
	unit_test_mecha_set_remaining(M, E, 0)
	var/list/done_state = unit_test_mecha_button_state(button)
	if(done_state[1] != "mech_spell_ready" || done_state[2] != ready_overlays || !unit_test_mecha_near(S.charge_counter, 0) || !unit_test_mecha_near(S.charge_cooldown_max, 0))
		TEST_FAIL("After its cooldown the button is not back to the plain ready state ([done_state[1]], [done_state[2]] overlays, [S.charge_counter] of [S.charge_cooldown_max]).")

	// The scheduled refresh alone (no redraw from outside) puts the button back to ready.
	E.equip_cooldown = 20
	E.start_cooldown()
	sleep(30)
	if(button.icon_state != "mech_spell_ready")
		TEST_FAIL("The scheduled refresh did not return the button to ready after the delay.")
	E.equip_cooldown = 40

	// A longer second shot restarts the fill from empty against the new, longer delay.
	E.start_cooldown()
	unit_test_mecha_set_remaining(M, E, 15)
	unit_test_mecha_button_state(button)
	if(!unit_test_mecha_near(S.charge_counter, 25))
		TEST_FAIL("Before the second shot the button shows [S.charge_counter] of 40, not 25.")
	E.start_cooldown(2)
	unit_test_mecha_button_state(button)
	if(!unit_test_mecha_near(S.charge_cooldown_max, 80) || !unit_test_mecha_near(S.charge_counter, 0))
		TEST_FAIL("An extended cooldown shows [S.charge_counter] of [S.charge_cooldown_max], not 0 of 80.")
	unit_test_mecha_set_remaining(M, E, 60)
	unit_test_mecha_button_state(button)
	if(!unit_test_mecha_near(S.charge_counter, 20))
		TEST_FAIL("A quarter of the way through an extended cooldown the button shows [S.charge_counter] of 80, not 20.")

	// Made ready early: the button shows ready at once.
	E.set_ready_state(1)
	var/list/early_state = unit_test_mecha_button_state(button)
	if(early_state[1] != "mech_spell_ready" || early_state[2] != ready_overlays || !unit_test_mecha_near(S.charge_counter, 0))
		TEST_FAIL("set_ready_state(1) during a cooldown did not show a ready button.")

	// Made ready early, then fired again at once: the fill follows the new cooldown exactly.
	E.start_cooldown()
	if(!unit_test_mecha_near(S.charge_cooldown_max, 40) || !unit_test_mecha_near(S.charge_counter, 0))
		TEST_FAIL("Firing again right after an early ready shows [S.charge_counter] of [S.charge_cooldown_max], not 0 of 40.")
	unit_test_mecha_set_remaining(M, E, 10)
	unit_test_mecha_button_state(button)
	if(!unit_test_mecha_near(S.charge_counter, 30) || !unit_test_mecha_near(S.charge_cooldown_max, 40))
		TEST_FAIL("After an early ready and a new shot the fill is [S.charge_counter] of [S.charge_cooldown_max], not 30 of 40.")
	unit_test_mecha_set_remaining(M, E, 0)
	E.is_ready()
	if(unit_test_mecha_button_state(button)[1] != "mech_spell_ready")
		TEST_FAIL("The button did not return to ready after the second cooldown.")

	M.Exited(pilot)

/// A module that is not ready and has no timed cooldown is busy: the empty base icon, with
/// nothing counting. A timed cooldown takes over from it, whichever call came first.
/datum/unit_test/mecha_equipment_button_busy/start()
	var/turf/T = get_test_centre()
	var/obj/mecha/working/ripley/mk2/M = allocate(/obj/mecha/working/ripley/mk2, T)
	var/mob/living/carbon/human/pilot = allocate(/mob/living/carbon/human, T)
	M.occupant = pilot
	var/obj/item/mecha_parts/mecha_equipment/E = allocate(/obj/item/mecha_parts/mecha_equipment, M)
	var/spell/mech/S = E.linked_spell
	if(!S || !S.connected_button)
		TEST_FAIL("The module has no linked spell button.")
		return
	var/obj/abstract/screen/spell/button = S.connected_button
	E.equip_cooldown = 40
	var/ready_overlays = unit_test_mecha_button_state(button)[2]

	// Busy with no cooldown: the empty base icon, and it stays empty.
	E.set_ready_state(0)
	var/list/busy_state = unit_test_mecha_button_state(button)
	if(busy_state[1] != "mech_spell_base" || busy_state[2] != ready_overlays || !unit_test_mecha_near(S.charge_counter, 0))
		TEST_FAIL("A busy module does not show the empty base button ([busy_state[1]], [busy_state[2]] overlays, counter [S.charge_counter]).")
	if(!S.cast_check(0, pilot))
		TEST_FAIL("A busy module button refused a click.")
	// The tooltip says busy and does not invent a cooldown time.
	var/busy_tip = S.generate_tooltip()
	if(findtext(busy_tip, "Cooldown") || !findtext(busy_tip, "Busy"))
		TEST_FAIL("The tooltip of a busy module is [busy_tip], not one that says busy with no cooldown time.")
	sleep(10)
	var/list/later_state = unit_test_mecha_button_state(button)
	if(later_state[1] != "mech_spell_base" || later_state[2] != ready_overlays || !unit_test_mecha_near(S.charge_counter, 0))
		TEST_FAIL("A busy module button changed while nothing happened ([later_state[1]], [later_state[2]] overlays, counter [S.charge_counter]).")

	// Ready again: the ready icon.
	E.set_ready_state(1)
	if(unit_test_mecha_button_state(button)[1] != "mech_spell_ready")
		TEST_FAIL("A busy module made ready did not show the ready button.")

	// Busy first, then a timed cooldown: the fill takes over, then ready.
	E.set_ready_state(0)
	E.start_cooldown()
	unit_test_mecha_set_remaining(M, E, 30)
	var/list/fill_state = unit_test_mecha_button_state(button)
	var/timed_tip = S.generate_tooltip()
	if(!findtext(timed_tip, "Cooldown: 4 second") || findtext(timed_tip, "Busy"))
		TEST_FAIL("The tooltip of a module with a timed cooldown is [timed_tip], not one with its 4 second cooldown.")
	if(!unit_test_mecha_near(S.charge_counter, 10) || !unit_test_mecha_near(S.charge_cooldown_max, 40) || fill_state[2] != ready_overlays + 1)
		TEST_FAIL("A timed cooldown after busy shows [S.charge_counter] of [S.charge_cooldown_max] ([fill_state[2]] overlays), not a 10 of 40 fill.")
	unit_test_mecha_set_remaining(M, E, 0)
	E.is_ready()
	if(unit_test_mecha_button_state(button)[1] != "mech_spell_ready")
		TEST_FAIL("The button did not return to ready after busy and a timed cooldown.")

	// A timed cooldown first, then busy: the fill keeps following the cooldown.
	E.start_cooldown()
	E.set_ready_state(0)
	unit_test_mecha_set_remaining(M, E, 20)
	var/list/both_state = unit_test_mecha_button_state(button)
	if(!unit_test_mecha_near(S.charge_counter, 20) || !unit_test_mecha_near(S.charge_cooldown_max, 40) || both_state[2] != ready_overlays + 1)
		TEST_FAIL("Busy during a timed cooldown shows [S.charge_counter] of [S.charge_cooldown_max] ([both_state[2]] overlays), not a 20 of 40 fill.")

	// Ready at the end of the cooldown and busy again right away (a module that fills up
	// after its cooldown): the empty base icon, not a fill.
	unit_test_mecha_set_remaining(M, E, 0)
	E.set_ready_state(1)
	E.set_ready_state(0)
	var/list/after_state = unit_test_mecha_button_state(button)
	if(after_state[1] != "mech_spell_base" || after_state[2] != ready_overlays || !unit_test_mecha_near(S.charge_counter, 0))
		TEST_FAIL("Busy right after a cooldown does not show the empty base button ([after_state[1]], [after_state[2]] overlays, counter [S.charge_counter]).")
	E.set_ready_state(1)

	M.Exited(pilot)

/// Modules of the same type share the chassis cooldown, so they all show it and all end ready.
/// A module of another type is not affected.
/datum/unit_test/mecha_equipment_button_same_type/start()
	var/turf/T = get_test_centre()
	var/obj/mecha/working/ripley/mk2/M = allocate(/obj/mecha/working/ripley/mk2, T)
	var/mob/living/carbon/human/pilot = allocate(/mob/living/carbon/human, T)
	M.occupant = pilot
	var/obj/item/mecha_parts/mecha_equipment/first = allocate(/obj/item/mecha_parts/mecha_equipment, M)
	var/obj/item/mecha_parts/mecha_equipment/second = allocate(/obj/item/mecha_parts/mecha_equipment, M)
	var/obj/item/mecha_parts/mecha_equipment/tool/drill/other = allocate(/obj/item/mecha_parts/mecha_equipment/tool/drill, M)
	if(!first.linked_spell?.connected_button || !second.linked_spell?.connected_button || !other.linked_spell?.connected_button)
		TEST_FAIL("A module has no linked spell button.")
		return
	var/obj/abstract/screen/spell/first_button = first.linked_spell.connected_button
	var/obj/abstract/screen/spell/second_button = second.linked_spell.connected_button
	var/obj/abstract/screen/spell/other_button = other.linked_spell.connected_button
	first.equip_cooldown = 40
	second.equip_cooldown = 40
	var/ready_overlays = unit_test_mecha_button_state(first_button)[2]

	first.start_cooldown()
	unit_test_mecha_set_remaining(M, first, 30)
	unit_test_mecha_button_state(first_button)
	for(var/spell/mech/S in list(first.linked_spell, second.linked_spell))
		if(!unit_test_mecha_near(S.charge_counter, 10) || !unit_test_mecha_near(S.charge_cooldown_max, 40) || S.connected_button.overlays.len != ready_overlays + 1)
			TEST_FAIL("A module of the firing type shows [S.charge_counter] of [S.charge_cooldown_max], not a 10 of 40 fill.")
	if(other_button.icon_state != "mech_spell_ready" || !unit_test_mecha_near(other.linked_spell.charge_counter, 0) || !unit_test_mecha_near(other.linked_spell.charge_cooldown_max, 0))
		TEST_FAIL("A module of another type changed while a different type was cooling.")

	// A module of the same type attached mid-cooldown shows the same fill as the others: 10 of 40.
	var/obj/item/mecha_parts/mecha_equipment/third = allocate(/obj/item/mecha_parts/mecha_equipment, M)
	var/spell/mech/third_spell = third.linked_spell
	if(!third_spell?.connected_button)
		TEST_FAIL("The late module has no linked spell button.")
		return
	unit_test_mecha_button_state(third_spell.connected_button)
	if(third_spell.connected_button.icon_state != "mech_spell_base" || !unit_test_mecha_near(third_spell.charge_cooldown_max, 40) || !unit_test_mecha_near(third_spell.charge_counter, 10) || third_spell.connected_button.overlays.len != ready_overlays + 1)
		TEST_FAIL("A module attached mid-cooldown shows [third_spell.charge_counter] of [third_spell.charge_cooldown_max], not the same 10 of 40 fill as the others.")

	// When the chassis ends the cooldown of the type it puts every module of the type back to
	// ready together, with no other redraw. The deadline is moved to just before that runs, and the
	// real timer is cancelled first so the test calls the end of the cooldown by hand only once.
	var/type_key = "[first.type]"
	if(unit_test_mecha_pending_cooldown_timers(M) != 1)
		TEST_FAIL("A cooldown shared by three modules has [unit_test_mecha_pending_cooldown_timers(M)] timers, not one.")
	deltimer(M.equipment_cooldown_timers[type_key])
	unit_test_mecha_set_remaining(M, first, 0)
	M.finish_equipment_cooldown(first.type)
	if(unit_test_mecha_pending_cooldown_timers(M))
		TEST_FAIL("A timer was left behind after the cooldown was ended by hand.")
	for(var/obj/abstract/screen/spell/button in list(first_button, second_button, third_spell.connected_button))
		if(button.icon_state != "mech_spell_ready" || button.overlays.len != ready_overlays)
			TEST_FAIL("A module of the firing type did not end ready with the refresh ([button.icon_state], [button.overlays.len] overlays).")
	if(other_button.icon_state != "mech_spell_ready")
		TEST_FAIL("A module of another type was not ready after the refresh.")

	// The same with the real timer: one pending timer for the next cooldown, and none once it ran.
	first.equip_cooldown = 20
	first.start_cooldown()
	if(unit_test_mecha_pending_cooldown_timers(M) != 1)
		TEST_FAIL("The next cooldown has [unit_test_mecha_pending_cooldown_timers(M)] timers, not one.")
	sleep(30)
	if(unit_test_mecha_pending_cooldown_timers(M))
		TEST_FAIL("A timer was left behind after the real delay.")
	for(var/obj/abstract/screen/spell/button in list(first_button, second_button, third_spell.connected_button))
		if(button.icon_state != "mech_spell_ready")
			TEST_FAIL("A module of the firing type was not ready after the real delay.")
	M.Exited(pilot)

/// A module detached in the middle of its cooldown takes its button with it; the other modules
/// of its type keep showing the cooldown.
/datum/unit_test/mecha_equipment_button_cooldown_detach/start()
	var/turf/T = get_test_centre()
	var/obj/mecha/working/ripley/mk2/M = allocate(/obj/mecha/working/ripley/mk2, T)
	var/mob/living/carbon/human/pilot = allocate(/mob/living/carbon/human, T)
	M.occupant = pilot
	var/obj/item/mecha_parts/mecha_equipment/E = allocate(/obj/item/mecha_parts/mecha_equipment, M)
	var/obj/item/mecha_parts/mecha_equipment/sibling = allocate(/obj/item/mecha_parts/mecha_equipment, M)
	var/spell/mech/S = E.linked_spell
	var/spell/mech/sibling_spell = sibling.linked_spell
	if(!S || !sibling_spell)
		TEST_FAIL("A module has no linked spell.")
		return
	E.equip_cooldown = 40
	E.start_cooldown()
	unit_test_mecha_set_remaining(M, E, 30)
	E.detach()
	if(!QDELETED(S) || !isnull(E.linked_spell))
		TEST_FAIL("Detaching a cooling module did not delete its spell.")
	unit_test_mecha_button_life_state(sibling_spell.connected_button)
	if(!unit_test_mecha_near(sibling_spell.charge_counter, 10) || !unit_test_mecha_near(sibling_spell.charge_cooldown_max, 40))
		TEST_FAIL("A same-type module shows [sibling_spell.charge_counter] of [sibling_spell.charge_cooldown_max] after the other was detached, not 10 of 40.")
	// Calling refresh_ready_state() on the detached module is harmless: it has no chassis, so it does nothing.
	E.refresh_ready_state()
	unit_test_mecha_set_remaining(M, sibling, 0)
	if(unit_test_mecha_button_life_state(sibling_spell.connected_button)[1] != "mech_spell_ready")
		TEST_FAIL("A same-type module did not end ready once the cooldown was over.")
	M.Exited(pilot)

/// Number of cooldown timers still pending for a chassis.
/proc/unit_test_mecha_pending_cooldown_timers(var/obj/mecha/chassis)
	var/count = 0
	for(var/id in SStimer.timer_id_dict)
		var/datum/timedevent/pending = SStimer.timer_id_dict[id]
		if(pending && !pending.spent && pending.callBack?.thing_to_call == chassis && findtext("[pending.callBack.proc_to_call]", "finish_equipment_cooldown"))
			count++
	return count

/// The chassis forgets the length of a cooldown when it ends, even when no module of the type is
/// left; a cooldown that was extended keeps its new length until its new end; and removing and
/// attaching modules over and over does not add timers.
/datum/unit_test/mecha_equipment_cooldown_lifecycle/start()
	var/turf/T = get_test_centre()
	var/obj/mecha/working/ripley/mk2/M = allocate(/obj/mecha/working/ripley/mk2, T)
	var/mob/living/carbon/human/pilot = allocate(/mob/living/carbon/human, T)
	M.occupant = pilot
	var/obj/item/mecha_parts/mecha_equipment/first = allocate(/obj/item/mecha_parts/mecha_equipment, M)
	var/obj/item/mecha_parts/mecha_equipment/second = allocate(/obj/item/mecha_parts/mecha_equipment, M)
	if(!first.linked_spell?.connected_button || !second.linked_spell?.connected_button)
		TEST_FAIL("A module has no linked spell button.")
		return
	var/key = "[first.type]"
	first.equip_cooldown = 10
	second.equip_cooldown = 10
	var/obj/abstract/screen/spell/first_button = first.linked_spell.connected_button
	var/obj/abstract/screen/spell/second_button = second.linked_spell.connected_button

	// A normal cooldown: its length is kept while it runs and forgotten when it ends.
	first.start_cooldown()
	if(M.get_equipment_cooldown_length(first.type) != 10 || unit_test_mecha_pending_cooldown_timers(M) != 1)
		TEST_FAIL("A running cooldown does not have exactly one timer and its length ([M.get_equipment_cooldown_length(first.type)], [unit_test_mecha_pending_cooldown_timers(M)] timers).")
	sleep(10 + MECHA_COOLDOWN_REFRESH_GRACE + 3)
	if(key in M.equipment_cooldown_lengths)
		TEST_FAIL("The length of an expired cooldown was kept.")
	if(M.equipment_cooldown_timers.len || unit_test_mecha_pending_cooldown_timers(M))
		TEST_FAIL("An expired cooldown left a timer behind.")
	// The module that fired is ready again straight after the timer, before anything else asks
	// whether it is ready, and it can fire again.
	if(!first.equip_ready || first.cooldown_active)
		TEST_FAIL("The module that fired was not made ready by the end of its cooldown (ready [first.equip_ready], cooling [first.cooldown_active]).")
	if(!first.action_checks(T))
		TEST_FAIL("The module that fired cannot fire again after its cooldown ended.")
	if(first_button.icon_state != "mech_spell_ready" || second_button.icon_state != "mech_spell_ready")
		TEST_FAIL("The buttons were not ready after the cooldown expired.")

	// The same when every module of the type is removed in the middle of the cooldown.
	first.start_cooldown()
	first.detach()
	second.detach()
	if(M.get_equipment_cooldown_length(first.type) != 10)
		TEST_FAIL("Removing the modules of a type cleared its running cooldown length at once.")
	sleep(10 + MECHA_COOLDOWN_REFRESH_GRACE + 3)
	if(key in M.equipment_cooldown_lengths)
		TEST_FAIL("The length of an expired cooldown was kept when no module of the type was left.")
	if(M.equipment_cooldown_timers.len || unit_test_mecha_pending_cooldown_timers(M))
		TEST_FAIL("An expired cooldown left a timer behind when no module of the type was left.")

	// An extended cooldown keeps its new length (and is not cut short by the first timer).
	first.attach(M)
	second.attach(M)
	first_button = first.linked_spell?.connected_button
	second_button = second.linked_spell?.connected_button
	if(!first_button || !second_button)
		TEST_FAIL("The reattached modules have no button.")
		return
	first.start_cooldown()
	sleep(5)
	first.start_cooldown(3)
	if(unit_test_mecha_pending_cooldown_timers(M) != 1)
		TEST_FAIL("Extending a cooldown left [unit_test_mecha_pending_cooldown_timers(M)] timers, not one.")
	sleep(5 + MECHA_COOLDOWN_REFRESH_GRACE + 2)
	if(M.get_equipment_cooldown_length(first.type) != 30 || M.get_equipment_cooldown(first.type) <= 0)
		TEST_FAIL("The end of the first cooldown cut the extended one short (length [M.get_equipment_cooldown_length(first.type)]).")
	if(first_button.icon_state != "mech_spell_base" || second_button.icon_state != "mech_spell_base")
		TEST_FAIL("The buttons were ready before the extended cooldown ended.")
	sleep(30)
	if(key in M.equipment_cooldown_lengths)
		TEST_FAIL("The length of the extended cooldown was kept after it ended.")
	if(first_button.icon_state != "mech_spell_ready" || second_button.icon_state != "mech_spell_ready")
		TEST_FAIL("The buttons were not ready after the extended cooldown ended.")

	// Removing and attaching a module again and again adds no timers, and the buttons end ready.
	first.equip_cooldown = 20
	first.start_cooldown()
	for(var/n in 1 to 5)
		second.detach()
		second.attach(M)
	if(unit_test_mecha_pending_cooldown_timers(M) != 1)
		TEST_FAIL("Removing and attaching a module again and again left [unit_test_mecha_pending_cooldown_timers(M)] cooldown timers, not one.")
	first_button = first.linked_spell?.connected_button
	second_button = second.linked_spell?.connected_button
	if(!first_button || !second_button)
		TEST_FAIL("The modules have no button after being attached again.")
		return
	sleep(20 + MECHA_COOLDOWN_REFRESH_GRACE + 3)
	if(first_button.icon_state != "mech_spell_ready" || second_button.icon_state != "mech_spell_ready" || unit_test_mecha_pending_cooldown_timers(M))
		TEST_FAIL("After the repeated detaching and attaching the buttons were not ready, or a timer was left.")
	M.Exited(pilot)

/// A chassis that is deleted in the middle of a cooldown cancels its timer.
/datum/unit_test/mecha_equipment_cooldown_deleted_chassis/start()
	var/turf/T = get_test_centre()
	var/obj/mecha/working/ripley/mk2/M = allocate(/obj/mecha/working/ripley/mk2, T)
	var/obj/item/mecha_parts/mecha_equipment/E = allocate(/obj/item/mecha_parts/mecha_equipment, M)
	E.equip_cooldown = 40
	E.start_cooldown()
	if(unit_test_mecha_pending_cooldown_timers(M) != 1)
		TEST_FAIL("A running cooldown does not have exactly one timer.")
	qdel(M)
	if(unit_test_mecha_pending_cooldown_timers(M))
		TEST_FAIL("A deleted chassis still has a pending cooldown timer.")
	if(M.equipment_cooldown_timers.len)
		TEST_FAIL("A deleted chassis still lists a cooldown timer.")

/// Two identical modules share one cooldown. When the one that fired is removed in the middle of it,
/// the other one's button still goes back to ready: through the plain refresh a pilot gets every
/// tick (nothing in between redraws the button), and through the chassis timer, which refreshes the
/// modules that are left whether or not the module that fired is still attached.
/datum/unit_test/mecha_equipment_button_stale_survivor/start()
	var/turf/T = get_test_centre()
	var/obj/mecha/working/ripley/mk2/M = allocate(/obj/mecha/working/ripley/mk2, T)
	var/mob/living/carbon/human/pilot = allocate(/mob/living/carbon/human, T)
	M.occupant = pilot
	var/obj/item/mecha_parts/mecha_equipment/gun = allocate(/obj/item/mecha_parts/mecha_equipment, M)
	var/obj/item/mecha_parts/mecha_equipment/survivor = allocate(/obj/item/mecha_parts/mecha_equipment, M)
	if(!gun.linked_spell?.connected_button || !survivor.linked_spell?.connected_button)
		TEST_FAIL("A module has no linked spell button.")
		return
	var/obj/abstract/screen/spell/button = survivor.linked_spell.connected_button
	gun.equip_cooldown = 40
	survivor.equip_cooldown = 40
	var/ready_overlays = unit_test_mecha_button_state(button)[2]

	// Both show the empty base icon (a fill of 0 of 40). No partial fill is ever drawn.
	gun.start_cooldown()
	if(button.icon_state != "mech_spell_base")
		TEST_FAIL("The same-type module did not show the empty base button after the other fired.")
	gun.detach()
	// The cooldown runs out with nobody redrawing the button in between.
	M.equipment_cooldowns["[survivor.type]"] = world.time - 1
	var/list/life_state = unit_test_mecha_button_life_state(button)
	if(life_state[1] != "mech_spell_ready" || life_state[2] != ready_overlays)
		TEST_FAIL("A same-type button stayed unavailable after the cooldown ran out and the module that fired was detached ([life_state[1]], [life_state[2]] overlays).")

	// The same when the module that fired is destroyed.
	var/obj/item/mecha_parts/mecha_equipment/second_gun = allocate(/obj/item/mecha_parts/mecha_equipment, M)
	second_gun.equip_cooldown = 40
	second_gun.start_cooldown()
	if(button.icon_state != "mech_spell_base")
		TEST_FAIL("The same-type module did not show the empty base button after a second shot.")
	qdel(second_gun)
	M.equipment_cooldowns["[survivor.type]"] = world.time - 1
	life_state = unit_test_mecha_button_life_state(button)
	if(life_state[1] != "mech_spell_ready" || life_state[2] != ready_overlays)
		TEST_FAIL("A same-type button stayed unavailable after the module that fired was destroyed ([life_state[1]], [life_state[2]] overlays).")

	// The chassis owns the timer that ends the cooldown, so it does not matter that the module
	// that fired is gone: with no redraw from outside, the button is ready once the real delay is over.
	var/obj/item/mecha_parts/mecha_equipment/third_gun = allocate(/obj/item/mecha_parts/mecha_equipment, M)
	third_gun.equip_cooldown = 8
	survivor.equip_cooldown = 8
	third_gun.start_cooldown()
	third_gun.detach()
	sleep(8 + MECHA_COOLDOWN_REFRESH_GRACE + 3)
	if(button.icon_state != "mech_spell_ready" || button.overlays.len != ready_overlays)
		TEST_FAIL("A same-type button did not go back to ready by itself after the module that fired was detached ([button.icon_state], [button.overlays.len] overlays).")
	M.Exited(pilot)

/// The pilot gets out and back in mid-cooldown: the rebuilt button shows the true fill. Closing
/// and reopening the module list, and a mech with no power, do not change it.
/datum/unit_test/mecha_equipment_button_cooldown_pilot/start()
	var/turf/T = get_test_centre()
	var/obj/mecha/working/ripley/mk2/M = allocate(/obj/mecha/working/ripley/mk2, T)
	var/mob/living/carbon/human/pilot = allocate(/mob/living/carbon/human, T)
	pilot.forceMove(M)
	M.occupant = pilot
	var/obj/item/mecha_parts/mecha_equipment/E = allocate(/obj/item/mecha_parts/mecha_equipment, M)
	var/spell/mech/S = E.linked_spell
	if(!S || !S.connected_button)
		TEST_FAIL("The module has no linked spell button.")
		return
	E.equip_cooldown = 40
	E.start_cooldown()
	unit_test_mecha_set_remaining(M, E, 30)

	// The real exit: the pilot leaves the mech and the module buttons are removed.
	M.go_out()
	if(M.occupant)
		TEST_FAIL("The pilot did not leave the mech.")
		return
	if(S.connected_button)
		TEST_FAIL("Leaving the mech did not remove the module button.")
	// Time passes while the mech is empty.
	unit_test_mecha_set_remaining(M, E, 20)

	// Getting back in rebuilds the buttons. (moved_inside() needs a logged-in player, so the
	// test sets the occupant and calls refresh_spells() like the entry code does.)
	pilot.forceMove(M)
	M.occupant = pilot
	M.refresh_spells()
	var/obj/abstract/screen/spell/button = S.connected_button
	if(!button)
		TEST_FAIL("Getting back in did not rebuild the module button.")
		return
	var/list/reentry_state = unit_test_mecha_button_state(button)
	if(!unit_test_mecha_near(S.charge_counter, 20) || !unit_test_mecha_near(S.charge_cooldown_max, 40) || reentry_state[1] != "mech_spell_base")
		TEST_FAIL("After getting back in the button shows [S.charge_counter] of [S.charge_cooldown_max] ([reentry_state[1]], [reentry_state[2]] overlays), not a 20 of 40 fill.")

	// On login both login.dm:65 and login.dm:126 call toggle_open(1), which puts the module list
	// back on screen closed; the pilot then opens it by hand (spell_screen_objects.dm:80-88).
	// Unit tests have no logged-in client, so toggle_open(1) then toggle_open(2) stands in for
	// that. The fill is still the current one.
	var/obj/abstract/screen/movable/spell_master/mech/master = button.spellmaster
	master.toggle_open(1)
	unit_test_mecha_set_remaining(M, E, 10)
	master.toggle_open(2)
	if(!unit_test_mecha_near(S.charge_counter, 30) || S.connected_button.icon_state != "mech_spell_base")
		TEST_FAIL("After closing and reopening the module list the fill is [S.charge_counter] of 40, not 30.")

	// No power for the rest of the cooldown: the button still ends up ready.
	M.cell.charge = 0
	unit_test_mecha_set_remaining(M, E, 0)
	var/list/done_state = unit_test_mecha_button_state(S.connected_button)
	if(done_state[1] != "mech_spell_ready" || reentry_state[2] != done_state[2] + 1)
		TEST_FAIL("After the cooldown, with the mech out of power, the button is not ready ([done_state[1]], [done_state[2]] overlays).")
	M.cell.charge = M.cell.maxcharge
	M.Exited(pilot)

/// A module with no cooldown time never shows a recharging button.
/datum/unit_test/mecha_equipment_button_no_cooldown/start()
	var/turf/T = get_test_centre()
	var/obj/mecha/working/ripley/mk2/M = allocate(/obj/mecha/working/ripley/mk2, T)
	var/mob/living/carbon/human/pilot = allocate(/mob/living/carbon/human, T)
	M.occupant = pilot
	var/obj/item/mecha_parts/mecha_equipment/E = allocate(/obj/item/mecha_parts/mecha_equipment, M)
	var/spell/mech/S = E.linked_spell
	if(!S || !S.connected_button)
		TEST_FAIL("The module has no linked spell button.")
		return
	E.equip_cooldown = 0
	var/list/ready_state = unit_test_mecha_button_state(S.connected_button)
	E.start_cooldown()
	var/list/after_state = unit_test_mecha_button_state(S.connected_button)
	if(after_state[1] != "mech_spell_ready" || after_state[2] != ready_state[2])
		TEST_FAIL("A module with no cooldown time showed a recharging button ([after_state[1]], [after_state[2]] overlays).")
	if(!unit_test_mecha_near(S.charge_cooldown_max, 0) || !unit_test_mecha_near(S.charge_counter, 0))
		TEST_FAIL("A module with no cooldown time set a button cooldown ([S.charge_counter] of [S.charge_cooldown_max]).")
	M.Exited(pilot)
