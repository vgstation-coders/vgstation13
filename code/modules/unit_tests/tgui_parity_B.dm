/*
 * TGUI parity, group B (science/fabrication, medical/virology, service).
 *
 * Every converted window in that group gets a test that drives the ui_act
 * actions it accepts and checks the resulting state, plus the refusal cases
 * the NanoUI Topic had (restraint, broken power, distance, inside-the-bin).
 *
 * The start() procs use TEST_ASSERT_EQUAL, which stops the test at the first
 * broken action. parity_expect() is for helper procs shared by several tests: it
 * records the failure at the line that called it and lets the caller carry on.
 */

/datum/unit_test/proc/parity_user(var/turf/where)
	return allocate(/mob/living/carbon/human, where)

/// Fires a ui_act with usr set to the UI owner, like the tgui subsystem does.
/datum/unit_test/proc/parity_act(var/datum/src_object, var/action, var/list/params, var/datum/tgui/ui)
	var/mob/previous_usr = usr
	usr = ui.user
	var/result = src_object.ui_act(action, params, ui)
	usr = previous_usr
	return result

/datum/unit_test/proc/parity_expect(var/actual, var/expected, var/what)
	if(actual == expected)
		return TRUE
	fail("[what]: expected [expected], got [actual]", caller.file, caller.line)
	return FALSE

/datum/unit_test/tgui_parity_b
	abstract_type = /datum/unit_test/tgui_parity_b

// ---------------------------------------------------------------------------
// Fabricators (genfab, flatpacker, autolathe, ammolathe, medal printer)
// ---------------------------------------------------------------------------

/// Drives every action the fabricator family shares, with one design parked in
/// [set_name] and the design list open on [screen_value].
/datum/unit_test/proc/parity_fabricator(var/obj/machinery/r_n_d/fabricator/machine, var/datum/tgui/ui, var/set_name, var/screen_value)
	var/datum/design/mechanic_design/design = allocate(/datum/design/mechanic_design)
	design.name = "parity widget"
	design.build_path = /obj/item/weapon/paper
	design.materials = list(MAT_IRON = 120) // more than the empty machine holds
	machine.part_sets = list()
	machine.part_sets[set_name] = list(design)
	machine.queue = list()
	machine.screen = 0

	parity_expect(parity_act(machine, "screen", list("screen" = 0), ui), FALSE, "[machine.ui_variant] screen: unchanged screen does not refresh")
	var/new_screen = max(1, screen_value)
	parity_expect(parity_act(machine, "screen", list("screen" = new_screen), ui), TRUE, "[machine.ui_variant] screen: change refreshes")
	parity_expect(machine.screen, new_screen, "[machine.ui_variant] screen: stored")

	parity_expect(parity_act(machine, "add_to_queue", list("add_to_queue" = "1[set_name]"), ui), TRUE, "[machine.ui_variant] add_to_queue: handled")
	parity_expect(design in machine.queue, TRUE, "[machine.ui_variant] add_to_queue: design queued")

	parity_act(machine, "build", list("build" = "1[set_name]"), ui)
	parity_expect(machine.stopped, 1, "[machine.ui_variant] build: refused without materials")
	parity_expect(machine.being_built, null, "[machine.ui_variant] build: nothing under construction")

	parity_expect(parity_act(machine, "remove_from_queue", list("remove_from_queue" = 1), ui), TRUE, "[machine.ui_variant] remove_from_queue: handled")
	parity_expect(machine.queue.len, 0, "[machine.ui_variant] remove_from_queue: queue emptied")

	parity_expect(parity_act(machine, "queue_part_set", list("queue_part_set" = set_name), ui), TRUE, "[machine.ui_variant] queue_part_set: handled")
	parity_expect(design in machine.queue, TRUE, "[machine.ui_variant] queue_part_set: set queued")

	parity_expect(parity_act(machine, "clear_queue", list(), ui), TRUE, "[machine.ui_variant] clear_queue: handled")
	parity_expect(machine.queue.len, 0, "[machine.ui_variant] clear_queue: queue emptied")

	machine.stopped = 1
	parity_expect(parity_act(machine, "process_queue", list(), ui), TRUE, "[machine.ui_variant] process_queue: handled")
	parity_expect(machine.stopped, 0, "[machine.ui_variant] process_queue: resumed")

	var/amount_before = machine.amount
	parity_expect(parity_act(machine, "eject", list("eject" = MAT_IRON), ui), TRUE, "[machine.ui_variant] eject: handled")
	parity_expect(machine.amount, amount_before, "[machine.ui_variant] eject: amount untouched when the prompt is dismissed")

	var/obj/machinery/r_n_d/fabricator/mechanic_fab/fab = machine
	if(istype(fab) && fab.removable_designs)
		parity_expect(parity_act(machine, "remove_design", list("remove_design" = "1[set_name]"), ui), TRUE, "[machine.ui_variant] remove_design: handled")
		parity_expect(design in machine.part_sets[set_name], FALSE, "[machine.ui_variant] remove_design: design removed")

	machine.queue = list(design)
	parity_expect(parity_act(machine, "sync", list(), ui), TRUE, "[machine.ui_variant] sync: handled")
	parity_expect(machine.queue.len, 0, "[machine.ui_variant] sync: queue cleared before the sync")

/datum/unit_test/tgui_parity_b/genfab/start()
	var/mob/living/carbon/human/user = parity_user(run_loc_bottom_left)
	var/obj/machinery/r_n_d/fabricator/mechanic_fab/machine = allocate(/obj/machinery/r_n_d/fabricator/mechanic_fab)
	var/datum/tgui/ui = parity_ui(user, machine, "MechanicFab")
	TEST_ASSERT_EQUAL(machine.removable_designs, 1, "genfab keeps the blueprint column")
	parity_fabricator(machine, ui, "Generic", 0)

/datum/unit_test/tgui_parity_b/flatpacker/start()
	var/mob/living/carbon/human/user = parity_user(run_loc_bottom_left)
	var/obj/machinery/r_n_d/fabricator/mechanic_fab/flatpacker/machine = allocate(/obj/machinery/r_n_d/fabricator/mechanic_fab/flatpacker)
	var/datum/tgui/ui = parity_ui(user, machine, "MechanicFab")
	parity_fabricator(machine, ui, "Computers", 0)

/datum/unit_test/tgui_parity_b/autolathe/start()
	var/mob/living/carbon/human/user = parity_user(run_loc_bottom_left)
	var/obj/machinery/r_n_d/fabricator/mechanic_fab/autolathe/machine = allocate(/obj/machinery/r_n_d/fabricator/mechanic_fab/autolathe)
	var/datum/tgui/ui = parity_ui(user, machine, "MechanicFab")
	TEST_ASSERT_EQUAL(machine.removable_designs, 0, "autolathe has no blueprint column")
	parity_fabricator(machine, ui, "Tools", 11)
	TEST_ASSERT_EQUAL(machine.hacked, 0, "autolathe starts unhacked")
	machine.hacked = 1
	TEST_ASSERT_EQUAL(parity_act(machine, "screen", list("screen" = 51), ui), TRUE, "autolathe opens the contraband screen when hacked")
	TEST_ASSERT_EQUAL(machine.screen, 51, "autolathe contraband screen stored")

/datum/unit_test/tgui_parity_b/ammolathe/start()
	var/mob/living/carbon/human/user = parity_user(run_loc_bottom_left)
	var/obj/machinery/r_n_d/fabricator/mechanic_fab/autolathe/ammolathe/machine = allocate(/obj/machinery/r_n_d/fabricator/mechanic_fab/autolathe/ammolathe)
	var/datum/tgui/ui = parity_ui(user, machine, "MechanicFab")
	parity_fabricator(machine, ui, "Weapons", 10)
	TEST_ASSERT_EQUAL(parity_act(machine, "screen", list("screen" = 100), ui), TRUE, "ammolathe box ammunition screen")
	TEST_ASSERT_EQUAL(machine.screen, 100, "ammolathe box ammunition screen stored")

/datum/unit_test/tgui_parity_b/medal_printer/start()
	var/mob/living/carbon/human/user = parity_user(run_loc_bottom_left)
	var/obj/machinery/r_n_d/fabricator/mechanic_fab/autolathe/medal_printer/machine = allocate(/obj/machinery/r_n_d/fabricator/mechanic_fab/autolathe/medal_printer)
	var/datum/tgui/ui = parity_ui(user, machine, "MechanicFab")
	parity_fabricator(machine, ui, "Standard_Medals", 11)

/datum/unit_test/tgui_parity_b/exofab/start()
	var/mob/living/carbon/human/user = parity_user(run_loc_bottom_left)
	var/obj/machinery/r_n_d/fabricator/mech/machine = allocate(/obj/machinery/r_n_d/fabricator/mech)
	var/datum/tgui/ui = parity_ui(user, machine, "Fabricator")
	parity_fabricator(machine, ui, "Ripley", 31)
	TEST_ASSERT_EQUAL(parity_act(machine, "screen", list("screen" = 1), ui), TRUE, "exofab material storage screen")
	TEST_ASSERT_EQUAL(machine.screen, 1, "exofab material storage screen stored")

/datum/unit_test/tgui_parity_b/podfab/start()
	var/mob/living/carbon/human/user = parity_user(run_loc_bottom_left)
	var/obj/machinery/r_n_d/fabricator/pod/machine = allocate(/obj/machinery/r_n_d/fabricator/pod)
	var/datum/tgui/ui = parity_ui(user, machine, "Fabricator")
	parity_fabricator(machine, ui, "Pod_Frame", 3)
	TEST_ASSERT_EQUAL(parity_act(machine, "screen", list("screen" = 14), ui), TRUE, "podfab material storage screen")
	TEST_ASSERT_EQUAL(machine.screen, 14, "podfab material storage screen stored")

// ---------------------------------------------------------------------------
// Reverse engine
// ---------------------------------------------------------------------------

