/obj/item/device/automaton_circuit
	name = "automaton control circuit"
	desc = "An autonomous logic board for building a Stationary Automated Modular Machine Interface (SAMMI). Attach a power cell and left and right robot arms and wrench on the floor, or install inside an open, unoccupied SAMMI."
	icon = 'icons/obj/module.dmi'
	icon_state = "sammi_auto_board"
	item_state = "circuitboard"
	w_class = W_CLASS_SMALL
	origin_tech = Tc_PROGRAMMING + "=4;" + Tc_MATERIALS + "=4;" + Tc_ENGINEERING + "=3"
	var/list/sammi_assembly_parts = list(
		/obj/item/weapon/cell = 1,
		/obj/item/robot_parts/r_arm = 1,
		/obj/item/robot_parts/l_arm = 1
	)

/obj/item/device/automaton_circuit/update_icon()
	overlays.Cut()
	icon_state = count_by_type(contents, /obj/item/weapon/cell) ? "sammi_auto_ov_cell" : "sammi_auto_board"
	if(count_by_type(contents, /obj/item/robot_parts/l_arm))
		overlays += "sammi_auto_ov_larm"
	if(count_by_type(contents, /obj/item/robot_parts/r_arm))
		overlays += "sammi_auto_ov_rarm"

/obj/item/device/automaton_circuit/examine(mob/user)
	..()
	if(length(contents))
		var/list/part_notes = list()
		for(var/t in sammi_assembly_parts)
			var/obj/item/part_type = t
			var/cc = count_by_type(contents, t)
			if(cc > 0)
				part_notes.Add("[cc]/[sammi_assembly_parts[t]] [initial(part_type.name)]")
		if(length(part_notes))
			to_chat(user, "<span class='notice'>Attached parts: [english_list(part_notes)].</span>")

/obj/item/device/automaton_circuit/attackby(obj/item/O, mob/user)
	if(O.is_wrench(user))
		for(var/t in sammi_assembly_parts)
			var/obj/item/part_type = t
			var/cc = count_by_type(contents, t)
			var/req = sammi_assembly_parts[t]
			if(cc < req)
				to_chat(user, "<span class='warning'>You're short [req - cc] [initial(part_type.name)]\s.</span>")
				return TRUE
		if(!isturf(loc))
			to_chat(user, "<span class='warning'>Place \the [src] on the floor or a table before wrenching it together.</span>")
			return TRUE
		var/mob/living/silicon/robot/mommi/sammi/programmable/P = new(get_turf(loc))
		if(!P)
			return TRUE
		var/obj/item/weapon/cell/inserted = locate() in contents
		if(inserted)
			QDEL_NULL(P.cellhold)
			var/obj/item/weapon/cell/def = P.get_cell()
			if(def)
				P.clear_cell()
				qdel(def)
			inserted.forceMove(P)
			P.cellhold = inserted
		for(var/obj/item/part in contents)
			qdel(part)
		P.automaton_core = src
		forceMove(P)
		P.sync_online_icon()
		O.playtoolsound(P.loc, 50)
		to_chat(user, "<span class='notice'>You finish assembling \the [P].</span>")
		log_game("[NPC_TRACE_PREFIX] [user ? key_name(user) : "unknown"] assembled [P.name] directly from automaton_circuit at ([P.x],[P.y],[P.z]).")
		return TRUE

	for(var/t in sammi_assembly_parts)
		if(istype(O, t))
			if(count_by_type(contents, t) < sammi_assembly_parts[t])
				if(!user.drop_item(O, src, failmsg = TRUE))
					return FALSE
				update_icon()
				to_chat(user, "<span class='notice'>You attach \the [O] to \the [src].</span>")
				return TRUE
			else
				to_chat(user, "<span class='warning'>There is already enough of that attached to \the [src].</span>")
				return TRUE
	return ..()

/obj/item/device/automaton_circuit/receive_signal(datum/signal/signal, receive_method, receive_param)
	if(!signal || signal.source == src || isnull(signal.encryption))
		return
	var/mob/living/silicon/robot/mommi/sammi/programmable/P = loc
	if(istype(P) && P.npc_brain && istype(P.npc_brain.job, /datum/npc_borg_job/sammi_program))
		var/datum/npc_borg_job/sammi_program/J = P.npc_brain.job
		J.on_radio_signal(receive_param, signal.encryption)

