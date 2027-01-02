/obj/machinery/sammi_test_worker
	name = "test slow machine"
	var/started = FALSE

/obj/machinery/sammi_test_worker/attackby(var/obj/item/O, var/mob/user)
	started = TRUE
	do_after(user, user, 1, 1)
	return TRUE

/mob/living/carbon/human/sammi_test_listener
	var/list/heard = list()

/mob/living/carbon/human/sammi_test_listener/Hear(var/datum/speech/speech, var/rendered_speech = "")
	heard.Add(speech.message)

/mob/living/silicon/robot/mommi/sammi/sammi_test_emag
	var/emag_calls = 0

/mob/living/silicon/robot/mommi/sammi/sammi_test_emag/emag_act(mob/user, var/eorc = 1)
	emag_calls++
	return TRUE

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
		S.controller = new /datum/npc_controller/sammi(S)
	S.controller.program = S.sammi_program
	S.controller.paused = FALSE
	return S.controller

/datum/unit_test/sammi_program/proc/start_controller(var/datum/npc_controller/sammi/C)
	C.pending_signals.Cut()
	C.running = TRUE
	C.last_logged_error = null
	C.reset_execution()
	C.set_paused(FALSE)
	C.log_line("Started routine.")

/datum/unit_test/sammi_program/validation_and_blueprint/start()
	var/turf/T = locate(run_loc_bottom_left.x + 2, run_loc_bottom_left.y + 2, run_loc_bottom_left.z)
	var/mob/living/carbon/human/U = allocate(/mob/living/carbon/human, get_step(T, SOUTH))
	var/obj/item/weapon/disk/sammi_program/D = allocate(/obj/item/weapon/disk/sammi_program, U)
	var/datum/tgui/ui = allocate(/datum/tgui, U, D.programmer_ui, "SammiProgrammer", "SAMMI Programmer")
	ui.status = UI_INTERACTIVE
	usr = U
	var/datum/sammi_programmer_ui/dui = D.programmer_ui
	for(var/bad in list("not a list", 5, list("wait", 4)))
		TEST_ASSERT(dui.ui_act("save_program", list("name" = "Bad", "blocks" = bad), ui, deep_inventory_state) && dui.last_notice_is_error, "malformed blocks rejected")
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
	dui.ui_act("save_program", list("name" = "Spam", "loop_program" = TRUE, "blocks" = valid_blocks), ui, deep_inventory_state)
	TEST_ASSERT(dui.last_notice_is_error && findtext(dui.last_notice, "wait") && D.program.name == "TestBP", "rapid second save blocked by cooldown")
	var/bp = dui.ui_data(U)["blueprint"]
	TEST_ASSERT(istext(bp) && copytext(bp, 1, length(NPC_PROGRAM_BLUEPRINT_PREFIX) + 1) == NPC_PROGRAM_BLUEPRINT_PREFIX && dui.ui_data(U)["blueprint"] == "", "blueprint sent once on demand")
	var/obj/item/weapon/disk/sammi_program/D2 = allocate(/obj/item/weapon/disk/sammi_program, U)
	var/datum/tgui/ui2 = allocate(/datum/tgui, U, D2.programmer_ui, "SammiProgrammer", "SAMMI Programmer")
	ui2.status = UI_INTERACTIVE
	TEST_ASSERT(D2.programmer_ui.ui_act("import_blueprint", list("blueprint" = bp), ui2, deep_inventory_state) && !D2.programmer_ui.last_notice_is_error, "blueprint round-trip imported")
	TEST_ASSERT(D2.program.name == "TestBP" && D2.program.loop_program == FALSE, "blueprint preserved name and loop flag")
	usr = null

