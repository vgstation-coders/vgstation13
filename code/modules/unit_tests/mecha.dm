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
	S.analyze_reagent_step()
	if(!S.analysis_success)
		TEST_FAIL("The first analysable reagent was not learned.")
	qdel(B)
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
		var/obj/mecha/working/ripley/M = allocate(/obj/mecha/working/ripley, T)
		var/obj/item/mecha_parts/mecha_equipment/detached = allocate(equipment_type, M)
		if(detached.chassis != M)
			TEST_FAIL("[equipment_type] did not fit on a Ripley, so nothing was checked for it.")
			continue
		detached.detach(T)
		qdel(detached)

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

/obj/mecha/working/ripley/unit_test_message_sink
	var/list/shown_messages = list()

/obj/mecha/working/ripley/unit_test_message_sink/occupant_message(message, prevent_spam = FALSE)
	shown_messages += message

// The equipment is allocate()d so its timers go with it when the test ends instead of firing during a later test.

/// A wall only becomes another wall type by way of a floor.
/datum/unit_test/proc/unit_test_mecha_wall(turf/center, dir, wall_type)
	get_step(center, dir).ChangeTurf(/turf/simulated/floor/plating)
	return get_step(center, dir).ChangeTurf(wall_type)

/datum/unit_test/proc/unit_test_mecha_finish_drill(obj/item/mecha_parts/mecha_equipment/tool/drill/D, obj/mecha/working/ripley/unit_test_message_sink/M, atom/target, mob/user)
	M.shown_messages.Cut()
	D.drill_finished(target, target.type, M.loc, target.loc, user)
	return M.shown_messages.Join(" ")

/datum/unit_test/proc/unit_test_mecha_drill_delay(atom/target, obj/item/mecha_parts/mecha_equipment/tool/drill/D, expected)
	var/got = target.can_mech_drill(D)
	if(got != expected)
		TEST_FAIL("A [D.type] gets [got] for [target.type], not [expected].")

/datum/unit_test/mecha_drill_wall_delays/start()
	var/turf/T = get_test_centre()
	var/obj/mecha/working/ripley/unit_test_message_sink/M = allocate(/obj/mecha/working/ripley/unit_test_message_sink, T)
	var/obj/item/mecha_parts/mecha_equipment/tool/drill/diamonddrill/D = allocate(/obj/item/mecha_parts/mecha_equipment/tool/drill/diamonddrill, M)
	var/list/delays = list("[/turf/simulated/wall]" = MECHDRILL_WALL_DELAY, "[/turf/simulated/wall/r_wall]" = MECHDRILL_RWALL_DELAY)
	for(var/wall_type in delays)
		var/turf/simulated/wall/W = unit_test_mecha_wall(T, NORTHEAST, text2path(wall_type))
		M.equipment_cooldowns.Cut()
		D.set_ready_state(TRUE)
		D.action(W)
		if(M.equipment_cooldowns["[D.type]"] != world.time + D.equip_cooldown * delays[wall_type])
			TEST_FAIL("Drilling a [wall_type] did not start a cooldown of [delays[wall_type]] times the drill's.")
	var/turf/simulated/wall/plain = unit_test_mecha_wall(T, NORTHEAST, /turf/simulated/wall)
	unit_test_mecha_finish_drill(D, M, plain)
	if(istype(get_step(T, NORTHEAST), /turf/simulated/wall) || !(locate(/obj/structure/girder) in get_step(T, NORTHEAST)))
		TEST_FAIL("The diamond drill did not take a wall down to a girder.")

/datum/unit_test/mecha_drill_refuses_undismantlable_walls/start()
	var/turf/T = get_test_centre()
	var/obj/mecha/working/ripley/unit_test_message_sink/M = allocate(/obj/mecha/working/ripley/unit_test_message_sink, T)
	var/obj/item/mecha_parts/mecha_equipment/tool/drill/diamonddrill/D = allocate(/obj/item/mecha_parts/mecha_equipment/tool/drill/diamonddrill, M)
	for(var/wall_type in list(/turf/simulated/wall/invulnerable, /turf/simulated/wall/shuttle))
		var/turf/simulated/wall/W = unit_test_mecha_wall(T, NORTHEAST, wall_type)
		M.equipment_cooldowns.Cut()
		D.set_ready_state(TRUE)
		M.shown_messages.Cut()
		D.action(W)
		if(!findtext(M.shown_messages.Join(" "), "too durable to drill through") || get_step(T, NORTHEAST).type != wall_type)
			TEST_FAIL("The diamond drill did not refuse a [wall_type] at once.")
	var/turf/simulated/wall/panel = unit_test_mecha_wall(T, NORTHEAST, /turf/simulated/wall/shuttle/panel)
	unit_test_mecha_finish_drill(D, M, panel)
	if(istype(get_step(T, NORTHEAST), /turf/simulated/wall))
		TEST_FAIL("The diamond drill did not take down a shuttle panel wall.")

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
	if(!findtext(unit_test_mecha_finish_drill(D, M, W), "too durable to drill through"))
		TEST_FAIL("The drill did not report the durable wall after its cooldown.")
	if(!D.is_ready())
		TEST_FAIL("The drill is not ready after its cooldown.")
	var/mob/living/carbon/monkey/K = allocate(/mob/living/carbon/monkey, get_step(T, EAST))
	D.action(K)
	qdel(K)
	M.equipment_cooldowns["[D.type]"] = world.time - 1
	var/before = M.shown_messages.len
	D.drill_finished(K, K.type, M.loc, null)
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

/proc/unit_test_mecha_timer_waits(datum/owner)
	var/list/waits = list()
	if(owner.active_timers)
		for(var/datum/timedevent/event in owner.active_timers)
			waits += event.wait
	return waits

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
	A.occupant = null
	var/health_before = C.health
	P.probe_cattle_finished(C, A)
	if(C.health != health_before)
		TEST_FAIL("The prober hurt a cow that was no longer in the abductor.")
	if(P.probing)
		TEST_FAIL("The prober left its probing flag set after the occupant went away.")

/datum/unit_test/mecha_drill_delay_matrix/start()
	var/turf/T = get_test_centre()
	var/obj/mecha/working/ripley/M = allocate(/obj/mecha/working/ripley, T)
	var/obj/item/mecha_parts/mecha_equipment/tool/drill/basic = allocate(/obj/item/mecha_parts/mecha_equipment/tool/drill, M)
	var/obj/item/mecha_parts/mecha_equipment/tool/drill/diamonddrill/diamond = allocate(/obj/item/mecha_parts/mecha_equipment/tool/drill/diamonddrill, M)
	var/list/targets = list(
		"[/turf/simulated/wall]" = list(MECHDRILL_DELAY_NORMAL, MECHDRILL_WALL_DELAY),
		"[/turf/simulated/wall/r_wall]" = list(MECHDRILL_DELAY_NORMAL, MECHDRILL_RWALL_DELAY),
		"[/turf/simulated/wall/shuttle/panel]" = list(MECHDRILL_DELAY_NORMAL, MECHDRILL_WALL_DELAY),
		"[/turf/simulated/wall/shuttle]" = list(FALSE, FALSE),
		"[/turf/simulated/wall/invulnerable]" = list(FALSE, FALSE),
		"[/turf/unsimulated/mineral]" = list(1 / MECHDRILL_ROCK_SPEED, 1 / MECHDRILL_ROCK_SPEED),
		"[/turf/unsimulated/floor/asteroid]" = list(1 / MECHDRILL_SAND_SPEED, 1 / MECHDRILL_SAND_SPEED),
		"[/turf/simulated/floor/plating]" = list(MECHDRILL_DELAY_NORMAL, MECHDRILL_DELAY_NORMAL))
	for(var/target_type in targets)
		var/turf/target = unit_test_mecha_wall(T, NORTHEAST, text2path(target_type))
		var/list/expected = targets[target_type]
		unit_test_mecha_drill_delay(target, basic, expected[1])
		unit_test_mecha_drill_delay(target, diamond, expected[2])
	var/obj/structure/girder/G = allocate(/obj/structure/girder, get_step(T, NORTH))
	var/mob/living/carbon/monkey/K = allocate(/mob/living/carbon/monkey, get_step(T, SOUTH))
	var/obj/mecha/working/ripley/other = allocate(/obj/mecha/working/ripley, get_step(T, WEST))
	for(var/atom/A in list(G, K))
		unit_test_mecha_drill_delay(A, basic, MECHDRILL_DELAY_NORMAL)
		unit_test_mecha_drill_delay(A, diamond, MECHDRILL_DELAY_NORMAL)
	unit_test_mecha_drill_delay(other, basic, FALSE)
	unit_test_mecha_drill_delay(other, diamond, FALSE)

/datum/unit_test/mecha_drill_basic_finishes/start()
	var/turf/T = get_test_centre()
	var/obj/mecha/working/ripley/unit_test_message_sink/M = allocate(/obj/mecha/working/ripley/unit_test_message_sink, T)
	var/obj/item/mecha_parts/mecha_equipment/tool/drill/D = allocate(/obj/item/mecha_parts/mecha_equipment/tool/drill, M)
	var/turf/simulated/wall/W = unit_test_mecha_wall(T, NORTHEAST, /turf/simulated/wall)
	if(!findtext(unit_test_mecha_finish_drill(D, M, W), "too durable to drill through") || get_step(T, NORTHEAST) != W)
		TEST_FAIL("The basic drill did not leave a wall standing with a word about it.")
	var/obj/structure/girder/G = allocate(/obj/structure/girder, get_step(T, NORTH))
	if(!findtext(unit_test_mecha_finish_drill(D, M, G), "Your drill destroys") || !(locate(/obj/item/stack/sheet/metal) in get_step(T, NORTH)))
		TEST_FAIL("The basic drill did not break a girder down to metal.")
	var/obj/structure/girder/moved = allocate(/obj/structure/girder, get_step(T, NORTH))
	moved.forceMove(get_step(T, NORTHWEST))
	D.drill_finished(moved, moved.type, M.loc, get_step(T, NORTH))
	if(QDELETED(moved))
		TEST_FAIL("The basic drill broke a girder that was moved away while it drilled.")
	var/turf/MT = unit_test_mecha_wall(T, SOUTH, /turf/unsimulated/mineral)
	M.dir = SOUTH
	unit_test_mecha_finish_drill(D, M, MT)
	if(istype(get_step(T, SOUTH), /turf/unsimulated/mineral))
		TEST_FAIL("The basic drill did not dig the rock.")
	var/turf/unsimulated/floor/asteroid/front = unit_test_mecha_wall(T, WEST, /turf/unsimulated/floor/asteroid)
	var/turf/unsimulated/floor/asteroid/back = unit_test_mecha_wall(T, EAST, /turf/unsimulated/floor/asteroid)
	M.dir = WEST
	unit_test_mecha_finish_drill(D, M, front)
	if(!front.dug || back.dug)
		TEST_FAIL("The basic drill did not dig just the sand in front of it.")

/datum/unit_test/mecha_drill_diamond_finishes/start()
	var/turf/T = get_test_centre()
	var/obj/mecha/working/ripley/unit_test_message_sink/M = allocate(/obj/mecha/working/ripley/unit_test_message_sink, T)
	var/obj/item/mecha_parts/mecha_equipment/tool/drill/diamonddrill/D = allocate(/obj/item/mecha_parts/mecha_equipment/tool/drill/diamonddrill, M)
	var/turf/simulated/wall/W = unit_test_mecha_wall(T, NORTHEAST, /turf/simulated/wall)
	if(!findtext(unit_test_mecha_finish_drill(D, M, W), "tears through the last") || !(locate(/obj/structure/girder) in get_step(T, NORTHEAST)))
		TEST_FAIL("The diamond drill did not take a wall down to a girder with a word about it.")
	var/turf/unsimulated/floor/asteroid/front = unit_test_mecha_wall(T, WEST, /turf/unsimulated/floor/asteroid)
	var/turf/unsimulated/floor/asteroid/back = unit_test_mecha_wall(T, EAST, /turf/unsimulated/floor/asteroid)
	M.dir = WEST
	unit_test_mecha_finish_drill(D, M, front)
	if(!front.dug || !back.dug)
		TEST_FAIL("The diamond drill did not dig the sand all around it.")
	var/obj/structure/shuttle/diag_wall/diy/panel = allocate(/obj/structure/shuttle/diag_wall/diy, get_step(T, NORTH))
	unit_test_mecha_finish_drill(D, M, panel)
	if(!(locate(/obj/item/stack/shuttle_panel) in get_step(T, NORTH)))
		TEST_FAIL("The diamond drill did not take a do-it-yourself shuttle wall apart.")

/datum/unit_test/mecha_drill_ignores_fixed_shuttle_wall/start()
	var/turf/T = get_test_centre()
	var/obj/mecha/working/ripley/unit_test_message_sink/M = allocate(/obj/mecha/working/ripley/unit_test_message_sink, T)
	var/obj/item/mecha_parts/mecha_equipment/tool/drill/D = allocate(/obj/item/mecha_parts/mecha_equipment/tool/drill, M)
	var/obj/structure/shuttle/diag_wall/fixed = allocate(/obj/structure/shuttle/diag_wall, get_step(T, NORTH))
	M.shown_messages.Cut()
	D.action(fixed)
	if(!D.is_ready() || !findtext(M.shown_messages.Join(" "), "too durable to drill through") || QDELETED(fixed))
		TEST_FAIL("The drill started on a fixed shuttle wall, did not say why it would not, or took it down.")
	unit_test_mecha_finish_drill(D, M, fixed)
	if(QDELETED(fixed))
		TEST_FAIL("A finished drill took down a fixed shuttle wall.")
	var/obj/structure/shuttle/diag_wall/diy/panel = allocate(/obj/structure/shuttle/diag_wall/diy, get_step(T, EAST))
	D.action(panel)
	if(D.is_ready())
		TEST_FAIL("The drill refused a do-it-yourself shuttle wall.")

/datum/unit_test/mecha_drill_keycard_vault/start()
	var/turf/T = get_test_centre()
	var/obj/mecha/working/ripley/unit_test_message_sink/M = allocate(/obj/mecha/working/ripley/unit_test_message_sink, T)
	var/obj/item/mecha_parts/mecha_equipment/tool/drill/diamonddrill/D = allocate(/obj/item/mecha_parts/mecha_equipment/tool/drill/diamonddrill, M)
	var/obj/machinery/door/airlock/highsecurity/keycard/door = allocate(/obj/machinery/door/airlock/highsecurity/keycard, get_step(T, NORTH))
	var/obj/item/keycard/card = allocate(/obj/item/keycard, get_step(T, EAST))
	D.action(door)
	if(!D.is_ready() || !findtext(M.shown_messages.Join(" "), "too durable to drill through"))
		TEST_FAIL("The drill started on a keycard airlock or did not say why it would not.")
	D.action(card)
	if(!D.is_ready())
		TEST_FAIL("The drill started on a keycard.")

/datum/unit_test/mecha_drill_target_replaced/start()
	var/turf/T = get_test_centre()
	var/obj/mecha/working/ripley/unit_test_message_sink/M = allocate(/obj/mecha/working/ripley/unit_test_message_sink, T)
	var/obj/item/mecha_parts/mecha_equipment/tool/drill/diamonddrill/D = allocate(/obj/item/mecha_parts/mecha_equipment/tool/drill/diamonddrill, M)
	var/turf/W = unit_test_mecha_wall(T, NORTHEAST, /turf/simulated/wall/r_wall)
	var/wall_type = W.type
	W.ChangeTurf(/turf/simulated/floor/plating)
	M.shown_messages.Cut()
	D.drill_finished(W, wall_type, M.loc, W.loc)
	if(length(M.shown_messages) || get_step(T, NORTHEAST).type != /turf/simulated/floor/plating)
		TEST_FAIL("The drill went on into the floor left by a wall that was taken down while it drilled.")
	var/turf/rock = unit_test_mecha_wall(T, SOUTH, /turf/unsimulated/mineral)
	var/rock_type = rock.type
	var/turf/unsimulated/floor/asteroid/sand = rock.ChangeTurf(/turf/unsimulated/floor/asteroid)
	M.dir = SOUTH
	D.drill_finished(rock, rock_type, M.loc, rock.loc)
	if(sand.dug)
		TEST_FAIL("The drill dug the sand left by a rock that was mined out while it drilled.")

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
	D.drill_finished(H, H.type, M.loc, H.loc, pilot)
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

/datum/unit_test/mecha_hud
	abstract_type = /datum/unit_test/mecha_hud
	var/obj/mecha/working/ripley/mk2/mech
	var/mob/living/carbon/human/pilot
	var/obj/abstract/screen/movable/spell_master/mech/master

/// Returns count modules of module_type on a mech with a seated pilot.
/datum/unit_test/mecha_hud/proc/seat_pilot(module_type = /obj/item/mecha_parts/mecha_equipment, count = 1)
	mech = allocate(/obj/mecha/working/ripley/mk2, get_test_centre())
	pilot = allocate(/mob/living/carbon/human, get_test_centre())
	mech.occupant = pilot
	. = list()
	for(var/i in 1 to count)
		. += allocate(module_type, mech)
	master = locate(/obj/abstract/screen/movable/spell_master/mech) in pilot.spell_masters

/datum/unit_test/mecha_hud/delete_allocated()
	if(pilot && mech?.occupant == pilot)
		mech.Exited(pilot)
	..()

/datum/unit_test/mecha_hud/proc/set_remaining(obj/item/mecha_parts/mecha_equipment/module, remaining)
	mech.equipment_cooldowns["[module.type]"] = world.time + remaining

/// Checks one module's button after a redraw, and its total only if given.
/datum/unit_test/mecha_hud/proc/check_button(obj/item/mecha_parts/mecha_equipment/module, state, counter, total, message)
	var/spell/mech/S = module.linked_spell
	master.update_spells(TRUE)
	if(S.connected_button.icon_state != state || abs(S.charge_counter - counter) > 0.05 || (!isnull(total) && abs(S.charge_cooldown_max - total) > 0.05))
		TEST_FAIL("[message]: the button shows [S.connected_button.icon_state] with [S.charge_counter] of [S.charge_cooldown_max], not [state] with [counter] of [total].")

/proc/unit_test_mecha_hex(icon/probe, px, py)
	var/pixel = probe.GetPixel(px, py)
	return pixel ? lowertext(copytext(pixel, 1, 8)) : null

/// Counts the pixels of color in the line at px, or -1 if they have a hole.
/proc/unit_test_mecha_bar_fill(icon/probe, px, color)
	var/count = 0
	var/gap = FALSE
	for(var/py in 5 to 27)
		if(unit_test_mecha_hex(probe, px, py) != color)
			gap = TRUE
		else if(gap)
			return -1
		else
			count++
	return count

/datum/unit_test/mecha_hud/gauges/start()
	seat_pilot(/obj/item/mecha_parts/mecha_equipment/tool/drill)
	mech.cell.maxcharge = 30000
	var/list/cases = list(
		list(health = 100, charge = 100, health_rows = 23, health_color = "#339900", charge_rows = 23, charge_color = "#10679e"),
		list(health = 51, charge = 60, health_rows = 11, health_color = "#339900", charge_rows = 13, charge_color = "#10679e"),
		list(health = 50, charge = 50.01, health_rows = 11, health_color = "#cc6600", charge_rows = 11, charge_color = "#10679e"),
		list(health = 26, charge = 50, health_rows = 5, health_color = "#cc6600", charge_rows = 11, charge_color = "#cc6600"),
		list(health = 25, charge = 15.01, health_rows = 5, health_color = "#9f0000", charge_rows = 3, charge_color = "#cc6600"),
		list(health = 1, charge = 15, health_rows = 1, health_color = "#9f0000", charge_rows = 3, charge_color = "#9f0000"),
		list(health = 0, charge = 0.5, health_rows = 23, health_color = "#575757", charge_rows = 1, charge_color = "#9f0000"),
		list(health = 40, charge = 0, health_rows = 9, health_color = "#cc6600", charge_rows = 23, charge_color = "#575757"))
	for(var/list/c in cases)
		mech.health = initial(mech.health) * c["health"] / 100
		mech.cell.charge = mech.cell.maxcharge * c["charge"] / 100
		master.update_mech_readout()
		if(unit_test_mecha_bar_fill(master.mech_readout_icon, 3, c["health_color"]) != c["health_rows"] || unit_test_mecha_bar_fill(master.mech_readout_icon, 29, c["charge_color"]) != c["charge_rows"])
			TEST_FAIL("Health [c["health"]]% and charge [c["charge"]]% should draw [c["health_rows"]] rows of [c["health_color"]] and [c["charge_rows"]] rows of [c["charge_color"]].")
	var/obj/item/weapon/cell/saved_cell = mech.cell
	mech.cell = null
	master.update_mech_readout()
	if(unit_test_mecha_hex(master.mech_readout_icon, 29, 5) != "#9f0000" || unit_test_mecha_hex(master.mech_readout_icon, 29, 6) != "#2e2e2e")
		TEST_FAIL("A mech without a cell does not draw a dashed red battery line.")
	mech.cell = saved_cell

/datum/unit_test/mecha_hud/tooltip/start()
	seat_pilot(/obj/item/mecha_parts/mecha_equipment/tool/drill)
	var/mob/living/carbon/human/bystander = allocate(/mob/living/carbon/human)
	var/obj/item/weapon/cell/cell = mech.cell
	cell.maxcharge = 30000
	var/hint = "<br>[SPELL_MASTER_DRAG_TOOLTIP]"
	var/list/cases = list(
		list(health = 100, charge = 100, text = "Left bar: integrity 100%<br>Right bar: power 100%"),
		list(health = 60, charge = 60, text = "Left bar: integrity 60%<br>Right bar: power 60%"),
		list(health = 99.6, charge = 0.5, text = "Left bar: integrity 99%<br>Right bar: power 1%"),
		list(health = 0.5, charge = 99.6, text = "Left bar: integrity 1%<br>Right bar: power 99%"),
		list(health = 60.7, charge = 59.4, text = "Left bar: integrity 61%<br>Right bar: power 59%"),
		list(health = 0, charge = 0, text = "Left bar: integrity 0%<br>Right bar: power 0%"),
		list(health = 100, charge = null, text = "Left bar: integrity 100%<br>Right bar: no power cell"))
	for(var/list/c in cases)
		mech.health = initial(mech.health) * c["health"] / 100
		mech.cell = isnull(c["charge"]) ? null : cell
		cell.charge = cell.maxcharge * (c["charge"] || 0) / 100
		TEST_ASSERT_EQUAL(master.mech_readout_tooltip(pilot), c["text"] + hint, "Wrong tooltip for health [c["health"]]% and charge [c["charge"]]%.")
	var/obj/item/weapon/cell/gone = allocate(/obj/item/weapon/cell)
	mech.cell = gone
	qdel(gone)
	TEST_ASSERT_EQUAL(master.mech_readout_tooltip(pilot), "Left bar: integrity 100%<br>Right bar: no power cell[hint]", "Wrong tooltip for a deleted cell.")
	TEST_ASSERT_NULL(master.mech_readout_tooltip(bystander), "Someone who is not the pilot got the readout tooltip.")

/datum/unit_test/display_percent/start()
	var/list/cases = list("-5" = 0, "0" = 0, "0.2" = 1, "50.5" = 51, "60.7" = 61, "99.6" = 99, "100" = 100, "120" = 100)
	for(var/input in cases)
		TEST_ASSERT_EQUAL(display_percent(text2num(input)), cases[input], "display_percent([input]) is wrong.")

