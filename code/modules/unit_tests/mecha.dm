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

// Enough fresh generators to hit both critfail() branches (the 10% qdel one included).
#define MECHA_CRITFAIL_TRIALS 30

/datum/unit_test/mecha_generator_critfail_deactivates/start()
	var/turf/T = locate(100, 100, 1)
	for(var/i in 1 to MECHA_CRITFAIL_TRIALS)
		var/obj/mecha/working/ripley/M = new(T)
		var/obj/item/mecha_parts/mecha_equipment/generator/G = new(M)
		G.fuel.amount = G.max_fuel / G.fuel.perunit
		G.alt_action()
		if(!G.active)
			fail("The generator did not switch on before the critfail tick.")
		var/datum/global_iterator/mecha_generator/iterator = G.pr_mech_generator
		iterator.process(G) //reliability is above 100, so this tick always takes the critfail path
		if(G.active)
			fail("The generator still reported active after critfailing, so the cockpit would keep offering Deactivate.")
		if(iterator.active())
			fail("The generator's iterator kept running after critfailing.")
		qdel(M)

/datum/unit_test/mecha_wormhole_lifetime_includes_cooldown/start()
	var/turf/T = locate(100, 100, 1)
	var/obj/mecha/working/ripley/M = new(T)
	var/obj/item/mecha_parts/mecha_equipment/wormhole_generator/W = new(M)
	for(var/i in 1 to MECHA_CRITFAIL_TRIALS)
		var/lifetime = W.get_wormhole_lifetime()
		if(lifetime < W.equip_cooldown + WORMHOLE_LIFETIME_MIN || lifetime > W.equip_cooldown + WORMHOLE_LIFETIME_MAX)
			fail("A wormhole lifetime of [lifetime] is outside the equip cooldown plus the base lifetime range.")
	qdel(M)

/datum/unit_test/mecha_syringe_analysis_is_paced/start()
	var/turf/T = locate(100, 100, 1)
	var/obj/mecha/medical/odysseus/M = new(T)
	var/obj/item/mecha_parts/mecha_equipment/tool/syringe_gun/S = new(M)
	var/reagent_id = "mecha_test_reagent"
	//Let the spawned call run up to its first sleep; a paced analysis has not learned the reagent by then.
	spawn(0)
		S.add_known_reagent(reagent_id, reagent_id)
	sleep(0)
	if(reagent_id in S.known_reagents)
		fail("The syringe gun learned a reagent instantly instead of waiting out its equip cooldown.")
	if(S.is_ready())
		fail("The syringe gun reported ready while it was still analysing a reagent.")
	qdel(M)

/datum/unit_test/mecha_collector_starts_inactive/start()
	var/obj/item/mecha_parts/mecha_equipment/tool/collector/C = new(locate(100, 100, 1))
	if(C.active)
		fail("The radiation collector module started with its switch on.")
	qdel(C)
