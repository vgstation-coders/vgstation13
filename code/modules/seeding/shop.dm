// What Overtime Credits buy: perks. Players tick offers in the Overtime Credits window and submit them from the lobby, which
// spends the credits and locks the picks in for the rest of the round. Picks live on SSseeding, so they end with the
// round; the ledger keeps each player's last picks to tick them again next time, by id, so never change a live id.
//
// Perks: job priority (job_controller.dm), respawns while respawning is disabled (mob.dm), starting cash, and antag
// priority, which gives the round's first round start antag pick to a buyer if any is a candidate for it (pick_antag(),
// called from pick_candidate() in dynamic_rulesets.dm and CreateStrictNumOfRoles() in gamemode.dm); the rest get refunds.
// Cash is paid out in keepsakes.dm. Keepsakes aren't sold: they're free, and unlock with what the player earns in a
// month (also keepsakes.dm).

// Prices are twice the minutes of play they should take at the low-pop rate of 2 credits a minute.
var/global/list/seeding_offers = list(
	list("id" = SEEDING_PERK_PRIORITY, "cost" = 120, "name" = "Job priority"),
	list("id" = SEEDING_PERK_RESPAWN, "cost" = 240, "name" = "Respawn"),
	list("id" = SEEDING_PERK_ANTAG, "cost" = 480, "name" = "Antag priority"),
	list("id" = SEEDING_PERK_CASH, "cost" = 60, "name" = "+$[SEEDING_CASH_AMOUNT] starting cash"),
)

/proc/seeding_offer(var/id)
	for(var/list/offer in seeding_offers)
		if(offer["id"] == id)
			return offer

// These ids in offer order, each once, or null if any of them isn't an offer.
/proc/seeding_sort_picks(var/list/ids)
	if(!islist(ids))
		return null
	for(var/id in ids)
		if(!seeding_offer(id))
			return null
	. = list()
	for(var/list/offer in seeding_offers)
		if(offer["id"] in ids)
			. += offer["id"]

/proc/seeding_picks_cost(var/list/picks)
	. = 0
	for(var/id in picks)
		var/list/offer = seeding_offer(id)
		. += offer["cost"]

/proc/seeding_perk_tip(var/id)
	switch(id)
		if(SEEDING_PERK_PRIORITY)
			return "Your job preferences are filled before anyone else's at round start."
		if(SEEDING_PERK_RESPAWN)
			return "Come back as a new character as often as you like this round, [config.seeding_respawn_delay] minutes after each death."
		if(SEEDING_PERK_ANTAG)
			return "The first round-start antagonist slot goes to one buyer, if any buyer has that role turned on. Everyone else gets their credits back."
		if(SEEDING_PERK_CASH)
			return "$[SEEDING_CASH_AMOUNT] more in your bank account when you spawn, on top of your usual starting money."

// Why an offer can't be bought right now, or null if it can.
/datum/subsystem/seeding/proc/unavailable_reason(var/id)
	switch(id)
		if(SEEDING_PERK_PRIORITY, SEEDING_PERK_ANTAG)
			if(ticker && ticker.current_state != GAME_STATE_PREGAME)
				return "Only before the round starts"
		if(SEEDING_PERK_RESPAWN)
			if(abandon_allowed)
				return "Respawning is already on for everyone"

// Why this player can't submit picks right now, or null if they can.
/datum/subsystem/seeding/proc/submit_blocker(var/mob/user)
	if(!isnewplayer(user))
		return "Picks are made from the lobby"
	if(ticker && ticker.current_state == GAME_STATE_FINISHED)
		return "The round is over"

/datum/subsystem/seeding/proc/submit_picks(var/mob/user, var/list/ids)
	if(!config.seeding_incentives || !user.client || submit_blocker(user))
		return FALSE
	. = buy(user.ckey, ids)
	if(.)
		log_game("Overtime Credits: [key_name(user)] spent [seeding_picks_cost(round_picks[user.ckey])] on [english_list(round_picks[user.ckey])].")