/datum/unit_test/sammi_program/cell_insert/start()
	var/turf/T1 = locate(run_loc_bottom_left.x + 2, run_loc_bottom_left.y + 2, run_loc_bottom_left.z)
	var/mob/living/carbon/human/U = allocate(/mob/living/carbon/human, get_step(T1, SOUTH))
	var/mob/living/silicon/robot/mommi/sammi/A = allocate(/mob/living/silicon/robot/mommi/sammi, T1)
	if(A.cellhold)
		qdel(A.cellhold)
		A.cellhold = null
	A.anchored = TRUE
	A.opened = TRUE
	var/obj/item/weapon/cell/high/C1 = allocate(/obj/item/weapon/cell/high, U)
	A.attackby(C1, U)
	TEST_ASSERT_EQUAL(count_by_type(A.contents, /obj/item/weapon/cell), 1, "anchored SAMMI holds one inserted cell")
	TEST_ASSERT_EQUAL(A.get_cell(), C1, "anchored SAMMI installs the cell in its power slot")
	TEST_ASSERT_NULL(A.cellhold, "anchored SAMMI keeps the cell out of cellhold")
	A.attackby(allocate(/obj/item/weapon/cell/high, U), U)
	TEST_ASSERT_EQUAL(count_by_type(A.contents, /obj/item/weapon/cell), 1, "anchored SAMMI refuses a second cell")
	var/mob/living/silicon/robot/mommi/sammi/B = allocate(/mob/living/silicon/robot/mommi/sammi, get_step(T1, EAST))
	if(B.cellhold)
		qdel(B.cellhold)
		B.cellhold = null
	B.anchored = FALSE
	B.opened = TRUE
	var/obj/item/weapon/cell/high/C2 = allocate(/obj/item/weapon/cell/high, U)
	B.attackby(C2, U)
	TEST_ASSERT_EQUAL(count_by_type(B.contents, /obj/item/weapon/cell), 1, "unanchored SAMMI holds one inserted cell")
	TEST_ASSERT(B.get_cell() == null && B.cellhold == C2, "unanchored SAMMI keeps the cell in cellhold")

/datum/unit_test/sammi_program/circuit_assembly/start()
	var/turf/T = locate(run_loc_bottom_left.x + 2, run_loc_bottom_left.y + 2, run_loc_bottom_left.z)
	var/turf/base_t = get_step(T, WEST)
	var/mob/living/carbon/human/U = allocate(/mob/living/carbon/human, get_step(T, SOUTH))
	var/mob/living/silicon/robot/mommi/sammi/base = allocate(/mob/living/silicon/robot/mommi/sammi, base_t)
	var/obj/item/device/automaton_circuit/C = allocate(/obj/item/device/automaton_circuit, T)
	var/obj/item/tool/wrench/W = allocate(/obj/item/tool/wrench, U)
	base.opened = TRUE
	base.attackby(C, U)
	TEST_ASSERT(base.loc == base_t && C.loc == T, "circuit does not convert a base SAMMI")
	TEST_ASSERT(C.attackby(W, U) && !length(C.contents) && !locate(/mob/living/silicon/robot/mommi/sammi/programmable) in T, "incomplete circuit refuses assembly")
	var/obj/item/weapon/cell/high/Cell = allocate(/obj/item/weapon/cell/high, U)
	var/obj/item/robot_parts/l_arm/LA = allocate(/obj/item/robot_parts/l_arm, U)
	var/obj/item/robot_parts/r_arm/RA = allocate(/obj/item/robot_parts/r_arm, U)
	C.attackby(Cell, U)
	var/cell_overlay = FALSE
	for(var/O in C.overlays)
		var/image/I = O
		if(I.icon_state == "sammi_auto_ov_cell")
			cell_overlay = TRUE
	TEST_ASSERT(C.icon_state == "sammi_auto_board" && cell_overlay, "cell keeps the board icon and adds the cell overlay")
	C.attackby(LA, U)
	C.attackby(RA, U)
	TEST_ASSERT(length(C.contents) == 3, "assembly accepts cell and both arms")
	U.put_in_active_hand(C)
	TEST_ASSERT(C.attackby(W, U) && C.loc == U && !locate(/mob/living/silicon/robot/mommi/sammi/programmable) in T, "held circuit refuses assembly")
	U.drop_item(C, T)
	C.attackby(W, U)
	var/mob/living/silicon/robot/mommi/sammi/programmable/P = locate() in T
	TEST_ASSERT(istype(P) && P.automaton_core == C && C.loc == P && P.cellhold == Cell, "wrenching the assembled circuit builds a programmable SAMMI with its cell")
	TEST_ASSERT(!Cell.gcDestroyed && LA.gcDestroyed && RA.gcDestroyed, "assembly keeps the cell and consumes both arms")

/datum/unit_test/sammi_program/interact_parity/start()
	var/turf/T = locate(run_loc_bottom_left.x + 2, run_loc_bottom_left.y + 2, run_loc_bottom_left.z)
	var/mob/living/silicon/robot/mommi/sammi/programmable/S = make_sammi(T)
	var/datum/npc_controller/sammi/C = make_controller(S)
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
	S.put_in_active_hand(locate(/obj/item/tool/wrench) in S.module.modules)
	S.sammi_program.apply_validated("HandsFull", FALSE, list(list("op" = "interact_obj", "params" = list("dir" = "west", "match" = ""))))
	C.program = S.sammi_program
	start_controller(C)
	C.tick()
	TEST_ASSERT(C.last_error && findtext(C.last_error, "Hands must be empty"), "interact refuses while holding an item")

