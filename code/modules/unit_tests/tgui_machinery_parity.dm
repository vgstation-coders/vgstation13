// Central machinery TGUI gates: the old /obj/machinery/Topic refused acts on a
// broken/unpowered machine and for a restrained, lying or stat user, and closing
// the window released the machine. These pin the shared replacements.

/datum/unit_test/machinery_refuses_when_unpowered/start()
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human)
	var/obj/machinery/chem_dispenser/machine = allocate(/obj/machinery/chem_dispenser)
	machine.stat |= NOPOWER
	var/datum/tgui/ui = allocate(/datum/tgui, user, machine, "ChemDispenser", "Chem Dispenser")
	user.machine = machine
	usr = user
	machine.ui_act("amount", list("amount" = 10), ui)
	usr = null
	TEST_ASSERT_EQUAL(machine.amount, 30, "An unpowered machine accepted an act.")

/datum/unit_test/machinery_refuses_restrained_user/start()
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human)
	var/obj/machinery/chem_dispenser/machine = allocate(/obj/machinery/chem_dispenser)
	machine.stat = 0
	user.lying = TRUE
	var/datum/tgui/ui = allocate(/datum/tgui, user, machine, "ChemDispenser", "Chem Dispenser")
	usr = user
	machine.ui_act("amount", list("amount" = 10), ui)
	usr = null
	TEST_ASSERT_EQUAL(machine.amount, 30, "A lying user changed the machine.")

/datum/unit_test/tgui_close_releases_machine/start()
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human)
	var/obj/machinery/chem_dispenser/machine = allocate(/obj/machinery/chem_dispenser)
	var/datum/tgui/ui = allocate(/datum/tgui, user, machine, "ChemDispenser", "Chem Dispenser")
	user.machine = machine
	ui.close()
	TEST_ASSERT_EQUAL(user.machine, null, "Closing the window did not release the machine.")

/datum/unit_test/number_prompt_cancel_returns_null/start()
	TEST_ASSERT_EQUAL(tgui_input_number_fallback(null, 0, 100), null, "A cancelled number prompt did not return null.")
	TEST_ASSERT_EQUAL(tgui_input_number_fallback(null, 10, 20, FALSE), null, "A cancelled number prompt with decimals did not return null.")
	TEST_ASSERT_EQUAL(tgui_input_number_fallback(42, 0, 100), 42, "An in-range value was not passed through.")
	TEST_ASSERT_EQUAL(tgui_input_number_fallback(500, 0, 100), 100, "A value above the maximum was not clamped.")
	TEST_ASSERT_EQUAL(tgui_input_number_fallback(-5, 0, 100), 0, "A value below the minimum was not clamped.")

/// A text prompt without a maximum length used to cut every answer down to nothing.
/datum/unit_test/text_prompt_without_max_length_keeps_the_text/start()
	TEST_ASSERT_EQUAL(strip_html_simple("C4-E4,G4", PREVENT_CHARACTER_TRIM_LOSS(null)), "C4-E4,G4", "An answer without a maximum length was cut.")
	TEST_ASSERT_EQUAL(strip_html_simple("C4-E4,G4", PREVENT_CHARACTER_TRIM_LOSS(5)), "C4-E4", "An answer with a maximum length was not cut to it.")

// The tgui_input_* prompts ask for these three settings before they open. They are marked
// "enabled = FALSE" (no SQL column yet), so the lookup used to CRASH for every real client.
/datum/preferences/unit_test_bare

/datum/preferences/unit_test_bare/New()
	// Only the datums: no client, no database.
	init_datums()

/datum/unit_test/disabled_tgui_input_prefs_use_their_default/start()
	var/datum/preferences/unit_test_bare/prefs = allocate(/datum/preferences/unit_test_bare)
	TEST_ASSERT_EQUAL(prefs.get_pref(/datum/preference_setting/toggle/tgui_input), FALSE, "A disabled preference did not give its default.")
	TEST_ASSERT_EQUAL(prefs.get_pref(/datum/preference_setting/toggle/tgui_input_swapped), FALSE, "tgui_input_swapped did not give its default.")
	TEST_ASSERT_EQUAL(prefs.get_pref(/datum/preference_setting/toggle/tgui_input_large), FALSE, "tgui_input_large did not give its default.")
// Bleeding-Edge's /obj/machinery/Topic ran add_hiddenprint(usr) for every accepted act, which is how
// the AME explosion names who last used the console (fingerprintslast).
/// Returns TRUE if the shared gate let the act through.
/obj/machinery/unit_test_bare_machine/ui_act(action, list/params, datum/tgui/ui, datum/ui_state/state)
	if(..())
		return FALSE
	return TRUE

