// Fires, and what burns in them. See code/modules/ZAS/Fire.dm.
// The tests run a fire's process() themselves instead of waiting for the air system to do it.

/datum/unit_test/fire
	abstract_type = /datum/unit_test/fire
	var/turf/simulated/floor/centre

/datum/unit_test/fire/New()
	..()
	centre = get_test_centre()
	update_zones()

// Puts the test area back in a zone without waiting for the air system, which fires need.
// The area has none right after a test before this one changed its turfs.
/datum/unit_test/fire/proc/update_zones()
	for(var/turf/simulated/T in block(run_loc_bottom_left, run_loc_top_right))
		T.update_air_properties()

// Turns the centre of the test area into floor_type, in the same zone as the floor around it.
/datum/unit_test/fire/proc/make_floor(var/floor_type)
	centre = centre.ChangeTurf(floor_type)
	update_zones()
	centre.fire_protection = 0

// Ten planks, which can be lit right away.
/datum/unit_test/fire/proc/make_planks(var/turf/where = centre)
	var/obj/item/stack/sheet/wood/planks = allocate(/obj/item/stack/sheet/wood, where, 10)
	planks.fire_protection = 0
	return planks

/datum/unit_test/fire/proc/remove_oxygen()
	var/datum/gas_mixture/air = centre.return_air()
	air[GAS_OXYGEN] = 0
	air.update_values()

/datum/unit_test/fire/proc/add_plasma(var/moles_per_turf)
	var/datum/gas_mixture/air = centre.return_air()
	air.adjust_gas(GAS_PLASMA, moles_per_turf * air.volume / CELL_VOLUME)

// Calls D's proc and returns TRUE if it was done at once, or FALSE if it slept.
// A subsystem that calls a proc that sleeps doesn't fire again until the proc is done.
/datum/unit_test/fire/proc/returns_at_once(var/datum/D, var/proc_name)
	set waitfor = FALSE
	. = FALSE
	call(D, proc_name)()
	return TRUE

///////////////////////////////////////////////
// Catching fire
///////////////////////////////////////////////

// A flame that only lights gases lights the plasma over a floor that could burn itself.
/datum/unit_test/fire/gas_over_flammable_floor/start()
	make_floor(/turf/simulated/floor/wood)
	add_plasma(10)
	centre.hotspot_expose(PLASMA_MINIMUM_BURN_TEMPERATURE + 100, FULL_FLAME, 0)
	TEST_ASSERT_NOTNULL(locate(/obj/effect/fire) in centre, "Plasma over a wooden floor did not catch fire.")

// Nothing solid burns without oxygen, so a flame doesn't start a fire there either.
/datum/unit_test/fire/no_oxygen/start()
	make_floor(/turf/simulated/floor/wood)
	remove_oxygen()
	TEST_ASSERT(!centre.hotspot_expose(1000, FULL_FLAME, 1), "A flame reported that it started a fire without oxygen.")
	TEST_ASSERT_NULL(locate(/obj/effect/fire) in centre, "A wooden floor caught fire without oxygen.")

/datum/unit_test/fire/no_oxygen/item/start()
	var/obj/item/stack/sheet/wood/planks = make_planks()
	remove_oxygen()
	TEST_ASSERT(!planks.ignite(), "ignite() reported that planks caught fire without oxygen.")
	TEST_ASSERT(!planks.on_fire, "Planks caught fire without oxygen.")
	TEST_ASSERT_NULL(planks.firelightdummy, "Planks that did not catch fire glow as if they had.")

/datum/unit_test/fire/item/start()
	var/obj/item/stack/sheet/wood/planks = make_planks()
	planks.add_particles(PS_SMOKE)
	planks.smoking = TRUE
	TEST_ASSERT(planks.ignite(), "ignite() did not report that the planks caught fire.")
	TEST_ASSERT(planks.on_fire, "Planks did not catch fire.")
	TEST_ASSERT_NOTNULL(locate(/obj/effect/fire) in centre, "Burning planks did not start a fire on their turf.")
	TEST_ASSERT(!planks.particle_systems?[PS_SMOKE], "Planks that smouldered kept smouldering once they burned.")

