/datum/npc_borg_job/sammi_program
	job_id = "sammi_program"
	job_name = "Programmable SAMMI"
	var/datum/npc_program/program = null
	var/list/frame_stack = list()
	var/list/script_vars = list()
	var/list/exec_log = list()
	var/list/subscribed_freqs = list()
	var/list/pending_signals = list()
	var/active_block_id = null
	var/wait_ticks = 0
	var/running = FALSE
	var/last_error = null
	var/last_unsafe_warn_time = -NPC_PROGRAM_WARN_COOLDOWN

/datum/npc_borg_job/sammi_program/New(var/datum/npc_borg_brain/new_brain)
	..()
	if(body)
		var/mob/living/silicon/robot/mommi/sammi/programmable/S = body
		if(istype(S))
			program = S.sammi_program

/datum/npc_borg_job/sammi_program/Destroy()
	running = FALSE
	sync_signal_listeners()
	program = null
	frame_stack = null
	script_vars = null
	exec_log = null
	subscribed_freqs = null
	pending_signals = null
	return ..()

/datum/npc_borg_job/sammi_program/can_run_here()
	return body && body.anchored && isturf(body.loc) && body.get_cell() && running

/datum/npc_borg_job/sammi_program/is_active()
	return running

/datum/npc_borg_job/sammi_program/allow_unsafe_actions()
	var/mob/living/silicon/robot/mommi/sammi/programmable/S = body
	return istype(S) && S.unsafe ? TRUE : FALSE

/datum/npc_borg_job/sammi_program/on_brain_state_changed()
	if(brain && brain.halted && (running || length(subscribed_freqs)))
		running = FALSE
		sync_signal_listeners()
	if(brain && SSnpc_units)
		SSnpc_units.sync_unit(brain)
	var/mob/living/silicon/robot/mommi/sammi/programmable/S = body
	if(istype(S) && !S.gcDestroyed)
		S.sync_online_icon()

/datum/npc_borg_job/sammi_program/proc/log_line(var/text)
	if(!istext(text) || !length(text))
		return
	exec_log.Add("[time2text(world.time, "mm:ss")] [text]")
	if(length(exec_log) > NPC_PROGRAM_MAX_LOG)
		exec_log.Cut(1, length(exec_log) - NPC_PROGRAM_MAX_LOG + 1)

/datum/npc_borg_job/sammi_program/proc/interpolate(var/text)
	if(!istext(text) || !length(text))
		return ""
	// Single-pass scan prevents chained {var} expansion and enforces NPC_PROGRAM_MAX_STR.
	var/list/parts = list()
	var/out_len = 0
	var/pos = 1
	var/tlen = length(text)
	while(pos <= tlen && out_len < NPC_PROGRAM_MAX_STR)
		var/open = findtext(text, "{", pos)
		if(!open)
			parts.Add(copytext(text, pos, min(tlen + 1, pos + (NPC_PROGRAM_MAX_STR - out_len))))
			break
		if(open > pos)
			var/chunk = copytext(text, pos, min(open, pos + (NPC_PROGRAM_MAX_STR - out_len)))
			parts.Add(chunk)
			out_len += length(chunk)
			if(out_len >= NPC_PROGRAM_MAX_STR)
				break
		var/close = findtext(text, "}", open + 1, min(tlen + 1, open + NPC_PROGRAM_MAX_NAME + 2))
		var/key = close ? copytext(text, open + 1, close) : null
		if(key && (key in script_vars))
			var/val = copytext("[script_vars[key]]", 1, (NPC_PROGRAM_MAX_STR - out_len) + 1)
			parts.Add(val)
			out_len += length(val)
			pos = close + 1
		else
			parts.Add("{")
			out_len++
			pos = open + 1
	return copytext(jointext(parts, ""), 1, NPC_PROGRAM_MAX_STR + 1)

/datum/npc_borg_job/sammi_program/proc/set_var_value(var/key, var/value)
	if(!istext(key) || !length(key))
		return
	if(!(key in script_vars) && length(script_vars) >= NPC_PROGRAM_MAX_VARS)
		return
	script_vars[key] = value