/datum/unit_test/tgui_parity_b/reverse_engine/start()
	var/mob/living/carbon/human/user = parity_user(run_loc_bottom_left)
	var/obj/machinery/r_n_d/reverse_engine/machine = allocate(/obj/machinery/r_n_d/reverse_engine)
	var/datum/tgui/ui = parity_ui(user, machine, "ReverseEngine")

	var/datum/design/one = allocate(/datum/design)
	one.name = "parity one"
	var/datum/design/two = allocate(/datum/design)
	two.name = "parity two"
	machine.research_queue = list(two, one)
	machine.ready_queue = list(two)

	TEST_ASSERT_EQUAL(parity_act(machine, "remove_tosearch", list("remove_tosearch" = 2), ui), TRUE, "reverse engine remove_tosearch: handled")
	TEST_ASSERT_EQUAL(machine.research_queue.len, 1, "reverse engine remove_tosearch: entry dropped")

	// two is already researched, so researchDesign() drops it without sleeping.
	TEST_ASSERT_EQUAL(parity_act(machine, "research", list("research" = 1), ui), TRUE, "reverse engine research: handled")
	TEST_ASSERT_EQUAL((two in machine.research_queue), FALSE, "reverse engine research: already-researched design dropped")

	TEST_ASSERT_EQUAL(parity_act(machine, "research_all", list(), ui), TRUE, "reverse engine research_all: handled")

	TEST_ASSERT_EQUAL(parity_act(machine, "print_design", list("print_design" = 1), ui), TRUE, "reverse engine print_design: handled")
	TEST_ASSERT_EQUAL(parity_act(machine, "nanoprint_design", list("nanoprint_design" = 1), ui), TRUE, "reverse engine nanoprint_design: handled")

	TEST_ASSERT_EQUAL(parity_act(machine, "remove_researched", list("remove_researched" = 1), ui), TRUE, "reverse engine remove_researched: handled")
	TEST_ASSERT_EQUAL(machine.ready_queue.len, 0, "reverse engine remove_researched: entry dropped")

/datum/unit_test/tgui_parity_b/reverse_engine/out_of_range/start()
	var/mob/living/carbon/human/user = parity_user(run_loc_bottom_left)
	var/obj/machinery/r_n_d/reverse_engine/machine = allocate(/obj/machinery/r_n_d/reverse_engine, run_loc_top_right)
	// The old ui_interact refused a non-adjacent user outright.
	TEST_ASSERT_EQUAL(machine.ui_state(user).can_use_topic(machine, user) < UI_INTERACTIVE, TRUE, "reverse engine out of range: distance refused")

// ---------------------------------------------------------------------------
// Telescience console
// ---------------------------------------------------------------------------

/datum/unit_test/tgui_parity_b/telescience/start()
	var/mob/living/carbon/human/user = parity_user(run_loc_bottom_left)
	var/obj/machinery/computer/telescience/machine = allocate(/obj/machinery/computer/telescience)
	machine.stat = 0 // the central gate refuses unpowered machines
	var/datum/tgui/ui = parity_ui(user, machine, "TelescienceConsole")
	var/obj/machinery/telepad/pad = allocate(/obj/machinery/telepad)
	machine.telepad = pad

	machine.x_player_off = 0
	TEST_ASSERT_EQUAL(parity_act(machine, "setPOffsetX", list(), ui), TRUE, "telescience setPOffsetX: handled")
	TEST_ASSERT_EQUAL(machine.x_player_off, 0, "telescience setPOffsetX: unchanged when the prompt is dismissed")
	machine.y_player_off = 0
	TEST_ASSERT_EQUAL(parity_act(machine, "setPOffsetY", list(), ui), TRUE, "telescience setPOffsetY: handled")
	TEST_ASSERT_EQUAL(machine.y_player_off, 0, "telescience setPOffsetY: unchanged when the prompt is dismissed")

	machine.x_co = 3
	TEST_ASSERT_EQUAL(parity_act(machine, "setx", list(), ui), TRUE, "telescience setx: handled")
	TEST_ASSERT_EQUAL(machine.x_co, 3, "telescience setx: unchanged when the prompt is dismissed")
	machine.y_co = 3
	TEST_ASSERT_EQUAL(parity_act(machine, "sety", list(), ui), TRUE, "telescience sety: handled")
	TEST_ASSERT_EQUAL(machine.y_co, 3, "telescience sety: unchanged when the prompt is dismissed")
	machine.z_co = 1
	TEST_ASSERT_EQUAL(parity_act(machine, "setz", list(), ui), TRUE, "telescience setz: handled")
	TEST_ASSERT_EQUAL(machine.z_co, 1, "telescience setz: unchanged when the prompt is dismissed")

	// No cell: send and receive are refused by the charge guard, before teleport().
	machine.cell = null
	TEST_ASSERT_EQUAL(parity_act(machine, "send", list(), ui), TRUE, "telescience send: handled")
	TEST_ASSERT_EQUAL(parity_act(machine, "receive", list(), ui), TRUE, "telescience receive: handled")
	TEST_ASSERT_EQUAL(parity_act(machine, "eject_cell", list(), ui), TRUE, "telescience eject_cell: handled without a cell")

	machine.x_off = 42
	machine.y_off = 42
	TEST_ASSERT_EQUAL(parity_act(machine, "recal", list(), ui), TRUE, "telescience recal: handled")
	TEST_ASSERT_EQUAL(machine.x_off != 42 && machine.x_off >= -10 && machine.x_off <= 10, TRUE, "telescience recal: x offset recalibrated")
	TEST_ASSERT_EQUAL(machine.y_off != 42 && machine.y_off >= -10 && machine.y_off <= 10, TRUE, "telescience recal: y offset recalibrated")

// ---------------------------------------------------------------------------
// Xenoarch analyser
// ---------------------------------------------------------------------------

/datum/unit_test/tgui_parity_b/xenoarch/start()
	var/mob/living/carbon/human/user = parity_user(run_loc_bottom_left)
	var/obj/machinery/anomaly/machine = allocate(/obj/machinery/anomaly)
	var/datum/tgui/ui = parity_ui(user, machine, "XenoarchAnalysis")

	// A begin without a container falls through to the refusal branch.
	parity_act(machine, "begin", list(), ui)
	TEST_ASSERT_EQUAL(machine.scan_process, 0, "xenoarch begin: refused without a container")

	var/obj/item/weapon/reagent_containers/glass/beaker/beaker = allocate(/obj/item/weapon/reagent_containers/glass/beaker)
	machine.held_container = beaker
	TEST_ASSERT_EQUAL(parity_act(machine, "begin", list(), ui), TRUE, "xenoarch begin with container: handled")
	TEST_ASSERT_EQUAL(machine.scan_process, 1, "xenoarch begin with container: scanning started")

	TEST_ASSERT_EQUAL(parity_act(machine, "stop", list(), ui), TRUE, "xenoarch stop: handled")
	TEST_ASSERT_EQUAL(machine.scan_process, 0, "xenoarch stop: scanning stopped")

	TEST_ASSERT_EQUAL(parity_act(machine, "eject", list(), ui), TRUE, "xenoarch eject: handled")
	TEST_ASSERT_EQUAL(machine.held_container, null, "xenoarch eject: container released")

	machine.x_offset = 5
	TEST_ASSERT_EQUAL(parity_act(machine, "change_x", list(), ui), TRUE, "xenoarch change_x: handled")
	TEST_ASSERT_EQUAL(machine.x_offset, 5, "xenoarch change_x: unchanged when the prompt is dismissed")
	machine.y_offset = 5
	TEST_ASSERT_EQUAL(parity_act(machine, "change_y", list(), ui), TRUE, "xenoarch change_y: handled")
	TEST_ASSERT_EQUAL(machine.y_offset, 5, "xenoarch change_y: unchanged when the prompt is dismissed")

// ---------------------------------------------------------------------------
// Mind machine
// ---------------------------------------------------------------------------

/datum/unit_test/tgui_parity_b/mind_machine/start()
	var/mob/living/carbon/human/user = parity_user(run_loc_bottom_left)
	var/obj/machinery/mind_machine/mind_machine_hub/machine = allocate(/obj/machinery/mind_machine/mind_machine_hub)
	var/datum/tgui/ui = parity_ui(user, machine, "MindMachine")

	// Unconnected: every action is refused before it reaches the handlers.
	// Both pods must exist first, because the old preamble dereferences them
	// before it looks at podsConnected.
	var/obj/machinery/mind_machine/mind_machine_pod/one = allocate(/obj/machinery/mind_machine/mind_machine_pod, get_test_turf(1, 0))
	var/obj/machinery/mind_machine/mind_machine_pod/two = allocate(/obj/machinery/mind_machine/mind_machine_pod, get_test_turf(0, 1))
	one.anchored = 1
	two.anchored = 1
	machine.connectOne = one
	machine.connectTwo = two
	machine.podsConnected = FALSE
	TEST_ASSERT_EQUAL(parity_act(machine, "scan_start", list(), ui), TRUE, "mind machine scan_start: refused without pods")
	TEST_ASSERT_EQUAL(machine.currentlySwapping, 0, "mind machine scan_start: nothing started")

	machine.podsConnected = TRUE

	machine.lockedPods = FALSE
	TEST_ASSERT_EQUAL(parity_act(machine, "unlock_pods", list(), ui), TRUE, "mind machine unlock_pods: handled")
	TEST_ASSERT_EQUAL(machine.errorMessage, MINDMACHINE_PODS_UNLOCKED, "mind machine unlock_pods: reports already unlocked")

	TEST_ASSERT_EQUAL(parity_act(machine, "eject_pods", list(), ui), TRUE, "mind machine eject_pods: handled")

	// No occupants: scanOccupants() bails before it sleeps.
	machine.occupantOne = null
	machine.occupantTwo = null
	TEST_ASSERT_EQUAL(parity_act(machine, "scan_start", list(), ui), TRUE, "mind machine scan_start: handled")
	TEST_ASSERT_EQUAL(machine.errorMessage, MINDMACHINE_MISSING_OCC, "mind machine scan_start: reports missing occupants")

	machine.occupantScan = FALSE
	TEST_ASSERT_EQUAL(parity_act(machine, "mind_swap", list(), ui), TRUE, "mind machine mind_swap: handled")
	TEST_ASSERT_EQUAL(machine.errorMessage, MINDMACHINE_REQ_SCAN, "mind machine mind_swap: requires a scan")

	// A swap already in progress: delay_swap() must not queue another one.
	machine.currentlySwapping = TRUE
	TEST_ASSERT_EQUAL(parity_act(machine, "delay_swap", list(), ui), TRUE, "mind machine delay_swap: handled")
	TEST_ASSERT_EQUAL(machine.currentlySwapping, TRUE, "mind machine delay_swap: refused while already swapping")
	machine.currentlySwapping = FALSE

// ---------------------------------------------------------------------------
// Cryo cell
// ---------------------------------------------------------------------------

