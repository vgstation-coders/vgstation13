/datum/npc_controller/sammi
	var/halted = FALSE
	var/paused = FALSE
	var/running = FALSE
	var/busy = FALSE
	var/last_step_time = -NPC_PROGRAM_STEP_COOLDOWN
	var/datum/npc_program/program = null
	var/list/frame_stack = list()
	var/list/script_vars = list()
	var/list/exec_log = list()
	var/list/subscribed_freqs = list()
	var/list/pending_signals = list()
	var/active_block_id = null
	var/last_op = null
	var/last_error = null
	var/last_logged_error = null
	var/last_unsafe_warn_time = -NPC_PROGRAM_WARN_COOLDOWN
	var/last_say_time = -NPC_PROGRAM_SAY_COOLDOWN
	var/last_signal_time = -NPC_PROGRAM_SIGNAL_COOLDOWN

/datum/npc_controller/sammi/New(var/mob/living/silicon/robot/mommi/sammi/programmable/new_body)
	if(new_body)
		program = new_body.sammi_program
		new_body.register_event(/event/living_login, src, nameof(src::on_login()))
		new_body.register_event(/event/death, src, nameof(src::on_death()))
	..(new_body)

/datum/npc_controller/sammi/Destroy()
	if(body && !body.gcDestroyed)
		halt("controller deleted")
	program = null
	body = null
	frame_stack = null
	script_vars = null
	exec_log = null
	subscribed_freqs = null
	pending_signals = null
	return ..()

/datum/npc_controller/sammi/is_schedulable()
	return !halted && !paused && running && body && !body.gcDestroyed

/datum/npc_controller/sammi/proc/can_run_here()
	return body && !body.gcDestroyed && body.anchored && isturf(body.loc) && body.get_cell()

/datum/npc_controller/sammi/proc/on_login(mob/user)
	halt("client joined; handing over the shell")

/datum/npc_controller/sammi/proc/on_death(mob/user, body_destroyed)
	halt("chassis destroyed")

/datum/npc_controller/sammi/proc/state_changed()
	if(SSnpc_units)
		SSnpc_units.sync_unit(src)
	if(body && !body.gcDestroyed)
		body.updateicon()

/datum/npc_controller/sammi/proc/halt(var/reason)
	if(halted)
		return
	halted = TRUE
	running = FALSE
	frame_stack = list()
	active_block_id = null
	next_run_time = 0
	sync_signal_listeners()
	if(body && !body.gcDestroyed)
		body.unregister_event(/event/living_login, src, nameof(src::on_login()))
		body.unregister_event(/event/death, src, nameof(src::on_death()))
	state_changed()
	log_game("[NPC_TRACE_PREFIX] [body ? body.name : "?"] stopped: [reason]")

/datum/npc_controller/sammi/proc/set_paused(var/new_paused)
	paused = new_paused ? TRUE : FALSE
	if(!paused)
		next_run_time = 0
	state_changed()

/datum/npc_controller/sammi/tick()
	next_run_time = 0
	var/t0 = REALTIMEOFDAY
	if(!halted)
		if(!body || body.gcDestroyed)
			halt("chassis gone")
		else if(body.client)
			halt("client joined; handing over the shell")
		else if(body.stat == DEAD)
			halt("chassis destroyed")
		else if(!paused && running && can_run_here() && !body.lockdown && !body.incapacitated())
			if(!busy && !body.attack_delayer.blocked())
				if(spend_cell_power(NPC_PROGRAM_TICK_POWER))
					run_tick(NPC_PROGRAM_STEPS_PER_TICK)
	last_think_ms = (REALTIMEOFDAY - t0) * NPC_TICK_TO_MS

/datum/npc_controller/sammi/proc/fail(var/message)
	if(last_logged_error != message)
		log_line("Error: [message]")
		last_logged_error = message
	last_error = message
	return FALSE