// Something that was put out shows its flames again when it is lit again.
/datum/unit_test/fire/relit_overlay/start()
	var/obj/item/stack/sheet/wood/planks = make_planks()
	var/unlit_overlays = planks.overlays.len
	planks.ignite()
	TEST_ASSERT_EQUAL(planks.overlays.len, unlit_overlays + 1, "Burning planks show no flames.")
	planks.extinguish()
	TEST_ASSERT_EQUAL(planks.overlays.len, unlit_overlays, "Planks still show flames after they were put out.")
	planks.fire_protection = 0
	planks.ignite()
	TEST_ASSERT_EQUAL(planks.overlays.len, unlit_overlays + 1, "Planks lit a second time show no flames.")

///////////////////////////////////////////////
// Burning
///////////////////////////////////////////////

// Only the fire on a turf burns what is there, so something moved off it must bring the fire along or go out.
/datum/unit_test/fire/moved_off/start()
	var/obj/item/stack/sheet/wood/planks = make_planks()
	planks.ignite()
	var/turf/next = get_step(centre, NORTH)
	planks.forceMove(next)
	TEST_ASSERT(planks.on_fire, "Burning planks went out when they were moved.")
	TEST_ASSERT(length(planks.active_timers), "Nothing gives burning planks a fire after they were moved.")
	planks.keep_burning() // What the timer calls
	TEST_ASSERT(planks.on_fire, "Burning planks went out after they were moved.")
	TEST_ASSERT_NOTNULL(locate(/obj/effect/fire) in next, "Burning planks were moved to a turf without starting a fire there.")

/datum/unit_test/fire/moved_off/no_oxygen/start()
	var/obj/item/stack/sheet/wood/planks = make_planks()
	planks.ignite()
	remove_oxygen()
	planks.forceMove(get_step(centre, NORTH))
	planks.keep_burning()
	TEST_ASSERT(!planks.on_fire, "Planks kept burning where there is no oxygen.")

// Something without mass goes out right away instead of burning up.
/datum/unit_test/fire/flammable_things_have_mass/start()
	for(var/path in typesof(/obj))
		var/obj/O = path
		if(initial(O.flammable) && !initial(O.thermal_mass) && !initial(O.w_class))
			TEST_FAIL("[path] is flammable, but can't burn without a w_class or thermal_mass.")

// A fire that runs out of oxygen puts the floor out too, or it couldn't be lit again.
/datum/unit_test/fire/floor_goes_out/start()
	make_floor(/turf/simulated/floor/wood)
	centre.ignite()
	TEST_ASSERT(centre.on_fire, "A wooden floor did not catch fire.")
	var/obj/effect/fire/fire = locate() in centre
	remove_oxygen()
	fire.process()
	TEST_ASSERT(QDELETED(fire), "A fire kept burning without oxygen.")
	TEST_ASSERT(!centre.on_fire, "A wooden floor is still on fire after its fire went out.")

// A fire with nothing to burn goes out without hurting anyone first.
/datum/unit_test/fire/no_fuel/start()
	var/mob/living/carbon/human/victim = allocate(/mob/living/carbon/human, centre)
	var/obj/effect/fire/fire = allocate(/obj/effect/fire, centre)
	fire.process()
	TEST_ASSERT(QDELETED(fire), "A fire kept burning with nothing to burn.")
	TEST_ASSERT_EQUAL(victim.getFireLoss(), 0, "A fire with nothing to burn burned someone before it went out.")

