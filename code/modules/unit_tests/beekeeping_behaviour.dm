/turf/simulated/wall/behaviour_test
	var/ex_act_calls = 0

/turf/simulated/wall/behaviour_test/ex_act(var/severity)
	ex_act_calls++

/datum/unit_test/proc/behaviour_neutral_seed(var/datum/seed/seed, var/turf/T)
	seed.ideal_heat = T.return_air().temperature
	seed.heat_tolerance = 1000
	seed.lowkpa_tolerance = 0
	seed.highkpa_tolerance = 1000
	seed.ideal_light = 5
	seed.light_tolerance = 100
	seed.nutrient_consumption = 0
	seed.fluid_consumption = 0
	seed.lifespan = 1000
	seed.production = 1000
	seed.mutants = null
	seed.spread = 0
	seed.consume_gasses = list()
	seed.exude_gasses = list()
	seed.biolum = FALSE
	return seed

/datum/unit_test/proc/behaviour_run_tray_cycles(var/obj/machinery/portable_atmospherics/hydroponics/tray, var/cycles)
	for(var/i = 1 to cycles)
		tray.lastcycle = world.time - tray.cycledelay - 1
		tray.process()

/datum/unit_test/proc/behaviour_grown(var/datum/seed/seed, var/turf/T)
	var/obj/item/weapon/reagent_containers/food/snacks/grown/tomato/product = allocate(/obj/item/weapon/reagent_containers/food/snacks/grown/tomato, T)
	product.seed = seed
	product.potency = round(seed.potency)
	product.force = (seed.thorny && !seed.tranquil) ? 5+seed.voracious*3 : 0
	product.throwforce = product.force
	if(seed.chems && seed.chems.len)
		product.reagents.clear_reagents()
		var/list/amounts = seed.get_grown_chem_amounts(product.potency, product.reagents.maximum_volume)
		for(var/rid in amounts)
			product.reagents.add_reagent(rid, amounts[rid])
	return product

/datum/unit_test/proc/behaviour_tranquil_seed()
	var/datum/seed/seed = SSplant.seeds["tomato"].diverge(1)
	seed.tranquil = TRUE
	seed.potency = 100
	seed.yield = 1
	seed.products = list(/obj/item/weapon/reagent_containers/food/snacks/grown/tomato)
	seed.chems = list(TOMATOJUICE = list(1, 100))
	seed.juicy = PLANT_JUICY_NONE
	return seed

/datum/unit_test/proc/behaviour_hyper_seed()
	var/datum/seed/seed = SSplant.seeds["tomato"].diverge(1)
	seed.hyperaggressive = TRUE
	seed.potency = 100
	seed.chems = list(TOMATOJUICE = list(1, 100))
	seed.juicy = PLANT_JUICY_NONE
	return seed

/datum/unit_test/beekeeping_eusocial_spread_cadence/start()
	var/turf/source_turf = get_test_turf(0, 0)
	var/datum/seed/seed = SSplant.seeds["tomato"].diverge(1)
	seed.eusocial = TRUE
	seed.maturation = 3
	seed.potency = 200
	behaviour_neutral_seed(seed, source_turf)
	var/obj/machinery/portable_atmospherics/hydroponics/queen = allocate(/obj/machinery/portable_atmospherics/hydroponics, source_turf)
	queen.plant_seed(seed)
	TEST_ASSERT_EQUAL(queen.eusocial_queen, queen, "The first planted eusocial tray was not the queen.")
	var/obj/machinery/portable_atmospherics/hydroponics/target = allocate(/obj/machinery/portable_atmospherics/hydroponics, get_test_turf(1, 0))
	behaviour_run_tray_cycles(queen, 2)
	TEST_ASSERT_NULL(target.seed, "An eusocial plant spread before its maturation interval elapsed.")
	behaviour_run_tray_cycles(queen, 1)
	TEST_ASSERT_EQUAL(target.seed, seed, "An eusocial plant did not spread after its maturation interval.")
	TEST_ASSERT_EQUAL(target.age, 1, "The spread eusocial plant did not start at age 1.")
	TEST_ASSERT_EQUAL(target.eusocial_queen, queen, "The worker tray did not record the queen tray.")
	TEST_ASSERT_NOTEQUAL(target.eusocial_queen, target, "The spread worker tray became its own queen.")

/datum/unit_test/beekeeping_eusocial_spread_range/start()
	var/turf/source_turf = get_test_turf(0, 0)
	var/datum/seed/low_seed = SSplant.seeds["tomato"].diverge(1)
	low_seed.eusocial = TRUE
	low_seed.maturation = 1
	low_seed.potency = EUSOCIAL_POTENCY_MIN - 1
	behaviour_neutral_seed(low_seed, source_turf)
	var/obj/machinery/portable_atmospherics/hydroponics/low_source = allocate(/obj/machinery/portable_atmospherics/hydroponics, source_turf)
	low_source.plant_seed(low_seed)
	var/obj/machinery/portable_atmospherics/hydroponics/low_target = allocate(/obj/machinery/portable_atmospherics/hydroponics, get_test_turf(1, 0))
	TEST_ASSERT_EQUAL(low_source.get_eusocial_range(), 0, "Eusocial range was not 0 below potency 30.")
	behaviour_run_tray_cycles(low_source, 5)
	TEST_ASSERT_NULL(low_target.seed, "A eusocial plant below potency 30 spread.")
	qdel(low_source)
	qdel(low_target)

	var/turf/mid_turf = get_test_turf(0, 2)
	var/datum/seed/mid_seed = SSplant.seeds["tomato"].diverge(1)
	mid_seed.eusocial = TRUE
	mid_seed.maturation = 1
	mid_seed.potency = EUSOCIAL_POTENCY_MIN
	behaviour_neutral_seed(mid_seed, mid_turf)
	var/obj/machinery/portable_atmospherics/hydroponics/mid_source = allocate(/obj/machinery/portable_atmospherics/hydroponics, mid_turf)
	mid_source.plant_seed(mid_seed)
	TEST_ASSERT_EQUAL(mid_source.get_eusocial_range(), EUSOCIAL_RANGE_MIN, "Eusocial range was not minimum at potency 30.")
	var/obj/machinery/portable_atmospherics/hydroponics/mid_target = allocate(/obj/machinery/portable_atmospherics/hydroponics, get_test_turf(1, 2))
	behaviour_run_tray_cycles(mid_source, 1)
	TEST_ASSERT_EQUAL(mid_target.seed, mid_seed, "A potency 30 eusocial plant did not claim an adjacent tray.")
	qdel(mid_source)
	qdel(mid_target)

	var/turf/high_turf = get_test_turf(0, 4)
	var/datum/seed/high_seed = SSplant.seeds["tomato"].diverge(1)
	high_seed.eusocial = TRUE
	high_seed.maturation = 1
	high_seed.potency = EUSOCIAL_POTENCY_MAX
	behaviour_neutral_seed(high_seed, high_turf)
	var/obj/machinery/portable_atmospherics/hydroponics/high_source = allocate(/obj/machinery/portable_atmospherics/hydroponics, high_turf)
	high_source.plant_seed(high_seed)
	TEST_ASSERT_EQUAL(high_source.get_eusocial_range(), EUSOCIAL_RANGE_MAX, "Eusocial range was not maximum at potency 200.")
	var/obj/machinery/portable_atmospherics/hydroponics/high_target = allocate(/obj/machinery/portable_atmospherics/hydroponics, get_test_turf(5, 4))
	behaviour_run_tray_cycles(high_source, 1)
	TEST_ASSERT_EQUAL(high_target.seed, high_seed, "A potency 200 eusocial plant did not claim a tray 5 tiles away.")
	qdel(high_source)
	qdel(high_target)

	var/turf/far_turf = get_test_turf(0, 6)
	var/datum/seed/far_seed = SSplant.seeds["tomato"].diverge(1)
	far_seed.eusocial = TRUE
	far_seed.maturation = 1
	far_seed.potency = EUSOCIAL_POTENCY_MAX
	behaviour_neutral_seed(far_seed, far_turf)
	var/obj/machinery/portable_atmospherics/hydroponics/far_source = allocate(/obj/machinery/portable_atmospherics/hydroponics, far_turf)
	far_source.plant_seed(far_seed)
	var/obj/machinery/portable_atmospherics/hydroponics/far_target = allocate(/obj/machinery/portable_atmospherics/hydroponics, get_test_turf(7, 6))
	behaviour_run_tray_cycles(far_source, 1)
	TEST_ASSERT_NULL(far_target.seed, "A potency 200 eusocial plant spread beyond its maximum range.")

