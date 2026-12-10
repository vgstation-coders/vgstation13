/datum/unit_test/xgm/start()
	var/datum/xgm_data/data = allocate(/datum/xgm_data)

	TEST_ASSERT(data.gases.len, "the gas registry found no gases")
	TEST_ASSERT(data.tile_overlay.len, "the gas registry found no gas overlays")
	TEST_ASSERT(data.reactions.len, "the gas registry found no reactions")

	// Empty and duplicate ids are rejected.
	var/datum/gas/empty_gas = allocate(/datum/gas)
	TEST_ASSERT(!data.add(empty_gas), "a gas without an id was registered")

	var/datum/gas/duplicate_oxygen = allocate(/datum/gas/oxygen)
	TEST_ASSERT(!data.add(duplicate_oxygen), "a second oxygen was registered")

	// Updating a gas must clear registry entries that no longer apply.
	var/datum/gas/test_gas = allocate(/datum/gas)
	test_gas.id = "test_gas"
	test_gas.name = "Test Gas"
	test_gas.flags = XGM_GAS_NOTEWORTHY
	test_gas.tile_overlay = list(/obj/effect/overlay/gas_overlay/plasma)
	test_gas.overlay_limit = 1

	TEST_ASSERT(data.add(test_gas), "a new gas was not registered")
	TEST_ASSERT(data.noteworthy_gases[test_gas.id], "a noteworthy gas is not listed as noteworthy")
	TEST_ASSERT(data.tile_overlay[test_gas.id], "a gas with an overlay has no registered overlay")
	TEST_ASSERT(data.overlay_limit[test_gas.id], "a gas with an overlay has no registered overlay limit")
	var/overlay_flag = data.overlay_flags[test_gas.id]
	TEST_ASSERT(overlay_flag, "a gas with an overlay has no overlay bit")

	test_gas.flags = 0
	test_gas.tile_overlay = null
	test_gas.overlay_limit = null
	TEST_ASSERT(data.update(test_gas), "updating a registered gas failed")
	TEST_ASSERT(data.gases[test_gas.id], "updating a gas unregistered it")
	TEST_ASSERT(!data.noteworthy_gases[test_gas.id], "a gas is still noteworthy after losing the flag")
	TEST_ASSERT(!data.tile_overlay[test_gas.id], "a gas kept its overlay after losing it")
	TEST_ASSERT(!data.overlay_limit[test_gas.id], "a gas kept its overlay limit after losing its overlay")

	// A gas keeps its overlay bit, so making it visible again doesn't use up a new one.
	var/next_flag = data.next_overlay_flag
	test_gas.tile_overlay = list(/obj/effect/overlay/gas_overlay/plasma)
	test_gas.overlay_limit = 1
	TEST_ASSERT(data.update(test_gas), "updating a registered gas failed")
	TEST_ASSERT_EQUAL(data.overlay_flags[test_gas.id], overlay_flag, "A gas that got its overlay back got a different overlay bit.")
	TEST_ASSERT_EQUAL(data.next_overlay_flag, next_flag, "A gas that got its overlay back used up a new overlay bit.")

	// Gases past XGM_MAX_GASES are refused.
	var/filler_number = 0
	while(data.gases.len < XGM_MAX_GASES)
		var/datum/gas/filler = allocate(/datum/gas)
		filler.id = "filler_gas_[++filler_number]"
		TEST_ASSERT(data.add(filler), "[filler.id] was refused before reaching XGM_MAX_GASES")
	var/datum/gas/extra_gas = allocate(/datum/gas)
	extra_gas.id = "extra_gas"
	TEST_ASSERT(!data.add(extra_gas), "a gas past XGM_MAX_GASES was added")
	TEST_ASSERT(!data.update(extra_gas), "a gas past XGM_MAX_GASES was added through update()")
	TEST_ASSERT(!data.gases[extra_gas.id], "a gas past XGM_MAX_GASES is registered")

	// Even with every gas visible, each one gets its own bit within BYOND's 24.
	for(var/id in data.gases)
		var/datum/gas/G = data.gases[id]
		G.tile_overlay = list(/obj/effect/overlay/gas_overlay/plasma)
		G.overlay_limit = 1
		TEST_ASSERT(data.update(G), "could not give [id] an overlay")
	var/all_flags = 0
	for(var/id in data.overlay_flags)
		var/flag = data.overlay_flags[id]
		TEST_ASSERT(flag && !(all_flags & flag), "[id] has no overlay bit of its own")
		all_flags |= flag
	TEST_ASSERT_EQUAL(all_flags, 16777215, "Every gas being visible did not use exactly the 24 overlay bits.")

