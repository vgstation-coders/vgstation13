/obj/machinery/sammi_test_worker
	name = "test slow machine"
	var/started = FALSE

/obj/machinery/sammi_test_worker/attackby(var/obj/item/O, var/mob/user)
	started = TRUE
	do_after(user, user, 1 HOURS, 1)
	return TRUE

/mob/living/carbon/human/sammi_test_listener
	var/list/heard = list()

/mob/living/carbon/human/sammi_test_listener/Hear(var/datum/speech/speech, var/rendered_speech = "")
	heard.Add(speech.message)

/datum/unit_test/sammi_program
	abstract_type = /datum/unit_test/sammi_program

/datum/unit_test/sammi_program/proc/make_sammi(var/turf/T)
	var/mob/living/silicon/robot/mommi/sammi/programmable/S = allocate(/mob/living/silicon/robot/mommi/sammi/programmable, T)
	S.anchored = TRUE
	if(S.cellhold)
		S.add_cell(S.cellhold)
		S.cellhold = null
	else if(!S.get_cell())
		S.add_cell(new /obj/item/weapon/cell/high(S))
	if(!S.automaton_core)
		S.automaton_core = allocate(/obj/item/device/automaton_circuit, S)
	if(!S.sammi_program)
		S.sammi_program = new /datum/npc_program()
	S.locked = FALSE
	S.updateicon()
	return S

/datum/unit_test/sammi_program/proc/make_controller(var/mob/living/silicon/robot/mommi/sammi/programmable/S)
	if(!S.controller)
		S.controller = new /datum/sammi_controller(S)
	S.controller.program = S.sammi_program
	S.controller.paused = FALSE
	return S.controller

/datum/unit_test/sammi_program/proc/start_controller(var/datum/sammi_controller/C)
	C.pending_signals.Cut()
	C.running = TRUE
	C.reset_execution()
	C.set_paused(FALSE)
	C.log_line("Started routine.")

/datum/unit_test/sammi_program/proc/run_controller(var/mob/living/silicon/robot/mommi/sammi/programmable/S, var/datum/sammi_controller/C, var/max_ticks = 40)
	for(var/i = 1 to max_ticks)
		if(!C.running || C.busy)
			break
		S.attack_delayer.next_allowed = 0
		C.tick()

/datum/unit_test/sammi_program/validation_and_blueprint/start()
	var/turf/T = locate(run_loc_bottom_left.x + 2, run_loc_bottom_left.y + 2, run_loc_bottom_left.z)
	var/mob/living/carbon/human/U = allocate(/mob/living/carbon/human, get_step(T, SOUTH))
	var/obj/item/weapon/disk/sammi_program/D = allocate(/obj/item/weapon/disk/sammi_program, U)
	var/datum/tgui/ui = allocate(/datum/tgui, U, D.programmer_ui, "SammiProgrammer", "SAMMI Programmer")
	ui.status = UI_INTERACTIVE
	usr = U
	var/datum/sammi_programmer_ui/dui = D.programmer_ui

	TEST_ASSERT(dui.ui_act("save_program", list("name" = "Bad", "blocks" = "not a list"), ui, deep_inventory_state) && dui.last_notice_is_error, "blocks as string rejected")
	TEST_ASSERT(dui.ui_act("save_program", list("name" = "Bad", "blocks" = 5), ui, deep_inventory_state) && dui.last_notice_is_error, "blocks as number rejected")
	TEST_ASSERT(dui.ui_act("save_program", list("name" = "Bad", "blocks" = list("wait", 4)), ui, deep_inventory_state) && dui.last_notice_is_error, "non-list block entries rejected")
	var/list/oversized = list()
	for(var/i = 1 to NPC_PROGRAM_MAX_BLOCKS + 1)
		oversized.Add(list("op" = "wait"))
	TEST_ASSERT(dui.ui_act("save_program", list("name" = "Bad", "blocks" = oversized), ui, deep_inventory_state) && dui.last_notice_is_error, "oversized block list rejected")
	TEST_ASSERT_EQUAL(D.program.name, "Untitled Program", "rejected payloads left the program untouched")

	var/list/valid_blocks = list(
		list("op" = "set_var", "params" = list("var" = "x", "value" = "5")),
		list("op" = "wait", "params" = list("ticks" = 999)),
		list("op" = "use_on_mob", "params" = list("dir" = "south", "match" = "Bob")),
		list("op" = "repeat", "params" = list("count" = 2), "children" = list(
			list("op" = "wait", "params" = list("ticks" = 1)),
		)),
	)
	TEST_ASSERT(dui.ui_act("save_program", list("name" = "TestBP", "loop_program" = FALSE, "blocks" = valid_blocks), ui, deep_inventory_state) && !dui.last_notice_is_error, "valid save accepted")
	TEST_ASSERT_EQUAL(D.program.blocks[2]["params"]["ticks"], NPC_PROGRAM_MAX_WAIT, "wait ticks clamped")
	TEST_ASSERT_EQUAL(D.program.blocks[3]["params"]["dir"], "south", "valid direction preserved")
	TEST_ASSERT_EQUAL(length(D.program.blocks[4]["children"]), 1, "nested blocks preserved")

	dui.ui_act("save_program", list("name" = "Spam", "loop_program" = TRUE, "blocks" = valid_blocks), ui, deep_inventory_state)
	TEST_ASSERT(dui.last_notice_is_error && findtext(dui.last_notice, "wait"), "rapid second save blocked by cooldown")
	TEST_ASSERT_EQUAL(D.program.name, "TestBP", "rejected save left program name")

	var/bp = dui.ui_data(U)["blueprint"]
	TEST_ASSERT(istext(bp) && copytext(bp, 1, length(NPC_PROGRAM_BLUEPRINT_PREFIX) + 1) == NPC_PROGRAM_BLUEPRINT_PREFIX, "blueprint exported on demand")
	TEST_ASSERT_EQUAL(dui.ui_data(U)["blueprint"], "", "blueprint not resent without request")

	var/obj/item/weapon/disk/sammi_program/D2 = allocate(/obj/item/weapon/disk/sammi_program, U)
	var/datum/tgui/ui2 = allocate(/datum/tgui, U, D2.programmer_ui, "SammiProgrammer", "SAMMI Programmer")
	ui2.status = UI_INTERACTIVE
	TEST_ASSERT(D2.programmer_ui.ui_act("import_blueprint", list("blueprint" = bp), ui2, deep_inventory_state) && !D2.programmer_ui.last_notice_is_error, "blueprint round-trip imported")
	TEST_ASSERT_EQUAL(D2.program.name, "TestBP", "blueprint preserved name")
	TEST_ASSERT_EQUAL(D2.program.loop_program, FALSE, "blueprint preserved loop flag")
	D2.programmer_ui.last_save_time = -NPC_PROGRAM_SAVE_COOLDOWN
	D2.programmer_ui.ui_act("import_blueprint", list("blueprint" = "NOT_A_BLUEPRINT"), ui2, deep_inventory_state)
	TEST_ASSERT(D2.programmer_ui.last_notice_is_error, "malformed blueprint rejected")
	D2.programmer_ui.last_save_time = -NPC_PROGRAM_SAVE_COOLDOWN
	TEST_ASSERT(D2.programmer_ui.ui_act("load_preset", list("preset_id" = "conveyor_sorter"), ui2, deep_inventory_state) && !D2.programmer_ui.last_notice_is_error, "load_preset accepted")
	TEST_ASSERT_EQUAL(D2.program.name, "Conveyor Sorter", "load_preset applied preset")
	usr = null

