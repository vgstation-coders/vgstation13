// Scanner encounters are standalone vlevels with no /area/random_vault, so vaults that need one
// (like the keycard vault, which scatters its keycards into it) must never be picked for them.
/datum/unit_test/encounter_vaults/start()
	// Checked on the types, so it holds whichever map the vaults are filtered for
	for(var/path in typesof(/datum/map_element/vault/keycards))
		var/datum/map_element/vault/keycards/K = path
		if(initial(K.encounter_eligible))
			TEST_FAIL("[path] is encounter_eligible, but its keycards can't spawn outside /area/random_vault")

	// A vault that may only spawn once must leave the pool once it exists
	var/list/pool = SSmapping.get_encounter_vaults()
	var/datum/map_element/vault/sample
	for(var/datum/map_element/vault/V in pool)
		if(V.only_spawn_once)
			sample = V
			break
	if(!sample)
		return // This map has no such vault in the pool, nothing more to check
	existing_vaults += sample
	pool = SSmapping.get_encounter_vaults()
	existing_vaults -= sample
	for(var/datum/map_element/vault/V in pool)
		if(V.type == sample.type)
			TEST_FAIL("[sample.type] already exists, but is still in the scanner encounter vault pool")
			break
