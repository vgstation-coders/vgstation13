/datum/unit_test/sammi_program
	abstract_type = /datum/unit_test/sammi_program

/datum/unit_test/sammi_program/proc/make_anchored_sammi(var/turf/T)
	var/mob/living/silicon/robot/mommi/sammi/programmable/S = allocate(/mob/living/silicon/robot/mommi/sammi/programmable, T)
	S.anchored = TRUE
	if(S.cellhold)
		S.add_cell(S.cellhold)
		S.cellhold = null
	else if(!S.get_cell())
		var/obj/item/weapon/cell/C = new /obj/item/weapon/cell/high(S)
		S.add_cell(C)
	S.locked = FALSE
	S.sync_online_icon()
	return S

/datum/unit_test/sammi_program/validation_and_blueprint/start()
	var/datum/npc_program/P = new()
	var/list/bad_op = P.apply_validated("Bad", TRUE, list(list("op" = "eval_dm")))
	TEST_ASSERT(!bad_op["ok"], "unknown opcode rejected")

	var/list/too_many = list()
	for(var/i = 1 to NPC_PROGRAM_MAX_BLOCKS + 1)
		too_many.Add(list(list("op" = "wait", "params" = list("ticks" = 1))))
	var/list/cap_res = P.apply_validated("Big", TRUE, too_many)
	TEST_ASSERT(!cap_res["ok"], "block cap enforced")

	var/list/nested = list(list("op" = "wait", "params" = list("ticks" = 1)))
	for(var/d = 1 to NPC_PROGRAM_MAX_DEPTH + 1)
		nested = list(list("op" = "if", "cond" = list("type" = "holding_any"), "children" = nested))
	var/list/depth_res = P.apply_validated("Deep", TRUE, nested)
	TEST_ASSERT(!depth_res["ok"], "depth cap enforced")

	var/list/valid_blocks = list(
		list("op" = "set_var", "params" = list("var" = "x", "value" = "5")),
		list("op" = "wait", "params" = list("ticks" = 999)),
		list("op" = "use_on_mob", "params" = list("dir" = "south", "match" = "Bob")),
	)
	var/list/ok_res = P.apply_validated("TestBP", FALSE, valid_blocks, "tester")
	TEST_ASSERT(ok_res["ok"], "valid program accepted")
	TEST_ASSERT(ok_res["has_unsafe"], "mob-targeting op flags has_unsafe")
	TEST_ASSERT_EQUAL(P.blocks[2]["params"]["ticks"], NPC_PROGRAM_MAX_WAIT, "wait ticks clamped")

	var/bp = P.to_blueprint()
	TEST_ASSERT(copytext(bp, 1, length(NPC_PROGRAM_BLUEPRINT_PREFIX) + 1) == NPC_PROGRAM_BLUEPRINT_PREFIX, "blueprint prefix present")

	var/datum/npc_program/P2 = new()
	var/list/imp = P2.from_blueprint(bp)
	TEST_ASSERT(imp["ok"], "blueprint round-trip imported")
	TEST_ASSERT_EQUAL(P2.name, "TestBP", "blueprint preserved name")
	TEST_ASSERT_EQUAL(P2.loop_program, FALSE, "blueprint preserved loop flag")
	TEST_ASSERT_EQUAL(length(P2.blocks), 3, "blueprint preserved block count")

	var/list/bad_bp = P2.from_blueprint("NOT_A_BLUEPRINT")
	TEST_ASSERT(!bad_bp["ok"], "malformed blueprint rejected")
	qdel(P)
	qdel(P2)