/datum/unit_test/sammi_program/cell_insert/start()
	var/turf/T1 = locate(run_loc_bottom_left.x + 2, run_loc_bottom_left.y + 2, run_loc_bottom_left.z)
	var/turf/T2 = get_step(T1, EAST)
	var/mob/living/carbon/human/U = allocate(/mob/living/carbon/human, get_step(T1, SOUTH))

	var/mob/living/silicon/robot/mommi/sammi/A = allocate(/mob/living/silicon/robot/mommi/sammi, T1)
	if(A.cellhold)
		qdel(A.cellhold)
		A.cellhold = null
	A.anchored = TRUE
	A.opened = TRUE
	A.wiresexposed = FALSE
	var/obj/item/weapon/cell/high/C1 = allocate(/obj/item/weapon/cell/high, U)
	A.attackby(C1, U)
	TEST_ASSERT_EQUAL(count_by_type(A.contents, /obj/item/weapon/cell), 1, "anchored SAMMI holds one inserted cell")
	TEST_ASSERT_EQUAL(A.get_cell(), C1, "anchored SAMMI installs the cell in its power slot")
	TEST_ASSERT_NULL(A.cellhold, "anchored SAMMI keeps the cell out of cellhold")
	var/obj/item/weapon/cell/high/C1b = allocate(/obj/item/weapon/cell/high, U)
	A.attackby(C1b, U)
	TEST_ASSERT_EQUAL(count_by_type(A.contents, /obj/item/weapon/cell), 1, "anchored SAMMI refuses a second cell")

	var/mob/living/silicon/robot/mommi/sammi/B = allocate(/mob/living/silicon/robot/mommi/sammi, T2)
	if(B.cellhold)
		qdel(B.cellhold)
		B.cellhold = null
	B.anchored = FALSE
	B.opened = TRUE
	B.wiresexposed = FALSE
	var/obj/item/weapon/cell/high/C2 = allocate(/obj/item/weapon/cell/high, U)
	B.attackby(C2, U)
	TEST_ASSERT_EQUAL(count_by_type(B.contents, /obj/item/weapon/cell), 1, "unanchored SAMMI holds one inserted cell")
	TEST_ASSERT_NULL(B.get_cell(), "unanchored SAMMI leaves the power slot empty")
	TEST_ASSERT_EQUAL(B.cellhold, C2, "unanchored SAMMI keeps the cell in cellhold")