// Someone who is on fire burns by themselves, so they don't go out along with the paper they stand on.
/datum/unit_test/fire/no_fuel/burning_human/start()
	var/mob/living/carbon/human/victim = allocate(/mob/living/carbon/human, centre)
	TEST_ASSERT(victim.ignite(), "A human did not catch fire.")
	var/obj/effect/fire/fire = allocate(/obj/effect/fire, centre)
	fire.process()
	TEST_ASSERT(QDELETED(fire), "A fire with nothing to burn but a human kept burning.")
	TEST_ASSERT(victim.on_fire, "A burning human went out because the fire under them burned out.")

// Whatever removes a fire, like water or a door that closes, puts out what it burned.
/datum/unit_test/fire/fire_removed/start()
	make_floor(/turf/simulated/floor/wood)
	var/obj/item/stack/sheet/wood/planks = make_planks()
	planks.ignite()
	centre.ignite()
	qdel(locate(/obj/effect/fire) in centre)
	TEST_ASSERT(!planks.on_fire, "Planks are still on fire after the fire on their turf was removed.")
	TEST_ASSERT(!centre.on_fire, "A wooden floor is still on fire after the fire on it was removed.")

// What someone drank is not fuel, and medicine doesn't boil out of them.
/datum/unit_test/fire/bloodstream/start()
	var/mob/living/carbon/human/victim = allocate(/mob/living/carbon/human, centre)
	victim.reagents.add_reagent(ETHANOL, 10)
	var/obj/effect/fire/fire = allocate(/obj/effect/fire, centre)
	fire.process()
	TEST_ASSERT(QDELETED(fire), "A fire burned the ethanol in someone's blood.")
	TEST_ASSERT(!victim.on_fire, "A fire with nothing to burn but the ethanol in someone's blood set them on fire.")
	TEST_ASSERT_EQUAL(victim.reagents.get_reagent_amount(ETHANOL), 10, "A fire that went out burned the ethanol in someone's blood.")

	victim.reagents.clear_reagents()
	victim.reagents.add_reagent(INAPROVALINE, 10)
	make_floor(/turf/simulated/floor/wood)
	centre.ignite()
	fire = locate() in centre
	fire.process()
	TEST_ASSERT_EQUAL(victim.reagents.get_reagent_amount(INAPROVALINE), 10, "A fire boiled away the medicine in someone's blood.")

// A fire doesn't spread to someone who drank, over a floor that doesn't burn, and set them on fire.
/datum/unit_test/fire/bloodstream/spread/start()
	make_floor(/turf/simulated/floor/wood)
	var/turf/next = get_step(centre, NORTH)
	var/mob/living/carbon/human/victim = allocate(/mob/living/carbon/human, next)
	victim.reagents.add_reagent(ETHANOL, 10)
	centre.ignite()
	var/obj/effect/fire/fire = locate() in centre
	fire.burn_duration = 1000 // Spreads wherever it can
	fire.process()
	TEST_ASSERT_NULL(locate(/obj/effect/fire) in next, "A fire spread to someone because of the ethanol in their blood.")

// Someone who drank burns in a fire like anyone else, but what they drank doesn't.
/datum/unit_test/fire/bloodstream/burning_floor/start()
	make_floor(/turf/simulated/floor/wood)
	var/mob/living/carbon/human/victim = allocate(/mob/living/carbon/human, centre)
	victim.reagents.add_reagent(ETHANOL, 10)
	centre.ignite()
	var/obj/effect/fire/fire = locate() in centre
	fire.process()
	TEST_ASSERT(victim.on_fire, "A human in a fire did not catch fire.")
	TEST_ASSERT_EQUAL(victim.reagents.get_reagent_amount(ETHANOL), 10, "A fire burned the ethanol in someone's blood.")