/datum/unit_test/sammi_program/control_and_vars/start()
	var/turf/T = run_loc_bottom_left
	var/mob/living/silicon/robot/mommi/sammi/programmable/S = make_anchored_sammi(T)
	var/datum/npc_borg_brain/B = S.ensure_program_brain()
	var/datum/npc_borg_job/sammi_program/J = B.job
	var/list/blocks = list(
		list("op" = "set_var", "params" = list("var" = "n", "value" = "0")),
		list("op" = "repeat", "params" = list("count" = 4), "children" = list(
			list("op" = "change_var", "params" = list("var" = "n", "value" = "2")),
		)),
		list("op" = "if_else", "cond" = list("type" = "var_cmp", "var" = "n", "cmp" = "==", "value" = "8"),
			"children" = list(list("op" = "set_var", "params" = list("var" = "branch", "value" = "then"))),
			"else_children" = list(list("op" = "set_var", "params" = list("var" = "branch", "value" = "else"))),
		),
		list("op" = "log", "params" = list("text" = "Result={n}/{branch}")),
	)
	var/list/res = S.sammi_program.apply_validated("Math", FALSE, blocks)
	TEST_ASSERT(res["ok"], "math program valid")
	J.program = S.sammi_program
	J.start_program()
	J.work()
	TEST_ASSERT_EQUAL(J.script_vars["n"], 8, "repeat loop summed variable")
	TEST_ASSERT_EQUAL(J.script_vars["branch"], "then", "if_else took then branch")
	TEST_ASSERT(!J.running, "non-loop program stopped cleanly")
	TEST_ASSERT(findtext(jointext(J.exec_log, "\n"), "Result=8/then"), "log interpolated variables")

	var/list/spin = list(
		list("op" = "while", "cond" = list("type" = "cell_above", "value" = 0), "children" = list(
			list("op" = "change_var", "params" = list("var" = "ticks", "value" = "1")),
		)),
	)
	S.sammi_program.apply_validated("Spin", TRUE, spin)
	J.script_vars = list()
	J.start_program()
	J.work()
	TEST_ASSERT(J.script_vars["ticks"] > 0 && J.script_vars["ticks"] <= NPC_PROGRAM_STEPS_PER_TICK, "while loop bounded by per-tick step cap")

/datum/unit_test/sammi_program/world_actions/start()
	var/turf/T = locate(run_loc_bottom_left.x + 2, run_loc_bottom_left.y + 2, run_loc_bottom_left.z)
	var/turf/west_t = get_step(T, WEST)
	var/turf/east_t = get_step(T, EAST)
	var/turf/north_t = get_step(T, NORTH)
	var/mob/living/silicon/robot/mommi/sammi/programmable/S = make_anchored_sammi(T)
	var/obj/item/weapon/paper/P = allocate(/obj/item/weapon/paper, west_t)
	P.name = "cargo sheet"
	var/obj/machinery/conveyor_switch/SW = allocate(/obj/machinery/conveyor_switch, north_t)
	var/sw_before = SW.position

	var/datum/npc_borg_brain/B = S.ensure_program_brain()
	var/datum/npc_borg_job/sammi_program/J = B.job
	var/list/blocks = list(
		list("op" = "count_items", "params" = list("dir" = "west", "match" = "cargo", "var" = "found")),
		list("op" = "pickup", "params" = list("dir" = "west", "match" = "cargo")),
		list("op" = "drop", "params" = list("dir" = "east")),
		list("op" = "equip_tool", "params" = list("tool" = "wrench")),
		list("op" = "interact_obj", "params" = list("dir" = "north", "match" = "")),
		list("op" = "equip_tool", "params" = list("tool" = "empty")),
	)
	S.sammi_program.apply_validated("Sorter", FALSE, blocks)
	J.program = S.sammi_program
	J.start_program()
	for(var/i = 1 to 8)
		if(!J.running)
			break
		S.attack_delayer.next_allowed = 0
		J.work()

	TEST_ASSERT_EQUAL(J.script_vars["found"], 1, "count_items counted West item")
	TEST_ASSERT_EQUAL(get_turf(P), east_t, "pickup and drop moved paper West to East")
	TEST_ASSERT(SW.position != sw_before, "interact_obj toggled conveyor switch")
	TEST_ASSERT_NULL(S.get_active_hand(), "equip_tool(empty) stowed wrench")