/datum/npc_borg_job/sammi_program/proc/resolve_dir_turf(var/dir_key)
	var/turf/here = get_turf(body)
	if(!here)
		return null
	var/list/dirs = npc_program_dir_map()
	var/d = dirs[dir_key]
	return d ? get_step(here, d) : here

/datum/npc_borg_job/sammi_program/proc/find_target_in_turf(var/turf/T, var/kind, var/match_text)
	if(!T)
		return null
	var/needle = istext(match_text) ? match_text : ""
	var/has_needle = length(needle) ? TRUE : FALSE
	var/atom/movable/fallback = null
	for(var/atom/movable/A in T)
		if(A == body || A.gcDestroyed || istype(A, /obj/effect) || istype(A, /obj/abstract))
			continue
		if(A.invisibility > body.see_invisible)
			continue
		if(kind == "item" && !isitem(A))
			continue
		if(kind == "obj" && !isobj(A))
			continue
		if(kind == "mob" && !ismob(A))
			continue
		if(kind == null && A.anchored)
			continue
		if(has_needle && !findtext(A.name, needle))
			continue
		if(kind == "obj" && !istype(A, /obj/machinery) && !istype(A, /obj/structure))
			if(!fallback)
				fallback = A
			continue
		return A
	return fallback

/datum/npc_borg_job/sammi_program/proc/eval_condition(var/list/cond)
	if(!islist(cond))
		return FALSE
	switch(cond["type"])
		if("holding_any")
			return body.get_active_hand() ? TRUE : FALSE
		if("holding_match")
			var/obj/item/held = body.get_active_hand()
			if(!held)
				return FALSE
			var/needle = cond["match"]
			return !length(needle) || findtext(held.name, needle) ? TRUE : FALSE
		if("item_in_dir")
			return find_target_in_turf(resolve_dir_turf(cond["dir"]), "item", cond["match"]) ? TRUE : FALSE
		if("obj_in_dir")
			return find_target_in_turf(resolve_dir_turf(cond["dir"]), "obj", cond["match"]) ? TRUE : FALSE
		if("mob_in_dir")
			return find_target_in_turf(resolve_dir_turf(cond["dir"]), "mob", cond["match"]) ? TRUE : FALSE
		if("var_cmp")
			var/lhs = script_vars[cond["var"]]
			var/rhs = cond["value"]
			var/lnum = isnum(lhs) ? lhs : text2num("[lhs]")
			var/rnum = isnum(rhs) ? rhs : text2num("[rhs]")
			var/numeric = (!isnull(lnum) && !isnull(rnum))
			switch(cond["cmp"])
				if("==")
					return numeric ? (lnum == rnum) : ("[lhs]" == "[rhs]")
				if("!=")
					return numeric ? (lnum != rnum) : ("[lhs]" != "[rhs]")
				if("<")
					return numeric && (lnum < rnum)
				if("<=")
					return numeric && (lnum <= rnum)
				if(">")
					return numeric && (lnum > rnum)
				if(">=")
					return numeric && (lnum >= rnum)
		if("cell_above")
			var/obj/item/weapon/cell/C = body.get_cell()
			if(!C || !C.maxcharge)
				return FALSE
			return ((C.charge / C.maxcharge) * NPC_PERCENT) >= cond["value"]
		if("signal_received")
			var/key = "[cond["freq"]]:[cond["code"]]"
			if(pending_signals[key])
				pending_signals.Remove(key)
				return TRUE
			return FALSE
		if("is_unsafe")
			return allow_unsafe_actions()
	return FALSE

/datum/npc_borg_job/sammi_program/proc/sync_signal_listeners()
	var/mob/living/silicon/robot/mommi/sammi/programmable/S = body
	var/obj/core = istype(S) ? S.automaton_core : null
	var/list/desired = (running && core && !core.gcDestroyed && program && islist(program.signal_freqs)) ? program.signal_freqs : list()
	if(radio_controller && core)
		for(var/f in subscribed_freqs)
			if(!(f in desired))
				radio_controller.remove_object(core, f)
		for(var/f in desired)
			if(!(f in subscribed_freqs))
				radio_controller.add_object(core, f, RADIO_CHAT)
	subscribed_freqs = desired.Copy()
	if(!running && islist(pending_signals))
		pending_signals.Cut()