/obj/item/device/automaton_circuit/proc/install_into_sammi(var/mob/living/silicon/robot/mommi/sammi/S, var/mob/user)
	if(!S || S.gcDestroyed)
		return FALSE
	if(length(contents))
		to_chat(user, "<span class='warning'>Finish assembling the parts attached to \the [src] instead of installing it into an existing SAMMI.</span>")
		return FALSE
	if(istype(S, /mob/living/silicon/robot/mommi/sammi/programmable))
		to_chat(user, "<span class='notice'>\The [S] is already fitted with an automaton logic board.</span>")
		return FALSE
	if(!isturf(S.loc))
		to_chat(user, "<span class='warning'>\The [S] must be standing on the floor before installing \the [src].</span>")
		return FALSE
	if(S.key)
		to_chat(user, "<span class='warning'>A remote mind-cluster operator is currently linked to \the [S].</span>")
		return FALSE
	if(S.searching || (S.recruiter && S.recruiter.searching))
		to_chat(user, "<span class='warning'>\The [S] is currently polling the mind-cluster network for an operator.</span>")
		return FALSE
	if(!S.opened)
		to_chat(user, "<span class='warning'>Open \the [S]'s cover first.</span>")
		return FALSE
	if(S.wiresexposed)
		to_chat(user, "<span class='warning'>Close \the [S]'s wiring panel first.</span>")
		return FALSE
	if(user && loc == user && !user.drop_item(src))
		return FALSE

	var/mob/living/silicon/robot/mommi/sammi/programmable/P = new(get_turf(S))
	if(!P)
		return FALSE
	P.anchored = S.anchored
	P.locked = S.locked
	P.unsafe = S.unsafe
	P.opened = FALSE
	P.custom_name = S.custom_name
	P.updatename()
	if(S.emagged)
		P.SetEmagged(TRUE)

	var/obj/item/weapon/cell/moved = S.get_cell()
	if(moved)
		S.clear_cell()
	else if(S.cellhold)
		moved = S.cellhold
		S.cellhold = null
	if(P.cellhold)
		QDEL_NULL(P.cellhold)
	if(moved)
		moved.forceMove(P)
		if(P.anchored)
			P.add_cell(moved)
		else
			P.cellhold = moved

	P.automaton_core = src
	forceMove(P)
	P.sync_online_icon()
	to_chat(user, "<span class='notice'>You install \the [src] into \the [S], converting it into a Stationary Automated Modular Machine Interface.</span>")
	log_game("[NPC_TRACE_PREFIX] [user ? key_name(user) : "unknown"] converted SAMMI [S.name] into [P.name] at ([P.x],[P.y],[P.z]).")
	qdel(S)
	return TRUE

/mob/living/silicon/robot/mommi/sammi/programmable
	name = "Stationary Automated Modular Machine Interface"
	real_name = "Stationary Automated Modular Machine Interface"
	prefix = "Stationary Automated Modular Machine Interface"
	icon_state = "sammi_auto_offline"
	desc = "A Stationary Automated Modular Machine Interface (SAMMI) fitted with a local automaton logic board. Runs onboard routines instead of linking to a mind-cluster network."
	var/obj/item/device/automaton_circuit/automaton_core = null
	var/datum/npc_borg_brain/npc_brain = null
	var/datum/npc_program/sammi_program = null
	var/datum/sammi_programmer_ui/programmer_ui = null

/mob/living/silicon/robot/mommi/sammi/programmable/Destroy()
	QDEL_NULL(npc_brain)
	QDEL_NULL(programmer_ui)
	QDEL_NULL(sammi_program)
	QDEL_NULL(automaton_core)
	if(!client && zone_sel)
		QDEL_NULL(zone_sel)
	return ..()

/mob/living/silicon/robot/mommi/sammi/programmable/ping()
	return

/mob/living/silicon/robot/mommi/sammi/programmable/attack_ghost(var/mob/dead/observer/O)
	to_chat(O, "<span class='notice'>\The [src] runs a local automaton logic board and cannot accept a remote link.</span>")
	return

/mob/living/silicon/robot/mommi/sammi/programmable/transfer_personality(mob/dead/observer/O)
	return

/mob/living/silicon/robot/mommi/sammi/programmable/change_sammi_law(mob/user)
	open_programmer(user)

