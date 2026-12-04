/datum/unit_test/xgm/start()
	var/datum/xgm_data/data = new

	ASSERT(data.gases.len)
	ASSERT(data.overlay_flags.len)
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
	ASSERT(data.overlay_flags[test_gas.id])
	var/overlay_flag = data.overlay_flags[test_gas.id]

	test_gas.flags = 0
	test_gas.tile_overlay = null
	test_gas.overlay_limit = null
	ASSERT(data.update(test_gas))
	ASSERT(data.gases[test_gas.id])
	ASSERT(!data.noteworthy_gases[test_gas.id])
	ASSERT(!data.tile_overlay[test_gas.id])
	ASSERT(!data.overlay_limit[test_gas.id])
	ASSERT(!data.overlay_flags[test_gas.id])

	// Re-adding an overlay must allocate a new flag instead of reusing stale bits.
	test_gas.flags = XGM_GAS_NOTEWORTHY
	test_gas.tile_overlay = list(/obj/effect/overlay/gas_overlay/plasma)
	test_gas.overlay_limit = 1
	ASSERT(data.update(test_gas))
	ASSERT(data.overlay_flags[test_gas.id] != overlay_flag)

	qdel(test_gas)
	qdel(data)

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