/datum/unit_test/cell_exact_percent/start()
	var/obj/item/weapon/cell/cell = allocate(/obj/item/weapon/cell)
	cell.maxcharge = 30000
	var/list/cases = list(list(0, 0), list(15001, 50.00333), list(30000, 100), list(45000, 100))
	for(var/list/c in cases)
		cell.charge = c[1]
		if(abs(cell.exact_percent() - c[2]) > 0.001)
			TEST_FAIL("A cell holding [c[1]] of 30000 read [cell.exact_percent()]% instead of [c[2]]%.")
	cell.maxcharge = 0
	cell.charge = 0 //The cell's queued updateicon() would otherwise divide by zero
	TEST_ASSERT_EQUAL(cell.exact_percent(), 0, "A cell with no capacity did not read 0%.")

/datum/unit_test/mecha_hud/readout_lifecycle/start()
	seat_pilot(/obj/item/mecha_parts/mecha_equipment/tool/drill)
	var/icon/entry = master.mech_readout_icon
	TEST_ASSERT_NOTNULL(entry, "The gauges were not drawn when the pilot got in.")
	// Login closes the master twice, so repeated and forced states are included.
	for(var/state in list(1, 1, 2, 2, 1, 2, 1, 1, 0, 0))
		master.toggle_open(state)
		TEST_ASSERT_EQUAL(master.overlays.len, 2, "toggle_open([state]) left the master with [master.overlays.len] overlays instead of the button icon and the readout.")
	mech.health = initial(mech.health) * 0.25
	master.update_spells(0, pilot)
	var/icon/damaged = master.mech_readout_icon
	TEST_ASSERT_NOTEQUAL(damaged, entry, "The Life tick did not draw the damage on the closed master.")
	master.update_spells(0, pilot)
	TEST_ASSERT_EQUAL(master.mech_readout_icon, damaged, "A Life tick with nothing changed redrew the readout.")
	pilot.forceMove(mech) // Exited only fires for a pilot who is really inside
	mech.go_out(get_step(get_test_centre(), SOUTH))
	TEST_ASSERT_NULL(master.mech_readout_icon, "Leaving the mech left the gauges behind.")

/datum/unit_test/mecha_hud/pai_pilot_life/start()
	mech = allocate(/obj/mecha/working/ripley/mk2, get_test_centre())
	var/obj/item/device/paicard/card = allocate(/obj/item/device/paicard, mech)
	var/mob/living/silicon/pai/pai = allocate(/mob/living/silicon/pai, card)
	mech.occupant = pai
	var/obj/item/mecha_parts/mecha_equipment/module = allocate(/obj/item/mecha_parts/mecha_equipment, mech)
	master = locate(/obj/abstract/screen/movable/spell_master/mech) in pai.spell_masters
	var/icon/entry = master.mech_readout_icon
	mech.health = initial(mech.health) * 0.25
	module.equip_cooldown = 40
	module.start_cooldown()
	set_remaining(module, 30)
	pai.Life()
	TEST_ASSERT_NOTEQUAL(master.mech_readout_icon, entry, "A pAI pilot's Life tick did not draw the damage on the gauges.")
	if(abs(module.linked_spell.charge_counter - 10) > 0.05)
		TEST_FAIL("A pAI pilot's Life tick left a module button at [module.linked_spell.charge_counter] of 40 instead of 10.")
	mech.Exited(pai)

/datum/unit_test/mecha_hud/deleted_chassis_timer/start()
	mech = allocate(/obj/mecha/working/ripley/mk2, get_test_centre())
	var/obj/item/mecha_parts/mecha_equipment/module = allocate(/obj/item/mecha_parts/mecha_equipment, mech)
	module.equip_cooldown = 40
	module.start_cooldown()
	var/datum/timedevent/cooldown_timer = locate(/datum/timedevent) in mech.active_timers
	TEST_ASSERT_NOTNULL(cooldown_timer, "A running cooldown has no timer on the chassis.")
	qdel(mech)
	TEST_ASSERT(QDELETED(cooldown_timer), "A deleted chassis left its cooldown timer alive.")

/datum/unit_test/mecha_hud/cooldown_button/start()
	var/obj/item/mecha_parts/mecha_equipment/module = seat_pilot()[1]
	var/spell/mech/S = module.linked_spell
	module.equip_cooldown = 40
	check_button(module, "mech_spell_ready", 0, 0, "A module that has not fired")
	module.start_cooldown()
	check_button(module, "mech_spell_base", 0, 40, "A module that just fired")
	set_remaining(module, 30)
	check_button(module, "mech_spell_base", 10, 40, "A quarter through the cooldown")
	S.take_charge(pilot, 0)
	TEST_ASSERT(abs(S.charge_counter - 10) < 0.05, "Casting a cooling button reset its fill.")
	set_remaining(module, 0)
	check_button(module, "mech_spell_ready", 0, 0, "After the cooldown")
	module.start_cooldown()
	module.start_cooldown(2)
	check_button(module, "mech_spell_base", 0, 80, "A longer second shot")
	module.set_ready_state(1)
	check_button(module, "mech_spell_base", 0, 80, "A module set ready while its cooldown runs")
	TEST_ASSERT(!module.is_ready(), "A module set ready mid-cooldown could fire before the cooldown ended.")
	set_remaining(module, 0)
	check_button(module, "mech_spell_ready", 0, 0, "A module set ready early, after its cooldown")
	module.equip_cooldown = 0
	module.start_cooldown()
	check_button(module, "mech_spell_ready", 0, 0, "A module with no cooldown time")

/datum/unit_test/mecha_hud/cooldown_button_total_ignores_float_noise/start()
	var/obj/item/mecha_parts/mecha_equipment/module = seat_pilot()[1]
	var/spell/mech/S = module.linked_spell
	module.equip_cooldown = 40
	module.start_cooldown()
	//A deadline a hair past the stored length, as the float sum world.time + length can leave it.
	mech.equipment_cooldowns["[module.type]"] += 0.01
	master.update_spells(TRUE)
	if(S.charge_cooldown_max != module.equip_cooldown)
		TEST_FAIL("A deadline [module.get_cooldown_remaining() - module.equip_cooldown] past the module's cooldown made its button total [S.charge_cooldown_max] instead of [module.equip_cooldown].")

/datum/unit_test/mecha_hud/busy_button/start()
	var/obj/item/mecha_parts/mecha_equipment/module = seat_pilot()[1]
	var/spell/mech/S = module.linked_spell
	module.equip_cooldown = 40
	module.set_ready_state(0)
	check_button(module, "mech_spell_base", 0, null, "A busy module")
	TEST_ASSERT(findtext(S.generate_tooltip(), "Busy") && !findtext(S.generate_tooltip(), "Cooldown"), "A busy module's tooltip is [S.generate_tooltip()].")
	module.start_cooldown()
	set_remaining(module, 30)
	check_button(module, "mech_spell_base", 10, 40, "A timed cooldown after busy")
	module.set_ready_state(0)
	check_button(module, "mech_spell_base", 10, 40, "Busy during a timed cooldown")
	set_remaining(module, 0)
	module.set_ready_state(1)
	module.set_ready_state(0)
	check_button(module, "mech_spell_base", 0, null, "Busy right after a cooldown")

/datum/unit_test/mecha_hud/same_type_cooldown/start()
	var/list/pair = seat_pilot(/obj/item/mecha_parts/mecha_equipment, 2)
	var/obj/item/mecha_parts/mecha_equipment/first = pair[1]
	var/obj/item/mecha_parts/mecha_equipment/second = pair[2]
	var/obj/item/mecha_parts/mecha_equipment/tool/drill/other = allocate(/obj/item/mecha_parts/mecha_equipment/tool/drill, mech)
	first.equip_cooldown = 40
	first.start_cooldown()
	set_remaining(first, 30)
	check_button(first, "mech_spell_base", 10, 40, "The module that fired")
	check_button(second, "mech_spell_base", 10, 40, "A module of the same type")
	check_button(other, "mech_spell_ready", 0, 0, "A module of another type")
	var/obj/item/mecha_parts/mecha_equipment/third = allocate(/obj/item/mecha_parts/mecha_equipment, mech)
	check_button(third, "mech_spell_base", 10, 40, "A module attached mid-cooldown")
	// The chassis ends the cooldown of the type and refreshes its modules with no other redraw.
	set_remaining(first, 0)
	mech.finish_equipment_cooldown(first.type)
	for(var/obj/item/mecha_parts/mecha_equipment/module in list(first, second, third))
		TEST_ASSERT_EQUAL(module.linked_spell.connected_button.icon_state, "mech_spell_ready", "A module of the firing type was not ready when the chassis ended the cooldown.")
	// A plain Life tick refresh skips a button whose fill is unchanged.
	second.start_cooldown()
	second.detach()
	set_remaining(first, 0)
	first.linked_spell.connected_button.handle_icon_updates = TRUE
	master.update_spells(FALSE)
	TEST_ASSERT_EQUAL(first.linked_spell.connected_button.icon_state, "mech_spell_ready", "A same-type module stayed cooling after the one that fired was removed.")

/datum/unit_test/mecha_hud/reentry_keeps_fill/start()
	var/obj/item/mecha_parts/mecha_equipment/module = seat_pilot()[1]
	module.equip_cooldown = 40
	module.start_cooldown()
	set_remaining(module, 30)
	mech.Exited(pilot)
	mech.occupant = pilot
	mech.refresh_spells()
	master = locate(/obj/abstract/screen/movable/spell_master/mech) in pilot.spell_masters
	check_button(module, "mech_spell_base", 10, 40, "A button rebuilt on getting back in")

//Plasma fraction (rest oxygen) that burns best, from the zburn sweep.
#define MECHA_TEST_BEST_PLASMA 0.55

/datum/unit_test/proc/unit_test_mecha_tank(obj/item/mecha_parts/mecha_equipment/booster/B, plasma_fraction, nitrogen_fraction = 0, moles = 20)
	if(!B.fuel_tank)
		B.fuel_tank = allocate(/obj/item/weapon/tank/plasma, B)
	var/datum/gas_mixture/mix = new
	mix.volume = B.fuel_tank.air_contents.volume
	QDEL_NULL(B.fuel_tank.air_contents)
	mix.temperature = T20C
	mix.adjust_multi(GAS_PLASMA, moles * plasma_fraction, GAS_OXYGEN, moles * (1 - plasma_fraction - nitrogen_fraction), GAS_NITROGEN, moles * nitrogen_fraction)
	B.fuel_tank.air_contents = mix

/datum/unit_test/mecha_booster_needs_tank/start()
	var/turf/T = get_test_centre()
	var/obj/mecha/working/ripley/M = allocate(/obj/mecha/working/ripley, T)
	var/obj/item/mecha_parts/mecha_equipment/booster/B = allocate(/obj/item/mecha_parts/mecha_equipment/booster, M)
	M.occupant = allocate(/mob/living/carbon/human, T)
	M.dir = EAST
	if(unit_test_mecha_assault(B))
		TEST_FAIL("A booster with no fuel tank fired an Assault Boost.")
	if(M.loc != T)
		TEST_FAIL("The exosuit moved without a fuel tank.")
	M.occupant = null

/datum/unit_test/mecha_booster_loads_tank_in_maintenance/start()
	var/turf/T = get_test_centre()
	var/obj/mecha/working/ripley/M = allocate(/obj/mecha/working/ripley, T)
	var/obj/item/mecha_parts/mecha_equipment/booster/B = allocate(/obj/item/mecha_parts/mecha_equipment/booster, M)
	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human, T)
	var/obj/item/weapon/tank/plasma/PT = allocate(/obj/item/weapon/tank/plasma, T)
	H.put_in_hands(PT)
	M.attackby(PT, H)
	if(B.fuel_tank)
		TEST_FAIL("A tank was loaded into a booster while the exosuit was not in maintenance.")
	M.state = STATE_BOLTSOPENED
	M.attackby(PT, H)
	if(B.fuel_tank != PT || PT.loc != B)
		TEST_FAIL("A tank was not loaded into the booster in maintenance.")
	var/obj/item/weapon/tank/plasma/PT2 = allocate(/obj/item/weapon/tank/plasma, T)
	H.put_in_hands(PT2)
	var/log_before = M.log.len
	M.attackby(PT2, H)
	if(B.fuel_tank != PT || PT2.loc == B)
		TEST_FAIL("A second tank replaced the loaded one.")
	if(M.log.len != log_before)
		TEST_FAIL("A second tank went on to hit the exosuit after the booster refused it.")
	var/list/pryable = B.get_pryable_parts()
	if(!pryable || pryable["[B.name] fuel tank"] != PT)
		TEST_FAIL("The loaded tank was not offered as a part to pry out.")

/datum/unit_test/mecha_booster_destroy_drops_tank/start()
	var/turf/T = get_test_centre()
	var/obj/mecha/working/ripley/M = allocate(/obj/mecha/working/ripley, T)
	var/obj/item/mecha_parts/mecha_equipment/booster/B = allocate(/obj/item/mecha_parts/mecha_equipment/booster, M)
	unit_test_mecha_tank(B, MECHA_TEST_BEST_PLASMA)
	var/obj/item/weapon/tank/PT = B.fuel_tank
	qdel(B)
	if(QDELETED(PT) || PT.loc != T)
		TEST_FAIL("Destroying the booster did not drop its fuel tank on the turf.")

/datum/unit_test/mecha_assault_boost_moves_and_burns_fuel/start()
	var/turf/T = get_test_centre()
	var/obj/mecha/working/ripley/M = allocate(/obj/mecha/working/ripley, T)
	var/obj/item/mecha_parts/mecha_equipment/booster/B = allocate(/obj/item/mecha_parts/mecha_equipment/booster, M)
	M.occupant = allocate(/mob/living/carbon/human, T)
	M.dir = EAST
	unit_test_mecha_tank(B, MECHA_TEST_BEST_PLASMA)
	var/moles_before = B.fuel_tank.air_contents.total_moles()
	if(!unit_test_mecha_assault(B))
		TEST_FAIL("A fuelled booster refused to fire an Assault Boost.")
	if(M.loc != get_step(T, EAST))
		TEST_FAIL("The first boost step did not move the exosuit one tile east.")
	if(M.active_boost != B.booster)
		TEST_FAIL("The exosuit did not record the boost carrying it.")
	if(abs(moles_before - B.fuel_tank.air_contents.total_moles() - MECHA_ASSAULT_BOOST_CHARGE) > 0.001)
		TEST_FAIL("The Assault Boost did not take exactly [MECHA_ASSAULT_BOOST_CHARGE] moles from the fuel tank.")
	B.booster.end_boost()
	if(M.active_boost)
		TEST_FAIL("Ending the boost left the exosuit marked as boosting.")
	M.occupant = null

/datum/unit_test/mecha_quick_boost_strafes/start()
	var/turf/T = get_test_centre()
	var/obj/mecha/working/ripley/M = allocate(/obj/mecha/working/ripley, T)
	var/obj/item/mecha_parts/mecha_equipment/booster/B = allocate(/obj/item/mecha_parts/mecha_equipment/booster, M)
	M.occupant = allocate(/mob/living/carbon/human, T)
	M.dir = NORTH
	unit_test_mecha_tank(B, MECHA_TEST_BEST_PLASMA)
	if(!unit_test_mecha_arm_quick(B))
		TEST_FAIL("A fuelled booster refused to arm a Quick Boost.")
	M.domove(EAST)
	if(M.loc != get_step(T, EAST))
		TEST_FAIL("The Quick Boost did not move the exosuit one tile east.")
	if(M.dir != NORTH)
		TEST_FAIL("The Quick Boost turned the exosuit.")
	var/turf/boosted = M.loc
	if(M.domove(WEST) || M.loc != boosted)
		TEST_FAIL("The exosuit accepted a move while the boost was carrying it.")
	B.booster.end_boost()
	M.occupant = null

/datum/unit_test/mecha_ram_mob_knocks_down/start()
	var/turf/T = get_test_centre()
	var/obj/mecha/working/ripley/M = allocate(/obj/mecha/working/ripley, T)
	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human, get_step(T, EAST))
	if(!M.ram_mob(H))
		TEST_FAIL("Ramming a human did not report a knockdown.")
	if(H.knockdown <= 0)
		TEST_FAIL("The rammed human was not knocked down.")
	if(abs(H.getBruteLoss() - 5) > 0.01)
		TEST_FAIL("A plain ram did [H.getBruteLoss()] brute instead of 5.")

/datum/unit_test/mecha_ram_mob_is_logged/start()
	var/turf/T = get_test_centre()
	var/obj/mecha/working/ripley/M = allocate(/obj/mecha/working/ripley, T)
	var/mob/living/carbon/human/pilot = allocate(/mob/living/carbon/human, T)
	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human, get_step(T, EAST))
	M.ram_mob(H)
	if(length(H.attack_log))
		TEST_FAIL("A ram with nobody at the controls was logged against a pilot.")
	M.occupant = pilot
	M.ram_mob(H)
	if(!findtext(pilot.attack_log.Join(" "), "rammed") || !findtext(H.attack_log.Join(" "), "rammed"))
		TEST_FAIL("A pilot's ram was not in both attack logs.")
	M.occupant = null

/datum/unit_test/mecha_booster_spells_follow_module/start()
	var/turf/T = get_test_centre()
	var/obj/mecha/working/ripley/M = allocate(/obj/mecha/working/ripley, T)
	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human, T)
	M.occupant = H
	var/obj/item/mecha_parts/mecha_equipment/booster/B = allocate(/obj/item/mecha_parts/mecha_equipment/booster, M)
	if(!B.extra_spells || B.extra_spells.len != 2)
		TEST_FAIL("The booster did not create its two ability buttons.")
		M.occupant = null
		return
	var/list/spells = B.extra_spells.Copy()
	for(var/spell/S in spells)
		if(!(S in H.spell_list))
			TEST_FAIL("[S.name] did not reach the pilot when the booster was attached.")
	B.detach(T)
	for(var/spell/S in spells)
		if(S in H.spell_list)
			TEST_FAIL("[S.name] stayed on the pilot after the booster was detached.")
	if(B.extra_spells)
		TEST_FAIL("The detached booster kept its ability buttons.")
	M.occupant = null

/datum/unit_test/mecha_durand_defence_blocks_boost/start()
	var/turf/T = get_test_centre()
	var/obj/mecha/combat/durand/M = allocate(/obj/mecha/combat/durand, T)
	var/obj/item/mecha_parts/mecha_equipment/booster/B = allocate(/obj/item/mecha_parts/mecha_equipment/booster, M)
	M.occupant = allocate(/mob/living/carbon/human, T)
	M.dir = EAST
	unit_test_mecha_tank(B, MECHA_TEST_BEST_PLASMA)
	M.defence = FALSE
	if(!unit_test_mecha_assault(B))
		TEST_FAIL("A fuelled Durand outside defence mode refused an Assault Boost.")
	B.booster.end_boost()
	M.forceMove(T)
	M.defence = TRUE
	if(unit_test_mecha_assault(B))
		TEST_FAIL("A Durand in defence mode fired an Assault Boost.")
	if(M.loc != T)
		TEST_FAIL("A Durand in defence mode moved.")
	M.occupant = null

/datum/unit_test/mecha_marauders_reject_booster/start()
	var/turf/T = get_test_centre()
	var/obj/item/mecha_parts/mecha_equipment/booster/B = allocate(/obj/item/mecha_parts/mecha_equipment/booster, T)
	for(var/marauder_type in list(/obj/mecha/combat/marauder, /obj/mecha/combat/marauder/seraph, /obj/mecha/combat/marauder/mauler))
		var/obj/mecha/combat/M = allocate(marauder_type, T)
		if(B.can_attach(M))
			TEST_FAIL("A [marauder_type] accepted a booster module.")
	var/obj/mecha/combat/durand/D = allocate(/obj/mecha/combat/durand, T)
	if(!B.can_attach(D))
		TEST_FAIL("A Durand refused a booster module.")

/datum/unit_test/mecha_boost_verbs_follow_module/start()
	var/turf/T = get_test_centre()
	var/obj/mecha/working/ripley/M = allocate(/obj/mecha/working/ripley, T)
	if((/obj/mecha/verb/quick_boost in M.verbs) || (/obj/mecha/verb/assault_boost in M.verbs))
		TEST_FAIL("An exosuit without a booster offered the boost verbs.")
	var/obj/item/mecha_parts/mecha_equipment/booster/B = allocate(/obj/item/mecha_parts/mecha_equipment/booster, M)
	if(!(/obj/mecha/verb/quick_boost in M.verbs) || !(/obj/mecha/verb/assault_boost in M.verbs))
		TEST_FAIL("Fitting a booster did not offer the boost verbs.")
	B.detach(T)
	if((/obj/mecha/verb/quick_boost in M.verbs) || (/obj/mecha/verb/assault_boost in M.verbs))
		TEST_FAIL("Removing the booster left the boost verbs.")

/datum/unit_test/mecha_boost_verb_casts_spell/start()
	var/turf/T = get_test_centre()
	var/obj/mecha/working/ripley/M = allocate(/obj/mecha/working/ripley, T)
	var/obj/item/mecha_parts/mecha_equipment/booster/B = allocate(/obj/item/mecha_parts/mecha_equipment/booster, M)
	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human, T)
	M.occupant = H
	M.dir = EAST
	unit_test_mecha_tank(B, MECHA_TEST_BEST_PLASMA)
	M.refresh_spells()
	var/spell/mech/booster/assault/S = locate() in B.extra_spells
	usr = H
	M.assault_boost()
	usr = null
	if(M.loc != get_step(T, EAST))
		TEST_FAIL("The Assault Boost verb did not move the exosuit east.")
	if(S.charge_counter)
		TEST_FAIL("The Assault Boost verb did not start the button's cooldown.")
	B.booster.end_boost()
	M.occupant = null

/datum/unit_test/mecha_boost_good_mix_full_thrust/start()
	var/turf/T = get_test_centre()
	var/obj/mecha/working/ripley/M = allocate(/obj/mecha/working/ripley, T)
	var/obj/item/mecha_parts/mecha_equipment/booster/B = allocate(/obj/item/mecha_parts/mecha_equipment/booster, M)
	M.occupant = allocate(/mob/living/carbon/human, T)
	M.dir = EAST
	unit_test_mecha_tank(B, MECHA_TEST_BEST_PLASMA)
	unit_test_mecha_assault(B)
	if(M.loc != get_step(T, EAST))
		TEST_FAIL("The best mix did not move the exosuit.")
	var/max_tiles = MECHA_ASSAULT_BOOST_MIN_TILES + MECHA_ASSAULT_BOOST_EXTRA_TILES
	if(B.booster.steps_left != max_tiles - 1 || B.booster.step_delay != MECHA_BOOST_FASTEST_STEP)
		TEST_FAIL("The best mix left [B.booster.steps_left] steps at [B.booster.step_delay] ds per step instead of [max_tiles - 1] at [MECHA_BOOST_FASTEST_STEP].")
	var/spell/mech/booster/assault/S = locate() in B.extra_spells
	var/slowest_for_95 = MECHA_ASSAULT_BOOST_MIN_COOLDOWN + 0.05 * (MECHA_ASSAULT_BOOST_MAX_COOLDOWN - MECHA_ASSAULT_BOOST_MIN_COOLDOWN)
	if(S.charge_cooldown_max > slowest_for_95)
		TEST_FAIL("The best mix gave a [S.charge_cooldown_max] ds cooldown, so its thrust is under 95% (limit [slowest_for_95] ds).")
	B.booster.end_boost()
	M.occupant = null

