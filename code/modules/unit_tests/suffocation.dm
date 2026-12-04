// Monkeys (and the other carbon status blocks) reached exactly the configured
// death threshold from oxy damage and stayed unconscious because the check used
// `<` instead of `<=`. A monkey at 200 oxy damage has 100 - 200 = -100 health,
// the default threshold, and must die like a human does.

/datum/unit_test/monkey_oxy_death/start()
	var/turf/T = locate(100, 100, 1)
	if(!T)
		return fail("no test turf at 100,100")
	var/mob/living/carbon/monkey/M = new(T)
	if(!M)
		return fail("could not create a monkey")
	M.adjustOxyLoss(200)
	if(M.getOxyLoss() != 200)
		var/oxy = M.getOxyLoss()
		qdel(M)
		return fail("the monkey oxy loss did not reach the cap (got [oxy])")
	M.handle_regular_status_updates()
	var/failure = null
	if(M.stat != DEAD)
		failure = "a monkey at exactly [config.health_threshold_dead] health stayed [M.stat == UNCONSCIOUS ? "unconscious" : "alive"]"
	qdel(M)
	if(failure)
		fail(failure)
