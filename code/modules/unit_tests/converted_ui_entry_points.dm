// The NanoUI conversion left a few entry points calling the old ui_interact()
// instead of tgui_interact(), which is a silent no-op now that NanoUI's proc is
// empty. These tests drive the real click/link paths and spy on tgui_interact.

/obj/machinery/embedded_controller/radio/airlock_controller/unit_test_spy
	var/opened = FALSE

/obj/machinery/embedded_controller/radio/airlock_controller/unit_test_spy/tgui_interact(mob/user, datum/tgui/ui)
	opened = TRUE

/datum/unit_test/airlock_console_click_opens_tgui/start()
	var/mob/living/carbon/human/tester = allocate(/mob/living/carbon/human)
	var/obj/machinery/embedded_controller/radio/airlock_controller/unit_test_spy/console = allocate(/obj/machinery/embedded_controller/radio/airlock_controller/unit_test_spy)
	console.build = 2
	console.attack_hand(tester)
	// Clicking an airlock console must reach tgui_interact.
	TEST_ASSERT_EQUAL(console.opened, TRUE, "Clicking an airlock console did not open its window.")

/obj/machinery/portable_atmospherics/scrubber/unit_test_spy
	var/opened = FALSE

/obj/machinery/portable_atmospherics/scrubber/unit_test_spy/tgui_interact(mob/user, datum/tgui/ui)
	opened = TRUE

/datum/unit_test/clarke_scrubber_opens_tgui/start()
	var/mob/living/carbon/human/driver = allocate(/mob/living/carbon/human)
	var/obj/mecha/working/clarke/mech = allocate(/obj/mecha/working/clarke)
	var/obj/machinery/portable_atmospherics/scrubber/unit_test_spy/scrubber = allocate(/obj/machinery/portable_atmospherics/scrubber/unit_test_spy)
	mech.scrubber = scrubber
	mech.occupant = driver
	usr = driver
	mech.Topic("", list("scrubber_interface" = 1))
	usr = null
	// The Clarke scrubber button must reach tgui_interact.
	var/opened = scrubber.opened
	// Deleting the mech lets its occupant out, and the driver is deleted before the mech is.
	mech.occupant = null
	TEST_ASSERT_EQUAL(opened, TRUE, "The Clarke scrubber button did not open the window.")

/datum/xgm_data/unit_test_spy
	var/opened = FALSE

/datum/xgm_data/unit_test_spy/tgui_interact(mob/user, datum/tgui/ui)
	opened = TRUE

// The xgm_panel link is gated behind /datum/admins/Topic's admin checks, which
// need a real connected admin client, so the test drives the proc the link calls.
/datum/unit_test/xgm_admin_link_opens_tgui/start()
	var/mob/living/carbon/human/admin = allocate(/mob/living/carbon/human)
	var/datum/xgm_data/unit_test_spy/spy = allocate(/datum/xgm_data/unit_test_spy)
	var/datum/xgm_data/real_xgm = XGM
	XGM = spy
	open_xgm_panel(admin)
	XGM = real_xgm
	TEST_ASSERT_EQUAL(spy.opened, TRUE, "The XGM panel link did not open the window.")

/datum/song/unit_test_spy
	var/opened = FALSE

/datum/song/unit_test_spy/tgui_interact(mob/user, datum/tgui/ui)
	opened = TRUE

// The instrument windows live on the item's /datum/song, so the item's own click
// and use-in-hand paths have to forward to it.
/datum/unit_test/handheld_instrument_opens_song_ui/start()
	var/mob/living/carbon/human/player = allocate(/mob/living/carbon/human)
	var/obj/item/device/instrument/violin/instrument = allocate(/obj/item/device/instrument/violin)
	QDEL_NULL(instrument.song)
	var/datum/song/unit_test_spy/spy = allocate(/datum/song/unit_test_spy, "violin", instrument)
	instrument.song = spy
	instrument.attack_self(player)
	TEST_ASSERT_EQUAL(spy.opened, TRUE, "Using the instrument did not open the song window.")