// Each time a fire processes, it burns someone in it once.
/datum/unit_test/fire/human_burned_once/start()
	make_floor(/turf/simulated/floor/wood)
	var/mob/living/carbon/human/victim = allocate(/mob/living/carbon/human, centre)
	var/mob/living/carbon/human/control = allocate(/mob/living/carbon/human, get_step(centre, NORTH))
	control.FireBurn(0, FLAME_TEMPERATURE_PLASTIC, centre.return_air().return_pressure())
	centre.ignite()
	var/obj/effect/fire/fire = locate() in centre
	fire.process()
	var/burns = victim.getFireLoss()
	var/expected = control.getFireLoss()
	TEST_ASSERT(expected > 0, "FireBurn() did not hurt a naked human.")
	if(abs(burns - expected) > expected * 0.1)
		TEST_FAIL("A fire did [burns] damage to a human in one go, expected about [expected].")

// Asking whether someone is wet enough not to burn doesn't dry them.
/datum/unit_test/fire/wet_mob/start()
	var/mob/living/carbon/human/victim = allocate(/mob/living/carbon/human, centre)
	victim.fire_stacks = -5
	TEST_ASSERT(victim.check_fire_protection(), "A wet human is not protected from fire.")
	TEST_ASSERT_EQUAL(victim.fire_stacks, -5, "Checking whether a human is protected from fire dried them.")

// Gas that burned up all the oxygen over something flammable.
/datum/unit_test/fire/plasma_without_oxygen/start()
	make_floor(/turf/simulated/floor/wood)
	add_plasma(10)
	remove_oxygen()
	var/datum/gas_mixture/air = centre.return_air()
	var/plasma = air[GAS_PLASMA]
	air.zburn(centre, TRUE) // A runtime in here fails the test
	TEST_ASSERT_EQUAL(air[GAS_PLASMA], plasma, "Plasma burned without oxygen.")

///////////////////////////////////////////////
// Stacks
///////////////////////////////////////////////

// A stack loses about one unit each time it burns.
/datum/unit_test/fire/stack_burns_evenly/start()
	var/obj/item/stack/sheet/wood/planks = make_planks()
	for(var/i in 1 to 5)
		planks.useThermalMass(planks.initial_thermal_mass * 0.05)
	TEST_ASSERT_EQUAL(planks.amount, 5, "Ten planks that burned five times.")

/datum/unit_test/fire/stack_used_then_burned/start()
	var/obj/item/stack/sheet/wood/planks = make_planks()
	planks.use(5)
	planks.useThermalMass(planks.initial_thermal_mass * 0.05)
	TEST_ASSERT_EQUAL(planks.amount, 4, "Ten planks, five of which were used, that then burned once.")

// Each sheet of paper that burns takes its own mass out of the bin. The bin itself burns last.
/datum/unit_test/fire/paper_bin/start()
	var/obj/item/weapon/paper_bin/bin = allocate(/obj/item/weapon/paper_bin, centre)
	TEST_ASSERT_EQUAL(bin.amount, 30, "Sheets in a new paper bin.")
	for(var/i in 1 to 5)
		bin.useThermalMass(0.05)
	TEST_ASSERT_EQUAL(bin.amount, 28, "Sheets in a paper bin that lost the mass of 2.5 of them.")
	bin.useThermalMass(2.8)
	TEST_ASSERT_EQUAL(bin.amount, 0, "Sheets in a paper bin that lost the mass of 30 of them.")
	TEST_ASSERT(bin.thermal_mass > 0.9, "A paper bin burned before its paper did.")

///////////////////////////////////////////////
// Containers
///////////////////////////////////////////////

// The drink in a bottle doesn't burn, so it doesn't keep a fire going either.
/datum/unit_test/fire/bottle/start()
	var/obj/item/weapon/reagent_containers/food/drinks/bottle/vodka/bottle = allocate(/obj/item/weapon/reagent_containers/food/drinks/bottle/vodka, centre)
	TEST_ASSERT(bottle.reagents.has_reagent(ETHANOL) || bottle.reagents.has_reagent(VODKA), "A bottle of vodka is empty.")
	bottle.reagents.add_reagent(ETHANOL, 5)
	var/obj/effect/fire/fire = allocate(/obj/effect/fire, centre)
	fire.process()
	TEST_ASSERT(QDELETED(fire), "A bottle of vodka that doesn't burn kept a fire going.")

