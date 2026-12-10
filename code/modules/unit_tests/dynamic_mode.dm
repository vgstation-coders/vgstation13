/datum/unit_test/dynamic
	var/datum/gamemode/dynamic/dynamic_mode
	var/datum/dynamic_ruleset/ruleset
	var/ruletype

// Sets up a dynamic round. Subtypes call this first and stop if it returns FALSE.
/datum/unit_test/dynamic/start()
	ticker.mode = new /datum/gamemode/dynamic
	dynamic_mode = ticker.mode
	if(ruletype)
		ruleset = new ruletype
	TEST_ASSERT(dynamic_mode.can_start(), "dynamic can't start")
	TEST_ASSERT(dynamic_mode.Setup(), "dynamic failed to set up")
	TEST_ASSERT(dynamic_mode.roundstart_rules.len, "dynamic has no roundstart rules")
	TEST_ASSERT(dynamic_mode.midround_rules.len, "dynamic has no midround rules")
	TEST_ASSERT(dynamic_mode.latejoin_rules.len, "dynamic has no latejoin rules")
	return TRUE

/datum/unit_test/dynamic/noplayers/start()
	if(!..())
		return
	TEST_ASSERT_EQUAL(dynamic_mode.roundstart_pop_ready, 0, "Dynamic counted ready players when there are none.")

/datum/unit_test/dynamic/players/start()
	var/list/new_players = list()
	for(var/i in 1 to 5)
		var/mob/new_player/N = new()
		N.mind = new("fgsfds[i]")
		if(i <= 3)
			N.ready = 1
		new_players += N
	player_list += new_players
	. = ..()
	player_list -= new_players
	QDEL_LIST(new_players)
	if(!.)
		return
	TEST_ASSERT_EQUAL(dynamic_mode.roundstart_pop_ready, 3, "Dynamic did not count the three ready players out of five.")

/datum/unit_test/dynamic/enemy_jobs
	var/dead_dont_count = FALSE

/datum/unit_test/dynamic/enemy_jobs/start()
	if(!..())
		return
	// no need to check roundstart rules in the dead check, not used there
	var/list/rules2check = dead_dont_count ? dynamic_mode.latejoin_rules + dynamic_mode.midround_rules : dynamic_mode.roundstart_rules + dynamic_mode.latejoin_rules + dynamic_mode.midround_rules
	for(var/n in 1 to 10)
		dynamic_mode.threat_level = (n-1)*10
		for(var/datum/dynamic_ruleset/DR in rules2check)
			var/mob/M
			var/enemies_count = 0
			for(var/j in 1 to max(DR.required_pop[n],DR.required_enemies[n]))
				M = new()
				M.mind = new("fgsfds[n]")
				if(j <= DR.required_enemies[n])
					M.mind.assigned_role = pick(DR.enemy_jobs)
					enemies_count++
				if(DR.midround)
					dynamic_mode.living_players += M
					if(dead_dont_count)
						M.stat = DEAD
				else
					dynamic_mode.candidates += M
			dynamic_mode.roundstart_pop_ready = dynamic_mode.candidates.len
			var/old_game_state = ticker.current_state
			if(!DR.midround) // make roundstart act like it for the proc
				ticker.current_state = GAME_STATE_SETTING_UP
			var/result = DR.check_enemy_jobs(DR.midround,FALSE)
			var/tocheck = !(dead_dont_count && DR.midround && DR.required_enemies[n]) // only if there is actual enemy jobs here
			ticker.current_state = old_game_state // and back again
			if(result != tocheck)
				TEST_FAIL("enemy job test failed. expected [tocheck], got [result] on rule [DR.name] with a threat of [dynamic_mode.threat_level] with [enemies_count] out of [DR.required_enemies[n]] enemies[!DR.midround ? " and [!DR.midround ? dynamic_mode.roundstart_pop_ready : dynamic_mode.living_players.len] out of [DR.required_pop[n]] candidates" : ""]")
			QDEL_LIST_CUT(dynamic_mode.living_players)
			QDEL_LIST_CUT(dynamic_mode.candidates)

/datum/unit_test/dynamic/enemy_jobs/dead_dont_count
	dead_dont_count = TRUE

