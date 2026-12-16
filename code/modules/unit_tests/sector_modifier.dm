//Used only by these tests, so they run on any map. It never rolls.
/datum/sector_modifier/unit_test
	name = "Unit Test Sector"
	desc = "Only used by unit tests."
	roll_weight = 0
	event_weights = list(/datum/event/money_lotto = 2)
	planet_weights = list(/datum/planet_type/desert = 3)
	ruleset_weights = list(/datum/role/vox_raider = 4)
	scenario_weights = list(/datum/encounter_scenario/distress_call/vox_raiders = 3)
	scan_time_multiplier = 1.5
	encounter_chance_bonus = 15
	solar_output_multiplier = 2

//Saves the round's modifier and puts it back afterwards
/datum/unit_test/sector_modifier
	var/datum/sector_modifier/old_modifier

/datum/unit_test/sector_modifier/New()
	..()
	old_modifier = sector_modifier

/datum/unit_test/sector_modifier/Destroy()
	sector_modifier = old_modifier
	..()

/datum/unit_test/sector_modifier/proc/check_close(var/got, var/expected, var/what)
	if(abs(got - expected) > 0.001)
		TEST_FAIL("[what]: expected [expected], got [got]")

//A map that uses modifiers rolled one, every modifier has text, and each event and planet weight it lists applies
/datum/unit_test/sector_modifier/start()
	if(map.has_sector_modifier && !sector_modifier)
		TEST_FAIL("[map.nameLong] uses sector modifiers, but none was rolled.")

	for(var/modifier_type in subtypesof(/datum/sector_modifier))
		var/datum/sector_modifier/SM = new modifier_type
		if(!SM.name || !SM.desc)
			TEST_FAIL("[modifier_type] needs a name and a desc.")
		var/report = SM.get_report_text()
		if(!findtext(report, SM.name) || !findtext(report, SM.desc))
			TEST_FAIL("[modifier_type]'s status summary section leaves out its name or desc.")
		for(var/event_type in SM.event_weights)
			if(!ispath(event_type, /datum/event))
				TEST_FAIL("[modifier_type] weights [event_type], which isn't an event.")
				continue
			var/datum/event/E = new event_type(FALSE)
			check_close(SM.event_weight(E), SM.event_weights[event_type], "[modifier_type] weight for [event_type]")
		for(var/planet_type in SM.planet_weights)
			if(!ispath(planet_type, /datum/planet_type))
				TEST_FAIL("[modifier_type] weights [planet_type], which isn't a planet type.")
				continue
			check_close(SM.planet_weight(planet_type), SM.planet_weights[planet_type], "[modifier_type] weight for [planet_type]")
		for(var/weighted_type in SM.ruleset_weights)
			if(!ispath(weighted_type, /datum/dynamic_ruleset) && !ispath(weighted_type, /datum/role))
				TEST_FAIL("[modifier_type] weights [weighted_type], which isn't a dynamic ruleset or a role.")
		for(var/scenario_type in SM.scenario_weights)
			if(!ispath(scenario_type, /datum/encounter_scenario))
				TEST_FAIL("[modifier_type] weights [scenario_type], which isn't an encounter scenario.")
				continue
			var/datum/encounter_scenario/S = new scenario_type
			check_close(SM.scenario_weight(S), SM.scenario_weights[scenario_type], "[modifier_type] weight for [scenario_type]")
			qdel(S)

//The event draw scales the events the modifier names, and only those
/datum/unit_test/sector_modifier/events/start()
	var/datum/event/weighted = new /datum/event/money_lotto(FALSE)
	var/datum/event/unweighted = new /datum/event/grid_check(FALSE)
	var/list/active_with_role = number_active_with_role()

	sector_modifier = null
	var/weighted_base = weighted.get_draw_weight(active_with_role)
	var/unweighted_base = unweighted.get_draw_weight(active_with_role)
	if(!weighted_base)
		TEST_FAIL("money_lotto has no weight to scale; pick another event for this test.")

	sector_modifier = new /datum/sector_modifier/unit_test
	check_close(weighted.get_draw_weight(active_with_role), weighted_base * 2, "money_lotto draw weight")
	check_close(unweighted.get_draw_weight(active_with_role), unweighted_base, "grid_check draw weight")

