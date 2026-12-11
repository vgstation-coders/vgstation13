/datum/unit_test/mecha_generator_button/start()
	var/turf/T = locate(100, 100, 1)
	var/obj/mecha/working/ripley/M = new(T)
	var/obj/item/mecha_parts/mecha_equipment/generator/G = new(M)

	if(M.selected != G)
		fail("The generator did not become selected when attached.")
	M.selected = null

	G.activate()
	if(M.selected != G)
		fail("Pressing the generator's action button did not select it.")
	if(G.active)
		fail("Pressing the generator's action button toggled it on immediately instead of selecting it.")

	G.alt_action()
	if(!G.active)
		fail("Pressing the selected generator's action button did not turn it on.")
	G.alt_action()
	if(G.active)
		fail("Pressing the selected generator's action button again did not turn it off.")

	qdel(M)

/datum/unit_test/mecha_equipment_cooldown/start()
	var/turf/T = locate(100, 100, 1)
	var/obj/mecha/working/ripley/M = new(T)
	var/obj/item/mecha_parts/mecha_equipment/generator/A = new(M)
	var/obj/item/mecha_parts/mecha_equipment/generator/B = new(M)

	A.start_cooldown()
	if(A.is_ready())
		fail("An equipment module reported ready immediately after starting its cooldown.")
	if(B.is_ready())
		fail("A second module of the same type bypassed the chassis cooldown.")
	if(M.get_equipment_cooldown(A.type) <= 0)
		fail("The chassis did not record a cooldown for the equipment type.")

	qdel(M)

/datum/unit_test/mecha_generator_critfail_deactivates/start()
	var/turf/T = locate(100, 100, 1)
	var/obj/mecha/working/ripley/M = new(T)
	var/obj/item/mecha_parts/mecha_equipment/generator/G = new(M)
	G.fuel.amount = G.max_fuel / G.fuel.perunit
	G.alt_action()
	if(!G.active)
		fail("The generator did not switch on before the critfail.")
	var/datum/global_iterator/mecha_generator/iterator = G.pr_mech_generator
	//Force the critfail shutdown rather than relying on the reliability roll.
	iterator.critfail_shutdown(G)
	if(G.active)
		fail("The generator still reported active after critfailing, so the cockpit would keep offering Deactivate.")
	if(iterator.active())
		fail("The generator's iterator kept running after critfailing.")
	qdel(M)

/datum/unit_test/mecha_wormhole_lifetime_includes_cooldown/start()
	var/turf/T = locate(100, 100, 1)
	var/obj/mecha/working/ripley/M = new(T)
	var/obj/item/mecha_parts/mecha_equipment/wormhole_generator/W = new(M)
	for(var/i in 1 to MECHA_RANDOM_TEST_SAMPLES)
		var/lifetime = W.get_wormhole_lifetime()
		if(lifetime < W.equip_cooldown + WORMHOLE_LIFETIME_MIN || lifetime > W.equip_cooldown + WORMHOLE_LIFETIME_MAX)
			fail("A wormhole lifetime of [lifetime] is outside the equip cooldown plus the base lifetime range.")
	qdel(M)

/datum/unit_test/mecha_syringe_analysis_is_paced/start()
	var/turf/T = locate(100, 100, 1)
	var/obj/mecha/medical/odysseus/M = new(T)
	var/obj/item/mecha_parts/mecha_equipment/tool/syringe_gun/S = new(M)
	var/obj/item/weapon/reagent_containers/glass/beaker/B = new(T)
	B.reagents.add_reagent(BICARIDINE, 1)
	B.reagents.add_reagent(KELOTANE, 1)
	B.reagents.add_reagent(TRAMADOL, 1)
	var/list/order = list()
	for(var/datum/reagent/R in B.reagents.reagent_list)
		order += R.id
	if(!S.analyze_reagents(B))
		fail("The syringe gun did not start analysing the beaker.")
	for(var/id in order)
		if(id in S.known_reagents)
			fail("The syringe gun learned [id] before its analysis cooldown elapsed.")
	if(S.is_ready())
		fail("The syringe gun reported ready before the first analysis cooldown elapsed.")
	//Drive the chain by hand: one reagent learned per equip cooldown, and the gun
	//stays busy for the whole chain (three cooldowns here).
	for(var/i in 1 to length(order))
		if(M.get_equipment_cooldown(S.type) < S.equip_cooldown)
			fail("The analysis did not hold the gun for its full equip cooldown before reagent [i].")
		S.analyze_reagent_step()
		for(var/j in 1 to length(order))
			var/should_know = j <= i
			if(should_know != (order[j] in S.known_reagents))
				fail("After [i] analysis steps, [order[j]] was [order[j] in S.known_reagents ? "already learned" : "still unknown"].")
		if(S.is_ready())
			fail("The syringe gun reported ready during analysis step [i].")
	if(S.analysis_pending)
		fail("The analysis chain did not finish after [length(order)] steps.")
	//Simulate the last equip cooldown elapsing.
	M.equipment_cooldowns["[S.type]"] = world.time - 1
	if(!S.is_ready())
		fail("The syringe gun stayed busy after the analysis chain finished.")
	qdel(B)
	qdel(M)

/datum/unit_test/mecha_collector_starts_inactive/start()
	var/obj/item/mecha_parts/mecha_equipment/tool/collector/C = new(locate(100, 100, 1))
	if(C.active)
		fail("The radiation collector module started with its switch on.")
	qdel(C)

