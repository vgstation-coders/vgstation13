/*
 * Overtime Credits.
 *
 * Once a minute, counts the active players (connected, not AFK, one per computer and IP). While that count is under
 * the seeding target, everyone playing earns credits: 2 a minute at SEEDING_LOW_POP players or fewer, 1 a minute
 * above that, and nothing in the lobby or as an observer. After SEEDING_SOFT_CAP credits in a day (step bonuses
 * included) the rate halves.
 *
 * The population also climbs through steps (every SEEDING_STEP_SIZE players, plus the target). Each step pays once a
 * day, after holding for SEEDING_STEP_HOLD minutes, to everyone who has played SEEDING_STEP_PRESENCE minutes of their
 * current session. Steps are posted to Discord, and reaching the target starts a crew transfer vote so the newcomers
 * get a fresh round.
 *
 * Credits are spent in the Overtime Credits window on perks for one round at a time (shop.dm). What a player earns in
 * a month unlocks free keepsakes (keepsakes.dm) and ranks them on the monthly leaderboard at round end.
 */

var/datum/subsystem/seeding/SSseeding

/datum/subsystem/seeding
	name = "Overtime Credits"
	wait = 1 MINUTES
	flags = SS_NO_INIT | SS_BACKGROUND | SS_FIRE_IN_LOBBY
	priority = SS_PRIORITY_INACTIVITY

	var/datum/seeding_ledger/ledger
	var/active_players = 0				// active players counted on the last tick
	var/today = ""						// day the step state below belongs to
	var/list/steps_reached = list()		// steps already paid out today
	var/list/hold_minutes = list()		// "[step]" -> consecutive minutes the population has been at or above it
	var/list/round_picks = list()		// ckey -> offer ids bought for this round (see shop.dm)
	var/antag_slot_rolled = FALSE		// whether this round's first round start antag pick, the antag priority slot, has happened
	var/antag_slot_ckey					// the antag priority buyer who got that slot, if one did (see pick_antag())
	var/list/cash_paid = list()			// ckeys that have had the cash they bought this round, so a respawn doesn't pay it twice
	var/transfer_vote_due = FALSE		// the population reached the target but the crew transfer vote hasn't started yet

/datum/subsystem/seeding/New()
	NEW_SS_GLOBAL(SSseeding)
	ledger = new

/datum/subsystem/seeding/fire(resumed = FALSE)
	if(!config.seeding_incentives)
		return
	var/list/counted = count_active_clients()
	active_players = counted.len
	var/now = SEEDING_NOW_MINUTES
	var/day = seeding_day()
	if(day != today)
		var/rollover = today != ""
		today = day
		steps_reached = ledger.steps_reached(day)
		hold_minutes.Cut()
		if(rollover)
			carry_steps_over(day, now)

	var/rate = seeding_base_rate(active_players)
	for(var/client/C in counted)
		credit_minute(C, rate, now, day)
	process_steps(counted, day, now)
	if(transfer_vote_due)
		start_transfer_vote()
	SStgui.update_uis(src)

/proc/seeding_day()
	return time2text(world.realtime, "YYYY-MM-DD")

// The month of a seeding_day(), today's by default: "YYYY-MM".
/proc/seeding_month(var/day)
	if(isnull(day))
		day = seeding_day()
	return copytext(day, 1, 8)

// Credits a minute of play is worth at this population, before the soft cap.
/proc/seeding_base_rate(var/players, var/target, var/low_pop)
	if(isnull(target))
		target = config.seeding_target
	if(isnull(low_pop))
		low_pop = config.seeding_low_pop
	if(players <= 0 || players >= target)
		return 0
	if(players <= low_pop)
		return 2
	return 1

// The base rate grouped by population for the Overtime Credits window: a list of list("min", "max", "rate"), one per run
// of player counts that earn the same. The last tier starts at the target and has no max.
/proc/seeding_rate_tiers(var/target, var/low_pop)
	. = list()
	var/list/tier
	for(var/players = 1 to target)
		var/rate = seeding_base_rate(players, target, low_pop)
		if(tier && tier["rate"] == rate)
			tier["max"] = players
			continue
		tier = list("min" = players, "max" = players, "rate" = rate)
		. += list(tier)
	if(tier)
		tier["max"] = null