/mob/living/silicon/robot/mommi/sammi/programmable/proc/sync_online_icon()
	var/active = (npc_brain && !npc_brain.halted && !npc_brain.paused && npc_brain.job && npc_brain.job.is_active()) ? TRUE : FALSE
	if(anchored)
		icon_state = active ? "sammi_auto_online_a" : "sammi_auto_offline_a"
	else
		icon_state = active ? "sammi_auto_online" : "sammi_auto_offline"
	updateicon()

/mob/living/silicon/robot/mommi/sammi/programmable/updateicon(overlay_layer = ABOVE_LIGHTING_LAYER, overlay_plane = ABOVE_LIGHTING_PLANE)
	. = ..()
	if(!stat && get_cell() && (icon_state == "sammi_auto_online" || icon_state == "sammi_auto_online_a"))
		var/image/glow = image(icon, "sammi_auto_eyes", overlay_layer)
		glow.plane = overlay_plane
		overlays += glow

/mob/living/silicon/robot/mommi/sammi/programmable/proc/ensure_program_brain()
	if(!automaton_core)
		automaton_core = new /obj/item/device/automaton_circuit(src)
	if(!sammi_program)
		sammi_program = new /datum/npc_program()
	if(!npc_brain || npc_brain.halted)
		if(npc_brain)
			QDEL_NULL(npc_brain)
		npc_brain = new /datum/npc_borg_brain(src, /datum/npc_borg_job/sammi_program)
		npc_brain.start()
	return npc_brain

/mob/living/silicon/robot/mommi/sammi/programmable/proc/open_programmer(mob/user)
	if(!user)
		return
	if(!sammi_program)
		sammi_program = new /datum/npc_program()
	if(!programmer_ui)
		programmer_ui = new /datum/sammi_programmer_ui(src, sammi_program, NPC_PROGRAM_MODE_SAMMI)
	programmer_ui.tgui_interact(user)

/mob/living/silicon/robot/mommi/sammi/programmable/examine(mob/user)
	..()
	to_chat(user, "<span class='notice'>It is fitted with an automaton control circuit.</span>")
	if(sammi_program && length(sammi_program.blocks))
		to_chat(user, "<span class='notice'>Loaded routine: '[sammi_program.name]'.</span>")

/mob/living/silicon/robot/mommi/sammi/programmable/attack_hand(mob/user)
	if(user != src)
		if(opened && !wiresexposed)
			return ..()
		if(!opened)
			if(locked)
				to_chat(user, "<span class='warning'>Unlock [src]'s interface with an ID card first.</span>")
				return
			open_programmer(user)
			return
	return ..()

/mob/living/silicon/robot/mommi/sammi/programmable/attackby(obj/item/W, mob/user)
	if(istype(W, /obj/item/weapon/disk/sammi_program))
		if(locked)
			to_chat(user, "<span class='warning'>Unlock [src]'s interface with an ID card first.</span>")
			return
		var/obj/item/weapon/disk/sammi_program/D = W
		if(!sammi_program)
			sammi_program = new /datum/npc_program()
		if(D.program && length(D.program.blocks))
			var/next_rev = (sammi_program ? sammi_program.rev : 0) + 1
			QDEL_NULL(sammi_program)
			sammi_program = D.program.clone()
			sammi_program.rev = next_rev
			if(programmer_ui)
				programmer_ui.program = sammi_program
			if(npc_brain && istype(npc_brain.job, /datum/npc_borg_job/sammi_program))
				var/datum/npc_borg_job/sammi_program/J = npc_brain.job
				J.program = sammi_program
				J.reset_execution()
			to_chat(user, "<span class='notice'>Loaded '[sammi_program.name]' from \the [D] into [src].</span>")
			log_game("[NPC_TRACE_PREFIX] [key_name(user)] loaded SAMMI routine '[sammi_program.name]' from disk into [name].")
		else if(length(sammi_program.blocks))
			var/next_drev = (D.program ? D.program.rev : 0) + 1
			QDEL_NULL(D.program)
			D.program = sammi_program.clone()
			D.program.rev = next_drev
			if(D.programmer_ui)
				D.programmer_ui.program = D.program
			D.update_label()
			to_chat(user, "<span class='notice'>Saved '[sammi_program.name]' from [src] onto \the [D].</span>")
		else
			to_chat(user, "<span class='notice'>Both [src] and \the [D] have empty program buffers.</span>")
		return
	if(iswirecutter(W) || istype(W, /obj/item/device/multitool))
		if(wiresexposed)
			wires.Interact(user)
		else if(opened || !locked)
			open_programmer(user)
		else
			to_chat(user, "The console's cover is locked.")
		return
	if(W.is_wrench(user))
		var/was_anchored = anchored
		. = ..()
		if(was_anchored && !anchored && npc_brain && !npc_brain.halted)
			npc_brain.set_paused(TRUE)
		sync_online_icon()
		return
	return ..()

