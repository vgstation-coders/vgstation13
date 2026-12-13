// Space vaults sit on the station's vLevels, which never pause, so SSmob skips the mobs inside a vault itself while no player is near.
/datum/unit_test/vault_mob_pausing/start()
	if(clients.len)
		return // A living player could be standing near the test vault

	// Away from the map's edge, where space would carry the mobs off to another z-level
	var/turf/vault_turf = locate(round(world.maxx / 2), round(world.maxy / 2), run_loc_bottom_left.z)
	var/turf/far_turf = locate(vault_turf.x + 10, vault_turf.y, vault_turf.z)

	var/datum/map_element/vault/V = new
	V.pause_bounds = list(vault_turf.x - 1, vault_turf.y - 1, vault_turf.x + 1, vault_turf.y + 1, vault_turf.z)
	var/datum/map_element/vault/unbounded = new // Like a vault on a vLevel that pauses itself

	var/mob/living/inside = new /mob/living/simple_animal/mouse(vault_turf)
	var/mob/living/outside = new /mob/living/simple_animal/mouse(far_turf)

	var/list/old_bounds = SSmob.idle_vault_bounds
	existing_vaults += V
	existing_vaults += unbounded
	SSmob.idle_vault_bounds = SSmob.get_idle_vault_bounds()

	if(inside.loc != vault_turf)
		fail("The test mouse didn't stay where it was placed, at [vault_turf.x],[vault_turf.y],[vault_turf.z]")
	var/list/on_z = SSmob.idle_vault_bounds && SSmob.idle_vault_bounds[vault_turf.z]
	if(!on_z || !(V.pause_bounds in on_z))
		fail("A vault with no player near it isn't idle")
	else
		if(!SSmob.in_idle_vault(inside))
			fail("A mob inside an idle vault isn't paused")
		if(SSmob.in_idle_vault(outside))
			fail("A mob outside every vault is paused")

	// The footprint takes in movables as well as turfs, since the map loader spawns no turf under things out on space tiles.
	// Areas, which have no single location, and the nulls the map loader leaves for base turfs are left out.
	var/turf/corner = locate(vault_turf.x - 1, vault_turf.y - 1, vault_turf.z)
	V.location = corner
	var/list/footprint = V.get_footprint(list(corner, vault_turf, outside, get_area(far_turf), null))
	var/expected = "[corner.x],[corner.y],[far_turf.x],[vault_turf.y],[vault_turf.z]"
	if(!footprint || jointext(footprint, ",") != expected)
		fail("A vault's footprint is [footprint ? jointext(footprint, ",") : "null"] instead of [expected]")

	existing_vaults -= V
	existing_vaults -= unbounded
	SSmob.idle_vault_bounds = old_bounds
	qdel(inside)
	qdel(outside)