/datum/unit_test/beekeeping_eusocial_weed_claim/start()
	var/turf/source_turf = get_test_turf(0, 0)
	var/datum/seed/seed = SSplant.seeds["tomato"].diverge(1)
	seed.eusocial = TRUE
	seed.maturation = 1
	seed.potency = EUSOCIAL_POTENCY_MAX
	behaviour_neutral_seed(seed, source_turf)
	var/obj/machinery/portable_atmospherics/hydroponics/queen = allocate(/obj/machinery/portable_atmospherics/hydroponics, source_turf)
	queen.plant_seed(seed)
	var/obj/machinery/portable_atmospherics/hydroponics/weed_tray = allocate(/obj/machinery/portable_atmospherics/hydroponics, get_test_turf(1, 0))
	weed_tray.seed = SSplant.seeds["grass"]
	weed_tray.weedlevel = 0
	weed_tray.pestlevel = 0
	behaviour_run_tray_cycles(queen, 1)
	TEST_ASSERT_EQUAL(weed_tray.seed, seed, "An eusocial plant did not claim a baseline weed tray.")
	TEST_ASSERT_EQUAL(weed_tray.age, 1, "The claimed weed tray did not reset to age 1.")
	TEST_ASSERT_EQUAL(weed_tray.weedlevel, WEEDLEVEL_MAX, "The claimed weed tray did not fill with weeds.")
	TEST_ASSERT_EQUAL(weed_tray.pestlevel, PESTLEVEL_MAX, "The claimed weed tray did not fill with pests.")

/datum/unit_test/beekeeping_eusocial_diverged_weed/start()
	var/turf/source_turf = get_test_turf(0, 0)
	var/datum/seed/seed = SSplant.seeds["tomato"].diverge(1)
	seed.eusocial = TRUE
	seed.maturation = 1
	seed.potency = EUSOCIAL_POTENCY_MAX
	behaviour_neutral_seed(seed, source_turf)
	var/obj/machinery/portable_atmospherics/hydroponics/queen = allocate(/obj/machinery/portable_atmospherics/hydroponics, source_turf)
	queen.plant_seed(seed)
	var/obj/machinery/portable_atmospherics/hydroponics/weed_tray = allocate(/obj/machinery/portable_atmospherics/hydroponics, get_test_turf(1, 0))
	var/datum/seed/diverged_weed = SSplant.seeds["grass"].diverge(1)
	weed_tray.seed = diverged_weed
	behaviour_run_tray_cycles(queen, 1)
	TEST_ASSERT_EQUAL(weed_tray.seed, diverged_weed, "An eusocial plant claimed a diverged weed line.")

/datum/unit_test/beekeeping_eusocial_orphan_damage/start()
	var/turf/source_turf = get_test_turf(0, 0)
	var/datum/seed/seed = SSplant.seeds["tomato"].diverge(1)
	seed.eusocial = TRUE
	seed.maturation = 1
	seed.potency = EUSOCIAL_POTENCY_MAX
	behaviour_neutral_seed(seed, source_turf)
	var/obj/machinery/portable_atmospherics/hydroponics/queen = allocate(/obj/machinery/portable_atmospherics/hydroponics, source_turf)
	queen.plant_seed(seed)
	var/obj/machinery/portable_atmospherics/hydroponics/worker = allocate(/obj/machinery/portable_atmospherics/hydroponics, get_test_turf(1, 0))
	worker.plant_seed(seed, queen)
	queen.die()
	worker.plant_health = 50
	worker.nutrientlevel = 0
	worker.waterlevel = 0
	worker.toxinlevel = 0
	worker.pestlevel = 0
	worker.weedlevel = 0
	behaviour_run_tray_cycles(worker, 1)
	TEST_ASSERT_EQUAL(worker.get_planthealth(), 50 - EUSOCIAL_ORPHAN_DAMAGE, "An orphaned worker did not lose EUSOCIAL_ORPHAN_DAMAGE.")

/datum/unit_test/beekeeping_eusocial_requeen/start()
	var/turf/source_turf = get_test_turf(0, 0)
	var/datum/seed/seed = SSplant.seeds["tomato"].diverge(1)
	seed.eusocial = TRUE
	seed.maturation = 1
	seed.potency = EUSOCIAL_POTENCY_MAX
	behaviour_neutral_seed(seed, source_turf)
	var/obj/machinery/portable_atmospherics/hydroponics/queen = allocate(/obj/machinery/portable_atmospherics/hydroponics, source_turf)
	queen.plant_seed(seed)
	var/obj/machinery/portable_atmospherics/hydroponics/worker = allocate(/obj/machinery/portable_atmospherics/hydroponics, get_test_turf(1, 0))
	worker.plant_seed(seed, queen)
	queen.die()
	for(var/i = 1 to 1000)
		worker.plant_health = seed.endurance
		behaviour_run_tray_cycles(worker, 1)
		if(worker.eusocial_queen == worker)
			break
	TEST_ASSERT_EQUAL(worker.eusocial_queen, worker, "An orphaned eusocial worker never became a queen.")