/datum/sammi_programmer_ui
	var/atom/host = null
	var/datum/npc_program/program = null
	var/mode = NPC_PROGRAM_MODE_SAMMI
	var/last_notice = null
	var/last_notice_is_error = FALSE
	var/last_save_time = -NPC_PROGRAM_SAVE_COOLDOWN
	var/last_unsafe_warn_time = -NPC_PROGRAM_WARN_COOLDOWN

/datum/sammi_programmer_ui/New(var/atom/new_host, var/datum/npc_program/new_program, var/new_mode = NPC_PROGRAM_MODE_SAMMI)
	host = new_host
	program = new_program
	mode = new_mode
	..()

/datum/sammi_programmer_ui/Destroy()
	host = null
	program = null
	return ..()

/datum/sammi_programmer_ui/ui_host(mob/user)
	return host

/datum/sammi_programmer_ui/ui_state(mob/user)
	if(mode == NPC_PROGRAM_MODE_DISK)
		return deep_inventory_state
	return physical_state

/datum/sammi_programmer_ui/proc/set_notice(var/message, var/is_error = FALSE)
	last_notice = message
	last_notice_is_error = is_error ? TRUE : FALSE

/datum/sammi_programmer_ui/proc/get_sammi()
	var/mob/living/silicon/robot/mommi/sammi/programmable/S = host
	return istype(S) ? S : null

/datum/sammi_programmer_ui/tgui_interact(mob/user, datum/tgui/ui)
	ui = SStgui.try_update_ui(user, src, ui)
	if(!ui)
		ui = new(user, src, "SammiProgrammer", "SAMMI Programmer")
		ui.open()

/datum/sammi_programmer_ui/ui_static_data(mob/user)
	var/list/dirs = list()
	for(var/d in npc_program_dir_map())
		dirs.Add(d)
	var/list/tools = list()
	for(var/t in npc_program_tool_map())
		tools.Add(t)
	return list(
		"dirs" = dirs,
		"tools" = tools,
		"zones" = npc_program_valid_zones(),
		"cmps" = npc_program_valid_cmps(),
		"conds" = npc_program_valid_conds(),
		"unsafe_ops" = npc_program_unsafe_ops(),
		"presets" = npc_program_starter_presets(),
		"max_blocks" = NPC_PROGRAM_MAX_BLOCKS,
		"max_depth" = NPC_PROGRAM_MAX_DEPTH,
		"max_wait" = NPC_PROGRAM_MAX_WAIT,
		"max_repeat" = NPC_PROGRAM_MAX_REPEAT,
		"blueprint_prefix" = NPC_PROGRAM_BLUEPRINT_PREFIX,
	)