/datum/npc_borg_job/sammi_program/proc/on_radio_signal(var/freq, var/code)
	if(!running || !can_run_here() || (brain && (brain.paused || brain.halted)))
		return
	if(!(freq in subscribed_freqs) || !(code in NPC_PROGRAM_MIN_CODE to NPC_PROGRAM_MAX_CODE))
		return
	var/key = "[freq]:[code]"
	if(!(key in pending_signals) && length(pending_signals) >= NPC_PROGRAM_MAX_SIGNALS)
		pending_signals.Cut(1, 2)
	pending_signals[key] = TRUE

/datum/npc_borg_job/sammi_program/proc/reset_execution()
	frame_stack = list()
	wait_ticks = 0
	if(brain)
		brain.next_run_time = 0
	active_block_id = null
	last_error = null
	if(program && length(program.blocks))
		frame_stack.Add(list(list("blocks" = program.blocks, "idx" = 1, "remaining" = 1, "kind" = "seq", "cond" = null)))
	sync_signal_listeners()

/datum/npc_borg_job/sammi_program/proc/start_program(var/mob/user = null)
	if(!program || !length(program.blocks))
		last_error = "Program has no blocks."
		return FALSE
	pending_signals.Cut()
	reset_execution()
	running = TRUE
	sync_signal_listeners()
	if(brain)
		brain.set_paused(FALSE)
	log_line("Started '[program.name]'")
	if(user)
		log_game("[NPC_TRACE_PREFIX] [key_name(user)] started SAMMI program '[program.name]' on [body.name] at ([body.x],[body.y],[body.z]).")
	on_brain_state_changed()
	return TRUE

/datum/npc_borg_job/sammi_program/proc/stop_program(var/reason = null)
	running = FALSE
	sync_signal_listeners()
	active_block_id = null
	wait_ticks = 0
	if(brain)
		brain.next_run_time = 0
	frame_stack = list()
	if(reason)
		last_error = reason
		log_line("Stopped: [reason]")
	on_brain_state_changed()

/datum/npc_borg_job/sammi_program/proc/step_once()
	if(!program || !length(program.blocks))
		last_error = "Program has no blocks."
		return FALSE
	if(!length(frame_stack))
		reset_execution()
	var/prev_running = running
	running = TRUE
	run_tick(1)
	running = prev_running
	return TRUE

/datum/npc_borg_job/sammi_program/proc/note_unsafe_action(var/atom/target, var/op)
	if(world.time >= last_unsafe_warn_time + NPC_PROGRAM_WARN_COOLDOWN)
		last_unsafe_warn_time = world.time
		message_admins("[NPC_TRACE_PREFIX] unlocked SAMMI [body.name] executed '[op]' on [target] at ([body.x],[body.y],[body.z]).")
	if(ismob(target))
		var/mob/M = target
		M.attack_log += text("\[[time_stamp()]\] <font color='orange'>[body.name] (script '[program ? program.name : "?"]') ran [op]</font>")
		log_attack("[body.name] (script '[program ? program.name : "?"]') ran [op] on [key_name(M)]")

var/global/list/sammi_action_ops_cache = null

/datum/npc_borg_job/sammi_program/work()
	if(!can_run_here())
		return
	var/obj/item/weapon/cell/C = body.get_cell()
	if(!C || !C.use(NPC_PROGRAM_TICK_POWER))
		stop_program("Power cell depleted.")
		return
	run_tick(NPC_PROGRAM_STEPS_PER_TICK)