/datum/unit_test/mecha_boost_diluted_mix_less_thrust/start()
	var/turf/T = get_test_centre()
	var/obj/mecha/working/ripley/M = allocate(/obj/mecha/working/ripley, T)
	var/obj/item/mecha_parts/mecha_equipment/booster/B = allocate(/obj/item/mecha_parts/mecha_equipment/booster, M)
	M.occupant = allocate(/mob/living/carbon/human, T)
	M.dir = EAST
	unit_test_mecha_tank(B, MECHA_TEST_BEST_PLASMA * 0.5, 0.5)
	unit_test_mecha_assault(B)
	var/max_tiles = MECHA_ASSAULT_BOOST_MIN_TILES + MECHA_ASSAULT_BOOST_EXTRA_TILES
	//Thrust is about 0.254: 5 tiles, 2 ds a step, with the first step taken.
	if(B.booster.steps_left != 4 || B.booster.step_delay != 2)
		TEST_FAIL("A mix diluted with nitrogen left [B.booster.steps_left] steps at [B.booster.step_delay] ds per step instead of 4 at 2 (max [max_tiles] tiles).")
	var/spell/mech/booster/assault/S = locate() in B.extra_spells
	//100 ds at no thrust, 40 at full: 84.76 rounds to 85, where flooring gives 84.
	if(S.charge_cooldown_max != 85)
		TEST_FAIL("A mix at about 25% thrust gave a [S.charge_cooldown_max] ds cooldown instead of 85.")
	B.booster.end_boost()
	M.occupant = null

/datum/unit_test/mecha_boost_pure_oxygen_fizzles/start()
	var/turf/T = get_test_centre()
	var/obj/mecha/working/ripley/M = allocate(/obj/mecha/working/ripley, T)
	var/obj/item/mecha_parts/mecha_equipment/booster/B = allocate(/obj/item/mecha_parts/mecha_equipment/booster, M)
	M.occupant = allocate(/mob/living/carbon/human, T)
	M.dir = EAST
	unit_test_mecha_tank(B, 0)
	var/moles_before = B.fuel_tank.air_contents.total_moles()
	unit_test_mecha_assault(B)
	if(M.loc != T || M.active_boost)
		TEST_FAIL("Pure oxygen moved the exosuit.")
	if(B.booster.steps_left)
		TEST_FAIL("Pure oxygen left [B.booster.steps_left] steps instead of fizzling.")
	if(abs(moles_before - B.fuel_tank.air_contents.total_moles() - MECHA_ASSAULT_BOOST_CHARGE) > 0.001)
		TEST_FAIL("The fizzled boost did not still burn its charge.")
	M.occupant = null

/datum/unit_test/mecha_boost_vents_exhaust/start()
	var/turf/T = get_test_centre()
	var/obj/mecha/working/ripley/M = allocate(/obj/mecha/working/ripley, T)
	var/obj/item/mecha_parts/mecha_equipment/booster/B = allocate(/obj/item/mecha_parts/mecha_equipment/booster, M)
	M.occupant = allocate(/mob/living/carbon/human, T)
	M.dir = EAST
	unit_test_mecha_tank(B, MECHA_TEST_BEST_PLASMA)
	var/datum/gas_mixture/air = T.return_air()
	var/carbon_before = air[GAS_CARBON]
	unit_test_mecha_assault(B)
	if(air[GAS_CARBON] <= carbon_before)
		TEST_FAIL("The boost's exhaust did not reach the tile the exosuit left.")
	B.booster.end_boost()
	M.occupant = null

/datum/unit_test/mecha_boost_cooldown_follows_mix/start()
	var/turf/T = get_test_centre()
	var/obj/mecha/working/ripley/M = allocate(/obj/mecha/working/ripley, T)
	var/obj/item/mecha_parts/mecha_equipment/booster/B = allocate(/obj/item/mecha_parts/mecha_equipment/booster, M)
	M.occupant = allocate(/mob/living/carbon/human, T)
	M.dir = EAST
	var/spell/mech/booster/assault/S = locate() in B.extra_spells
	unit_test_mecha_tank(B, MECHA_TEST_BEST_PLASMA)
	unit_test_mecha_assault(B)
	B.booster.end_boost()
	M.forceMove(T)
	if(S.charge_cooldown_max != MECHA_ASSAULT_BOOST_MIN_COOLDOWN || S.charge_counter >= S.charge_cooldown_max)
		TEST_FAIL("The best mix gave a [S.charge_cooldown_max] ds cooldown with [S.charge_counter] elapsed instead of [MECHA_ASSAULT_BOOST_MIN_COOLDOWN].")
	var/best_cooldown = S.charge_cooldown_max
	unit_test_mecha_tank(B, MECHA_TEST_BEST_PLASMA * 0.5, 0.5)
	unit_test_mecha_assault(B)
	B.booster.end_boost()
	M.forceMove(T)
	if(S.charge_cooldown_max <= best_cooldown)
		TEST_FAIL("A diluted mix did not give a longer cooldown than the best mix.")
	unit_test_mecha_tank(B, 0)
	unit_test_mecha_assault(B)
	if(S.charge_cooldown_max != MECHA_ASSAULT_BOOST_MAX_COOLDOWN)
		TEST_FAIL("A fizzle gave a [S.charge_cooldown_max] ds cooldown instead of [MECHA_ASSAULT_BOOST_MAX_COOLDOWN].")
	M.occupant = null

/datum/unit_test/mecha_quick_arm_takes_no_cooldown/start()
	var/turf/T = get_test_centre()
	var/obj/mecha/working/ripley/M = allocate(/obj/mecha/working/ripley, T)
	var/obj/item/mecha_parts/mecha_equipment/booster/B = allocate(/obj/item/mecha_parts/mecha_equipment/booster, M)
	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human, T)
	M.occupant = H
	unit_test_mecha_tank(B, MECHA_TEST_BEST_PLASMA)
	M.refresh_spells()
	var/spell/mech/booster/quick/S = locate() in B.extra_spells
	S.perform(H)
	if(!B.booster.quick_armed_until)
		TEST_FAIL("The Quick Boost button did not arm the boost.")
	if(S.charge_counter != S.charge_cooldown_max)
		TEST_FAIL("Arming the Quick Boost started a cooldown.")
	M.occupant = null

/datum/unit_test/mecha_assault_boost_cooldown_is_enforced/start()
	var/turf/T = get_test_centre()
	var/obj/mecha/working/ripley/M = allocate(/obj/mecha/working/ripley, T)
	var/obj/item/mecha_parts/mecha_equipment/booster/B = allocate(/obj/item/mecha_parts/mecha_equipment/booster, M)
	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human, T)
	M.occupant = H
	M.dir = EAST
	unit_test_mecha_tank(B, MECHA_TEST_BEST_PLASMA)
	M.refresh_spells()
	var/spell/mech/booster/assault/S = locate() in B.extra_spells
	S.perform(H)
	B.booster.end_boost()
	M.forceMove(T)
	var/fuel = B.booster.get_fuel().total_moles()
	S.perform(H)
	if(M.loc != T || M.active_boost || B.booster.get_fuel().total_moles() != fuel)
		TEST_FAIL("The Assault Boost button fired again during its cooldown.")
	usr = H
	M.assault_boost()
	usr = null
	if(M.loc != T || M.active_boost || B.booster.get_fuel().total_moles() != fuel)
		TEST_FAIL("The Assault Boost verb fired again during its cooldown.")
	S.charge_counter = S.charge_cooldown_max
	S.perform(H)
	if(M.loc == T)
		TEST_FAIL("The Assault Boost did not fire again once its cooldown was over.")
	B.booster.end_boost()
	M.occupant = null

/datum/unit_test/mecha_quick_boost_cooldown_is_enforced/start()
	var/turf/T = get_test_centre()
	var/obj/mecha/working/ripley/M = allocate(/obj/mecha/working/ripley, T)
	var/obj/item/mecha_parts/mecha_equipment/booster/B = allocate(/obj/item/mecha_parts/mecha_equipment/booster, M)
	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human, T)
	M.occupant = H
	M.dir = EAST
	unit_test_mecha_tank(B, MECHA_TEST_BEST_PLASMA)
	M.refresh_spells()
	var/spell/mech/booster/quick/S = locate() in B.extra_spells
	S.perform(H)
	M.domove(EAST)
	B.booster.end_boost()
	M.forceMove(T)
	S.perform(H)
	if(B.booster.quick_armed_until)
		TEST_FAIL("The Quick Boost armed during its cooldown.")
	usr = H
	M.quick_boost()
	usr = null
	if(B.booster.quick_armed_until)
		TEST_FAIL("The Quick Boost verb armed during its cooldown.")
	S.charge_counter = S.charge_cooldown_max
	S.perform(H)
	if(!B.booster.quick_armed_until)
		TEST_FAIL("The Quick Boost did not arm once its cooldown was over.")
	M.occupant = null

/datum/unit_test/mecha_quick_boost_does_not_ram/start()
	var/turf/T = get_test_centre()
	var/obj/mecha/working/ripley/M = allocate(/obj/mecha/working/ripley, T)
	var/obj/item/mecha_parts/mecha_equipment/booster/B = allocate(/obj/item/mecha_parts/mecha_equipment/booster, M)
	M.occupant = allocate(/mob/living/carbon/human, T)
	unit_test_mecha_tank(B, MECHA_TEST_BEST_PLASMA)
	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human, get_step(T, EAST))
	M.dir = EAST
	unit_test_mecha_arm_quick(B)
	M.domove(EAST)
	B.booster.end_boost()
	if(H.getBruteLoss() || H.knockdown || H.stunned)
		TEST_FAIL("A Quick Boost hurt or floored the mob in its way (brute [H.getBruteLoss()]).")
	M.occupant = null

/datum/unit_test/mecha_assault_boost_stopped_by_border_window/start()
	var/turf/T = get_test_centre()
	var/obj/mecha/working/ripley/M = allocate(/obj/mecha/working/ripley, T)
	var/obj/item/mecha_parts/mecha_equipment/booster/B = allocate(/obj/item/mecha_parts/mecha_equipment/booster, M)
	M.occupant = allocate(/mob/living/carbon/human, T)
	unit_test_mecha_tank(B, MECHA_TEST_BEST_PLASMA)
	var/turf/E = get_step(T, EAST)
	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human, E)
	var/obj/structure/window/reinforced/W = allocate(/obj/structure/window/reinforced, E)
	W.dir = WEST
	M.dir = EAST
	unit_test_mecha_assault(B)
	B.booster.end_boost()
	if(H.getBruteLoss())
		TEST_FAIL("An Assault Boost rammed a mob through a window on the shared edge ([H.getBruteLoss()] brute).")
	M.forceMove(T)
	M.occupant = null

/datum/unit_test/mecha_quick_boost_beats_earlier_jetpack/start()
	var/turf/T = get_test_centre()
	var/obj/mecha/working/ripley/M = allocate(/obj/mecha/working/ripley, T)
	var/obj/item/mecha_parts/mecha_equipment/jetpack/J = allocate(/obj/item/mecha_parts/mecha_equipment/jetpack, M)
	var/obj/item/mecha_parts/mecha_equipment/booster/B = allocate(/obj/item/mecha_parts/mecha_equipment/booster, M)
	M.occupant = allocate(/mob/living/carbon/human, T)
	unit_test_mecha_tank(B, MECHA_TEST_BEST_PLASMA)
	J.set_active(TRUE)
	M.dir = EAST
	unit_test_mecha_arm_quick(B)
	M.domove(EAST)
	if(M.active_boost != B.booster)
		TEST_FAIL("A jetpack fitted before the booster swallowed the armed Quick Boost.")
	B.booster.end_boost()
	M.occupant = null

/datum/unit_test/mecha_booster_spell_destroy_ends_cooldown/start()
	var/turf/T = get_test_centre()
	var/obj/mecha/working/ripley/M = allocate(/obj/mecha/working/ripley, T)
	var/obj/item/mecha_parts/mecha_equipment/booster/B = allocate(/obj/item/mecha_parts/mecha_equipment/booster, M)
	M.occupant = allocate(/mob/living/carbon/human, T)
	M.dir = EAST
	unit_test_mecha_tank(B, MECHA_TEST_BEST_PLASMA)
	var/spell/mech/booster/assault/S = locate() in B.extra_spells
	unit_test_mecha_assault(B)
	B.booster.end_boost()
	if(S.charge_counter >= S.charge_cooldown_max)
		TEST_FAIL("The spell was not cooling down before the module was destroyed.")
	qdel(B)
	if(S.charge_counter < S.charge_cooldown_max)
		TEST_FAIL("Destroying the module left its spell mid-cooldown.")
	M.occupant = null

/datum/unit_test/mecha_tank_loads_despite_other_modules/start()
	var/turf/T = get_test_centre()
	var/obj/mecha/working/ripley/M = allocate(/obj/mecha/working/ripley, T)
	allocate(/obj/item/mecha_parts/mecha_equipment/anticcw_armor_booster, M)
	var/obj/item/mecha_parts/mecha_equipment/booster/B = allocate(/obj/item/mecha_parts/mecha_equipment/booster, M)
	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human, T)
	var/obj/item/weapon/tank/plasma/PT = allocate(/obj/item/weapon/tank/plasma, T)
	H.put_in_hands(PT)
	M.state = STATE_BOLTSOPENED
	M.attackby(PT, H)
	if(B.fuel_tank != PT)
		TEST_FAIL("A module fitted before the booster swallowed the tank.")

/datum/unit_test/proc/unit_test_mecha_assault(obj/item/mecha_parts/mecha_equipment/booster/B)
	var/spell/mech/booster/assault/S = locate() in B.extra_spells
	if(!(S in B.chassis.occupant.spell_list))
		B.chassis.refresh_spells()
	var/fuel_before = B.booster.get_fuel()?.total_moles()
	S.charge_counter = S.charge_cooldown_max
	S.perform(B.chassis.occupant)
	return B.booster.get_fuel()?.total_moles() != fuel_before

/datum/unit_test/proc/unit_test_mecha_arm_quick(obj/item/mecha_parts/mecha_equipment/booster/B)
	var/spell/mech/booster/quick/S = locate() in B.extra_spells
	if(!(S in B.chassis.occupant.spell_list))
		B.chassis.refresh_spells()
	B.booster.quick_armed_until = 0
	S.charge_counter = S.charge_cooldown_max
	S.perform(B.chassis.occupant)
	return B.booster.quick_armed_until > 0

/datum/unit_test/proc/unit_test_mecha_bump(obj/mecha/M, obj/item/mecha_parts/mecha_equipment/booster/B, atom/expected, label)
	var/turf/start = M.loc
	B.booster.blocker = null
	M.active_boost = B.booster
	var/moved = step(M, EAST)
	M.active_boost = null
	if(B.booster.blocker != expected)
		TEST_FAIL("[label] was not what stopped the boost's step ([B.booster.blocker ? B.booster.blocker.type : "nothing"]; step returned [moved], exosuit now at [M.x],[M.y] from [start.x],[start.y]).")
	M.forceMove(start)

/datum/unit_test/mecha_boost_step_records_blocker/start()
	var/turf/T = get_test_centre()
	var/obj/mecha/working/ripley/M = allocate(/obj/mecha/working/ripley, T)
	var/obj/item/mecha_parts/mecha_equipment/booster/B = allocate(/obj/item/mecha_parts/mecha_equipment/booster, M)
	var/turf/ahead = get_step(T, EAST)
	var/obj/structure/window/reinforced/leaving = allocate(/obj/structure/window/reinforced, T)
	leaving.change_dir(EAST)
	unit_test_mecha_bump(M, B, leaving, "A border window on the exosuit's own tile")
	qdel(leaving)
	var/obj/structure/window/reinforced/entering = allocate(/obj/structure/window/reinforced, ahead)
	entering.change_dir(WEST)
	unit_test_mecha_bump(M, B, entering, "A border window facing the exosuit")
	qdel(entering)
	var/obj/structure/table/table = allocate(/obj/structure/table, ahead)
	unit_test_mecha_bump(M, B, table, "A table")
	qdel(table)
	var/mob/living/carbon/monkey/K = allocate(/mob/living/carbon/monkey, ahead)
	K.anchored = TRUE
	unit_test_mecha_bump(M, B, K, "A monkey that stays put")
	qdel(K)
	var/turf/wall = unit_test_mecha_wall(T, EAST, /turf/simulated/wall)
	unit_test_mecha_bump(M, B, wall, "A wall")

/datum/unit_test/mecha_tank_loads_despite_prober/start()
	var/turf/T = get_test_centre()
	var/obj/mecha/working/ripley/M = allocate(/obj/mecha/working/ripley, T)
	allocate(/obj/item/mecha_parts/mecha_equipment/tool/ayy/prober, M)
	var/obj/item/mecha_parts/mecha_equipment/booster/B = allocate(/obj/item/mecha_parts/mecha_equipment/booster, M)
	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human, T)
	var/obj/item/weapon/tank/plasma/PT = allocate(/obj/item/weapon/tank/plasma, T)
	H.put_in_hands(PT)
	M.state = STATE_BOLTSOPENED
	M.attackby(PT, H)
	if(B.fuel_tank != PT)
		TEST_FAIL("A prober fitted before the booster swallowed the tank.")

/datum/unit_test/mecha_fizzle_vents_without_sparking/start()
	var/turf/T = get_test_centre()
	var/obj/mecha/working/ripley/M = allocate(/obj/mecha/working/ripley, T)
	var/obj/item/mecha_parts/mecha_equipment/booster/B = allocate(/obj/item/mecha_parts/mecha_equipment/booster, M)
	M.occupant = allocate(/mob/living/carbon/human, T)
	M.dir = EAST
	var/datum/gas_mixture/air = T.return_air()
	air.adjust_multi(GAS_PLASMA, 20, GAS_OXYGEN, 20)
	unit_test_mecha_tank(B, 0)
	unit_test_mecha_assault(B)
	if(locate(/obj/effect/fire) in T)
		TEST_FAIL("A fizzled boost set the air on fire.")
	unit_test_mecha_tank(B, MECHA_TEST_BEST_PLASMA)
	B.booster.end_boost()
	unit_test_mecha_assault(B)
	if(!(locate(/obj/effect/fire) in T))
		TEST_FAIL("The test air did not ignite from a good boost, so the fizzle check proves nothing.")
	B.booster.end_boost()
	M.occupant = null

/datum/unit_test/proc/unit_test_underlays(atom/A, icon_state)
	var/list/found = list()
	for(var/I in A.underlays)
		if(I:icon_state == icon_state)
			found += I
	return found

/datum/unit_test/mecha_assault_exhaust_underlay/start()
	var/turf/T = get_test_centre()
	var/obj/mecha/working/ripley/M = allocate(/obj/mecha/working/ripley, T)
	var/obj/item/mecha_parts/mecha_equipment/booster/B = allocate(/obj/item/mecha_parts/mecha_equipment/booster, M)
	M.occupant = allocate(/mob/living/carbon/human, T)
	M.dir = NORTH
	M.underlays += image('icons/mecha/mecha_equipment.dmi', icon_state = "mecha_equip")
	unit_test_mecha_tank(B, MECHA_TEST_BEST_PLASMA)
	unit_test_mecha_assault(B)
	var/list/exhaust = unit_test_underlays(M, "mecha_boost_assault")
	if(exhaust.len != 1)
		TEST_FAIL("An Assault Boost put [exhaust.len] exhaust underlays on the exosuit instead of one.")
	else
		var/I = exhaust[1]
		if(I:dir != NORTH || I:pixel_y != -MECHA_BOOST_EXHAUST_END || I:pixel_x)
			TEST_FAIL("The exhaust is not placed behind a northward boost (dir [I:dir], offset [I:pixel_x],[I:pixel_y]).")
	if(M.dir != NORTH)
		TEST_FAIL("The exhaust turned the exosuit.")
	B.booster.end_boost()
	if(unit_test_underlays(M, "mecha_boost_assault").len)
		TEST_FAIL("Ending the boost left its exhaust underlay.")
	if(unit_test_underlays(M, "mecha_equip").len != 1 || M.underlays.len != 1)
		TEST_FAIL("Removing the exhaust touched another underlay.")
	M.occupant = null

/datum/unit_test/mecha_quick_exhaust_underlay_hides/start()
	var/turf/T = get_test_centre()
	var/obj/mecha/working/ripley/M = allocate(/obj/mecha/working/ripley, T)
	var/obj/item/mecha_parts/mecha_equipment/booster/B = allocate(/obj/item/mecha_parts/mecha_equipment/booster, M)
	M.occupant = allocate(/mob/living/carbon/human, T)
	M.dir = NORTH
	M.underlays += image('icons/mecha/mecha_equipment.dmi', icon_state = "mecha_equip")
	unit_test_mecha_tank(B, MECHA_TEST_BEST_PLASMA)
	unit_test_mecha_arm_quick(B)
	M.domove(EAST)
	var/list/exhaust = unit_test_underlays(M, "mecha_boost_quick")
	if(exhaust.len != 1)
		TEST_FAIL("A Quick Boost put [exhaust.len] exhaust underlays on the exosuit instead of one.")
	else
		var/I = exhaust[1]
		if(I:dir != EAST || I:pixel_x != -MECHA_BOOST_EXHAUST_SIDE || I:pixel_y)
			TEST_FAIL("The exhaust is not placed behind an eastward boost (dir [I:dir], offset [I:pixel_x],[I:pixel_y]).")
	for(var/image/I in B.booster.exhausts)
		B.booster.hide_exhaust(I)
	if(unit_test_underlays(M, "mecha_boost_quick").len)
		TEST_FAIL("Hiding the exhaust left the Quick Boost underlay.")
	if(unit_test_underlays(M, "mecha_equip").len != 1 || M.underlays.len != 1)
		TEST_FAIL("Hiding the exhaust touched another underlay.")
	B.booster.end_boost()
	M.occupant = null

/datum/unit_test/mecha_fizzle_exhaust_underlay/start()
	var/turf/T = get_test_centre()
	var/obj/mecha/working/ripley/M = allocate(/obj/mecha/working/ripley, T)
	var/obj/item/mecha_parts/mecha_equipment/booster/B = allocate(/obj/item/mecha_parts/mecha_equipment/booster, M)
	M.occupant = allocate(/mob/living/carbon/human, T)
	M.dir = EAST
	unit_test_mecha_tank(B, 0)
	unit_test_mecha_assault(B)
	if(M.loc != T)
		TEST_FAIL("A fizzle moved the exosuit.")
	var/list/exhaust = unit_test_underlays(M, "mecha_boost_fizzle")
	if(exhaust.len != 1)
		TEST_FAIL("A fizzle put [exhaust.len] fizzle underlays on the exosuit instead of one.")
	else
		var/I = exhaust[1]
		if(I:dir != EAST)
			TEST_FAIL("The fizzle underlay faces [I:dir] instead of the boost direction.")
	for(var/image/I in B.booster.exhausts)
		B.booster.hide_exhaust(I)
	M.occupant = null