/datum/unit_test/xgm_tile_graphic/start()
	var/zone/Z = new
	SSair.remove_zone(Z)
	Z.invalid = 1
	allocated += Z.air
	Z.air.volume = CELL_VOLUME
	Z.air.temperature = T20C
	Z.air.adjust_gas(GAS_PLASMA, 100)

	// A gas above its overlay limit sets its bit, and an unchanged mixture reports no change.
	var/plasma_flag = XGM.overlay_flags[GAS_PLASMA]
	TEST_ASSERT(Z.check_tile_graphic(), "plasma above its overlay limit reported no graphic change")
	TEST_ASSERT_EQUAL(Z.graphic, plasma_flag, "The zone's graphic is not plasma's overlay bit.")
	TEST_ASSERT(!Z.check_tile_graphic(), "an unchanged mixture reported a graphic change")

	// A bit whose gas no longer has an overlay is dropped.
	Z.graphic |= (1 << 23)
	TEST_ASSERT(Z.check_tile_graphic(), "a stray overlay bit reported no graphic change")
	TEST_ASSERT_EQUAL(Z.graphic, plasma_flag, "A stray overlay bit was not dropped.")

	var/turf/simulated/T = locate(/turf/simulated) in block(run_loc_bottom_left, run_loc_top_right)
	if(!T)
		T = locate(/turf/simulated)
	TEST_ASSERT_NOTNULL(T, "found no simulated turf to draw on")

	// From here on T shows test overlays: check without returning, so it is always put back.
	T.update_graphic(Z.graphic)
	var/shown_count = 0
	for(var/obj/effect/overlay/gas_overlay/shown in T.vis_contents)
		if(!(shown in XGM.tile_overlay[GAS_PLASMA]))
			TEST_FAIL("[T] shows [shown], which is not a plasma overlay.")
		shown_count++
	if(shown_count != 1)
		TEST_FAIL("[T] shows [shown_count] gas overlays instead of one.")

	// Clearing removes every gas overlay, including ones the registry no longer lists.
	var/obj/effect/overlay/gas_overlay/orphan = allocate(/obj/effect/overlay/gas_overlay, null)
	T.vis_contents += orphan
	T.update_graphic()
	if(locate(/obj/effect/overlay/gas_overlay) in T.vis_contents)
		TEST_FAIL("Clearing [T]'s gas graphic left a gas overlay behind.")

	T.vis_contents -= orphan
	T.update_graphic(T.zone?.graphic)

/datum/unit_test/xgm_reaction_scaling/start()
	var/datum/gas_mixture/mixture = allocate(/datum/gas_mixture)
	mixture.gas[GAS_OXYGEN] = 100
	mixture.gas[GAS_NITROGEN] = 100

	var/datum/gas_reaction/oxygen_a = allocate(/datum/gas_reaction)
	var/datum/gas_reaction/oxygen_b = allocate(/datum/gas_reaction)
	var/datum/gas_reaction/nitrogen = allocate(/datum/gas_reaction)
	var/list/reaction_to_requested = list()
	reaction_to_requested[oxygen_a] = list()
	reaction_to_requested[oxygen_b] = list()
	reaction_to_requested[nitrogen] = list()
	reaction_to_requested[oxygen_a][GAS_OXYGEN] = 80
	reaction_to_requested[oxygen_b][GAS_OXYGEN] = 80
	reaction_to_requested[nitrogen][GAS_NITROGEN] = 10

	mixture.scale_reaction_requests(reaction_to_requested, list(oxygen_a, oxygen_b, nitrogen))

	TEST_ASSERT_EQUAL(reaction_to_requested[oxygen_a][GAS_OXYGEN], 50, "Two reactions asking for 80 of 100 oxygen were not scaled to 50 each.")
	TEST_ASSERT_EQUAL(reaction_to_requested[oxygen_b][GAS_OXYGEN], 50, "Two reactions asking for 80 of 100 oxygen were not scaled to 50 each.")
	TEST_ASSERT_EQUAL(reaction_to_requested[nitrogen][GAS_NITROGEN], 10, "A reaction asking for less nitrogen than there is was scaled down.")

// Temperature-gated reactions must start even when the temperature is written directly, as heat exchangers and canned heat do.
/datum/unit_test/xgm_reaction_direct_temperature/start()
	var/datum/gas_mixture/mixture = allocate(/datum/gas_mixture)
	mixture.temperature = T20C
	mixture.adjust_gas(GAS_SLEEPING, 100)
	TEST_ASSERT(!mixture.reaction_tick(), "sleeping agent reacted at room temperature")

	mixture.temperature = 1000
	TEST_ASSERT(mixture.reaction_tick(), "sleeping agent heated to 1000 K by a direct write did not react")
	TEST_ASSERT(mixture[GAS_SLEEPING] < 100, "the sleeping agent reaction used up no sleeping agent")
