// Overtime Credits: earning rates and tiers, population steps, what credits buy, the SQLite ledger, keepsakes, the
// monthly leaderboard, and respawn names.
/datum/unit_test/seeding/start()
	check_rates()
	check_steps()
	check_offers()
	check_keepsake_list()
	check_ledger()
	check_respawn_names()

/datum/unit_test/seeding/proc/check_rates()
	var/list/expected = list("0" = 0, "1" = 2, "7" = 2, "8" = 1, "19" = 1, "20" = 0, "35" = 0)
	for(var/players in expected)
		var/rate = seeding_base_rate(text2num(players), 20, 7)
		if(rate != expected[players])
			fail("seeding_base_rate([players]) gave [rate], expected [expected[players]].")

	// The window's tiers: 1-7 earn 2, 8-19 earn 1, 20 and up earn nothing.
	var/list/tiers = seeding_rate_tiers(20, 7)
	var/list/expected_tiers = list(list("min" = 1, "max" = 7, "rate" = 2), list("min" = 8, "max" = 19, "rate" = 1), list("min" = 20, "max" = null, "rate" = 0))
	if(json_encode(tiers) != json_encode(expected_tiers))
		fail("seeding_rate_tiers(20, 7) gave [json_encode(tiers)].")

/datum/unit_test/seeding/proc/check_steps()
	var/list/steps = seeding_steps(20)
	if(steps.len != 4 || steps[1] != 5 || steps[4] != 20)
		fail("seeding_steps(20) gave [json_encode(steps)].")
	steps = seeding_steps(18)
	if(steps.len != 4 || steps[3] != 15 || steps[4] != 18)
		fail("seeding_steps(18) gave [json_encode(steps)].")

	// 12 players: 5 and 10 pay out after holding for 3 minutes, 15 doesn't.
	var/list/hold = list()
	var/list/reached
	for(var/minute in 1 to 3)
		reached = seeding_held_steps(list(5, 10, 15, 20), list(), hold, 12, 3)
		if(minute < 3 && reached.len)
			fail("Steps paid out after only [minute] minute\s: [json_encode(reached)].")
	if(reached.len != 2 || !(5 in reached) || !(10 in reached))
		fail("Holding 12 players paid out [json_encode(reached)], expected 5 and 10.")

	// A dip resets the hold, and steps already reached are skipped.
	hold = list()
	seeding_held_steps(list(5, 10), list(5), hold, 11, 2)
	seeding_held_steps(list(5, 10), list(5), hold, 9, 2)
	reached = seeding_held_steps(list(5, 10), list(5), hold, 11, 2)
	if(reached.len)
		fail("A dip below a step didn't reset its hold: [json_encode(reached)].")
	if(!isnull(hold["5"]))
		fail("A step already reached today was still being held.")

	// The steps a population is already at, for carrying them over at midnight.
	var/list/held = seeding_steps_held(list(5, 10, 15, 20), list(5), 17)
	if(json_encode(held) != json_encode(list(10, 15)))
		fail("seeding_steps_held with 17 players gave [json_encode(held)], expected 10 and 15.")

	if(seeding_step_bonus(list(5, 10), 20) != SEEDING_STEP_BONUS * 2)
		fail("Two ordinary steps didn't pay [SEEDING_STEP_BONUS * 2].")
	if(seeding_step_bonus(list(15, 20), 20) != SEEDING_STEP_BONUS + SEEDING_TARGET_BONUS)
		fail("Reaching the target didn't pay the target bonus.")

/datum/unit_test/seeding/proc/check_offers()
	var/list/ids = list()
	for(var/list/offer in seeding_offers)
		if(!istext(offer["id"]) || (offer["id"] in ids) || findtext(offer["id"], ","))
			fail("Offer id [json_encode(offer["id"])] is missing, repeated or has a comma.")
		ids += offer["id"]
		if(!isnum(offer["cost"]) || offer["cost"] <= 0)
			fail("Offer [offer["id"]] has no price.")
		if(!seeding_perk_tip(offer["id"]))
			fail("Perk [offer["id"]] has no tooltip.")

	// Picks come back in offer order; anything unknown spoils the lot, and keepsakes aren't for sale.
	var/list/sorted = seeding_sort_picks(list(SEEDING_PERK_CASH, SEEDING_PERK_PRIORITY, SEEDING_PERK_RESPAWN))
	if(json_encode(sorted) != json_encode(list(SEEDING_PERK_PRIORITY, SEEDING_PERK_RESPAWN, SEEDING_PERK_CASH)))
		fail("seeding_sort_picks gave [json_encode(sorted)].")
	if(!isnull(seeding_sort_picks(list(SEEDING_PERK_CASH, "bogus"))) || !isnull(seeding_sort_picks(SEEDING_PERK_CASH)))
		fail("seeding_sort_picks accepted an unknown offer.")
	if(!isnull(seeding_sort_picks(list("pin"))))
		fail("A keepsake could be bought.")
	if(seeding_picks_cost(list(SEEDING_PERK_PRIORITY, SEEDING_PERK_CASH)) != 180)
		fail("Job priority and cash didn't cost 180.")

