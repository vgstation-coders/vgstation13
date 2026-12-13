// The freeform editor of the State Laws panel: what its Save button may and may not do.

/datum/unit_test/state_laws
	abstract_type = /datum/unit_test/state_laws

/datum/unit_test/state_laws/proc/make_silicon()
	var/mob/living/silicon/robot/borg = allocate(/mob/living/silicon/robot)
	borg.state_laws_ui.selected_laws = list(list("text" = "1. Old law.", "enabled" = TRUE))
	return borg

/datum/unit_test/state_laws/proc/save(mob/living/silicon/borg, text)
	// Mirror what StateLaws.tsx sends: act('edited_laws', { edited_laws: text }).
	// A live ui datum is required because /datum/proc/ui_act bails out when it has
	// none; a freshly made one is UI_INTERACTIVE and needs no client or window.
	var/datum/tgui/ui = new(borg, borg, "StateLaws", "State Laws")
	usr = borg
	borg.ui_act("edited_laws", list("edited_laws" = text), ui)
	usr = null
	qdel(ui)

/datum/unit_test/state_laws/save_replaces_laws/start()
	var/mob/living/silicon/robot/borg = make_silicon()
	borg.state_laws_ui.freeform = TRUE
	borg.state_laws_ui.freeform_editing_unlocked = TRUE
	save(borg, "1. First.\n\n2. Second.\n")
	TEST_ASSERT_EQUAL(borg.state_laws_ui.freeform_editing_unlocked, FALSE, "Saving did not lock the freeform editor again.")
	TEST_ASSERT_EQUAL(length(borg.state_laws_ui.selected_laws), 2, "Saving two laws did not leave two laws to state.")
	TEST_ASSERT_EQUAL(borg.state_laws_ui.selected_laws[1]["text"], "1. First.", "The first saved law is wrong.")
	TEST_ASSERT_EQUAL(borg.state_laws_ui.selected_laws[2]["text"], "2. Second.", "The second saved law is wrong.")

// An emptied textarea submits edited_laws as "": it used to be ignored, leaving the Save button spinning.
/datum/unit_test/state_laws/empty_save_clears_laws/start()
	var/mob/living/silicon/robot/borg = make_silicon()
	borg.state_laws_ui.freeform = TRUE
	borg.state_laws_ui.freeform_editing_unlocked = TRUE
	save(borg, "")
	TEST_ASSERT_EQUAL(borg.state_laws_ui.freeform_editing_unlocked, FALSE, "Saving an empty text did not lock the freeform editor again.")
	TEST_ASSERT_NOTNULL(borg.state_laws_ui.selected_laws, "saving an empty text left no list of laws")
	TEST_ASSERT_EQUAL(length(borg.state_laws_ui.selected_laws), 0, "Saving an empty text did not clear the laws to state.")

// A hand-written link must not swap the laws outside the freeform editor, where stating them is not logged.
/datum/unit_test/state_laws/save_needs_freeform_editor/start()
	var/mob/living/silicon/robot/borg = make_silicon()
	borg.state_laws_ui.freeform = FALSE
	borg.state_laws_ui.freeform_editing_unlocked = FALSE
	save(borg, "1. Fake law.")
	TEST_ASSERT_EQUAL(borg.state_laws_ui.selected_laws[1]["text"], "1. Old law.", "A save outside the freeform editor replaced the laws.")

	borg.state_laws_ui.freeform = TRUE
	save(borg, "1. Fake law.")
	TEST_ASSERT_EQUAL(borg.state_laws_ui.selected_laws[1]["text"], "1. Old law.", "A save with the freeform editor still locked replaced the laws.")