// Welding fuel does burn, and boils off when it is gone.
/datum/unit_test/fire/beaker/start()
	var/obj/item/weapon/reagent_containers/glass/beaker/beaker = allocate(/obj/item/weapon/reagent_containers/glass/beaker, centre)
	beaker.reagents.add_reagent(FUEL, 5)
	var/obj/effect/fire/fire = allocate(/obj/effect/fire, centre)
	var/datum/gas_mixture/air = centre.return_air()
	var/old_temperature = air.temperature
	fire.process()
	TEST_ASSERT(!QDELETED(fire), "A fire on a beaker of welding fuel went out.")
	TEST_ASSERT(beaker.reagents.get_reagent_amount(FUEL) < 5, "A fire didn't burn the welding fuel in a beaker.")
	TEST_ASSERT(air.temperature > old_temperature, "Burning welding fuel didn't heat the room.")

// A pill burns up along with what is in it, instead of being left behind empty.
/datum/unit_test/fire/pill/start()
	make_floor(/turf/simulated/floor/wood)
	var/obj/item/weapon/reagent_containers/pill/pill = allocate(/obj/item/weapon/reagent_containers/pill, centre)
	pill.reagents.add_reagent(INAPROVALINE, 10)
	pill.fire_protection = 0
	centre.ignite()
	var/obj/effect/fire/fire = locate() in centre
	fire.process()
	TEST_ASSERT(pill.on_fire, "A pill in a fire didn't catch fire.")
	TEST_ASSERT_EQUAL(pill.reagents.get_reagent_amount(INAPROVALINE), 10, "A fire boiled away what is in a pill.")
	for(var/i in 1 to 10)
		fire.process()
	TEST_ASSERT(QDELETED(pill), "A pill didn't burn up in a fire.")
	TEST_ASSERT_NOTNULL(locate(/obj/effect/decal/cleanable/ash) in centre, "A pill that burned up left no ash.")

// Storage drops what it holds when it burns, not when something that can't burn touches a fire.
/datum/unit_test/fire/storage/start()
	make_floor(/turf/simulated/floor/wood)
	centre.ignite()
	var/obj/item/weapon/storage/toolbox/toolbox = allocate(/obj/item/weapon/storage/toolbox, get_step(centre, NORTH))
	var/obj/item/weapon/storage/box/box = allocate(/obj/item/weapon/storage/box, get_step(centre, NORTH))
	var/obj/item/tool/wrench/in_toolbox = allocate(/obj/item/tool/wrench, toolbox)
	var/obj/item/tool/wrench/in_box = allocate(/obj/item/tool/wrench, box)
	box.fire_protection = 0
	toolbox.forceMove(centre)
	box.forceMove(centre)
	TEST_ASSERT(!toolbox.on_fire, "A metal toolbox caught fire.")
	TEST_ASSERT_EQUAL(in_toolbox.loc, toolbox, "Where the wrench is of a toolbox that was moved into a fire.")
	TEST_ASSERT(box.on_fire, "A cardboard box moved into a fire didn't catch fire.")
	TEST_ASSERT_EQUAL(in_box.loc, centre, "Where the wrench is of a cardboard box that caught fire.")

///////////////////////////////////////////////
// Gas
///////////////////////////////////////////////