/datum/unit_test/mecha_booster_destroy_hides_exhaust/start()
	var/turf/T = get_test_centre()
	var/obj/mecha/working/ripley/M = allocate(/obj/mecha/working/ripley, T)
	var/obj/item/mecha_parts/mecha_equipment/booster/B = allocate(/obj/item/mecha_parts/mecha_equipment/booster, M)
	M.occupant = allocate(/mob/living/carbon/human, T)
	M.dir = EAST
	unit_test_mecha_tank(B, MECHA_TEST_BEST_PLASMA)
	unit_test_mecha_assault(B)
	qdel(B)
	if(M.underlays.len)
		TEST_FAIL("Destroying the booster mid-boost left [M.underlays.len] underlays on the exosuit.")
	M.occupant = null

/datum/unit_test/mecha_boost_thrust_ignores_fire_tuning/start()
	var/turf/T = get_test_centre()
	var/obj/mecha/working/ripley/M = allocate(/obj/mecha/working/ripley, T)
	var/obj/item/mecha_parts/mecha_equipment/booster/B = allocate(/obj/item/mecha_parts/mecha_equipment/booster, M)
	M.occupant = allocate(/mob/living/carbon/human, T)
	M.dir = EAST
	unit_test_mecha_tank(B, MECHA_TEST_BEST_PLASMA)
	var/spell/mech/booster/assault/S = locate() in B.extra_spells
	var/original = ZAS_fuel_energy_release_rate
	ZAS_fuel_energy_release_rate = 550000
	unit_test_mecha_assault(B)
	var/cooldown = S.charge_cooldown_max
	var/steps = B.booster.steps_left
	ZAS_fuel_energy_release_rate = original
	B.booster.end_boost()
	if(cooldown != MECHA_ASSAULT_BOOST_MIN_COOLDOWN || steps != MECHA_ASSAULT_BOOST_MIN_TILES + MECHA_ASSAULT_BOOST_EXTRA_TILES - 1)
		TEST_FAIL("With the fuel energy release at 550000 the best mix gave a [cooldown] ds cooldown and [steps] steps left, instead of full thrust.")
	M.occupant = null

/datum/unit_test/mecha_boost_messages_follow_thrust/start()
	var/turf/T = get_test_centre()
	var/obj/mecha/working/ripley/unit_test_message_sink/M = allocate(/obj/mecha/working/ripley/unit_test_message_sink, T)
	var/obj/item/mecha_parts/mecha_equipment/booster/B = allocate(/obj/item/mecha_parts/mecha_equipment/booster, M)
	M.occupant = allocate(/mob/living/carbon/human, T)
	M.dir = EAST
	unit_test_mecha_tank(B, MECHA_TEST_BEST_PLASMA)
	unit_test_mecha_assault(B)
	B.booster.end_boost()
	M.forceMove(T)
	if(!findtext(M.shown_messages.Join(" "), "Your thrusters roar!"))
		TEST_FAIL("The best mix did not make the thrusters roar: [M.shown_messages.Join(" ")].")
	M.shown_messages.Cut()
	unit_test_mecha_tank(B, MECHA_TEST_BEST_PLASMA * 0.5, 0.5)
	unit_test_mecha_assault(B)
	B.booster.end_boost()
	M.forceMove(T)
	if(!findtext(M.shown_messages.Join(" "), "Your thrusters cough and sputter."))
		TEST_FAIL("The diluted mix did not make the thrusters cough: [M.shown_messages.Join(" ")].")
	M.shown_messages.Cut()
	unit_test_mecha_tank(B, 0)
	unit_test_mecha_assault(B)
	if(!findtext(M.shown_messages.Join(" "), "Your thrusters fizzle out."))
		TEST_FAIL("Pure oxygen did not make the thrusters fizzle out: [M.shown_messages.Join(" ")].")
	M.shown_messages.Cut()
	for(var/nitrogen in list(0.1, 0.2, 0.3, 0.4))
		B.booster.end_boost()
		M.forceMove(T)
		unit_test_mecha_tank(B, MECHA_TEST_BEST_PLASMA * (1 - nitrogen), nitrogen)
		unit_test_mecha_assault(B)
	if(!findtext(M.shown_messages.Join(" "), "Your thrusters fire."))
		TEST_FAIL("No mix between the best and the diluted one made the thrusters fire: [M.shown_messages.Join(" ")].")
	M.occupant = null

/datum/unit_test/mecha_boost_tooltip_shows_last_burn/start()
	var/turf/T = get_test_centre()
	var/obj/mecha/working/ripley/M = allocate(/obj/mecha/working/ripley, T)
	var/obj/item/mecha_parts/mecha_equipment/booster/B = allocate(/obj/item/mecha_parts/mecha_equipment/booster, M)
	M.occupant = allocate(/mob/living/carbon/human, T)
	M.dir = EAST
	var/spell/mech/booster/assault/S = locate() in B.extra_spells
	if(findtext(S.generate_tooltip(), "Last burn"))
		TEST_FAIL("The tooltip described a burn before any.")
	unit_test_mecha_tank(B, MECHA_TEST_BEST_PLASMA)
	unit_test_mecha_assault(B)
	B.booster.end_boost()
	var/tooltip = S.generate_tooltip()
	if(!findtext(tooltip, "Last burn: 100% thrust, [MECHA_ASSAULT_BOOST_MIN_COOLDOWN / (1 SECONDS)] s cooldown."))
		TEST_FAIL("The tooltip did not describe the last burn: [tooltip].")
	if(!findtext(tooltip, "Cooldown: [S.charge_cooldown_max / 10] second"))
		TEST_FAIL("The tooltip's cooldown line does not match the spell's cooldown: [tooltip].")
	M.occupant = null

/datum/unit_test/proc/unit_test_exhaust_color(list/exhaust)
	if(!exhaust.len)
		return "missing"
	var/exhaust_underlay = exhaust[1]
	return exhaust_underlay:color

/datum/unit_test/mecha_exhaust_takes_the_gas_color/start()
	var/turf/T = get_test_centre()
	var/obj/mecha/working/ripley/M = allocate(/obj/mecha/working/ripley, T)
	var/obj/item/mecha_parts/mecha_equipment/booster/B = allocate(/obj/item/mecha_parts/mecha_equipment/booster, M)
	M.occupant = allocate(/mob/living/carbon/human, T)
	M.dir = EAST
	var/plasma_color = XGM.gases[GAS_PLASMA].color
	var/oxygen_color = XGM.gases[GAS_OXYGEN].color
	unit_test_mecha_tank(B, MECHA_TEST_BEST_PLASMA)
	unit_test_mecha_assault(B)
	var/list/exhaust = unit_test_underlays(M, "mecha_boost_assault")
	var/expected = BlendRGB(plasma_color, oxygen_color, 1 - MECHA_TEST_BEST_PLASMA)
	var/actual = unit_test_exhaust_color(exhaust)
	if(lowertext(actual) != lowertext(expected))
		TEST_FAIL("The best mix's exhaust is [actual] instead of [expected].")
	var/best_sum = 0
	for(var/channel in rgb2num(expected))
		best_sum += channel
	B.booster.end_boost()
	M.forceMove(T)
	unit_test_mecha_tank(B, MECHA_TEST_BEST_PLASMA * 0.5, 0.5)
	unit_test_mecha_assault(B)
	exhaust = unit_test_underlays(M, "mecha_boost_assault")
	var/diluted_sum = 0
	for(var/channel in rgb2num(unit_test_exhaust_color(exhaust)))
		diluted_sum += channel
	if(diluted_sum <= best_sum)
		TEST_FAIL("The nitrogen-diluted exhaust is not lighter than the best mix's (brightness [diluted_sum] against [best_sum]).")
	B.booster.end_boost()
	M.forceMove(T)
	unit_test_mecha_tank(B, 0)
	unit_test_mecha_assault(B)
	exhaust = unit_test_underlays(M, "mecha_boost_fizzle")
	actual = unit_test_exhaust_color(exhaust)
	if(lowertext(actual) != lowertext(oxygen_color))
		TEST_FAIL("The fizzle's exhaust is [actual] instead of the oxygen color [oxygen_color].")
	for(var/image/I in B.booster.exhausts)
		B.booster.hide_exhaust(I)
	M.occupant = null

/datum/unit_test/proc/unit_test_mecha_ram(obj/mecha/M, obj/item/mecha_parts/mecha_equipment/booster/B, turf/T)
	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human, get_step(T, EAST))
	var/list/organs = list()
	for(var/datum/organ/external/O in H.organs)
		organs[O] = O.internal_organs
		O.internal_organs = null //damage can hit an organ instead, at random
	M.dir = EAST
	unit_test_mecha_assault(B)
	B.booster.end_boost()
	M.forceMove(T)
	var/damage = H.getBruteLoss()
	for(var/datum/organ/external/O in organs)
		O.internal_organs = organs[O]
	return damage

/datum/unit_test/mecha_ram_damage_follows_thrust/start()
	var/turf/T = get_test_centre()
	var/obj/mecha/working/ripley/M = allocate(/obj/mecha/working/ripley, T)
	var/obj/item/mecha_parts/mecha_equipment/booster/B = allocate(/obj/item/mecha_parts/mecha_equipment/booster, M)
	M.occupant = allocate(/mob/living/carbon/human, T)
	unit_test_mecha_tank(B, MECHA_TEST_BEST_PLASMA)
	var/damage = unit_test_mecha_ram(M, B, T)
	if(abs(damage - MECHA_BOOST_RAM_MAX_DAMAGE) > 0.01)
		TEST_FAIL("An Assault Boost at full thrust rammed for [damage] brute instead of [MECHA_BOOST_RAM_MAX_DAMAGE].")
	unit_test_mecha_tank(B, MECHA_TEST_BEST_PLASMA * 0.5, 0.5)
	damage = unit_test_mecha_ram(M, B, T)
	var/expected = round(mix(MECHA_BOOST_RAM_MIN_DAMAGE, MECHA_BOOST_RAM_MAX_DAMAGE, 0.254), 1)
	if(abs(damage - expected) > 0.01)
		TEST_FAIL("An Assault Boost at about 25% thrust rammed for [damage] brute instead of [expected].")
	M.occupant = null

/datum/unit_test/proc/unit_test_pile_bunker(turf/T, armed = TRUE)
	var/obj/mecha/combat/gygax/M = allocate(/obj/mecha/combat/gygax, T)
	var/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/pile_bunker/P = allocate(/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/pile_bunker, M)
	M.occupant = allocate(/mob/living/carbon/human, T)
	M.dir = EAST
	if(armed)
		P.toggle_arm()
		P.finish_arming(M.occupant, P.arming_id)
	return P

/datum/unit_test/proc/unit_test_pile_bunker_rearm(obj/item/mecha_parts/mecha_equipment/weapon/ballistic/pile_bunker/P)
	P.chassis.equipment_cooldowns.Cut()
	P.set_ready_state(TRUE)
	if(!P.armed && !P.arming)
		P.toggle_arm()
	P.finish_arming(P.chassis.occupant, P.arming_id)

/datum/unit_test/mecha_pile_bunker_combat_only/start()
	var/turf/T = get_test_centre()
	var/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/pile_bunker/P = allocate(/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/pile_bunker, T)
	var/obj/mecha/working/ripley/R = allocate(/obj/mecha/working/ripley, T)
	var/obj/mecha/combat/gygax/G = allocate(/obj/mecha/combat/gygax, T)
	if(P.can_attach(R))
		TEST_FAIL("A Ripley accepted a pile bunker.")
	if(!P.can_attach(G))
		TEST_FAIL("A Gygax refused a pile bunker.")
	var/obj/mecha/combat/honker/H = allocate(/obj/mecha/combat/honker, T)
	var/obj/mecha/combat/roswell/W = allocate(/obj/mecha/combat/roswell, T)
	var/obj/mecha/combat/durand/D = allocate(/obj/mecha/combat/durand, T)
	if(P.can_attach(H))
		TEST_FAIL("A H.O.N.K. accepted a pile bunker.")
	if(P.can_attach(W))
		TEST_FAIL("A Roswell accepted a pile bunker.")
	if(!P.can_attach(D))
		TEST_FAIL("A Durand refused a pile bunker.")

/datum/unit_test/mecha_pile_bunker_arming_windup/start()
	var/turf/T = get_test_centre()
	var/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/pile_bunker/P = unit_test_pile_bunker(T, FALSE)
	var/mob/living/pilot = P.chassis.occupant
	var/spell/mech/pile_bunker/arm/S = locate() in P.extra_spells
	if(!S)
		TEST_FAIL("The pile bunker offered no Arm button.")
		return
	S.cast(list(pilot), pilot)
	if(!P.arming || P.armed)
		TEST_FAIL("Pressing Arm did not start the wind-up without arming at once (arming [P.arming], armed [P.armed]).")
	P.finish_arming(pilot, P.arming_id)
	if(P.arming || !P.armed || !P.pr_pile_bunker.active())
		TEST_FAIL("Finishing the wind-up left the bunker arming [P.arming], armed [P.armed], drain loop [P.pr_pile_bunker.active()].")
	if(P.chassis.selected != P)
		TEST_FAIL("Arming did not select the pile bunker.")
	S.cast(list(pilot), pilot)
	if(P.armed || P.arming)
		TEST_FAIL("Pressing Arm on an armed bunker did not stand it down.")
	P.chassis.occupant = null

/datum/unit_test/mecha_pile_bunker_wind_up_needs_pilot/start()
	var/turf/T = get_test_centre()
	var/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/pile_bunker/P = unit_test_pile_bunker(T, FALSE)
	var/mob/living/pilot = P.chassis.occupant
	P.toggle_arm()
	P.chassis.occupant = null
	P.finish_arming(pilot, P.arming_id)
	if(P.armed)
		TEST_FAIL("The bunker armed after the pilot had gone.")

/datum/unit_test/mecha_pile_bunker_armed_drain/start()
	var/turf/T = get_test_centre()
	var/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/pile_bunker/P = unit_test_pile_bunker(T)
	var/obj/mecha/M = P.chassis
	var/before = M.cell.charge
	P.pr_pile_bunker.process(P)
	if(before - M.cell.charge != MECHA_PILE_BUNKER_ARMED_DRAIN)
		TEST_FAIL("An armed bunker drew [before - M.cell.charge] charge in a tick instead of [MECHA_PILE_BUNKER_ARMED_DRAIN].")
	M.cell.charge = MECHA_PILE_BUNKER_ARMED_DRAIN - 1
	P.pr_pile_bunker.process(P)
	if(P.armed)
		TEST_FAIL("The bunker stayed armed with too little power to hold it.")
	M.occupant = null

/datum/unit_test/mecha_pile_bunker_disarms_when_pilot_leaves/start()
	var/turf/T = get_test_centre()
	var/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/pile_bunker/P = unit_test_pile_bunker(T)
	var/obj/mecha/M = P.chassis
	M.on_pilot_vacate(M.occupant)
	if(P.armed || P.pr_pile_bunker.active())
		TEST_FAIL("The bunker stayed armed after its pilot left.")
	unit_test_pile_bunker_rearm(P)
	P.detach(T)
	if(P.armed)
		TEST_FAIL("The bunker stayed armed after being detached.")

/datum/unit_test/mecha_pile_bunker_disarmed_click_does_nothing/start()
	var/turf/T = get_test_centre()
	var/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/pile_bunker/P = unit_test_pile_bunker(T, FALSE)
	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human, get_step(T, EAST))
	P.chassis.click_action(H, P.chassis.occupant)
	if(P.projectiles != MECHA_PILE_BUNKER_MAGAZINE || H.getBruteLoss())
		TEST_FAIL("A click with the bunker disarmed used a stake ([P.projectiles] left) or hurt the target ([H.getBruteLoss()] brute).")
	P.chassis.occupant = null

/datum/unit_test/mecha_pile_bunker_unbuckles_staked_mob/start()
	var/turf/T = get_test_centre()
	var/turf/E = get_step(T, EAST)
	var/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/pile_bunker/P = unit_test_pile_bunker(T)
	var/obj/mecha/M = P.chassis
	var/obj/structure/bed/chair/seat = allocate(/obj/structure/bed/chair, E)
	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human, E)
	seat.lock_atom(H, /datum/locking_category/buckle)
	if(H.locked_to != seat)
		TEST_FAIL("The test could not buckle the human to the chair.")
	M.click_action(H, M.occupant)
	if(H.locked_to || seat.is_locking(/datum/locking_category/buckle))
		TEST_FAIL("A staked mob was still buckled afterwards.")
	if(!H.getBruteLoss())
		TEST_FAIL("A stake on a buckled mob did no damage.")
	M.occupant = null

/datum/unit_test/mecha_pile_bunker_strikes_human/start()
	var/turf/T = get_test_centre()
	var/turf/E = get_step(T, EAST)
	var/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/pile_bunker/P = unit_test_pile_bunker(T)
	var/obj/mecha/M = P.chassis
	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human, E)
	H.equip_to_slot_or_del(new /obj/item/clothing/suit/armor/riot(H), slot_wear_suit)
	H.equip_to_slot_or_del(new /obj/item/clothing/head/helmet/tactical/riot(H), slot_head)
	var/datum/organ/external/chest = H.get_organ(LIMB_CHEST)
	var/list/organs = chest.internal_organs
	chest.internal_organs = null //a stake can damage an organ instead, at random
	M.click_action(H, M.occupant)
	chest.internal_organs = organs
	if(chest.brute_dam != MECHA_PILE_BUNKER_MOB_DAMAGE)
		TEST_FAIL("The stake did [chest.brute_dam] to an armored chest instead of [MECHA_PILE_BUNKER_MOB_DAMAGE].")
	if(!(locate(/datum/wound/cut) in chest.wounds))
		TEST_FAIL("The stake did not cut the chest.")
	if(P.projectiles != MECHA_PILE_BUNKER_MAGAZINE - 1 || P.armed)
		TEST_FAIL("A strike left [P.projectiles] stakes and the bunker armed [P.armed].")
	M.occupant = null

/datum/unit_test/mecha_pile_bunker_combo_scales_mob_damage/start()
	var/turf/T = get_test_centre()
	var/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/pile_bunker/P = unit_test_bunker_booster(T)
	var/obj/item/mecha_parts/mecha_equipment/booster/B = P.chassis.get_equipment(/obj/item/mecha_parts/mecha_equipment/booster)
	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human, get_step(T, EAST))
	var/datum/organ/external/chest = H.get_organ(LIMB_CHEST)
	var/list/organs = chest.internal_organs
	chest.internal_organs = null
	B.booster.last_assault_end = world.time
	B.booster.last_assault_thrust = 1
	P.chassis.click_action(H, P.chassis.occupant)
	chest.internal_organs = organs
	var/expected = MECHA_PILE_BUNKER_MOB_DAMAGE * (1 + MECHA_PILE_BUNKER_COMBO_BONUS)
	if(abs(chest.brute_dam - expected) > 1)
		TEST_FAIL("A full-thrust combo did [chest.brute_dam] to the chest instead of [expected].")
	P.chassis.occupant = null

/datum/unit_test/mecha_pile_bunker_ignores_mech_armor/start()
	var/turf/T = get_test_centre()
	var/turf/E = get_step(T, EAST)
	var/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/pile_bunker/P = unit_test_pile_bunker(T)
	var/obj/mecha/M = P.chassis
	var/obj/mecha/combat/gygax/target = allocate(/obj/mecha/combat/gygax, E)
	allocate(/obj/item/mecha_parts/mecha_equipment/anticcw_armor_booster, target)
	target.deflect_chance = 100
	target.damage_absorption = list("brute" = 0.5)
	var/health_before = target.health
	M.click_action(target, M.occupant)
	if(health_before - target.health != MECHA_PILE_BUNKER_MECH_DAMAGE)
		TEST_FAIL("The stake took [health_before - target.health] from an armored exosuit instead of [MECHA_PILE_BUNKER_MECH_DAMAGE].")
	if(P.projectiles != MECHA_PILE_BUNKER_MAGAZINE - 1)
		TEST_FAIL("The stake was not spent.")
	M.occupant = null

/datum/unit_test/mecha_destroyed_exosuit_takes_no_internal_damage/start()
	var/obj/mecha/working/ripley/M = allocate(/obj/mecha/working/ripley, get_test_centre())
	qdel(M)
	for(var/i in 1 to MECHA_RANDOM_TEST_SAMPLES)
		M.check_for_internal_damage(list(MECHA_INT_TEMP_CONTROL), TRUE)
	if(M.internal_damage)
		TEST_FAIL("A destroyed exosuit took internal damage.")

/datum/unit_test/mecha_pile_bunker_dismantles_walls/start()
	var/turf/T = get_test_centre()
	var/turf/E = get_step(T, EAST)
	var/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/pile_bunker/P = unit_test_pile_bunker(T)
	var/obj/mecha/M = P.chassis
	M.click_action(E.ChangeTurf(/turf/simulated/wall), M.occupant)
	if(istype(get_step(T, EAST), /turf/simulated/wall) || !(locate(/obj/structure/girder) in get_step(T, EAST)))
		TEST_FAIL("One stake did not dismantle a wall down to a girder.")
	unit_test_pile_bunker_rearm(P)
	var/turf/simulated/wall/r_wall/R = get_step(T, EAST).ChangeTurf(/turf/simulated/wall/r_wall)
	M.click_action(R, M.occupant)
	if(R != get_step(T, EAST) || !istype(R, /turf/simulated/wall/r_wall) || !(locate(/obj/item/stack/sheet/plasteel) in R))
		TEST_FAIL("The first stake did not just strip a reinforced wall's cover.")
	if(P.projectiles != MECHA_PILE_BUNKER_MAGAZINE - 2)
		TEST_FAIL("The first stake on a reinforced wall was not spent.")
	unit_test_pile_bunker_rearm(P)
	M.click_action(R, M.occupant)
	if(istype(get_step(T, EAST), /turf/simulated/wall) || !(locate(/obj/structure/girder/reinforced) in get_step(T, EAST)))
		TEST_FAIL("The second stake did not dismantle a reinforced wall down to a girder.")
	M.occupant = null

/datum/unit_test/mecha_pile_bunker_dismantles_shuttle_panels/start()
	var/turf/T = get_test_centre()
	var/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/pile_bunker/P = unit_test_pile_bunker(T)
	var/obj/mecha/M = P.chassis
	for(var/wall_type in list(/turf/simulated/wall/shuttle/panel, /turf/simulated/wall/shuttle/reinforced/panel))
		unit_test_pile_bunker_rearm(P)
		var/turf/simulated/wall/W = get_step(T, EAST).ChangeTurf(wall_type)
		var/stakes = P.projectiles
		M.click_action(W, M.occupant)
		if(istype(get_step(T, EAST), /turf/simulated/wall) || P.projectiles != stakes - 1)
			TEST_FAIL("One stake did not take down a [wall_type].")
	M.occupant = null

