/datum/sammi_programmer_ui
	var/atom/host = null
	var/datum/npc_program/program = null
	var/mode = NPC_PROGRAM_MODE_SAMMI
	var/last_notice = null
	var/last_notice_is_error = FALSE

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
	var/mob/living/silicon/robot/mommi/sammi/S = host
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
	var/mob/living/silicon/robot/mommi/sammi/S = get_sammi()
	var/datum/npc_borg_job/sammi_program/J = (S && S.npc_brain && istype(S.npc_brain.job, /datum/npc_borg_job/sammi_program)) ? S.npc_brain.job : null
	var/status = NPC_PROGRAM_STATUS_IDLE
	if(S)
		if(S.key)
			status = NPC_PROGRAM_STATUS_OFFLINE
		else if(!S.anchored || !S.get_cell())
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
		"blueprint" = bp ? bp : "",
		"status" = status,
		"running" = (J && J.running) ? TRUE : FALSE,
		"paused" = (S && S.npc_brain && S.npc_brain.paused) ? TRUE : FALSE,
		"anchored" = S ? (S.anchored ? TRUE : FALSE) : FALSE,
		"has_cell" = C ? TRUE : FALSE,
		"cell_pct" = cell_pct,
		"locked" = S ? (S.locked ? TRUE : FALSE) : FALSE,
		"unsafe" = S ? (S.unsafe ? TRUE : FALSE) : FALSE,
		"ghost_controlled" = S ? (S.key ? TRUE : FALSE) : FALSE,
		"held_item" = held ? held.name : "Empty",
		"active_block_id" = J ? J.active_block_id : null,
		"vars" = var_rows,
		"exec_log" = J ? J.exec_log : list(),
		"last_error" = J ? J.last_error : null,
		"last_notice" = last_notice,
		"last_notice_is_error" = last_notice_is_error,
	)

/datum/sammi_programmer_ui/proc/note_program_saved(var/mob/user, var/has_unsafe)
	var/where = host ? host.name : "SAMMI"
	log_game("[NPC_TRACE_PREFIX] [user ? key_name(user) : "unknown"] saved program '[program.name]' ([length(program.blocks)] root blocks, unsafe=[has_unsafe ? "yes" : "no"]) to [where].")
	if(has_unsafe)
		message_admins("[NPC_TRACE_PREFIX] [user ? key_name_admin(user) : "unknown"] saved script with mob-targeting blocks ('[program.name]') to [where].")

/datum/sammi_programmer_ui/ui_act(action, list/params, datum/tgui/ui, datum/ui_state/state)
	. = ..()
	if(.)
		return
	var/mob/user = ui ? ui.user : usr
	var/mob/living/silicon/robot/mommi/sammi/S = get_sammi()
	if(S && S.locked)
		set_notice("Unlock the SAMMI interface with an ID card first.", TRUE)
		return TRUE
	if(!program)
		set_notice("No program buffer available.", TRUE)
		return TRUE
	switch(action)
		if("save_program")
			var/list/res = program.apply_validated(params["name"], params["loop_program"], params["blocks"], user ? user.ckey : null)
			if(!res["ok"])
				set_notice(res["error"], TRUE)
				return TRUE
			if(mode == NPC_PROGRAM_MODE_DISK)
				var/obj/item/weapon/disk/sammi_program/D = host
				if(istype(D))
					D.update_label()
			else if(S && S.npc_brain && istype(S.npc_brain.job, /datum/npc_borg_job/sammi_program))
				var/datum/npc_borg_job/sammi_program/J = S.npc_brain.job
				J.program = program
				J.reset_execution()
			note_program_saved(user, res["has_unsafe"])
			set_notice("Saved '[program.name]' ([res["count"]] steps).", FALSE)
			return TRUE
		if("import_blueprint")
			var/list/res = program.from_blueprint(params["blueprint"], user ? user.ckey : null)
			if(!res["ok"])
				set_notice(res["error"], TRUE)
				return TRUE
			if(mode == NPC_PROGRAM_MODE_DISK)
				var/obj/item/weapon/disk/sammi_program/D = host
				if(istype(D))
					D.update_label()
			else if(S && S.npc_brain && istype(S.npc_brain.job, /datum/npc_borg_job/sammi_program))
				var/datum/npc_borg_job/sammi_program/J = S.npc_brain.job
				J.program = program
				J.reset_execution()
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
					set_notice("Loaded preset '[program.name]'.", FALSE)
					return TRUE
			set_notice("Preset not found.", TRUE)
			return TRUE
	if(!S)
		set_notice("Insert this disk into a SAMMI to run it.", TRUE)
		return TRUE
	if(S.key)
		set_notice("A remote mind-cluster operator is currently linked to this SAMMI.", TRUE)
		return TRUE
	if(action == "recruit_ghost")
		S.ping()
		set_notice("Pinging the transient mind-cluster network for a remote operator.", FALSE)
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
	desc = "A removable data disk for storing and transferring SAMMI automation routines. Use in hand to edit, or tap on an unlocked SAMMI to load or save."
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