// Burning gas in a room takes as much heat, oxygen and plasma as if that part of the air burned by itself and was put back.
/datum/unit_test/fire/burn_part_of_air/start()
	var/datum/gas_mixture/whole = new
	whole.volume = CELL_VOLUME * 9
	whole.temperature = 600
	whole.adjust_multi(GAS_OXYGEN, 400, GAS_NITROGEN, 300, GAS_PLASMA, 200)
	var/datum/gas_mixture/part = new(whole)
	var/datum/gas_mixture/flow = part.remove_volume(CELL_VOLUME * 0.75)
	flow.zburn(null, TRUE)
	part.merge(flow)
	whole.zburn(null, TRUE, 0.75 / 9)
	TEST_ASSERT(whole[GAS_PLASMA] < 200, "Plasma in hot oxygen didn't burn.")
	for(var/gas_id in list(GAS_OXYGEN, GAS_NITROGEN, GAS_PLASMA, GAS_CARBON))
		if(abs(whole[gas_id] - part[gas_id]) > 0.01)
			TEST_FAIL("[whole[gas_id]] mol of [gas_id] left after burning part of a room's air, expected [part[gas_id]].")
	if(abs(whole.temperature - part.temperature) > 0.5)
		TEST_FAIL("[whole.temperature] K after burning part of a room's air, expected [part.temperature].")

///////////////////////////////////////////////
// Autoignition
///////////////////////////////////////////////

// SSburnable has to get through every burnable thing in a hot zone, so none of them may make it wait.
/datum/unit_test/fire/autoignition_does_not_sleep/start()
	var/obj/item/weapon/paper_bin/bin = allocate(/obj/item/weapon/paper_bin, centre)
	var/datum/gas_mixture/air = centre.return_air()
	air.temperature = bin.autoignition_temperature - 10 // Smoulders, but doesn't burn yet
	TEST_ASSERT(returns_at_once(centre, "autoignite"), "A smouldering paper bin made the burnable subsystem wait.")
	TEST_ASSERT(bin.smoking, "A paper bin close to its autoignition temperature doesn't smoulder.")
	TEST_ASSERT_NOTNULL(bin.particle_systems?[PS_SMOKE], "A smouldering paper bin gives off no smoke.")

	air.temperature = T20C
	bin.smoulder()
	TEST_ASSERT(!bin.smoking, "A paper bin keeps smouldering in a cold room.")
	TEST_ASSERT_NULL(bin.particle_systems?[PS_SMOKE], "A paper bin keeps giving off smoke in a cold room.")
	TEST_ASSERT(!(bin in SSburnable.smouldering), "The burnable subsystem still holds a paper bin that stopped smouldering.")

// An item that burns or is destroyed while it smoulders stops doing so.
/datum/unit_test/fire/smouldering_item_gone/start()
	var/obj/item/weapon/paper_bin/burned = allocate(/obj/item/weapon/paper_bin, centre)
	var/obj/item/weapon/paper_bin/destroyed = allocate(/obj/item/weapon/paper_bin, centre)
	burned.fire_protection = 0
	var/datum/gas_mixture/air = centre.return_air()
	air.temperature = burned.autoignition_temperature - 10
	centre.autoignite()
	TEST_ASSERT(burned.smoking && destroyed.smoking, "Paper bins close to their autoignition temperature don't smoulder.")

	TEST_ASSERT(burned.ignite(), "A smouldering paper bin didn't catch fire.")
	qdel(destroyed)
	burned.smoulder()
	destroyed.smoulder()
	TEST_ASSERT(!burned.smoking, "A burning paper bin still smoulders.")
	TEST_ASSERT(!(burned in SSburnable.smouldering), "The burnable subsystem still holds a paper bin that burns.")
	TEST_ASSERT(!(destroyed in SSburnable.smouldering), "The burnable subsystem still holds a paper bin that was destroyed.")

// Anything in a hot zone can catch fire, whether it was made there or brought there.
/datum/unit_test/fire/autoignition/start()
	var/obj/item/stack/sheet/wood/planks = new(null, 10)
	allocated += planks
	planks.fire_protection = 0
	planks.forceMove(centre)
	var/datum/gas_mixture/air = centre.return_air()
	air.temperature = planks.autoignition_temperature + 50
	for(var/i in 1 to 40)
		centre.autoignite()
		if(planks.on_fire)
			return
	TEST_FAIL("Planks brought into a room hotter than their autoignition temperature never caught fire.")