/datum/unit_test/sammi_program/circuit_conversion/start()
	var/turf/T = locate(run_loc_bottom_left.x + 2, run_loc_bottom_left.y + 2, run_loc_bottom_left.z)
	var/mob/living/carbon/human/U = allocate(/mob/living/carbon/human, get_step(T, SOUTH))
	var/mob/living/silicon/robot/mommi/sammi/base = allocate(/mob/living/silicon/robot/mommi/sammi, T)
	var/obj/item/device/automaton_circuit/C = allocate(/obj/item/device/automaton_circuit, U)
	base.anchored = TRUE
	if(base.cellhold)
		base.add_cell(base.cellhold)
		base.cellhold = null
	var/obj/item/weapon/cell/orig_cell = base.get_cell()
	base.attackby(C, U)
	TEST_ASSERT(!locate(/mob/living/silicon/robot/mommi/sammi/programmable) in T, "closed SAMMI rejects circuit installation")
	base.opened = TRUE
	base.wiresexposed = FALSE
	base.searching = TRUE
	base.attackby(C, U)
	TEST_ASSERT(!locate(/mob/living/silicon/robot/mommi/sammi/programmable) in T, "mid-draft ghost SAMMI rejects circuit installation")
	base.searching = FALSE
	base.attackby(C, U)
	var/mob/living/silicon/robot/mommi/sammi/programmable/P = locate() in T
	TEST_ASSERT(istype(P), "opened unoccupied SAMMI accepts circuit installation")
	TEST_ASSERT_EQUAL(P.automaton_core, C, "automaton_core stored inside programmable SAMMI")
	TEST_ASSERT_EQUAL(P.get_cell(), orig_cell, "power cell transferred to programmable SAMMI")
	var/obj/item/device/automaton_circuit/C2 = allocate(/obj/item/device/automaton_circuit, U)
	P.attackby(C2, U)
	TEST_ASSERT_EQUAL(P.automaton_core, C, "already-programmable SAMMI rejects a second circuit")
	var/mob/dead/observer/G = allocate(/mob/dead/observer, get_step(T, EAST))
	P.attack_ghost(G)
	P.transfer_personality(G)
	TEST_ASSERT(!P.key, "programmable SAMMI rejects ghost takeover")

	var/turf/T2 = get_step(T, EAST)
	var/obj/item/device/automaton_circuit/DC = allocate(/obj/item/device/automaton_circuit, T2)
	var/obj/item/tool/wrench/W = allocate(/obj/item/tool/wrench, U)
	DC.attackby(W, U)
	TEST_ASSERT(!(locate(/mob/living/silicon/robot/mommi/sammi/programmable) in T2), "incomplete circuit does not assemble")
	var/obj/item/weapon/cell/high/HC = allocate(/obj/item/weapon/cell/high, U)
	DC.attackby(HC, U)
	var/obj/item/robot_parts/l_arm/LA = allocate(/obj/item/robot_parts/l_arm, U)
	DC.attackby(LA, U)
	var/obj/item/robot_parts/r_arm/RA = allocate(/obj/item/robot_parts/r_arm, U)
	DC.attackby(RA, U)
	DC.attackby(W, U)
	var/mob/living/silicon/robot/mommi/sammi/programmable/DP = locate() in T2
	TEST_ASSERT(istype(DP), "direct circuit assembly spawns programmable SAMMI")
	TEST_ASSERT_EQUAL(DP.automaton_core, DC, "direct assembly stores automaton_core")
	TEST_ASSERT_EQUAL(DP.cellhold, HC, "direct assembly preserves inserted power cell")
	qdel(DP)

/datum/unit_test/sammi_program/interact_parity/start()
	var/turf/T = locate(run_loc_bottom_left.x + 2, run_loc_bottom_left.y + 2, run_loc_bottom_left.z)
	var/mob/living/silicon/robot/mommi/sammi/programmable/S = make_sammi(T)
	var/datum/sammi_controller/C = make_controller(S)
	var/obj/machinery/gibber/G = allocate(/obj/machinery/gibber, get_step(T, NORTH))
	G.stat = 0
	G.anchored = TRUE
	G.operating = FALSE
	G.occupant = allocate(/mob/living/carbon/human, get_step(T, NORTH))
	S.sammi_program.apply_validated("Gib", FALSE, list(list("op" = "interact_obj", "params" = list("dir" = "north", "match" = ""))))
	start_controller(C)
	C.tick()
	TEST_ASSERT(!G.operating, "programmed interact does not run a gibber")
	G.attack_robot(S)
	TEST_ASSERT(!G.operating, "clientless robot click does not run a gibber")

	var/obj/machinery/flasher/F = allocate(/obj/machinery/flasher, get_step(T, WEST))
	F.anchored = TRUE
	F.disable = FALSE
	F.stat = 0
	F.last_flash = 0
	F.harm_labeled = F.min_harm_label
	S.sammi_program.apply_validated("Flash", FALSE, list(list("op" = "interact_obj", "params" = list("dir" = "west", "match" = ""))))
	C.program = S.sammi_program
	start_controller(C)
	C.tick()
	TEST_ASSERT(F.last_flash > 0, "programmed interact runs a flasher through attack_ai")

	var/obj/item/tool/wrench/W = locate() in S.module.modules
	S.put_in_active_hand(W)
	S.sammi_program.apply_validated("HandsFull", FALSE, list(list("op" = "interact_obj", "params" = list("dir" = "west", "match" = ""))))
	C.program = S.sammi_program
	start_controller(C)
	C.tick()
	TEST_ASSERT(C.last_error && findtext(C.last_error, "Hands must be empty"), "interact refuses while holding an item")