/datum/unit_test/mecha_chassis_abilities_cast/start()
	var/turf/T = locate(100, 100, 1)
	var/mob/living/carbon/human/H = new(T)
	for(var/mech_type in list(
		/obj/mecha/combat/gygax,
		/obj/mecha/combat/durand,
		/obj/mecha/combat/phazon,
		/obj/mecha/combat/marauder,
	))
		var/obj/mecha/M = new mech_type(T)
		M.occupant = H
		if(!M.intrinsic_spells || !M.intrinsic_spells.len)
			fail("[M.type] has no chassis abilities to check.")
		for(var/spell/mech/S in M.intrinsic_spells)
			if(!S.cast_check(0, H))
				fail("[S.type] on [M.type] refused to cast for its pilot.")

		if(istype(M, /obj/mecha/combat/gygax))
			var/obj/mecha/combat/gygax/G = M
			var/spell/mech/gygax/overload/O = locate(/spell/mech/gygax/overload) in M.intrinsic_spells
			var/initial_step = G.step_in
			O.cast(list(H), H)
			if(!G.overload || G.step_in >= initial_step)
				fail("Gygax overload did not turn on and shorten the step time.")
			O.cast(list(H), H)
			if(G.overload || G.step_in != initial_step)
				fail("Gygax overload did not turn back off and restore the step time.")

		M.occupant = null
		qdel(M)

	//An ability that does belong to a module must still require that module to be fitted.
	var/obj/mecha/working/ripley/M = new(T)
	var/obj/item/mecha_parts/mecha_equipment/generator/G = new(M)
	M.occupant = H
	if(!G.linked_spell.cast_check(0, H))
		fail("A fitted module's ability stopped casting for its pilot.")
	G.detach(T)
	M.occupant = null
	qdel(G)
	qdel(M)
	qdel(H)

/datum/unit_test/mecha_detached_jetpack_switches_off/start()
	var/turf/T = locate(100, 100, 1)
	var/obj/mecha/working/ripley/M = new(T)
	var/obj/item/mecha_parts/mecha_equipment/jetpack/J = new(M)
	J.turn_on()
	if(!J.active)
		fail("The jetpack did not switch on before it was detached.")
	J.detach(T)
	if(J.active)
		fail("A detached jetpack stayed switched on.")
	qdel(J)
	qdel(M)

/datum/unit_test/mecha_detached_cable_layer_switches_off/start()
	var/turf/T = locate(100, 100, 1)
	var/obj/mecha/working/ripley/M = new(T)
	var/obj/mecha/working/ripley/M2 = new(T)
	var/obj/item/mecha_parts/mecha_equipment/tool/cable_layer/C = new(M)
	C.cable.amount = 5
	C.set_active(TRUE)
	C.detach()
	if(C.active)
		fail("A detached cable layer stayed switched on.")
	C.attach(M2)
	if(C.active)
		fail("A reattached cable layer came back switched on.")
	C.alt_action()
	if(!C.active)
		fail("A reattached cable layer could no longer be switched on.")
	qdel(C)
	qdel(M)
	qdel(M2)

/datum/unit_test/mecha_salvaged_relay_switches_off/start()
	var/turf/T = locate(100, 100, 1)
	var/obj/mecha/working/ripley/M = new(T)
	var/obj/item/mecha_parts/mecha_equipment/tesla_energy_relay/R = new(M)
	R.set_active(TRUE)
	var/obj/effect/decal/mecha_wreckage/WR = new /obj/effect/decal/mecha_wreckage(T)
	WR.add_salvagable_equipment(R, 100)
	if(R.active)
		fail("A relay salvaged from a wreck stayed switched on.")
	//A relay that is off must not hand out its free charge to a mech with an empty cell.
	var/area/A = get_area(M)
	var/power_equip = A.power_equip
	A.power_equip = 1
	M.cell.charge = 0
	if(M.get_charge())
		fail("A mech with an empty cell and an off relay reported [M.get_charge()] charge.")
	A.power_equip = power_equip
	R.detach()
	qdel(R)
	qdel(WR)
	qdel(M)

/datum/unit_test/mecha_relay_without_cell/start()
	var/turf/T = locate(100, 100, 1)
	var/obj/mecha/working/ripley/M = new(T)
	var/obj/item/mecha_parts/mecha_equipment/tesla_energy_relay/R = new(M)
	var/area/A = get_area(M)
	var/power_equip = A.power_equip
	A.power_equip = 1
	R.set_active(TRUE)
	QDEL_NULL(M.cell)
	if(!isnull(M.get_charge()))
		fail("A mech with an active relay and no cell reported [M.get_charge()] charge instead of none.")
	if(M.use_power(1))
		fail("A mech with no cell reported using power.")
	if(M.give_power(1))
		fail("A mech with no cell reported gaining power.")
	A.power_equip = power_equip
	qdel(M)

/datum/unit_test/mecha_relay_with_cell_overrides_charge/start()
	var/turf/T = locate(100, 100, 1)
	var/obj/mecha/working/ripley/M = new(T)
	var/obj/item/mecha_parts/mecha_equipment/tesla_energy_relay/R = new(M)
	var/area/A = get_area(M)
	var/power_equip = A.power_equip
	A.power_equip = 1
	R.set_active(TRUE)
	M.cell.charge = 0
	var/relay_charge = R.get_mecha_charge()
	if(isnull(relay_charge))
		fail("An active relay in a powered area reported no charge.")
	if(M.get_charge() != relay_charge)
		fail("A mech with an active relay used the cell's [M.cell.charge] instead of the relay's [relay_charge].")
	A.power_equip = power_equip
	qdel(M)