/datum/npc_controller/sammi/proc/usable()
	if(!body || body.gcDestroyed)
		return fail("The unit no longer exists.")
	if(halted)
		return fail("The autonomous controller is offline.")
	if(body.client)
		return fail("A remote operator is linked to the unit.")
	if(body.stat == DEAD)
		return fail("The chassis is destroyed.")
	return TRUE

/datum/npc_controller/sammi/proc/can_act()
	if(!usable())
		return FALSE
	if(busy)
		return fail("The unit is still busy.")
	if(body.incapacitated() || body.lockdown)
		return fail("The unit is stunned, restrained or locked down.")
	return TRUE

/datum/npc_controller/sammi/proc/can_click()
	if(!can_act())
		return FALSE
	if(body.attack_delayer.blocked())
		return fail("The unit is between actions.")
	return TRUE

/datum/npc_controller/sammi/proc/spend_cell_power(var/amount)
	var/obj/item/weapon/cell/C = body ? body.get_cell() : null
	if(!C || !C.use(amount))
		stop_program("Power cell depleted.")
		return FALSE
	return TRUE

/datum/npc_controller/sammi/proc/log_line(var/text)
	if(!istext(text) || !length(text))
		return
	exec_log.Add("[worldtime2text()] [text]")
	if(length(exec_log) > NPC_PROGRAM_MAX_LOG)
		exec_log.Cut(1, length(exec_log) - NPC_PROGRAM_MAX_LOG + 1)

/datum/npc_controller/sammi/proc/interpolate(var/text)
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

/datum/npc_controller/sammi/proc/set_var_value(var/key, var/value)
	if(!istext(key) || !length(key))
		return
	if(!(key in script_vars) && length(script_vars) >= NPC_PROGRAM_MAX_VARS)
		return
	script_vars[key] = value

/datum/npc_controller/sammi/proc/resolve_dir_turf(var/dir_key)
	var/turf/here = get_turf(body)
	if(!here)
		return null
	var/list/dirs = npc_program_dir_map()
	var/d = dirs[dir_key]
	return d ? get_step(here, d) : here

/datum/npc_controller/sammi/proc/find_target_in_turf(var/turf/T, var/kind, var/match_text)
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

/datum/npc_controller/sammi/proc/eval_condition(var/list/cond)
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
			var/mob/living/silicon/robot/mommi/sammi/programmable/S = body
			return (S && S.unsafe) ? TRUE : FALSE
	return FALSE

/datum/npc_controller/sammi/proc/sync_signal_listeners()
	var/mob/living/silicon/robot/mommi/sammi/programmable/S = body
	var/obj/core = S ? S.automaton_core : null
	var/list/desired = (running && core && !core.gcDestroyed && program && islist(program.signal_freqs)) ? program.signal_freqs : list()
	if(radio_controller && core && !core.gcDestroyed && islist(subscribed_freqs))
		for(var/f in subscribed_freqs)
			if(!(f in desired))
				radio_controller.remove_object(core, f)
		for(var/f in desired)
			if(!(f in subscribed_freqs))
				radio_controller.add_object(core, f, RADIO_CHAT)
	subscribed_freqs = desired.Copy()
	if(!running && islist(pending_signals))
		pending_signals.Cut()

/datum/npc_controller/sammi/proc/reset_execution()
	frame_stack = list()
	active_block_id = null
	last_op = null
	last_error = null
	last_logged_error = null
	next_run_time = 0
	if(program && length(program.blocks))
		frame_stack.Add(list(list("blocks" = program.blocks, "idx" = 1, "remaining" = 1, "kind" = "seq", "cond" = null)))
	sync_signal_listeners()

/datum/npc_controller/sammi/proc/stop_program(var/reason = null)
	running = FALSE
	paused = FALSE
	active_block_id = null
	next_run_time = 0
	frame_stack = list()
	if(reason)
		last_error = reason
		log_line("Stopped: [reason]")
	sync_signal_listeners()
	state_changed()