/datum/unit_test/sammi_program/world_actions/start()
	var/turf/T = locate(run_loc_bottom_left.x + 2, run_loc_bottom_left.y + 2, run_loc_bottom_left.z)
	var/turf/west_t = get_step(T, WEST)
	var/turf/north_t = get_step(T, NORTH)
	var/mob/living/silicon/robot/mommi/sammi/programmable/S = make_sammi(T)
	var/obj/item/weapon/paper/P = allocate(/obj/item/weapon/paper, west_t)
	P.name = "cargo sheet"
	var/obj/machinery/conveyor_switch/SW = allocate(/obj/machinery/conveyor_switch, north_t)
	var/sw_before = SW.position
	var/datum/sammi_controller/C = make_controller(S)
	var/list/blocks = list(
		list("op" = "count_items", "params" = list("dir" = "west", "match" = "cargo", "var" = "found")),
		list("op" = "pickup", "params" = list("dir" = "west", "match" = "cargo")),
		list("op" = "drop"),
		list("op" = "equip_tool", "params" = list("tool" = "wrench")),
		list("op" = "equip_tool", "params" = list("tool" = "empty")),
		list("op" = "interact_obj", "params" = list("dir" = "north", "match" = "")),
	)
	S.sammi_program.apply_validated("Sorter", FALSE, blocks)
	C.program = S.sammi_program
	start_controller(C)
	run_controller(S, C)
	TEST_ASSERT_EQUAL(C.script_vars["found"], 1, "count_items counted West item")
	TEST_ASSERT_EQUAL(get_turf(P), T, "drop releases the held item at the SAMMI's own turf")
	TEST_ASSERT(SW.position != sw_before, "interact_obj toggled the conveyor switch through attack_robot")
	TEST_ASSERT_NULL(S.get_active_hand(), "equip_tool(empty) stowed the wrench")

	var/obj/item/weapon/aiModule/reset/AI = allocate(/obj/item/weapon/aiModule/reset, west_t)
	S.sammi_program.apply_validated("PickAI", FALSE, list(list("op" = "pickup", "params" = list("dir" = "west", "match" = ""))))
	C.program = S.sammi_program
	start_controller(C)
	C.tick()
	TEST_ASSERT_NULL(S.get_active_hand(), "SAMMI cannot pick up an AI module")
	TEST_ASSERT(C.last_error && findtext(C.last_error, "Could not pick up"), "AI module pickup refusal recorded")
	TEST_ASSERT_EQUAL(get_turf(AI), west_t, "AI module stays where it was")

/datum/unit_test/sammi_program/async_and_busy/start()
	var/turf/T = locate(run_loc_bottom_left.x + 2, run_loc_bottom_left.y + 2, run_loc_bottom_left.z)
	var/mob/living/silicon/robot/mommi/sammi/programmable/S = make_sammi(T)
	var/obj/machinery/sammi_test_worker/worker = allocate(/obj/machinery/sammi_test_worker, get_step(T, NORTH))
	var/obj/item/tool/wrench/W = locate() in S.module.modules
	S.put_in_active_hand(W)
	var/datum/sammi_controller/C = make_controller(S)
	S.sammi_program.apply_validated("Sleep", FALSE, list(
		list("op" = "use_on_obj", "params" = list("dir" = "north", "match" = "")),
		list("op" = "set_var", "params" = list("var" = "after", "value" = "1")),
	))
	C.program = S.sammi_program

	var/turf/T2 = get_step(T, EAST)
	var/mob/living/silicon/robot/mommi/sammi/programmable/S2 = make_sammi(T2)
	var/datum/sammi_controller/C2 = make_controller(S2)
	S2.sammi_program.apply_validated("Other", FALSE, list(list("op" = "set_var", "params" = list("var" = "other", "value" = "ok"))))
	C2.program = S2.sammi_program
	start_controller(C)
	start_controller(C2)

	C.tick()
	TEST_ASSERT(worker.started, "slow action started")
	TEST_ASSERT(C.busy, "slow action keeps the busy guard")
	TEST_ASSERT_NULL(C.script_vars["after"], "slow action yields before the next block")
	C.tick()
	TEST_ASSERT_NULL(C.script_vars["after"], "busy tick does not advance to the next block")
	TEST_ASSERT(!findtext(C.last_error ? C.last_error : "", "busy"), "busy tick does not fail the unit as busy")
	C2.tick()
	TEST_ASSERT_EQUAL(C2.script_vars["other"], "ok", "tick loop keeps serving other units")
	SSnpc_units.fire()
	TEST_ASSERT_NULL(C.script_vars["after"], "subsystem fire skips the busy unit")
	TEST_ASSERT(C.busy, "busy stays held until the action finishes")
	C.busy = FALSE
	S.attack_delayer.next_allowed = 0
	C.tick()
	TEST_ASSERT_EQUAL(C.script_vars["after"], "1", "next block runs once the action is completed")

