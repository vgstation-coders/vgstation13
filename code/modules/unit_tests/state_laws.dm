// The freeform editor of the State Laws panel: what its Save button may and may not do.

/datum/unit_test/state_laws/start()

/datum/unit_test/state_laws/proc/make_silicon()
	var/mob/living/silicon/robot/borg = new(run_loc_bottom_left)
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
	assert_eq(borg.state_laws_ui.freeform_editing_unlocked, FALSE)
	assert_eq(length(borg.state_laws_ui.selected_laws), 2)
	assert_eq(borg.state_laws_ui.selected_laws[1]["text"], "1. First.")
	assert_eq(borg.state_laws_ui.selected_laws[2]["text"], "2. Second.")

// An emptied textarea submits edited_laws as "": it used to be ignored, leaving the Save button spinning.
/datum/unit_test/state_laws/empty_save_clears_laws/start()
	var/mob/living/silicon/robot/borg = make_silicon()
	borg.state_laws_ui.freeform = TRUE
	borg.state_laws_ui.freeform_editing_unlocked = TRUE
	save(borg, "")
	assert_eq(borg.state_laws_ui.freeform_editing_unlocked, FALSE)
	assert_eq(isnull(borg.state_laws_ui.selected_laws), FALSE)
	assert_eq(length(borg.state_laws_ui.selected_laws), 0)

// A hand-written link must not swap the laws outside the freeform editor, where stating them is not logged.
/datum/unit_test/state_laws/save_needs_freeform_editor/start()
	var/mob/living/silicon/robot/borg = make_silicon()
	borg.state_laws_ui.freeform = FALSE
	borg.state_laws_ui.freeform_editing_unlocked = FALSE
	save(borg, "1. Fake law.")
	assert_eq(borg.state_laws_ui.selected_laws[1]["text"], "1. Old law.")

	borg.state_laws_ui.freeform = TRUE
	save(borg, "1. Fake law.")
	assert_eq(borg.state_laws_ui.selected_laws[1]["text"], "1. Old law.")