/datum/unit_test/sammi_program/safety_and_unsafe/start()
	var/turf/T = locate(run_loc_bottom_left.x + 5, run_loc_bottom_left.y + 2, run_loc_bottom_left.z)
	var/turf/south_t = get_step(T, SOUTH)
	var/mob/living/silicon/robot/mommi/sammi/programmable/S = make_anchored_sammi(T)
	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human, south_t)
	var/datum/npc_borg_brain/B = S.ensure_program_brain()
	var/datum/npc_borg_job/sammi_program/J = B.job

	var/list/pull_prog = list(list("op" = "pull", "params" = list("dir" = "south", "match" = "")))
	S.sammi_program.apply_validated("PullMob", FALSE, pull_prog)
	J.program = S.sammi_program
	S.unsafe = FALSE
	J.start_program()
	J.work()
	TEST_ASSERT(!J.running && findtext(J.last_error, "Safety"), "safe SAMMI blocks pulling mobs")
	TEST_ASSERT_NULL(S.pulling, "safe SAMMI did not pull mob")

	var/list/mob_prog = list(list("op" = "use_on_mob", "params" = list("dir" = "south", "match" = "")))
	S.sammi_program.apply_validated("UseMob", FALSE, mob_prog)
	J.start_program()
	J.work()
	TEST_ASSERT(!J.running && findtext(J.last_error, "Safety"), "safe SAMMI blocks use_on_mob")

	var/list/zone_res = S.sammi_program.apply_validated("SetZoneSafe", FALSE, list(list("op" = "set_zone", "params" = list("zone" = LIMB_HEAD))))
	TEST_ASSERT(zone_res["has_unsafe"], "set_zone flags has_unsafe")
	S.unsafe = FALSE
	J.start_program()
	J.work()
	TEST_ASSERT(!J.running && findtext(J.last_error, "Safety"), "safe SAMMI blocks set_zone")

	var/list/bad_zone = S.sammi_program.apply_validated("BadZone", FALSE, list(list("op" = "set_zone", "params" = list("zone" = "invalid_zone"))))
	TEST_ASSERT_EQUAL(bad_zone["blocks"][1]["params"]["zone"], LIMB_CHEST, "invalid zone sanitizes to chest")

	S.unsafe = TRUE
	S.sammi_program.apply_validated("SetZoneUnsafe", FALSE, list(list("op" = "set_zone", "params" = list("zone" = LIMB_HEAD))))
	J.start_program()
	J.work()
	TEST_ASSERT(S.zone_sel && S.zone_sel.selecting == LIMB_HEAD, "unsafe SAMMI sets virtual zone_sel")

	S.unsafe = TRUE
	S.sammi_program.apply_validated("PullMobUnsafe", FALSE, pull_prog)
	S.attack_delayer.next_allowed = 0
	J.start_program()
	J.work()
	TEST_ASSERT_EQUAL(S.pulling, H, "unsafe SAMMI allowed to pull mob")
	S.stop_pulling()

/datum/unit_test/sammi_program/disk_and_lifecycle/start()
	var/turf/T = locate(run_loc_bottom_left.x + 8, run_loc_bottom_left.y + 2, run_loc_bottom_left.z)
	var/mob/living/silicon/robot/mommi/sammi/programmable/S = make_anchored_sammi(T)
	var/mob/living/carbon/human/U = allocate(/mob/living/carbon/human, get_step(T, SOUTH))
	var/obj/item/weapon/disk/sammi_program/D = allocate(/obj/item/weapon/disk/sammi_program, U)
	var/list/prog = list(list("op" = "wait", "params" = list("ticks" = 2)))
	S.ensure_program_brain()
	S.sammi_program.apply_validated("Bench", TRUE, prog)

	S.attackby(D, U)
	TEST_ASSERT_EQUAL(length(D.program.blocks), 1, "tapping blank disk on SAMMI saves program")
	TEST_ASSERT(findtext(D.name, "Bench"), "disk renamed with program name")

	S.sammi_program.blocks = list()
	S.attackby(D, U)
	TEST_ASSERT_EQUAL(length(S.sammi_program.blocks), 1, "tapping populated disk on SAMMI loads program")

	var/datum/npc_borg_job/sammi_program/J = S.npc_brain.job
	J.program = S.sammi_program
	J.start_program()
	TEST_ASSERT_EQUAL(S.icon_state, "sammi_auto_online_a", "running anchored SAMMI shows sammi_auto_online_a")
	var/has_glow = FALSE
	for(var/overlay in S.overlays)
		if(overlay:icon_state == "sammi_auto_eyes")
			has_glow = TRUE
			break
	TEST_ASSERT(has_glow, "running anchored SAMMI has sammi_auto_eyes glow overlay")

	var/obj/item/tool/wrench/W = allocate(/obj/item/tool/wrench, U)
	S.attackby(W, U)
	TEST_ASSERT(!S.anchored, "wrench unbolted SAMMI")
	TEST_ASSERT(S.npc_brain.paused, "unbolting paused autonomous brain")
	TEST_ASSERT_EQUAL(S.icon_state, "sammi_auto_offline", "unbolted paused SAMMI shows sammi_auto_offline")
	var/glow_after = FALSE
	for(var/overlay in S.overlays)
		if(overlay:icon_state == "sammi_auto_eyes")
			glow_after = TRUE
			break
	TEST_ASSERT(!glow_after, "unbolted paused SAMMI drops sammi_auto_eyes glow overlay")