/datum/unit_test/sammi_program/safety_and_unsafe/start()
	var/turf/T = locate(run_loc_bottom_left.x + 2, run_loc_bottom_left.y + 2, run_loc_bottom_left.z)
	var/mob/living/silicon/robot/mommi/sammi/programmable/S = make_sammi(T)
	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human, get_step(T, SOUTH))
	var/datum/sammi_controller/C = make_controller(S)
	var/list/pull_prog = list(list("op" = "pull", "params" = list("dir" = "south", "match" = "")))
	var/list/pull_res = S.sammi_program.apply_validated("PullMob", FALSE, pull_prog)
	TEST_ASSERT(pull_res["has_unsafe"], "pull flags has_unsafe")
	C.program = S.sammi_program
	S.unsafe = FALSE
	start_controller(C)
	C.tick()
	TEST_ASSERT(!C.running && findtext(C.last_error, "Safety"), "safe SAMMI blocks pulling mobs")
	TEST_ASSERT_NULL(S.pulling, "safe SAMMI did not pull mob")

	S.sammi_program.apply_validated("UseMob", FALSE, list(list("op" = "use_on_mob", "params" = list("dir" = "south", "match" = ""))))
	C.program = S.sammi_program
	start_controller(C)
	C.tick()
	TEST_ASSERT(!C.running && findtext(C.last_error, "Safety"), "safe SAMMI blocks use_on_mob")

	S.sammi_program.apply_validated("InteractMobSafe", FALSE, list(list("op" = "interact_mob", "params" = list("dir" = "south", "match" = ""))))
	C.program = S.sammi_program
	start_controller(C)
	C.tick()
	TEST_ASSERT(!C.running && findtext(C.last_error, "Safety"), "safe SAMMI blocks interact_mob")

	var/list/zone_res = S.sammi_program.apply_validated("SetZoneSafe", FALSE, list(list("op" = "set_zone", "params" = list("zone" = LIMB_HEAD))))
	TEST_ASSERT(zone_res["has_unsafe"], "set_zone flags has_unsafe")
	C.program = S.sammi_program
	start_controller(C)
	C.tick()
	TEST_ASSERT(!C.running && findtext(C.last_error, "Safety"), "safe SAMMI blocks set_zone")

	var/list/bad_zone = S.sammi_program.apply_validated("BadZone", FALSE, list(list("op" = "set_zone", "params" = list("zone" = "invalid_zone"))))
	TEST_ASSERT_EQUAL(bad_zone["blocks"][1]["params"]["zone"], LIMB_CHEST, "invalid zone sanitizes to chest")

	S.unsafe = TRUE
	S.sammi_program.apply_validated("SetZoneUnsafe", FALSE, list(list("op" = "set_zone", "params" = list("zone" = LIMB_HEAD))))
	C.program = S.sammi_program
	start_controller(C)
	S.attack_delayer.next_allowed = 0
	C.tick()
	TEST_ASSERT(S.zone_sel && S.zone_sel.selecting == LIMB_HEAD, "unsafe SAMMI sets virtual zone_sel")

	S.sammi_program.apply_validated("PullMobUnsafe", FALSE, pull_prog)
	C.program = S.sammi_program
	start_controller(C)
	S.attack_delayer.next_allowed = 0
	C.tick()
	TEST_ASSERT_EQUAL(S.pulling, H, "unsafe SAMMI allowed to pull mob")
	S.stop_pulling()

	S.sammi_program.apply_validated("InteractMobUnsafe", FALSE, list(list("op" = "interact_mob", "params" = list("dir" = "south", "match" = ""))))
	C.program = S.sammi_program
	start_controller(C)
	S.attack_delayer.next_allowed = 0
	C.tick()
	TEST_ASSERT(!C.last_error || !findtext(C.last_error, "Safety"), "unsafe SAMMI allows interact_mob")