/datum/unit_test/dynamic/can_spend
	var/high_pop = FALSE

/datum/unit_test/dynamic/can_spend/start()
	if(!..())
		return
	var/list/rules2check = dynamic_mode.roundstart_rules + dynamic_mode.latejoin_rules + dynamic_mode.midround_rules
	for(var/i in 1 to 10)
		dynamic_mode.threat_level = (i-1)*10
		dynamic_mode.midround_threat_level = dynamic_mode.threat_level
		dynamic_mode.threat = dynamic_mode.threat_level
		dynamic_mode.midround_threat = dynamic_mode.threat_level
		for(var/datum/dynamic_ruleset/DR in rules2check)
			if(dynamic_mode.threat < DR.cost)
				if(DR.acceptable())
					TEST_FAIL("threat spending acceptability test failed. expected 0, got 1 on rule [DR.name] with [!DR.midround ? dynamic_mode.threat : dynamic_mode.midround_threat] threat out of [DR.cost] rule cost.")
				continue
			if(high_pop)
				for(var/j in 1 to dynamic_mode.high_pop_limit)
					player_list.Add(list("fgsfds" = null))
				if(dynamic_mode.threat_level >= DR.high_population_requirement)
					if(!DR.acceptable())
						TEST_FAIL("threat spending acceptability test failed. expected 1, got 0 on rule [DR.name] with [dynamic_mode.high_pop_limit] players and [!DR.midround ? dynamic_mode.threat_level : dynamic_mode.midround_threat_level] threat out of [DR.high_population_requirement] required.")
				else if(DR.acceptable())
					TEST_FAIL("threat spending acceptability test failed. expected 0, got 1 on rule [DR.name] with [dynamic_mode.high_pop_limit] players and [!DR.midround ? dynamic_mode.threat_level : dynamic_mode.midround_threat_level] threat out of [DR.high_population_requirement] required.")
				player_list.Cut()
			else
				var/pop2check
				for(var/j in 1 to 10)
					pop2check = (j-1)*5
					for(var/k in 1 to pop2check)
						dynamic_mode.living_players.Add(list("fgsfds" = null))
					dynamic_mode.roundstart_pop_ready = pop2check
					if(dynamic_mode.threat_level >= DR.requirements[j])
						if(!DR.acceptable())
							TEST_FAIL("threat spending acceptability test failed. expected 1, got 0 on rule [DR.name] with [pop2check] players and [!DR.midround ? dynamic_mode.threat_level : dynamic_mode.midround_threat_level] threat out of [DR.requirements[j]] required.")
					else if(DR.acceptable())
						TEST_FAIL("threat spending acceptability test failed. expected 0, got 1 on rule [DR.name] with [pop2check] players and [!DR.midround ? dynamic_mode.threat_level : dynamic_mode.midround_threat_level] threat out of [DR.requirements[j]] required.")
					dynamic_mode.living_players.Cut()

/datum/unit_test/dynamic/can_spend/high_pop
	high_pop = TRUE

// A forced run with no eligible candidates must not charge threat.
// picking_specific_rule() spends the ruleset's cost as soon as ready() returns 1
// (code/datums/gamemode/dynamic/dynamic.dm:564) and only then runs execute(), so
// the pool is already gone when execute() bails out on the empty assigned list.
// The autotraitor's forced ready() (dynamic_rulesets_midround.dm:273) is what has
// to reject the empty candidate list.
/datum/unit_test/dynamic/forced_midround_without_candidates/start()
	if(!..())
		return
	dynamic_mode.threat = 50
	dynamic_mode.living_players.Cut()

	var/datum/dynamic_ruleset/midround/autotraitor/rule = new()
	// With the threat to pay for it, a refusal can only come from the empty candidate list.
	TEST_ASSERT(rule.cost <= dynamic_mode.threat, "the autotraitor rule costs [rule.cost], more than the [dynamic_mode.threat] threat this test gives it, so the test proves nothing")

	var/result = dynamic_mode.picking_specific_rule(rule, 1)

	TEST_ASSERT_EQUAL(result, 0, "A forced autotraitor with no candidates was picked.")
	TEST_ASSERT_EQUAL(dynamic_mode.threat, 50, "A forced autotraitor with no candidates spent threat.")