/datum/unit_test/sammi_program/circuit_conversion_and_ghost_isolation/start()
	var/datum/design/automaton_circuit/AD = new()
	TEST_ASSERT_EQUAL(AD.build_path, /obj/item/device/automaton_circuit, "design builds automaton_circuit")
	qdel(AD)

	var/turf/T = locate(run_loc_bottom_left.x + 11, run_loc_bottom_left.y + 2, run_loc_bottom_left.z)
	var/mob/living/silicon/robot/mommi/sammi/base = allocate(/mob/living/silicon/robot/mommi/sammi, T)
	var/mob/living/carbon/human/U = allocate(/mob/living/carbon/human, get_step(T, SOUTH))
	var/obj/item/device/automaton_circuit/C = allocate(/obj/item/device/automaton_circuit, U)
	base.anchored = TRUE
	if(base.cellhold)
		base.add_cell(base.cellhold)
		base.cellhold = null
	var/obj/item/weapon/cell/orig_cell = base.get_cell()
	base.opened = FALSE
	TEST_ASSERT(!C.install_into_sammi(base, U), "closed SAMMI rejects circuit installation")

	base.opened = TRUE
	base.wiresexposed = FALSE
	base.searching = TRUE
	TEST_ASSERT(!C.install_into_sammi(base, U), "mid-draft ghost SAMMI rejects circuit installation")
	base.searching = FALSE
	TEST_ASSERT(C.install_into_sammi(base, U), "opened unoccupied SAMMI accepts circuit installation")
	var/mob/living/silicon/robot/mommi/sammi/programmable/P = locate() in T
	TEST_ASSERT(istype(P), "programmable SAMMI spawned on same turf")
	TEST_ASSERT_EQUAL(P.automaton_core, C, "automaton_core stored inside programmable SAMMI")
	TEST_ASSERT_EQUAL(P.get_cell(), orig_cell, "power cell transferred to programmable SAMMI")
	TEST_ASSERT(P.anchored, "anchored state preserved")
	TEST_ASSERT(!P.opened, "cover closed after installation")
	TEST_ASSERT_EQUAL(P.icon_state, "sammi_auto_offline_a", "converted anchored SAMMI shows sammi_auto_offline_a")
	TEST_ASSERT_EQUAL(P.prefix, "Stationary Automated Modular Machine Interface", "programmable SAMMI uses new acronym name")

	var/obj/item/device/automaton_circuit/C2 = allocate(/obj/item/device/automaton_circuit, U)
	TEST_ASSERT(!C2.install_into_sammi(P, U), "already-programmable SAMMI rejects second circuit")

	P.ping()
	TEST_ASSERT(!P.searching && !P.recruiter, "programmable SAMMI blocks ghost recruitment")
	var/mob/dead/observer/G = allocate(/mob/dead/observer, get_step(T, EAST))
	P.attack_ghost(G)
	P.transfer_personality(G)
	TEST_ASSERT(!P.key, "programmable SAMMI rejects ghost takeover")
	qdel(P)

	var/turf/T2 = locate(run_loc_bottom_left.x + 12, run_loc_bottom_left.y + 2, run_loc_bottom_left.z)
	var/obj/item/device/automaton_circuit/DC = allocate(/obj/item/device/automaton_circuit, T2)
	var/obj/item/tool/wrench/W = allocate(/obj/item/tool/wrench, U)
	DC.attackby(W, U)
	TEST_ASSERT(!(locate(/mob/living/silicon/robot/mommi/sammi/programmable) in T2), "wrenching incomplete circuit does not spawn SAMMI")

	var/obj/item/weapon/cell/high/HC = allocate(/obj/item/weapon/cell/high, U)
	U.put_in_active_hand(HC)
	DC.attackby(HC, U)
	TEST_ASSERT_EQUAL(DC.icon_state, "sammi_auto_ov_cell", "circuit switches to housing sprite after inserting cell")
	var/mob/living/silicon/robot/mommi/sammi/dummy_base = allocate(/mob/living/silicon/robot/mommi/sammi, T2)
	dummy_base.opened = TRUE
	dummy_base.wiresexposed = FALSE
	TEST_ASSERT(!DC.install_into_sammi(dummy_base, U), "circuit with attached parts refuses installation into existing SAMMI")
	qdel(dummy_base)

	var/obj/item/robot_parts/l_arm/LA = allocate(/obj/item/robot_parts/l_arm, U)
	U.put_in_active_hand(LA)
	DC.attackby(LA, U)
	var/obj/item/robot_parts/r_arm/RA = allocate(/obj/item/robot_parts/r_arm, U)
	U.put_in_active_hand(RA)
	DC.attackby(RA, U)
	TEST_ASSERT_EQUAL(length(DC.overlays), 2, "circuit shows both arm assembly overlays")
	DC.attackby(W, U)

	var/mob/living/silicon/robot/mommi/sammi/programmable/DP = locate() in T2
	TEST_ASSERT(istype(DP), "direct circuit assembly spawns programmable SAMMI")
	TEST_ASSERT_EQUAL(DP.automaton_core, DC, "direct assembly stores automaton_core")
	TEST_ASSERT_EQUAL(DP.cellhold, HC, "direct assembly preserves inserted power cell")
	TEST_ASSERT_EQUAL(DP.icon_state, "sammi_auto_offline", "direct-assembled unanchored SAMMI shows sammi_auto_offline")
	TEST_ASSERT_EQUAL(DP.prefix, "Stationary Automated Modular Machine Interface", "direct-assembled SAMMI uses new acronym name")
	TEST_ASSERT_EQUAL(length(DC.contents), 0, "consumed assembly parts removed from circuit")
	qdel(DP)

	var/turf/T3 = locate(run_loc_bottom_left.x + 13, run_loc_bottom_left.y + 2, run_loc_bottom_left.z)
	var/mob/living/silicon/robot/mommi/sammi/programmable/HS = make_anchored_sammi(T3)
	HS.ensure_program_brain()
	var/datum/npc_borg_job/sammi_program/HJ = HS.npc_brain.job
	HJ.set_var_value("a", "{b}{b}")
	HJ.set_var_value("b", "1234567890")
	var/interp = HJ.interpolate("pre:{a}:post")
	TEST_ASSERT_EQUAL(interp, "pre:{b}{b}:post", "interpolate does not recursively expand chained vars")
	HJ.set_var_value("big", copytext("AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA", 1, NPC_PROGRAM_MAX_STR + 1))
	var/capped = HJ.interpolate("{big}{big}")
	TEST_ASSERT(length(capped) <= NPC_PROGRAM_MAX_STR, "interpolate output capped at NPC_PROGRAM_MAX_STR")

	var/t_warn = world.time
	HJ.note_unsafe_action(T3, "use_on_mob")
	TEST_ASSERT_EQUAL(HJ.last_unsafe_warn_time, t_warn, "unsafe action records warning timestamp")
	HJ.reset_execution()
	TEST_ASSERT_EQUAL(HJ.last_unsafe_warn_time, t_warn, "reset_execution preserves unsafe warning cooldown")

	HS.programmer_ui = new /datum/sammi_programmer_ui(HS, HS.sammi_program, NPC_PROGRAM_MODE_SAMMI)
	var/datum/tgui/ui = allocate(/datum/tgui, U, HS.programmer_ui, "SammiProgrammer", "SAMMI Programmer")
	ui.status = UI_INTERACTIVE
	usr = U
	HS.programmer_ui.ui_act("save_program", list("name" = "First", "loop_program" = TRUE, "blocks" = list(list("op" = "wait", "params" = list("ticks" = 1)))), ui, physical_state)
	TEST_ASSERT_EQUAL(HS.sammi_program.name, "First", "initial save_program accepted")
	var/rev_after_first = HS.sammi_program.rev
	TEST_ASSERT(rev_after_first > 0, "accepted save increments program rev")
	HS.programmer_ui.ui_act("save_program", list("name" = "Spam", "loop_program" = TRUE, "blocks" = list(list("op" = "wait", "params" = list("ticks" = 1)))), ui, physical_state)
	TEST_ASSERT_EQUAL(HS.sammi_program.name, "First", "rapid second save_program blocked by cooldown")
	TEST_ASSERT_EQUAL(HS.sammi_program.rev, rev_after_first, "rejected save does not bump program rev")

	HS.programmer_ui.ui_act("load_preset", list("preset_id" = "machine_toggle"), ui, physical_state)
	TEST_ASSERT_EQUAL(HS.sammi_program.name, "Machine Pulse", "load_preset applied preset program")
	TEST_ASSERT(HS.sammi_program.rev > rev_after_first, "load_preset increments program rev")
	TEST_ASSERT(length(HJ.frame_stack) == 1 && HJ.frame_stack[1]["blocks"] == HS.sammi_program.blocks, "load_preset resets SAMMI execution frames")

	var/obj/item/weapon/disk/sammi_program/PD = allocate(/obj/item/weapon/disk/sammi_program, U)
	var/datum/tgui/dui = allocate(/datum/tgui, U, PD.programmer_ui, "SammiProgrammer", "SAMMI Programmer")
	dui.status = UI_INTERACTIVE
	PD.programmer_ui.ui_act("load_preset", list("preset_id" = "conveyor_sorter"), dui, deep_inventory_state)
	TEST_ASSERT(findtext(PD.name, "Conveyor Sorter"), "load_preset updates disk label in disk mode")
	usr = null

	var/obj/item/weapon/cell/HC2 = HS.get_cell()
	var/charge_before = HC2.charge
	HS.sammi_program.apply_validated("Drain", FALSE, list(list("op" = "equip_tool", "params" = list("tool" = "wrench"))))
	HJ.program = HS.sammi_program
	HJ.start_program()
	HJ.work()
	TEST_ASSERT_EQUAL(charge_before - HC2.charge, NPC_PROGRAM_TICK_POWER + NPC_PROGRAM_ACTION_POWER, "running action drains tick and action cell power")
	HC2.charge = 0
	HJ.start_program()
	HJ.work()
	TEST_ASSERT(!HJ.running && findtext(HJ.last_error, "Power cell depleted"), "depleted cell stops running program")
	TEST_ASSERT_EQUAL(HS.icon_state, "sammi_auto_offline_a", "depleted cell switches SAMMI offline")
	HC2.charge = HC2.maxcharge

	TEST_ASSERT_EQUAL(npc_program_dir_map(), npc_program_dir_map(), "dir map returns cached global list")
	TEST_ASSERT(!(HS.npc_brain in SSnpc_units.units), "stopped SAMMI excluded from SSnpc_units.units")
	HJ.start_program()
	TEST_ASSERT(HS.npc_brain in SSnpc_units.units, "running SAMMI registered in SSnpc_units.units")
	TEST_ASSERT(SSnpc_units.can_fire, "SSnpc_units wakes when a SAMMI is running")
	HS.sammi_program.apply_validated("SleepTest", TRUE, list(list("op" = "wait", "params" = list("ticks" = 4))))
	HJ.reset_execution()
	HJ.work()
	TEST_ASSERT(HS.npc_brain.next_run_time > world.time, "wait block schedules next_run_time deadline")
	var/ticks_before = HS.npc_brain.tick_count
	SSnpc_units.fire()
	TEST_ASSERT_EQUAL(HS.npc_brain.tick_count, ticks_before, "SSnpc_units skips sleeping SAMMI before tick()")
	HJ.stop_program(null)
	TEST_ASSERT(!(HS.npc_brain in SSnpc_units.units), "stopping SAMMI immediately removes it from SSnpc_units.units")
	qdel(HS)