/datum/unit_test/sammi_program/ui_run_step_and_power/start()
	var/turf/T = locate(run_loc_bottom_left.x + 2, run_loc_bottom_left.y + 2, run_loc_bottom_left.z)
	var/mob/living/silicon/robot/mommi/sammi/programmable/S = make_sammi(T)
	var/mob/living/carbon/human/U = allocate(/mob/living/carbon/human, get_step(T, SOUTH))
	if(!S.programmer_ui)
		S.programmer_ui = new /datum/sammi_programmer_ui(S, S.sammi_program, NPC_PROGRAM_MODE_SAMMI)
	var/datum/sammi_programmer_ui/dui = S.programmer_ui
	var/datum/tgui/ui = allocate(/datum/tgui, U, dui, "SammiProgrammer", "SAMMI Programmer")
	ui.status = UI_INTERACTIVE
	usr = U

	S.locked = TRUE
	dui.ui_act("save_program", list("name" = "Locked", "blocks" = list()), ui, physical_state)
	TEST_ASSERT(dui.last_notice_is_error && findtext(dui.last_notice, "Unlock"), "locked SAMMI refuses ui_act")
	TEST_ASSERT_EQUAL(S.sammi_program.name, "Untitled Program", "locked SAMMI did not save")
	S.locked = FALSE

	S.sammi_program.apply_validated("StepTest", FALSE, list(list("op" = "set_var", "params" = list("var" = "a", "value" = "1"))))
	var/obj/item/weapon/cell/Cell = S.get_cell()
	Cell.charge = 0
	dui.ui_act("run", list(), ui, physical_state)
	TEST_ASSERT(dui.last_notice_is_error && findtext(dui.last_notice, "charged power cell"), "run refused on empty cell with a reason")
	TEST_ASSERT(!S.controller || !S.controller.running, "run on empty cell did not start")
	Cell.charge = Cell.maxcharge

	dui.ui_act("run", list("name" = "DraftBad", "loop_program" = TRUE, "blocks" = list(list("op" = "explode"))), ui, physical_state)
	TEST_ASSERT(dui.last_notice_is_error && !S.controller.running, "invalid draft refused without running old program")
	TEST_ASSERT_EQUAL(S.sammi_program.name, "StepTest", "invalid draft not saved")

	var/list/good_blocks = list(list("op" = "set_var", "params" = list("var" = "a", "value" = "1")))
	dui.ui_act("run", list("name" = "DraftOK", "loop_program" = FALSE, "blocks" = good_blocks), ui, physical_state)
	TEST_ASSERT(!dui.last_notice_is_error && S.controller.running, "valid draft saved and run atomically")
	TEST_ASSERT_EQUAL(S.sammi_program.name, "DraftOK", "run saved the draft")
	dui.ui_act("stop", list(), ui, physical_state)
	dui.ui_act("run", list("name" = "Cooldown", "loop_program" = FALSE, "blocks" = good_blocks), ui, physical_state)
	TEST_ASSERT(dui.last_notice_is_error && findtext(dui.last_notice, "wait") && !S.controller.running, "draft run blocked by save cooldown")

	dui.last_save_time = -NPC_PROGRAM_SAVE_COOLDOWN
	S.sammi_program.apply_validated("StepOne", FALSE, list(list("op" = "set_var", "params" = list("var" = "stepped", "value" = "1"))))
	S.controller.program = S.sammi_program
	S.controller.last_step_time = -NPC_PROGRAM_STEP_COOLDOWN
	var/charge_before = S.get_cell().charge
	dui.ui_act("step", list(), ui, physical_state)
	TEST_ASSERT(!dui.last_notice_is_error && findtext(dui.last_notice, "set_var"), "step reports the block it executed")
	TEST_ASSERT_EQUAL(S.controller.script_vars["stepped"], "1", "step executed one block")
	TEST_ASSERT_EQUAL(charge_before - S.get_cell().charge, NPC_PROGRAM_TICK_POWER, "step drains per-tick power")
	dui.ui_act("step", list(), ui, physical_state)
	TEST_ASSERT(dui.last_notice_is_error && findtext(dui.last_notice, "cycling"), "step cooldown enforced")

	S.controller.last_step_time = -NPC_PROGRAM_STEP_COOLDOWN
	S.sammi_program.apply_validated("StepPaused", FALSE, list(list("op" = "set_var", "params" = list("var" = "paused_step", "value" = "1"))))
	S.controller.program = S.sammi_program
	S.controller.frame_stack = list()
	S.controller.set_paused(TRUE)
	dui.ui_act("step", list(), ui, physical_state)
	TEST_ASSERT(!dui.last_notice_is_error && S.controller.script_vars["paused_step"] == "1", "paused SAMMI allows stepping")
	S.controller.set_paused(FALSE)

	S.controller.last_step_time = -NPC_PROGRAM_STEP_COOLDOWN
	S.controller.running = TRUE
	dui.ui_act("step", list(), ui, physical_state)
	TEST_ASSERT(dui.last_notice_is_error && findtext(dui.last_notice, "Stop or pause"), "running SAMMI refuses step")
	S.controller.running = FALSE

	S.sammi_program.apply_validated("StepRadio", TRUE, list(list("op" = "if", "cond" = list("type" = "signal_received", "freq" = NPC_PROGRAM_DEFAULT_FREQ, "code" = NPC_PROGRAM_DEFAULT_CODE), "children" = list(list("op" = "set_var", "params" = list("var" = "x", "value" = "1"))))))
	S.controller.program = S.sammi_program
	S.controller.frame_stack = list()
	S.controller.last_step_time = -NPC_PROGRAM_STEP_COOLDOWN
	S.get_cell().charge = S.get_cell().maxcharge
	dui.ui_act("step", list(), ui, physical_state)
	TEST_ASSERT(!length(S.automaton_core.radio_frequencies), "step on a stopped program leaves no radio listeners")

	S.sammi_program.apply_validated("StepMissing", FALSE, list(list("op" = "pickup", "params" = list("dir" = "west", "match" = "missing"))))
	S.controller.program = S.sammi_program
	S.controller.frame_stack = list()
	S.controller.last_step_time = -NPC_PROGRAM_STEP_COOLDOWN
	dui.ui_act("step", list(), ui, physical_state)
	TEST_ASSERT(dui.last_notice_is_error && findtext(dui.last_notice, "No matching item"), "step reports the block refusal")

	S.sammi_program.apply_validated("Refuse", FALSE, list(list("op" = "pickup", "params" = list("dir" = "west", "match" = "missing"))))
	S.controller.program = S.sammi_program
	S.get_cell().charge = S.get_cell().maxcharge
	start_controller(S.controller)
	var/charge0 = S.get_cell().charge
	S.controller.tick()
	TEST_ASSERT_EQUAL(charge0 - S.get_cell().charge, NPC_PROGRAM_TICK_POWER, "refused action drains no action power")
	TEST_ASSERT(S.controller.last_error && findtext(S.controller.last_error, "No matching item"), "refusal recorded in last_error")
	TEST_ASSERT(S.controller.running, "refused action does not stop the routine")

	var/turf/T2 = get_step(T, EAST)
	var/mob/living/silicon/robot/mommi/sammi/programmable/deadS = make_sammi(T2)
	deadS.stat = DEAD
	var/datum/sammi_programmer_ui/ddui = allocate(/datum/sammi_programmer_ui, deadS, new /datum/npc_program(), NPC_PROGRAM_MODE_SAMMI)
	var/datum/tgui/dui2 = allocate(/datum/tgui, U, ddui, "SammiProgrammer", "SAMMI Programmer")
	dui2.status = UI_INTERACTIVE
	ddui.ui_act("run", list(), dui2, physical_state)
	TEST_ASSERT_NULL(deadS.controller, "dead SAMMI does not rebuild a controller")
	TEST_ASSERT(ddui.last_notice_is_error, "dead SAMMI reports its destroyed chassis")

	var/turf/T3 = get_step(T2, EAST)
	var/mob/living/silicon/robot/mommi/sammi/programmable/RS = make_sammi(T3)
	var/datum/sammi_controller/oldC = make_controller(RS)
	oldC.halt("client joined; handing over the shell")
	TEST_ASSERT(oldC.halted, "controller halted")
	RS.sammi_program.apply_validated("Recover", FALSE, good_blocks)
	var/datum/sammi_programmer_ui/recover_ui = allocate(/datum/sammi_programmer_ui, RS, RS.sammi_program, NPC_PROGRAM_MODE_SAMMI)
	var/datum/tgui/rui = allocate(/datum/tgui, U, recover_ui, "SammiProgrammer", "SAMMI Programmer")
	rui.status = UI_INTERACTIVE
	recover_ui.ui_act("run", list(), rui, physical_state)
	TEST_ASSERT(RS.controller != oldC && !RS.controller.halted, "alive clientless SAMMI recreates a halted controller")
	TEST_ASSERT(RS.controller.running, "recreated controller runs the program")
	usr = null