/datum/unit_test/mecha_pile_bunker_stakes_through_dropped_sheets/start()
	var/turf/T = get_test_centre()
	var/turf/E = get_step(T, EAST)
	var/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/pile_bunker/P = unit_test_pile_bunker(T)
	var/obj/mecha/M = P.chassis
	var/turf/simulated/wall/r_wall/R = E.ChangeTurf(/turf/simulated/wall/r_wall)
	M.click_action(R, M.occupant)
	var/obj/item/stack/sheet/plasteel/sheets = locate() in R
	if(!sheets)
		TEST_FAIL("The first stake on a reinforced wall dropped no plasteel on its tile.")
		M.occupant = null
		return
	unit_test_pile_bunker_rearm(P)
	M.click_action(sheets, M.occupant)
	if(istype(get_step(T, EAST), /turf/simulated/wall) || !(locate(/obj/structure/girder/reinforced) in get_step(T, EAST)))
		TEST_FAIL("A click on the sheets lying on the reinforced wall's tile did not stake the wall.")
	if(QDELETED(sheets))
		TEST_FAIL("A click on the sheets destroyed them instead of staking the wall.")
	M.occupant = null

/datum/unit_test/mecha_pile_bunker_blocked_by_border_window/start()
	var/turf/T = get_test_centre()
	var/turf/E = get_step(T, EAST)
	var/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/pile_bunker/P = unit_test_pile_bunker(T)
	var/obj/mecha/M = P.chassis
	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human, E)
	var/obj/structure/window/reinforced/W = allocate(/obj/structure/window/reinforced, E)
	W.dir = WEST
	M.click_action(H, M.occupant)
	if(H.getBruteLoss() || P.projectiles != MECHA_PILE_BUNKER_MAGAZINE || !P.armed)
		TEST_FAIL("A stake went through a window on the shared edge ([H.getBruteLoss()] brute, [P.projectiles] stakes, armed [P.armed]).")
	M.click_action(W, M.occupant)
	if(!QDELETED(W))
		TEST_FAIL("A stake did not shatter the window itself on the shared edge.")
	M.occupant = null

/datum/unit_test/mecha_pile_bunker_container_survives/start()
	var/turf/T = get_test_centre()
	var/turf/E = get_step(T, EAST)
	var/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/pile_bunker/P = unit_test_pile_bunker(T)
	var/obj/mecha/M = P.chassis
	var/obj/structure/closet/C = allocate(/obj/structure/closet, E)
	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human, C)
	var/health_before = C.health
	M.click_action(C, M.occupant)
	if(QDELETED(C) || C.health != health_before - MECHA_PILE_BUNKER_OBJ_DAMAGE || H.loc != C)
		TEST_FAIL("One stake on a locker left it deleted [QDELETED(C)], at [C.health] health, with its occupant at [H.loc], instead of damaged and still closed.")
	unit_test_pile_bunker_rearm(P)
	M.click_action(C, M.occupant)
	if(!QDELETED(C) || H.loc != E || H.stat == DEAD || H.getBruteLoss())
		TEST_FAIL("Two stakes on a locker left it deleted [QDELETED(C)], its occupant at [H.loc] (dead [H.stat == DEAD], [H.getBruteLoss()] brute) instead of unharmed on the tile.")
	M.occupant = null

/datum/unit_test/mecha_pile_bunker_vault_locker_holds/start()
	var/turf/T = get_test_centre()
	var/turf/E = get_step(T, EAST)
	var/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/pile_bunker/P = unit_test_pile_bunker(T)
	var/obj/mecha/M = P.chassis
	var/obj/structure/closet/secure_closet/vault/V = allocate(/obj/structure/closet/secure_closet/vault, E)
	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human, V)
	M.click_action(V, M.occupant)
	if(QDELETED(V) || H.loc != V || V.health != initial(V.health) - MECHA_PILE_BUNKER_OBJ_DAMAGE)
		TEST_FAIL("A stake on a vault locker left it deleted [QDELETED(V)], at [V.health] health, with its contents at [H.loc], instead of barely scratched.")
	M.occupant = null

/datum/unit_test/mecha_pile_bunker_statue_wears_down_then_shatters/start()
	var/turf/T = get_test_centre()
	var/turf/E = get_step(T, EAST)
	var/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/pile_bunker/P = unit_test_pile_bunker(T)
	var/obj/mecha/M = P.chassis
	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human, E)
	var/obj/structure/closet/statue/S = new /obj/structure/closet/statue(E, H)
	var/health_before = S.health
	M.click_action(S, M.occupant)
	if(QDELETED(S) || S.health != health_before - MECHA_PILE_BUNKER_OBJ_DAMAGE || H.loc != S)
		TEST_FAIL("One stake on a statue left it deleted [QDELETED(S)], at [S.health] of [health_before] health, with the mob at [H.loc], instead of worn down.")
	for(var/i in 1 to 5)
		if(QDELETED(S))
			break
		unit_test_pile_bunker_rearm(P)
		M.click_action(S, M.occupant)
	if(!QDELETED(S) || !(QDELETED(H) || H.stat == DEAD))
		TEST_FAIL("Stakes did not shatter the statue and gib its occupant (statue deleted [QDELETED(S)], mob deleted [QDELETED(H)]).")
	M.occupant = null

/datum/unit_test/mecha_pile_bunker_statue_gibs_everyone_inside/start()
	var/turf/T = get_test_centre()
	var/turf/E = get_step(T, EAST)
	var/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/pile_bunker/P = unit_test_pile_bunker(T)
	var/obj/mecha/M = P.chassis
	var/mob/living/carbon/human/first = allocate(/mob/living/carbon/human, E)
	var/mob/living/carbon/human/second = allocate(/mob/living/carbon/human, E)
	var/obj/structure/closet/statue/S = new /obj/structure/closet/statue(E, first)
	second.forceMove(S)
	S.health = 1
	M.click_action(S, M.occupant)
	if(!QDELETED(S))
		TEST_FAIL("A stake did not shatter a statue with two mobs inside.")
	for(var/mob/living/carbon/human/H in list(first, second))
		if(!QDELETED(H) && H.stat != DEAD)
			TEST_FAIL("A shattered statue left a mob inside alive.")
	var/gibbed_logs = 0
	for(var/entry in M.occupant.attack_log)
		if(findtext(entry, "Has gibbed"))
			gibbed_logs++
	if(gibbed_logs != 2)
		TEST_FAIL("The pilot has [gibbed_logs] gibbing entries in their attack log instead of 2.")
	M.occupant = null

/datum/unit_test/mecha_pile_bunker_empty_statue_crumbles/start()
	var/turf/T = get_test_centre()
	var/turf/E = get_step(T, EAST)
	var/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/pile_bunker/P = unit_test_pile_bunker(T)
	var/obj/mecha/M = P.chassis
	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human, E)
	var/obj/structure/closet/statue/S = new /obj/structure/closet/statue(E, H)
	H.forceMove(E)
	S.health = 0
	M.click_action(S, M.occupant)
	if(!QDELETED(S) || QDELETED(H) || H.stat == DEAD)
		TEST_FAIL("A stake on an empty statue left it standing [!QDELETED(S)] or hurt the mob nearby.")
	M.occupant = null

/datum/unit_test/mecha_pile_bunker_loot_crate_keeps_trap/start()
	var/turf/T = get_test_centre()
	var/turf/E = get_step(T, EAST)
	var/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/pile_bunker/P = unit_test_pile_bunker(T)
	var/obj/mecha/M = P.chassis
	var/obj/structure/closet/crate/secure/loot/L = allocate(/obj/structure/closet/crate/secure/loot, E)
	var/health_before = L.health
	M.click_action(L, M.occupant)
	if(P.projectiles != MECHA_PILE_BUNKER_MAGAZINE - 1)
		TEST_FAIL("A stake on an abandoned crate was not spent ([P.projectiles] left).")
	//Through the drill route the trap would go off or the crate would be blasted.
	if(!QDELETED(L) && (L.health != health_before || L.broken))
		TEST_FAIL("A stake on an abandoned crate took the plain closet route (health [L.health] of [health_before], broken [L.broken]) instead of the drill's trap roll.")
	M.occupant = null

/datum/unit_test/mecha_pile_bunker_refuses_plain_shuttle_wall/start()
	var/turf/T = get_test_centre()
	var/turf/E = get_step(T, EAST)
	var/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/pile_bunker/P = unit_test_pile_bunker(T)
	var/obj/mecha/M = P.chassis
	var/old_type = E.type
	E.ChangeTurf(/turf/simulated/wall/shuttle)
	M.click_action(E, M.occupant)
	if(P.projectiles != MECHA_PILE_BUNKER_MAGAZINE)
		TEST_FAIL("A stake was spent on a shuttle wall that cannot be taken down.")
	E.ChangeTurf(old_type)
	M.occupant = null

/datum/unit_test/mecha_pile_bunker_breaks_windoors/start()
	var/turf/T = get_test_centre()
	var/turf/E = get_step(T, EAST)
	var/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/pile_bunker/P = unit_test_pile_bunker(T)
	var/obj/mecha/M = P.chassis
	var/obj/machinery/door/window/D = allocate(/obj/machinery/door/window, E)
	D.dir = WEST
	M.click_action(D, M.occupant)
	if(!QDELETED(D) || !(locate(/obj/item/stack/cable_coil) in E))
		TEST_FAIL("A stake did not break a windoor through its own break path (deleted [QDELETED(D)]).")
	M.occupant = null

/datum/unit_test/mecha_pile_bunker_refuses_cooling_arm/start()
	var/turf/T = get_test_centre()
	var/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/pile_bunker/P = unit_test_pile_bunker(T)
	var/obj/mecha/M = P.chassis
	var/obj/structure/closet/C = allocate(/obj/structure/closet, get_step(T, EAST))
	M.click_action(C, M.occupant)
	P.toggle_arm()
	if(P.arming || P.armed)
		TEST_FAIL("The bunker armed while still cooling down.")
	M.equipment_cooldowns.Cut()
	P.set_ready_state(TRUE)
	P.toggle_arm()
	if(!P.arming)
		TEST_FAIL("The bunker would not arm once its cooldown was over.")
	M.occupant = null

/datum/unit_test/mecha_pile_bunker_disarms_when_pilot_down/start()
	var/turf/T = get_test_centre()
	var/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/pile_bunker/P = unit_test_pile_bunker(T)
	var/mob/living/pilot = P.chassis.occupant
	pilot.stat = UNCONSCIOUS
	P.pr_pile_bunker.process(P)
	if(P.armed)
		TEST_FAIL("The bunker stayed armed with an unconscious pilot.")
	pilot.stat = CONSCIOUS
	P.toggle_arm()
	pilot.stat = UNCONSCIOUS
	P.finish_arming(pilot, P.arming_id)
	if(P.armed)
		TEST_FAIL("The bunker armed under an unconscious pilot.")
	pilot.stat = CONSCIOUS
	P.chassis.occupant = null

/datum/unit_test/mecha_pile_bunker_bashes_bolted_airlock/start()
	var/turf/T = get_test_centre()
	var/turf/E = get_step(T, EAST)
	var/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/pile_bunker/P = unit_test_pile_bunker(T)
	var/obj/mecha/M = P.chassis
	var/obj/machinery/door/airlock/A = allocate(/obj/machinery/door/airlock, E)
	A.locked = TRUE
	M.click_action(A, M.occupant)
	if(!QDELETED(A))
		TEST_FAIL("A stake did not bash in a bolted airlock.")
	M.occupant = null

/datum/unit_test/mecha_pile_bunker_boost_leaves_door_that_opens/start()
	var/turf/T = get_test_centre()
	var/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/pile_bunker/P = unit_test_bunker_booster(T)
	var/obj/machinery/door/airlock/A = allocate(/obj/machinery/door/airlock, get_step(T, EAST))
	unit_test_boost_into(P)
	if(P.projectiles != MECHA_PILE_BUNKER_MAGAZINE || QDELETED(A))
		TEST_FAIL("An Assault Boost into an airlock the pilot can open staked it ([MECHA_PILE_BUNKER_MAGAZINE - P.projectiles] stakes spent, airlock deleted [QDELETED(A)]).")
	P.chassis.occupant = null

/datum/unit_test/mecha_pile_bunker_boost_stakes_bolted_door/start()
	var/turf/T = get_test_centre()
	var/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/pile_bunker/P = unit_test_bunker_booster(T)
	var/obj/machinery/door/airlock/A = allocate(/obj/machinery/door/airlock, get_step(T, EAST))
	A.locked = TRUE
	unit_test_boost_into(P)
	if(P.projectiles != MECHA_PILE_BUNKER_MAGAZINE - 1 || !QDELETED(A))
		TEST_FAIL("An Assault Boost into a bolted airlock left it standing (deleted [QDELETED(A)], [MECHA_PILE_BUNKER_MAGAZINE - P.projectiles] stakes spent).")
	P.chassis.occupant = null

/datum/unit_test/mecha_pile_bunker_breaks_windows_and_grilles/start()
	var/turf/T = get_test_centre()
	var/turf/E = get_step(T, EAST)
	var/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/pile_bunker/P = unit_test_pile_bunker(T)
	var/obj/mecha/M = P.chassis
	var/obj/structure/window/W = allocate(/obj/structure/window/reinforced, E)
	M.click_action(W, M.occupant)
	if(!QDELETED(W))
		TEST_FAIL("A stake did not shatter a window.")
	unit_test_pile_bunker_rearm(P)
	var/obj/structure/grille/G = allocate(/obj/structure/grille, E)
	M.click_action(G, M.occupant)
	if(!QDELETED(G))
		TEST_FAIL("A stake did not break a grille.")
	M.occupant = null

/datum/unit_test/mecha_pile_bunker_damages_objects/start()
	var/turf/T = get_test_centre()
	var/turf/E = get_step(T, EAST)
	var/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/pile_bunker/P = unit_test_pile_bunker(T)
	var/obj/mecha/M = P.chassis
	var/obj/item/device/flashlight/F = allocate(/obj/item/device/flashlight, E)
	M.click_action(F, M.occupant)
	if(!QDELETED(F))
		TEST_FAIL("A stake did not break an object that breaks from weapon hits.")
	M.occupant = null

/datum/unit_test/mecha_pile_bunker_refuses_invulnerable/start()
	var/turf/T = get_test_centre()
	var/turf/E = get_step(T, EAST)
	var/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/pile_bunker/P = unit_test_pile_bunker(T)
	var/obj/mecha/M = P.chassis
	var/obj/structure/grille/invulnerable/G = allocate(/obj/structure/grille/invulnerable, E)
	M.click_action(G, M.occupant)
	if(P.projectiles != MECHA_PILE_BUNKER_MAGAZINE || !P.armed)
		TEST_FAIL("Refusing an invulnerable grille used a stake or disarmed the bunker ([P.projectiles] stakes, armed [P.armed]).")
	qdel(G)
	M.click_action(E.ChangeTurf(/turf/simulated/wall/invulnerable), M.occupant)
	if(!istype(get_step(T, EAST), /turf/simulated/wall/invulnerable))
		TEST_FAIL("A stake dismantled an invulnerable wall.")
	if(P.projectiles != MECHA_PILE_BUNKER_MAGAZINE || !P.armed)
		TEST_FAIL("Refusing an invulnerable wall used a stake or disarmed the bunker ([P.projectiles] stakes, armed [P.armed]).")
	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human, E)
	H.flags |= INVULNERABLE
	M.click_action(H, M.occupant)
	if(H.getBruteLoss() || P.projectiles != MECHA_PILE_BUNKER_MAGAZINE)
		TEST_FAIL("A stake hit an invulnerable mob or was spent on it.")
	M.occupant = null

/datum/unit_test/mecha_pile_bunker_magazine_and_rearm/start()
	var/turf/T = get_test_centre()
	var/turf/E = get_step(T, EAST)
	var/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/pile_bunker/P = unit_test_pile_bunker(T)
	var/obj/mecha/M = P.chassis
	for(var/i in 1 to MECHA_PILE_BUNKER_MAGAZINE)
		var/obj/item/device/flashlight/C = allocate(/obj/item/device/flashlight, E)
		if(!P.armed)
			unit_test_pile_bunker_rearm(P)
		M.click_action(C, M.occupant)
	if(P.projectiles)
		TEST_FAIL("[P.projectiles] stakes were left after the whole magazine was fired.")
	if(P.icon_state != "mecha_pile_bunker_empty")
		TEST_FAIL("The empty bunker showed the [P.icon_state] icon.")
	P.chassis.equipment_cooldowns.Cut()
	P.toggle_arm()
	if(P.arming)
		TEST_FAIL("An empty bunker armed.")
	M.cell.charge = 2.5 * MECHA_PILE_BUNKER_STAKE_COST
	P.rearm()
	if(P.projectiles != 2 || M.cell.charge != 0.5 * MECHA_PILE_BUNKER_STAKE_COST)
		TEST_FAIL("Rearming with 2.5 stakes' worth of charge gave [P.projectiles] stakes and left [M.cell.charge] charge.")
	if(P.icon_state != "mecha_pile_bunker")
		TEST_FAIL("The reloaded bunker showed the [P.icon_state] icon.")
	M.cell.charge = M.cell.maxcharge
	P.rearm()
	if(P.projectiles != MECHA_PILE_BUNKER_MAGAZINE)
		TEST_FAIL("A full cell left the magazine at [P.projectiles] stakes.")
	M.occupant = null

/datum/unit_test/mecha_pile_bunker_cooldown_blocks/start()
	var/turf/T = get_test_centre()
	var/turf/E = get_step(T, EAST)
	var/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/pile_bunker/P = unit_test_pile_bunker(T)
	var/obj/mecha/M = P.chassis
	var/obj/structure/closet/first = allocate(/obj/structure/closet, E)
	M.click_action(first, M.occupant)
	var/obj/structure/closet/second = allocate(/obj/structure/closet, E)
	P.arming = TRUE
	P.finish_arming(M.occupant, P.arming_id)
	if(!P.armed)
		TEST_FAIL("Setting up the armed state during the cooldown failed.")
	M.click_action(second, M.occupant)
	if(QDELETED(second) || P.projectiles != MECHA_PILE_BUNKER_MAGAZINE - 1)
		TEST_FAIL("A strike during the cooldown went through ([P.projectiles] stakes left).")
	M.occupant = null

/datum/unit_test/mecha_pile_bunker_boost_combo/start()
	var/turf/T = get_test_centre()
	var/turf/E = get_step(T, EAST)
	var/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/pile_bunker/P = unit_test_pile_bunker(T, FALSE)
	var/obj/mecha/M = P.chassis
	var/obj/item/mecha_parts/mecha_equipment/booster/B = allocate(/obj/item/mecha_parts/mecha_equipment/booster, M)
	unit_test_mecha_tank(B, MECHA_TEST_BEST_PLASMA)
	M.dir = WEST
	unit_test_mecha_assault(B)
	B.booster.end_boost()
	M.forceMove(T)
	M.dir = EAST
	if(B.booster.last_assault_end != world.time || B.booster.last_assault_thrust < 0.95)
		TEST_FAIL("An Assault Boost ending left combo end [B.booster.last_assault_end] and thrust [B.booster.last_assault_thrust].")
	P.toggle_arm()
	P.finish_arming(M.occupant, P.arming_id)
	var/obj/mecha/combat/gygax/target = allocate(/obj/mecha/combat/gygax, E)
	target.deflect_chance = 0
	target.damage_absorption = list("brute" = 1)
	var/health_before = target.health
	M.click_action(target, M.occupant)
	var/combo_loss = health_before - target.health
	B.booster.last_assault_end = world.time - MECHA_PILE_BUNKER_COMBO_WINDOW - 1
	unit_test_pile_bunker_rearm(P)
	health_before = target.health
	M.click_action(target, M.occupant)
	var/plain_loss = health_before - target.health
	if(plain_loss != MECHA_PILE_BUNKER_MECH_DAMAGE || combo_loss < MECHA_PILE_BUNKER_MECH_DAMAGE * (1 + MECHA_PILE_BUNKER_COMBO_BONUS * 0.9))
		TEST_FAIL("A strike straight after a full-thrust boost did [combo_loss] damage against [plain_loss] without the combo.")
	M.occupant = null

/datum/unit_test/mecha_pile_bunker_refuses_what_it_cannot_bite/start()
	var/turf/T = get_test_centre()
	var/turf/E = get_step(T, EAST)
	var/obj/mecha/working/ripley/unit_test_message_sink/M = allocate(/obj/mecha/working/ripley/unit_test_message_sink, T)
	var/mob/living/carbon/human/pilot = allocate(/mob/living/carbon/human, T)
	var/obj/item/mecha_parts/mecha_equipment/passive/killdozer_kit/kit = allocate(/obj/item/mecha_parts/mecha_equipment/passive/killdozer_kit, T)
	var/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/pile_bunker/P = allocate(/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/pile_bunker, T)
	for(var/obj/item/module in list(kit, P))
		pilot.put_in_hands(module)
		M.attackby(module, pilot)
	TEST_ASSERT(P in M.equipment, "A killdozer did not take the pile bunker through the normal attach path.")
	M.selected = P
	M.occupant = pilot
	M.dir = EAST
	P.toggle_arm()
	P.finish_arming(pilot, P.arming_id)
	var/obj/machinery/field_generator/gen = allocate(/obj/machinery/field_generator, E)
	gen.active = 2
	for(var/target_type in list(/obj/machinery/power/supermatter, /obj/machinery/vending/snack, /obj/item/weapon/pen, gen))
		var/atom/target = ispath(target_type) ? allocate(target_type, E) : target_type
		M.shown_messages.Cut()
		M.click_action(target, M.occupant)
		if(!findtext(M.shown_messages.Join(" "), "nothing it can bite into"))
			TEST_FAIL("A stake did not refuse a [target.type].")
		if(QDELETED(target) || P.projectiles != MECHA_PILE_BUNKER_MAGAZINE || !P.armed)
			TEST_FAIL("A refused [target.type] was hit, or the refusal spent a stake or disarmed the bunker.")
		if(!ispath(target_type))
			continue
		qdel(target)
	if(gen.active != 2)
		TEST_FAIL("A stake changed an active field generator.")
	M.occupant = null

/datum/unit_test/mecha_pile_bunker_stakes_resin_webs_and_pods/start()
	var/turf/T = get_test_centre()
	var/turf/E = get_step(T, EAST)
	var/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/pile_bunker/P = unit_test_pile_bunker(T)
	var/obj/mecha/M = P.chassis
	var/start_health = MECHA_PILE_BUNKER_OBJ_DAMAGE * 5
	for(var/target_type in list(/obj/effect/alien/resin/wall, /obj/effect/alien/resin/membrane, /obj/effect/alien/egg, /obj/effect/spider/stickyweb, /obj/effect/spider/eggcluster, /obj/spacepod))
		var/obj/target = allocate(target_type, E)
		target.health = start_health
		M.click_action(target, M.occupant)
		if(start_health - target.health != MECHA_PILE_BUNKER_OBJ_DAMAGE)
			TEST_FAIL("A stake did [start_health - target.health] to a [target_type] instead of [MECHA_PILE_BUNKER_OBJ_DAMAGE].")
		P.projectiles = MECHA_PILE_BUNKER_MAGAZINE
		unit_test_pile_bunker_rearm(P)
		qdel(target)
	var/obj/machinery/door/mineral/resin/door = allocate(/obj/machinery/door/mineral/resin, E)
	door.hardness = 100
	M.click_action(door, M.occupant)
	if(abs(100 - door.hardness - MECHA_PILE_BUNKER_OBJ_DAMAGE / 100) > 0.001)
		TEST_FAIL("A stake took [100 - door.hardness] off a resin door's hardness instead of [MECHA_PILE_BUNKER_OBJ_DAMAGE / 100].")
	M.occupant = null