// SSburnable holds on to the zones it works on, so a zone that is thrown away has to be taken off its list.
/datum/unit_test/fire/hot_zone_thrown_away/start()
	var/zone/hot = centre.zone
	TEST_ASSERT_NOTNULL(hot, "The test area is not in a zone.")
	hot.air.temperature = AUTOIGNITION_TRIGGER + 50
	hot.check_for_events()
	TEST_ASSERT(hot in burnable_zones_processing, "A hot zone is not processed by the burnable subsystem.")
	hot.rebuild()
	TEST_ASSERT(!(hot in burnable_zones_processing), "The burnable subsystem still holds a zone that was thrown away.")

///////////////////////////////////////////////
// Related machinery and settings
///////////////////////////////////////////////

// The air system lights the popper, so the popper may not make it wait.
/datum/unit_test/fire/popper_does_not_sleep/start()
	var/obj/machinery/firefoam_popper/popper = allocate(/obj/machinery/firefoam_popper, centre)
	popper.fire_protection = 0
	TEST_ASSERT(returns_at_once(popper, "ignite"), "A firefoam popper that caught fire made the air system wait.")
	TEST_ASSERT(popper.active, "A firefoam popper that caught fire did not go off.")

// An air alarm counts the fires in its area to tell whether to put them out.
/datum/unit_test/fire/area_counts_fires/start()
	var/area/A = get_area(centre)
	var/fires_before = A.active_fires
	var/obj/effect/fire/fire = centre.start_fire()
	TEST_ASSERT_EQUAL(A.active_fires, fires_before + 1, "Fires in an area where one was lit.")
	TEST_ASSERT_EQUAL(centre.start_fire(), fire, "A second fire was lit on the same turf.")
	TEST_ASSERT_EQUAL(A.active_fires, fires_before + 1, "Fires in an area where one was lit twice.")

	// Someone draws a new area over it on the blueprints
	var/area/other = new /area
	centre.set_area(other)
	TEST_ASSERT_EQUAL(A.active_fires, fires_before, "Fires in an area that lost the turf with the fire.")
	TEST_ASSERT_EQUAL(other.active_fires, 1, "Fires in an area that got the turf with the fire.")
	centre.set_area(A)
	qdel(fire)
	TEST_ASSERT_EQUAL(A.active_fires, fires_before, "Fires in an area where one went out.")
	TEST_ASSERT_EQUAL(other.active_fires, 0, "Fires in an area that the turf with the fire left again.")

// A popper with a scanner goes off for a fire, not for whatever else lies on the floor.
/datum/unit_test/fire/popper_scanner/start()
	var/obj/machinery/firefoam_popper/popper = allocate(/obj/machinery/firefoam_popper, centre)
	popper.scanning = TRUE
	popper.scan_range = 2
	allocate(/obj/effect/decal/cleanable/ash, get_step(centre, NORTH))
	returns_at_once(popper, "process")
	TEST_ASSERT(!popper.active, "A firefoam popper went off for a pile of ash.")
	allocate(/obj/effect/fire, get_step(centre, SOUTH))
	returns_at_once(popper, "process")
	TEST_ASSERT(popper.active, "A firefoam popper did not go off for a fire.")

// A fire setting changed while the game runs changes how fires burn.
/datum/unit_test/fire/settings/start()
	var/old_chance = zas_settings.Get(/datum/ZAS_Setting/fire_spread_rate)
	zas_settings.Set(/datum/ZAS_Setting/fire_spread_rate, old_chance + 1)
	var/new_chance = ZAS_fire_spread_chance
	zas_settings.Set(/datum/ZAS_Setting/fire_spread_rate, old_chance)
	TEST_ASSERT_EQUAL(new_chance, old_chance + 1, "Changing the fire spread rate had no effect.")
	TEST_ASSERT_EQUAL(ZAS_fire_spread_chance, old_chance, "Changing the fire spread rate back had no effect.")
