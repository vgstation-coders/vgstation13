/obj/item/device/automaton_circuit
	name = "automaton control circuit"
	desc = "An autonomous logic board for building a Stationary Automated Modular Machine Interface (SAMMI). Attach a power cell and left and right robot arms and wrench on the floor, or install inside an open, unoccupied SAMMI."
	icon = 'icons/obj/module.dmi'
	icon_state = "sammi_auto_board"
	item_state = "circuitboard"
	w_class = W_CLASS_SMALL
	var/list/sammi_assembly_parts = list(
		/obj/item/weapon/cell = 1,
		/obj/item/robot_parts/r_arm = 1,
		/obj/item/robot_parts/l_arm = 1
	)

/obj/item/device/automaton_circuit/New()
	..()
	origin_tech = Tc_PROGRAMMING + "=[NPC_AUTOMATON_TECH_PROG];" + Tc_MATERIALS + "=[NPC_AUTOMATON_TECH_MAT];" + Tc_ENGINEERING + "=[NPC_AUTOMATON_TECH_ENG]"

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
		P.updateicon()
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
	if(!istype(P) || !P.controller)
		return
	if(signal.source && (signal.source == P || signal.source.loc == P))
		return
	var/datum/sammi_controller/C = P.controller
	if(!C.running || !C.can_run_here() || C.paused || C.halted || !islist(C.pending_signals))
		return
	if(!(receive_param in C.subscribed_freqs) || !(signal.encryption in NPC_PROGRAM_MIN_CODE to NPC_PROGRAM_MAX_CODE))
		return
	var/key = "[receive_param]:[signal.encryption]"
	if(!(key in C.pending_signals) && length(C.pending_signals) >= NPC_PROGRAM_MAX_SIGNALS)
		C.pending_signals.Cut(1, 2)
	C.pending_signals[key] = TRUE

/mob/living/silicon/robot/mommi/sammi/programmable
	name = "Stationary Automated Modular Machine Interface"
	real_name = "Stationary Automated Modular Machine Interface"
	prefix = "Stationary Automated Modular Machine Interface"
	icon_state = "sammi_auto_offline"
	desc = "A Stationary Automated Modular Machine Interface (SAMMI) fitted with a local automaton logic board. Runs onboard routines instead of linking to a mind-cluster network."
	var/obj/item/device/automaton_circuit/automaton_core = null
	var/obj/item/weapon/card/id/inserted_id = null
	var/datum/sammi_controller/controller = null
	var/datum/npc_program/sammi_program = null
	var/datum/sammi_programmer_ui/programmer_ui = null

/mob/living/silicon/robot/mommi/sammi/programmable/can_install_circuit()
	return FALSE

/mob/living/silicon/robot/mommi/sammi/programmable/GetAccess()
	if(isDead())
		return
	if(inserted_id)
		return inserted_id.GetAccess()
	return list()

/mob/living/silicon/robot/mommi/sammi/programmable/Destroy()
	if(inserted_id)
		var/atom/drop_loc = get_turf(src) || loc
		if(drop_loc)
			inserted_id.forceMove(drop_loc)
			inserted_id = null
	QDEL_NULL(controller)
	QDEL_NULL(programmer_ui)
	QDEL_NULL(sammi_program)
	QDEL_NULL(automaton_core)
	if(!client && zone_sel)
		QDEL_NULL(zone_sel)
	return ..()

/mob/living/silicon/robot/mommi/sammi/programmable/log_say_message(var/datum/speech/speech, var/message_mode, var/message)
	if(sammi_program && length(sammi_program.author))
		var/turf/T = get_turf(src)
		log_say("[name] (routine author: [sammi_program.author]) [T ? "(@[T.x],[T.y],[T.z])" : "(@[x],[y],[z])"] [speech.language ? "As [speech.language.name] " : ""]: [message_mode ? "([message_mode]):" : ""] [message]")
		return
	return ..()

