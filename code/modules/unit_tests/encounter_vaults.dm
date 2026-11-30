// Scanner encounters are standalone vlevels with no /area/random_vault, so vaults that need one
// (like the keycard vault, which scatters its keycards into it) must never be picked for them.
/datum/unit_test/encounter_vaults/start()
	var/list/pool = SSmapping.get_encounter_vaults()
	if(!pool.len)
		return // This map doesn't spawn any vaults, nothing to check
	for(var/datum/map_element/vault/V in pool)
		if(!V.encounter_eligible)
			fail("[V.type] is in the scanner encounter vault pool despite encounter_eligible being FALSE")
		if(istype(V, /datum/map_element/vault/keycards))
			fail("[V.type] is in the scanner encounter vault pool, but its keycards can't spawn outside /area/random_vault")
