// Hand-written links must only do what the pAI menus offer.

/datum/unit_test/pai_href
	abstract_type = /datum/unit_test/pai_href
	var/turf/near_loc
	var/turf/far_loc
	var/datum/paiController/controller
	// Observers make_candidate() added to player_list
	var/list/added_players = list()

/datum/unit_test/pai_href/New()
	..()
	near_loc = run_loc_bottom_left
	far_loc = get_test_turf(0, 5) // Out of reach of near_loc
	controller = allocate(/datum/paiController)

/datum/unit_test/pai_href/Destroy()
	player_list -= added_players
	added_players = null
	return ..()

// A pAI inside a card, with the toggle-able universal translator installed.
/datum/unit_test/pai_href/proc/make_pai(turf/where)
	var/obj/item/device/paicard/card = allocate(/obj/item/device/paicard, where)
	var/mob/living/silicon/pai/pai = allocate(/mob/living/silicon/pai, card)
	card.setPersonality(pai)
	pai.software += SOFT_UT
	return pai

/datum/unit_test/pai_href/proc/make_candidate(key, ready = TRUE, observer = TRUE)
	var/datum/paiCandidate/candidate = new()
	candidate.key = key
	candidate.name = key
	candidate.ready = ready
	controller.pai_candidates += candidate
	if(observer)
		var/mob/dead/observer/O = allocate(/mob/dead/observer)
		O.key = key
		player_list += O
		added_players += O
	return candidate

/datum/unit_test/pai_href/proc/download(obj/item/device/paicard/card, datum/paiCandidate/candidate, mob/clicker)
	usr = clicker
	controller.Topic("", list("download" = "1", "candidate" = "\ref[candidate]", "device" = "\ref[card]"))
	usr = null

/datum/unit_test/pai_href/other_mob_cannot_drive_menu/start()
	var/mob/living/silicon/pai/pai = make_pai(near_loc)
	var/mob/living/carbon/human/other = allocate(/mob/living/carbon/human, near_loc)
	var/before = pai.universal_understand
	var/screen_before = pai.screen

	usr = other
	pai.Topic("", list("software" = SOFT_UT, "sub" = "0", "toggle" = "1"))
	usr = null
	TEST_ASSERT_EQUAL(pai.universal_understand, before, "Another mob toggled the pAI's universal translator.")
	TEST_ASSERT_EQUAL(pai.screen, screen_before, "Another mob changed the pAI's screen.")

	usr = pai
	pai.Topic("", list("software" = SOFT_UT, "sub" = "0", "toggle" = "1"))
	usr = null
	TEST_ASSERT_EQUAL(pai.universal_understand, !before, "The pAI could not toggle its own universal translator.")

/datum/unit_test/pai_href/buy_installed_software_refused/start()
	var/mob/living/silicon/pai/pai = make_pai(near_loc)
	var/target = SOFT_UT
	var/cost = pai.available_software[target]
	pai.ram = cost
	usr = pai
	pai.Topic("", list("software" = SOFT_BY, "sub" = "1", "buy" = target))
	usr = null
	// Already installed in make_pai(): no RAM spent, no duplicate entry.
	TEST_ASSERT_EQUAL(pai.ram, cost, "Buying software the pAI already has spent RAM.")
	var/copies = 0
	for(var/installed in pai.software)
		if(installed == target)
			copies++
	TEST_ASSERT_EQUAL(copies, 1, "Buying software the pAI already has installed it twice.")

/datum/unit_test/pai_href/paicard_wires_bounds/start()
	var/mob/living/silicon/pai/pai = make_pai(near_loc)
	var/obj/item/device/paicard/card = pai.card
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human, near_loc)
	usr = user
	var/wires_before = pai.radio.wires.wires_status
	card.Topic("", list("wires" = "[WIRE_SIGNAL]"))
	card.Topic("", list("wires" = "99999"))
	card.Topic("", list("wires" = "-1"))
	var/wires_after_bad = pai.radio.wires.wires_status
	card.Topic("", list("wires" = "[WIRE_TRANSMIT]"))
	usr = null
	TEST_ASSERT_EQUAL(wires_after_bad, wires_before, "Cutting wires that are not on the pAI card's panel changed its radio wires.")
	TEST_ASSERT(pai.radio.wires.IsIndexCut(WIRE_TRANSMIT), "the transmit wire offered on the pAI card's panel could not be cut")