/datum/unit_test/sammi_program/world_actions/start()
	var/turf/T = locate(run_loc_bottom_left.x + 2, run_loc_bottom_left.y + 2, run_loc_bottom_left.z)
	var/turf/west_t = get_step(T, WEST)
	var/mob/living/silicon/robot/mommi/sammi/programmable/S = make_sammi(T)
	var/obj/item/weapon/paper/P = allocate(/obj/item/weapon/paper, west_t)
	P.name = "cargo sheet"
	var/obj/machinery/conveyor_switch/SW = allocate(/obj/machinery/conveyor_switch, get_step(T, NORTH))
	var/sw_before = SW.position
	var/datum/npc_controller/sammi/C = make_controller(S)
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
	for(var/i = 1 to 40)
		if(!C.running || C.busy)
			break
		S.attack_delayer.next_allowed = 0
		C.tick()
	TEST_ASSERT_EQUAL(C.script_vars["found"], 1, "count_items counted West item")
	TEST_ASSERT_EQUAL(get_turf(P), T, "drop releases the held item at the SAMMI's own turf")
	TEST_ASSERT(SW.position != sw_before, "interact_obj toggled the conveyor switch through attack_robot")
	TEST_ASSERT_NULL(S.get_active_hand(), "equip_tool(empty) stowed the wrench")
	var/obj/item/weapon/aiModule/reset/AI = allocate(/obj/item/weapon/aiModule/reset, west_t)
	S.sammi_program.apply_validated("PickAI", FALSE, list(list("op" = "pickup", "params" = list("dir" = "west", "match" = ""))))
	C.program = S.sammi_program
	start_controller(C)
	C.tick()
	TEST_ASSERT(S.get_active_hand() == null && C.last_error && findtext(C.last_error, "Could not pick up"), "AI module pickup refused")
	TEST_ASSERT_EQUAL(get_turf(AI), west_t, "AI module stays where it was")

/datum/unit_test/sammi_program/async_and_busy/start()
	var/turf/T = locate(run_loc_bottom_left.x + 2, run_loc_bottom_left.y + 2, run_loc_bottom_left.z)
	var/mob/living/silicon/robot/mommi/sammi/programmable/S = make_sammi(T)
	var/obj/machinery/sammi_test_worker/worker = allocate(/obj/machinery/sammi_test_worker, get_step(T, NORTH))
	S.put_in_active_hand(locate(/obj/item/tool/wrench) in S.module.modules)
	var/datum/npc_controller/sammi/C = make_controller(S)
	S.sammi_program.apply_validated("Slow", FALSE, list(
		list("op" = "use_on_obj", "params" = list("dir" = "north", "match" = "")),
		list("op" = "set_var", "params" = list("var" = "after", "value" = "1")),
	))
	C.program = S.sammi_program
	var/turf/T2 = get_step(T, EAST)
	var/mob/living/silicon/robot/mommi/sammi/programmable/S2 = make_sammi(T2)
	var/datum/npc_controller/sammi/C2 = make_controller(S2)
	S2.sammi_program.apply_validated("Other", FALSE, list(list("op" = "set_var", "params" = list("var" = "other", "value" = "ok"))))
	C2.program = S2.sammi_program
	start_controller(C)
	start_controller(C2)
	C.tick()
	TEST_ASSERT(worker.started && C.busy, "slow action holds the busy guard")
	TEST_ASSERT_NULL(C.script_vars["after"], "slow action yields before the next block")
	C.tick()
	TEST_ASSERT_NULL(C.script_vars["after"], "busy tick does not advance")
	TEST_ASSERT(!C.last_error, "busy tick does not fail the unit as busy")
	C2.tick()
	TEST_ASSERT_EQUAL(C2.script_vars["other"], "ok", "tick loop keeps serving other units")
	SSnpc_units.fire()
	TEST_ASSERT_NULL(C.script_vars["after"], "subsystem fire skips the busy unit")
	C.busy = FALSE
	S.attack_delayer.next_allowed = 0
	C.tick()
	TEST_ASSERT_EQUAL(C.script_vars["after"], "1", "next block runs once the action is completed")