/datum/unit_test/mecha_pile_bunker_knocks_down_girders/start()
	var/turf/T = get_test_centre()
	var/turf/E = get_step(T, EAST)
	var/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/pile_bunker/P = unit_test_pile_bunker(T)
	var/obj/mecha/M = P.chassis
	var/obj/structure/girder/plain = allocate(/obj/structure/girder, E)
	M.click_action(plain, M.occupant)
	var/obj/item/stack/sheet/metal/sheets = locate() in E
	if(!QDELETED(plain) || !sheets || sheets.amount != /obj/structure/girder::sheet_amt)
		TEST_FAIL("A stake did not knock a girder down into [/obj/structure/girder::sheet_amt] metal sheets.")
	qdel(sheets)
	P.projectiles = MECHA_PILE_BUNKER_MAGAZINE
	unit_test_pile_bunker_rearm(P)
	var/obj/structure/girder/reinforced/strong = allocate(/obj/structure/girder/reinforced, E)
	M.click_action(strong, M.occupant)
	var/obj/item/stack/rods/rods = locate() in E
	if(QDELETED(strong) || strong.state || !rods || rods.amount != 2)
		TEST_FAIL("A stake did not strip a reinforced girder of its struts and leave the girder standing.")
	qdel(rods)
	P.projectiles = MECHA_PILE_BUNKER_MAGAZINE
	unit_test_pile_bunker_rearm(P)
	M.click_action(strong, M.occupant)
	if(!QDELETED(strong) || !(locate(/obj/item/stack/sheet/metal) in E))
		TEST_FAIL("A second stake did not knock the stripped girder down.")
	var/obj/structure/girder/wood/wooden = allocate(/obj/structure/girder/wood, E)
	P.projectiles = MECHA_PILE_BUNKER_MAGAZINE
	unit_test_pile_bunker_rearm(P)
	M.click_action(wooden, M.occupant)
	if(!QDELETED(wooden) || !(locate(/obj/item/stack/sheet/wood) in E))
		TEST_FAIL("A stake did not knock a wooden girder down into wood.")
	var/obj/structure/cultgirder/cult = allocate(/obj/structure/cultgirder, E)
	P.projectiles = MECHA_PILE_BUNKER_MAGAZINE
	unit_test_pile_bunker_rearm(P)
	M.click_action(cult, M.occupant)
	if(!QDELETED(cult) || !(locate(/obj/effect/decal/remains/human) in E))
		TEST_FAIL("A stake did not knock a cult girder down into remains.")
	M.occupant = null

/datum/unit_test/mecha_pile_bunker_breaks_tables/start()
	var/turf/T = get_test_centre()
	var/turf/E = get_step(T, EAST)
	var/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/pile_bunker/P = unit_test_pile_bunker(T)
	var/obj/mecha/M = P.chassis
	for(var/table_type in list(/obj/structure/table, /obj/structure/table/reinforced, /obj/structure/table/woodentable, /obj/structure/table/plastic, /obj/structure/table/glass, /obj/structure/table/glass/plasma))
		var/obj/structure/table/table = allocate(table_type, E)
		var/parts_type = table.parts
		if(ispath(table_type, /obj/structure/table/glass))
			parts_type = /obj/item/weapon/table_parts //checkhealth() drops plain parts, not the glass kind
		P.projectiles = MECHA_PILE_BUNKER_MAGAZINE
		unit_test_pile_bunker_rearm(P)
		M.click_action(table, M.occupant)
		if(ispath(table_type, /obj/structure/table/glass/plasma))
			if(QDELETED(table) || table.health != initial(table.health) - MECHA_PILE_BUNKER_OBJ_DAMAGE)
				TEST_FAIL("A stake did not leave a plasma glass table standing at [initial(table.health) - MECHA_PILE_BUNKER_OBJ_DAMAGE] health.")
			unit_test_pile_bunker_rearm(P)
			M.click_action(table, M.occupant)
		if(!QDELETED(table) || !(locate(parts_type) in E))
			TEST_FAIL("A stake did not break a [table_type] into its parts.")
		if(ispath(table_type, /obj/structure/table/glass) && !(locate(/obj/item/weapon/shard) in E))
			TEST_FAIL("A glass [table_type] left no shard.")
		for(var/obj/item/leftover in E)
			qdel(leftover)
	M.occupant = null

/datum/unit_test/mecha_pile_bunker_stake_hurts_blobs_by_its_own_damage/start()
	var/turf/T = get_test_centre()
	var/turf/E = get_step(T, EAST)
	var/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/pile_bunker/P = unit_test_pile_bunker(T)
	var/obj/mecha/M = P.chassis
	var/start_health = MECHA_PILE_BUNKER_OBJ_DAMAGE * 2
	for(var/blob_type in list(/obj/effect/blob/normal, /obj/effect/blob/shield))
		var/obj/effect/blob/target = allocate(blob_type, E)
		target.health = start_health
		M.click_action(target, M.occupant)
		if(start_health - target.health != MECHA_PILE_BUNKER_OBJ_DAMAGE)
			TEST_FAIL("A stake did [start_health - target.health] to a [blob_type] instead of [MECHA_PILE_BUNKER_OBJ_DAMAGE].")
		unit_test_pile_bunker_rearm(P)
	M.occupant = null

/datum/unit_test/mecha_pile_bunker_combo_hurts_blobs_more/start()
	var/turf/T = get_test_centre()
	var/turf/E = get_step(T, EAST)
	var/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/pile_bunker/P = unit_test_pile_bunker(T, FALSE)
	var/obj/mecha/M = P.chassis
	var/obj/item/mecha_parts/mecha_equipment/booster/B = allocate(/obj/item/mecha_parts/mecha_equipment/booster, M)
	unit_test_mecha_tank(B, MECHA_TEST_BEST_PLASMA)
	M.dir = WEST
	unit_test_mecha_assault(B)
	B.booster.end_boost()
	M.forceMove(T)
	M.dir = EAST
	P.toggle_arm()
	P.finish_arming(M.occupant, P.arming_id)
	var/obj/effect/blob/target = allocate(/obj/effect/blob/shield, E)
	var/start_health = MECHA_PILE_BUNKER_OBJ_DAMAGE * 4
	target.health = start_health
	M.click_action(target, M.occupant)
	var/combo_loss = start_health - target.health
	B.booster.last_assault_end = world.time - MECHA_PILE_BUNKER_COMBO_WINDOW - 1
	unit_test_pile_bunker_rearm(P)
	target.health = start_health
	M.click_action(target, M.occupant)
	var/plain_loss = start_health - target.health
	if(plain_loss != MECHA_PILE_BUNKER_OBJ_DAMAGE || combo_loss < MECHA_PILE_BUNKER_OBJ_DAMAGE * (1 + MECHA_PILE_BUNKER_COMBO_BONUS * 0.9))
		TEST_FAIL("A stake straight after a full-thrust boost did [combo_loss] to a blob against [plain_loss] without the combo.")
	M.occupant = null

/datum/unit_test/proc/unit_test_booster_buttons(turf/T)
	var/obj/mecha/working/ripley/M = allocate(/obj/mecha/working/ripley, T)
	M.occupant = allocate(/mob/living/carbon/human, T)
	M.dir = EAST
	return allocate(/obj/item/mecha_parts/mecha_equipment/booster, M)

/datum/unit_test/mecha_booster_fuel_gauge_fill/start()
	var/obj/item/mecha_parts/mecha_equipment/booster/B = unit_test_booster_buttons(get_test_centre())
	var/spell/mech/booster/S = B.extra_spells[1]
	var/list/gauge = S.get_button_gauge()
	if(gauge[1] != 0)
		TEST_FAIL("A booster with no tank showed a fuel fill of [gauge[1]] instead of empty.")
	var/list/cases = list(list(MECHA_BOOST_FULL_TANK_MOLES, 1), list(MECHA_BOOST_FULL_TANK_MOLES / 2, 0.5), list(MECHA_BOOST_FULL_TANK_MOLES * 3, 1))
	for(var/list/C in cases)
		unit_test_mecha_tank(B, MECHA_TEST_BEST_PLASMA, 0, C[1])
		gauge = S.get_button_gauge()
		if(abs(gauge[1] - C[2]) > 0.01 || gauge[2] != MECHA_BOOST_FUEL_COLOR)
			TEST_FAIL("[C[1]] moles showed a fuel fill of [gauge[1]] in [gauge[2]] instead of [C[2]].")
	B.chassis.occupant = null

/datum/unit_test/mecha_booster_fuel_gauge_turns_red/start()
	var/obj/item/mecha_parts/mecha_equipment/booster/B = unit_test_booster_buttons(get_test_centre())
	var/spell/mech/booster/S = B.extra_spells[2]
	unit_test_mecha_tank(B, MECHA_TEST_BEST_PLASMA, 0, MECHA_ASSAULT_BOOST_CHARGE)
	var/list/gauge = S.get_button_gauge()
	if(gauge[2] != MECHA_BOOST_FUEL_COLOR)
		TEST_FAIL("Exactly one Assault Boost of fuel was already red.")
	unit_test_mecha_tank(B, MECHA_TEST_BEST_PLASMA, 0, MECHA_ASSAULT_BOOST_CHARGE - 0.5)
	gauge = S.get_button_gauge()
	if(gauge[2] != MECH_READOUT_CRITICAL)
		TEST_FAIL("Less than one Assault Boost of fuel was not red, it was [gauge[2]].")
	B.chassis.occupant = null

/datum/unit_test/mecha_booster_fuel_gauge_redraws/start()
	var/obj/item/mecha_parts/mecha_equipment/booster/B = unit_test_booster_buttons(get_test_centre())
	var/spell/mech/booster/S = B.extra_spells[1]
	var/obj/abstract/screen/spell/button = S.connected_button
	if(!button)
		TEST_FAIL("The boost button was not on the pilot's HUD.")
		B.chassis.occupant = null
		return
	unit_test_mecha_tank(B, MECHA_TEST_BEST_PLASMA)
	B.booster.update_fuel_gauge()
	var/icon/before = button.gauge_icon
	if(!before)
		TEST_FAIL("A fuelled booster drew no fuel gauge on its button.")
	unit_test_mecha_assault(B)
	if(!button.gauge_icon || button.gauge_icon == before)
		TEST_FAIL("Burning fuel did not redraw the gauge.")
	before = button.gauge_icon
	B.fuel_tank = null
	B.booster.update_fuel_gauge()
	if(button.gauge_icon == before)
		TEST_FAIL("Losing the tank did not redraw the gauge.")
	B.chassis.occupant = null

/datum/unit_test/mecha_pile_bunker_arm_button_shows_cooldown/start()
	var/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/pile_bunker/P = unit_test_pile_bunker(get_test_centre(), FALSE)
	var/spell/mech/S = P.extra_spells[1]
	P.start_cooldown()
	if(S.charge_cooldown_max != MECHA_PILE_BUNKER_COOLDOWN)
		TEST_FAIL("The Arm button showed a cooldown of [S.charge_cooldown_max] instead of the bunker's [MECHA_PILE_BUNKER_COOLDOWN].")
	P.chassis.equipment_cooldowns.Cut()
	P.set_ready_state(TRUE)
	if(S.charge_cooldown_max)
		TEST_FAIL("The Arm button kept its cooldown after the bunker was ready.")
	P.chassis.occupant = null

/datum/unit_test/mecha_pile_bunker_arm_button_follows_state/start()
	var/turf/T = get_test_centre()
	var/obj/mecha/combat/gygax/M = allocate(/obj/mecha/combat/gygax, T)
	M.occupant = allocate(/mob/living/carbon/human, T)
	M.dir = EAST
	var/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/pile_bunker/P = allocate(/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/pile_bunker, M)
	var/spell/mech/S = P.extra_spells[1]
	var/obj/abstract/screen/spell/button = S.connected_button
	if(!button)
		TEST_FAIL("The Arm button was not on the pilot's HUD.")
		M.occupant = null
		return
	unit_test_pile_bunker_button_is(S, "mecha_pile_bunker_unarmed", "a fresh bunker")
	P.toggle_arm()
	unit_test_pile_bunker_button_is(S, "mecha_pile_bunker_arming1", "the start of the wind-up")
	P.finish_arming(M.occupant, P.arming_id)
	unit_test_pile_bunker_button_is(S, "mecha_pile_bunker_armed", "an armed bunker")
	P.disarm()
	unit_test_pile_bunker_button_is(S, "mecha_pile_bunker_unarmed", "a stood-down bunker")
	P.toggle_arm()
	P.disarm()
	unit_test_pile_bunker_button_is(S, "mecha_pile_bunker_unarmed", "a wind-up cancelled")
	P.toggle_arm()
	P.finish_arming(M.occupant, P.arming_id)
	P.projectiles = 1
	var/obj/structure/grille/G = allocate(/obj/structure/grille, get_step(T, EAST))
	M.click_action(G, M.occupant)
	if(P.projectiles || P.armed)
		TEST_FAIL("The last stake was not driven into the grille.")
	unit_test_pile_bunker_button_is(S, "mecha_pile_bunker_empty", "an empty magazine")
	P.rearm()
	unit_test_pile_bunker_button_is(S, "mecha_pile_bunker_unarmed", "a rearmed bunker")
	M.occupant = null

/datum/unit_test/proc/unit_test_pile_bunker_button_is(spell/mech/S, state, when)
	var/shown = S.connected_button.last_spell_icon
	var/shown_state = istype(shown, /image) ? shown:icon_state : shown
	if(S.hud_state != state || shown_state != state)
		TEST_FAIL("The Arm button for [when] showed [shown_state] with spell state [S.hud_state] instead of [state].")

/datum/unit_test/proc/unit_test_bunker_booster(turf/T, armed = TRUE, plasma_fraction = MECHA_TEST_BEST_PLASMA)
	var/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/pile_bunker/P = unit_test_pile_bunker(T, armed)
	var/obj/item/mecha_parts/mecha_equipment/booster/B = allocate(/obj/item/mecha_parts/mecha_equipment/booster, P.chassis)
	unit_test_mecha_tank(B, plasma_fraction)
	return P

/datum/unit_test/proc/unit_test_finish_boost(obj/item/mecha_parts/mecha_equipment/booster/B)
	for(var/i in 1 to 12)
		if(!B.booster.boost_chassis)
			return
		B.booster.boost_step()

/datum/unit_test/proc/unit_test_boost_into(obj/item/mecha_parts/mecha_equipment/weapon/ballistic/pile_bunker/P, assault = TRUE)
	var/obj/item/mecha_parts/mecha_equipment/booster/B = P.chassis.get_equipment(/obj/item/mecha_parts/mecha_equipment/booster)
	if(assault)
		unit_test_mecha_assault(B)
	else
		unit_test_mecha_arm_quick(B)
		B.chassis.domove(EAST)
	unit_test_finish_boost(B)

/datum/unit_test/mecha_pile_bunker_boost_strikes_rammed_mob/start()
	var/turf/T = get_test_centre()
	var/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/pile_bunker/P = unit_test_bunker_booster(T)
	allocate(/mob/living/carbon/human, get_step(get_step(T, EAST), EAST))
	unit_test_boost_into(P)
	if(P.projectiles != MECHA_PILE_BUNKER_MAGAZINE - 1 || P.armed)
		TEST_FAIL("An Assault Boost that rammed a mob left [P.projectiles] stakes and armed [P.armed] instead of striking it.")
	P.chassis.occupant = null

/datum/unit_test/mecha_pile_bunker_boost_strikes_wall/start()
	var/turf/T = get_test_centre()
	var/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/pile_bunker/P = unit_test_bunker_booster(T)
	var/turf/W = get_step(get_step(T, EAST), EAST)
	W.ChangeTurf(/turf/simulated/wall)
	unit_test_boost_into(P)
	if(istype(get_step(get_step(T, EAST), EAST), /turf/simulated/wall) || P.projectiles != MECHA_PILE_BUNKER_MAGAZINE - 1)
		TEST_FAIL("An Assault Boost that hit a wall did not stake it down ([P.projectiles] stakes left).")
	P.chassis.occupant = null

/datum/unit_test/mecha_pile_bunker_boost_strikes_mech_with_combo/start()
	var/turf/T = get_test_centre()
	var/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/pile_bunker/P = unit_test_bunker_booster(T)
	var/obj/mecha/combat/gygax/target = allocate(/obj/mecha/combat/gygax, get_step(get_step(T, EAST), EAST))
	target.deflect_chance = 0
	target.damage_absorption = list("brute" = 1)
	var/health_before = target.health
	unit_test_boost_into(P)
	var/loss = health_before - target.health
	if(P.projectiles != MECHA_PILE_BUNKER_MAGAZINE - 1 || loss < MECHA_PILE_BUNKER_MECH_DAMAGE * (1 + MECHA_PILE_BUNKER_COMBO_BONUS * 0.9))
		TEST_FAIL("An Assault Boost into a mech took [loss] health and spent [MECHA_PILE_BUNKER_MAGAZINE - P.projectiles] stakes instead of a combo strike.")
	P.chassis.occupant = null

/datum/unit_test/mecha_pile_bunker_boost_no_strike_unless_ready/start()
	var/turf/T = get_test_centre()
	var/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/pile_bunker/P = unit_test_bunker_booster(T, FALSE)
	var/obj/mecha/combat/gygax/target = allocate(/obj/mecha/combat/gygax, get_step(get_step(T, EAST), EAST))
	var/health_before = target.health
	unit_test_boost_into(P)
	if(P.projectiles != MECHA_PILE_BUNKER_MAGAZINE || target.health != health_before)
		TEST_FAIL("A disarmed bunker struck at the end of an Assault Boost.")
	P.chassis.occupant = null
	var/turf/T2 = get_step(T, SOUTH)
	var/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/pile_bunker/Q = unit_test_bunker_booster(T2)
	var/obj/mecha/combat/gygax/target2 = allocate(/obj/mecha/combat/gygax, get_step(get_step(T2, EAST), EAST))
	health_before = target2.health
	unit_test_boost_into(Q, FALSE)
	if(Q.projectiles != MECHA_PILE_BUNKER_MAGAZINE || target2.health != health_before)
		TEST_FAIL("An armed bunker struck at the end of a Quick Boost.")
	Q.chassis.occupant = null
	var/turf/T3 = get_step(T, NORTH)
	var/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/pile_bunker/F = unit_test_bunker_booster(T3, TRUE, 0)
	var/obj/mecha/combat/gygax/target3 = allocate(/obj/mecha/combat/gygax, get_step(T3, EAST))
	health_before = target3.health
	unit_test_boost_into(F)
	if(F.projectiles != MECHA_PILE_BUNKER_MAGAZINE || target3.health != health_before)
		TEST_FAIL("An armed bunker struck after a fizzled Assault Boost.")
	F.chassis.occupant = null

/datum/unit_test/mecha_pile_bunker_boost_refuses_invulnerable/start()
	var/turf/T = get_test_centre()
	var/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/pile_bunker/P = unit_test_bunker_booster(T)
	get_step(get_step(T, EAST), EAST).ChangeTurf(/turf/simulated/wall/invulnerable)
	unit_test_boost_into(P)
	if(P.projectiles != MECHA_PILE_BUNKER_MAGAZINE || !istype(get_step(get_step(T, EAST), EAST), /turf/simulated/wall/invulnerable))
		TEST_FAIL("An Assault Boost against an invulnerable wall spent a stake ([P.projectiles] left) or broke it.")
	P.chassis.occupant = null

/datum/unit_test/mecha_pile_bunker_stale_arming_timer_is_ignored/start()
	var/turf/T = get_test_centre()
	var/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/pile_bunker/P = unit_test_pile_bunker(T, FALSE)
	var/mob/living/pilot = P.chassis.occupant
	P.toggle_arm()
	var/first = P.arming_id
	P.disarm()
	P.toggle_arm()
	P.finish_arming(pilot, first)
	if(P.armed || !P.arming)
		TEST_FAIL("A timer from a cancelled wind-up finished the next one (armed [P.armed], arming [P.arming]).")
	P.finish_arming(pilot, P.arming_id)
	if(!P.armed)
		TEST_FAIL("The current wind-up's own timer did not arm the bunker.")
	P.chassis.occupant = null

/datum/unit_test/mecha_pile_bunker_arm_button_steps_through_windup/start()
	var/turf/T = get_test_centre()
	var/obj/mecha/combat/gygax/M = allocate(/obj/mecha/combat/gygax, T)
	M.occupant = allocate(/mob/living/carbon/human, T)
	var/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/pile_bunker/P = allocate(/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/pile_bunker, M)
	var/spell/mech/S = P.extra_spells[1]
	if(!S.connected_button)
		TEST_FAIL("The Arm button was not on the pilot's HUD.")
		M.occupant = null
		return
	P.toggle_arm()
	var/id = P.arming_id
	unit_test_pile_bunker_button_is(S, "mecha_pile_bunker_arming1", "the first wind-up step")
	for(var/frame in 2 to 4)
		P.step_arming(id, frame)
		unit_test_pile_bunker_button_is(S, "mecha_pile_bunker_arming[frame]", "wind-up step [frame]")
	P.finish_arming(M.occupant, id)
	unit_test_pile_bunker_button_is(S, "mecha_pile_bunker_armed", "the end of the wind-up")
	P.disarm()
	P.toggle_arm()
	P.step_arming(id, 3)
	unit_test_pile_bunker_button_is(S, "mecha_pile_bunker_arming1", "a stale wind-up step")
	P.step_arming(P.arming_id, 2)
	P.disarm()
	unit_test_pile_bunker_button_is(S, "mecha_pile_bunker_unarmed", "a wind-up stood down halfway")
	P.step_arming(P.arming_id, 4)
	unit_test_pile_bunker_button_is(S, "mecha_pile_bunker_unarmed", "a step after the wind-up was stood down")
	M.occupant = null
#undef MECHA_TEST_BEST_PLASMA