/datum/npc_controller/sammi/proc/note_unsafe_action(var/atom/target, var/op)
	var/author = program && program.author ? program.author : "unknown"
	if(world.time >= last_unsafe_warn_time + NPC_PROGRAM_WARN_COOLDOWN)
		last_unsafe_warn_time = world.time
		message_admins("[NPC_TRACE_PREFIX] unlocked SAMMI [body.name] (routine '[program ? program.name : "?"]' by [author]) executed '[op]' on [target] at ([body.x],[body.y],[body.z]).")
	if(ismob(target))
		var/mob/M = target
		M.attack_log += text("\[[time_stamp()]\] <font color='orange'>[body.name] (routine '[program ? program.name : "?"]' by [author]) ran [op]</font>")
		log_attack("[body.name] (routine '[program ? program.name : "?"]' by [author]) ran [op] on [key_name(M)]")

/datum/npc_controller/sammi/proc/run_tick(var/max_steps, var/forced = FALSE)
	if(!program || !body || body.gcDestroyed)
		stop_program("No program loaded.")
		return
	if(busy || body.attack_delayer.blocked())
		return
	if(!forced && !can_run_here())
		return
	var/steps = 0
	while(steps < max_steps && (running || forced))
		if(!length(frame_stack))
			if(program.loop_program && length(program.blocks) && !forced)
				reset_execution()
			else if(running && !forced)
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
		last_op = blk["op"]
		steps++
		var/op = blk["op"]
		var/list/p = blk["params"]
		var/mob/living/silicon/robot/mommi/sammi/programmable/S = body
		var/unsafe_ok = (S && S.unsafe) ? TRUE : FALSE
		last_error = null
		switch(op)
			if("wait")
				var/ticks = p["ticks"]
				ticks-- // the tick that issued the wait counts toward it
				if(ticks > 0)
					next_run_time = world.time + (ticks * NPC_THINK_WAIT)
				return
			if("stop")
				stop_program(null)
				log_line("Stopped by block.")
				return
			if("restart")
				reset_execution()
				return
			if("if")
				if(eval_condition(blk["cond"]) && length(blk["children"]))
					frame_stack.Add(list(list("blocks" = blk["children"], "idx" = 1, "remaining" = 1, "kind" = "seq", "cond" = null)))
				continue
			if("if_else")
				var/list/branch = eval_condition(blk["cond"]) ? blk["children"] : blk["else_children"]
				if(length(branch))
					frame_stack.Add(list(list("blocks" = branch, "idx" = 1, "remaining" = 1, "kind" = "seq", "cond" = null)))
				continue
			if("repeat")
				if(length(blk["children"]) && p["count"] > 0)
					frame_stack.Add(list(list("blocks" = blk["children"], "idx" = 1, "remaining" = p["count"], "kind" = "repeat", "cond" = null)))
				continue
			if("while")
				if(length(blk["children"]) && eval_condition(blk["cond"]))
					frame_stack.Add(list(list("blocks" = blk["children"], "idx" = 1, "remaining" = 1, "kind" = "while", "cond" = blk["cond"])))
				continue
			if("set_var")
				set_var_value(p["var"], p["value"])
				continue
			if("change_var")
				var/cur = script_vars[p["var"]]
				var/cnum = isnum(cur) ? cur : text2num("[cur]")
				var/dnum = text2num("[p["value"]]")
				set_var_value(p["var"], (isnull(cnum) ? 0 : cnum) + (isnull(dnum) ? 0 : dnum))
				continue
			if("count_items")
				var/turf/T = resolve_dir_turf(p["dir"])
				var/needle = istext(p["match"]) ? p["match"] : ""
				var/cnt = 0
				if(T)
					for(var/obj/item/I in T)
						if(!length(needle) || findtext(I.name, needle))
							cnt++
				set_var_value(p["var"], cnt)
				return
			if("log")
				log_line(interpolate(p["text"]))
				continue
			if("face")
				var/d = npc_program_dir_map()[p["dir"]]
				if(d && can_act())
					body.dir = d
				return
			if("set_zone")
				if(!unsafe_ok)
					stop_program("Safety protocols prohibit targeting living subjects.")
					return
				if(usable())
					if(!body.zone_sel)
						body.zone_sel = new /obj/abstract/screen/zone_sel(null)
					body.zone_sel.selecting = p["zone"]
				continue
			if("say")
				if(!can_act())
					return
				var/msg = interpolate(p["text"])
				if(body.get_message_mode(msg))
					fail("The speech synthesizer only speaks aloud.")
					return
				if(!length(msg))
					fail("Nothing to say.")
					return
				if(world.time < last_say_time + NPC_PROGRAM_SAY_COOLDOWN)
					fail("Speech synthesizer is still warming up.")
					return
				if(program && program.author)
					var/client/author_client = directory[program.author]
					if(author_client && (author_client.prefs.muted & MUTE_IC))
						fail("The routine's author is IC-muted.")
						return
				last_say_time = world.time
				if(!spend_cell_power(NPC_PROGRAM_ACTION_POWER))
					return
				perform_async(op, null, null, msg)
				return
			if("send_signal")
				if(!can_act())
					return
				if(world.time < last_signal_time + NPC_PROGRAM_SIGNAL_COOLDOWN)
					fail("Radio transceiver is still recharging.")
					return
				var/obj/item/held_sig = body.get_active_hand()
				if(!issignaler(held_sig))
					fail("No remote signaling device held.")
					return
				var/obj/item/device/assembly/signaler/remote = held_sig
				if(!radio_controller)
					fail("Radio controller is unavailable.")
					return
				if(!(p["freq"] in MINIMUM_FREQUENCY to MAXIMUM_FREQUENCY) || !(p["code"] in NPC_PROGRAM_MIN_CODE to NPC_PROGRAM_MAX_CODE))
					fail("Invalid radio signal parameters.")
					return
				last_signal_time = world.time
				if(!spend_cell_power(NPC_PROGRAM_ACTION_POWER))
					return
				perform_async(op, null, remote, list(p["freq"], p["code"]))
				return
			if("equip_tool")
				if(!can_act())
					return
				var/tool_type = npc_program_tool_map()[p["tool"]]
				var/obj/item/found = null
				if(tool_type)
					if(!body.module)
						fail("No module installed.")
						return
					found = locate(tool_type) in body.module.modules
					if(!found)
						fail("Module lacks the requested tool.")
						return
					if(body.get_active_hand() == found)
						return
				if(!spend_cell_power(NPC_PROGRAM_ACTION_POWER))
					return
				perform_async(op, null, found, null)
				return
			if("pickup")
				if(!can_click())
					return
				var/obj/item/I = find_target_in_turf(resolve_dir_turf(p["dir"]), "item", p["match"])
				if(!I)
					fail("No matching item to the [p["dir"]].")
					return
				if(I.anchored)
					fail("[I] is anchored.")
					return
				if(!I.Adjacent(body, MAX_ITEM_DEPTH))
					fail("[I] is out of reach.")
					return
				if(body.get_active_hand() == I)
					return
				body.face_atom(I)
				if(body.get_active_hand())
					body.uneq_active()
				if(body.get_active_hand())
					fail("Hand is full.")
					return
				if(!spend_cell_power(NPC_PROGRAM_ACTION_POWER))
					return
				perform_async(op, I, null, null)
				return
			if("drop")
				if(!can_act())
					return
				var/obj/item/held = body.get_active_hand()
				if(!held)
					fail("Not holding anything.")
					return
				if(body.module && (held in body.module.modules))
					fail("Cannot drop an integrated module.")
					return
				if(held.cant_drop > 0)
					fail("Cannot let go of [held].")
					return
				if(!spend_cell_power(NPC_PROGRAM_ACTION_POWER))
					return
				perform_async(op, null, held, null)
				return
			if("pull")
				if(!can_act())
					return
				var/atom/movable/AM = find_target_in_turf(resolve_dir_turf(p["dir"]), null, p["match"])
				if(!AM)
					fail("No matching target to the [p["dir"]].")
					return
				if(ismob(AM) && !unsafe_ok)
					stop_program("Safety protocols prohibit pulling living subjects.")
					return
				if(AM.anchored)
					fail("[AM] is anchored.")
					return
				if(!AM.Adjacent(body, MAX_ITEM_DEPTH))
					fail("[AM] is out of reach.")
					return
				if(!spend_cell_power(NPC_PROGRAM_ACTION_POWER))
					return
				perform_async(op, AM, null, null)
				return
			if("release")
				if(!usable())
					return
				perform_async(op, null, null, null)
				return
			if("use_in_hand")
				if(!can_click())
					return
				var/obj/item/I = body.get_active_hand()
				if(!I)
					fail("No active tool or item in hand.")
					return
				if(!spend_cell_power(NPC_PROGRAM_ACTION_POWER))
					return
				perform_async(op, null, I, null)
				return
			if("use_on_obj", "use_on_turf", "use_on_mob")
				if((op == "use_on_mob") && !unsafe_ok)
					stop_program("Safety protocols prohibit targeting living subjects.")
					return
				if(!can_click())
					return
				var/atom/use_target = null
				if(op == "use_on_obj")
					use_target = find_target_in_turf(resolve_dir_turf(p["dir"]), "obj", p["match"])
				else if(op == "use_on_mob")
					use_target = find_target_in_turf(resolve_dir_turf(p["dir"]), "mob", p["match"])
				else
					use_target = resolve_dir_turf(p["dir"])
				if(!use_target)
					if(op == "use_on_turf")
						fail("No floor to the [p["dir"]].")
					else
						fail("No matching [op == "use_on_mob" ? "subject" : "object"] to the [p["dir"]].")
					return
				if(!unsafe_ok)
					if(ismob(use_target))
						fail("Safety protocols prohibit targeting living subjects.")
						return
					// The tool's effect can land on everything standing on the target's turf.
					for(var/mob/living/bystander in get_turf(use_target))
						if(bystander != body)
							fail("Safety protocols prohibit targeting living subjects.")
							return
				var/obj/item/tool = body.get_active_hand()
				if(!tool)
					fail("No active tool or item in hand.")
					return
				if(!use_target.Adjacent(body, MAX_ITEM_DEPTH))
					fail("[use_target] is out of reach.")
					return
				if(!spend_cell_power(NPC_PROGRAM_ACTION_POWER))
					return
				perform_async(op, use_target, tool, null)
				return
			if("interact_obj", "interact_mob")
				if((op == "interact_mob") && !unsafe_ok)
					stop_program("Safety protocols prohibit targeting living subjects.")
					return
				if(!can_click())
					return
				if(body.get_active_hand())
					fail("Hands must be empty to interact.")
					return
				var/atom/interact_target = null
				if(op == "interact_obj")
					interact_target = find_target_in_turf(resolve_dir_turf(p["dir"]), "obj", p["match"])
				else
					interact_target = find_target_in_turf(resolve_dir_turf(p["dir"]), "mob", p["match"])
				if(!interact_target)
					fail("No matching [op == "interact_mob" ? "subject" : "object"] to the [p["dir"]].")
					return
				if(ismob(interact_target) && !unsafe_ok)
					fail("Safety protocols prohibit interacting with living subjects.")
					return
				if(!interact_target.Adjacent(body, MAX_ITEM_DEPTH))
					fail("[interact_target] is out of reach.")
					return
				if(!spend_cell_power(NPC_PROGRAM_ACTION_POWER))
					return
				perform_async(op, interact_target, null, null)
				return

