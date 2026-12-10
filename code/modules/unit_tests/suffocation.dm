// Suffocation alone must be able to kill. Oxy damage is capped at 2 * maxHealth,
// so a 100 hp mob bottoms out at exactly the default death threshold of -100
// (and a 25 hp larva at exactly its own -25): a strict `<` there leaves it
// unconscious forever.
/datum/unit_test/suffocation_kills/start()
	var/turf/centre = locate(100, 100, 1)
	var/list/paths = list(/mob/living/carbon/human, /mob/living/carbon/monkey, /mob/living/carbon/alien/humanoid/drone, /mob/living/carbon/alien/larva)
	for(var/path in paths)
		var/mob/living/carbon/M = allocate(path, centre)
		M.adjustOxyLoss(M.maxHealth * 10)
		M:handle_regular_status_updates()
		if(M.stat != DEAD)
			TEST_FAIL("[path] survived suffocation at [M.health] health")