/datum/unit_test/seeding/proc/check_keepsake_list()
	var/list/ids = list()
	var/last_unlock = 0
	for(var/list/keepsake in seeding_keepsakes)
		if(!istext(keepsake["id"]) || (keepsake["id"] in ids) || findtext(keepsake["id"], ",") || seeding_offer(keepsake["id"]))
			fail("Keepsake id [json_encode(keepsake["id"])] is missing, repeated, has a comma or is also an offer.")
		ids += keepsake["id"]
		if(!isnum(keepsake["unlock"]) || keepsake["unlock"] <= last_unlock)
			fail("Keepsake [keepsake["id"]] doesn't unlock after the one before it.")
		last_unlock = keepsake["unlock"]

	// Every keepsake has its own sprite, and a worn one. A hoodie has both again with its hood up.
	for(var/list/keepsake in seeding_keepsakes)
		var/obj/item/clothing/path = keepsake["path"]
		var/state = initial(path.icon_state)
		var/worn_state = state
		var/worn_icon = 'icons/mob/suit.dmi'
		if(ispath(path, /obj/item/clothing/accessory))
			var/obj/item/clothing/accessory/accessory = path
			worn_icon = initial(accessory.worn_icon)
			worn_state = initial(accessory._color) || state
		else if(ispath(path, /obj/item/clothing/head))
			worn_icon = 'icons/mob/head.dmi'
		var/list/states = list() // sprite on the floor -> sprite worn
		states[state] = worn_state
		if(ispath(path, /obj/item/clothing/suit/storage/wintercoat))
			states["[state]_t"] = "[worn_state]_t"
		for(var/obj_state in states)
			if(!icon_exists(initial(path.icon), obj_state))
				fail("[path] has no \"[obj_state]\" sprite in [initial(path.icon)].")
			if(!icon_exists(worn_icon, states[obj_state]))
				fail("[path] has no worn \"[states[obj_state]]\" sprite in [worn_icon].")