/datum/sammi_programmer_ui/ui_data(mob/user)
	var/mob/living/silicon/robot/mommi/sammi/programmable/S = get_sammi()
	var/datum/npc_borg_job/sammi_program/J = (S && S.npc_brain && istype(S.npc_brain.job, /datum/npc_borg_job/sammi_program)) ? S.npc_brain.job : null
	var/status = NPC_PROGRAM_STATUS_IDLE
	if(S)
		if(!S.anchored || !S.get_cell())
			status = NPC_PROGRAM_STATUS_OFFLINE
		else if(S.npc_brain && S.npc_brain.paused)
			status = NPC_PROGRAM_STATUS_PAUSED
		else if(J && J.running)
			status = NPC_PROGRAM_STATUS_RUNNING
		else if(J && J.last_error)
			status = NPC_PROGRAM_STATUS_ERROR
	var/obj/item/weapon/cell/C = S ? S.get_cell() : null
	var/cell_pct = (C && C.maxcharge) ? round((C.charge / C.maxcharge) * NPC_PERCENT) : 0
	var/obj/item/held = S ? S.get_active_hand() : null
	var/list/var_rows = list()
	if(J && islist(J.script_vars))
		for(var/k in J.script_vars)
			var_rows.Add(list(list("name" = k, "value" = "[J.script_vars[k]]")))
	var/bp = program ? program.to_blueprint() : ""
	return list(
		"mode" = mode,
		"host_name" = host ? host.name : "SAMMI",
		"program" = list(
			"name" = program ? program.name : "Untitled Program",
			"loop_program" = program ? (program.loop_program ? TRUE : FALSE) : TRUE,
			"blocks" = program ? program.blocks : list(),
		),
		"program_rev" = program ? program.rev : 0,
		"blueprint" = bp ? bp : "",
		"status" = status,
		"running" = (J && J.running) ? TRUE : FALSE,
		"paused" = (S && S.npc_brain && S.npc_brain.paused) ? TRUE : FALSE,
		"anchored" = S ? (S.anchored ? TRUE : FALSE) : FALSE,
		"has_cell" = C ? TRUE : FALSE,
		"cell_pct" = cell_pct,
		"locked" = S ? (S.locked ? TRUE : FALSE) : FALSE,
		"unsafe" = S ? (S.unsafe ? TRUE : FALSE) : FALSE,
		"held_item" = held ? held.name : "Empty",
		"active_block_id" = J ? J.active_block_id : null,
		"vars" = var_rows,
		"exec_log" = J ? J.exec_log : list(),
		"last_error" = J ? J.last_error : null,
		"last_notice" = last_notice,
		"last_notice_is_error" = last_notice_is_error,
	)

/datum/sammi_programmer_ui/proc/sync_after_program_change(var/mob/living/silicon/robot/mommi/sammi/programmable/S)
	if(mode == NPC_PROGRAM_MODE_DISK)
		var/obj/item/weapon/disk/sammi_program/D = host
		if(istype(D))
			D.update_label()
	else if(S && S.npc_brain && istype(S.npc_brain.job, /datum/npc_borg_job/sammi_program))
		var/datum/npc_borg_job/sammi_program/J = S.npc_brain.job
		J.program = program
		J.reset_execution()

/datum/sammi_programmer_ui/proc/note_program_saved(var/mob/user, var/has_unsafe)
	var/where = host ? host.name : "SAMMI"
	log_game("[NPC_TRACE_PREFIX] [user ? key_name(user) : "unknown"] saved program '[program.name]' ([length(program.blocks)] root blocks, unsafe=[has_unsafe ? "yes" : "no"]) to [where].")
	if(has_unsafe && world.time >= last_unsafe_warn_time + NPC_PROGRAM_WARN_COOLDOWN)
		last_unsafe_warn_time = world.time
		message_admins("[NPC_TRACE_PREFIX] [user ? key_name_admin(user) : "unknown"] saved script with mob-targeting blocks ('[program.name]') to [where].")