/datum/unit_test/machinery_act_records_hiddenprint/start()
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human)
	var/obj/machinery/unit_test_bare_machine/machine = allocate(/obj/machinery/unit_test_bare_machine)
	machine.stat = 0
	var/datum/tgui/ui = allocate(/datum/tgui, user, machine, "ChemDispenser", "Chem Dispenser")
	// add_hiddenprint() ignores a mob without a key.
	user.key = "unit_test_hiddenprint"
	usr = user
	machine.ui_act("anything", list(), ui)
	usr = null
	var/last = machine.fingerprintslast
	// A keyed mob left in the test area would be replaced by a ghost when it is deleted.
	user.key = null
	TEST_ASSERT_EQUAL(last, "unit_test_hiddenprint", "An accepted act did not record who used the machine.")

// Bleeding-Edge's /obj/item/Topic recorded the user of an item's window too.
/datum/unit_test/item_act_records_hiddenprint/start()
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human)
	var/obj/item/device/gps/unit = allocate(/obj/item/device/gps)
	var/datum/tgui/ui = allocate(/datum/tgui, user, unit, "GPS", "GPS")
	user.key = "unit_test_item_hiddenprint"
	usr = user
	unit.ui_act("toggle_refresh", list(), ui)
	usr = null
	var/last = unit.fingerprintslast
	user.key = null
	TEST_ASSERT_EQUAL(last, "unit_test_item_hiddenprint", "An accepted item act did not record who used it.")
// Bleeding-Edge's Topic refused a dead or unconscious user, silicons included; only a living silicon
// (and an admin ghost) got through.
/datum/unit_test/machinery_refuses_dead_silicons/start()
	var/mob/living/silicon/ai/ai = allocate(/mob/living/silicon/ai)
	var/mob/living/silicon/robot/borg = allocate(/mob/living/silicon/robot)
	var/obj/machinery/unit_test_bare_machine/machine = allocate(/obj/machinery/unit_test_bare_machine)
	machine.stat = 0
	var/datum/tgui/ai_ui = allocate(/datum/tgui, ai, machine, "ChemDispenser", "Chem Dispenser")
	var/datum/tgui/borg_ui = allocate(/datum/tgui, borg, machine, "ChemDispenser", "Chem Dispenser")

	usr = ai
	var/living_ai = machine.ui_act("anything", list(), ai_ui)
	ai.stat = DEAD
	var/dead_ai = machine.ui_act("anything", list(), ai_ui)
	usr = borg
	var/living_borg = machine.ui_act("anything", list(), borg_ui)
	borg.stat = UNCONSCIOUS
	var/sleeping_borg = machine.ui_act("anything", list(), borg_ui)
	usr = null
	TEST_ASSERT_EQUAL(living_ai, TRUE, "A living AI was refused.")
	TEST_ASSERT_EQUAL(living_borg, TRUE, "A living cyborg was refused.")
	TEST_ASSERT_EQUAL(dead_ai, FALSE, "A dead AI used a machine.")
	TEST_ASSERT_EQUAL(sleeping_borg, FALSE, "An unconscious cyborg used a machine.")

// Windows that were already TGUI before the NanoUI conversion never ran the gate; they opt out.
/obj/machinery/unit_test_legacy_machine
	ui_act_checks = FALSE

/obj/machinery/unit_test_legacy_machine/ui_act(action, list/params, datum/tgui/ui, datum/ui_state/state)
	if(..())
		return FALSE
	return TRUE

/datum/unit_test/legacy_tgui_machinery_skips_the_act_gate/start()
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human)
	var/obj/machinery/unit_test_legacy_machine/legacy = allocate(/obj/machinery/unit_test_legacy_machine)
	var/obj/machinery/unit_test_bare_machine/converted = allocate(/obj/machinery/unit_test_bare_machine)
	legacy.stat = 0
	converted.stat = 0
	user.lying = TRUE
	var/datum/tgui/legacy_ui = allocate(/datum/tgui, user, legacy, "ChemDispenser", "Chem Dispenser")
	var/datum/tgui/converted_ui = allocate(/datum/tgui, user, converted, "ChemDispenser", "Chem Dispenser")
	usr = user
	var/legacy_result = legacy.ui_act("anything", list(), legacy_ui)
	var/converted_result = converted.ui_act("anything", list(), converted_ui)
	usr = null
	TEST_ASSERT_EQUAL(legacy_result, TRUE, "A lying user was refused on a window that was already TGUI.")
	TEST_ASSERT_EQUAL(converted_result, FALSE, "A lying user was accepted on a converted window.")