/datum/unit_test/seeding/proc/check_ledger()
	// The test database goes through the real preferences migrations. Their ids must be unique and contiguous, and two
	// migrations with the same id don't clash at compile time: one of them just never runs. If that's the ledger's, this
	// catches it.
	var/db_file = "data/seeding_unit_test.sqlite"
	fdel(db_file)
	new /datum/migration_controller/sqlite(db_file, db_file)
	var/database/query/tables = new
	tables.Add("SELECT name FROM sqlite_master WHERE type = 'table' AND name IN ('seeding_ledger', 'seeding_steps')")
	var/found = 0
	if(tables.Execute(db_file))
		while(tables.NextRow())
			found++
	if(found != 2)
		fail("The preferences migrations didn't create the ledger tables. Does another SS13_Prefs migration use the ledger's id?")
		fdel(db_file)
		return

	var/datum/seeding_ledger/ledger = new(db_file)
	var/ckey = "seeding_test_ckey" // contains _, so it can never be a real ckey
	var/datum/seeding_record/R = ledger.get_record(ckey)
	if(R.credits || R.lifetime_minutes || R.last_picks != "")
		fail("A new ledger record didn't start empty.")
	R.earn(10, "2026-12-02")
	R.earn(12.5, "2026-12-03")
	if(R.credits != 22.5 || R.earned_on("2026-12-03") != 12.5 || R.earned_on("2026-12-02"))
		fail("earn() didn't start a new day's count: credits [R.credits], today [R.credits_today], day [R.day].")
	if(R.earned_in("2026-12") != 22.5 || R.earned_in("2026-11"))
		fail("earn() didn't add up the month: [R.credits_month] in [R.month].")
	R.credits = 12.5
	R.lifetime_minutes = 130
	R.last_picks = "pin,hoodie"
	if(!ledger.save_record(R))
		fail("Couldn't save a ledger record.")
	ledger.records.Cut()
	R = ledger.get_record(ckey)
	if(R.credits != 12.5 || R.lifetime_minutes != 130 || R.day != "2026-12-03" || R.last_picks != "pin,hoodie" || R.month != "2026-12" || R.credits_month != 22.5)
		fail("The ledger record didn't survive a reload: credits [R.credits], minutes [R.lifetime_minutes], day [R.day], last_picks [R.last_picks], month [R.month] [R.credits_month].")

	// The monthly leaderboard counts only this month's earnings, best first.
	var/datum/seeding_record/A = ledger.get_record("seeding_test_a")
	A.earn(30, "2026-11-30")
	A.earn(5, "2026-12-01")
	ledger.save_record(A)
	var/datum/seeding_record/B = ledger.get_record("seeding_test_b")
	B.earn(20, "2026-12-05")
	ledger.save_record(B)
	var/datum/seeding_record/C = ledger.get_record("seeding_test_c")
	C.earn(99, "2026-11-10")
	ledger.save_record(C)
	var/list/top = ledger.top_earners("2026-12")
	var/list/order = list()
	for(var/list/entry in top)
		order += "[entry["ckey"]]=[entry["credits"]]"
	if(json_encode(order) != json_encode(list("[ckey]=22.5", "seeding_test_b=20", "seeding_test_a=5")))
		fail("The December leaderboard was [json_encode(order)].")
	if(length(ledger.top_earners("2026-12", 2)) != 2)
		fail("The leaderboard didn't stop at the count asked for.")

	ledger.record_step("2026-12-03", 5, 6, 0)
	ledger.record_step("2026-12-03", 5, 7, 0)
	ledger.record_step("2026-12-03", 10, 11, 0)
	var/list/steps = ledger.steps_reached("2026-12-03")
	if(steps.len != 2 || !(5 in steps) || !(10 in steps))
		fail("steps_reached gave [json_encode(steps)], expected 5 and 10.")
	if(length(ledger.steps_reached("2026-12-04")))
		fail("Steps from one day showed up on the next.")

	check_rollover(ledger)
	check_buying(ledger, ckey)
	check_keepsakes(ledger)
	fdel(db_file)

// At midnight, the steps a busy server is already at are saved as reached for the new day, without paying anyone, and the
// step above the population can still pay.
/datum/unit_test/seeding/proc/check_rollover(var/datum/seeding_ledger/ledger)
	var/datum/seeding_ledger/real_ledger = SSseeding.ledger
	var/list/real_reached = SSseeding.steps_reached
	var/real_players = SSseeding.active_players
	SSseeding.ledger = ledger
	SSseeding.steps_reached = list()
	SSseeding.active_players = config.seeding_target - 1
	var/list/steps = seeding_steps(config.seeding_target)
	var/list/expected = steps - config.seeding_target

	SSseeding.carry_steps_over("2026-12-05", 0)
	var/list/saved = ledger.steps_reached("2026-12-05")
	if(json_encode(SSseeding.steps_reached) != json_encode(expected) || length(saved) != expected.len)
		fail("Past midnight with [SSseeding.active_players] players, [json_encode(SSseeding.steps_reached)] were carried over and [json_encode(saved)] saved, expected [json_encode(expected)].")
	var/list/reached = seeding_held_steps(steps, SSseeding.steps_reached, list(), SSseeding.active_players, 1)
	if(reached.len)
		fail("Steps carried over at midnight paid out: [json_encode(reached)].")
	reached = seeding_held_steps(steps, SSseeding.steps_reached, list(), config.seeding_target, 1)
	if(json_encode(reached) != json_encode(list(config.seeding_target)))
		fail("After a midnight carry-over, reaching the target paid [json_encode(reached)].")

	SSseeding.ledger = real_ledger
	SSseeding.steps_reached = real_reached
	SSseeding.active_players = real_players

