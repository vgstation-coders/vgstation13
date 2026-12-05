// The Overtime Credits window (tgui/packages/tgui/interfaces/OvertimeCredits.tsx).
// Opens from the lobby panel, from OOC > Overtime Credits, and by itself in the lobby once per play session while the
// server is under the target. Its data only changes once a minute, so fire() pushes updates instead of autoupdating.

/datum/subsystem/seeding/ui_state(mob/user)
	return always_state

/datum/subsystem/seeding/var/list/ui_opening = list() // "\ref[mob]" -> world.time until which its window counts as opening

/datum/subsystem/seeding/tgui_interact(mob/user, datum/tgui/ui)
	if(!config.seeding_incentives)
		return
	ui = SStgui.try_update_ui(user, src, ui)
	if(ui)
		return
	// Opening can sleep while assets are sent, and a UI only counts as open once that's done. Without this guard, clicking
	// the lobby link while the automatic popup is still loading opens a second window.
	var/key = "\ref[user]"
	if(world.time < ui_opening[key])
		return
	ui_opening[key] = world.time + 10 SECONDS
	ui = new(user, src, "OvertimeCredits")
	ui.set_autoupdate(FALSE)
	ui.open()
	ui_opening -= key

/datum/subsystem/seeding/ui_static_data(mob/user)
	var/list/offers = list()
	for(var/list/offer in seeding_offers)
		offers += list(list(
			"id" = offer["id"],
			"cost" = offer["cost"],
			"name" = offer["name"],
			"tip" = seeding_perk_tip(offer["id"]),
		))
	var/list/keepsakes = list()
	for(var/list/keepsake in seeding_keepsakes)
		var/obj/item/path = keepsake["path"]
		keepsakes += list(list(
			"id" = keepsake["id"],
			"unlock" = keepsake["unlock"],
			"name" = capitalize(initial(path.name)),
			"tip" = initial(path.desc),
		))
	return list(
		"softCap" = config.seeding_soft_cap,
		"minAccountAge" = config.seeding_min_account_age,
		"tiers" = seeding_rate_tiers(config.seeding_target, config.seeding_low_pop),
		"offers" = offers,
		"keepsakes" = keepsakes,
	)

/datum/subsystem/seeding/ui_data(mob/user)
	var/client/C = user.client
	var/datum/seeding_record/R = C && ledger.get_record(C.ckey)
	var/list/unavailable = list()
	for(var/list/offer in seeding_offers)
		var/reason = unavailable_reason(offer["id"])
		if(reason)
			unavailable[offer["id"]] = reason
	return list(
		"activePlayers" = active_players,
		"eligible" = C ? is_eligible(C) : FALSE,
		"credits" = R ? round(R.credits) : 0,
		"earnedToday" = R ? round(R.earned_on(seeding_day())) : 0,
		"earnedMonth" = R ? round(R.earned_in(seeding_month())) : 0,
		"submitted" = C && round_picks[C.ckey], // null until the player submits this round
		"lastPicks" = R ? (seeding_sort_picks(splittext(R.last_picks, ",")) || list()) : list(),
		"keepsakesOff" = R ? seeding_keepsake_ids(R.keepsakes_off) : list(),
		"unavailable" = length(unavailable) ? unavailable : null,
		"blocked" = submit_blocker(user),
	)

/datum/subsystem/seeding/ui_act(action, list/params, datum/tgui/ui, datum/ui_state/state)
	. = ..()
	if(.)
		return
	switch(action)
		if("submit")
			if(!submit_picks(ui.user, params["picks"]))
				to_chat(ui.user, "<span class='warning'>Your Overtime Credits picks couldn't be locked in.</span>")
			return TRUE
		if("keepsake")
			if(config.seeding_incentives && ui.user.client)
				set_keepsake(ui.user.ckey, params["id"], !!params["on"])
			return TRUE

/datum/subsystem/seeding/proc/on_lobby_login(var/mob/new_player/player)
	if(!config.seeding_incentives || !player.client)
		return
	var/datum/seeding_record/R = ledger.get_record(player.ckey)
	if(!R || SEEDING_NOW_MINUTES - R.last_seen <= SEEDING_SESSION_GAP)
		return // still the same play session, e.g. back in the lobby after a round restart
	active_players = length(count_active_clients()) // the count may be a minute old, or not taken yet after a reboot
	if(active_players >= config.seeding_target)
		return
	tgui_interact(player)