//Planet types are picked evenly, except the ones the modifier names
/datum/unit_test/sector_modifier/planets/start()
	sector_modifier = null
	var/list/weights = SSmapping.get_planet_type_weights()
	for(var/planet_type in SSmapping.planet_types)
		check_close(weights[planet_type], 1, "unmodified weight for [planet_type]")

	sector_modifier = new /datum/sector_modifier/unit_test
	weights = SSmapping.get_planet_type_weights()
	for(var/planet_type in SSmapping.planet_types)
		check_close(weights[planet_type], planet_type == /datum/planet_type/desert ? 3 : 1, "modified weight for [planet_type]")
	if(!(SSmapping.pick_planet_type() in SSmapping.planet_types))
		TEST_FAIL("pick_planet_type() picked something that isn't a planet type.")

//Each modifier scales the dynamic rulesets it names, and only those
//Swaps in its own dynamic gamemode and puts the round's back afterwards
/datum/unit_test/sector_modifier/rulesets
	var/datum/gamemode/old_mode
	var/swapped_mode = FALSE

/datum/unit_test/sector_modifier/rulesets/Destroy()
	if(swapped_mode)
		ticker.mode = old_mode
	..()

/datum/unit_test/sector_modifier/rulesets/start()
	old_mode = ticker.mode
	var/datum/gamemode/dynamic/D = new
	ticker.mode = D
	swapped_mode = TRUE
	D.can_start() //Builds the ruleset lists
	var/list/rules = D.roundstart_rules + D.latejoin_rules + D.midround_rules

	for(var/modifier_type in subtypesof(/datum/sector_modifier))
		var/datum/sector_modifier/SM = new modifier_type
		if(!SM.ruleset_weights.len)
			continue
		var/list/matched = list()
		for(var/datum/dynamic_ruleset/DR in rules)
			var/expected = 1
			for(var/weighted_type in SM.ruleset_weights)
				if(istype(DR, weighted_type) || ispath(DR.role_category, weighted_type))
					expected *= SM.ruleset_weights[weighted_type]
					matched |= weighted_type
			sector_modifier = null
			var/base_weight = DR.get_weight()
			sector_modifier = SM
			check_close(DR.get_weight(), base_weight * expected, "[modifier_type] weight for [DR.name]")
		for(var/weighted_type in SM.ruleset_weights)
			if(!(weighted_type in matched))
				TEST_FAIL("[modifier_type] weights [weighted_type], but no ruleset matches it.")

//Encounter scenarios are picked by their weights, except the ones the modifier names
/datum/unit_test/sector_modifier/scenarios/start()
	var/datum/sector_modifier/unit_test/SM = new
	var/datum/encounter_scenario/raiders = new /datum/encounter_scenario/distress_call/vox_raiders
	var/datum/encounter_scenario/survivors = new /datum/encounter_scenario/distress_call/human
	check_close(SM.scenario_weight(raiders), 3, "Weight for the Vox raiders' distress call")
	check_close(SM.scenario_weight(survivors), 1, "Weight for the survivors' distress call")
	qdel(raiders)
	qdel(survivors)

//Scans take longer and find more encounters
/datum/unit_test/sector_modifier/scanner/start()
	var/obj/machinery/planet_scanner/S = EASY_ALLOCATE()

	sector_modifier = null
	S.calculate_required_energy()
	var/base_energy = S.required_scan_energy
	check_close(S.get_encounter_chance(20), 20, "unmodified encounter chance")

	sector_modifier = new /datum/sector_modifier/unit_test
	S.calculate_required_energy()
	check_close(S.required_scan_energy, round(base_energy * 1.5), "required scan energy")
	check_close(S.get_encounter_chance(20), 35, "encounter chance")
	check_close(S.get_encounter_chance(95), 100, "capped encounter chance")

//Solar panels and the Odyssey's roll-out solar arrays produce more
/datum/unit_test/sector_modifier/solar/start()
	var/obj/machinery/power/solar/panel/P = EASY_ALLOCATE()
	P.sunfrac = 1
	P.health = P.maxHealth

	sector_modifier = null
	var/base_output = P.get_power_output()
	if(!base_output)
		TEST_FAIL("A fully lit panel produced no power.")

	sector_modifier = new /datum/sector_modifier/unit_test
	check_close(P.get_power_output(), base_output * 2, "solar output")

	var/obj/machinery/power/rosa/R = EASY_ALLOCATE()
	sector_modifier = null
	var/base_rosa_output = R.get_panel_output()
	if(!base_rosa_output)
		TEST_FAIL("A roll-out solar array panel produced no power.")

	sector_modifier = new /datum/sector_modifier/unit_test
	check_close(R.get_panel_output(), base_rosa_output * 2, "roll-out solar array output")