// Buying through SSseeding, pointed at the test ledger. Mostly the cash perk, since the others depend on the round and
// the config.
/datum/unit_test/seeding/proc/check_buying(var/datum/seeding_ledger/ledger, var/ckey)
	var/poor = "seeding_test_poor"
	var/datum/seeding_ledger/real_ledger = SSseeding.ledger
	SSseeding.ledger = ledger
	SSseeding.round_picks -= list(ckey, poor)

	var/datum/seeding_record/R = ledger.get_record(ckey)
	var/cash_cost = seeding_picks_cost(list(SEEDING_PERK_CASH))
	R.credits = cash_cost + 15
	if(SSseeding.buy(ckey, list(SEEDING_PERK_CASH, "bogus")) || SSseeding.buy(ckey, list("pin")) || R.credits != cash_cost + 15)
		fail("Buying an unknown offer or a keepsake went through.")
	if(SSseeding.buy(ckey, list()))
		fail("Buying nothing went through.")
	if(!SSseeding.buy(ckey, list(SEEDING_PERK_CASH)))
		fail("Couldn't buy cash with [cash_cost + 15] credits.")
	if(R.credits != 15 || R.last_picks != SEEDING_PERK_CASH || !SSseeding.has_pick(ckey, SEEDING_PERK_CASH) || SSseeding.has_pick(ckey, SEEDING_PERK_RESPAWN))
		fail("Buying cash left credits [R.credits], last_picks [R.last_picks], picks [json_encode(SSseeding.round_picks[ckey])].")
	if(SSseeding.buy(ckey, list(SEEDING_PERK_CASH)) || R.credits != 15)
		fail("A second purchase in the same round went through.")
	ledger.records.Cut()
	R = ledger.get_record(ckey)
	if(R.credits != 15 || R.last_picks != SEEDING_PERK_CASH)
		fail("A purchase wasn't saved: credits [R.credits], last_picks [R.last_picks].")

	R = ledger.get_record(poor)
	R.credits = cash_cost - 1
	if(SSseeding.buy(poor, list(SEEDING_PERK_CASH)) || R.credits != cash_cost - 1 || SSseeding.has_pick(poor, SEEDING_PERK_CASH))
		fail("Buying cash with [cash_cost - 1] credits went through.")

	// Job priority hands jobs to its buyers, at every level, before anyone else. A mob's ckey drops the underscores, so use
	// its own.
	var/mob/buyer = new
	buyer.ckey = "seedingtestbuyer"
	var/mob/other = new
	other.ckey = "seedingtestother"
	var/list/both = list(other, buyer)
	SSseeding.round_picks[buyer.ckey] = list(SEEDING_PERK_PRIORITY)
	var/list/groups = SSseeding.priority_groups(both)
	var/list/first = groups.len == 2 ? groups[1] : list()
	var/list/second = groups.len == 2 ? groups[2] : list()
	if(first.len != 1 || first[1] != buyer || second.len != 1 || second[1] != other)
		fail("The job priority groups were [groups.len] group\s, expected the buyer and then the other player.")
	groups = SSseeding.priority_groups(both - buyer)
	first = groups.len == 1 ? groups[1] : list()
	if(first.len != 1 || first[1] != other)
		fail("With no buyer, the job priority groups were [groups.len] group\s, expected everyone in one.")

	// Antag priority gives a buyer the round's first antag pick, and no other.
	var/real_rolled = SSseeding.antag_slot_rolled
	var/real_slot = SSseeding.antag_slot_ckey
	SSseeding.reset_antag_slot()
	SSseeding.round_picks[buyer.ckey] = list(SEEDING_PERK_ANTAG)
	SSseeding.round_picks[ckey] = list(SEEDING_PERK_ANTAG, SEEDING_PERK_CASH)
	if(length(SSseeding.priority_groups(both)) != 1)
		fail("Antag priority also gave job priority.")
	if(SSseeding.pick_antag(both) != buyer || SSseeding.antag_slot_ckey != buyer.ckey)
		fail("The first antag pick didn't go to the buyer.")
	var/buyer_wins = 0
	for(var/i in 1 to 30)
		if(SSseeding.pick_antag(both) == buyer)
			buyer_wins++
	if(buyer_wins == 30) // a fair roll does this once in a billion
		fail("The buyer won every antag pick after the first.")

	// If no buyer is up for the first pick, it's a normal roll and the slot is gone.
	SSseeding.reset_antag_slot()
	if(SSseeding.pick_antag(list(other)) != other)
		fail("The first antag pick, which no buyer was up for, didn't go to the only candidate.")
	buyer_wins = 0
	for(var/i in 1 to 30)
		if(SSseeding.pick_antag(both) == buyer)
			buyer_wins++
	if(buyer_wins == 30 || SSseeding.antag_slot_ckey)
		fail("The antag priority slot carried on past a first pick no buyer was up for.")

	// A buyer who couldn't take the role after all opens the slot again.
	SSseeding.reset_antag_slot()
	SSseeding.pick_antag(both)
	SSseeding.release_antag_slot(buyer)
	if(SSseeding.pick_antag(both) != buyer || SSseeding.antag_slot_ckey != buyer.ckey)
		fail("The antag priority slot didn't open again after its buyer couldn't take the role.")

	// Everyone else who bought it gets their credits back, and the buyer who got the slot doesn't.
	R = ledger.get_record(ckey)
	var/before = R.credits
	SSseeding.refund_antag_priority()
	if(R.credits != before + seeding_picks_cost(list(SEEDING_PERK_ANTAG)) || SSseeding.has_pick(ckey, SEEDING_PERK_ANTAG) || !SSseeding.has_pick(ckey, SEEDING_PERK_CASH))
		fail("A buyer who didn't get the antag slot had [R.credits] credits after the refund, from [before], and picks [json_encode(SSseeding.round_picks[ckey])].")
	var/datum/seeding_record/winner = ledger.get_record(buyer.ckey)
	if(winner.credits || !SSseeding.has_pick(buyer.ckey, SEEDING_PERK_ANTAG))
		fail("The buyer who got the antag slot was refunded.")

	// Cash that couldn't be paid at round start, because the buyer started as a silicon or left, is refunded.
	SSseeding.cash_paid -= ckey
	before = R.credits
	SSseeding.settle_roundstart_picks(list())
	if(R.credits != before + cash_cost || SSseeding.has_pick(ckey, SEEDING_PERK_CASH))
		fail("A buyer whose cash couldn't be paid had [R.credits] credits after settling, from [before], and picks [json_encode(SSseeding.round_picks[ckey])].")
	if(winner.credits || !SSseeding.has_pick(buyer.ckey, SEEDING_PERK_ANTAG))
		fail("Settling the round start picks refunded a buyer who bought no cash.")
	SSseeding.antag_slot_rolled = real_rolled
	SSseeding.antag_slot_ckey = real_slot
	SSseeding.round_picks -= buyer.ckey
	qdel(buyer)
	qdel(other)

	SSseeding.round_picks -= list(ckey, poor)
	SSseeding.ledger = real_ledger