/datum/unit_test/tgui_parity_b/cryo/start()
	var/mob/living/carbon/human/user = parity_user(run_loc_bottom_left)
	var/obj/machinery/atmospherics/unary/cryo_cell/machine = allocate(/obj/machinery/atmospherics/unary/cryo_cell)
	var/datum/tgui/ui = parity_ui(user, machine, "Cryo")

	machine.on = 0
	TEST_ASSERT_EQUAL(parity_act(machine, "switchOn", list(), ui), TRUE, "cryo switchOn: handled")
	TEST_ASSERT_EQUAL(machine.on, 1, "cryo switchOn: running")
	TEST_ASSERT_EQUAL(parity_act(machine, "switchOff", list(), ui), TRUE, "cryo switchOff: handled")
	TEST_ASSERT_EQUAL(machine.on, 0, "cryo switchOff: stopped")

	machine.panel_open = 1
	TEST_ASSERT_EQUAL(parity_act(machine, "switchOn", list(), ui), TRUE, "cryo switchOn with panel open: handled")
	TEST_ASSERT_EQUAL(machine.on, 0, "cryo switchOn with panel open: refused")
	machine.panel_open = 0

	var/obj/item/weapon/reagent_containers/glass/beaker/beaker = allocate(/obj/item/weapon/reagent_containers/glass/beaker, machine)
	machine.beaker = beaker
	TEST_ASSERT_EQUAL(parity_act(machine, "ejectBeaker", list(), ui), TRUE, "cryo ejectBeaker: handled")
	TEST_ASSERT_EQUAL(machine.beaker, null, "cryo ejectBeaker: beaker released")
	TEST_ASSERT_EQUAL(parity_act(machine, "ejectBeaker", list(), ui), TRUE, "cryo ejectBeaker without a beaker: handled")

	TEST_ASSERT_EQUAL(parity_act(machine, "ejectOccupant", list(), ui), TRUE, "cryo ejectOccupant: handled")
	TEST_ASSERT_EQUAL(machine.occupant, null, "cryo ejectOccupant: still empty")

// ---------------------------------------------------------------------------
// DNA modifier
// ---------------------------------------------------------------------------

/// Test stand-in that answers the two block-label prompts, so the label editor
/// can be driven without a client. Production uses the BYOND colour picker in
/// prompt_block_label_color(); if that prompt is bypassed the colour assertion
/// below fails.
/obj/machinery/computer/scan_consolenew/parity_test

/obj/machinery/computer/scan_consolenew/parity_test/prompt_block_label_name(mob/user, current)
	return "parity label"

/obj/machinery/computer/scan_consolenew/parity_test/prompt_block_label_color(mob/user, current)
	return "#00ff00"

/datum/unit_test/tgui_parity_b/dna_modifier/start()
	var/mob/living/carbon/human/user = parity_user(run_loc_bottom_left)
	var/turf/where = get_turf(user)
	var/obj/machinery/computer/scan_consolenew/parity_test/machine = allocate(/obj/machinery/computer/scan_consolenew/parity_test, where)
	var/obj/machinery/dna_scannernew/scanner = allocate(/obj/machinery/dna_scannernew, where)
	var/datum/tgui/ui = parity_ui(user, machine, "DnaModifier")
	machine.connected = scanner
	var/mob/living/carbon/human/subject = allocate(/mob/living/carbon/human, where)
	scanner.occupant = subject

	TEST_ASSERT_EQUAL(parity_act(machine, "selectMenuKey", list("selectMenuKey" = "se"), ui), TRUE, "dna selectMenuKey: handled")
	TEST_ASSERT_EQUAL(machine.selected_menu_key, "se", "dna selectMenuKey: stored")

	TEST_ASSERT_EQUAL(parity_act(machine, "toggleLock", list(), ui), TRUE, "dna toggleLock: handled")
	TEST_ASSERT_EQUAL(scanner.locked, 1, "dna toggleLock: locked")

	machine.radiation_duration = 10
	TEST_ASSERT_EQUAL(parity_act(machine, "radiationDuration", list("radiationDuration" = 1), ui), TRUE, "dna radiationDuration up: handled")
	TEST_ASSERT_EQUAL(machine.radiation_duration, 12, "dna radiationDuration up: +2")
	TEST_ASSERT_EQUAL(parity_act(machine, "radiationDuration", list("radiationDuration" = 0), ui), TRUE, "dna radiationDuration down: handled")
	TEST_ASSERT_EQUAL(machine.radiation_duration, 10, "dna radiationDuration down: -2")

	machine.radiation_intensity = 5
	TEST_ASSERT_EQUAL(parity_act(machine, "radiationIntensity", list("radiationIntensity" = 1), ui), TRUE, "dna radiationIntensity up: handled")
	TEST_ASSERT_EQUAL(machine.radiation_intensity, 6, "dna radiationIntensity up: +1")
	TEST_ASSERT_EQUAL(parity_act(machine, "radiationIntensity", list("radiationIntensity" = 0), ui), TRUE, "dna radiationIntensity down: handled")
	TEST_ASSERT_EQUAL(machine.radiation_intensity, 5, "dna radiationIntensity down: -1")

	machine.selected_ui_target = 0
	TEST_ASSERT_EQUAL(parity_act(machine, "changeUITarget", list("changeUITarget" = 1), ui), TRUE, "dna changeUITarget up: handled")
	TEST_ASSERT_EQUAL(machine.selected_ui_target, 1, "dna changeUITarget up: +1")
	TEST_ASSERT_EQUAL(parity_act(machine, "changeUITarget", list("changeUITarget" = 0), ui), TRUE, "dna changeUITarget down: handled")
	TEST_ASSERT_EQUAL(machine.selected_ui_target, 0, "dna changeUITarget down: -1")

	TEST_ASSERT_EQUAL(parity_act(machine, "selectUIBlock", list("selectUIBlock" = 2, "selectUISubblock" = 3), ui), TRUE, "dna selectUIBlock: handled")
	TEST_ASSERT_EQUAL(machine.selected_ui_block, 2, "dna selectUIBlock: block stored")
	TEST_ASSERT_EQUAL(machine.selected_ui_subblock, 3, "dna selectUIBlock: subblock stored")
	TEST_ASSERT_EQUAL(parity_act(machine, "selectSEBlock", list("selectSEBlock" = 4, "selectSESubblock" = 2), ui), TRUE, "dna selectSEBlock: handled")
	TEST_ASSERT_EQUAL(machine.selected_se_block, 4, "dna selectSEBlock: block stored")
	TEST_ASSERT_EQUAL(machine.selected_se_subblock, 2, "dna selectSEBlock: subblock stored")

	// Husk subjects make all three irradiation handlers bail before they sleep.
	subject.mutations |= M_HUSK
	machine.irradiating = 0
	TEST_ASSERT_EQUAL(parity_act(machine, "pulseRadiation", list(), ui), TRUE, "dna pulseRadiation: handled")
	TEST_ASSERT_EQUAL(machine.irradiating, 0, "dna pulseRadiation: husk refused")
	TEST_ASSERT_EQUAL(parity_act(machine, "pulseUIRadiation", list(), ui), TRUE, "dna pulseUIRadiation: handled")
	TEST_ASSERT_EQUAL(machine.irradiating, 0, "dna pulseUIRadiation: husk refused")
	TEST_ASSERT_EQUAL(parity_act(machine, "pulseSERadiation", list(), ui), TRUE, "dna pulseSERadiation: handled")
	TEST_ASSERT_EQUAL(machine.irradiating, 0, "dna pulseSERadiation: husk refused")
	subject.mutations &= ~M_HUSK

	var/obj/item/weapon/reagent_containers/glass/beaker/beaker = allocate(/obj/item/weapon/reagent_containers/glass/beaker, where)
	if(!beaker.reagents)
		beaker.create_reagents(beaker.volume)
	beaker.reagents.add_reagent("bicaridine", 20)
	scanner.beaker = beaker
	TEST_ASSERT_EQUAL(parity_act(machine, "injectRejuvenators", list("injectRejuvenators" = 10), ui), TRUE, "dna injectRejuvenators: handled")
	TEST_ASSERT_EQUAL(beaker.reagents.total_volume, 10, "dna injectRejuvenators: 10 units transferred")

	TEST_ASSERT_EQUAL(parity_act(machine, "changeBlockLabel", list("changeBlockLabel" = 1), ui), TRUE, "dna changeBlockLabel: handled")
	TEST_ASSERT_EQUAL(machine.labels[1].name, "parity label", "dna changeBlockLabel: name prompt used")
	TEST_ASSERT_EQUAL(machine.labels[1].color, "#00ff00", "dna changeBlockLabel: colour picker used")

	machine.buffers = list(null, null, null)
	TEST_ASSERT_EQUAL(parity_act(machine, "bufferOption", list("bufferOption" = "saveUI", "bufferId" = 1), ui), TRUE, "dna saveUI: handled")
	TEST_ASSERT_EQUAL(machine.buffers[1] ? machine.buffers[1].name : null, "Unique Identifier", "dna saveUI: buffer filled")
	TEST_ASSERT_EQUAL(parity_act(machine, "bufferOption", list("bufferOption" = "saveUIAndUE", "bufferId" = 2), ui), TRUE, "dna saveUIAndUE: handled")
	TEST_ASSERT_EQUAL(machine.buffers[2] ? machine.buffers[2].name : null, "Unique Identifier + Unique Enzymes", "dna saveUIAndUE: buffer filled")
	TEST_ASSERT_EQUAL(parity_act(machine, "bufferOption", list("bufferOption" = "saveSE", "bufferId" = 3), ui), TRUE, "dna saveSE: handled")
	TEST_ASSERT_EQUAL(machine.buffers[3] ? machine.buffers[3].name : null, "Structural Enzymes", "dna saveSE: buffer filled")
	TEST_ASSERT_EQUAL(parity_act(machine, "bufferOption", list("bufferOption" = "clear", "bufferId" = 1), ui), TRUE, "dna clear: handled")
	TEST_ASSERT_EQUAL(machine.buffers[1] ? machine.buffers[1].name : null, "Empty", "dna clear: buffer replaced by a blank record")

	var/datum/dna2/record/before_label = machine.buffers[3]
	TEST_ASSERT_EQUAL(parity_act(machine, "bufferOption", list("bufferOption" = "changeLabel", "bufferId" = 3), ui), TRUE, "dna changeLabel: handled")
	TEST_ASSERT_EQUAL(machine.buffers[3], before_label, "dna changeLabel: same record kept")

	// transfer refuses a subject that cannot be cloned, before it sleeps.
	subject.mutations |= M_NOCLONE
	TEST_ASSERT_EQUAL(parity_act(machine, "bufferOption", list("bufferOption" = "transfer", "bufferId" = 3), ui), TRUE, "dna transfer: handled")
	TEST_ASSERT_EQUAL(machine.irradiating, 0, "dna transfer: no-clone subject refused")
	subject.mutations &= ~M_NOCLONE

	machine.injector_ready = 1
	TEST_ASSERT_EQUAL(parity_act(machine, "bufferOption", list("bufferOption" = "createInjector", "bufferId" = 3), ui), TRUE, "dna createInjector: handled")
	TEST_ASSERT_EQUAL(machine.injector_ready, 0, "dna createInjector: injector spent")
	TEST_ASSERT_EQUAL(isnull(locate(/obj/item/weapon/dnainjector) in get_turf(machine)), FALSE, "dna createInjector: injector printed")
	TEST_ASSERT_EQUAL(parity_act(machine, "bufferOption", list("bufferOption" = "createInjector", "bufferId" = 3, "createBlockInjector" = 1), ui), TRUE, "dna block injector: handled without a ready injector")

	var/obj/item/weapon/disk/data/disk = allocate(/obj/item/weapon/disk/data, machine)
	machine.disk = disk
	TEST_ASSERT_EQUAL(parity_act(machine, "bufferOption", list("bufferOption" = "saveDisk", "bufferId" = 3), ui), TRUE, "dna saveDisk: handled")
	TEST_ASSERT_EQUAL(disk.buf, machine.buffers[3], "dna saveDisk: record copied to the disk")
	machine.buffers[2] = null
	TEST_ASSERT_EQUAL(parity_act(machine, "bufferOption", list("bufferOption" = "loadDisk", "bufferId" = 2), ui), TRUE, "dna loadDisk: handled")
	TEST_ASSERT_EQUAL(machine.buffers[2], machine.disk.buf, "dna loadDisk: buffer filled from the disk")

	TEST_ASSERT_EQUAL(parity_act(machine, "copyLabelsFromDisk", list(), ui), TRUE, "dna copyLabelsFromDisk: handled")
	TEST_ASSERT_EQUAL(disk.labels[1].name, machine.labels[1].name, "dna copyLabelsFromDisk: label copied")
	TEST_ASSERT_EQUAL(parity_act(machine, "copyLabelsToDisk", list(), ui), TRUE, "dna copyLabelsToDisk: handled")
	TEST_ASSERT_EQUAL(machine.labels[1].name, disk.labels[1].name, "dna copyLabelsToDisk: label copied back")

	TEST_ASSERT_EQUAL(parity_act(machine, "bufferOption", list("bufferOption" = "wipeDisk"), ui), TRUE, "dna wipeDisk: handled")
	TEST_ASSERT_EQUAL(disk.buf, null, "dna wipeDisk: disk cleared")
	TEST_ASSERT_EQUAL(parity_act(machine, "bufferOption", list("bufferOption" = "ejectDisk"), ui), TRUE, "dna ejectDisk: handled")
	TEST_ASSERT_EQUAL(machine.disk, null, "dna ejectDisk: disk released")

	TEST_ASSERT_EQUAL(parity_act(machine, "ejectBeaker", list(), ui), TRUE, "dna ejectBeaker: handled")
	TEST_ASSERT_EQUAL(scanner.beaker, null, "dna ejectBeaker: beaker released")

	TEST_ASSERT_EQUAL(parity_act(machine, "ejectOccupant", list(), ui), TRUE, "dna ejectOccupant: handled")