/datum/unit_test/sammi_program/safety_and_unsafe/start()
	var/turf/T = locate(run_loc_bottom_left.x + 2, run_loc_bottom_left.y + 2, run_loc_bottom_left.z)
	var/mob/living/silicon/robot/mommi/sammi/programmable/S = make_sammi(T)
	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human, get_step(T, SOUTH))
	var/datum/npc_controller/sammi/C = make_controller(S)
	var/list/pull_prog = list(list("op" = "pull", "params" = list("dir" = "south", "match" = "")))
	TEST_ASSERT(S.sammi_program.apply_validated("PullMob", FALSE, pull_prog)["has_unsafe"], "pull flags has_unsafe")
	C.program = S.sammi_program
	S.unsafe = FALSE
	start_controller(C)
	C.tick()
	TEST_ASSERT(!C.running && findtext(C.last_error, "Safety") && S.pulling == null, "safe SAMMI blocks pulling mobs")
	for(var/op_block in list(
		list("op" = "use_on_mob", "params" = list("dir" = "south", "match" = "")),
		list("op" = "interact_mob", "params" = list("dir" = "south", "match" = "")),
		list("op" = "set_zone", "params" = list("zone" = LIMB_HEAD)),
	))
		S.sammi_program.apply_validated("Safe", FALSE, list(op_block))
		C.program = S.sammi_program
		start_controller(C)
		C.tick()
		TEST_ASSERT(!C.running && findtext(C.last_error, "Safety"), "safe SAMMI blocks [op_block["op"]]")
	S.unsafe = TRUE
	S.sammi_program.apply_validated("Unsafe", FALSE, list(
		list("op" = "set_zone", "params" = list("zone" = LIMB_HEAD)),
		list("op" = "pull", "params" = list("dir" = "south", "match" = "")),
		list("op" = "interact_mob", "params" = list("dir" = "south", "match" = "")),
	))
	C.program = S.sammi_program
	start_controller(C)
	C.tick()
	TEST_ASSERT(S.zone_sel && S.zone_sel.selecting == LIMB_HEAD, "unsafe SAMMI sets virtual zone_sel")
	S.attack_delayer.next_allowed = 0
	C.tick()
	TEST_ASSERT_EQUAL(S.pulling, H, "unsafe SAMMI allowed to pull mob")
	S.stop_pulling()
	S.attack_delayer.next_allowed = 0
	C.tick()
	TEST_ASSERT(!C.last_error || !findtext(C.last_error, "Safety"), "unsafe SAMMI allows interact_mob")

/datum/unit_test/sammi_program/safety_bystander/start()
	var/turf/T = locate(run_loc_bottom_left.x + 2, run_loc_bottom_left.y + 2, run_loc_bottom_left.z)
	var/turf/north_t = get_step(T, NORTH)
	var/mob/living/silicon/robot/mommi/sammi/programmable/S = make_sammi(T)
	var/obj/machinery/sammi_test_worker/worker = allocate(/obj/machinery/sammi_test_worker, north_t)
	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human, north_t)
	S.put_in_active_hand(locate(/obj/item/tool/wrench) in S.module.modules)
	var/datum/npc_controller/sammi/C = make_controller(S)
	S.unsafe = FALSE
	for(var/op_name in list("use_on_turf", "use_on_obj"))
		S.sammi_program.apply_validated("Bystander", FALSE, list(list("op" = op_name, "params" = list("dir" = "north", "match" = ""))))
		C.program = S.sammi_program
		start_controller(C)
		C.tick()
		TEST_ASSERT(C.last_error && findtext(C.last_error, "Safety") && !C.busy && !worker.started, "safe SAMMI refuses [op_name] while a mob stands on the target turf")
	H.forceMove(get_step(north_t, NORTH))
	S.attack_delayer.next_allowed = 0
	start_controller(C)
	C.tick()
	TEST_ASSERT(worker.started, "safe SAMMI still uses its tool once the turf is empty")

/datum/unit_test/sammi_program/repeated_error_logged_once/start()
	var/turf/T = locate(run_loc_bottom_left.x + 2, run_loc_bottom_left.y + 2, run_loc_bottom_left.z)
	var/mob/living/silicon/robot/mommi/sammi/programmable/S = make_sammi(T)
	var/datum/npc_controller/sammi/C = make_controller(S)
	S.sammi_program.apply_validated("Looping", TRUE, list(list("op" = "pickup", "params" = list("dir" = "west", "match" = "nothing"))))
	C.program = S.sammi_program
	start_controller(C)
	for(var/i = 1 to 6)
		S.attack_delayer.next_allowed = 0
		C.tick()
	var/error_lines = 0
	for(var/line in C.exec_log)
		if(findtext(line, "Error:"))
			error_lines++
	TEST_ASSERT_EQUAL(error_lines, 1, "a looping program logs a repeated error once")