/mob/living/silicon/robot/mommi/sammi/programmable/attack_ghost(var/mob/dead/observer/O)
	to_chat(O, "<span class='notice'>\The [src] runs a local automaton logic board and cannot accept a remote link.</span>")
	return

/mob/living/silicon/robot/mommi/sammi/programmable/transfer_personality(mob/dead/observer/O)
	return

/mob/living/silicon/robot/mommi/sammi/programmable/updateicon(overlay_layer = ABOVE_LIGHTING_LAYER, overlay_plane = ABOVE_LIGHTING_PLANE)
	var/datum/sammi_controller/C = controller
	var/active = (C && !C.halted && !C.paused && C.running) ? TRUE : FALSE
	if(anchored)
		icon_state = active ? "sammi_auto_online_a" : "sammi_auto_offline_a"
	else
		icon_state = active ? "sammi_auto_online" : "sammi_auto_offline"
	. = ..()
	if(!stat && get_cell() && (icon_state == "sammi_auto_online" || icon_state == "sammi_auto_online_a"))
		var/image/glow = image(icon, "sammi_auto_eyes", overlay_layer)
		glow.plane = overlay_plane
		overlays += glow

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
	if(inserted_id)
		to_chat(user, "<span class='notice'>An ID card is slotted into its access port.</span>")

/mob/living/silicon/robot/mommi/sammi/programmable/attack_hand(mob/user)
	if(user != src)
		if(opened && !wiresexposed)
			return ..()
		if(!opened)
			add_fingerprint(user)
			if(locked)
				to_chat(user, "<span class='warning'>Unlock [src]'s interface with an ID card first.</span>")
				return
			open_programmer(user)
			return
	return ..()

/mob/living/silicon/robot/mommi/sammi/programmable/proc/apply_card_action(mob/user, obj/item/W, obj/item/weapon/card/id/card, var/disable_safety = FALSE)
	if(disable_safety)
		emag_act(user, 0)
		return
	if(W == card)
		if(!user.drop_item(card, src, failmsg = TRUE))
			return
	else if(istype(W, /obj/item/device/pda))
		var/obj/item/device/pda/pda = W
		pda.id = null
		card.forceMove(src)
	else if(istype(W, /obj/item/weapon/storage/wallet))
		var/obj/item/weapon/storage/wallet/wallet = W
		if(!wallet.remove_from_storage(card, get_turf(src)))
			to_chat(user, "<span class='warning'>You cannot remove the ID card from \the [wallet].</span>")
			return
		card.forceMove(src)
	else
		return
	inserted_id = card
	add_fingerprint(user)
	user.visible_message("<span class='notice'>[user] slots \the [card] into \the [src]'s access port.</span>", "<span class='notice'>You slot \the [card] into \the [src]'s access port.</span>")

/mob/living/silicon/robot/mommi/sammi/programmable/attackby(obj/item/W, mob/user)
	var/obj/item/weapon/card/id/card = W.GetID()
	if(istype(card))
		if(!opened)
			if(allowed(user))
				locked = !locked
				to_chat(user, "You [locked ? "lock" : "unlock"] [src]'s interface.")
				if(can_diagnose())
					to_chat(src, "<span class='info' style=\"font-family:Courier\">Interface [locked ? "locked" : "unlocked"].</span>")
				updateicon()
			else
				to_chat(user, "<span class='warning'>Access denied.</span>")
			return
		if(inserted_id)
			to_chat(user, "<span class='warning'>An ID card is already slotted into [src]'s access port.</span>")
			return
		if(can_access(user.GetAccess(), list(access_rd)))
			var/choice = alert(user, "Do you want to disable [src]'s safety protocols or slot \the [card]?", "SAMMI Access Port", "Disable safety protocols", "Slot card", "Cancel")
			if(!user || !user.Adjacent(src) || !W || W.gcDestroyed || card.gcDestroyed || !user.is_holding_item(W) || W.GetID() != card || !opened || inserted_id)
				return
			if(choice == "Disable safety protocols")
				apply_card_action(user, W, card, TRUE)
				return
			if(choice != "Slot card")
				return
		apply_card_action(user, W, card)
		return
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
			if(controller)
				controller.program = sammi_program
				controller.reset_execution()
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
		if(was_anchored && !anchored && controller && !controller.halted)
			controller.set_paused(TRUE)
		updateicon()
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
	var/blueprint_pending = TRUE
	var/blueprint_cache_rev = -1
	var/blueprint_cache = ""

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
		"max_wait" = NPC_PROGRAM_MAX_WAIT,
		"max_repeat" = NPC_PROGRAM_MAX_REPEAT,
		"blueprint_prefix" = NPC_PROGRAM_BLUEPRINT_PREFIX,
		"default_freq" = NPC_PROGRAM_DEFAULT_FREQ,
		"default_code" = NPC_PROGRAM_DEFAULT_CODE,
		"min_freq" = sanitize_frequency(MINIMUM_FREQUENCY) / 10,
		"max_freq" = sanitize_frequency(MAXIMUM_FREQUENCY) / 10,
		"min_code" = NPC_PROGRAM_MIN_CODE,
		"max_code" = NPC_PROGRAM_MAX_CODE,
	)