/// The scanner or the console can be destroyed during a pulse, which locks the scanner. Its occupant
/// gets out all the same. A runtime fails the test.
/datum/unit_test/tgui_parity_b/dna_scanner_destroyed/start()
	var/mob/living/carbon/human/user = parity_user(run_loc_bottom_left)
	var/obj/machinery/computer/scan_consolenew/machine = allocate(/obj/machinery/computer/scan_consolenew)
	var/datum/tgui/ui = parity_ui(user, machine, "DnaModifier")
	machine.stat = 0
	machine.radiation_duration = 0.2
	var/obj/machinery/dna_scannernew/scanner
	var/mob/living/carbon/human/occupant
	for(var/pulse in list("pulseRadiation", "pulseUIRadiation", "pulseSERadiation"))
		scanner = allocate(/obj/machinery/dna_scannernew)
		machine.connected = scanner
		scanner.connected |= machine
		occupant = allocate(/mob/living/carbon/human)
		scanner.put_in(occupant)
		spawn()
			parity_act(machine, pulse, list(), ui)
		sleep(1)
		parity_expect(machine.irradiating, machine.radiation_duration, "dna [pulse]: irradiating")
		qdel(scanner)
		sleep(3)
		parity_expect(machine.irradiating, 0, "dna [pulse] without a scanner: ended")
		parity_expect(isturf(occupant.loc), TRUE, "dna [pulse] without a scanner: occupant ejected")

	scanner = allocate(/obj/machinery/dna_scannernew)
	machine.connected = scanner
	scanner.connected |= machine
	scanner.put_in(occupant)
	spawn()
		parity_act(machine, "pulseRadiation", list(), ui)
	sleep(1)
	parity_expect(scanner.locked, TRUE, "dna console destroyed: scanner locked before")
	qdel(machine)
	sleep(3)
	parity_expect(scanner.locked, FALSE, "dna console destroyed: scanner unlocked after")

// ---------------------------------------------------------------------------
// Chemical and condiment dispensers
// ---------------------------------------------------------------------------

/datum/unit_test/proc/parity_dispenser(var/obj/machinery/chem_dispenser/machine, var/datum/tgui/ui)
	var/obj/item/weapon/reagent_containers/glass/beaker/beaker = allocate(/obj/item/weapon/reagent_containers/glass/beaker, machine)
	if(!beaker.reagents)
		beaker.create_reagents(beaker.volume)
	machine.container = beaker
	machine.energy = 100
	machine.amount = 30
	machine.custom = 0

	parity_expect(parity_act(machine, "amount", list("amount" = 10), ui), TRUE, "dispenser amount preset: handled")
	parity_expect(machine.amount, 10, "dispenser amount preset: stored")
	parity_expect(machine.custom, 0, "dispenser amount preset: not custom")

	// A dismissed custom prompt leaves amount and custom alone (old semantics).
	parity_expect(parity_act(machine, "amount", list("amount" = 0), ui), TRUE, "dispenser amount custom: handled")
	parity_expect(machine.amount, 10, "dispenser amount custom: unchanged when the prompt is dismissed")
	parity_expect(machine.custom, 0, "dispenser amount custom: still a preset")

	var/reagent = machine.dispensable_reagents[1]
	parity_expect(parity_act(machine, "dispense", list("dispense" = reagent), ui), TRUE, "dispenser dispense: handled")
	parity_expect(beaker.reagents.total_volume, 10, "dispenser dispense: 10 units dispensed")

	parity_expect(parity_act(machine, "ejectBeaker", list(), ui), TRUE, "dispenser ejectBeaker: handled")
	parity_expect(machine.container, null, "dispenser ejectBeaker: beaker released")

/datum/unit_test/tgui_parity_b/chem_dispenser/start()
	var/mob/living/carbon/human/user = parity_user(run_loc_bottom_left)
	var/obj/machinery/chem_dispenser/machine = allocate(/obj/machinery/chem_dispenser)
	var/datum/tgui/ui = parity_ui(user, machine, "ChemDispenser")
	parity_dispenser(machine, ui)

/datum/unit_test/tgui_parity_b/condiment_dispenser/start()
	var/mob/living/carbon/human/user = parity_user(run_loc_bottom_left)
	var/obj/machinery/chem_dispenser/condiment/machine = allocate(/obj/machinery/chem_dispenser/condiment)
	var/datum/tgui/ui = parity_ui(user, machine, "ChemDispenser")
	TEST_ASSERT_EQUAL(machine.ui_variant, "condiment", "condiment dispenser keeps its variant")
	parity_dispenser(machine, ui)

// ---------------------------------------------------------------------------
// Isolation centrifuge
// ---------------------------------------------------------------------------

/datum/unit_test/tgui_parity_b/isolation_centrifuge/start()
	var/mob/living/carbon/human/user = parity_user(run_loc_bottom_left)
	var/turf/where = get_turf(user)
	var/obj/machinery/disease2/centrifuge/machine = allocate(/obj/machinery/disease2/centrifuge, where)
	var/datum/tgui/ui = parity_ui(user, machine, "IsolationCentrifuge")

	TEST_ASSERT_EQUAL(parity_act(machine, "power", list(), ui), TRUE, "centrifuge power: handled")
	TEST_ASSERT_EQUAL(machine.on, 1, "centrifuge power: running")
	TEST_ASSERT_EQUAL(parity_act(machine, "power", list(), ui), TRUE, "centrifuge power off: handled")
	TEST_ASSERT_EQUAL(machine.on, 0, "centrifuge power off: stopped")

	machine.on = 1
	TEST_ASSERT_EQUAL(parity_act(machine, "insertvial", list("insertvial" = 1), ui), TRUE, "centrifuge insertvial while running: handled")
	TEST_ASSERT_EQUAL(machine.vial_data[1], null, "centrifuge insertvial while running: refused")
	machine.on = 0

	var/obj/item/weapon/reagent_containers/glass/beaker/vial/vial = allocate(/obj/item/weapon/reagent_containers/glass/beaker/vial, where)
	user.put_in_hands(vial)
	TEST_ASSERT_EQUAL(parity_act(machine, "insertvial", list("insertvial" = 1), ui), TRUE, "centrifuge insertvial: handled")
	TEST_ASSERT_EQUAL(machine.vial_data[1] ? machine.vial_data[1].vial : null, vial, "centrifuge insertvial: vial seated")

	TEST_ASSERT_EQUAL(parity_act(machine, "ejectvial", list("ejectvial" = 1), ui), TRUE, "centrifuge ejectvial: handled")
	TEST_ASSERT_EQUAL(machine.vial_data[1], null, "centrifuge ejectvial: slot cleared")

	TEST_ASSERT_EQUAL(parity_act(machine, "interrupt", list("interrupt" = 1), ui), TRUE, "centrifuge interrupt on an empty slot: handled")
	TEST_ASSERT_EQUAL(parity_act(machine, "isolate", list("isolate" = 1), ui), TRUE, "centrifuge isolate on an empty slot: handled")
	TEST_ASSERT_EQUAL(parity_act(machine, "synthvaccine", list("synthvaccine" = 1), ui), TRUE, "centrifuge synthvaccine on an empty slot: handled")

	// A seated vial with a task can be interrupted.
	vial = allocate(/obj/item/weapon/reagent_containers/glass/beaker/vial, where)
	user.put_in_hands(vial)
	parity_act(machine, "insertvial", list("insertvial" = 1), ui)
	machine.vial_data[1].current_task = new /isolation_centrifuge_task
	machine.vial_data[1].current_task.task_type = "dish" // CENTRIFUGE_TASK_TYPE_DISH, undefed in centrifuge.dm
	TEST_ASSERT_EQUAL(parity_act(machine, "interrupt", list("interrupt" = 1), ui), TRUE, "centrifuge interrupt: handled")
	TEST_ASSERT_EQUAL(machine.vial_data[1].current_task, null, "centrifuge interrupt: task dropped")