// All world interactions run asynchronously under the busy guard so sleeping do_after steps never stall the subsystem.
/datum/npc_controller/sammi/proc/perform_async(var/op, var/atom/target, var/obj/item/tool, var/arg)
	set waitfor = FALSE
	busy = TRUE
	var/mob/old_usr = usr
	try
		if(gcDestroyed)
			usr = old_usr
			return
		if(!body || body.gcDestroyed)
			usr = old_usr
			busy = FALSE
			return
		usr = body
		switch(op)
			if("say")
				if(!body.say(arg))
					fail("Could not speak.")
			if("send_signal")
				if(tool && !tool.gcDestroyed)
					var/obj/item/device/assembly/signaler/S = tool
					var/freq = arg[1]
					var/code = arg[2]
					S.set_frequency(freq)
					S.code = code
					if(S.activate())
						var/author = program && program.author ? program.author : "unknown"
						log_game("[NPC_TRACE_PREFIX] [body.name] (routine '[program ? program.name : "?"]' by [author]) sent radio signal [format_frequency(freq)]/[code].")
						body.investigation_log(I_WIRES, "sent radio signal via SAMMI routine (author: [author]) - [format_frequency(freq)]/[code]")
					else
						fail("The signaling device is recharging.")
			if("equip_tool")
				if(tool && !tool.gcDestroyed)
					if(body.get_active_hand() != tool && !body.put_in_active_hand(tool))
						fail("Could not equip [tool].")
				else if(!tool)
					body.uneq_active()
			if("pickup")
				if(target && !target.gcDestroyed && isitem(target))
					body.face_atom(target)
					target.attack_robot(body)
					if(target && !target.gcDestroyed && body && !body.gcDestroyed && body.get_active_hand() != target)
						fail("Could not pick up [target].")
			if("drop")
				if(tool && !tool.gcDestroyed && body && !body.gcDestroyed)
					if(!body.drop_item(tool))
						fail("Could not drop [tool].")
			if("pull")
				if(target && !target.gcDestroyed && body && !body.gcDestroyed)
					body.face_atom(target)
					body.start_pulling(target)
					if(body.pulling != target)
						fail("Could not pull [target].")
					else if(ismob(target))
						note_unsafe_action(target, "pull")
			if("release")
				if(body && !body.gcDestroyed && body.pulling)
					body.stop_pulling()
			if("use_in_hand")
				if(tool && !tool.gcDestroyed && body && !body.gcDestroyed)
					tool.attack_self(body, "")
			if("use_on_obj", "use_on_turf", "use_on_mob")
				if(target && !target.gcDestroyed && tool && !tool.gcDestroyed && body && !body.gcDestroyed)
					body.face_atom(target)
					var/resolved = tool.preattack(target, body, TRUE, "")
					if(!resolved && !target.gcDestroyed)
						resolved = target.attackby(tool, body, "")
						if(!body || body.gcDestroyed)
							resolved = TRUE
						else
							if(!resolved && tool && !tool.gcDestroyed && target && !target.gcDestroyed)
								if(ismob(target) || istype(target, /obj/mecha))
									body.delayNextAttack(NPC_PROGRAM_ATTACK_DELAY)
								tool.afterattack(target, body, TRUE, "")
							else
								body.delayNextAttack(NPC_PROGRAM_ATTACK_DELAY)
					if(op == "use_on_mob" && ismob(target) && !target.gcDestroyed && body && !body.gcDestroyed)
						note_unsafe_action(target, op)
			if("interact_obj", "interact_mob")
				if(target && !target.gcDestroyed && body && !body.gcDestroyed)
					body.face_atom(target)
					target.add_hiddenprint(body)
					target.attack_robot(body)
					if(op == "interact_mob" && ismob(target) && !target.gcDestroyed && body && !body.gcDestroyed)
						note_unsafe_action(target, op)
	catch(var/exception/e)
		usr = old_usr
		if(!gcDestroyed)
			busy = FALSE
			fail("Action failed unexpectedly.")
		throw e
	usr = old_usr
	if(!gcDestroyed)
		busy = FALSE
