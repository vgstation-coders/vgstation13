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
/obj/machinery/unit_test_bare_machine/ui_act(action, list/params, datum/tgui/ui, datum/ui_state/state)
	. = ..()
	if(.)
		return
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