/datum/unit_test/pai_href/download_bad_device_ref/start()
	var/datum/paiCandidate/candidate = make_candidate("pai_ut_bad_device")
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human, near_loc)
	usr = user
	// A reference that is not a card: used to runtime on card.pai.
	controller.Topic("", list("download" = "1", "candidate" = "\ref[candidate]", "device" = "\ref[user]"))
	controller.Topic("", list("download" = "1", "candidate" = "\ref[user]", "device" = "not a ref"))
	usr = null
	TEST_ASSERT(candidate in controller.pai_candidates, "a download to something that is not a pAI card used up the candidate")

/datum/unit_test/pai_href/download_checks/start()
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human, near_loc)
	var/obj/item/device/paicard/card = allocate(/obj/item/device/paicard, near_loc)
	card.looking_for_personality = TRUE

	// Not ready.
	var/datum/paiCandidate/candidate = make_candidate("pai_ut_unready", ready = FALSE)
	download(card, candidate, user)
	TEST_ASSERT_NULL(card.pai, "a candidate who is not ready was downloaded")

	// Candidate that is no longer in the list.
	candidate = make_candidate("pai_ut_unlisted")
	controller.pai_candidates -= candidate
	download(card, candidate, user)
	TEST_ASSERT_NULL(card.pai, "a candidate who is no longer listed was downloaded")

	// Player now in a living mob, not a connected observer (the stale link case).
	candidate = make_candidate("pai_ut_living", observer = FALSE)
	var/mob/living/carbon/human/living_player = allocate(/mob/living/carbon/human, near_loc)
	living_player.key = candidate.key
	download(card, candidate, user)
	TEST_ASSERT_NULL(card.pai, "a candidate who is now alive in a body was downloaded")
	TEST_ASSERT_EQUAL(living_player.key, candidate.key, "A download took a living player out of their body.")

	// Card that is not looking for a personality.
	candidate = make_candidate("pai_ut_not_looking")
	card.looking_for_personality = FALSE
	download(card, candidate, user)
	TEST_ASSERT_NULL(card.pai, "a candidate was downloaded into a card that is not looking for a personality")
	card.looking_for_personality = TRUE

	// Clicker out of reach of the card.
	var/mob/living/carbon/human/far_user = allocate(/mob/living/carbon/human, far_loc)
	download(card, candidate, far_user)
	TEST_ASSERT_NULL(card.pai, "a candidate was downloaded by someone out of reach of the card")

	// Control: everything valid.
	download(card, candidate, user)
	if(card.pai)
		allocated += card.pai // Made by the download
	TEST_ASSERT_NOTNULL(card.pai, "a valid download did not put a pAI in the card")
	TEST_ASSERT(!(candidate in controller.pai_candidates), "a downloaded candidate is still listed")

/datum/unit_test/pai_href/new_candidate_must_be_own/start()
	var/datum/paiCandidate/candidate = make_candidate("pai_ut_owner", ready = FALSE, observer = FALSE)
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human, near_loc)
	user.key = "pai_ut_intruder"

	usr = user
	controller.Topic("", list("new" = "1", "candidate" = "\ref[candidate]", "option" = "submit"))
	controller.Topic("", list("new" = "1", "candidate" = "\ref[user]", "option" = "submit"))
	controller.Topic("", list("new" = "1", "option" = "submit"))
	var/ready_after_intruder = candidate.ready

	user.key = candidate.key
	controller.Topic("", list("new" = "1", "candidate" = "\ref[candidate]", "option" = "submit"))
	usr = null
	TEST_ASSERT_EQUAL(ready_after_intruder, FALSE, "Another player submitted someone else's pAI candidate.")
	TEST_ASSERT_EQUAL(candidate.ready, TRUE, "A player could not submit their own pAI candidate.")