// Connected, not AFK, and one client per computer ID and per IP so alts don't count twice.
/datum/subsystem/seeding/proc/count_active_clients()
	. = list()
	var/list/seen_cids = list()
	var/list/seen_ips = list()
	for(var/client/C in clients)
		if(!C.mob || C.is_afk(SEEDING_AFK_LIMIT))
			continue
		if(C.computer_id && seen_cids[C.computer_id])
			continue
		if(C.address && seen_ips[C.address]) // address is null for connections from the host machine
			continue
		if(C.computer_id)
			seen_cids[C.computer_id] = TRUE
		if(C.address)
			seen_ips[C.address] = TRUE
		. += C

// Share of the base rate a client earns: nothing in the lobby or as an observer, all of it in any other body.
// Lobby players and observers still count toward the population, since they show up in the hub's player count.
/datum/subsystem/seeding/proc/earning_share(var/client/C)
	if(!C.mob || isnewplayer(C.mob) || isobserver(C.mob))
		return 0
	return 1

/datum/subsystem/seeding/proc/is_eligible(var/client/C)
	if(IsGuestKey(C.key))
		return FALSE
	// player_age is days since first seen, or text when there is no database to ask.
	if(isnum(C.player_age) && C.player_age < config.seeding_min_account_age)
		return FALSE
	return TRUE

/datum/subsystem/seeding/proc/credit_minute(var/client/C, var/rate, var/now, var/day)
	var/datum/seeding_record/R = ledger.get_record(C.ckey)
	if(!R)
		return
	if(now - R.last_seen > SEEDING_SESSION_GAP)
		R.session_minutes = 0
	R.last_seen = now
	var/share = earning_share(C)
	if(!rate || !share || !is_eligible(C))
		ledger.save_record(R)
		return

	if(!R.session_minutes)
		greet(C)
	var/amount = rate * share
	if(R.earned_on(day) >= config.seeding_soft_cap)
		amount /= 2
	R.earn(amount, day)
	R.session_minutes++
	R.lifetime_minutes++
	ledger.save_record(R)

/datum/subsystem/seeding/proc/greet(var/client/C)
	var/double = active_players <= config.seeding_low_pop ? ", double while it has [config.seeding_low_pop] or fewer" : ""
	to_chat(C, "<span class='notice'>The server has [active_players] active player\s. Until it reaches [config.seeding_target], you earn Overtime Credits for every minute you play[double]. See OOC > Overtime Credits.</span>")

/proc/seeding_steps(var/target)
	. = list()
	for(var/pop_step = SEEDING_STEP_SIZE; pop_step < target; pop_step += SEEDING_STEP_SIZE)
		. += pop_step
	. += target

// Advances how long the population has held each step not yet reached, and returns the steps that have now held long
// enough to pay out. hold_minutes is "[step]" -> consecutive minutes, and is updated in place.
/proc/seeding_held_steps(var/list/steps, var/list/already_reached, var/list/hold_minutes, var/players, var/hold_needed = SEEDING_STEP_HOLD)
	. = list()
	for(var/pop_step in steps)
		if(pop_step in already_reached)
			continue
		var/key = "[pop_step]"
		if(players < pop_step)
			hold_minutes[key] = 0
			continue
		hold_minutes[key] = (hold_minutes[key] || 0) + 1
		if(hold_minutes[key] >= hold_needed)
			. += pop_step

/proc/seeding_step_bonus(var/list/reached, var/target)
	. = 0
	for(var/pop_step in reached)
		. += pop_step >= target ? SEEDING_TARGET_BONUS : SEEDING_STEP_BONUS

// The steps a population of this size is already at, out of the ones not yet reached.
/proc/seeding_steps_held(var/list/steps, var/list/already_reached, var/players)
	. = list()
	for(var/pop_step in steps)
		if(players >= pop_step && !(pop_step in already_reached))
			. += pop_step