/datum/unit_test/beekeeping_eusocial_packet_queen/start()
	var/turf/source_turf = get_test_turf(0, 0)
	var/datum/seed/seed = SSplant.seeds["tomato"].diverge(1)
	seed.eusocial = TRUE
	seed.maturation = 1
	seed.potency = EUSOCIAL_POTENCY_MAX
	behaviour_neutral_seed(seed, source_turf)
	var/obj/machinery/portable_atmospherics/hydroponics/queen = allocate(/obj/machinery/portable_atmospherics/hydroponics, source_turf)
	queen.plant_seed(seed)
	var/obj/machinery/portable_atmospherics/hydroponics/worker = allocate(/obj/machinery/portable_atmospherics/hydroponics, get_test_turf(1, 0))
	worker.plant_seed(seed, queen)
	queen.die()
	var/mob/living/carbon/human/grower = allocate(/mob/living/carbon/human, get_test_turf(2, 1))
	var/obj/machinery/portable_atmospherics/hydroponics/packet_tray = allocate(/obj/machinery/portable_atmospherics/hydroponics, get_test_turf(2, 0))
	var/obj/item/seeds/packet = allocate(/obj/item/seeds, get_test_turf(2, 1))
	packet.seed = seed
	packet.seed_type = seed.name
	packet_tray.attackby(packet, grower)
	TEST_ASSERT_EQUAL(packet_tray.seed, seed, "The eusocial packet was not planted.")
	TEST_ASSERT_EQUAL(packet_tray.eusocial_queen, packet_tray, "A packet-planted eusocial tray did not become a queen.")
	worker.plant_health = 50
	worker.nutrientlevel = 0
	worker.waterlevel = 0
	worker.toxinlevel = 0
	worker.pestlevel = 0
	worker.weedlevel = 0
	behaviour_run_tray_cycles(worker, 1)
	TEST_ASSERT_EQUAL(worker.eusocial_queen, packet_tray, "An orphaned worker did not adopt a packet-planted queen of the same line.")
	TEST_ASSERT_EQUAL(worker.get_planthealth(), 50, "An orphaned worker took damage while a packet-planted queen was in range.")

/datum/unit_test/beekeeping_eusocial_closed_lid/start()
	var/turf/source_turf = get_test_turf(0, 0)
	var/datum/seed/seed = SSplant.seeds["tomato"].diverge(1)
	seed.eusocial = TRUE
	seed.maturation = 1
	seed.potency = EUSOCIAL_POTENCY_MAX
	behaviour_neutral_seed(seed, source_turf)
	var/obj/machinery/portable_atmospherics/hydroponics/queen = allocate(/obj/machinery/portable_atmospherics/hydroponics, source_turf)
	queen.plant_seed(seed)
	var/obj/machinery/portable_atmospherics/hydroponics/closed_target = allocate(/obj/machinery/portable_atmospherics/hydroponics, get_test_turf(1, 0))
	closed_target.closed_system = TRUE
	behaviour_run_tray_cycles(queen, 1)
	TEST_ASSERT_NULL(closed_target.seed, "An eusocial plant spread into a tray with a closed lid.")

/datum/unit_test/beekeeping_tranquil_tray_inert/start()
	var/turf/T = get_test_turf(0, 0)
	var/datum/seed/seed = behaviour_tranquil_seed()
	seed.voracious = VORACIOUS_CARNIVOROUS
	behaviour_neutral_seed(seed, T)
	var/obj/machinery/portable_atmospherics/hydroponics/tray = allocate(/obj/machinery/portable_atmospherics/hydroponics, T)
	tray.seed = seed
	tray.plant_health = 50
	tray.nutrientlevel = 0
	tray.waterlevel = 0
	tray.pestlevel = 90
	tray.weedlevel = 90
	tray.process_health()
	TEST_ASSERT_EQUAL(tray.get_planthealth(), 50, "A tranquil plant took pest or weed damage.")
	TEST_ASSERT_EQUAL(tray.get_pestlevel(), 90, "A tranquil plant ate pests.")
	TEST_ASSERT_EQUAL(tray.get_weedlevel(), 90, "A tranquil plant ate weeds.")

	tray.pestlevel = PESTLEVEL_MAX
	tray.weedlevel = WEEDLEVEL_MAX
	tray.stat = 0
	tray.update_icon(TRUE)
	var/tranquil_alert = FALSE
	for(var/thing in tray.overlays)
		if(thing:icon_state == "over_alert3")
			tranquil_alert = TRUE
	TEST_ASSERT(!tranquil_alert, "A tranquil plant showed the pest or weed warning overlay.")

	var/datum/seed/control_seed = SSplant.seeds["tomato"].diverge(1)
	behaviour_neutral_seed(control_seed, T)
	var/obj/machinery/portable_atmospherics/hydroponics/control = allocate(/obj/machinery/portable_atmospherics/hydroponics, get_test_turf(2, 0))
	control.seed = control_seed
	control.weedlevel = WEEDLEVEL_MAX
	control.stat = 0
	control.update_icon(TRUE)
	var/control_alert = FALSE
	for(var/thing in control.overlays)
		if(thing:icon_state == "over_alert3")
			control_alert = TRUE
	TEST_ASSERT(control_alert, "A non-tranquil plant with weeds did not show the warning overlay.")

	var/datum/seed/hematophage_seed = SSplant.seeds["tomato"].diverge(1)
	hematophage_seed.tranquil = TRUE
	hematophage_seed.hematophage = TRUE
	behaviour_neutral_seed(hematophage_seed, T)
	var/obj/machinery/portable_atmospherics/hydroponics/hemo_tray = allocate(/obj/machinery/portable_atmospherics/hydroponics, get_test_turf(4, 0))
	hemo_tray.seed = hematophage_seed
	hemo_tray.nutrientlevel = 0
	hemo_tray.add_nutrientlevel(10)
	TEST_ASSERT_EQUAL(hemo_tray.get_nutrientlevel(), 10, "A tranquil hematophage did not accept normal nutrients.")
	hemo_tray.add_nutrientlevel(10, TRUE)
	TEST_ASSERT_EQUAL(hemo_tray.get_nutrientlevel(), 10, "A tranquil hematophage accepted blood.")