// Keepsakes are free: each one unlocks at a total earned this month, and the player can turn any of them off.
/datum/unit_test/seeding/proc/check_keepsakes(var/datum/seeding_ledger/ledger)
	var/datum/seeding_ledger/real_ledger = SSseeding.ledger
	SSseeding.ledger = ledger
	var/ckey = "seeding_test_wearer"
	var/list/first = seeding_keepsakes[1]
	var/list/second = seeding_keepsakes[2]
	var/datum/seeding_record/R = ledger.get_record(ckey)
	R.month = seeding_month()
	R.credits_month = first["unlock"] - 1
	if(length(SSseeding.keepsake_paths(ckey)))
		fail("A keepsake was handed out before it unlocked.")
	R.credits_month = first["unlock"]
	var/list/paths = SSseeding.keepsake_paths(ckey)
	if(paths.len != 1 || paths[1] != first["path"])
		fail("At [first["unlock"]] credits this month, the keepsakes were [json_encode(paths)], expected only the [first["id"]].")
	R.month = "1999-12"
	if(length(SSseeding.keepsake_paths(ckey)))
		fail("Credits earned in an earlier month unlocked a keepsake.")

	R.month = seeding_month()
	R.credits_month = second["unlock"]
	if(!SSseeding.set_keepsake(ckey, first["id"], FALSE) || SSseeding.set_keepsake(ckey, "bogus", FALSE))
		fail("Turning keepsakes off didn't work as it should: [R.keepsakes_off].")
	ledger.records.Cut()
	R = ledger.get_record(ckey)
	paths = SSseeding.keepsake_paths(ckey)
	if(R.keepsakes_off != first["id"] || paths.len != 1 || paths[1] != second["path"])
		fail("With the [first["id"]] turned off, the keepsakes were [json_encode(paths)] and off was [R.keepsakes_off].")
	SSseeding.set_keepsake(ckey, first["id"], TRUE)
	if(length(SSseeding.keepsake_paths(ckey)) != 2 || R.keepsakes_off != "")
		fail("Turning the [first["id"]] back on didn't hand it out again: off was [R.keepsakes_off].")
	SSseeding.ledger = real_ledger

// A respawning player can't come back as a character already played this round, whatever the capitals.
/datum/unit_test/seeding/proc/check_respawn_names()
	var/name = "Seeding Test-Name"
	if(respawn_name_taken(name))
		fail("A name nobody has played was taken.")
	note_character_name(name)
	if(!respawn_name_taken("seeding test-name"))
		fail("A name played this round was free to respawn as.")
	round_character_names -= lowertext(name)
