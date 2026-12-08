/datum/unit_test/xgm/start()
	var/datum/xgm_data/data = new

	ASSERT(data.gases.len)
	ASSERT(data.tile_overlay.len)
	ASSERT(data.reactions.len)

	// Empty and duplicate ids are rejected.
	var/datum/gas/empty_gas = new
	ASSERT(!data.add(empty_gas))
	qdel(empty_gas)

	var/datum/gas/duplicate_oxygen = new /datum/gas/oxygen
	ASSERT(!data.add(duplicate_oxygen))
	qdel(duplicate_oxygen)

	// Updating a gas must clear registry entries that no longer apply.
	var/datum/gas/test_gas = new
	test_gas.id = "test_gas"
	test_gas.name = "Test Gas"
	test_gas.flags = XGM_GAS_NOTEWORTHY
	test_gas.tile_overlay = list(/obj/effect/overlay/gas_overlay/plasma)
	test_gas.overlay_limit = 1

	ASSERT(data.add(test_gas))
	ASSERT(data.noteworthy_gases[test_gas.id])
	ASSERT(data.tile_overlay[test_gas.id])
	ASSERT(data.overlay_limit[test_gas.id])
	var/overlay_flag = data.overlay_flags[test_gas.id]
	ASSERT(overlay_flag)

	test_gas.flags = 0
	test_gas.tile_overlay = null
	test_gas.overlay_limit = null
	ASSERT(data.update(test_gas))
	ASSERT(data.gases[test_gas.id])
	ASSERT(!data.noteworthy_gases[test_gas.id])
	ASSERT(!data.tile_overlay[test_gas.id])
	ASSERT(!data.overlay_limit[test_gas.id])

	// A gas keeps its overlay bit, so making it visible again doesn't use up a new one.
	var/next_flag = data.next_overlay_flag
	test_gas.tile_overlay = list(/obj/effect/overlay/gas_overlay/plasma)
	test_gas.overlay_limit = 1
	ASSERT(data.update(test_gas))
	ASSERT(data.overlay_flags[test_gas.id] == overlay_flag)
	ASSERT(data.next_overlay_flag == next_flag)

	// Gases past XGM_MAX_GASES are refused.
	var/filler_number = 0
	while(data.gases.len < XGM_MAX_GASES)
		var/datum/gas/filler = new
		filler.id = "filler_gas_[++filler_number]"
		ASSERT(data.add(filler))
	var/datum/gas/extra_gas = new
	extra_gas.id = "extra_gas"
	ASSERT(!data.add(extra_gas))
	ASSERT(!data.update(extra_gas))
	ASSERT(!data.gases[extra_gas.id])

	// Even with every gas visible, each one gets its own bit within BYOND's 24.
	for(var/id in data.gases)
		var/datum/gas/G = data.gases[id]
		G.tile_overlay = list(/obj/effect/overlay/gas_overlay/plasma)
		G.overlay_limit = 1
		ASSERT(data.update(G))
	var/all_flags = 0
	for(var/id in data.overlay_flags)
		var/flag = data.overlay_flags[id]
		ASSERT(flag && !(all_flags & flag))
		all_flags |= flag
	ASSERT(all_flags == 16777215) //All 24 bits.

	qdel(extra_gas)
	qdel(test_gas)
	qdel(data)

/datum/unit_test/xgm_tile_graphic/start()
	var/zone/Z = new
	SSair.remove_zone(Z)
	Z.invalid = 1
	Z.air.volume = CELL_VOLUME
	Z.air.temperature = T20C
	Z.air.adjust_gas(GAS_PLASMA, 100)

	// A gas above its overlay limit sets its bit, and an unchanged mixture reports no change.
	var/plasma_flag = XGM.overlay_flags[GAS_PLASMA]
	ASSERT(Z.check_tile_graphic())
	ASSERT(Z.graphic == plasma_flag)
	ASSERT(!Z.check_tile_graphic())

	// A bit whose gas no longer has an overlay is dropped.
	Z.graphic |= (1 << 23)
	ASSERT(Z.check_tile_graphic())
	ASSERT(Z.graphic == plasma_flag)

	var/turf/simulated/T = locate(/turf/simulated) in block(run_loc_bottom_left, run_loc_top_right)
	if(!T)
		T = locate(/turf/simulated)
	ASSERT(T)
	T.update_graphic(Z.graphic)
	var/shown_count = 0
	for(var/obj/effect/overlay/gas_overlay/shown in T.vis_contents)
		ASSERT(shown in XGM.tile_overlay[GAS_PLASMA])
		shown_count++
	ASSERT(shown_count == 1)

	// Clearing removes every gas overlay, including ones the registry no longer lists.
	var/obj/effect/overlay/gas_overlay/orphan = new
	T.vis_contents += orphan
	T.update_graphic()
	ASSERT(!(locate(/obj/effect/overlay/gas_overlay) in T.vis_contents))

	T.update_graphic(T.zone?.graphic)
	qdel(orphan)
	qdel(Z.air)

/datum/unit_test/xgm_reaction_scaling/start()
	var/datum/gas_mixture/mixture = new
	mixture.gas[GAS_OXYGEN] = 100
	mixture.gas[GAS_NITROGEN] = 100

	var/datum/gas_reaction/oxygen_a = new
	var/datum/gas_reaction/oxygen_b = new
	var/datum/gas_reaction/nitrogen = new
	var/list/reaction_to_requested = list()
	reaction_to_requested[oxygen_a] = list()
	reaction_to_requested[oxygen_b] = list()
	reaction_to_requested[nitrogen] = list()
	reaction_to_requested[oxygen_a][GAS_OXYGEN] = 80
	reaction_to_requested[oxygen_b][GAS_OXYGEN] = 80
	reaction_to_requested[nitrogen][GAS_NITROGEN] = 10

	mixture.scale_reaction_requests(reaction_to_requested, list(oxygen_a, oxygen_b, nitrogen))

	ASSERT(reaction_to_requested[oxygen_a][GAS_OXYGEN] == 50)
	ASSERT(reaction_to_requested[oxygen_b][GAS_OXYGEN] == 50)
	ASSERT(reaction_to_requested[nitrogen][GAS_NITROGEN] == 10)

	qdel(oxygen_a)
	qdel(oxygen_b)
	qdel(nitrogen)
	qdel(mixture)

// Temperature-gated reactions must start even when the temperature is written directly, as heat exchangers and canned heat do.
/datum/unit_test/xgm_reaction_direct_temperature/start()
	var/datum/gas_mixture/mixture = new
	mixture.temperature = T20C
	mixture.adjust_gas(GAS_SLEEPING, 100)
	ASSERT(!mixture.reaction_tick())

	mixture.temperature = 1000
	ASSERT(mixture.reaction_tick())
	ASSERT(mixture[GAS_SLEEPING] < 100)

	qdel(mixture)