/datum/unit_test/beekeeping_tranquil_grown_inert/start()
	var/datum/seed/seed = behaviour_tranquil_seed()
	seed.thorny = TRUE
	seed.stinging = TRUE
	var/turf/T = get_test_turf(0, 0)
	var/mob/living/carbon/human/victim = allocate(/mob/living/carbon/human, T)
	var/obj/item/weapon/reagent_containers/food/snacks/grown/tomato/product = behaviour_grown(seed, T)
	product.reagents.add_reagent(TOMATOJUICE, 5)
	product.pickup(victim)
	TEST_ASSERT_EQUAL(victim.getBruteLoss(), 0, "A tranquil thorny fruit hurt on pickup.")
	TEST_ASSERT_EQUAL(victim.reagents.get_reagent_amount(TOMATOJUICE), 0, "A tranquil stinging fruit injected reagents on pickup.")
	TEST_ASSERT_NULL(victim.get_component(/datum/component/hyper_thorns), "A tranquil fruit left thorns in the hand.")
	product.Crossed(victim)
	TEST_ASSERT_EQUAL(victim.getBruteLoss(), 0, "A tranquil thorny fruit hurt on crossing.")
	TEST_ASSERT_EQUAL(victim.reagents.get_reagent_amount(TOMATOJUICE), 0, "A tranquil stinging fruit injected reagents on crossing.")

	var/mob/living/carbon/human/attacker = allocate(/mob/living/carbon/human, get_test_turf(1, 0))
	var/mob/living/carbon/human/target = allocate(/mob/living/carbon/human, get_test_turf(2, 0))
	attacker.a_intent = I_HURT
	product.attack(target, attacker, LIMB_LEFT_ARM)
	TEST_ASSERT_EQUAL(target.getBruteLoss(), 0, "A tranquil thorny fruit hurt a melee target.")
	TEST_ASSERT_EQUAL(target.reagents.get_reagent_amount(TOMATOJUICE), 0, "A tranquil stinging fruit injected reagents into a melee target.")

	var/datum/seed/harvest_seed = behaviour_tranquil_seed()
	harvest_seed.thorny = TRUE
	harvest_seed.stinging = TRUE
	harvest_seed.hematophage = TRUE
	TEST_ASSERT(harvest_seed.check_harvest(victim), "A tranquil plant blocked harvesting.")
	TEST_ASSERT_EQUAL(victim.getBruteLoss(), 0, "Harvesting a tranquil thorny plant hurt.")
	TEST_ASSERT_EQUAL(victim.reagents.get_reagent_amount(TOMATOJUICE), 0, "Harvesting a tranquil stinging plant injected reagents.")

/datum/unit_test/beekeeping_tranquil_harvest_extra
	var/datum/seed/registered_seed

/datum/unit_test/beekeeping_tranquil_harvest_extra/start()
	var/turf/T = get_test_turf(0, 0)
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human, T)
	var/datum/seed/seed = behaviour_tranquil_seed()
	registered_seed = seed
	seed.yield = 1
	seed.products = list(/obj/item/weapon/reagent_containers/food/snacks/grown/tomato)
	seed.potency = 173
	var/saw_weed = FALSE
	var/saw_bee = FALSE
	var/saw_cockroach = FALSE
	var/saw_cricket = FALSE
	var/saw_reagent_product = FALSE
	for(var/i = 1 to 600)
		seed.harvest(user)
		for(var/obj/item/weapon/reagent_containers/food/snacks/grown/G in T)
			if(istype(G, /obj/item/weapon/reagent_containers/food/snacks/grown/tomato))
				qdel(G)
				continue
			saw_weed = TRUE
			TEST_ASSERT(G.seed && (G.seed.name in weed_invasion_seeds), "A tranquil harvest extra was not a baseline weed product.")
			TEST_ASSERT_EQUAL(G.potency, round(seed.potency), "A tranquil harvest weed product did not use the plant's potency.")
			if(G.seed.chems && G.seed.chems.len)
				var/list/expected = G.seed.get_grown_chem_amounts(round(seed.potency), G.reagents.maximum_volume)
				for(var/rid in expected)
					TEST_ASSERT_EQUAL(round(G.reagents.get_reagent_amount(rid), 0.1), round(expected[rid], 0.1), "A tranquil harvest weed product's [rid] did not reflect the plant's potency.")
				if(expected.len)
					saw_reagent_product = TRUE
			qdel(G)
		for(var/obj/item/weapon/grown/W in T)
			saw_weed = TRUE
			TEST_ASSERT_EQUAL(W.potency, round(seed.potency), "A tranquil harvest grown weapon did not use the plant's potency.")
			var/datum/seed/weed_seed = SSplant.seeds[W.plantname]
			if(weed_seed && weed_seed.chems && weed_seed.chems.len)
				var/list/expected_amounts = list()
				var/totalreagents = 0
				for(var/rid in weed_seed.chems)
					var/list/reagent_data = weed_seed.chems[rid]
					var/rtotal = reagent_data[1]
					if(reagent_data.len > 1 && W.potency > 0)
						rtotal += round(W.potency/reagent_data[2])
					expected_amounts[rid] = rtotal
					totalreagents += rtotal
				var/coeff = min(W.reagents.maximum_volume / totalreagents, 1)
				for(var/rid in expected_amounts)
					TEST_ASSERT_EQUAL(round(W.reagents.get_reagent_amount(rid), 0.1), round(max(1, round(expected_amounts[rid]*coeff, 0.1)), 0.1), "A tranquil harvest grown weapon's [rid] did not reflect the plant's potency.")
				saw_reagent_product = TRUE
			qdel(W)
		for(var/mob/living/simple_animal/A in T)
			if(istype(A, /mob/living/simple_animal/bee))
				var/mob/living/simple_animal/bee/B = A
				TEST_ASSERT_EQUAL(B.type, /mob/living/simple_animal/bee, "A tranquil harvest extra bee was not a plain bee mob.")
				TEST_ASSERT_EQUAL(B.bees.len, 1, "A tranquil harvest extra bee was not a single bee.")
				TEST_ASSERT_NULL(B.home, "A tranquil harvest extra bee was not homeless.")
				var/datum/bee/bee_datum = B.bees[1]
				TEST_ASSERT_NULL(bee_datum.home, "A tranquil harvest extra bee datum was not homeless.")
				TEST_ASSERT_EQUAL(bee_datum.species.common_name, BEESPECIES_NORMAL, "A tranquil harvest extra bee was not the baseline species.")
				TEST_ASSERT_EQUAL(bee_datum.genome, bees_species[BEESPECIES_NORMAL].baseline_genome, "A tranquil harvest extra bee did not have the baseline genome.")
				saw_bee = TRUE
			else if(A.type == /mob/living/simple_animal/cockroach)
				saw_cockroach = TRUE
			else if(A.type == /mob/living/simple_animal/cricket)
				saw_cricket = TRUE
			else
				TEST_ASSERT(FALSE, "A tranquil harvest dropped an unexpected critter [A.type].")
			qdel(A)
		if(saw_weed && saw_bee && saw_cockroach && saw_cricket && saw_reagent_product)
			break
	TEST_ASSERT(saw_weed, "A tranquil plant never dropped a weed product.")
	TEST_ASSERT(saw_reagent_product, "A tranquil plant never dropped a weed product with reagents.")
	TEST_ASSERT(saw_bee, "A tranquil plant never dropped a small baseline bee.")
	TEST_ASSERT(saw_cockroach, "A tranquil plant never dropped a cockroach.")
	TEST_ASSERT(saw_cricket, "A tranquil plant never dropped a cricket.")

/datum/unit_test/beekeeping_tranquil_harvest_extra/Destroy()
	if(registered_seed && SSplant)
		SSplant.seeds -= registered_seed.name
		registered_seed = null
	return ..()

