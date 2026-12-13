// Space vaults sit on the station's vLevels, which never pause, so SSmob skips the mobs inside a vault itself while no player is near.
/datum/unit_test/vault_mob_pausing
	// The test vaults and SSmob's idle vaults from before the test, put back by Destroy() even if the test runtimes,
	// so a test vault can't go on pausing mobs in the test area
	var/list/added_vaults
	var/list/old_bounds

/datum/unit_test/vault_mob_pausing/Destroy()
	if(added_vaults)
		existing_vaults -= added_vaults
		SSmob.idle_vault_bounds = old_bounds
	added_vaults = null
	old_bounds = null
	return ..()

/datum/unit_test/vault_mob_pausing/start()
	if(clients.len)
		return // A living player could be standing near the test vault

	// The test vault is the 3x3 block in the middle of the test area, and far_turf is outside it, on the area's east edge.
	// Only coordinates are checked, and the mice don't move while the test runs.
	var/turf/vault_turf = get_test_centre()
	var/turf/far_turf = get_test_turf(8, 4)

	var/datum/map_element/vault/V = new
	V.pause_bounds = list(vault_turf.x - 1, vault_turf.y - 1, vault_turf.x + 1, vault_turf.y + 1, vault_turf.z)
	var/datum/map_element/vault/unbounded = new // Like a vault on a vLevel that pauses itself

	var/mob/living/inside = allocate(/mob/living/simple_animal/mouse, vault_turf)
	var/mob/living/outside = allocate(/mob/living/simple_animal/mouse, far_turf)

	old_bounds = SSmob.idle_vault_bounds
	added_vaults = list(V, unbounded)
	existing_vaults += added_vaults
	SSmob.idle_vault_bounds = SSmob.get_idle_vault_bounds()

	if(inside.loc != vault_turf)
		TEST_FAIL("The test mouse didn't stay where it was placed, at [vault_turf.x],[vault_turf.y],[vault_turf.z]")
	var/list/on_z = SSmob.idle_vault_bounds && SSmob.idle_vault_bounds[vault_turf.z]
	if(!on_z || !(V.pause_bounds in on_z))
		TEST_FAIL("A vault with no player near it isn't idle")
	else
		if(!SSmob.in_idle_vault(inside))
			TEST_FAIL("A mob inside an idle vault isn't paused")
		if(SSmob.in_idle_vault(outside))
			TEST_FAIL("A mob outside every vault is paused")

	// The footprint takes in movables as well as turfs, since the map loader spawns no turf under things out on space tiles.
	// Areas, which have no single location, and the nulls the map loader leaves for base turfs are left out.
	var/turf/corner = locate(vault_turf.x - 1, vault_turf.y - 1, vault_turf.z)
	V.location = corner
	var/list/footprint = V.get_footprint(list(corner, vault_turf, outside, get_area(far_turf), null))
	var/expected = "[corner.x],[corner.y],[far_turf.x],[vault_turf.y],[vault_turf.z]"
	if(!footprint || jointext(footprint, ",") != expected)
		TEST_FAIL("A vault's footprint is [footprint ? jointext(footprint, ",") : "null"] instead of [expected]")