/datum/unit_test/sammi_program/log_forging/start()
	var/cr = ascii2text(13)
	var/forged = "Evil\n\[00:00:00\] GAME: forged[cr]\tend"
	var/datum/npc_program/P = new /datum/npc_program()
	var/list/res = P.apply_validated(forged, FALSE, list(
		list("op" = "say", "params" = list("text" = forged)),
		list("op" = "set_var", "params" = list("var" = forged, "value" = forged)),
	))
	TEST_ASSERT(res["ok"], "program with newline strings validates")
	TEST_ASSERT(!findtext(P.name, "\n") && !findtext(P.name, cr) && !findtext(P.name, "\t"), "blueprint name has no line breaks")
	TEST_ASSERT(P.name != "Untitled Program" && findtext(P.name, "forged"), "sanitized name is kept")
	var/list/say_params = P.blocks[1]["params"]
	var/list/var_params = P.blocks[2]["params"]
	TEST_ASSERT(!findtext(say_params["text"], "\n") && !findtext(var_params["var"], "\n") && !findtext(var_params["value"], "\n"), "block strings have no line breaks")

/datum/unit_test/sammi_program/idle_scheduling_reset/start()
	var/turf/T = locate(run_loc_bottom_left.x + 2, run_loc_bottom_left.y + 2, run_loc_bottom_left.z)
	var/mob/living/silicon/robot/mommi/sammi/programmable/S = make_sammi(T)
	var/datum/npc_controller/sammi/C = make_controller(S)
	start_controller(C)
	C.set_paused(TRUE)
	TEST_ASSERT(!SSnpc_units.can_fire, "subsystem goes idle without units")
	SSnpc_units.next_fire = 0
	C.set_paused(FALSE)
	TEST_ASSERT(SSnpc_units.can_fire, "subsystem wakes up with a unit")
	TEST_ASSERT_EQUAL(SSnpc_units.next_fire, world.time + SSnpc_units.wait, "waking up does not catch up on the idle time")

/datum/unit_test/sammi_program/attack_log_author/start()
	var/turf/T = locate(run_loc_bottom_left.x + 2, run_loc_bottom_left.y + 2, run_loc_bottom_left.z)
	var/mob/living/silicon/robot/mommi/sammi/programmable/S = make_sammi(T)
	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human, get_step(T, SOUTH))
	var/datum/npc_controller/sammi/C = make_controller(S)
	S.sammi_program.author = "testauthor"
	C.note_unsafe_action(H, "use_on_mob")
	TEST_ASSERT(findtext(H.attack_log[length(H.attack_log)], "by testauthor"), "attack log names the routine author")