/datum/unit_test/space_piano_opens_song_ui/start()
	var/mob/living/carbon/human/player = allocate(/mob/living/carbon/human)
	var/obj/structure/piano/piano = allocate(/obj/structure/piano)
	QDEL_NULL(piano.song)
	var/datum/song/unit_test_spy/spy = allocate(/datum/song/unit_test_spy, "piano", piano)
	piano.song = spy
	piano.attack_hand(player)
	TEST_ASSERT_EQUAL(spy.opened, TRUE, "Using the piano did not open the song window.")

/datum/unit_test/id_computer_skin_requires_auth_and_whitelist/start()
	var/obj/machinery/computer/card/console = allocate(/obj/machinery/computer/card)
	console.stat = 0
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human)
	var/obj/item/weapon/card/id/card = allocate(/obj/item/weapon/card/id, console)
	var/original_skin = card.icon_state
	console.modify = card

	parity_click(console, "skin", list("skin_target" = "gold"), user)
	TEST_ASSERT_EQUAL(card.icon_state, original_skin, "An unauthenticated user changed an ID card skin.")

	var/obj/item/weapon/card/id/hop_id = allocate(/obj/item/weapon/card/id, console)
	hop_id.access = list(access_change_ids)
	console.scan = hop_id

	parity_click(console, "skin", list("skin_target" = "nonexistent_icon_state"), user)
	TEST_ASSERT_EQUAL(card.icon_state, original_skin, "An authenticated user applied a skin outside the card_skins whitelist.")

	parity_click(console, "skin", list("skin_target" = "gold"), user)
	TEST_ASSERT_EQUAL(card.icon_state, "gold", "An authenticated user could not apply a valid card skin.")

/datum/unit_test/state_laws_repopulates_after_reset_and_toggle/start()
	var/mob/living/silicon/ai/ai_mob = allocate(/mob/living/silicon/ai, run_loc_bottom_left, null, null, TRUE)

	var/list/initial_data = ai_mob.ui_data(ai_mob)
	TEST_ASSERT(length(initial_data["selected_laws"]), "StateLaws ui_data started with an empty law list.")

	parity_click(ai_mob, "toggle_mode", list(), ai_mob)
	var/list/toggled_data = ai_mob.ui_data(ai_mob)
	TEST_ASSERT(length(toggled_data["selected_laws"]), "Toggling StateLaws mode wiped selected_laws to empty/null.")

	parity_click(ai_mob, "reset_laws", list(), ai_mob)
	var/list/reset_data = ai_mob.ui_data(ai_mob)
	TEST_ASSERT(length(reset_data["selected_laws"]), "Resetting StateLaws wiped selected_laws to empty/null.")

/datum/unit_test/unpowered_disposal_still_allows_eject/start()
	var/obj/machinery/disposal/bin = allocate(/obj/machinery/disposal)
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human)
	var/obj/item/weapon/card/id/item = allocate(/obj/item/weapon/card/id, bin)

	bin.stat |= NOPOWER
	bin.mode = -1
	TEST_ASSERT_EQUAL(bin.can_act(user), TRUE, "An unpowered disposal unit refused can_act().")

	parity_click(bin, "eject", list(), user)
	TEST_ASSERT(item.loc != bin, "Ejecting from an unpowered disposal unit left the item stuck inside.")

/datum/unit_test/apprentice_contract_rejects_invalid_params/start()
	var/obj/item/wizard_apprentice_contract/contract = allocate(/obj/item/wizard_apprentice_contract)
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human)

	TEST_ASSERT_EQUAL(parity_click(contract, "set_gender", list("set_gender" = "invalid"), user), FALSE, "Apprentice contract accepted an invalid gender value.")
	TEST_ASSERT_EQUAL(parity_click(contract, "summon", list("summon" = "invalid_setup"), user), FALSE, "Apprentice contract accepted an invalid summon setup.")
	TEST_ASSERT_EQUAL(contract.polling_ghosts, FALSE, "Invalid summon setup still started polling ghosts.")

/datum/unit_test/html_interface_icon_assets_exist/start()
	var/list/required_icons = list(
		"nano/images/uiIcons16.png",
		"nano/images/uiIcons16Green.png",
		"nano/images/uiIcons16Orange.png",
		"nano/images/uiIcons16Red.png",
		"nano/images/uiIcons24.png",
		"nano/images/uiLinkPendingIcon.gif",
	)
	for(var/path in required_icons)
		TEST_ASSERT(fexists(path), "Missing html_interface icon asset: [path]")