/datum/unit_test/sammi_program/radio_signals/start()
	var/datum/npc_program/P = new()
	var/list/san = P.apply_validated("RadioSan", TRUE, list(
		list("op" = "if", "cond" = list("type" = "signal_received", "freq" = 145.7, "code" = 0),
			"children" = list(list("op" = "send_signal", "params" = list("freq" = 1458, "code" = 999)))),
	))
	TEST_ASSERT(san["ok"], "radio signal program accepted")
	TEST_ASSERT_EQUAL(P.blocks[1]["cond"]["freq"], 1457, "decimal freq scaled to integer")
	TEST_ASSERT_EQUAL(P.blocks[1]["cond"]["code"], NPC_PROGRAM_MIN_CODE, "low code clamped to min")
	TEST_ASSERT_EQUAL(P.blocks[1]["children"][1]["params"]["freq"], 1459, "even freq sanitized to odd")
	TEST_ASSERT_EQUAL(P.blocks[1]["children"][1]["params"]["code"], NPC_PROGRAM_MAX_CODE, "high code clamped to max")
	TEST_ASSERT(1457 in P.signal_freqs, "signal_freqs tracks subscribed frequency")

	var/bp = P.to_blueprint()
	var/datum/npc_program/P2 = new()
	var/list/imp = P2.from_blueprint(bp)
	TEST_ASSERT(imp["ok"], "radio blueprint round-trip imported")
	TEST_ASSERT_EQUAL(P2.blocks[1]["cond"]["freq"], 1457, "blueprint preserves cond freq")
	TEST_ASSERT_EQUAL(P2.blocks[1]["children"][1]["params"]["code"], NPC_PROGRAM_MAX_CODE, "blueprint preserves send_signal code")
	TEST_ASSERT(1457 in P2.signal_freqs, "blueprint rebuilds signal_freqs")
	qdel(P2)

	var/list/too_many = list()
	for(var/i = 0 to NPC_PROGRAM_MAX_FREQS)
		too_many.Add(list(list("op" = "if", "cond" = list("type" = "signal_received", "freq" = 1401 + (i * 2), "code" = 10), "children" = list())))
	var/list/cap_res = P.apply_validated("TooManyFreqs", TRUE, too_many)
	TEST_ASSERT(!cap_res["ok"], "signal frequency cap enforced")
	qdel(P)

	var/turf/T1 = locate(run_loc_bottom_left.x + 15, run_loc_bottom_left.y + 2, run_loc_bottom_left.z)
	var/turf/T2 = locate(run_loc_bottom_left.x + 16, run_loc_bottom_left.y + 2, run_loc_bottom_left.z)
	var/mob/living/silicon/robot/mommi/sammi/programmable/S1 = make_anchored_sammi(T1)
	var/mob/living/silicon/robot/mommi/sammi/programmable/S2 = make_anchored_sammi(T2)
	var/datum/npc_borg_brain/B1 = S1.ensure_program_brain()
	var/datum/npc_borg_brain/B2 = S2.ensure_program_brain()
	var/datum/npc_borg_job/sammi_program/J1 = B1.job
	var/datum/npc_borg_job/sammi_program/J2 = B2.job
	TEST_ASSERT(istype(S1.automaton_core) && istype(S2.automaton_core), "ensure_program_brain allocates automaton_core for radio")

	var/list/rx_prog = list(
		list("op" = "if_else", "cond" = list("type" = "signal_received", "freq" = 1457, "code" = 30),
			"children" = list(list("op" = "set_var", "params" = list("var" = "got", "value" = "yes"))),
			"else_children" = list(list("op" = "set_var", "params" = list("var" = "got", "value" = "no")))),
	)
	S1.sammi_program.apply_validated("Rx1457", TRUE, rx_prog)
	J1.program = S1.sammi_program
	J1.start_program()
	TEST_ASSERT(1457 in S1.automaton_core.radio_frequencies, "running SAMMI subscribes automaton_core to freq")

	var/datum/radio_frequency/conn = radio_controller.return_frequency(1457)
	TEST_ASSERT(conn, "radio_controller registered freq 1457")
	var/datum/signal/bad_sig = new /datum/signal
	bad_sig.encryption = 31
	bad_sig.data["message"] = "ACTIVATE"
	conn.post_signal(null, bad_sig)
	J1.work()
	TEST_ASSERT_EQUAL(J1.script_vars["got"], "no", "mismatched code does not trigger signal_received")

	var/datum/signal/ok_sig = new /datum/signal
	ok_sig.encryption = 30
	ok_sig.data["message"] = "ACTIVATE"
	conn.post_signal(null, ok_sig)
	J1.work()
	TEST_ASSERT_EQUAL(J1.script_vars["got"], "yes", "matching signal triggers then branch")
	J1.work()
	TEST_ASSERT_EQUAL(J1.script_vars["got"], "no", "signal_received consumes latch after trigger")

	var/list/tx_self = list(
		list("op" = "send_signal", "params" = list("freq" = 1459, "code" = 42)),
		list("op" = "if_else", "cond" = list("type" = "signal_received", "freq" = 1459, "code" = 42),
			"children" = list(list("op" = "set_var", "params" = list("var" = "self", "value" = "yes"))),
			"else_children" = list(list("op" = "set_var", "params" = list("var" = "self", "value" = "no")))),
	)
	var/list/rx_42 = list(
		list("op" = "if_else", "cond" = list("type" = "signal_received", "freq" = 1459, "code" = 42),
			"children" = list(list("op" = "set_var", "params" = list("var" = "rx", "value" = "yes"))),
			"else_children" = list(list("op" = "set_var", "params" = list("var" = "rx", "value" = "no")))),
	)
	S1.sammi_program.apply_validated("Tx1459", FALSE, tx_self)
	S2.sammi_program.apply_validated("Rx1459", TRUE, rx_42)
	J1.program = S1.sammi_program
	J2.program = S2.sammi_program
	var/obj/item/weapon/cell/C1 = S1.get_cell()
	var/charge_before = C1.charge
	J1.start_program()
	J2.start_program()
	J1.work()
	J1.work()
	J2.work()
	TEST_ASSERT_EQUAL(J2.script_vars["rx"], "yes", "SAMMI #2 receives send_signal from SAMMI #1")
	TEST_ASSERT_EQUAL(J1.script_vars["self"], "no", "SAMMI #1 ignores its own radio broadcast")
	TEST_ASSERT(charge_before - C1.charge >= NPC_PROGRAM_TICK_POWER + NPC_PROGRAM_ACTION_POWER, "send_signal drains power cell")

	S1.sammi_program.apply_validated("TxSpam", FALSE, list(list("op" = "send_signal", "params" = list("freq" = 1459, "code" = 42))))
	J1.start_program()
	J1.work()
	TEST_ASSERT(findtext(J1.last_error, "recharging"), "back-to-back send_signal blocked by cooldown")

	var/obj/core2 = S2.automaton_core
	J1.stop_program(null)
	TEST_ASSERT(!length(S1.automaton_core.radio_frequencies), "stop_program unsubscribes automaton_core")
	S2.npc_brain.halt("test halt")
	TEST_ASSERT(!length(core2.radio_frequencies), "halted running SAMMI immediately unsubscribes radio listeners")
	qdel(S2)
	TEST_ASSERT(!length(core2.radio_frequencies), "qdel running SAMMI removes radio listeners")
	qdel(S1)