/datum/sammi_programmer_ui/ui_data(mob/user)
	var/mob/living/silicon/robot/mommi/sammi/programmable/S = get_sammi()
	var/datum/sammi_controller/C = S ? S.controller : null
	var/status = NPC_PROGRAM_STATUS_IDLE
	if(S)
		if(!S.anchored || !S.get_cell())
			status = NPC_PROGRAM_STATUS_OFFLINE
		else if(C && C.paused)
			status = NPC_PROGRAM_STATUS_PAUSED
		else if(C && C.last_error)
			status = NPC_PROGRAM_STATUS_ERROR
		else if(C && C.running)
			status = NPC_PROGRAM_STATUS_RUNNING
	var/obj/item/weapon/cell/cell = S ? S.get_cell() : null
	var/cell_pct = (cell && cell.maxcharge) ? round((cell.charge / cell.maxcharge) * NPC_PERCENT) : 0
	var/obj/item/held = S ? S.get_active_hand() : null
	var/id_display = "None"
	if(S && S.inserted_id)
		var/card_name = length(S.inserted_id.registered_name) ? S.inserted_id.registered_name : S.inserted_id.name
		id_display = length(S.inserted_id.assignment) ? "[card_name] ([S.inserted_id.assignment])" : card_name
	var/list/var_rows = list()
	if(C && islist(C.script_vars))
		for(var/k in C.script_vars)
			var_rows.Add(list(list("name" = k, "value" = "[C.script_vars[k]]")))
	var/bp = ""
	if(blueprint_pending && program)
		if(blueprint_cache_rev != program.rev || !length(blueprint_cache))
			blueprint_cache_rev = program.rev
			blueprint_cache = ""
			var/list/payload = list(
				"v" = NPC_PROGRAM_BLUEPRINT_VERSION,
				"name" = program.name,
				"loop" = program.loop_program ? TRUE : FALSE,
				"blocks" = program.blocks,
			)
			var/encoded = "[NPC_PROGRAM_BLUEPRINT_PREFIX][json_encode(payload)]"
			if(length(encoded) <= NPC_PROGRAM_BLUEPRINT_MAX)
				blueprint_cache = encoded
		bp = blueprint_cache
		blueprint_pending = FALSE
	return list(
		"mode" = mode,
		"host_name" = host ? host.name : "SAMMI",
		"program" = list(
			"name" = program ? program.name : "Untitled Program",
			"loop_program" = program ? (program.loop_program ? TRUE : FALSE) : TRUE,
			"blocks" = program ? program.blocks : list(),
		),
		"program_rev" = program ? program.rev : 0,
		"blueprint" = bp,
		"status" = status,
		"running" = (C && C.running) ? TRUE : FALSE,
		"paused" = (C && C.paused) ? TRUE : FALSE,
		"anchored" = S ? (S.anchored ? TRUE : FALSE) : FALSE,
		"has_cell" = cell ? TRUE : FALSE,
		"cell_pct" = cell_pct,
		"locked" = S ? (S.locked ? TRUE : FALSE) : FALSE,
		"unsafe" = S ? (S.unsafe ? TRUE : FALSE) : FALSE,
		"held_item" = held ? held.name : "Empty",
		"inserted_id" = id_display,
		"cover_open" = S ? (S.opened ? TRUE : FALSE) : FALSE,
		"active_block_id" = C ? C.active_block_id : null,
		"vars" = var_rows,
		"exec_log" = C ? C.exec_log : list(),
		"last_error" = C ? C.last_error : null,
		"last_notice" = last_notice,
		"last_notice_is_error" = last_notice_is_error,
	)