/datum/unit_test/beekeeping_tranquil_kudzu/start()
	var/turf/T = get_test_turf(0, 0)
	var/datum/seed/seed = behaviour_tranquil_seed()
	seed.spread = PLANT_SPREAD_VINE
	seed.thorny = TRUE
	seed.stinging = TRUE
	seed.voracious = VORACIOUS_CARNIVOROUS
	seed.hematophage = TRUE
	seed.yield = 14
	behaviour_neutral_seed(seed, T)
	seed.spread = PLANT_SPREAD_VINE
	var/obj/effect/plantsegment/segment = allocate(/obj/effect/plantsegment, T, seed)
	segment.health = segment.maxHealth
	segment.age = segment.mature_time + 1
	var/mob/living/carbon/human/victim = allocate(/mob/living/carbon/human, get_test_turf(1, 0))
	var/blood_before = victim.vessel.get_reagent_amount(BLOOD)
	segment.Crossed(victim)
	segment.do_thorns(victim, 100)
	segment.do_sting(victim, 100)
	segment.do_carnivorous_bite(victim, 100)
	segment.do_chem_inject(victim, 100)
	segment.grab_mob(victim)
	segment.entangle_mob(victim)
	TEST_ASSERT_NULL(victim.locked_to, "A tranquil kudzu grabbed a victim.")
	TEST_ASSERT_EQUAL(victim.getBruteLoss(), 0, "A tranquil kudzu damaged a victim.")
	TEST_ASSERT_EQUAL(victim.reagents.get_reagent_amount(TOMATOJUICE), 0, "A tranquil kudzu injected reagents.")
	TEST_ASSERT_EQUAL(victim.vessel.get_reagent_amount(BLOOD), blood_before, "A tranquil kudzu drank blood.")

	var/datum/log/reader = new
	segment.examine(reader)
	TEST_ASSERT(!findtext(reader.log, "quivering viciously"), "A tranquil kudzu examine described it as vicious.")
	TEST_ASSERT(!findtext(reader.log, "tiny stingers"), "A tranquil kudzu examine described stingers.")
	TEST_ASSERT(!findtext(reader.log, "sharp thorns"), "A tranquil kudzu examine described thorns.")
	TEST_ASSERT(!findtext(reader.log, "roots are blood red"), "A tranquil kudzu examine described blood-red roots.")
	segment.update_icon()
	TEST_ASSERT_NULL(segment.color, "A tranquil hematophage kudzu kept its blood-red color.")

	var/turf/spread_turf = get_test_turf(4, 4)
	var/obj/effect/plantsegment/spreader = allocate(/obj/effect/plantsegment, spread_turf, seed)
	spreader.health = spreader.maxHealth
	spreader.age = spreader.mature_time + 1
	spreader.spread_chance = 100
	spreader.update_neighbors()
	TEST_ASSERT(spreader.neighbors.len > 0, "A tranquil kudzu had no valid spread neighbors.")
	spreader.process()
	sleep(5)
	var/spread_child_found = FALSE
	for(var/turf/neighbor in range(1, spread_turf))
		if(locate(/obj/effect/plantsegment) in neighbor)
			spread_child_found = TRUE
			break
	TEST_ASSERT(spread_child_found, "A tranquil kudzu did not spread.")

	var/turf/phenol_turf = get_test_turf(6, 6)
	phenol_turf.ChangeTurf(/turf/simulated/wall/behaviour_test)
	var/turf/simulated/wall/behaviour_test/phenol_wall = phenol_turf
	var/datum/seed/phenol_seed = behaviour_tranquil_seed()
	phenol_seed.spread = PLANT_SPREAD_VINE
	phenol_seed.thorny = TRUE
	phenol_seed.stinging = TRUE
	phenol_seed.voracious = VORACIOUS_CARNIVOROUS
	phenol_seed.hematophage = TRUE
	phenol_seed.chems[PHENOL] = list(1, 1)
	allocate(/obj/effect/plantsegment, phenol_turf, phenol_seed)
	sleep(2)
	TEST_ASSERT_EQUAL(phenol_wall.ex_act_calls, 0, "A tranquil kudzu still ate through a wall with phenol.")
	phenol_seed.tranquil = FALSE
	var/turf/control_turf = get_test_turf(8, 6)
	control_turf.ChangeTurf(/turf/simulated/wall/behaviour_test)
	var/turf/simulated/wall/behaviour_test/control_wall = control_turf
	var/obj/effect/plantsegment/control_segment = allocate(/obj/effect/plantsegment, control_turf, phenol_seed)
	sleep(2)
	TEST_ASSERT_EQUAL(control_wall.ex_act_calls, 1, "A non-tranquil phenol kudzu did not try to eat through a wall.")
	var/datum/log/control_reader = new
	control_segment.examine(control_reader)
	TEST_ASSERT(findtext(control_reader.log, "quivering viciously"), "A non-tranquil kudzu examine did not describe it as vicious.")
	TEST_ASSERT(findtext(control_reader.log, "tiny stingers"), "A non-tranquil kudzu examine did not describe stingers.")
	TEST_ASSERT(findtext(control_reader.log, "sharp thorns"), "A non-tranquil kudzu examine did not describe thorns.")
	TEST_ASSERT(findtext(control_reader.log, "roots are blood red"), "A non-tranquil kudzu examine did not describe blood-red roots.")
	control_segment.update_icon()
	TEST_ASSERT_EQUAL(control_segment.color, "#800000", "A non-tranquil hematophage kudzu lost its blood-red color.")

/datum/unit_test/beekeeping_tranquil_bee_genome/start()
	var/datum/seed/genome = beekeeping_test_genome()
	genome.tranquil = TRUE
	var/turf/T = get_test_turf(0, 0)
	var/mob/living/carbon/human/target = allocate(/mob/living/carbon/human, get_test_turf(1, 0))
	var/mob/living/simple_animal/bee/adminSpawned/bee = beekeeping_ecology_bee(genome, T)
	var/obj/machinery/apiary/hive = allocate(/obj/machinery/apiary, get_test_turf(3, 0))
	hive.species = bees_species[BEESPECIES_NORMAL]
	hive.set_genome(genome)
	hive.worker_bees_inside = 5
	hive.angry_swarm(target)
	TEST_ASSERT_EQUAL(hive.worker_bees_inside, 5, "A tranquil hive swarm responded to angry_swarm.")
	TEST_ASSERT_EQUAL(hive.bees_outside_hive.len, 0, "A tranquil hive swarm sent bees out under criminal intent.")
	bee.panic_attack(target)
	TEST_ASSERT_EQUAL(bee.intent, BEE_ROAMING, "A tranquil swarm responded to panic_attack.")
	TEST_ASSERT_NULL(bee.target, "A tranquil swarm targeted an attacker.")