// Spends a player's credits on these offers for the rest of the round. Changes nothing and returns FALSE if they have
// already bought this round, an offer is unknown or unavailable, or they can't afford it all.
/datum/subsystem/seeding/proc/buy(var/ckey, var/list/ids)
	if(!ckey || round_picks[ckey])
		return FALSE
	var/list/picks = seeding_sort_picks(ids)
	if(!length(picks))
		return FALSE
	for(var/id in picks)
		if(unavailable_reason(id))
			return FALSE
	var/datum/seeding_record/R = ledger.get_record(ckey)
	var/cost = seeding_picks_cost(picks)
	if(!R || cost > R.credits)
		return FALSE
	R.credits -= cost
	R.last_picks = jointext(picks, ",")
	if(!ledger.save_record(R))
		R.credits += cost
		return FALSE
	round_picks[ckey] = picks
	return TRUE

/datum/subsystem/seeding/proc/has_pick(var/ckey, var/id)
	var/list/picks = ckey && round_picks[ckey]
	return picks ? (id in picks) : FALSE

// The same mobs, players who bought this perk first; each group keeps its order.
/datum/subsystem/seeding/proc/prioritize(var/list/mobs, var/perk = SEEDING_PERK_PRIORITY)
	if(!config.seeding_incentives)
		return mobs
	var/list/first = list()
	var/list/rest = list()
	for(var/mob/M in mobs)
		if(has_pick(M.ckey, perk))
			first += M
		else
			rest += M
	return first + rest

// The players who bought this perk among these mobs, or all of them if none did.
/datum/subsystem/seeding/proc/priority_pool(var/list/mobs, var/perk = SEEDING_PERK_PRIORITY)
	if(!config.seeding_incentives)
		return mobs
	var/list/pool = list()
	for(var/mob/M in mobs)
		if(has_pick(M.ckey, perk))
			pool += M
	return pool.len ? pool : mobs

// A random one of these mobs for a round start antag role. The round's first such pick goes to one of the antag priority
// buyers among the mobs; if none of them is, it's the usual random roll and the slot is gone. Every later pick is random.
/datum/subsystem/seeding/proc/pick_antag(var/list/mobs)
	if(config.seeding_incentives && !antag_slot_rolled)
		antag_slot_rolled = TRUE
		var/list/buyers = list()
		for(var/mob/M in mobs)
			if(has_pick(M.ckey, SEEDING_PERK_ANTAG))
				buyers += M
		if(buyers.len)
			var/mob/winner = pick(buyers)
			antag_slot_ckey = winner.ckey
			log_game("Overtime Credits: [key_name(winner)] got the antag priority slot.")
			return winner
	return pick(mobs)

// Opens the antag priority slot again if the buyer it went to couldn't take the role after all.
/datum/subsystem/seeding/proc/release_antag_slot(var/mob/M)
	if(M && M.ckey && M.ckey == antag_slot_ckey)
		reset_antag_slot()

/datum/subsystem/seeding/proc/reset_antag_slot()
	antag_slot_rolled = FALSE
	antag_slot_ckey = null

// Once round start antags are picked, gives antag priority's price back to everyone who bought it but didn't get the slot.
/datum/subsystem/seeding/proc/refund_antag_priority()
	var/cost = seeding_picks_cost(list(SEEDING_PERK_ANTAG))
	for(var/ckey in round_picks)
		if(ckey == antag_slot_ckey || !has_pick(ckey, SEEDING_PERK_ANTAG))
			continue
		var/datum/seeding_record/R = ledger.get_record(ckey)
		if(!R)
			continue
		R.credits += cost
		if(!ledger.save_record(R))
			R.credits -= cost
			continue
		var/list/picks = round_picks[ckey]
		picks -= SEEDING_PERK_ANTAG
		log_game("Overtime Credits: refunded [cost] to [ckey], who bought antag priority but didn't get the slot.")
		var/client/C = directory[ckey]
		if(C)
			to_chat(C, "<span class='notice'>You didn't get the antag priority slot this round, so its [cost] Overtime Credits are back.</span>")

// Whether a dead player may respawn although respawning is disabled, because they bought respawns this round.
/datum/subsystem/seeding/proc/allows_respawn(var/mob/M)
	if(!config.seeding_incentives || !M.ckey)
		return FALSE
	return has_pick(M.ckey, SEEDING_PERK_RESPAWN)