/datum/unit_test/mecha_equipment_mount_matrix/start()
	var/turf/T = get_test_centre()
	//can_attach() of every equipment type on every exosuit type, with the exosuit emptied, maintenance ready and not a killdozer.
	var/list/table = list(
		/obj/item/mecha_parts/mecha_equipment = list(
			/obj/mecha/combat/durand, /obj/mecha/combat/durand/old, /obj/mecha/combat/gygax, /obj/mecha/combat/gygax/dark, /obj/mecha/combat/honker,
			/obj/mecha/combat/marauder, /obj/mecha/combat/marauder/mauler, /obj/mecha/combat/marauder/seraph, /obj/mecha/combat/marauder/series,
			/obj/mecha/combat/phazon, /obj/mecha/combat/roswell, /obj/mecha/combat/roswell/preloaded, /obj/mecha/medical/odysseus,
			/obj/mecha/medical/odysseus/murdysseus, /obj/mecha/working/clarke, /obj/mecha/working/hoverpod, /obj/mecha/working/ripley,
			/obj/mecha/working/ripley/mining, /obj/mecha/working/ripley/mk2, /obj/mecha/working/ripley/mk2/firefighter,
			/obj/mecha/working/ripley/mk2/firefighter/deathripley, /obj/mecha/working/ripley/mk2/pai_mech_active_pilot, /obj/mecha/working/ripley/preloaded
		),
		/obj/item/mecha_parts/mecha_equipment/anticcw_armor_booster = list(
			/obj/mecha/combat/durand, /obj/mecha/combat/durand/old, /obj/mecha/combat/gygax, /obj/mecha/combat/gygax/dark, /obj/mecha/combat/marauder,
			/obj/mecha/combat/marauder/mauler, /obj/mecha/combat/marauder/seraph, /obj/mecha/combat/marauder/series, /obj/mecha/combat/phazon,
			/obj/mecha/combat/roswell, /obj/mecha/combat/roswell/preloaded, /obj/mecha/medical/odysseus, /obj/mecha/medical/odysseus/murdysseus,
			/obj/mecha/working/hoverpod, /obj/mecha/working/ripley, /obj/mecha/working/ripley/mining, /obj/mecha/working/ripley/mk2,
			/obj/mecha/working/ripley/mk2/firefighter, /obj/mecha/working/ripley/mk2/firefighter/deathripley,
			/obj/mecha/working/ripley/mk2/pai_mech_active_pilot, /obj/mecha/working/ripley/preloaded
		),
		/obj/item/mecha_parts/mecha_equipment/antiproj_armor_booster = list(
			/obj/mecha/combat/durand, /obj/mecha/combat/durand/old, /obj/mecha/combat/gygax, /obj/mecha/combat/gygax/dark, /obj/mecha/combat/marauder,
			/obj/mecha/combat/marauder/mauler, /obj/mecha/combat/marauder/seraph, /obj/mecha/combat/marauder/series, /obj/mecha/combat/phazon,
			/obj/mecha/combat/roswell, /obj/mecha/combat/roswell/preloaded, /obj/mecha/medical/odysseus, /obj/mecha/medical/odysseus/murdysseus,
			/obj/mecha/working/hoverpod, /obj/mecha/working/ripley, /obj/mecha/working/ripley/mining, /obj/mecha/working/ripley/mk2,
			/obj/mecha/working/ripley/mk2/firefighter, /obj/mecha/working/ripley/mk2/firefighter/deathripley,
			/obj/mecha/working/ripley/mk2/pai_mech_active_pilot, /obj/mecha/working/ripley/preloaded
		),
		/obj/item/mecha_parts/mecha_equipment/booster = list(
			/obj/mecha/combat/durand, /obj/mecha/combat/durand/old, /obj/mecha/combat/gygax, /obj/mecha/combat/gygax/dark, /obj/mecha/combat/honker,
			/obj/mecha/combat/phazon, /obj/mecha/medical/odysseus/murdysseus, /obj/mecha/working/clarke, /obj/mecha/working/hoverpod,
			/obj/mecha/working/ripley, /obj/mecha/working/ripley/mining, /obj/mecha/working/ripley/mk2, /obj/mecha/working/ripley/mk2/firefighter,
			/obj/mecha/working/ripley/mk2/firefighter/deathripley, /obj/mecha/working/ripley/mk2/pai_mech_active_pilot, /obj/mecha/working/ripley/preloaded
		),
		/obj/item/mecha_parts/mecha_equipment/generator = list(
			/obj/mecha/combat/durand, /obj/mecha/combat/durand/old, /obj/mecha/combat/gygax, /obj/mecha/combat/gygax/dark, /obj/mecha/combat/honker,
			/obj/mecha/combat/marauder, /obj/mecha/combat/marauder/mauler, /obj/mecha/combat/marauder/seraph, /obj/mecha/combat/marauder/series,
			/obj/mecha/combat/phazon, /obj/mecha/combat/roswell, /obj/mecha/combat/roswell/preloaded, /obj/mecha/medical/odysseus,
			/obj/mecha/medical/odysseus/murdysseus, /obj/mecha/working/clarke, /obj/mecha/working/hoverpod, /obj/mecha/working/ripley,
			/obj/mecha/working/ripley/mining, /obj/mecha/working/ripley/mk2, /obj/mecha/working/ripley/mk2/firefighter,
			/obj/mecha/working/ripley/mk2/firefighter/deathripley, /obj/mecha/working/ripley/mk2/pai_mech_active_pilot, /obj/mecha/working/ripley/preloaded
		),
		/obj/item/mecha_parts/mecha_equipment/generator/nuclear = list(
			/obj/mecha/combat/durand, /obj/mecha/combat/durand/old, /obj/mecha/combat/gygax, /obj/mecha/combat/gygax/dark, /obj/mecha/combat/honker,
			/obj/mecha/combat/marauder, /obj/mecha/combat/marauder/mauler, /obj/mecha/combat/marauder/seraph, /obj/mecha/combat/marauder/series,
			/obj/mecha/combat/phazon, /obj/mecha/combat/roswell, /obj/mecha/combat/roswell/preloaded, /obj/mecha/medical/odysseus,
			/obj/mecha/medical/odysseus/murdysseus, /obj/mecha/working/clarke, /obj/mecha/working/hoverpod, /obj/mecha/working/ripley,
			/obj/mecha/working/ripley/mining, /obj/mecha/working/ripley/mk2, /obj/mecha/working/ripley/mk2/firefighter,
			/obj/mecha/working/ripley/mk2/firefighter/deathripley, /obj/mecha/working/ripley/mk2/pai_mech_active_pilot, /obj/mecha/working/ripley/preloaded
		),
		/obj/item/mecha_parts/mecha_equipment/gravcatapult = list(
			/obj/mecha/combat/durand, /obj/mecha/combat/durand/old, /obj/mecha/combat/gygax, /obj/mecha/combat/gygax/dark, /obj/mecha/combat/honker,
			/obj/mecha/combat/marauder, /obj/mecha/combat/marauder/mauler, /obj/mecha/combat/marauder/seraph, /obj/mecha/combat/marauder/series,
			/obj/mecha/combat/phazon, /obj/mecha/combat/roswell, /obj/mecha/combat/roswell/preloaded, /obj/mecha/medical/odysseus,
			/obj/mecha/medical/odysseus/murdysseus, /obj/mecha/working/clarke, /obj/mecha/working/hoverpod, /obj/mecha/working/ripley,
			/obj/mecha/working/ripley/mining, /obj/mecha/working/ripley/mk2, /obj/mecha/working/ripley/mk2/firefighter,
			/obj/mecha/working/ripley/mk2/firefighter/deathripley, /obj/mecha/working/ripley/mk2/pai_mech_active_pilot, /obj/mecha/working/ripley/preloaded
		),
		/obj/item/mecha_parts/mecha_equipment/jetpack = list(
			/obj/mecha/combat/durand, /obj/mecha/combat/durand/old, /obj/mecha/combat/gygax, /obj/mecha/combat/gygax/dark, /obj/mecha/combat/honker,
			/obj/mecha/combat/marauder, /obj/mecha/combat/marauder/mauler, /obj/mecha/combat/marauder/seraph, /obj/mecha/combat/marauder/series,
			/obj/mecha/combat/phazon, /obj/mecha/combat/roswell, /obj/mecha/combat/roswell/preloaded, /obj/mecha/medical/odysseus,
			/obj/mecha/medical/odysseus/murdysseus, /obj/mecha/working/clarke, /obj/mecha/working/hoverpod, /obj/mecha/working/ripley,
			/obj/mecha/working/ripley/mining, /obj/mecha/working/ripley/mk2, /obj/mecha/working/ripley/mk2/firefighter,
			/obj/mecha/working/ripley/mk2/firefighter/deathripley, /obj/mecha/working/ripley/mk2/pai_mech_active_pilot, /obj/mecha/working/ripley/preloaded
		),
		/obj/item/mecha_parts/mecha_equipment/passive = list(
			/obj/mecha/combat/durand, /obj/mecha/combat/durand/old, /obj/mecha/combat/gygax, /obj/mecha/combat/gygax/dark, /obj/mecha/combat/honker,
			/obj/mecha/combat/marauder, /obj/mecha/combat/marauder/mauler, /obj/mecha/combat/marauder/seraph, /obj/mecha/combat/marauder/series,
			/obj/mecha/combat/phazon, /obj/mecha/combat/roswell, /obj/mecha/combat/roswell/preloaded, /obj/mecha/medical/odysseus,
			/obj/mecha/medical/odysseus/murdysseus, /obj/mecha/working/clarke, /obj/mecha/working/hoverpod, /obj/mecha/working/ripley,
			/obj/mecha/working/ripley/mining, /obj/mecha/working/ripley/mk2, /obj/mecha/working/ripley/mk2/firefighter,
			/obj/mecha/working/ripley/mk2/firefighter/deathripley, /obj/mecha/working/ripley/mk2/pai_mech_active_pilot, /obj/mecha/working/ripley/preloaded
		),
		/obj/item/mecha_parts/mecha_equipment/passive/killdozer_kit = list(
			/obj/mecha/working/ripley, /obj/mecha/working/ripley/mining, /obj/mecha/working/ripley/mk2, /obj/mecha/working/ripley/mk2/firefighter,
			/obj/mecha/working/ripley/mk2/firefighter/deathripley, /obj/mecha/working/ripley/mk2/pai_mech_active_pilot, /obj/mecha/working/ripley/preloaded
		),
		/obj/item/mecha_parts/mecha_equipment/passive/rack = list(
			/obj/mecha/combat/durand, /obj/mecha/combat/durand/old, /obj/mecha/combat/gygax, /obj/mecha/combat/gygax/dark, /obj/mecha/combat/honker,
			/obj/mecha/combat/marauder, /obj/mecha/combat/marauder/mauler, /obj/mecha/combat/marauder/seraph, /obj/mecha/combat/marauder/series,
			/obj/mecha/combat/phazon, /obj/mecha/combat/roswell, /obj/mecha/combat/roswell/preloaded, /obj/mecha/medical/odysseus,
			/obj/mecha/medical/odysseus/murdysseus, /obj/mecha/working/clarke, /obj/mecha/working/hoverpod, /obj/mecha/working/ripley,
			/obj/mecha/working/ripley/mining, /obj/mecha/working/ripley/mk2, /obj/mecha/working/ripley/mk2/firefighter,
			/obj/mecha/working/ripley/mk2/firefighter/deathripley, /obj/mecha/working/ripley/mk2/pai_mech_active_pilot, /obj/mecha/working/ripley/preloaded
		),
		/obj/item/mecha_parts/mecha_equipment/passive/runningboard = list(
			/obj/mecha/working/clarke, /obj/mecha/working/hoverpod, /obj/mecha/working/ripley, /obj/mecha/working/ripley/mining, /obj/mecha/working/ripley/mk2,
			/obj/mecha/working/ripley/mk2/firefighter, /obj/mecha/working/ripley/mk2/firefighter/deathripley,
			/obj/mecha/working/ripley/mk2/pai_mech_active_pilot, /obj/mecha/working/ripley/preloaded
		),
		/obj/item/mecha_parts/mecha_equipment/repair_droid = list(
			/obj/mecha/combat/durand, /obj/mecha/combat/durand/old, /obj/mecha/combat/gygax, /obj/mecha/combat/gygax/dark, /obj/mecha/combat/honker,
			/obj/mecha/combat/marauder, /obj/mecha/combat/marauder/mauler, /obj/mecha/combat/marauder/seraph, /obj/mecha/combat/marauder/series,
			/obj/mecha/combat/phazon, /obj/mecha/combat/roswell, /obj/mecha/combat/roswell/preloaded, /obj/mecha/medical/odysseus,
			/obj/mecha/medical/odysseus/murdysseus, /obj/mecha/working/clarke, /obj/mecha/working/hoverpod, /obj/mecha/working/ripley,
			/obj/mecha/working/ripley/mining, /obj/mecha/working/ripley/mk2, /obj/mecha/working/ripley/mk2/firefighter,
			/obj/mecha/working/ripley/mk2/firefighter/deathripley, /obj/mecha/working/ripley/mk2/pai_mech_active_pilot, /obj/mecha/working/ripley/preloaded
		),
		/obj/item/mecha_parts/mecha_equipment/teleporter = list(
			/obj/mecha/combat/durand, /obj/mecha/combat/durand/old, /obj/mecha/combat/gygax, /obj/mecha/combat/gygax/dark, /obj/mecha/combat/honker,
			/obj/mecha/combat/marauder, /obj/mecha/combat/marauder/mauler, /obj/mecha/combat/marauder/seraph, /obj/mecha/combat/marauder/series,
			/obj/mecha/combat/phazon, /obj/mecha/combat/roswell, /obj/mecha/combat/roswell/preloaded, /obj/mecha/medical/odysseus,
			/obj/mecha/medical/odysseus/murdysseus, /obj/mecha/working/clarke, /obj/mecha/working/hoverpod, /obj/mecha/working/ripley,
			/obj/mecha/working/ripley/mining, /obj/mecha/working/ripley/mk2, /obj/mecha/working/ripley/mk2/firefighter,
			/obj/mecha/working/ripley/mk2/firefighter/deathripley, /obj/mecha/working/ripley/mk2/pai_mech_active_pilot, /obj/mecha/working/ripley/preloaded
		),
		/obj/item/mecha_parts/mecha_equipment/tesla_energy_relay = list(
			/obj/mecha/combat/durand, /obj/mecha/combat/durand/old, /obj/mecha/combat/gygax, /obj/mecha/combat/gygax/dark, /obj/mecha/combat/honker,
			/obj/mecha/combat/marauder, /obj/mecha/combat/marauder/mauler, /obj/mecha/combat/marauder/seraph, /obj/mecha/combat/marauder/series,
			/obj/mecha/combat/phazon, /obj/mecha/combat/roswell, /obj/mecha/combat/roswell/preloaded, /obj/mecha/medical/odysseus,
			/obj/mecha/medical/odysseus/murdysseus, /obj/mecha/working/clarke, /obj/mecha/working/hoverpod, /obj/mecha/working/ripley,
			/obj/mecha/working/ripley/mining, /obj/mecha/working/ripley/mk2, /obj/mecha/working/ripley/mk2/firefighter,
			/obj/mecha/working/ripley/mk2/firefighter/deathripley, /obj/mecha/working/ripley/mk2/pai_mech_active_pilot, /obj/mecha/working/ripley/preloaded
		),
		/obj/item/mecha_parts/mecha_equipment/tool = list(
			/obj/mecha/combat/durand, /obj/mecha/combat/durand/old, /obj/mecha/combat/gygax, /obj/mecha/combat/gygax/dark, /obj/mecha/combat/honker,
			/obj/mecha/combat/marauder, /obj/mecha/combat/marauder/mauler, /obj/mecha/combat/marauder/seraph, /obj/mecha/combat/marauder/series,
			/obj/mecha/combat/phazon, /obj/mecha/combat/roswell, /obj/mecha/combat/roswell/preloaded, /obj/mecha/medical/odysseus,
			/obj/mecha/medical/odysseus/murdysseus, /obj/mecha/working/clarke, /obj/mecha/working/hoverpod, /obj/mecha/working/ripley,
			/obj/mecha/working/ripley/mining, /obj/mecha/working/ripley/mk2, /obj/mecha/working/ripley/mk2/firefighter,
			/obj/mecha/working/ripley/mk2/firefighter/deathripley, /obj/mecha/working/ripley/mk2/pai_mech_active_pilot, /obj/mecha/working/ripley/preloaded
		),
		/obj/item/mecha_parts/mecha_equipment/tool/ayy = list(
			/obj/mecha/combat/roswell, /obj/mecha/combat/roswell/preloaded
		),
		/obj/item/mecha_parts/mecha_equipment/tool/ayy/abductor = list(
			/obj/mecha/combat/roswell, /obj/mecha/combat/roswell/preloaded
		),
		/obj/item/mecha_parts/mecha_equipment/tool/ayy/prober = list(
			/obj/mecha/combat/roswell, /obj/mecha/combat/roswell/preloaded
		),
		/obj/item/mecha_parts/mecha_equipment/tool/cable_layer = list(
			/obj/mecha/working/clarke, /obj/mecha/working/hoverpod, /obj/mecha/working/ripley, /obj/mecha/working/ripley/mining, /obj/mecha/working/ripley/mk2,
			/obj/mecha/working/ripley/mk2/firefighter, /obj/mecha/working/ripley/mk2/firefighter/deathripley,
			/obj/mecha/working/ripley/mk2/pai_mech_active_pilot, /obj/mecha/working/ripley/preloaded
		),
		/obj/item/mecha_parts/mecha_equipment/tool/collector = list(
			/obj/mecha/combat/durand, /obj/mecha/combat/durand/old, /obj/mecha/combat/gygax, /obj/mecha/combat/gygax/dark, /obj/mecha/combat/honker,
			/obj/mecha/combat/marauder, /obj/mecha/combat/marauder/mauler, /obj/mecha/combat/marauder/seraph, /obj/mecha/combat/marauder/series,
			/obj/mecha/combat/phazon, /obj/mecha/combat/roswell, /obj/mecha/combat/roswell/preloaded, /obj/mecha/medical/odysseus,
			/obj/mecha/medical/odysseus/murdysseus, /obj/mecha/working/clarke, /obj/mecha/working/hoverpod, /obj/mecha/working/ripley,
			/obj/mecha/working/ripley/mining, /obj/mecha/working/ripley/mk2, /obj/mecha/working/ripley/mk2/firefighter,
			/obj/mecha/working/ripley/mk2/firefighter/deathripley, /obj/mecha/working/ripley/mk2/pai_mech_active_pilot, /obj/mecha/working/ripley/preloaded
		),
		/obj/item/mecha_parts/mecha_equipment/tool/drill = list(
			/obj/mecha/combat/durand, /obj/mecha/combat/durand/old, /obj/mecha/combat/gygax, /obj/mecha/combat/gygax/dark, /obj/mecha/combat/honker,
			/obj/mecha/combat/marauder, /obj/mecha/combat/marauder/mauler, /obj/mecha/combat/marauder/seraph, /obj/mecha/combat/marauder/series,
			/obj/mecha/combat/phazon, /obj/mecha/combat/roswell, /obj/mecha/combat/roswell/preloaded, /obj/mecha/working/hoverpod, /obj/mecha/working/ripley,
			/obj/mecha/working/ripley/mining, /obj/mecha/working/ripley/mk2, /obj/mecha/working/ripley/mk2/firefighter,
			/obj/mecha/working/ripley/mk2/firefighter/deathripley, /obj/mecha/working/ripley/mk2/pai_mech_active_pilot, /obj/mecha/working/ripley/preloaded
		),
		/obj/item/mecha_parts/mecha_equipment/tool/drill/diamonddrill = list(
			/obj/mecha/combat/durand, /obj/mecha/combat/durand/old, /obj/mecha/combat/gygax, /obj/mecha/combat/gygax/dark, /obj/mecha/combat/honker,
			/obj/mecha/combat/marauder, /obj/mecha/combat/marauder/mauler, /obj/mecha/combat/marauder/seraph, /obj/mecha/combat/marauder/series,
			/obj/mecha/combat/phazon, /obj/mecha/combat/roswell, /obj/mecha/combat/roswell/preloaded, /obj/mecha/working/hoverpod, /obj/mecha/working/ripley,
			/obj/mecha/working/ripley/mining, /obj/mecha/working/ripley/mk2, /obj/mecha/working/ripley/mk2/firefighter,
			/obj/mecha/working/ripley/mk2/firefighter/deathripley, /obj/mecha/working/ripley/mk2/pai_mech_active_pilot, /obj/mecha/working/ripley/preloaded
		),
		/obj/item/mecha_parts/mecha_equipment/tool/extinguisher = list(
			/obj/mecha/working/clarke, /obj/mecha/working/ripley/mk2/firefighter, /obj/mecha/working/ripley/mk2/firefighter/deathripley
		),
		/obj/item/mecha_parts/mecha_equipment/tool/hydraulic_clamp = list(
			/obj/mecha/working/clarke, /obj/mecha/working/hoverpod, /obj/mecha/working/ripley, /obj/mecha/working/ripley/mining, /obj/mecha/working/ripley/mk2,
			/obj/mecha/working/ripley/mk2/firefighter, /obj/mecha/working/ripley/mk2/firefighter/deathripley,
			/obj/mecha/working/ripley/mk2/pai_mech_active_pilot, /obj/mecha/working/ripley/preloaded
		),
		/obj/item/mecha_parts/mecha_equipment/tool/jail = list(
			/obj/mecha/combat/durand, /obj/mecha/combat/durand/old, /obj/mecha/combat/gygax, /obj/mecha/combat/gygax/dark, /obj/mecha/combat/honker,
			/obj/mecha/combat/marauder, /obj/mecha/combat/marauder/mauler, /obj/mecha/combat/marauder/seraph, /obj/mecha/combat/marauder/series,
			/obj/mecha/combat/phazon, /obj/mecha/combat/roswell, /obj/mecha/combat/roswell/preloaded
		),
		/obj/item/mecha_parts/mecha_equipment/tool/pai_mech_action_recorder = list(
			/obj/mecha/combat/durand, /obj/mecha/combat/durand/old, /obj/mecha/combat/gygax, /obj/mecha/combat/gygax/dark, /obj/mecha/combat/honker,
			/obj/mecha/combat/marauder, /obj/mecha/combat/marauder/mauler, /obj/mecha/combat/marauder/seraph, /obj/mecha/combat/marauder/series,
			/obj/mecha/combat/phazon, /obj/mecha/combat/roswell, /obj/mecha/combat/roswell/preloaded, /obj/mecha/medical/odysseus,
			/obj/mecha/medical/odysseus/murdysseus, /obj/mecha/working/clarke, /obj/mecha/working/hoverpod, /obj/mecha/working/ripley,
			/obj/mecha/working/ripley/mining, /obj/mecha/working/ripley/mk2, /obj/mecha/working/ripley/mk2/firefighter,
			/obj/mecha/working/ripley/mk2/firefighter/deathripley, /obj/mecha/working/ripley/mk2/pai_mech_active_pilot, /obj/mecha/working/ripley/preloaded
		),
		/obj/item/mecha_parts/mecha_equipment/tool/red = list(
			/obj/mecha/combat/durand, /obj/mecha/combat/durand/old, /obj/mecha/combat/gygax, /obj/mecha/combat/gygax/dark, /obj/mecha/combat/honker,
			/obj/mecha/combat/marauder, /obj/mecha/combat/marauder/mauler, /obj/mecha/combat/marauder/seraph, /obj/mecha/combat/marauder/series,
			/obj/mecha/combat/phazon, /obj/mecha/combat/roswell, /obj/mecha/combat/roswell/preloaded, /obj/mecha/medical/odysseus,
			/obj/mecha/medical/odysseus/murdysseus, /obj/mecha/working/clarke, /obj/mecha/working/hoverpod, /obj/mecha/working/ripley,
			/obj/mecha/working/ripley/mining, /obj/mecha/working/ripley/mk2, /obj/mecha/working/ripley/mk2/firefighter,
			/obj/mecha/working/ripley/mk2/firefighter/deathripley, /obj/mecha/working/ripley/mk2/pai_mech_active_pilot, /obj/mecha/working/ripley/preloaded
		),
		/obj/item/mecha_parts/mecha_equipment/tool/ripleyupgrade = list(
			/obj/mecha/working/ripley, /obj/mecha/working/ripley/mining, /obj/mecha/working/ripley/preloaded
		),
		/obj/item/mecha_parts/mecha_equipment/tool/safety_clamp = list(
			/obj/mecha/working/ripley, /obj/mecha/working/ripley/mining, /obj/mecha/working/ripley/mk2, /obj/mecha/working/ripley/mk2/firefighter,
			/obj/mecha/working/ripley/mk2/firefighter/deathripley, /obj/mecha/working/ripley/mk2/pai_mech_active_pilot, /obj/mecha/working/ripley/preloaded
		),
		/obj/item/mecha_parts/mecha_equipment/tool/scythe = list(
			/obj/mecha/working/hoverpod, /obj/mecha/working/ripley, /obj/mecha/working/ripley/mining, /obj/mecha/working/ripley/mk2,
			/obj/mecha/working/ripley/mk2/firefighter, /obj/mecha/working/ripley/mk2/firefighter/deathripley,
			/obj/mecha/working/ripley/mk2/pai_mech_active_pilot, /obj/mecha/working/ripley/preloaded
		),
		/obj/item/mecha_parts/mecha_equipment/tool/sleeper = list(
			/obj/mecha/medical/odysseus, /obj/mecha/medical/odysseus/murdysseus
		),
		/obj/item/mecha_parts/mecha_equipment/tool/switchtool = list(
			/obj/mecha/working/clarke
		),
		/obj/item/mecha_parts/mecha_equipment/tool/syringe_gun = list(
			/obj/mecha/medical/odysseus, /obj/mecha/medical/odysseus/murdysseus
		),
		/obj/item/mecha_parts/mecha_equipment/tool/tiler = list(
			/obj/mecha/combat/durand, /obj/mecha/combat/durand/old, /obj/mecha/combat/gygax, /obj/mecha/combat/gygax/dark, /obj/mecha/combat/honker,
			/obj/mecha/combat/marauder, /obj/mecha/combat/marauder/mauler, /obj/mecha/combat/marauder/seraph, /obj/mecha/combat/marauder/series,
			/obj/mecha/combat/phazon, /obj/mecha/combat/roswell, /obj/mecha/combat/roswell/preloaded, /obj/mecha/medical/odysseus,
			/obj/mecha/medical/odysseus/murdysseus, /obj/mecha/working/clarke, /obj/mecha/working/hoverpod, /obj/mecha/working/ripley,
			/obj/mecha/working/ripley/mining, /obj/mecha/working/ripley/mk2, /obj/mecha/working/ripley/mk2/firefighter,
			/obj/mecha/working/ripley/mk2/firefighter/deathripley, /obj/mecha/working/ripley/mk2/pai_mech_active_pilot, /obj/mecha/working/ripley/preloaded
		),
		/obj/item/mecha_parts/mecha_equipment/weapon = list(
			/obj/mecha/combat/durand, /obj/mecha/combat/durand/old, /obj/mecha/combat/gygax, /obj/mecha/combat/gygax/dark, /obj/mecha/combat/honker,
			/obj/mecha/combat/marauder, /obj/mecha/combat/marauder/mauler, /obj/mecha/combat/marauder/seraph, /obj/mecha/combat/marauder/series,
			/obj/mecha/combat/phazon, /obj/mecha/combat/roswell, /obj/mecha/combat/roswell/preloaded
		),
		/obj/item/mecha_parts/mecha_equipment/weapon/ballistic = list(
			/obj/mecha/combat/durand, /obj/mecha/combat/durand/old, /obj/mecha/combat/gygax, /obj/mecha/combat/gygax/dark, /obj/mecha/combat/honker,
			/obj/mecha/combat/marauder, /obj/mecha/combat/marauder/mauler, /obj/mecha/combat/marauder/seraph, /obj/mecha/combat/marauder/series,
			/obj/mecha/combat/phazon, /obj/mecha/combat/roswell, /obj/mecha/combat/roswell/preloaded
		),
		/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/lmg = list(
			/obj/mecha/combat/durand, /obj/mecha/combat/durand/old, /obj/mecha/combat/gygax, /obj/mecha/combat/gygax/dark, /obj/mecha/combat/honker,
			/obj/mecha/combat/marauder, /obj/mecha/combat/marauder/mauler, /obj/mecha/combat/marauder/seraph, /obj/mecha/combat/marauder/series,
			/obj/mecha/combat/phazon, /obj/mecha/combat/roswell, /obj/mecha/combat/roswell/preloaded
		),
		/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/missile_rack = list(
			/obj/mecha/combat/durand, /obj/mecha/combat/durand/old, /obj/mecha/combat/gygax, /obj/mecha/combat/gygax/dark, /obj/mecha/combat/honker,
			/obj/mecha/combat/marauder, /obj/mecha/combat/marauder/mauler, /obj/mecha/combat/marauder/seraph, /obj/mecha/combat/marauder/series,
			/obj/mecha/combat/phazon, /obj/mecha/combat/roswell, /obj/mecha/combat/roswell/preloaded
		),
		/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/missile_rack/banana_mortar = list(
			/obj/mecha/combat/honker
		),
		/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/missile_rack/bolas = list(
			/obj/mecha/combat/durand, /obj/mecha/combat/durand/old, /obj/mecha/combat/gygax, /obj/mecha/combat/gygax/dark, /obj/mecha/combat/honker,
			/obj/mecha/combat/marauder, /obj/mecha/combat/marauder/mauler, /obj/mecha/combat/marauder/seraph, /obj/mecha/combat/marauder/series,
			/obj/mecha/combat/phazon, /obj/mecha/combat/roswell, /obj/mecha/combat/roswell/preloaded
		),
		/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/missile_rack/bolas/restrainment = list(
			/obj/mecha/combat/durand, /obj/mecha/combat/durand/old, /obj/mecha/combat/gygax, /obj/mecha/combat/gygax/dark, /obj/mecha/combat/honker,
			/obj/mecha/combat/marauder, /obj/mecha/combat/marauder/mauler, /obj/mecha/combat/marauder/seraph, /obj/mecha/combat/marauder/series,
			/obj/mecha/combat/phazon, /obj/mecha/combat/roswell, /obj/mecha/combat/roswell/preloaded
		),
		/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/missile_rack/creampie_mortar = list(
			/obj/mecha/combat/honker
		),
		/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/missile_rack/flashbang = list(
			/obj/mecha/combat/durand, /obj/mecha/combat/durand/old, /obj/mecha/combat/gygax, /obj/mecha/combat/gygax/dark, /obj/mecha/combat/honker,
			/obj/mecha/combat/marauder, /obj/mecha/combat/marauder/mauler, /obj/mecha/combat/marauder/seraph, /obj/mecha/combat/marauder/series,
			/obj/mecha/combat/phazon, /obj/mecha/combat/roswell, /obj/mecha/combat/roswell/preloaded
		),
		/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/missile_rack/flashbang/clusterbang = list(
			/obj/mecha/combat/durand, /obj/mecha/combat/durand/old, /obj/mecha/combat/gygax, /obj/mecha/combat/gygax/dark, /obj/mecha/combat/honker,
			/obj/mecha/combat/marauder, /obj/mecha/combat/marauder/mauler, /obj/mecha/combat/marauder/seraph, /obj/mecha/combat/marauder/series,
			/obj/mecha/combat/phazon, /obj/mecha/combat/roswell, /obj/mecha/combat/roswell/preloaded
		),
		/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/missile_rack/flashbang/clusterbang/limited = list(
			/obj/mecha/combat/durand, /obj/mecha/combat/durand/old, /obj/mecha/combat/gygax, /obj/mecha/combat/gygax/dark, /obj/mecha/combat/honker,
			/obj/mecha/combat/marauder, /obj/mecha/combat/marauder/mauler, /obj/mecha/combat/marauder/seraph, /obj/mecha/combat/marauder/series,
			/obj/mecha/combat/phazon, /obj/mecha/combat/roswell, /obj/mecha/combat/roswell/preloaded
		),
		/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/missile_rack/flashbang/inflatable = list(
			/obj/mecha/working/clarke
		),
		/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/missile_rack/flashbang/metalfoam = list(
			/obj/mecha/working/clarke
		),
		/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/missile_rack/mousetrap_mortar = list(
			/obj/mecha/combat/honker
		),
		/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/pile_bunker = list(
			/obj/mecha/combat/durand, /obj/mecha/combat/durand/old, /obj/mecha/combat/gygax, /obj/mecha/combat/gygax/dark, /obj/mecha/combat/marauder,
			/obj/mecha/combat/marauder/mauler, /obj/mecha/combat/marauder/seraph, /obj/mecha/combat/marauder/series, /obj/mecha/combat/phazon
		),
		/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/scattershot = list(
			/obj/mecha/combat/durand, /obj/mecha/combat/durand/old, /obj/mecha/combat/gygax, /obj/mecha/combat/gygax/dark, /obj/mecha/combat/honker,
			/obj/mecha/combat/marauder, /obj/mecha/combat/marauder/mauler, /obj/mecha/combat/marauder/seraph, /obj/mecha/combat/marauder/series,
			/obj/mecha/combat/phazon, /obj/mecha/combat/roswell, /obj/mecha/combat/roswell/preloaded
		),
		/obj/item/mecha_parts/mecha_equipment/weapon/energy = list(
			/obj/mecha/combat/durand, /obj/mecha/combat/durand/old, /obj/mecha/combat/gygax, /obj/mecha/combat/gygax/dark, /obj/mecha/combat/honker,
			/obj/mecha/combat/marauder, /obj/mecha/combat/marauder/mauler, /obj/mecha/combat/marauder/seraph, /obj/mecha/combat/marauder/series,
			/obj/mecha/combat/phazon, /obj/mecha/combat/roswell, /obj/mecha/combat/roswell/preloaded
		),
		/obj/item/mecha_parts/mecha_equipment/weapon/energy/ion = list(
			/obj/mecha/combat/durand, /obj/mecha/combat/durand/old, /obj/mecha/combat/gygax, /obj/mecha/combat/gygax/dark, /obj/mecha/combat/honker,
			/obj/mecha/combat/marauder, /obj/mecha/combat/marauder/mauler, /obj/mecha/combat/marauder/seraph, /obj/mecha/combat/marauder/series,
			/obj/mecha/combat/phazon, /obj/mecha/combat/roswell, /obj/mecha/combat/roswell/preloaded
		),
		/obj/item/mecha_parts/mecha_equipment/weapon/energy/laser = list(
			/obj/mecha/combat/durand, /obj/mecha/combat/durand/old, /obj/mecha/combat/gygax, /obj/mecha/combat/gygax/dark, /obj/mecha/combat/honker,
			/obj/mecha/combat/marauder, /obj/mecha/combat/marauder/mauler, /obj/mecha/combat/marauder/seraph, /obj/mecha/combat/marauder/series,
			/obj/mecha/combat/phazon, /obj/mecha/combat/roswell, /obj/mecha/combat/roswell/preloaded
		),
		/obj/item/mecha_parts/mecha_equipment/weapon/energy/laser/heavy = list(
			/obj/mecha/combat/durand, /obj/mecha/combat/durand/old, /obj/mecha/combat/gygax, /obj/mecha/combat/gygax/dark, /obj/mecha/combat/honker,
			/obj/mecha/combat/marauder, /obj/mecha/combat/marauder/mauler, /obj/mecha/combat/marauder/seraph, /obj/mecha/combat/marauder/series,
			/obj/mecha/combat/phazon, /obj/mecha/combat/roswell, /obj/mecha/combat/roswell/preloaded
		),
		/obj/item/mecha_parts/mecha_equipment/weapon/energy/pulse = list(
			/obj/mecha/combat/durand, /obj/mecha/combat/durand/old, /obj/mecha/combat/gygax, /obj/mecha/combat/gygax/dark, /obj/mecha/combat/honker,
			/obj/mecha/combat/marauder, /obj/mecha/combat/marauder/mauler, /obj/mecha/combat/marauder/seraph, /obj/mecha/combat/marauder/series,
			/obj/mecha/combat/phazon, /obj/mecha/combat/roswell, /obj/mecha/combat/roswell/preloaded
		),
		/obj/item/mecha_parts/mecha_equipment/weapon/energy/taser = list(
			/obj/mecha/combat/durand, /obj/mecha/combat/durand/old, /obj/mecha/combat/gygax, /obj/mecha/combat/gygax/dark, /obj/mecha/combat/honker,
			/obj/mecha/combat/marauder, /obj/mecha/combat/marauder/mauler, /obj/mecha/combat/marauder/seraph, /obj/mecha/combat/marauder/series,
			/obj/mecha/combat/phazon, /obj/mecha/combat/roswell, /obj/mecha/combat/roswell/preloaded
		),
		/obj/item/mecha_parts/mecha_equipment/weapon/honker = list(
			/obj/mecha/combat/honker
		),
		/obj/item/mecha_parts/mecha_equipment/wormhole_generator = list(
			/obj/mecha/combat/durand, /obj/mecha/combat/durand/old, /obj/mecha/combat/gygax, /obj/mecha/combat/gygax/dark, /obj/mecha/combat/honker,
			/obj/mecha/combat/marauder, /obj/mecha/combat/marauder/mauler, /obj/mecha/combat/marauder/seraph, /obj/mecha/combat/marauder/series,
			/obj/mecha/combat/phazon, /obj/mecha/combat/roswell, /obj/mecha/combat/roswell/preloaded, /obj/mecha/medical/odysseus,
			/obj/mecha/medical/odysseus/murdysseus, /obj/mecha/working/clarke, /obj/mecha/working/hoverpod, /obj/mecha/working/ripley,
			/obj/mecha/working/ripley/mining, /obj/mecha/working/ripley/mk2, /obj/mecha/working/ripley/mk2/firefighter,
			/obj/mecha/working/ripley/mk2/firefighter/deathripley, /obj/mecha/working/ripley/mk2/pai_mech_active_pilot, /obj/mecha/working/ripley/preloaded
		)
	)
	//Equipment that allows only one per exosuit refuses everywhere once a copy is fitted.
	var/list/one_per = list(
		/obj/item/mecha_parts/mecha_equipment/anticcw_armor_booster,
		/obj/item/mecha_parts/mecha_equipment/booster,
		/obj/item/mecha_parts/mecha_equipment/antiproj_armor_booster,
		/obj/item/mecha_parts/mecha_equipment/jetpack,
		/obj/item/mecha_parts/mecha_equipment/tesla_energy_relay,
		/obj/item/mecha_parts/mecha_equipment/tool/ayy/prober
	)
	var/list/modules = list()
	var/list/spares = list()
	for(var/mtype in typesof(/obj/item/mecha_parts/mecha_equipment))
		if(findtext("[mtype]", "unit_test"))
			continue
		var/obj/item/mecha_parts/mecha_equipment/E = new mtype(T)
		if(QDELETED(E)) //Random weapons replace themselves with a real one.
			continue
		if(!table[mtype])
			TEST_FAIL("[mtype] has no row in the mount table.")
			qdel(E)
			continue
		modules[mtype] = E
		spares[mtype] = allocate(mtype, T)
	for(var/ctype in typesof(/obj/mecha) - list(/obj/mecha, /obj/mecha/working, /obj/mecha/combat, /obj/mecha/medical))
		if(findtext("[ctype]", "unit_test"))
			continue
		var/obj/mecha/M = allocate(ctype, T)
		M.equipment.Cut()
		M.occupant = null
		M.mech_maints_ready = TRUE
		if(istype(M, /obj/mecha/working))
			var/obj/mecha/working/W = M
			W.cargo.Cut()
		for(var/mtype in modules)
			var/obj/item/mecha_parts/mecha_equipment/E = modules[mtype]
			var/fits = (ctype in table[mtype]) ? TRUE : FALSE
			if(E.can_attach(M) != fits)
				TEST_FAIL("[mtype] on [ctype]: can_attach() was [!fits], expected [fits].")
			M.equipment += spares[mtype]
			if(mtype in one_per)
				fits = FALSE
			if(E.can_attach(M) != fits)
				TEST_FAIL("[mtype] on [ctype] with one fitted: can_attach() was [!fits], expected [fits].")
			M.equipment -= spares[mtype]
	for(var/mtype in modules)
		qdel(modules[mtype])