/datum/unit_test/sammi_program/safety_access/start()
	var/turf/T = locate(run_loc_bottom_left.x + 2, run_loc_bottom_left.y + 2, run_loc_bottom_left.z)
	var/mob/living/carbon/human/U = allocate(/mob/living/carbon/human, get_step(T, SOUTH))
	var/mob/living/silicon/robot/mommi/sammi/sammi_test_emag/S = allocate(/mob/living/silicon/robot/mommi/sammi/sammi_test_emag, T)
	S.opened = TRUE
	var/obj/item/weapon/card/id/no_rd = allocate(/obj/item/weapon/card/id, U)
	no_rd.access = list(access_medical)
	U.put_in_active_hand(no_rd)
	S.attackby(no_rd, U)
	TEST_ASSERT(!S.unsafe && S.emag_calls == 0, "ID without RD access does not enter the disable path")
	U.drop_item(no_rd)
	var/obj/item/weapon/card/id/rd = allocate(/obj/item/weapon/card/id, U)
	rd.access = list(access_rd)
	TEST_ASSERT(can_access(rd.GetAccess(), list(access_rd)) && !can_access(no_rd.GetAccess(), list(access_rd)), "RD access check matches only access_rd")
	var/mob/living/silicon/robot/mommi/sammi/programmable/P = make_sammi(get_step(U, EAST))
	P.opened = TRUE
	var/obj/item/weapon/card/id/expected_slotted = null
	// Clientless alert() returns the first button on BYOND but null on OpenDream.
	#ifndef OPENDREAM
	U.put_in_active_hand(rd)
	S.attackby(rd, U)
	TEST_ASSERT(S.emag_calls == 1 && !S.unsafe && rd.loc == U, "ID with RD access enters the disable path without slotting")
	P.attackby(rd, U)
	TEST_ASSERT(P.inserted_id == rd && !P.unsafe, "RD card prompt defaults to slotting the card")
	expected_slotted = rd
	#else
	U.put_in_active_hand(no_rd)
	P.attackby(no_rd, U)
	TEST_ASSERT(P.inserted_id == no_rd && !P.unsafe, "non-RD card slots cleanly without prompt")
	expected_slotted = no_rd
	#endif
	U.drop_item(expected_slotted)
	var/obj/item/weapon/card/id/rd2 = allocate(/obj/item/weapon/card/id, U)
	rd2.access = list(access_rd)
	U.put_in_active_hand(rd2)
	P.attackby(rd2, U)
	TEST_ASSERT(P.inserted_id == expected_slotted && !P.unsafe, "RD card on slotted port defaults to Cancel without replacing ID")
	U.drop_item(rd2)
	var/obj/item/weapon/card/id/no_rd2 = allocate(/obj/item/weapon/card/id, U)
	no_rd2.access = list(access_medical)
	U.put_in_active_hand(no_rd2)
	P.attackby(no_rd2, U)
	TEST_ASSERT(P.inserted_id == expected_slotted && !P.unsafe, "non-RD card refused on slotted port")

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
	TEST_ASSERT(dui.last_notice_is_error && findtext(dui.last_notice, "Unlock") && S.sammi_program.name == "Untitled Program", "locked SAMMI refuses ui_act")
	S.locked = FALSE
	S.sammi_program.apply_validated("StepTest", FALSE, list(list("op" = "set_var", "params" = list("var" = "a", "value" = "1"))))
	var/obj/item/weapon/cell/Cell = S.get_cell()
	Cell.charge = 0
	dui.ui_act("run", list(), ui, physical_state)
	TEST_ASSERT(dui.last_notice_is_error && findtext(dui.last_notice, "charged power cell") && (!S.controller || !S.controller.running), "run refused on empty cell")
	Cell.charge = Cell.maxcharge
	dui.ui_act("run", list("name" = "DraftBad", "loop_program" = TRUE, "blocks" = list(list("op" = "explode"))), ui, physical_state)
	TEST_ASSERT(dui.last_notice_is_error && !S.controller.running && S.sammi_program.name == "StepTest", "invalid draft refused without running old program")
	var/list/good_blocks = list(list("op" = "set_var", "params" = list("var" = "a", "value" = "1")))
	S.controller.paused = TRUE
	dui.ui_act("run", list("name" = "DraftOK", "loop_program" = FALSE, "blocks" = good_blocks), ui, physical_state)
	TEST_ASSERT(!dui.last_notice_is_error && S.controller.running && !S.controller.paused && S.sammi_program.name == "DraftOK", "valid draft saved and run atomically")
	dui.ui_act("pause", list(), ui, physical_state)
	TEST_ASSERT(S.controller.paused && dui.ui_data(U)["status"] == NPC_PROGRAM_STATUS_PAUSED, "paused run shows paused status")
	dui.ui_act("stop", list(), ui, physical_state)
	TEST_ASSERT(!S.controller.running && !S.controller.paused && dui.ui_data(U)["status"] == NPC_PROGRAM_STATUS_IDLE, "stop clears paused and restores idle status")
	dui.ui_act("run", list("name" = "Cooldown", "loop_program" = FALSE, "blocks" = good_blocks), ui, physical_state)
	TEST_ASSERT(dui.last_notice_is_error && findtext(dui.last_notice, "wait") && !S.controller.running, "draft run blocked by save cooldown")
	dui.last_save_time = -NPC_PROGRAM_SAVE_COOLDOWN
	S.sammi_program.apply_validated("StepOne", FALSE, list(list("op" = "set_var", "params" = list("var" = "stepped", "value" = "1"))))
	S.controller.program = S.sammi_program
	S.controller.last_step_time = -NPC_PROGRAM_STEP_COOLDOWN
	var/charge_before = S.get_cell().charge
	dui.ui_act("step", list(), ui, physical_state)
	TEST_ASSERT(!dui.last_notice_is_error && findtext(dui.last_notice, "set_var") && S.controller.script_vars["stepped"] == "1", "step executes and reports one block")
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
	S.sammi_program.apply_validated("Refuse", FALSE, list(list("op" = "pickup", "params" = list("dir" = "west", "match" = "missing"))))
	S.controller.program = S.sammi_program
	S.get_cell().charge = S.get_cell().maxcharge
	start_controller(S.controller)
	var/charge0 = S.get_cell().charge
	S.controller.tick()
	TEST_ASSERT_EQUAL(charge0 - S.get_cell().charge, NPC_PROGRAM_TICK_POWER, "refused action drains no action power")
	TEST_ASSERT(S.controller.last_error && findtext(S.controller.last_error, "No matching item") && S.controller.running, "refusal recorded without stopping")
	var/turf/T2 = get_step(T, EAST)
	var/mob/living/silicon/robot/mommi/sammi/programmable/deadS = make_sammi(T2)
	deadS.stat = DEAD
	var/datum/sammi_programmer_ui/ddui = allocate(/datum/sammi_programmer_ui, deadS, new /datum/npc_program(), NPC_PROGRAM_MODE_SAMMI)
	var/datum/tgui/dui2 = allocate(/datum/tgui, U, ddui, "SammiProgrammer", "SAMMI Programmer")
	dui2.status = UI_INTERACTIVE
	ddui.ui_act("run", list(), dui2, physical_state)
	TEST_ASSERT(deadS.controller == null && ddui.last_notice_is_error, "dead SAMMI does not rebuild a controller")
	var/mob/living/silicon/robot/mommi/sammi/programmable/RS = make_sammi(get_step(T2, EAST))
	var/datum/npc_controller/sammi/oldC = make_controller(RS)
	oldC.halt("client joined; handing over the shell")
	RS.sammi_program.apply_validated("Recover", FALSE, good_blocks)
	var/datum/sammi_programmer_ui/recover_ui = allocate(/datum/sammi_programmer_ui, RS, RS.sammi_program, NPC_PROGRAM_MODE_SAMMI)
	var/datum/tgui/rui = allocate(/datum/tgui, U, recover_ui, "SammiProgrammer", "SAMMI Programmer")
	rui.status = UI_INTERACTIVE
	recover_ui.ui_act("run", list(), rui, physical_state)
	TEST_ASSERT(RS.controller != oldC && !RS.controller.halted && RS.controller.running, "live clientless SAMMI recreates halted controller and runs")
	usr = null

