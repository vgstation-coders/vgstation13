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

/datum/unit_test/mecha_equipment_mount_matrix/start()
	var/turf/T = get_test_centre()
	//Which exosuits take each restricted module, with the exosuit emptied, maintenance ready and not a killdozer.
	//A row also covers the module's subtypes, and a module with no row fits every exosuit.
	var/list/table = list(
		/obj/item/mecha_parts/mecha_equipment/anticcw_armor_booster = typesof(/obj/mecha) - typesof(/obj/mecha/combat/honker) - typesof(/obj/mecha/working/clarke),
		/obj/item/mecha_parts/mecha_equipment/antiproj_armor_booster = typesof(/obj/mecha) - typesof(/obj/mecha/combat/honker) - typesof(/obj/mecha/working/clarke),
		/obj/item/mecha_parts/mecha_equipment/passive/killdozer_kit = typesof(/obj/mecha/working/ripley),
		/obj/item/mecha_parts/mecha_equipment/passive/runningboard = typesof(/obj/mecha/working),
		/obj/item/mecha_parts/mecha_equipment/tool/ayy = typesof(/obj/mecha/combat/roswell),
		/obj/item/mecha_parts/mecha_equipment/tool/cable_layer = typesof(/obj/mecha/working),
		/obj/item/mecha_parts/mecha_equipment/tool/drill = typesof(/obj/mecha/combat) + typesof(/obj/mecha/working) - typesof(/obj/mecha/working/clarke),
		/obj/item/mecha_parts/mecha_equipment/tool/extinguisher = typesof(/obj/mecha/working/clarke) + typesof(/obj/mecha/working/ripley/mk2/firefighter),
		/obj/item/mecha_parts/mecha_equipment/tool/hydraulic_clamp = typesof(/obj/mecha/working),
		/obj/item/mecha_parts/mecha_equipment/tool/jail = typesof(/obj/mecha/combat),
		/obj/item/mecha_parts/mecha_equipment/tool/ripleyupgrade = typesof(/obj/mecha/working/ripley) - typesof(/obj/mecha/working/ripley/mk2),
		/obj/item/mecha_parts/mecha_equipment/tool/safety_clamp = typesof(/obj/mecha/working/ripley),
		/obj/item/mecha_parts/mecha_equipment/tool/scythe = typesof(/obj/mecha/working) - typesof(/obj/mecha/working/clarke),
		/obj/item/mecha_parts/mecha_equipment/tool/sleeper = typesof(/obj/mecha/medical),
		/obj/item/mecha_parts/mecha_equipment/tool/switchtool = typesof(/obj/mecha/working/clarke),
		/obj/item/mecha_parts/mecha_equipment/tool/syringe_gun = typesof(/obj/mecha/medical),
		/obj/item/mecha_parts/mecha_equipment/weapon = typesof(/obj/mecha/combat),
		/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/missile_rack/banana_mortar = typesof(/obj/mecha/combat/honker),
		/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/missile_rack/creampie_mortar = typesof(/obj/mecha/combat/honker),
		/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/missile_rack/flashbang/inflatable = typesof(/obj/mecha/working/clarke),
		/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/missile_rack/flashbang/metalfoam = typesof(/obj/mecha/working/clarke),
		/obj/item/mecha_parts/mecha_equipment/weapon/ballistic/missile_rack/mousetrap_mortar = typesof(/obj/mecha/combat/honker),
		/obj/item/mecha_parts/mecha_equipment/weapon/honker = typesof(/obj/mecha/combat/honker)
	)
	//Equipment that allows only one per exosuit refuses everywhere once a copy is fitted.
	var/list/one_per = list(
		/obj/item/mecha_parts/mecha_equipment/anticcw_armor_booster,
		/obj/item/mecha_parts/mecha_equipment/antiproj_armor_booster,
		/obj/item/mecha_parts/mecha_equipment/jetpack,
		/obj/item/mecha_parts/mecha_equipment/tesla_energy_relay,
		/obj/item/mecha_parts/mecha_equipment/tool/ayy/prober
	)
	var/list/modules = list()
	var/list/spares = list()
	var/list/rows = list()
	for(var/mtype in typesof(/obj/item/mecha_parts/mecha_equipment))
		if(findtext("[mtype]", "unit_test"))
			continue
		var/obj/item/mecha_parts/mecha_equipment/E = new mtype(T)
		if(QDELETED(E)) //Random weapons replace themselves with a real one.
			continue
		modules[mtype] = E
		spares[mtype] = allocate(mtype, T)
		for(var/row in table)
			if(ispath(mtype, row) && (!rows[mtype] || ispath(row, rows[mtype])))
				rows[mtype] = row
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
			var/fits = (!rows[mtype] || (ctype in table[rows[mtype]])) ? TRUE : FALSE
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
	unit_test_mecha_refusal(U, R, "securing bolts must be undone")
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
