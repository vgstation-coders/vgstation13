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