/datum/unit_test/beekeeping_hyper_bee_stings/start()
	var/datum/seed/normal_genome = beekeeping_test_genome()
	var/datum/seed/hyper_genome = beekeeping_test_genome()
	hyper_genome.hyperaggressive = TRUE
	var/mob/living/carbon/human/normal_target = allocate(/mob/living/carbon/human, get_test_turf(1, 0))
	var/mob/living/simple_animal/bee/adminSpawnedSwarm/normal_swarm = allocate(/mob/living/simple_animal/bee/adminSpawnedSwarm, get_test_turf(0, 0))
	for(var/datum/bee/B in normal_swarm.bees)
		B.genome = normal_genome
	normal_swarm.target = normal_target
	normal_swarm.AttackTarget(TRUE)
	var/normal_spent = 0
	for(var/datum/bee/B in normal_swarm.bees)
		if(B.spent)
			normal_spent++
	TEST_ASSERT(normal_spent >= BEE_STING_COUNT_MIN && normal_spent <= BEE_STING_COUNT_MAX, "A normal swarm stung with [normal_spent] insects, outside the allowed range.")

	var/mob/living/carbon/human/hyper_target = allocate(/mob/living/carbon/human, get_test_turf(1, 3))
	var/mob/living/simple_animal/bee/adminSpawnedSwarm/hyper_swarm = allocate(/mob/living/simple_animal/bee/adminSpawnedSwarm, get_test_turf(0, 3))
	for(var/datum/bee/B in hyper_swarm.bees)
		B.genome = hyper_genome
	hyper_swarm.target = hyper_target
	hyper_swarm.AttackTarget(TRUE)
	var/hyper_spent = 0
	for(var/datum/bee/B in hyper_swarm.bees)
		if(B.spent)
			hyper_spent++
	TEST_ASSERT(hyper_spent >= BEE_HYPER_STING_COUNT_MIN, "A hyperaggressive swarm stung with fewer than 5 insects.")
	TEST_ASSERT(hyper_spent <= BEE_HYPER_STING_COUNT_MAX, "A hyperaggressive swarm stung with more than 20 insects.")

	var/datum/seed/hornet_genome = SSplant.seeds["hornet"]
	TEST_ASSERT(hornet_genome.hyperaggressive, "The baseline hornet genome is not hyperaggressive.")
	var/datum/seed/counting_hornet_genome = hornet_genome.diverge(1)
	counting_hornet_genome.ligneous = FALSE
	var/mob/living/carbon/human/hornet_target = allocate(/mob/living/carbon/human, get_test_turf(1, 6))
	var/mob/living/simple_animal/bee/adminSpawnedSwarm/hornet_swarm = allocate(/mob/living/simple_animal/bee/adminSpawnedSwarm, get_test_turf(0, 6))
	hornet_swarm.bee_species = bees_species[BEESPECIES_HORNET]
	for(var/datum/bee/B in hornet_swarm.bees)
		B.genome = counting_hornet_genome
	hornet_swarm.target = hornet_target
	var/saw_over_normal_max = FALSE
	for(var/i = 1 to 50)
		for(var/datum/bee/B in hornet_swarm.bees)
			B.spent = 0
		hornet_target.rejuvenate()
		hornet_swarm.AttackTarget(TRUE)
		var/hornet_spent = 0
		for(var/datum/bee/B in hornet_swarm.bees)
			if(B.spent)
				hornet_spent++
		TEST_ASSERT(hornet_spent >= BEE_HYPER_STING_COUNT_MIN, "A hornet swarm stung with fewer than 5 insects.")
		TEST_ASSERT(hornet_spent <= BEE_HYPER_STING_COUNT_MAX, "A hornet swarm stung with more than 20 insects.")
		if(hornet_spent > BEE_STING_COUNT_MAX)
			saw_over_normal_max = TRUE
			break
	TEST_ASSERT(saw_over_normal_max, "A hornet swarm never used the hyperaggressive sting count maximum.")

/datum/unit_test/beekeeping_hyper_thorns_embed/start()
	var/datum/seed/seed = behaviour_hyper_seed()
	seed.stinging = TRUE
	var/turf/T = get_test_turf(0, 0)
	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human, T)
	var/obj/item/weapon/reagent_containers/food/snacks/grown/tomato/product = behaviour_grown(seed, T)
	product.reagents.add_reagent(TOMATOJUICE, 5)
	TEST_ASSERT(H.put_in_hands(product), "The test human could not hold the hyperaggressive fruit.")
	TEST_ASSERT_NOTNULL(H.get_component(/datum/component/hyper_thorns), "Stingers did not remain in a bare hand after pickup.")
	var/brute_before = H.getBruteLoss()
	var/obj/item/weapon/pen/pen = allocate(/obj/item/weapon/pen, T)
	TEST_ASSERT(H.put_in_hands(pen), "The test human could not hold a pen.")
	TEST_ASSERT_EQUAL(H.getBruteLoss(), brute_before + HYPER_THORN_DAMAGE, "Embedded thorns did not hurt the hand on a new pickup.")
	H.clean_blood()
	TEST_ASSERT_NULL(H.get_component(/datum/component/hyper_thorns), "Washing did not remove embedded thorns.")
	H.drop_item(product)
	H.drop_item(pen)
	var/after_wash = H.getBruteLoss()
	var/obj/item/weapon/paper/paper = allocate(/obj/item/weapon/paper, T)
	TEST_ASSERT(H.put_in_hands(paper), "The test human could not hold paper after washing.")
	TEST_ASSERT_EQUAL(H.getBruteLoss(), after_wash, "Embedded thorns still hurt after washing.")

	var/mob/living/carbon/human/gloved = allocate(/mob/living/carbon/human, get_test_turf(2, 0))
	var/obj/item/clothing/gloves/white/gloves = allocate(/obj/item/clothing/gloves/white, gloved)
	gloved.equip_to_slot(gloves, slot_gloves)
	var/obj/item/weapon/reagent_containers/food/snacks/grown/tomato/gloved_product = behaviour_grown(seed, get_test_turf(2, 0))
	gloved.put_in_hands(gloved_product)
	TEST_ASSERT_NULL(gloved.get_component(/datum/component/hyper_thorns), "Gloves did not stop stingers from remaining in the hand.")

