// The NanoUI conversion left a few entry points calling the old ui_interact()
// instead of tgui_interact(), which is a silent no-op now that NanoUI's proc is
// empty. These tests drive the real click/link paths and spy on tgui_interact.

/obj/machinery/embedded_controller/radio/airlock_controller/unit_test_spy
	var/opened = FALSE

/obj/machinery/embedded_controller/radio/airlock_controller/unit_test_spy/tgui_interact(mob/user, datum/tgui/ui)
	opened = TRUE

/datum/unit_test/airlock_console_click_opens_tgui/start()
	var/mob/living/carbon/human/tester = new(run_loc_bottom_left)
	var/obj/machinery/embedded_controller/radio/airlock_controller/unit_test_spy/console = new(run_loc_bottom_left)
	console.build = 2
	console.attack_hand(tester)
	// Clicking an airlock console must reach tgui_interact.
	assert_eq(console.opened, TRUE)

/obj/machinery/portable_atmospherics/scrubber/unit_test_spy
	var/opened = FALSE

/obj/machinery/portable_atmospherics/scrubber/unit_test_spy/tgui_interact(mob/user, datum/tgui/ui)
	opened = TRUE

/datum/unit_test/clarke_scrubber_opens_tgui/start()
	var/mob/living/carbon/human/driver = new(run_loc_bottom_left)
	var/obj/mecha/working/clarke/mech = new(run_loc_bottom_left)
	var/obj/machinery/portable_atmospherics/scrubber/unit_test_spy/scrubber = new(run_loc_bottom_left)
	mech.scrubber = scrubber
	mech.occupant = driver
	usr = driver
	mech.Topic("", list("scrubber_interface" = 1))
	usr = null
	// The Clarke scrubber button must reach tgui_interact.
	assert_eq(scrubber.opened, TRUE)

/datum/xgm_data/unit_test_spy
	var/opened = FALSE

/datum/xgm_data/unit_test_spy/tgui_interact(mob/user, datum/tgui/ui)
	opened = TRUE

// The xgm_panel link is gated behind /datum/admins/Topic's admin checks, which
// need a real connected admin client, so the test drives the proc the link calls.
/datum/unit_test/xgm_admin_link_opens_tgui/start()
	var/mob/living/carbon/human/admin = new(run_loc_bottom_left)
	var/datum/xgm_data/unit_test_spy/spy = new()
	var/datum/xgm_data/real_xgm = XGM
	XGM = spy
	open_xgm_panel(admin)
	XGM = real_xgm
	assert_eq(spy.opened, TRUE)
	qdel(admin)

/datum/song/unit_test_spy
	var/opened = FALSE

/datum/song/unit_test_spy/tgui_interact(mob/user, datum/tgui/ui)
	opened = TRUE

// The instrument windows live on the item's /datum/song, so the item's own click
// and use-in-hand paths have to forward to it.
/datum/unit_test/handheld_instrument_opens_song_ui/start()
	var/mob/living/carbon/human/player = new(run_loc_bottom_left)
	var/obj/item/device/instrument/violin/instrument = new(run_loc_bottom_left)
	QDEL_NULL(instrument.song)
	var/datum/song/unit_test_spy/spy = new("violin", instrument)
	instrument.song = spy
	instrument.attack_self(player)
	assert_eq(spy.opened, TRUE)
	qdel(instrument)
	qdel(player)

/datum/unit_test/space_piano_opens_song_ui/start()
	var/mob/living/carbon/human/player = new(run_loc_bottom_left)
	var/obj/structure/piano/piano = new(run_loc_bottom_left)
	QDEL_NULL(piano.song)
	var/datum/song/unit_test_spy/spy = new("piano", piano)
	piano.song = spy
	piano.attack_hand(player)
	assert_eq(spy.opened, TRUE)
	qdel(piano)
	qdel(player)