/datum/npc_borg_job/sammi_program/proc/run_tick(var/max_steps)
	if(!program || !brain || !brain.actor)
		stop_program("No program loaded.")
		return
	if(wait_ticks > 0)
		wait_ticks--
		return
	var/steps = 0
	while(steps < max_steps && running)
		if(!length(frame_stack))
			if(program.loop_program && length(program.blocks))
				reset_execution()
			else
				stop_program(null)
				log_line("Completed.")
			return
		var/list/frame = frame_stack[length(frame_stack)]
		var/list/flist = frame["blocks"]
		var/idx = frame["idx"]
		if(!islist(flist) || idx > length(flist))
			steps++
			if(frame["kind"] == "repeat" && frame["remaining"] > 1)
				frame["remaining"]--
				frame["idx"] = 1
				continue
			if(frame["kind"] == "while" && eval_condition(frame["cond"]))
				frame["idx"] = 1
				continue
			frame_stack.len--
			continue
		var/list/blk = flist[idx]
		frame["idx"] = idx + 1
		active_block_id = blk["id"]
		steps++
		var/yielded = execute_block(blk)
		if(yielded)
			return

/datum/npc_borg_job/sammi_program/proc/execute_block(var/list/blk)
	var/op = blk["op"]
	var/list/p = blk["params"]
	var/datum/npc_actor/A = brain.actor
	var/unsafe_ok = allow_unsafe_actions()
	if(!sammi_action_ops_cache)
		sammi_action_ops_cache = list("say", "send_signal", "equip_tool", "pickup", "drop", "pull", "use_in_hand", "use_on_obj", "use_on_turf", "interact_obj", "use_on_mob", "interact_mob")
	if(op in sammi_action_ops_cache)
		var/obj/item/weapon/cell/C = body.get_cell()
		if(!C || !C.use(NPC_PROGRAM_ACTION_POWER))
			stop_program("Power cell depleted.")
			return TRUE
	switch(op)
		if("wait")
			var/ticks = max(0, p["ticks"] - 1)
			if(brain)
				wait_ticks = 0
				if(ticks > 0)
					brain.next_run_time = world.time + (ticks * NPC_THINK_WAIT)
			else
				wait_ticks = ticks
			return TRUE
		if("stop")
			stop_program(null)
			log_line("Stopped by block.")
			return TRUE
		if("restart")
			reset_execution()
			return TRUE
		if("if")
			if(eval_condition(blk["cond"]) && length(blk["children"]))
				frame_stack.Add(list(list("blocks" = blk["children"], "idx" = 1, "remaining" = 1, "kind" = "seq", "cond" = null)))
			return FALSE
		if("if_else")
			var/list/branch = eval_condition(blk["cond"]) ? blk["children"] : blk["else_children"]
			if(length(branch))
				frame_stack.Add(list(list("blocks" = branch, "idx" = 1, "remaining" = 1, "kind" = "seq", "cond" = null)))
			return FALSE
		if("repeat")
			if(length(blk["children"]) && p["count"] > 0)
				frame_stack.Add(list(list("blocks" = blk["children"], "idx" = 1, "remaining" = p["count"], "kind" = "repeat", "cond" = null)))
			return FALSE
		if("while")
			if(length(blk["children"]) && eval_condition(blk["cond"]))
				frame_stack.Add(list(list("blocks" = blk["children"], "idx" = 1, "remaining" = 1, "kind" = "while", "cond" = blk["cond"])))
			return FALSE
		if("set_var")
			set_var_value(p["var"], p["value"])
			return FALSE
		if("change_var")
			var/cur = script_vars[p["var"]]
			var/cnum = isnum(cur) ? cur : text2num("[cur]")
			var/dnum = text2num("[p["value"]]")
			set_var_value(p["var"], (isnull(cnum) ? 0 : cnum) + (isnull(dnum) ? 0 : dnum))
			return FALSE
		if("count_items")
			var/turf/T = resolve_dir_turf(p["dir"])
			var/needle = istext(p["match"]) ? p["match"] : ""
			var/cnt = 0
			if(T)
				for(var/obj/item/I in T)
					if(!length(needle) || findtext(I.name, needle))
						cnt++
			set_var_value(p["var"], cnt)
			return TRUE
		if("log")
			log_line(interpolate(p["text"]))
			return FALSE
		if("say")
			var/msg = interpolate(p["text"])
			if(!A.api_say(msg))
				last_error = A.last_error
			return TRUE
		if("send_signal")
			var/mob/living/silicon/robot/mommi/sammi/programmable/S = body
			var/obj/core = istype(S) ? S.automaton_core : null
			if(!A.api_send_signal(p["freq"], p["code"], core))
				last_error = A.last_error
			return TRUE
		if("face")
			var/list/dirs = npc_program_dir_map()
			var/d = dirs[p["dir"]]
			if(d)
				A.api_face(d)
			return TRUE
		if("equip_tool")
			var/list/tools = npc_program_tool_map()
			if(!A.api_equip_tool(tools[p["tool"]]))
				last_error = A.last_error
			return TRUE
		if("pickup")
			var/obj/item/I = find_target_in_turf(resolve_dir_turf(p["dir"]), "item", p["match"])
			if(!I)
				last_error = "No matching item to the [p["dir"]]."
			else if(!A.api_pickup(I))
				last_error = A.last_error
			return TRUE
		if("drop")
			var/turf/T = resolve_dir_turf(p["dir"])
			if(!A.api_drop(T))
				last_error = A.last_error
			return TRUE
		if("pull")
			var/atom/movable/AM = find_target_in_turf(resolve_dir_turf(p["dir"]), null, p["match"])
			if(!AM)
				last_error = "No matching target to the [p["dir"]]."
			else if(ismob(AM) && !unsafe_ok)
				stop_program("Safety protocols prohibit pulling living subjects.")
			else if(!A.api_pull(AM, unsafe_ok))
				last_error = A.last_error
			else if(ismob(AM))
				note_unsafe_action(AM, op)
			return TRUE
		if("release")
			A.api_release()
			return TRUE
		if("use_in_hand")
			if(!A.api_use_in_hand())
				last_error = A.last_error
			return TRUE
		if("use_on_obj")
			var/obj/O = find_target_in_turf(resolve_dir_turf(p["dir"]), "obj", p["match"])
			if(!O)
				last_error = "No matching object to the [p["dir"]]."
			else if(!A.api_use_on(O, unsafe_ok))
				last_error = A.last_error
			return TRUE
		if("use_on_turf")
			var/turf/T = resolve_dir_turf(p["dir"])
			if(!A.api_use_on(T, unsafe_ok))
				last_error = A.last_error
			return TRUE
		if("interact_obj")
			var/obj/O = find_target_in_turf(resolve_dir_turf(p["dir"]), "obj", p["match"])
			if(!O)
				last_error = "No matching object to the [p["dir"]]."
			else if(!A.api_interact(O, unsafe_ok))
				last_error = A.last_error
			return TRUE
		if("set_zone")
			if(!unsafe_ok)
				stop_program("Safety protocols prohibit targeting living subjects.")
				return TRUE
			if(!A.api_set_zone(p["zone"]))
				last_error = A.last_error
			return FALSE
		if("use_on_mob")
			if(!unsafe_ok)
				stop_program("Safety protocols prohibit targeting living subjects.")
				return TRUE
			var/mob/M = find_target_in_turf(resolve_dir_turf(p["dir"]), "mob", p["match"])
			if(!M)
				last_error = "No matching subject to the [p["dir"]]."
			else if(!A.api_use_on(M, TRUE))
				last_error = A.last_error
			else
				note_unsafe_action(M, op)
			return TRUE
		if("interact_mob")
			if(!unsafe_ok)
				stop_program("Safety protocols prohibit targeting living subjects.")
				return TRUE
			var/mob/M = find_target_in_turf(resolve_dir_turf(p["dir"]), "mob", p["match"])
			if(!M)
				last_error = "No matching subject to the [p["dir"]]."
			else if(!A.api_interact(M, TRUE))
				last_error = A.last_error
			else
				note_unsafe_action(M, op)
			return TRUE
	return FALSE
