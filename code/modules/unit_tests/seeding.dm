// Overtime Credits: earning rates and tiers, population steps, what credits buy, and the SQLite ledger.
/datum/unit_test/seeding/start()
	check_rates()
	check_steps()
	check_offers()
	check_ledger()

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
		if(!offer["path"] && !seeding_perk_tip(offer["id"]))
			fail("Perk [offer["id"]] has no tooltip.")

	// Picks come back in offer order; anything unknown spoils the lot.
	var/list/sorted = seeding_sort_picks(list("hoodie", SEEDING_PERK_PRIORITY, "pin"))
	if(json_encode(sorted) != json_encode(list(SEEDING_PERK_PRIORITY, "pin", "hoodie")))
		fail("seeding_sort_picks gave [json_encode(sorted)].")
	if(!isnull(seeding_sort_picks(list("pin", "bogus"))) || !isnull(seeding_sort_picks("pin")))
		fail("seeding_sort_picks accepted an unknown offer.")
	if(seeding_picks_cost(list("pin", "armband")) != 40)
		fail("The pin and armband didn't cost 40.")
	var/list/paths = seeding_keepsake_paths(list(SEEDING_PERK_RESPAWN, "armband"))
	if(paths.len != 1 || paths[1] != /obj/item/clothing/accessory/armband/linen/graveyard_shift)
		fail("Keepsakes for a respawn and the armband were [json_encode(paths)], expected only the armband.")
	if(length(seeding_keepsake_paths(null)))
		fail("A player with no picks got keepsakes.")

	// Every keepsake has its own sprite, and a worn one.
	for(var/obj/item/clothing/path as anything in seeding_keepsake_paths(ids))
		var/state = initial(path.icon_state)
		if(!icon_exists(initial(path.icon), state))
			fail("[path] has no \"[state]\" sprite in [initial(path.icon)].")
		var/worn_icon = 'icons/mob/suit.dmi'
		if(ispath(path, /obj/item/clothing/accessory))
			var/obj/item/clothing/accessory/accessory = path
			worn_icon = initial(accessory.worn_icon)
			state = initial(accessory._color) || state
		else if(ispath(path, /obj/item/clothing/head))
			worn_icon = 'icons/mob/head.dmi'
		if(!icon_exists(worn_icon, state))
			fail("[path] has no worn \"[state]\" sprite in [worn_icon].")

/datum/unit_test/seeding/proc/check_ledger()
	var/db_file = "data/seeding_unit_test.sqlite"
	fdel(db_file)
	for(var/sql in seeding_schema_sql())
		var/database/query/create = new
		create.Add(sql)
		if(!create.Execute(db_file))
			fail("Couldn't create the ledger tables: [create.ErrorMsg()]")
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
	R.credits = 12.5
	R.lifetime_minutes = 130
	R.last_picks = "pin,hoodie"
	if(!ledger.save_record(R))
		fail("Couldn't save a ledger record.")
	ledger.records.Cut()
	R = ledger.get_record(ckey)
	if(R.credits != 12.5 || R.lifetime_minutes != 130 || R.day != "2026-12-03" || R.last_picks != "pin,hoodie")
		fail("The ledger record didn't survive a reload: credits [R.credits], minutes [R.lifetime_minutes], day [R.day], last_picks [R.last_picks].")

	ledger.record_step("2026-12-03", 5, 6, 0)
	ledger.record_step("2026-12-03", 5, 7, 0)
	ledger.record_step("2026-12-03", 10, 11, 0)
	var/list/steps = ledger.steps_reached("2026-12-03")
	if(steps.len != 2 || !(5 in steps) || !(10 in steps))
		fail("steps_reached gave [json_encode(steps)], expected 5 and 10.")
	if(length(ledger.steps_reached("2026-12-04")))
		fail("Steps from one day showed up on the next.")

	check_buying(ledger, ckey)
	fdel(db_file)

// Buying through SSseeding, pointed at the test ledger. Keepsakes only, since perks depend on the round and the config.
/datum/unit_test/seeding/proc/check_buying(var/datum/seeding_ledger/ledger, var/ckey)
	var/poor = "seeding_test_poor"
	var/datum/seeding_ledger/real_ledger = SSseeding.ledger
	SSseeding.ledger = ledger
	SSseeding.round_picks -= list(ckey, poor)

	var/datum/seeding_record/R = ledger.get_record(ckey)
	R.credits = 55
	if(SSseeding.buy(ckey, list("pin", "bogus")) || R.credits != 55)
		fail("Buying an unknown offer went through.")
	if(SSseeding.buy(ckey, list()))
		fail("Buying nothing went through.")
	if(!SSseeding.buy(ckey, list("armband", "pin")))
		fail("Couldn't buy the pin and armband with 55 credits.")
	if(R.credits != 15 || R.last_picks != "pin,armband" || !SSseeding.has_pick(ckey, "armband") || SSseeding.has_pick(ckey, "hoodie"))
		fail("Buying the pin and armband left credits [R.credits], last_picks [R.last_picks], picks [json_encode(SSseeding.round_picks[ckey])].")
	if(SSseeding.buy(ckey, list("beanie")) || R.credits != 15)
		fail("A second purchase in the same round went through.")
	ledger.records.Cut()
	R = ledger.get_record(ckey)
	if(R.credits != 15 || R.last_picks != "pin,armband")
		fail("A purchase wasn't saved: credits [R.credits], last_picks [R.last_picks].")

	R = ledger.get_record(poor)
	var/short = seeding_picks_cost(list("hoodie")) - 1
	R.credits = short
	if(SSseeding.buy(poor, list("hoodie")) || R.credits != short || SSseeding.has_pick(poor, "hoodie"))
		fail("Buying the hoodie with [short] credits went through.")

	// Perks put their buyers first, and only for the perk they bought. A mob's ckey drops the underscores, so use its own.
	var/mob/buyer = new
	buyer.ckey = "seedingtestbuyer"
	var/mob/other = new
	other.ckey = "seedingtestother"
	SSseeding.round_picks[buyer.ckey] = list(SEEDING_PERK_ANTAG)
	var/list/both = list(other, buyer)
	var/list/pool = SSseeding.priority_pool(both, SEEDING_PERK_ANTAG)
	if(pool.len != 1 || pool[1] != buyer)
		fail("The antag priority pool was [pool.len] mob\s, expected only the buyer.")
	if(SSseeding.priority_pool(both) != both)
		fail("Antag priority also gave job priority.")
	var/list/ordered = SSseeding.prioritize(both, SEEDING_PERK_ANTAG)
	if(ordered[1] != buyer)
		fail("Antag priority didn't put the buyer first.")
	SSseeding.round_picks -= buyer.ckey
	qdel(buyer)
	qdel(other)

	SSseeding.round_picks -= list(ckey, poor)
	SSseeding.ledger = real_ledger