/datum/unit_test/sammi_program/radio_signals/start()
	var/turf/TS = locate(run_loc_bottom_left.x + 1, run_loc_bottom_left.y + 1, run_loc_bottom_left.z)
	var/mob/living/silicon/robot/mommi/sammi/programmable/S = make_sammi(TS)
	var/datum/npc_controller/sammi/C = make_controller(S)
	var/mob/living/carbon/human/sammi_test_listener/L = allocate(/mob/living/carbon/human/sammi_test_listener, get_step(get_step(TS, EAST), EAST))
	S.sammi_program.apply_validated("SayLocal", FALSE, list(list("op" = "say", "params" = list("text" = "; hello"))))
	C.program = S.sammi_program
	start_controller(C)
	C.tick()
	TEST_ASSERT(C.last_error && findtext(C.last_error, "only speaks aloud") && !L.heard.len, "radio prefixed speech refused and not spoken")
	var/turf/T1 = locate(run_loc_bottom_left.x + 15, run_loc_bottom_left.y + 2, run_loc_bottom_left.z)
	var/mob/living/silicon/robot/mommi/sammi/programmable/S1 = make_sammi(T1)
	var/mob/living/silicon/robot/mommi/sammi/programmable/S2 = make_sammi(locate(run_loc_bottom_left.x + 16, run_loc_bottom_left.y + 2, run_loc_bottom_left.z))
	var/datum/npc_controller/sammi/C1 = make_controller(S1)
	var/datum/npc_controller/sammi/C2 = make_controller(S2)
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