/datum/unit_test/beekeeping_hyper_juicy/start()
	var/datum/seed/seed = behaviour_hyper_seed()
	seed.juicy = PLANT_JUICY_SPLATTER
	var/expected_burn = HYPER_JUICY_BURN
	var/turf/T = get_test_turf(0, 0)
	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human, T)
	var/obj/item/weapon/reagent_containers/food/snacks/grown/tomato/product = behaviour_grown(seed, T)
	TEST_ASSERT(H.put_in_hands(product), "The test human could not hold the juicy fruit.")
	TEST_ASSERT_EQUAL(H.getFireLoss(), expected_burn, "An ungloved grab did not burn the hand.")

	var/mob/living/carbon/human/gloved = allocate(/mob/living/carbon/human, get_test_turf(2, 0))
	var/obj/item/clothing/gloves/white/gloves = allocate(/obj/item/clothing/gloves/white, gloved)
	gloved.equip_to_slot(gloves, slot_gloves)
	var/obj/item/weapon/reagent_containers/food/snacks/grown/tomato/gloved_product = behaviour_grown(seed, get_test_turf(2, 0))
	gloved.put_in_hands(gloved_product)
	TEST_ASSERT_EQUAL(gloved.getFireLoss(), 0, "A gloved grab burned the hand.")

	var/mob/living/carbon/human/eater = allocate(/mob/living/carbon/human, get_test_turf(4, 0))
	var/obj/item/weapon/reagent_containers/food/snacks/grown/tomato/food = behaviour_grown(seed, get_test_turf(4, 0))
	food.consume(eater)
	TEST_ASSERT_EQUAL(eater.getFireLoss(), expected_burn, "Eating a hyperaggressive juicy fruit did not burn the eater.")

	var/mob/living/carbon/human/attacker = allocate(/mob/living/carbon/human, get_test_turf(6, 0))
	var/mob/living/carbon/human/target = allocate(/mob/living/carbon/human, get_test_turf(7, 0))
	var/obj/item/weapon/reagent_containers/food/snacks/grown/tomato/weapon = behaviour_grown(seed, get_test_turf(6, 0))
	attacker.a_intent = I_HURT
	weapon.attack(target, attacker, LIMB_LEFT_ARM)
	TEST_ASSERT_EQUAL(target.getFireLoss(), expected_burn, "Hitting with a hyperaggressive juicy fruit did not burn the target.")

/datum/unit_test/beekeeping_hyper_voracious/start()
	var/datum/seed/seed = behaviour_hyper_seed()
	seed.voracious = VORACIOUS_EATER
	var/turf/T = get_test_turf(0, 0)
	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human, T)
	var/obj/item/weapon/reagent_containers/food/snacks/grown/tomato/product = behaviour_grown(seed, T)
	TEST_ASSERT(H.put_in_hands(product), "The test human could not hold the voracious fruit.")
	TEST_ASSERT_EQUAL(H.getBruteLoss(), HYPER_VORACIOUS_BITE, "A voracious fruit did not bite the hand on pickup.")

/datum/unit_test/beekeeping_hyper_ligneous/start()
	var/datum/seed/seed = behaviour_hyper_seed()
	seed.ligneous = TRUE
	var/turf/consume_turf = get_test_turf(0, 0)
	var/mob/living/carbon/human/eater = allocate(/mob/living/carbon/human, consume_turf)
	var/obj/item/weapon/reagent_containers/food/snacks/grown/tomato/food = behaviour_grown(seed, consume_turf)
	food.consume(eater)
	TEST_ASSERT(QDELETED(food), "A hyperaggressive ligneous fruit was not consumed when eaten.")
	TEST_ASSERT_EQUAL(eater.getBruteLoss(), HYPER_LIGNEOUS_BURST_DAMAGE, "Eating a ligneous fruit did not hurt the head.")
	TEST_ASSERT_NOTNULL(locate(/obj/item/stack/wood_splinters) in consume_turf, "Eating a ligneous fruit left no splinters.")

	var/turf/hand_turf = get_test_turf(2, 0)
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human, hand_turf)
	var/obj/item/weapon/reagent_containers/food/snacks/grown/tomato/in_hand = behaviour_grown(seed, hand_turf)
	in_hand.attack_self(user)
	TEST_ASSERT(QDELETED(in_hand), "A hyperaggressive ligneous fruit was not consumed when used in hand.")
	TEST_ASSERT_EQUAL(user.getBruteLoss(), HYPER_LIGNEOUS_BURST_DAMAGE, "Using a ligneous fruit in hand did not hurt the hand.")
	TEST_ASSERT_NOTNULL(locate(/obj/item/stack/wood_splinters) in hand_turf, "Using a ligneous fruit in hand left no splinters.")

	var/turf/attacker_turf = get_test_turf(3, 0)
	var/turf/target_turf = get_test_turf(4, 0)
	var/mob/living/carbon/human/attacker = allocate(/mob/living/carbon/human, attacker_turf)
	var/mob/living/carbon/human/target = allocate(/mob/living/carbon/human, target_turf)
	var/obj/item/weapon/reagent_containers/food/snacks/grown/tomato/weapon = behaviour_grown(seed, attacker_turf)
	attacker.a_intent = I_HURT
	weapon.attack(target, attacker, LIMB_LEFT_LEG)
	TEST_ASSERT(QDELETED(weapon), "A hyperaggressive ligneous fruit was not consumed on a melee hit.")
	TEST_ASSERT_EQUAL(target.get_organ(LIMB_LEFT_LEG).brute_dam, HYPER_LIGNEOUS_BURST_DAMAGE, "A melee hit with a ligneous fruit did not hurt the target limb.")
	TEST_ASSERT_NOTNULL(locate(/obj/item/stack/wood_splinters) in target_turf, "A melee hit with a ligneous fruit left no splinters on the target tile.")

	var/turf/slice_turf = get_test_turf(7, 2)
	var/mob/living/carbon/human/slicer = allocate(/mob/living/carbon/human, get_test_turf(7, 3))
	var/obj/item/weapon/reagent_containers/food/snacks/grown/tomato/sliced = behaviour_grown(seed, slice_turf)
	var/obj/item/weapon/kitchen/utensil/knife/knife = allocate(/obj/item/weapon/kitchen/utensil/knife, get_test_turf(7, 3))
	sliced.slice_act(slicer, knife)
	TEST_ASSERT(QDELETED(sliced), "Slicing a ligneous fruit did not consume it.")
	TEST_ASSERT_NOTNULL(locate(/obj/item/stack/wood_splinters) in slice_turf, "Slicing a ligneous fruit left no splinters.")
	TEST_ASSERT_EQUAL(slicer.getBruteLoss(), 0, "Slicing a ligneous fruit hurt the slicer.")

	var/turf/landing = get_test_turf(4, 4)
	var/turf/wall_turf = get_test_turf(5, 4)
	wall_turf.ChangeTurf(/turf/simulated/wall)
	var/obj/item/weapon/reagent_containers/food/snacks/grown/tomato/thrown = behaviour_grown(seed, landing)
	thrown.throw_impact(landing, 1, null)
	TEST_ASSERT(QDELETED(thrown), "A thrown ligneous fruit did not burst.")
	var/splinter_tiles = 0
	for(var/dx = -1 to 1)
		for(var/dy = -1 to 1)
			var/turf/T = locate(landing.x + dx, landing.y + dy, landing.z)
			if(!T)
				continue
			if(T == wall_turf)
				TEST_ASSERT_NULL(locate(/obj/item/stack/wood_splinters) in T, "A thrown ligneous fruit left splinters in a wall.")
				continue
			if(locate(/obj/item/stack/wood_splinters) in T)
				splinter_tiles++
	TEST_ASSERT_EQUAL(splinter_tiles, 8, "A thrown ligneous fruit did not splinter the whole reachable 3x3.")

