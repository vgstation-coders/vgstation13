// Written scanner encounters (see /datum/encounter_scenario).

// Every scenario's site loads into an encounter-sized space with a spawn point for each ghost it may take,
// and a beacon to call the pickup, so nobody is stranded.
// Hostile scenarios are paid through an encounter-only dynamic ruleset that costs threat; neutral ones cost none.
/datum/unit_test/encounter_scenarios/start()
	var/datum/virtual_z/vz = map.addVLevel(60)
	for(var/scenario_type in subtypesof(/datum/encounter_scenario))
		var/datum/encounter_scenario/S = new scenario_type
		if(S.hostile)
			if(!ispath(S.ruleset_type, /datum/dynamic_ruleset/midround/encounter))
				fail("[scenario_type] is hostile, but its ruleset [S.ruleset_type] isn't an encounter ruleset.")
			else
				var/datum/dynamic_ruleset/midround/encounter/R = S.ruleset_type
				if(initial(R.weight))
					fail("[R] has a weight, so dynamic could draft it without an encounter.")
				if(initial(R.cost) <= 0)
					fail("[scenario_type] is hostile, but [R] costs no threat.")
		else if(S.ruleset_type)
			fail("[scenario_type] is neutral, but has a ruleset. Neutral encounters cost no threat.")

		if(!S.site_type)
			fail("[scenario_type] has no site.")
		else if(!S.place_site(vz, null))
			fail("[scenario_type]'s site didn't load.")
		else
			if(S.spawn_points.len < S.max_members)
				fail("[scenario_type]'s site has [S.spawn_points.len] spawn points for up to [S.max_members] ghosts.")
			var/found_beacon = FALSE
			for(var/obj/machinery/encounter_beacon/beacon in S.site.spawned_atoms)
				if(beacon.scenario == S)
					found_beacon = TRUE
			if(!found_beacon)
				fail("[scenario_type]'s site has no beacon to call the pickup.")
		qdel(S)

// The distress call's cargo case only opens for one of the wreck's survivors.
/datum/unit_test/encounter_cargo_case/start()
	var/datum/encounter_scenario/distress_call/human/S = new
	var/obj/item/weapon/storage/lockbox/encounter_cargo/case = new(run_loc_top_right)
	case.scenario = S
	var/mob/living/carbon/human/outsider = new(run_loc_top_right)
	var/mob/living/carbon/human/survivor = new(run_loc_top_right)
	S.members += survivor

	case.toggle(outsider)
	if(!case.locked)
		fail("Someone who isn't a survivor unlocked the cargo case.")
	case.toggle(survivor)
	if(case.locked)
		fail("A survivor off the wreck couldn't unlock the cargo case.")
	if(!locate(/obj/item) in case)
		fail("The cargo case was empty.")

	qdel(case)
	qdel(outsider)
	qdel(survivor)
	qdel(S)

// Encounter rulesets stay out of dynamic's own midround pool, and a run that can't start gives its threat back.
/datum/unit_test/dynamic/encounter_rulesets/start()
	..()
	for(var/datum/dynamic_ruleset/DR in dynamic_mode.midround_rules)
		if(istype(DR, /datum/dynamic_ruleset/midround/encounter))
			fail("[DR.type] is in dynamic's midround pool, but only encounters may run it.")

	dynamic_mode.midround_threat_level = 100
	dynamic_mode.midround_threat = 100
	var/datum/dynamic_ruleset/midround/encounter/vox_raiders/rule = new
	if(!encounter_ruleset_affordable(rule.type))
		fail("[rule.type] wasn't affordable with a full midround budget.")
	if(dynamic_mode.run_encounter_ruleset(rule))
		fail("[rule.type] ran with no encounter to run it for.")
	assert_eq(dynamic_mode.midround_threat, 100)

	dynamic_mode.midround_threat = rule.cost - 1
	if(encounter_ruleset_affordable(rule.type))
		fail("[rule.type] was affordable with [dynamic_mode.midround_threat] midround threat left, but costs [rule.cost].")