/datum/unit_test/sammi_program/radio_signals/start()
	var/datum/npc_program/P = new()
	var/list/san = P.apply_validated("RadioSan", TRUE, list(
		list("op" = "if", "cond" = list("type" = "signal_received", "freq" = 145.7, "code" = 0),
			"children" = list(list("op" = "send_signal", "params" = list("freq" = 1458, "code" = 999)))),
	))
	TEST_ASSERT(san["ok"], "radio signal program accepted")
	TEST_ASSERT_EQUAL(P.blocks[1]["cond"]["freq"], NPC_PROGRAM_DEFAULT_FREQ, "decimal freq scaled to default integer")
	TEST_ASSERT_EQUAL(P.blocks[1]["cond"]["code"], NPC_PROGRAM_MIN_CODE, "low code clamped to min")
	TEST_ASSERT_EQUAL(P.blocks[1]["children"][1]["params"]["freq"], NPC_PROGRAM_DEFAULT_FREQ + 2, "even freq sanitized to odd")
	TEST_ASSERT_EQUAL(P.blocks[1]["children"][1]["params"]["code"], NPC_PROGRAM_MAX_CODE, "high code clamped to max")
	var/list/too_many = list()
	for(var/i = 0 to NPC_PROGRAM_MAX_FREQS)
		too_many.Add(list(list("op" = "if", "cond" = list("type" = "signal_received", "freq" = 1401 + (i * 2), "code" = 10), "children" = list())))
	TEST_ASSERT(!P.apply_validated("TooManyFreqs", TRUE, too_many)["ok"], "signal frequency cap enforced")
	qdel(P)

	var/turf/TS = locate(run_loc_bottom_left.x + 1, run_loc_bottom_left.y + 1, run_loc_bottom_left.z)
	var/mob/living/silicon/robot/mommi/sammi/programmable/S = make_sammi(TS)
	var/datum/sammi_controller/C = make_controller(S)
	var/mob/living/carbon/human/sammi_test_listener/L = allocate(/mob/living/carbon/human/sammi_test_listener, get_step(get_step(TS, EAST), EAST))
	S.sammi_program.apply_validated("SayLocal", FALSE, list(list("op" = "say", "params" = list("text" = "; hello"))))
	C.program = S.sammi_program
	start_controller(C)
	C.tick()
	TEST_ASSERT(C.last_error && findtext(C.last_error, "only speaks aloud"), "radio prefixed speech refused")
	TEST_ASSERT_EQUAL(L.heard.len, 0, "refused radio speech is not spoken locally")

	var/turf/T1 = locate(run_loc_bottom_left.x + 15, run_loc_bottom_left.y + 2, run_loc_bottom_left.z)
	var/turf/T2 = locate(run_loc_bottom_left.x + 16, run_loc_bottom_left.y + 2, run_loc_bottom_left.z)
	var/mob/living/silicon/robot/mommi/sammi/programmable/S1 = make_sammi(T1)
	var/mob/living/silicon/robot/mommi/sammi/programmable/S2 = make_sammi(T2)
	var/datum/sammi_controller/C1 = make_controller(S1)
	var/datum/sammi_controller/C2 = make_controller(S2)

	S1.sammi_program.apply_validated("NoSig", FALSE, list(list("op" = "send_signal", "params" = list("freq" = 1459, "code" = 42))))
	C1.program = S1.sammi_program
	start_controller(C1)
	C1.tick()
	TEST_ASSERT(C1.last_error && findtext(C1.last_error, "No remote signaling device held"), "send_signal requires a held signaler")
	C1.stop_program(null)

	var/obj/item/device/assembly/signaler/SIG = allocate(/obj/item/device/assembly/signaler, get_step(T1, WEST))
	S1.sammi_program.apply_validated("PickSig", FALSE, list(list("op" = "pickup", "params" = list("dir" = "west", "match" = "remote signaling"))))
	C1.program = S1.sammi_program
	start_controller(C1)
	C1.tick()
	TEST_ASSERT_EQUAL(S1.get_active_hand(), SIG, "SAMMI picks up a signaler through the player path")

	S2.sammi_program.apply_validated("Rx1459", TRUE, list(
		list("op" = "if_else", "cond" = list("type" = "signal_received", "freq" = 1459, "code" = 42),
			"children" = list(list("op" = "set_var", "params" = list("var" = "rx", "value" = "yes"))),
			"else_children" = list(list("op" = "set_var", "params" = list("var" = "rx", "value" = "no")))),
	))
	C2.program = S2.sammi_program
	S1.sammi_program.apply_validated("Tx1459", FALSE, list(
		list("op" = "send_signal", "params" = list("freq" = 1459, "code" = 42)),
		list("op" = "if_else", "cond" = list("type" = "signal_received", "freq" = 1459, "code" = 42),
			"children" = list(list("op" = "set_var", "params" = list("var" = "self", "value" = "yes"))),
			"else_children" = list(list("op" = "set_var", "params" = list("var" = "self", "value" = "no")))),
	))
	C1.program = S1.sammi_program
	start_controller(C2)
	TEST_ASSERT(1459 in S2.automaton_core.radio_frequencies, "running SAMMI subscribes automaton_core to freq")
	start_controller(C1)
	C1.tick()
	C1.tick()
	TEST_ASSERT_EQUAL(C1.script_vars["self"], "no", "SAMMI ignores its own broadcast")
	C2.tick()
	TEST_ASSERT_EQUAL(C2.script_vars["rx"], "yes", "held signaler broadcast triggers the receiving SAMMI")
	C2.tick()
	TEST_ASSERT_EQUAL(C2.script_vars["rx"], "no", "signal_received consumes the latch")
	C2.stop_program(null)
	TEST_ASSERT(!length(S2.automaton_core.radio_frequencies), "stop_program unsubscribes radio listeners")