// At midnight the steps start over, but a population that is already at a step didn't climb to it today. Marks those
// steps reached for the new day without paying, announcing or voting, so a server that stays busy past midnight pays
// nothing for them until the next day.
/datum/subsystem/seeding/proc/carry_steps_over(var/day, var/now)
	var/list/held = seeding_steps_held(seeding_steps(config.seeding_target), steps_reached, active_players)
	if(!held.len)
		return
	for(var/pop_step in held)
		steps_reached += pop_step
		ledger.record_step(day, pop_step, active_players, now)
	log_game("Overtime Credits: the day changed with [active_players] active players, so [english_list(held)] won't pay today.")

/datum/subsystem/seeding/proc/process_steps(var/list/counted, var/day, var/now)
	var/list/reached = seeding_held_steps(seeding_steps(config.seeding_target), steps_reached, hold_minutes, active_players)
	if(reached.len)
		reach_steps(reached, counted, day, now)

/datum/subsystem/seeding/proc/reach_steps(var/list/reached, var/list/counted, var/day, var/now)
	var/target = config.seeding_target
	var/pinged_today = FALSE
	for(var/pop_step in steps_reached)
		if(config.seeding_ping_at && pop_step >= config.seeding_ping_at && pop_step < target)
			pinged_today = TRUE

	var/bonus = seeding_step_bonus(reached, target)
	var/highest = 0
	for(var/pop_step in reached)
		steps_reached += pop_step
		ledger.record_step(day, pop_step, active_players, now)
		highest = max(highest, pop_step)
	log_game("Overtime Credits: the server held [english_list(reached)] active players ([active_players] now).")

	for(var/client/C in counted)
		if(!earning_share(C) || !is_eligible(C))
			continue
		var/datum/seeding_record/R = ledger.get_record(C.ckey)
		if(!R || R.session_minutes < SEEDING_STEP_PRESENCE)
			continue
		R.earn(bonus, day)
		ledger.save_record(R)
		to_chat(C, "<span class='notice'>The server reached [highest] players while you were playing: +[bonus] Overtime Credits.</span>")

	announce_step(highest, pinged_today)
	if(highest >= target)
		transfer_vote_due = TRUE // started by fire(), and tried again on later fires until it can start

/datum/subsystem/seeding/proc/announce_step(var/pop_step, var/pinged_today)
	var/target = config.seeding_target
	if(pop_step >= target)
		send2discord("The server is up to [active_players] players. Thanks to everyone who played while it filled up!", "seeding")
		return
	var/ping = config.seeding_ping_at && pop_step >= config.seeding_ping_at && !pinged_today
	send2discord("[active_players] players are on and the server is filling up. Join now: until it reaches [target], everyone playing earns Overtime Credits.", "seeding", ping)

// The round end summary's monthly leaderboard, like the richest escapees' and traders'.
/datum/subsystem/seeding/proc/leaderboard_html()
	if(!config.seeding_incentives)
		return ""
	. = "<br><b>MONTHLY TOP 5 OVERTIME CREDITS EARNERS:</b><br>"
	var/list/top = ledger.top_earners(seeding_month())
	if(!top.len)
		return . + "Nobody has earned Overtime Credits yet this month!<br>"
	var/i = 1
	for(var/list/entry in top)
		. += "[i++]) <b>[round(entry["credits"])] OC</b> by <b>[entry["ckey"]]</b><br>"

// The players who just arrived want a fresh round, not a latejoin into one that has been running at low population.
// Runs while transfer_vote_due. A round that is too young or already ending gets no vote. If the vote can't start yet,
// because another vote is running or one ended less than config.vote_delay ago, it's tried again on the next fire.
/datum/subsystem/seeding/proc/start_transfer_vote()
	if(!ticker || ticker.current_state != GAME_STATE_PLAYING || (emergency_shuttle && emergency_shuttle.online))
		transfer_vote_due = FALSE
		return FALSE
	if(world.time - ticker.gamestart_time * 10 < config.seeding_transfer_age MINUTES)
		transfer_vote_due = FALSE
		return FALSE
	if(vote.currently_voting || !vote.initiate_vote("crew_transfer", "the end of the graveyard shift", popup = 1))
		return FALSE
	transfer_vote_due = FALSE
	log_game("Overtime Credits: the server reached [config.seeding_target] players, starting a crew transfer vote.")
	command_alert("The station is back to full strength. The graveyard shift is relieved: the crew will now vote on a shift change.", "Shift Change")
	return TRUE