// ---------------------------------------------------------------------------
// Disease splicer
// ---------------------------------------------------------------------------

/datum/unit_test/tgui_parity_b/disease_splicer/start()
	var/mob/living/carbon/human/user = parity_user(run_loc_bottom_left)
	var/turf/where = get_turf(user)
	var/obj/machinery/computer/diseasesplicer/machine = allocate(/obj/machinery/computer/diseasesplicer, where)
	machine.stat = 0 // the central gate refuses unpowered machines
	var/datum/tgui/ui = parity_ui(user, machine, "DiseaseSplicer")

	TEST_ASSERT_EQUAL(parity_act(machine, "erase_buffer", list(), ui), TRUE, "splicer erase_buffer: handled on an empty buffer")

	var/datum/disease2/disease/virus = allocate(/datum/disease2/disease)
	virus.effects = list(new /datum/disease2/effect/invisible)
	var/obj/item/weapon/virusdish/dish = allocate(/obj/item/weapon/virusdish, machine)
	dish.contained_virus = virus
	machine.dish = dish

	TEST_ASSERT_EQUAL(parity_act(machine, "dish_effect_to_buffer", list("dish_effect_to_buffer" = 1), ui), TRUE, "splicer dish_effect_to_buffer: handled")
	TEST_ASSERT_EQUAL(machine.dish, null, "splicer dish_effect_to_buffer: dish consumed")
	TEST_ASSERT_EQUAL(machine.memorybank, virus.effects[1], "splicer dish_effect_to_buffer: effect buffered")
	machine.scanning = 0 // dish2buffer() starts the scan animation counter

	dish = allocate(/obj/item/weapon/virusdish, machine)
	dish.contained_virus = virus
	machine.dish = dish
	TEST_ASSERT_EQUAL(parity_act(machine, "splice_buffer_to_dish", list(), ui), TRUE, "splicer splice_buffer_to_dish: handled")
	TEST_ASSERT_EQUAL(machine.splicing > 0, TRUE, "splicer splice_buffer_to_dish: splice started")

	machine.splicing = 0
	TEST_ASSERT_EQUAL(parity_act(machine, "burn_buffer_to_disk", list(), ui), TRUE, "splicer burn_buffer_to_disk: handled")
	TEST_ASSERT_EQUAL(machine.burning > 0, TRUE, "splicer burn_buffer_to_disk: burn started")

	machine.burning = 0
	TEST_ASSERT_EQUAL(parity_act(machine, "erase_buffer", list(), ui), TRUE, "splicer erase_buffer: handled")
	TEST_ASSERT_EQUAL(machine.memorybank, null, "splicer erase_buffer: buffer cleared")

	TEST_ASSERT_EQUAL(parity_act(machine, "eject_dish", list(), ui), TRUE, "splicer eject_dish: handled")
	TEST_ASSERT_EQUAL(machine.dish, null, "splicer eject_dish: dish released")

// ---------------------------------------------------------------------------
// Pathogenic incubator
// ---------------------------------------------------------------------------

/datum/unit_test/tgui_parity_b/dish_incubator/start()
	var/mob/living/carbon/human/user = parity_user(run_loc_bottom_left)
	var/turf/where = get_turf(user)
	var/obj/machinery/disease2/incubator/machine = allocate(/obj/machinery/disease2/incubator, where)
	var/datum/tgui/ui = parity_ui(user, machine, "DishIncubator")

	TEST_ASSERT_EQUAL(machine.on, 0, "incubator starts off")
	TEST_ASSERT_EQUAL(parity_act(machine, "power", list(), ui), TRUE, "incubator power: handled")
	TEST_ASSERT_EQUAL(machine.on, 1, "incubator power: running")
	TEST_ASSERT_EQUAL(parity_act(machine, "power", list(), ui), TRUE, "incubator power off: handled")
	TEST_ASSERT_EQUAL(machine.on, 0, "incubator power off: stopped")

	var/obj/item/weapon/virusdish/dish = allocate(/obj/item/weapon/virusdish, where)
	dish.open = 1
	user.put_in_hands(dish)
	TEST_ASSERT_EQUAL(parity_act(machine, "insertdish", list("insertdish" = 1), ui), TRUE, "incubator insertdish: handled")
	TEST_ASSERT_EQUAL(machine.dish_data[1] ? machine.dish_data[1].dish : null, dish, "incubator insertdish: dish seated")

	TEST_ASSERT_EQUAL(parity_act(machine, "examinedish", list("examinedish" = 1), ui), TRUE, "incubator examinedish: handled")

	machine.dish_data[1].dish.reagents.add_reagent("virusfood", 5)
	TEST_ASSERT_EQUAL(parity_act(machine, "flushdish", list("flushdish" = 1), ui), TRUE, "incubator flushdish: handled")
	TEST_ASSERT_EQUAL(machine.dish_data[1].dish.reagents.total_volume, 0, "incubator flushdish: reagents cleared")

	machine.effect_focus = 3
	TEST_ASSERT_EQUAL(parity_act(machine, "changefocus", list("changefocus" = 1), ui), TRUE, "incubator changefocus: handled")
	TEST_ASSERT_EQUAL(machine.effect_focus, 3, "incubator changefocus: unchanged when the prompt is dismissed")

	TEST_ASSERT_EQUAL(parity_act(machine, "ejectdish", list("ejectdish" = 1), ui), TRUE, "incubator ejectdish: handled")
	TEST_ASSERT_EQUAL(machine.dish_data[1], null, "incubator ejectdish: slot cleared")

// ---------------------------------------------------------------------------
// Botany editor and lysis-isolation centrifuge
// ---------------------------------------------------------------------------

/datum/unit_test/tgui_parity_b/botany_editor/start()
	var/mob/living/carbon/human/user = parity_user(run_loc_bottom_left)
	var/turf/where = get_turf(user)
	var/obj/machinery/botany/editor/machine = allocate(/obj/machinery/botany/editor, where)
	var/datum/tgui/ui = parity_ui(user, machine, "Botany")

	TEST_ASSERT_EQUAL(machine.mode, GENEGUN_MODE_SPLICE, "botany editor starts in SPLICE")
	TEST_ASSERT_EQUAL(parity_act(machine, "toggle_mode", list(), ui), TRUE, "botany editor toggle_mode: handled")
	TEST_ASSERT_EQUAL(machine.mode, GENEGUN_MODE_PURGE, "botany editor toggle_mode: switched to PURGE")

	machine.times_to_splice = 2
	TEST_ASSERT_EQUAL(parity_act(machine, "change_splice_amount", list(), ui), TRUE, "botany editor change_splice_amount: handled")
	TEST_ASSERT_EQUAL(machine.times_to_splice, 2, "botany editor change_splice_amount: unchanged when the prompt is dismissed")

	// Nothing loaded: apply_gene is refused.
	TEST_ASSERT_EQUAL(parity_act(machine, "apply_gene", list(), ui), TRUE, "botany editor apply_gene: handled with nothing loaded")
	TEST_ASSERT_EQUAL(machine.active, 0, "botany editor apply_gene: refused with nothing loaded")

	var/obj/item/weapon/disk/botany/disk = allocate(/obj/item/weapon/disk/botany, machine)
	machine.loaded_disk = disk
	TEST_ASSERT_EQUAL(parity_act(machine, "eject_disk", list(), ui), TRUE, "botany editor eject_disk: handled")
	TEST_ASSERT_EQUAL(machine.loaded_disk, null, "botany editor eject_disk: disk released")

	var/obj/item/seeds/packet = allocate(/obj/item/seeds, machine)
	packet.seed = new /datum/seed
	packet.seed.name = "parity crop"
	machine.loaded_seed = packet
	TEST_ASSERT_EQUAL(parity_act(machine, "eject_packet", list(), ui), TRUE, "botany editor eject_packet: handled")
	TEST_ASSERT_EQUAL(machine.loaded_seed, null, "botany editor eject_packet: packet released")

/datum/unit_test/tgui_parity_b/botany_isolator/start()
	var/mob/living/carbon/human/user = parity_user(run_loc_bottom_left)
	var/turf/where = get_turf(user)
	var/obj/machinery/botany/extractor/machine = allocate(/obj/machinery/botany/extractor, where)
	var/datum/tgui/ui = parity_ui(user, machine, "Botany")

	TEST_ASSERT_EQUAL(parity_act(machine, "scan_genome", list(), ui), TRUE, "botany isolator scan_genome: handled with nothing loaded")
	TEST_ASSERT_EQUAL(machine.genetics, null, "botany isolator scan_genome: nothing scanned")
	TEST_ASSERT_EQUAL(parity_act(machine, "clear_buffer", list(), ui), TRUE, "botany isolator clear_buffer: handled on an empty buffer")
	TEST_ASSERT_EQUAL(parity_act(machine, "eject_packet", list(), ui), TRUE, "botany isolator eject_packet: handled with nothing loaded")

	var/obj/item/weapon/disk/botany/disk = allocate(/obj/item/weapon/disk/botany, machine)
	machine.loaded_disk = disk
	TEST_ASSERT_EQUAL(parity_act(machine, "get_gene", list("get_gene" = "mutation"), ui), TRUE, "botany isolator get_gene: handled without a scanned genome")
	TEST_ASSERT_EQUAL(disk.genes.len, 0, "botany isolator get_gene: nothing written without a genome")

	// With a scanned genome in the buffer, get_gene deposits a gene on the disk.
	machine.genetics = new /datum/seed
	machine.genetics.name = "parity crop"
	var/genes_before = disk.genes.len
	TEST_ASSERT_EQUAL(parity_act(machine, "get_gene", list("get_gene" = "mutation"), ui), TRUE, "botany isolator get_gene: handled")
	TEST_ASSERT_EQUAL(disk.genes.len, genes_before + 1, "botany isolator get_gene: gene written to the disk")
	TEST_ASSERT_EQUAL(machine.eject_disk, 1, "botany isolator get_gene: disk marked for ejection")

	TEST_ASSERT_EQUAL(parity_act(machine, "clear_buffer", list(), ui), TRUE, "botany isolator clear_buffer: handled")
	TEST_ASSERT_EQUAL(machine.genetics, null, "botany isolator clear_buffer: buffer cleared")

	TEST_ASSERT_EQUAL(parity_act(machine, "eject_disk", list(), ui), TRUE, "botany isolator eject_disk: handled")
	TEST_ASSERT_EQUAL(machine.loaded_disk, null, "botany isolator eject_disk: disk released")