/datum/sammi_programmer_ui/proc/sync_after_program_change(var/mob/living/silicon/robot/mommi/sammi/programmable/S)
	if(mode == NPC_PROGRAM_MODE_DISK)
		var/obj/item/weapon/disk/sammi_program/D = host
		if(istype(D))
			D.update_label()
	else if(S && S.controller)
		S.controller.program = program
		S.controller.reset_execution()

/datum/sammi_programmer_ui/proc/note_program_saved(var/mob/user, var/list/res)
	var/where = host ? host.name : "SAMMI"
	var/has_unsafe = res["has_unsafe"]
	var/count = res["count"]
	log_game("[NPC_TRACE_PREFIX] [user ? key_name(user) : "unknown"] saved program '[program.name]' ([count] blocks, unsafe=[has_unsafe ? "yes" : "no"]) to [where].")
	if(has_unsafe && world.time >= last_unsafe_warn_time + NPC_PROGRAM_WARN_COOLDOWN)
		last_unsafe_warn_time = world.time
		message_admins("[NPC_TRACE_PREFIX] [user ? key_name_admin(user) : "unknown"] saved script with mob-targeting blocks ('[program.name]') to [where].")

/datum/sammi_programmer_ui/ui_act(action, list/params, datum/tgui/ui, datum/ui_state/state)
	. = ..()
	if(.)
		return
	if(!islist(params))
		params = list()
	var/mob/user = ui ? ui.user : usr
	var/mob/living/silicon/robot/mommi/sammi/programmable/S = get_sammi()
	if(S && S.locked)
		set_notice("Unlock the SAMMI interface with an ID card first.", TRUE)
		return TRUE
	if(!program)
		set_notice("No program buffer available.", TRUE)
		return TRUE
	var/client/user_client = user ? user.client : null
	var/ic_muted = (user_client && (user_client.prefs.muted & MUTE_IC)) ? TRUE : FALSE
	switch(action)
		if("save_program")
			if(world.time < last_save_time + NPC_PROGRAM_SAVE_COOLDOWN)
				set_notice("Please wait before saving again.", TRUE)
				return TRUE
			if(ic_muted)
				set_notice("An IC-muted operator cannot save routines.", TRUE)
				return TRUE
			var/list/res = program.apply_validated(params["name"], params["loop_program"], params["blocks"], user ? user.ckey : null)
			if(!res["ok"])
				set_notice(res["error"], TRUE)
				return TRUE
			last_save_time = world.time
			blueprint_pending = TRUE
			sync_after_program_change(S)
			note_program_saved(user, res)
			set_notice("Saved '[program.name]' ([res["count"]] blocks).", FALSE)
			return TRUE
		if("import_blueprint")
			if(world.time < last_save_time + NPC_PROGRAM_SAVE_COOLDOWN)
				set_notice("Please wait before importing again.", TRUE)
				return TRUE
			if(ic_muted)
				set_notice("An IC-muted operator cannot save routines.", TRUE)
				return TRUE
			var/code_text = params["blueprint"]
			if(!istext(code_text))
				set_notice("Program code is empty.", TRUE)
				return TRUE
			code_text = trim(code_text)
			if(length(code_text) > NPC_PROGRAM_BLUEPRINT_MAX)
				set_notice("Program code exceeds memory limit.", TRUE)
				return TRUE
			var/prefix_len = length(NPC_PROGRAM_BLUEPRINT_PREFIX)
			if(copytext(code_text, 1, prefix_len + 1) != NPC_PROGRAM_BLUEPRINT_PREFIX)
				set_notice("Program code must start with [NPC_PROGRAM_BLUEPRINT_PREFIX]", TRUE)
				return TRUE
			var/list/decoded = null
			try
				decoded = json_decode(copytext(code_text, prefix_len + 1))
			catch()
				set_notice("Program transfer code is corrupted.", TRUE)
				return TRUE
			if(!islist(decoded) || decoded["v"] != NPC_PROGRAM_BLUEPRINT_VERSION || !islist(decoded["blocks"]))
				set_notice("Unsupported or corrupted program code.", TRUE)
				return TRUE
			var/list/res = program.apply_validated(decoded["name"], decoded["loop"], decoded["blocks"], user ? user.ckey : null)
			if(!res["ok"])
				set_notice(res["error"], TRUE)
				return TRUE
			last_save_time = world.time
			blueprint_pending = TRUE
			sync_after_program_change(S)
			note_program_saved(user, res)
			set_notice("Imported routine '[program.name]' ([res["count"]] blocks).", FALSE)
			return TRUE
		if("load_preset")
			if(world.time < last_save_time + NPC_PROGRAM_SAVE_COOLDOWN)
				set_notice("Please wait before loading presets.", TRUE)
				return TRUE
			if(ic_muted)
				set_notice("An IC-muted operator cannot save routines.", TRUE)
				return TRUE
			var/pid = params["preset_id"]
			for(var/list/preset in npc_program_starter_presets())
				if(preset["id"] == pid)
					var/list/res = program.apply_validated(preset["name"], preset["loop"], preset["blocks"], user ? user.ckey : "preset")
					if(!res["ok"])
						set_notice(res["error"], TRUE)
						return TRUE
					last_save_time = world.time
					blueprint_pending = TRUE
					sync_after_program_change(S)
					set_notice("Loaded preset '[program.name]'.", FALSE)
					return TRUE
			set_notice("Preset not found.", TRUE)
			return TRUE
		if("export_blueprint")
			blueprint_pending = TRUE
			return TRUE
		if("eject_id")
			if(!S)
				set_notice("Insert this disk into a programmable SAMMI to manage its access port.", TRUE)
				return TRUE
			if(!S.opened)
				set_notice("Open the SAMMI's cover before ejecting the ID card.", TRUE)
				return TRUE
			if(!user || !S.Adjacent(user))
				set_notice("You are too far away from the access port.", TRUE)
				return TRUE
			if(!S.inserted_id)
				set_notice("No ID card is slotted.", TRUE)
				return TRUE
			var/obj/item/weapon/card/id/ejected = S.inserted_id
			S.inserted_id = null
			S.add_fingerprint(user)
			if(!user.put_in_hands(ejected))
				ejected.forceMove(get_turf(S))
			user.visible_message("<span class='notice'>[user] ejects \the [ejected] from \the [S]'s access port.</span>", "<span class='notice'>You eject \the [ejected] from \the [S]'s access port.</span>")
			set_notice("Ejected [ejected] from the access port.", FALSE)
			return TRUE
	if(!S)
		set_notice("Insert this disk into a programmable SAMMI to run it.", TRUE)
		return TRUE
	if(S.controller && S.controller.halted && S.stat != DEAD && !S.client)
		QDEL_NULL(S.controller)
	if(!S.controller)
		if(S.stat == DEAD)
			set_notice("The SAMMI chassis is destroyed.", TRUE)
			return TRUE
		if(!S.sammi_program)
			S.sammi_program = new /datum/npc_program()
		S.controller = new /datum/sammi_controller(S)
	var/datum/sammi_controller/C = S.controller
	if((action == "run" || action == "step") && ("blocks" in params))
		if(world.time < last_save_time + NPC_PROGRAM_SAVE_COOLDOWN)
			set_notice("Please wait before saving again.", TRUE)
			return TRUE
		if(ic_muted)
			set_notice("An IC-muted operator cannot save routines.", TRUE)
			return TRUE
		var/list/dres = program.apply_validated(params["name"], params["loop_program"], params["blocks"], user ? user.ckey : null)
		if(!dres["ok"])
			set_notice(dres["error"], TRUE)
			return TRUE
		last_save_time = world.time
		blueprint_pending = TRUE
		sync_after_program_change(S)
		note_program_saved(user, dres)
	if(C.halted && action != "clear_log" && action != "reset_vars")
		set_notice("The autonomous controller is offline.", TRUE)
		return TRUE
	C.program = program
	switch(action)
		if("run")
			if(!S.anchored || !isturf(S.loc))
				set_notice("Anchor the SAMMI to the floor before running a program.", TRUE)
				return TRUE
			var/obj/item/weapon/cell/run_cell = S.get_cell()
			if(!run_cell || run_cell.charge <= 0)
				set_notice("Install a charged power cell before running a program.", TRUE)
				return TRUE
			if(!program || !length(program.blocks))
				C.fail("Program has no blocks.")
				set_notice(C.last_error, TRUE)
				return TRUE
			C.pending_signals.Cut()
			C.running = TRUE
			C.reset_execution()
			C.set_paused(FALSE)
			C.log_line("Started '[program.name]'")
			if(user)
				log_game("[NPC_TRACE_PREFIX] [key_name(user)] started SAMMI program '[program.name]' on [S.name] at ([S.x],[S.y],[S.z]).")
			set_notice("Running '[program.name]'.", FALSE)
			return TRUE
		if("stop")
			C.stop_program(null)
			set_notice("Program stopped.", FALSE)
			return TRUE
		if("pause")
			C.set_paused(TRUE)
			set_notice("Program paused.", FALSE)
			return TRUE
		if("resume")
			C.set_paused(FALSE)
			set_notice("Program resumed.", FALSE)
			return TRUE
		if("step")
			if(!S.anchored || !isturf(S.loc))
				set_notice("Anchor the SAMMI to the floor before stepping.", TRUE)
				return TRUE
			var/obj/item/weapon/cell/step_cell = S.get_cell()
			if(!step_cell || step_cell.charge <= 0)
				set_notice("Install a charged power cell before stepping.", TRUE)
				return TRUE
			if(C.running && !C.paused)
				set_notice("Stop or pause the program before stepping.", TRUE)
				return TRUE
			if(C.busy)
				set_notice("The unit is busy with its previous action.", TRUE)
				return TRUE
			if(S.attack_delayer.blocked())
				set_notice("The unit is between actions.", TRUE)
				return TRUE
			if(world.time < C.last_step_time + NPC_PROGRAM_STEP_COOLDOWN)
				set_notice("The step control is still cycling.", TRUE)
				return TRUE
			if(!program || !length(program.blocks))
				set_notice("Program has no blocks.", TRUE)
				return TRUE
			if(!C.spend_cell_power(NPC_PROGRAM_TICK_POWER))
				set_notice(C.last_error, TRUE)
				return TRUE
			C.last_step_time = world.time
			if(!length(C.frame_stack))
				C.reset_execution()
			C.last_error = null
			C.run_tick(1, TRUE)
			if(C.last_error)
				set_notice(C.last_error, TRUE)
			else
				set_notice("Executed [C.last_op ? C.last_op : "step"].", FALSE)
			return TRUE
		if("reset_vars")
			C.script_vars = list()
			set_notice("Cleared memory registers.", FALSE)
			return TRUE
		if("clear_log")
			C.exec_log = list()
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
		to_chat(user, "<span class='notice'>Stored routine: '[program.name]'.</span>")
	else
		to_chat(user, "<span class='notice'>It is blank.</span>")
