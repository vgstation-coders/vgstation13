// Written scanner encounters (see /datum/encounter_scenario).

// Every scenario's site loads into an encounter-sized space with a spawn point for each ghost it may take,
// and a beacon to call the pickup, so nobody is stranded.
// Hostile scenarios are paid through an encounter-only dynamic ruleset that costs threat; neutral ones cost none.
// The sites are loaded into a 60x60 vLevel of the test's own, with room for a site clear of its edges, which the
// 9x9 test area can't give them. The runner doesn't clean up outside the test area, so everything the sites
// spawn is allocated. The vLevel and the turfs the sites lay stay, like those the game makes: vLevels can't be given back.
/datum/unit_test/encounter_scenarios/start()
	var/datum/virtual_z/vz = map.addVLevel(60)
	for(var/scenario_type in subtypesof(/datum/encounter_scenario))
		var/datum/encounter_scenario/S = allocate(scenario_type)
		if(S.hostile)
			if(!ispath(S.ruleset_type, /datum/dynamic_ruleset/midround/encounter))
				TEST_FAIL("[scenario_type] is hostile, but its ruleset [S.ruleset_type] isn't an encounter ruleset.")
			else
				var/datum/dynamic_ruleset/midround/encounter/R = S.ruleset_type
				if(initial(R.weight))
					TEST_FAIL("[R] has a weight, so dynamic could draft it without an encounter.")
				if(initial(R.cost) <= 0)
					TEST_FAIL("[scenario_type] is hostile, but [R] costs no threat.")
		else if(S.ruleset_type)
			TEST_FAIL("[scenario_type] is neutral, but has a ruleset. Neutral encounters cost no threat.")

		if(!S.site_type)
			TEST_FAIL("[scenario_type] has no site.")
		else
			var/placed = S.place_site(vz, null)
			allocate_site(S.site)
			if(!placed)
				TEST_FAIL("[scenario_type]'s site didn't load.")
			else
				if(S.spawn_points.len < S.max_members)
					TEST_FAIL("[scenario_type]'s site has [S.spawn_points.len] spawn points for up to [S.max_members] ghosts.")
				var/found_beacon = FALSE
				for(var/obj/machinery/encounter_beacon/beacon in S.site.spawned_atoms)
					if(beacon.scenario == S)
						found_beacon = TRUE
				if(!found_beacon)
					TEST_FAIL("[scenario_type]'s site has no beacon to call the pickup.")

// Everything a site spawned is deleted when the test ends, and the site is forgotten.
/datum/unit_test/encounter_scenarios/proc/allocate_site(datum/map_element/site)
	if(!site)
		return
	map_elements -= site
	for(var/atom/movable/AM in site.spawned_atoms)
		if(!QDELETED(AM))
			allocated += AM

// Every distress call takes as many survivors, so their number can't tell the crew which variant they found.
/datum/unit_test/distress_call_variants/start()
	var/datum/encounter_scenario/distress_call/base = /datum/encounter_scenario/distress_call
	for(var/scenario_type in subtypesof(/datum/encounter_scenario/distress_call))
		var/datum/encounter_scenario/distress_call/S = scenario_type
		if(initial(S.max_members) != initial(base.max_members))
			TEST_FAIL("[scenario_type] takes up to [initial(S.max_members)] survivors, but the other distress calls take [initial(base.max_members)]. The crew could tell it apart.")

// The distress call's cargo case only opens for one of the wreck's survivors.
/datum/unit_test/encounter_cargo_case/start()
	var/datum/encounter_scenario/distress_call/human/S = allocate(/datum/encounter_scenario/distress_call/human)
	var/obj/item/weapon/storage/lockbox/encounter_cargo/case = allocate(/obj/item/weapon/storage/lockbox/encounter_cargo, run_loc_top_right)
	case.scenario = S
	var/mob/living/carbon/human/outsider = allocate(/mob/living/carbon/human, run_loc_top_right)
	var/mob/living/carbon/human/survivor = allocate(/mob/living/carbon/human, run_loc_top_right)
	S.members += survivor

	case.toggle(outsider)
	if(!case.locked)
		TEST_FAIL("Someone who isn't a survivor unlocked the cargo case.")
	case.toggle(survivor)
	if(case.locked)
		TEST_FAIL("A survivor couldn't unlock the cargo case.")
	if(!locate(/obj/item) in case)
		TEST_FAIL("The cargo case was empty.")

// Encounter rulesets stay out of dynamic's own midround pool, and a run that can't start gives its threat back.
/datum/unit_test/dynamic/encounter_rulesets/start()
	if(!..())
		return
	for(var/datum/dynamic_ruleset/DR in dynamic_mode.midround_rules)
		if(istype(DR, /datum/dynamic_ruleset/midround/encounter))
			TEST_FAIL("[DR.type] is in dynamic's midround pool, but only encounters may run it.")

	dynamic_mode.midround_threat_level = 100
	dynamic_mode.midround_threat = 100
	var/datum/dynamic_ruleset/midround/encounter/vox_raiders/rule = allocate(/datum/dynamic_ruleset/midround/encounter/vox_raiders)
	if(!encounter_ruleset_affordable(rule.type))
		TEST_FAIL("[rule.type] wasn't affordable with a full midround budget.")
	if(dynamic_mode.run_encounter_ruleset(rule))
		TEST_FAIL("[rule.type] ran with no encounter to run it for.")
	TEST_ASSERT_EQUAL(dynamic_mode.midround_threat, 100, "[rule.type] couldn't start, but didn't give back the midround threat it cost.")

	dynamic_mode.midround_threat = rule.cost - 1
	if(encounter_ruleset_affordable(rule.type))
		TEST_FAIL("[rule.type] was affordable with [dynamic_mode.midround_threat] midround threat left, but costs [rule.cost].")
