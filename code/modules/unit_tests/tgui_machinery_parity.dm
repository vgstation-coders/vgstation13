// Central machinery TGUI gates: the old /obj/machinery/Topic refused acts on a
// broken/unpowered machine and for a restrained, lying or stat user, and closing
// the window released the machine. These pin the shared replacements.

/datum/unit_test/machinery_refuses_when_unpowered/start()
	var/mob/living/carbon/human/user = new(run_loc_bottom_left)
	var/obj/machinery/chem_dispenser/machine = new(run_loc_bottom_left)
	machine.stat |= NOPOWER
	var/datum/tgui/ui = new(user, machine, "ChemDispenser", "Chem Dispenser")
	user.machine = machine
	usr = user
	machine.ui_act("amount", list("amount" = 10), ui)
	usr = null
	assert_eq(machine.amount, 30)
	qdel(ui)
	qdel(machine)
	qdel(user)

/datum/unit_test/machinery_refuses_restrained_user/start()
	var/mob/living/carbon/human/user = new(run_loc_bottom_left)
	var/obj/machinery/chem_dispenser/machine = new(run_loc_bottom_left)
	machine.stat = 0
	user.lying = TRUE
	var/datum/tgui/ui = new(user, machine, "ChemDispenser", "Chem Dispenser")
	usr = user
	machine.ui_act("amount", list("amount" = 10), ui)
	usr = null
	assert_eq(machine.amount, 30)
	qdel(ui)
	qdel(machine)
	qdel(user)

/datum/unit_test/tgui_close_releases_machine/start()
	var/mob/living/carbon/human/user = new(run_loc_bottom_left)
	var/obj/machinery/chem_dispenser/machine = new(run_loc_bottom_left)
	var/datum/tgui/ui = new(user, machine, "ChemDispenser", "Chem Dispenser")
	user.machine = machine
	ui.close()
	assert_eq(user.machine, null)
	qdel(machine)
	qdel(user)

/datum/unit_test/number_prompt_cancel_returns_null/start()
	TEST_ASSERT(tgui_input_number_fallback(null, 0, 100) == null)
	TEST_ASSERT(tgui_input_number_fallback(null, 10, 20, FALSE) == null)
	TEST_ASSERT(tgui_input_number_fallback(42, 0, 100) == 42)
	TEST_ASSERT(tgui_input_number_fallback(500, 0, 100) == 100)
	TEST_ASSERT(tgui_input_number_fallback(-5, 0, 100) == 0)
