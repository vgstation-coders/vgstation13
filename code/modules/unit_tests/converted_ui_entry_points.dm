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