/datum/unit_test/sammi_program/access_and_id_card/start()
	var/turf/T = locate(run_loc_bottom_left.x + 2, run_loc_bottom_left.y + 2, run_loc_bottom_left.z)
	var/mob/living/carbon/human/U = allocate(/mob/living/carbon/human, get_step(T, SOUTH))
	var/mob/living/silicon/robot/mommi/sammi/programmable/S = make_sammi(T)
	var/datum/npc_controller/sammi/C = make_controller(S)
	var/obj/machinery/door/window/brigdoor/Door = allocate(/obj/machinery/door/window/brigdoor, get_step(T, NORTH))
	S.sammi_program.apply_validated("Door", FALSE, list(list("op" = "interact_obj", "params" = list("dir" = "north", "match" = ""))))
	C.program = S.sammi_program
	start_controller(C)
	C.tick()
	TEST_ASSERT(!length(S.GetAccess()) && !Door.operating && Door.density, "no card cannot open a restricted door")
	var/obj/item/weapon/card/id/tech = allocate(/obj/item/weapon/card/id, U)
	tech.access = list(access_robotics)
	U.put_in_active_hand(tech)
	S.opened = FALSE
	S.attackby(tech, U)
	TEST_ASSERT(S.locked, "closed cover ID relocks interface")
	S.attackby(tech, U)
	TEST_ASSERT(!S.locked, "closed cover ID unlocks interface")
	U.drop_item(tech)
	var/obj/item/weapon/card/id/good = allocate(/obj/item/weapon/card/id, U)
	good.access = list(access_security)
	good.registered_name = "Officer"
	good.assignment = "Security"
	U.put_in_active_hand(good)
	S.attackby(good, U)
	TEST_ASSERT(S.inserted_id == null, "closed cover refuses ID insertion")
	S.opened = TRUE
	S.attackby(good, U)
	TEST_ASSERT(S.inserted_id == good && good.loc == S && (access_security in S.GetAccess()) && !S.unsafe, "open cover accepts non-RD card directly and grants its access")
	C.program = S.sammi_program
	start_controller(C)
	C.tick()
	TEST_ASSERT(Door.operating && Door.icon_state == "leftsecureopen", "card with access opens restricted door through interact_obj")
	var/datum/sammi_programmer_ui/dui = allocate(/datum/sammi_programmer_ui, S, S.sammi_program, NPC_PROGRAM_MODE_SAMMI)
	var/datum/tgui/ui = allocate(/datum/tgui, U, dui, "SammiProgrammer", "SAMMI Programmer")
	ui.status = UI_INTERACTIVE
	usr = U
	S.opened = FALSE
	dui.ui_act("eject_id", list(), ui, physical_state)
	TEST_ASSERT(dui.last_notice_is_error && S.inserted_id == good, "eject refused while cover closed")
	S.opened = TRUE
	TEST_ASSERT(findtext(dui.ui_data(U)["inserted_id"], "Officer") && dui.ui_data(U)["cover_open"], "programmer shows card and open cover")
	dui.ui_act("eject_id", list(), ui, physical_state)
	TEST_ASSERT(S.inserted_id == null && U.get_active_hand() == good && !length(S.GetAccess()), "eject returns card and removes access")
	U.drop_item(good)
	var/obj/item/device/pda/P = allocate(/obj/item/device/pda, U)
	var/obj/item/weapon/card/id/bad = allocate(/obj/item/weapon/card/id, P)
	bad.access = list(access_medical)
	P.id = bad
	U.put_in_active_hand(P)
	S.attackby(P, U)
	TEST_ASSERT(S.inserted_id == bad && bad.loc == S && P.id == null, "PDA ID card can be slotted")
	var/obj/machinery/door/window/brigdoor/Door2 = allocate(/obj/machinery/door/window/brigdoor, get_step(T, WEST))
	S.sammi_program.apply_validated("DoorW", FALSE, list(list("op" = "interact_obj", "params" = list("dir" = "west", "match" = ""))))
	C.program = S.sammi_program
	start_controller(C)
	C.tick()
	TEST_ASSERT(!Door2.operating && Door2.density, "card without access cannot open restricted door")
	var/mob/living/silicon/robot/mommi/sammi/base = allocate(/mob/living/silicon/robot/mommi/sammi, get_step(T, EAST))
	TEST_ASSERT(access_security in base.GetAccess(), "base SAMMI keeps normal robot access")
	var/turf/drop_turf = get_turf(S)
	qdel(S)
	TEST_ASSERT(get_turf(bad) == drop_turf && !bad.gcDestroyed, "slotted card drops to turf on qdel and is not deleted")
	usr = null

/datum/unit_test/sammi_program/disk_and_lifecycle/start()
	var/turf/T = locate(run_loc_bottom_left.x + 2, run_loc_bottom_left.y + 2, run_loc_bottom_left.z)
	var/mob/living/carbon/human/U = allocate(/mob/living/carbon/human, get_step(T, SOUTH))
	var/mob/living/silicon/robot/mommi/sammi/programmable/S = make_sammi(T)
	var/obj/item/weapon/disk/sammi_program/D = allocate(/obj/item/weapon/disk/sammi_program, U)
	S.sammi_program.apply_validated("Bench", TRUE, list(list("op" = "wait", "params" = list("ticks" = 2))))
	S.attackby(D, U)
	TEST_ASSERT_EQUAL(D.program.name, "Bench", "tapping a blank disk saved the routine")
	TEST_ASSERT(findtext(D.name, "Bench"), "disk label updated with routine name")
	var/mob/living/silicon/robot/mommi/sammi/programmable/S2 = make_sammi(get_step(T, EAST))
	S2.attackby(D, U)
	TEST_ASSERT_EQUAL(S2.sammi_program.name, "Bench", "tapping a populated disk loaded the routine")
	var/datum/npc_controller/sammi/C = make_controller(S)
	start_controller(C)
	TEST_ASSERT_EQUAL(S.icon_state, "sammi_auto_online_a", "running anchored SAMMI shows online icon")
	S.attackby(allocate(/obj/item/tool/wrench, U), U)
	TEST_ASSERT(!S.anchored && C.paused && S.icon_state == "sammi_auto_offline", "wrench unbolts, pauses, and updates icon")