// ---------------------------------------------------------------------------
// Disposal bin and compactor
// ---------------------------------------------------------------------------

// New() waits before it looks for a trunk. A runtime fails the test.
/datum/unit_test/tgui_parity_b/disposal_deleted_early/start()
	qdel(allocate(/obj/machinery/disposal))
	sleep(6)

// Nor does a flush, which waits for its animation.
/datum/unit_test/tgui_parity_b/disposal_deleted_flushing/start()
	var/obj/machinery/disposal/bin = allocate(/obj/machinery/disposal)
	var/obj/machinery/disposal/deliveryChute/chute = allocate(/obj/machinery/disposal/deliveryChute)
	spawn()
		bin.flush()
	spawn()
		chute.flush()
	sleep(1)
	qdel(bin)
	qdel(chute)
	sleep(15)

/datum/unit_test/tgui_parity_b/disposal_bin/start()
	var/mob/living/carbon/human/user = parity_user(run_loc_bottom_left)
	var/obj/machinery/disposal/machine = allocate(/obj/machinery/disposal)
	// New() looks for the trunk from a spawn(); do it now instead of waiting for it.
	machine.handle_trunk()
	var/datum/tgui/ui = parity_ui(user, machine, "DisposalBin")

	machine.mode = 0
	TEST_ASSERT_EQUAL(parity_act(machine, "pump", list("pump" = 1), ui), TRUE, "disposal pump on: handled")
	TEST_ASSERT_EQUAL(machine.mode, 1, "disposal pump on: mode 1")
	TEST_ASSERT_EQUAL(parity_act(machine, "pump", list("pump" = 0), ui), TRUE, "disposal pump off: handled")
	TEST_ASSERT_EQUAL(machine.mode, 0, "disposal pump off: mode 0")

	TEST_ASSERT_EQUAL(parity_act(machine, "handle", list("handle" = 1), ui), TRUE, "disposal handle engage: handled")
	TEST_ASSERT_EQUAL(machine.flush, 1, "disposal handle engage: flush on")
	TEST_ASSERT_EQUAL(parity_act(machine, "handle", list("handle" = 0), ui), TRUE, "disposal handle disengage: handled")
	TEST_ASSERT_EQUAL(machine.flush, 0, "disposal handle disengage: flush off")

	var/obj/item/weapon/paper/litter = allocate(/obj/item/weapon/paper, machine)
	TEST_ASSERT_EQUAL(parity_act(machine, "eject", list("eject" = 1), ui), TRUE, "disposal eject: handled")
	TEST_ASSERT_EQUAL(litter.loc == machine, FALSE, "disposal eject: contents ejected")

	machine.mode = -1
	TEST_ASSERT_EQUAL(parity_act(machine, "pump", list("pump" = 1), ui), TRUE, "disposal pump while disabled: handled")
	TEST_ASSERT_EQUAL(machine.mode, -1, "disposal pump while disabled: refused")

/datum/unit_test/tgui_parity_b/compactor/start()
	var/mob/living/carbon/human/user = parity_user(run_loc_bottom_left)
	var/obj/machinery/disposal/compactor/machine = allocate(/obj/machinery/disposal/compactor)
	// New() looks for the trunk from a spawn(); do it now instead of waiting for it.
	machine.handle_trunk()
	var/datum/tgui/ui = parity_ui(user, machine, "DisposalBin")
	machine.anchored = 1
	machine.req_access = list()
	machine.req_one_access = null
	machine.flush_count = machine.flush_every_ticks
	new /obj/item/weapon/paper(machine)

	// The user inside the bin cannot reach the controls.
	user.forceMove(machine)
	TEST_ASSERT_EQUAL(parity_act(machine, "compact", list("compact" = 1), ui), TRUE, "compactor inside the bin: handled")
	TEST_ASSERT_EQUAL(machine.flush, 0, "compactor inside the bin: refused")

	user.forceMove(run_loc_bottom_left)
	TEST_ASSERT_EQUAL(parity_act(machine, "compact", list("compact" = 1), ui), TRUE, "compactor compact: handled")
	TEST_ASSERT_EQUAL(machine.flush, 1, "compactor compact: cycle started")

	// Unanchored: inert.
	machine.flush = 0
	machine.anchored = 0
	TEST_ASSERT_EQUAL(parity_act(machine, "compact", list("compact" = 1), ui), TRUE, "compactor unanchored: handled")
	TEST_ASSERT_EQUAL(machine.flush, 0, "compactor unanchored: refused")
	machine.anchored = 1

	// The inherited disposal actions still work through the compactor override.
	machine.mode = 0
	TEST_ASSERT_EQUAL(parity_act(machine, "pump", list("pump" = 1), ui), TRUE, "compactor pump: handled")
	TEST_ASSERT_EQUAL(machine.mode, 1, "compactor pump: mode 1")

// ---------------------------------------------------------------------------
// Accounting computer
// ---------------------------------------------------------------------------

/datum/unit_test/tgui_parity_b/accounting/start()
	var/turf/spot = get_test_turf(0, 0)
	var/mob/living/carbon/human/user = parity_user(spot)
	var/obj/machinery/computer/accounting/machine = allocate(/obj/machinery/computer/accounting, spot)
	var/datum/tgui/ui = parity_ui(user, machine, "Accounting")

	machine.minuend = 100
	machine.subtrahend = 40
	machine.savings = 0
	machine.req_access = null
	machine.req_one_access = null
	machine.req_access_txt = null
	machine.req_one_access_txt = null
	user.forceMove(machine.loc)
	TEST_ASSERT_EQUAL(machine.allowed(user), TRUE, "accounting: user passes the access check")
	TEST_ASSERT_EQUAL(in_range(machine, user), TRUE, "accounting: user is in range")
	TEST_ASSERT_EQUAL(parity_act(machine, "reg", list("reg" = "60"), ui), TRUE, "accounting reg: handled")
	TEST_ASSERT_EQUAL(machine.oldgood, 1, "accounting reg: correct answer accepted")
	TEST_ASSERT_EQUAL(machine.savings, 60, "accounting reg: savings credited")
	TEST_ASSERT_EQUAL(machine.oldentry, 60, "accounting reg: entry recorded")

	TEST_ASSERT_EQUAL(parity_act(machine, "reg", list("reg" = "nonsense"), ui), TRUE, "accounting reg non-numeric: handled")
	TEST_ASSERT_EQUAL(machine.oldentry, 60, "accounting reg non-numeric: ignored")

// ---------------------------------------------------------------------------
// Palette
// ---------------------------------------------------------------------------

/datum/unit_test/tgui_parity_b/palette/start()
	var/mob/living/carbon/human/user = parity_user(run_loc_bottom_left)
	var/turf/where = get_turf(user)
	var/obj/item/palette/machine = allocate(/obj/item/palette, where)
	var/datum/tgui/ui = parity_ui(user, machine, "Palette")

	machine.stored_colours["1"] = "#ff0000"
	machine.nanopaint_indexes["1"] = PAINTLIGHT_NONE
	machine.components["1"] = list()
	machine.tagindex = 1

	var/obj/item/painting_brush/brush = allocate(/obj/item/painting_brush, where)
	user.put_in_hands(brush)

	TEST_ASSERT_EQUAL(parity_act(machine, "colour", list("colour" = "1", "act" = "apply"), ui), TRUE, "palette apply: handled")
	TEST_ASSERT_EQUAL(brush.paint_color, "#ff0000", "palette apply: colour applied to the brush")

	TEST_ASSERT_EQUAL(parity_act(machine, "colour", list("colour" = "1", "act" = "duplicate"), ui), TRUE, "palette duplicate: handled")
	TEST_ASSERT_EQUAL(machine.tagindex, 2, "palette duplicate: new tag created")
	TEST_ASSERT_EQUAL(machine.stored_colours["2"], "#ff0000", "palette duplicate: colour copied")

	TEST_ASSERT_EQUAL(parity_act(machine, "colour", list("colour" = "2", "act" = "delete"), ui), TRUE, "palette delete: handled")
	TEST_ASSERT_EQUAL(machine.stored_colours["2"], null, "palette delete: colour removed")

	TEST_ASSERT_EQUAL(parity_act(machine, "wash_pencil", list(), ui), TRUE, "palette wash_pencil: handled")