/datum/unit_test/beekeeping_hyper_ligneous_window/start()
	var/turf/landing = get_test_turf(4, 4)
	var/turf/window_turf = get_test_turf(5, 4)
	allocate(/obj/structure/window/full, window_turf)
	var/datum/seed/seed = behaviour_hyper_seed()
	seed.ligneous = TRUE
	var/obj/item/weapon/reagent_containers/food/snacks/grown/tomato/thrown = behaviour_grown(seed, landing)
	thrown.throw_impact(landing, 1, null)
	TEST_ASSERT(QDELETED(thrown), "A thrown ligneous fruit did not burst.")
	TEST_ASSERT_NOTNULL(locate(/obj/item/stack/wood_splinters) in landing, "A thrown ligneous fruit left no splinters on the landing tile.")
	TEST_ASSERT_NULL(locate(/obj/item/stack/wood_splinters) in window_turf, "A thrown ligneous fruit left splinters under a window.")

/datum/unit_test/beekeeping_wood_splinters/start()
	var/turf/T = get_test_turf(0, 0)
	var/obj/item/stack/wood_splinters/splinters = allocate(/obj/item/stack/wood_splinters, T)
	TEST_ASSERT_EQUAL(splinters.throwforce, 15.0, "Wood splinters do not have the shard throwforce.")
	TEST_ASSERT(!(splinters.sharpness_flags & SHARP_BLADE), "Wood splinters still have SHARP_BLADE.")
	TEST_ASSERT(splinters.sharpness_flags & SHARP_TIP, "Wood splinters lost SHARP_TIP.")
	TEST_ASSERT_NOTNULL(splinters.recipes, "Wood splinters have no recipe.")
	TEST_ASSERT_EQUAL(splinters.recipes[1].req_amount, SPLINTERS_PER_PLANK, "The splinter recipe does not consume SPLINTERS_PER_PLANK splinters.")
	TEST_ASSERT_EQUAL(splinters.recipes[1].result_type, /obj/item/stack/sheet/wood, "The splinter recipe does not make a wooden plank.")

	var/mob/living/carbon/human/barefoot = allocate(/mob/living/carbon/human, get_test_turf(1, 0))
	barefoot.forceMove(T)
	TEST_ASSERT(barefoot.getBruteLoss() > 0, "Barefoot stepping on wood splinters did not hurt.")

	var/turf/shoed_turf = get_test_turf(3, 0)
	allocate(/obj/item/stack/wood_splinters, shoed_turf)
	var/mob/living/carbon/human/shod = allocate(/mob/living/carbon/human, get_test_turf(4, 0))
	var/obj/item/clothing/shoes/black/shoes = allocate(/obj/item/clothing/shoes/black, shod)
	shod.equip_to_slot(shoes, slot_shoes)
	shod.forceMove(shoed_turf)
	TEST_ASSERT_EQUAL(shod.getBruteLoss(), 0, "Shoes did not protect against wood splinters.")

	var/turf/lying_turf = get_test_turf(5, 0)
	allocate(/obj/item/stack/wood_splinters, lying_turf)
	var/mob/living/carbon/human/lying = allocate(/mob/living/carbon/human, get_test_turf(6, 0))
	lying.lying = TRUE
	lying.forceMove(lying_turf)
	TEST_ASSERT(lying.getBruteLoss() > 0, "Dragging a lying person over wood splinters did not hurt.")
	TEST_ASSERT(lying.lying, "Wood splinters knocked down a lying person.")

	var/turf/recipe_turf = get_test_turf(7, 0)
	var/mob/living/carbon/human/builder = allocate(/mob/living/carbon/human, recipe_turf)
	var/obj/item/stack/wood_splinters/recipe_stack = allocate(/obj/item/stack/wood_splinters, recipe_turf, SPLINTERS_PER_PLANK)
	var/datum/stack_recipe/recipe = recipe_stack.recipes[1]
	recipe.build(builder, recipe_stack)
	TEST_ASSERT_EQUAL(recipe_stack.amount, 0, "The splinter recipe did not consume the splinter stack.")
	TEST_ASSERT(istype(builder.get_active_hand(), /obj/item/stack/sheet/wood), "The splinter recipe did not make a wooden plank.")

/datum/unit_test/beekeeping_wood_splinter_not_sharp_tool/start()
	var/turf/T = get_test_turf(0, 0)
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human, T)
	var/obj/item/stack/wood_splinters/splinter = allocate(/obj/item/stack/wood_splinters, T)
	TEST_ASSERT(user.put_in_hands(splinter), "The test user could not hold wood splinters.")
	var/datum/seed/ligneous = SSplant.seeds["tomato"].diverge(1)
	ligneous.ligneous = TRUE
	ligneous.chitinous = FALSE
	TEST_ASSERT(!ligneous.check_harvest(user), "A wood splinter unlocked ligneous harvest.")

	var/datum/seed/kudzu_seed = SSplant.seeds["tomato"].diverge(1)
	kudzu_seed.spread = PLANT_SPREAD_VINE
	kudzu_seed.ligneous = FALSE
	kudzu_seed.chitinous = FALSE
	var/turf/segment_turf = get_test_turf(3, 0)
	var/obj/effect/plantsegment/segment = allocate(/obj/effect/plantsegment, segment_turf, kudzu_seed)
	segment.health = 100
	var/mob/living/carbon/human/cutter = allocate(/mob/living/carbon/human, get_test_turf(4, 0))
	var/obj/item/stack/wood_splinters/cutting_splinter = allocate(/obj/item/stack/wood_splinters, get_test_turf(4, 0))
	segment.attackby(cutting_splinter, cutter)
	TEST_ASSERT_EQUAL(segment.health, 100 - cutting_splinter.force, "A wood splinter got the kudzu x4 cut bonus.")

/datum/unit_test/beekeeping_plant_gene_short_xeno_gas_list/start()
	var/datum/seed/seed = SSplant.seeds["tomato"].diverge(1)
	var/datum/plantgene/gene = new()
	gene.genetype = GENE_XENOPHYSIOLOGY
	gene.values = list(TRUE, FALSE, TRUE)
	seed.apply_gene(gene, GENEGUN_MODE_PURGE)
	TEST_ASSERT(seed.teleporting, "A short xenophysiology gene did not apply teleporting.")
	TEST_ASSERT(seed.noreact, "A short xenophysiology gene did not apply noreact.")

	seed.exude_gasses = list()
	seed.consume_gasses = list()
	gene.values = list(FALSE, TRUE, FALSE, list(GAS_OXYGEN = 1))
	seed.apply_gene(gene, GENEGUN_MODE_SPLICE)
	TEST_ASSERT_EQUAL(seed.exude_gasses[GAS_OXYGEN], 1, "A four-value xenophysiology gene did not carry exude_gasses.")