/datum/sammi_programmer_ui/ui_act(action, list/params, datum/tgui/ui, datum/ui_state/state)
	. = ..()
	if(.)
		return
	var/mob/user = ui ? ui.user : usr
	var/mob/living/silicon/robot/mommi/sammi/programmable/S = get_sammi()
	if(S && S.locked)
		set_notice("Unlock the SAMMI interface with an ID card first.", TRUE)
		return TRUE
	if(!program)
		set_notice("No program buffer available.", TRUE)
		return TRUE
	switch(action)
		if("save_program")
			if(world.time < last_save_time + NPC_PROGRAM_SAVE_COOLDOWN)
				set_notice("Please wait before saving again.", TRUE)
				return TRUE
			var/list/res = program.apply_validated(params["name"], params["loop_program"], params["blocks"], user ? user.ckey : null)
			if(!res["ok"])
				set_notice(res["error"], TRUE)
				return TRUE
			last_save_time = world.time
			sync_after_program_change(S)
			note_program_saved(user, res["has_unsafe"])
			set_notice("Saved '[program.name]' ([res["count"]] steps).", FALSE)
			return TRUE
		if("import_blueprint")
			if(world.time < last_save_time + NPC_PROGRAM_SAVE_COOLDOWN)
				set_notice("Please wait before importing again.", TRUE)
				return TRUE
			var/list/res = program.from_blueprint(params["blueprint"], user ? user.ckey : null)
			if(!res["ok"])
				set_notice(res["error"], TRUE)
				return TRUE
			last_save_time = world.time
			sync_after_program_change(S)
			note_program_saved(user, res["has_unsafe"])
			set_notice("Imported routine '[program.name]' ([res["count"]] steps).", FALSE)
			return TRUE
		if("load_preset")
			var/pid = params["preset_id"]
			for(var/list/preset in npc_program_starter_presets())
				if(preset["id"] == pid)
					var/list/res = program.apply_validated(preset["name"], preset["loop"], preset["blocks"], "preset")
					if(!res["ok"])
						set_notice(res["error"], TRUE)
						return TRUE
					sync_after_program_change(S)
					set_notice("Loaded preset '[program.name]'.", FALSE)
					return TRUE
			set_notice("Preset not found.", TRUE)
			return TRUE
	if(!S)
		set_notice("Insert this disk into a programmable SAMMI to run it.", TRUE)
		return TRUE
	var/datum/npc_borg_brain/B = S.ensure_program_brain()
	var/datum/npc_borg_job/sammi_program/J = (B && istype(B.job, /datum/npc_borg_job/sammi_program)) ? B.job : null
	if(!J)
		set_notice("Autonomous controller could not start.", TRUE)
		return TRUE
	J.program = program
	switch(action)
		if("run")
			if(!S.anchored)
				set_notice("Anchor the SAMMI to the floor before running a program.", TRUE)
				return TRUE
			if(!S.get_cell())
				set_notice("Install a power cell before running a program.", TRUE)
				return TRUE
			if(J.start_program(user))
				set_notice("Running '[program.name]'.", FALSE)
			else
				set_notice(J.last_error, TRUE)
			return TRUE
		if("stop")
			J.stop_program(null)
			set_notice("Program stopped.", FALSE)
			return TRUE
		if("pause")
			B.set_paused(TRUE)
			set_notice("Program paused.", FALSE)
			return TRUE
		if("resume")
			B.set_paused(FALSE)
			set_notice("Program resumed.", FALSE)
			return TRUE
		if("step")
			if(!S.anchored || !S.get_cell())
				set_notice("SAMMI must be anchored with a power cell to step.", TRUE)
				return TRUE
			if(J.step_once())
				set_notice("Executed one step.", FALSE)
			else
				set_notice(J.last_error, TRUE)
			return TRUE
		if("reset_vars")
			J.script_vars = list()
			set_notice("Cleared memory registers.", FALSE)
			return TRUE
		if("clear_log")
			J.exec_log = list()
			set_notice("Cleared execution log.", FALSE)
			return TRUE
	return FALSE

/obj/item/weapon/disk/sammi_program
	name = "SAMMI program disk"
	desc = "A removable data disk for storing and transferring SAMMI automation routines. Use in hand to edit, or tap on an unlocked programmable SAMMI to load or save."
	icon = 'icons/obj/datadisks.dmi'
	icon_state = "disk"
	color = "#58a6ff"
	var/datum/npc_program/program = null
	var/datum/sammi_programmer_ui/programmer_ui = null

/obj/item/weapon/disk/sammi_program/New()
	..()
	program = new /datum/npc_program()
	programmer_ui = new /datum/sammi_programmer_ui(src, program, NPC_PROGRAM_MODE_DISK)

/obj/item/weapon/disk/sammi_program/Destroy()
	QDEL_NULL(programmer_ui)
	QDEL_NULL(program)
	return ..()

/obj/item/weapon/disk/sammi_program/proc/update_label()
	if(program && length(program.blocks))
		name = "SAMMI program disk ([program.name])"
	else
		name = "SAMMI program disk"

/obj/item/weapon/disk/sammi_program/attack_self(mob/user)
	if(!programmer_ui)
		programmer_ui = new /datum/sammi_programmer_ui(src, program, NPC_PROGRAM_MODE_DISK)
	programmer_ui.tgui_interact(user)

/obj/item/weapon/disk/sammi_program/examine(mob/user)
	..()
	if(program && length(program.blocks))
		to_chat(user, "<span class='notice'>Stored routine: '[program.name]' ([length(program.blocks)] steps).</span>")
	else
		to_chat(user, "<span class='notice'>It is blank.</span>")