/datum/unit_test/sammi_program/disk_and_lifecycle/start()
	var/turf/T = locate(run_loc_bottom_left.x + 2, run_loc_bottom_left.y + 2, run_loc_bottom_left.z)
	var/mob/living/carbon/human/U = allocate(/mob/living/carbon/human, get_step(T, SOUTH))
	var/mob/living/silicon/robot/mommi/sammi/programmable/S = make_sammi(T)
	var/obj/item/weapon/disk/sammi_program/D = allocate(/obj/item/weapon/disk/sammi_program, U)
	S.sammi_program.apply_validated("Bench", TRUE, list(list("op" = "wait", "params" = list("ticks" = 2))))
	S.attackby(D, U)
	TEST_ASSERT_EQUAL(D.program.name, "Bench", "tapping a blank disk saved the routine")
	TEST_ASSERT(findtext(D.name, "Bench"), "disk label updated with routine name")
	var/turf/T2 = get_step(T, EAST)
	var/mob/living/silicon/robot/mommi/sammi/programmable/S2 = make_sammi(T2)
	S2.attackby(D, U)
	TEST_ASSERT_EQUAL(S2.sammi_program.name, "Bench", "tapping a populated disk loaded the routine")
	var/datum/sammi_controller/C = make_controller(S)
	start_controller(C)
	TEST_ASSERT_EQUAL(S.icon_state, "sammi_auto_online_a", "running anchored SAMMI shows online icon")
	var/obj/item/tool/wrench/W = allocate(/obj/item/tool/wrench, U)
	S.attackby(W, U)
	TEST_ASSERT(!S.anchored, "wrench unbolted the SAMMI")
	TEST_ASSERT(C.paused, "unbolting paused the controller")
	TEST_ASSERT_EQUAL(S.icon_state, "sammi_auto_offline", "unbolted paused SAMMI shows offline icon")