/// Checks that a refused attachment tells the user why, and stays silent without a user.
/datum/unit_test/proc/unit_test_mecha_refusal(obj/item/mecha_parts/mecha_equipment/E, obj/mecha/M, expected)
	var/datum/log/user = new
	TEST_ASSERT(!E.can_attach(M), "[E.type] was not refused by [M.type].")
	TEST_ASSERT(!E.can_attach(M, user), "[E.type] was not refused by [M.type] when asked with a user.")
	TEST_ASSERT(findtext(user.log, expected), "[E.type] refused [M.type] without saying \"[expected]\", saw \"[user.log]\".")

/datum/unit_test/mecha_equipment_refusal_messages/start()
	var/turf/T = get_test_centre()
	var/obj/mecha/working/ripley/R = allocate(/obj/mecha/working/ripley, T)
	R.equipment.Cut()
	R.mech_maints_ready = TRUE
	var/datum/log/user = new

	var/obj/item/mecha_parts/mecha_equipment/tool/sleeper/S = allocate(/obj/item/mecha_parts/mecha_equipment/tool/sleeper, T)
	unit_test_mecha_refusal(S, R, "has nowhere to mount")

	var/obj/item/mecha_parts/mecha_equipment/jetpack/J = allocate(/obj/item/mecha_parts/mecha_equipment/jetpack, T)
	TEST_ASSERT(J.can_attach(R, user), "A jetpack was refused by a bare Ripley.")
	TEST_ASSERT(!length(user.log), "An accepted jetpack still told the user something.")
	R.equipment += allocate(/obj/item/mecha_parts/mecha_equipment/jetpack, T)
	unit_test_mecha_refusal(J, R, "already has a")
	R.equipment.Cut()

	var/obj/mecha/combat/roswell/A = allocate(/obj/mecha/combat/roswell, T)
	A.equipment.Cut()
	var/obj/item/mecha_parts/mecha_equipment/tool/ayy/prober/P = allocate(/obj/item/mecha_parts/mecha_equipment/tool/ayy/prober, T)
	var/obj/item/mecha_parts/mecha_equipment/anticcw_armor_booster/B = allocate(/obj/item/mecha_parts/mecha_equipment/anticcw_armor_booster, T)
	A.equipment += B
	unit_test_mecha_refusal(P, A, "can't work alongside")
	A.equipment -= B
	A.equipment += P
	unit_test_mecha_refusal(B, A, "can't work alongside")

	var/obj/item/mecha_parts/mecha_equipment/tool/ripleyupgrade/U = allocate(/obj/item/mecha_parts/mecha_equipment/tool/ripleyupgrade, T)
	TEST_ASSERT(U.can_attach(R, user), "The Ripley upgrade was refused by a Ripley that meets every requirement.")
	var/obj/mecha/working/ripley/mk2/canopied = allocate(/obj/mecha/working/ripley/mk2, T)
	canopied.equipment.Cut()
	canopied.mech_maints_ready = TRUE
	unit_test_mecha_refusal(U, canopied, "already has a pressurized canopy")
	R.cargo += allocate(/obj/item/weapon/storage/toolbox, T)
	unit_test_mecha_refusal(U, R, "cargo compartment must be empty")
	R.cargo.Cut()
	R.mech_maints_ready = FALSE
	unit_test_mecha_refusal(U, R, "maintenance protocols must be enabled")
	R.mech_maints_ready = TRUE
	R.occupant = user
	unit_test_mecha_refusal(U, R, "must be unoccupied")
	R.occupant = null
	var/obj/item/weapon/cell/battery = R.cell
	R.cell = null
	unit_test_mecha_refusal(U, R, "needs a power cell")
	R.cell = battery

/datum/unit_test/mecha_equipment_attach_caller/start()
	var/turf/T = get_test_centre()
	var/obj/mecha/working/ripley/R = allocate(/obj/mecha/working/ripley, T)
	R.equipment.Cut()
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human)
	var/datum/log/refused_log = new //A refusal never reaches the user's hands, so a log stands in for the user.
	var/obj/item/mecha_parts/mecha_equipment/tool/extinguisher/E = allocate(/obj/item/mecha_parts/mecha_equipment/tool/extinguisher, T)

	R.attackby(E, refused_log)
	TEST_ASSERT(!(E in R.equipment), "A Ripley took a module it has no mount for.")
	TEST_ASSERT(findtext(refused_log.log, "has nowhere to mount"), "The refused module did not say why, saw \"[refused_log.log]\".")

	var/obj/item/mecha_parts/mecha_equipment/killdozer = allocate(/obj/item/mecha_parts/mecha_equipment/passive/killdozer_kit, T)
	R.equipment += killdozer
	user.put_in_hands(E)
	R.attackby(E, user)
	TEST_ASSERT(E in R.equipment, "A killdozer did not take a module it has no mount for.")

	R.equipment.Cut()
	R.equipment += killdozer
	while(R.get_remaining_equipment_slots() > 0)
		R.equipment += allocate(/obj/item/mecha_parts/mecha_equipment/generator, T)
	E.forceMove(T)
	refused_log.log = ""
	R.attackby(E, refused_log)
	TEST_ASSERT(!(E in R.equipment), "A killdozer with every mount taken still accepted a module.")
	TEST_ASSERT(findtext(refused_log.log, "has no free equipment mounts"), "The full killdozer did not say it has no free mounts, saw \"[refused_log.log]\".")

	R.equipment.Cut()
	while(R.get_remaining_equipment_slots() > 0)
		R.equipment += allocate(/obj/item/mecha_parts/mecha_equipment/generator, T)
	var/obj/item/mecha_parts/mecha_equipment/generator/G = allocate(/obj/item/mecha_parts/mecha_equipment/generator, T)
	refused_log.log = ""
	R.attackby(G, refused_log)
	TEST_ASSERT(!(G in R.equipment), "A full Ripley took another module.")
	TEST_ASSERT(findtext(refused_log.log, "has no free equipment mounts"), "The full Ripley did not say it has no free mounts, saw \"[refused_log.log]\".")

/datum/unit_test/mecha_equipment_generated_descriptions/start()
	var/turf/T = get_test_centre()
	var/list/expected = list(
		/obj/item/mecha_parts/mecha_equipment/tool/sleeper = "(Can be attached to: medical exosuits)",
		/obj/item/mecha_parts/mecha_equipment/tool/drill = "(Can be attached to: working or combat exosuits)",
		/obj/item/mecha_parts/mecha_equipment/tool/extinguisher = "(Can be attached to: firefighting or engineering exosuits)",
		/obj/item/mecha_parts/mecha_equipment/tool/ayy/abductor = "(Can be attached to: alien exosuits)",
		/obj/item/mecha_parts/mecha_equipment/tool/safety_clamp = "(Can be attached to: Ripley exosuits)",
		/obj/item/mecha_parts/mecha_equipment/weapon/honker = "(Can be attached to: H.O.N.K. exosuits)",
		/obj/item/mecha_parts/mecha_equipment/tool/red = "(Can be attached to: any exosuit)"
	)
	for(var/mtype in expected)
		var/obj/item/mecha_parts/mecha_equipment/E = allocate(mtype, T)
		TEST_ASSERT(findtext(E.desc, expected[mtype]), "[mtype] describes itself as \"[E.desc]\", expected it to say \"[expected[mtype]]\".")
	for(var/mtype in typesof(/obj/item/mecha_parts/mecha_equipment))
		if(findtext("[mtype]", "unit_test"))
			continue
		var/obj/item/mecha_parts/mecha_equipment/E = new mtype(T)
		if(QDELETED(E))
			continue
		if(length(splittext(E.desc, "Can be attached to")) != 2)
			TEST_FAIL("[mtype] says where it can be attached [length(splittext(E.desc, "Can be attached to")) - 1] times: \"[E.desc]\".")
		qdel(E)