/// The colours on the palette show on its icon and on the sprite in its holder's hand.
/datum/unit_test/palette_icon/start()
	var/mob/living/carbon/human/user = parity_user(run_loc_bottom_left)
	var/turf/where = get_turf(user)
	var/obj/item/palette/palette = allocate(/obj/item/palette, where)
	var/obj/item/painting_brush/brush = allocate(/obj/item/painting_brush, where)
	var/datum/tgui/ui = parity_ui(user, palette, "Palette")
	user.put_in_hands(brush)
	user.put_in_hands(palette)
	TEST_ASSERT_EQUAL(paint_spots(palette.overlays), "", "a new palette is blank")

	brush.paint_color = "#ff0000"
	palette.attackby(brush, user)
	brush.paint_color = "#0000ff"
	palette.attackby(brush, user)
	TEST_ASSERT_EQUAL(paint_spots(palette.overlays), "1 #ff0000, 2 #0000ff", "added colours show")
	for(var/hand in list(GRASP_LEFT_HAND, GRASP_RIGHT_HAND))
		var/image/held = palette.dynamic_overlay["[HAND_LAYER]-[hand]"]
		TEST_ASSERT_EQUAL(paint_spots(held.overlays), "1 #ff0000, 2 #0000ff", "added colours show in hand [hand]")

	parity_act(palette, "colour", list("colour" = "1", "act" = "duplicate"), ui)
	TEST_ASSERT_EQUAL(paint_spots(palette.overlays), "1 #ff0000, 2 #0000ff, 3 #ff0000", "a duplicated colour shows")

	parity_act(palette, "colour", list("colour" = "1", "act" = "delete"), ui)
	TEST_ASSERT_EQUAL(paint_spots(palette.overlays), "1 #0000ff, 2 #ff0000", "a deleted colour is gone")

	while(palette.stored_colours.len < 13)
		palette.attackby(brush, user)
	TEST_ASSERT_EQUAL(palette.overlays.len, 13, "every colour shows on a full palette")
	for(var/mutable_appearance/spot as anything in palette.overlays)
		TEST_ASSERT(icon_exists(palette.icon, spot.icon_state), "[spot.icon_state] is in the palette's icon")

/// The numbers and colours of the paint spots among some overlays, in order.
/datum/unit_test/palette_icon/proc/paint_spots(list/spots)
	. = list()
	for(var/mutable_appearance/spot as anything in spots)
		. += "[replacetext(spot.icon_state, "palette-color", "")] [spot.color]"
	return jointext(., ", ")

// ---------------------------------------------------------------------------
// Space piano and handheld instruments
// ---------------------------------------------------------------------------

/datum/unit_test/tgui_parity_b/instrument/start()
	var/mob/living/carbon/human/user = parity_user(run_loc_bottom_left)
	var/obj/structure/piano/machine = allocate(/obj/structure/piano)
	var/datum/song/song = machine.song
	var/datum/tgui/ui = parity_ui(user, song, "Instrument")
	song.lines = list("c,d", "e,f")

	TEST_ASSERT_EQUAL(parity_act(song, "newsong", list(), ui), TRUE, "instrument newsong: handled")
	TEST_ASSERT_EQUAL(song.lines.len, 0, "instrument newsong: lines cleared")

	song.lines = list("c,d", "e,f")
	song.tempo = 5
	song.repeat = 0
	var/tempo_before = song.tempo
	TEST_ASSERT_EQUAL(parity_act(song, "tempo", list("tempo" = 1), ui), TRUE, "instrument tempo: handled")
	TEST_ASSERT_EQUAL(song.tempo > tempo_before, TRUE, "instrument tempo: tempo raised")
	TEST_ASSERT_EQUAL(parity_act(song, "repeat", list("repeat" = 1), ui), TRUE, "instrument repeat: handled")
	TEST_ASSERT_EQUAL(song.repeat, 1, "instrument repeat: incremented")

	song.live_octave_base = 5
	TEST_ASSERT_EQUAL(parity_act(song, "increase_octave", list(), ui), TRUE, "instrument increase_octave: handled")
	TEST_ASSERT_EQUAL(song.live_octave_base, 6, "instrument increase_octave: octave up")
	TEST_ASSERT_EQUAL(parity_act(song, "decrease_octave", list(), ui), TRUE, "instrument decrease_octave: handled")
	TEST_ASSERT_EQUAL(song.live_octave_base, 5, "instrument decrease_octave: octave down")

	song.show_playhelp = FALSE
	TEST_ASSERT_EQUAL(parity_act(song, "toggle_playhelp", list(), ui), TRUE, "instrument toggle_playhelp: handled")
	TEST_ASSERT_EQUAL(song.show_playhelp, TRUE, "instrument toggle_playhelp: shown")
	song.show_edithelp = FALSE
	TEST_ASSERT_EQUAL(parity_act(song, "toggle_edithelp", list(), ui), TRUE, "instrument toggle_edithelp: handled")
	TEST_ASSERT_EQUAL(song.show_edithelp, TRUE, "instrument toggle_edithelp: shown")

	song.recording = FALSE
	TEST_ASSERT_EQUAL(parity_act(song, "toggle_recording", list(), ui), TRUE, "instrument toggle_recording: handled")
	TEST_ASSERT_EQUAL(song.recording, TRUE, "instrument toggle_recording: recording")
	TEST_ASSERT_EQUAL(parity_act(song, "toggle_recording", list(), ui), TRUE, "instrument toggle_recording off: handled")

	TEST_ASSERT_EQUAL(parity_act(song, "play_note", list("play_note" = 1, "play_sharp" = "s", "play_oct" = 5), ui), TRUE, "instrument play_note: handled")

	song.playing = 0
	TEST_ASSERT_EQUAL(parity_act(song, "play", list(), ui), TRUE, "instrument play: handled")
	TEST_ASSERT_EQUAL(song.playing, 1, "instrument play: playing")
	// Stop the spawned playsong() before it can run on.
	TEST_ASSERT_EQUAL(parity_act(song, "stop", list(), ui), TRUE, "instrument stop: handled")
	TEST_ASSERT_EQUAL(song.playing, 0, "instrument stop: stopped")

	song.lines = list("c", "d")
	TEST_ASSERT_EQUAL(parity_act(song, "moveline", list("moveline" = 2, "dir" = -1), ui), TRUE, "instrument moveline up: handled")
	TEST_ASSERT_EQUAL(song.lines[1], "d", "instrument moveline: second line moved up")
	TEST_ASSERT_EQUAL(parity_act(song, "moveline", list("moveline" = 1, "dir" = 1), ui), TRUE, "instrument moveline down: handled")
	TEST_ASSERT_EQUAL(song.lines[2], "d", "instrument moveline: first line moved down")

	TEST_ASSERT_EQUAL(parity_act(song, "deleteline", list("deleteline" = 1), ui), TRUE, "instrument deleteline: handled")
	TEST_ASSERT_EQUAL(song.lines.len, 2, "instrument deleteline: refused without a confirmation")

	TEST_ASSERT_EQUAL(parity_act(song, "newline", list(), ui), TRUE, "instrument newline: handled")
	TEST_ASSERT_EQUAL(song.lines.len, 2, "instrument newline: unchanged when the prompt is dismissed")
	TEST_ASSERT_EQUAL(parity_act(song, "modifyline", list("modifyline" = 1), ui), TRUE, "instrument modifyline: handled")
	TEST_ASSERT_EQUAL(song.lines[1], "c", "instrument modifyline: unchanged when the prompt is dismissed")
	TEST_ASSERT_EQUAL(parity_act(song, "import", list(), ui), TRUE, "instrument import: handled")
	sleep(1) // An import replaces the lines in a spawn()
	TEST_ASSERT_EQUAL(song.lines.len, 2, "instrument import: unchanged when the prompt is dismissed")

// The song outlives a wait that its instrument doesn't. A runtime fails the test.
/datum/unit_test/tgui_parity_b/instrument_destroyed/start()
	var/mob/living/carbon/human/user = parity_user(run_loc_bottom_left)
	var/obj/structure/piano/piano = allocate(/obj/structure/piano)
	var/datum/song/song = piano.song
	var/datum/tgui/ui = parity_ui(user, song, "Instrument")
	TEST_ASSERT_EQUAL(song.can_edit(user), TRUE, "instrument destroyed: player can edit the song before")

	song.lines = list("c")
	TEST_ASSERT_EQUAL(parity_act(song, "play", list(), ui), TRUE, "instrument destroyed: playing")
	sleep(1)
	TEST_ASSERT_EQUAL(song.playing, 1, "instrument destroyed: still on the last note")
	qdel(piano)
	TEST_ASSERT_EQUAL(song.can_edit(user), FALSE, "instrument destroyed: nothing left to edit after")
	sleep(song.tempo + 1) // playsong() ends and tries to update the window

// The old custom status proc: restrained or lying users were read-only,
// telekinetics reached the instrument at range, 2-4 tiles were not interactive
// and beyond 4 tiles the window closed.
/datum/unit_test/tgui_parity_b/instrument/status/start()
	var/turf/spot = get_test_turf(0, 0)
	var/mob/living/carbon/human/user = parity_user(spot)
	var/obj/structure/piano/piano = allocate(/obj/structure/piano, spot)
	var/datum/song/song = piano.song
	var/datum/ui_state/state = song.ui_state(user)
	TEST_ASSERT_EQUAL(song.instrumentObj, piano, "instrument state: song belongs to the piano")
	TEST_ASSERT_EQUAL(ispath(state.type, /datum/ui_state/instrument), TRUE, "instrument state: custom state in use")

	user.forceMove(piano.loc)
	TEST_ASSERT_EQUAL(state.can_use_topic(song, user), UI_INTERACTIVE, "instrument state: adjacent user interacts")

	user.lying = TRUE
	TEST_ASSERT_EQUAL(state.can_use_topic(song, user) != UI_INTERACTIVE, TRUE, "instrument state: lying user is read-only")
	user.lying = FALSE

	user.forceMove(get_step(piano, NORTH))
	user.forceMove(get_step(user, NORTH))
	TEST_ASSERT_EQUAL(get_dist(piano, user), 2, "instrument state: two tiles north")
	TEST_ASSERT_EQUAL(state.can_use_topic(song, user) != UI_INTERACTIVE, TRUE, "instrument state: 2 tiles away is read-only")

	user.forceMove(get_step(user, NORTH))
	TEST_ASSERT_EQUAL(state.can_use_topic(song, user) != UI_INTERACTIVE, TRUE, "instrument state: 3 tiles away is read-only")

	user.forceMove(get_step(user, NORTH))
	TEST_ASSERT_EQUAL(state.can_use_topic(song, user) != UI_INTERACTIVE, TRUE, "instrument state: 4 tiles away is read-only")

	user.forceMove(get_step(user, NORTH))
	TEST_ASSERT_EQUAL(state.can_use_topic(song, user), UI_CLOSE, "instrument state: out of range closes")

	user.forceMove(get_step(piano, EAST))
	TEST_ASSERT_EQUAL(get_dist(piano, user), 1, "instrument state: one tile east")
	user.mutations |= M_TK
	TEST_ASSERT_EQUAL(state.can_use_topic(song, user), UI_INTERACTIVE, "instrument state: telekinesis reaches at range")
	user.mutations &= ~M_TK

