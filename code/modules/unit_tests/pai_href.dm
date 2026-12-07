// Hand-written links must only do what the pAI menus offer.

/datum/unit_test/pai_href
	var/turf/near_loc
	var/turf/far_loc
	var/datum/paiController/controller
	var/list/junk = list()

/datum/unit_test/pai_href/start()

/datum/unit_test/pai_href/New()
	..()
	near_loc = locate(100, 100, 1)
	far_loc = locate(100, 105, 1)
	controller = new()

/datum/unit_test/pai_href/Destroy()
	for(var/mob/M in player_list)
		if(M in junk)
			player_list -= M
	for(var/atom/movable/A in junk)
		qdel(A)
	junk.Cut()
	qdel(controller)
	controller = null
	..()

// A pAI inside a card, with the toggle-able universal translator installed.
/datum/unit_test/pai_href/proc/make_pai(turf/where)
	var/obj/item/device/paicard/card = new(where)
	var/mob/living/silicon/pai/pai = new(card)
	card.setPersonality(pai)
	pai.software += SOFT_UT
	junk += list(card, pai)
	return pai

/datum/unit_test/pai_href/proc/make_candidate(key, ready = TRUE, observer = TRUE)
	var/datum/paiCandidate/candidate = new()
	candidate.key = key
	candidate.name = key
	candidate.ready = ready
	controller.pai_candidates += candidate
	if(observer)
		var/mob/dead/observer/O = new()
		O.key = key
		player_list += O
		junk += O
	return candidate

/datum/unit_test/pai_href/proc/download(obj/item/device/paicard/card, datum/paiCandidate/candidate, mob/clicker)
	usr = clicker
	controller.Topic("", list("download" = "1", "candidate" = "\ref[candidate]", "device" = "\ref[card]"))
	usr = null

/datum/unit_test/pai_href/other_mob_cannot_drive_menu/start()
	var/mob/living/silicon/pai/pai = make_pai(near_loc)
	var/mob/living/carbon/human/other = new(near_loc)
	junk += other
	var/before = pai.universal_understand
	var/screen_before = pai.screen

	usr = other
	pai.Topic("", list("software" = SOFT_UT, "sub" = "0", "toggle" = "1"))
	assert_eq(pai.universal_understand, before)
	assert_eq(pai.screen, screen_before)

	usr = pai
	pai.Topic("", list("software" = SOFT_UT, "sub" = "0", "toggle" = "1"))
	assert_eq(pai.universal_understand, !before)
	usr = null

/datum/unit_test/pai_href/buy_installed_software_refused/start()
	var/mob/living/silicon/pai/pai = make_pai(near_loc)
	var/target = SOFT_UT
	var/cost = pai.available_software[target]
	pai.ram = cost
	usr = pai
	pai.Topic("", list("software" = SOFT_BY, "sub" = "1", "buy" = target))
	usr = null
	// Already installed in make_pai(): no RAM spent, no duplicate entry.
	assert_eq(pai.ram, cost)
	var/copies = 0
	for(var/installed in pai.software)
		if(installed == target)
			copies++
	assert_eq(copies, 1)
/datum/unit_test/pai_href/paicard_wires_bounds/start()
	var/mob/living/silicon/pai/pai = make_pai(near_loc)
	var/obj/item/device/paicard/card = pai.card
	var/mob/living/carbon/human/user = new(near_loc)
	junk += user
	usr = user
	var/wires_before = pai.radio.wires.wires_status
	card.Topic("", list("wires" = "[WIRE_SIGNAL]"))
	card.Topic("", list("wires" = "99999"))
	card.Topic("", list("wires" = "-1"))
	assert_eq(pai.radio.wires.wires_status, wires_before)
	card.Topic("", list("wires" = "[WIRE_TRANSMIT]"))
	assert_eq(pai.radio.wires.IsIndexCut(WIRE_TRANSMIT) ? TRUE : FALSE, TRUE)
	usr = null

/datum/unit_test/pai_href/download_bad_device_ref/start()
	var/datum/paiCandidate/candidate = make_candidate("pai_ut_bad_device")
	var/mob/living/carbon/human/user = new(near_loc)
	junk += user
	usr = user
	// A reference that is not a card: used to runtime on card.pai.
	controller.Topic("", list("download" = "1", "candidate" = "\ref[candidate]", "device" = "\ref[user]"))
	controller.Topic("", list("download" = "1", "candidate" = "\ref[user]", "device" = "not a ref"))
	usr = null
	assert_eq((candidate in controller.pai_candidates) ? TRUE : FALSE, TRUE)

/datum/unit_test/pai_href/download_checks/start()
	var/mob/living/carbon/human/user = new(near_loc)
	junk += user
	var/obj/item/device/paicard/card = new(near_loc)
	card.looking_for_personality = TRUE
	junk += card

	// Not ready.
	var/datum/paiCandidate/candidate = make_candidate("pai_ut_unready", ready = FALSE)
	download(card, candidate, user)
	assert_eq(card.pai, null)

	// Candidate that is no longer in the list.
	candidate = make_candidate("pai_ut_unlisted")
	controller.pai_candidates -= candidate
	download(card, candidate, user)
	assert_eq(card.pai, null)

	// Player now in a living mob, not a connected observer (the stale link case).
	candidate = make_candidate("pai_ut_living", observer = FALSE)
	var/mob/living/carbon/human/living_player = new(near_loc)
	living_player.key = candidate.key
	junk += living_player
	download(card, candidate, user)
	assert_eq(card.pai, null)
	assert_eq(living_player.key, candidate.key)

	// Card that is not looking for a personality.
	candidate = make_candidate("pai_ut_not_looking")
	card.looking_for_personality = FALSE
	download(card, candidate, user)
	assert_eq(card.pai, null)
	card.looking_for_personality = TRUE

	// Clicker out of reach of the card.
	var/mob/living/carbon/human/far_user = new(far_loc)
	junk += far_user
	download(card, candidate, far_user)
	assert_eq(card.pai, null)

	// Control: everything valid.
	download(card, candidate, user)
	assert_eq(isnull(card.pai), FALSE)
	assert_eq((candidate in controller.pai_candidates) ? TRUE : FALSE, FALSE)
	if(card.pai)
		junk += card.pai

/datum/unit_test/pai_href/new_candidate_must_be_own/start()
	var/datum/paiCandidate/candidate = make_candidate("pai_ut_owner", ready = FALSE, observer = FALSE)
	var/mob/living/carbon/human/user = new(near_loc)
	junk += user
	user.key = "pai_ut_intruder"

	usr = user
	controller.Topic("", list("new" = "1", "candidate" = "\ref[candidate]", "option" = "submit"))
	controller.Topic("", list("new" = "1", "candidate" = "\ref[user]", "option" = "submit"))
	controller.Topic("", list("new" = "1", "option" = "submit"))
	assert_eq(candidate.ready, FALSE)

	user.key = candidate.key
	controller.Topic("", list("new" = "1", "candidate" = "\ref[candidate]", "option" = "submit"))
	usr = null
	assert_eq(candidate.ready, TRUE)