// The old ui_interact refused the piano window while the piano was loose.
/datum/unit_test/tgui_parity_b/piano
	abstract_type = /datum/unit_test/tgui_parity_b/piano

/datum/unit_test/tgui_parity_b/piano/unanchored/start()
	var/turf/spot = get_test_turf(0, 0)
	var/mob/living/carbon/human/user = parity_user(spot)
	var/obj/structure/piano/piano = allocate(/obj/structure/piano, spot)
	piano.anchored = 0
	user.machine = null
	piano.tgui_interact(user)
	TEST_ASSERT_EQUAL(user.machine, null, "piano unanchored: window not claimed")
	piano.anchored = 1
	piano.tgui_interact(user)
	TEST_ASSERT_EQUAL(user.machine, piano, "piano anchored: window claims the machine")

// ---------------------------------------------------------------------------
// Synthesizer 3.0
// ---------------------------------------------------------------------------

/datum/unit_test/tgui_parity_b/synthesizer/start()
	var/mob/living/carbon/human/user = parity_user(run_loc_bottom_left)
	var/obj/structure/synthesized_instrument/synthesizer/machine = allocate(/obj/structure/synthesized_instrument/synthesizer)
	var/datum/tgui/ui = parity_ui(user, machine, "Synthesizer")
	machine.anchored = 1
	// The synthesizer builds its own sound_player (with a real instrument) in New().
	var/datum/synthesized_song/song = machine.player.song
	TEST_ASSERT_EQUAL(parity_act(machine, "newsong", list(), ui), TRUE, "synth newsong: handled")
	TEST_ASSERT_EQUAL(parity_act(machine, "tempo", list("value" = 1), ui), TRUE, "synth tempo: handled")
	var/volume_before = machine.player.volume
	TEST_ASSERT_EQUAL(parity_act(machine, "volume", list("value" = -1), ui), TRUE, "synth volume: handled")
	TEST_ASSERT_EQUAL(machine.player.volume, volume_before - 1, "synth volume: lowered by one")

	TEST_ASSERT_EQUAL(parity_act(machine, "transposition", list("value" = 1), ui), TRUE, "synth transposition: handled")
	TEST_ASSERT_EQUAL(song.transposition, 1, "synth transposition: raised")
	TEST_ASSERT_EQUAL(parity_act(machine, "min_octave", list("value" = 1), ui), TRUE, "synth min_octave: handled")
	TEST_ASSERT_EQUAL(parity_act(machine, "max_octave", list("value" = -1), ui), TRUE, "synth max_octave: handled")
	TEST_ASSERT_EQUAL(parity_act(machine, "sustain_timer", list("value" = 1), ui), TRUE, "synth sustain_timer: handled")

	song.linear_decay = 1
	TEST_ASSERT_EQUAL(parity_act(machine, "decay", list("value" = 0), ui), TRUE, "synth decay: handled")
	TEST_ASSERT_EQUAL(song.linear_decay, 0, "synth decay: decay disabled")

	song.autorepeat = 0
	TEST_ASSERT_EQUAL(parity_act(machine, "autorepeat", list("value" = 1), ui), TRUE, "synth autorepeat: handled")
	TEST_ASSERT_EQUAL(song.autorepeat, 1, "synth autorepeat: enabled")

	machine.player.three_dimensional_sound = 0
	TEST_ASSERT_EQUAL(parity_act(machine, "3d_sound", list("value" = 1), ui), TRUE, "synth 3d_sound: handled")
	TEST_ASSERT_EQUAL(machine.player.three_dimensional_sound, 1, "synth 3d_sound: enabled")

	TEST_ASSERT_EQUAL(parity_act(machine, "soft_coeff", list("value" = 1), ui), TRUE, "synth soft_coeff: handled")
	TEST_ASSERT_EQUAL(parity_act(machine, "instrument", list(), ui), TRUE, "synth instrument: handled")

	// "abc" is not a number: the old handler refused it instead of assigning null.
	song.playing = 0
	TEST_ASSERT_EQUAL(parity_act(machine, "play", list("value" = "abc"), ui), TRUE, "synth play with a non-numeric value: handled")
	TEST_ASSERT_EQUAL(song.playing, 0, "synth play with a non-numeric value: refused")

	song.playing = 0
	TEST_ASSERT_EQUAL(parity_act(machine, "play", list("value" = 0), ui), TRUE, "synth play: handled")
	TEST_ASSERT_EQUAL(song.playing, 0, "synth play: stopped")

	// The NanoUI window had no anchored gate; the current build does.
	machine.anchored = 0
	TEST_ASSERT_EQUAL(parity_act(machine, "newsong", list(), ui), TRUE, "synth unanchored: handled")
	TEST_ASSERT_EQUAL(parity_act(machine, "volume", list("value" = 1), ui), TRUE, "synth unanchored volume: handled")

// ---------------------------------------------------------------------------
// Guards for fixtures that are missing (these dereferenced null before)
// ---------------------------------------------------------------------------

/// A console with no linked telepad refuses to recalibrate instead of runtiming on the pad's parts.
/datum/unit_test/tgui_parity_b/telescience/no_telepad/start()
	var/mob/living/carbon/human/user = parity_user(run_loc_bottom_left)
	var/obj/machinery/computer/telescience/machine = allocate(/obj/machinery/computer/telescience)
	machine.stat = 0
	machine.telepad = null
	machine.x_off = 42
	machine.y_off = 42
	var/datum/tgui/ui = parity_ui(user, machine, "TelescienceConsole")
	TEST_ASSERT_EQUAL(parity_act(machine, "recal", list(), ui), TRUE, "telescience recal without a telepad: handled")
	TEST_ASSERT_EQUAL(machine.x_off, 42, "telescience recal without a telepad: x offset left alone")
	TEST_ASSERT_EQUAL(machine.y_off, 42, "telescience recal without a telepad: y offset left alone")
	TEST_ASSERT_EQUAL(parity_act(machine, "send", list(), ui), TRUE, "telescience send without a telepad: handled")
	TEST_ASSERT_EQUAL(parity_act(machine, "receive", list(), ui), TRUE, "telescience receive without a telepad: handled")
	TEST_ASSERT_EQUAL(islist(machine.ui_data(user)), TRUE, "telescience ui_data without a telepad: built")

/// A hub whose pods are missing opens no window and says so, instead of runtiming on the pods' distance.
/datum/unit_test/tgui_parity_b/mind_machine/no_pods/attack_hand/start()
	var/mob/living/carbon/human/user = parity_user(run_loc_bottom_left)
	var/obj/machinery/mind_machine/mind_machine_hub/machine = allocate(/obj/machinery/mind_machine/mind_machine_hub, get_test_turf(4, 4))
	machine.stat = 0
	machine.attack_hand(user)
	TEST_ASSERT_EQUAL(machine.podsConnected, FALSE, "mind machine attack_hand without pods: not connected")
	TEST_ASSERT_EQUAL(isnull(SStgui.get_open_ui(user, machine)), TRUE, "mind machine attack_hand without pods: no window")

/// The window actions of a hub whose pods went missing are refused instead of runtiming.
/datum/unit_test/tgui_parity_b/mind_machine/no_pods/ui_act/start()
	var/mob/living/carbon/human/user = parity_user(run_loc_bottom_left)
	var/obj/machinery/mind_machine/mind_machine_hub/machine = allocate(/obj/machinery/mind_machine/mind_machine_hub, get_test_turf(4, 4))
	machine.stat = 0
	var/datum/tgui/ui = parity_ui(user, machine, "MindMachine")
	TEST_ASSERT_EQUAL(parity_act(machine, "scan_start", list(), ui), TRUE, "mind machine scan_start without pods: refused")
	TEST_ASSERT_EQUAL(machine.currentlySwapping, 0, "mind machine scan_start without pods: nothing started")
	TEST_ASSERT_EQUAL(islist(machine.ui_data(user)), TRUE, "mind machine ui_data without pods: built")

/// A pod can be destroyed while the hub scans, and the other one still opens after. A runtime fails the test.
/datum/unit_test/tgui_parity_b/mind_machine/pod_destroyed/start()
	var/mob/living/carbon/human/user = parity_user(run_loc_bottom_left)
	var/obj/machinery/mind_machine/mind_machine_hub/machine = allocate(/obj/machinery/mind_machine/mind_machine_hub, get_test_turf(2, 2))
	allocate(/obj/machinery/mind_machine/mind_machine_pod, get_test_turf(1, 2))
	allocate(/obj/machinery/mind_machine/mind_machine_pod, get_test_turf(3, 2))
	var/datum/tgui/ui = parity_ui(user, machine, "MindMachine")
	machine.stat = 0
	machine.findConnections()
	machine.connectOne.put_in(allocate(/mob/living/carbon/human))
	machine.connectTwo.put_in(allocate(/mob/living/carbon/human))
	spawn()
		parity_act(machine, "scan_start", list(), ui)
	sleep(1)
	TEST_ASSERT_EQUAL(machine.currentlySwapping, TRUE, "mind machine pod destroyed: scanning")
	qdel(machine.connectOne)
	sleep(2 SECONDS)
	TEST_ASSERT_EQUAL(machine.currentlySwapping, FALSE, "mind machine pod destroyed: scan ended")
	machine.unlockPods()
	TEST_ASSERT_EQUAL(machine.lockedPods, FALSE, "mind machine pod destroyed: the other pod unlocked")

/// The hub can be destroyed too. Nothing else unlocks the pods, so they open without it.
/datum/unit_test/tgui_parity_b/mind_machine/hub_destroyed/start()
	var/obj/machinery/mind_machine/mind_machine_hub/machine = allocate(/obj/machinery/mind_machine/mind_machine_hub, get_test_turf(2, 2))
	var/obj/machinery/mind_machine/mind_machine_pod/pod = allocate(/obj/machinery/mind_machine/mind_machine_pod, get_test_turf(1, 2))
	allocate(/obj/machinery/mind_machine/mind_machine_pod, get_test_turf(3, 2))
	machine.findConnections()
	var/mob/living/carbon/human/occupant = allocate(/mob/living/carbon/human)
	pod.put_in(occupant)
	machine.lockedPods = TRUE
	qdel(machine)
	pod.relaymove(occupant)
	TEST_ASSERT_EQUAL(isturf(occupant.loc), TRUE, "mind machine hub destroyed: occupant out of the pod")
