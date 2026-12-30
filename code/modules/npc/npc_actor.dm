// Jobs call api_* here instead of touching the body or world objects directly.

/datum/npc_actor
	var/mob/living/silicon/robot/body
	var/datum/npc_borg_brain/owner
	var/last_error = "-"
	var/last_error_code = null
	var/last_say_time = -NPC_PROGRAM_SAY_COOLDOWN
	var/last_signal_time = -NPC_PROGRAM_SIGNAL_COOLDOWN
	var/busy = FALSE
	var/busy_deadline = 0

/datum/npc_actor/New(var/mob/living/silicon/robot/new_body)
	if(new_body)
		body = new_body
	..()

/datum/npc_actor/Destroy()
	body = null
	owner = null
	return ..()

/datum/npc_actor/proc/api_refuse(var/message, var/code = NPC_FAIL_GATE)
	last_error = message
	last_error_code = code
	return FALSE

/datum/npc_actor/proc/usable()
	if(!body || body.gcDestroyed)
		return api_refuse("body no longer exists")
	if(owner && owner.halted)
		return api_refuse("brain halted")
	if(body.client)
		return api_refuse("remote operator linked")
	if(body.stat == DEAD)
		return api_refuse("chassis is destroyed")
	return TRUE

/datum/npc_actor/proc/api_can_act()
	if(!usable())
		return FALSE
	if(busy)
		if(world.time < busy_deadline)
			return api_refuse("the unit is busy")
		busy = FALSE
	if(body.incapacitated() || body.lockdown)
		return api_refuse("the unit is stunned, restrained or locked down")
	return TRUE

/datum/npc_actor/proc/api_set_zone(var/zone_name)
	if(!usable() || !zone_name)
		return FALSE
	if(!body.zone_sel)
		body.zone_sel = new /obj/abstract/screen/zone_sel(null)
	body.zone_sel.selecting = zone_name
	return TRUE

/datum/npc_actor/proc/api_can_click()
	if(!api_can_act())
		return FALSE
	if(body.attack_delayer.blocked())
		return api_refuse("the unit is between actions")
	return TRUE

/datum/npc_actor/proc/api_face(var/new_dir)
	if(!api_can_act() || !new_dir)
		return FALSE
	body.dir = new_dir
	return TRUE

/datum/npc_actor/proc/api_say(var/message)
	if(!api_can_act() || !istext(message) || !length(message))
		return FALSE
	if(world.time < last_say_time + NPC_PROGRAM_SAY_COOLDOWN)
		return api_refuse("speech cooldown active")
	last_say_time = world.time
	return body.say(message) ? TRUE : FALSE

/datum/npc_actor/proc/api_send_signal(var/freq, var/code, var/obj/source = null)
	if(!api_can_act() || !radio_controller)
		return FALSE
	if(world.time < last_signal_time + NPC_PROGRAM_SIGNAL_COOLDOWN)
		return api_refuse("radio transceiver recharging")
	if(!(freq in MINIMUM_FREQUENCY to MAXIMUM_FREQUENCY) || !(code in NPC_PROGRAM_MIN_CODE to NPC_PROGRAM_MAX_CODE))
		return api_refuse("invalid radio signal parameters")
	last_signal_time = world.time
	var/datum/radio_frequency/conn = radio_controller.return_frequency(freq)
	if(conn)
		var/datum/signal/sig = new /datum/signal
		sig.source = source
		sig.encryption = code
		sig.data["message"] = "ACTIVATE"
		conn.post_signal(source, sig)
	playsound(body, 'sound/items/assemblytick2.ogg', 50)
	body.investigation_log(I_WIRES, "sent radio signal via SAMMI routine - [format_frequency(freq)]/[code]")
	return TRUE

/datum/npc_actor/proc/api_equip_tool(var/tool_type)
	if(!api_can_act())
		return FALSE
	if(!tool_type)
		body.uneq_active()
		return TRUE
	if(!body.module)
		return api_refuse("no module installed", NPC_FAIL_NO_TOOL)
	var/obj/item/found = locate(tool_type) in body.module.modules
	if(!found)
		return api_refuse("module lacks requested tool", NPC_FAIL_NO_TOOL)
	if(body.get_active_hand() == found)
		return TRUE
	return body.put_in_active_hand(found) ? TRUE : api_refuse("could not equip [found]", NPC_FAIL_NO_TOOL)

/datum/npc_actor/proc/api_pickup(var/obj/item/I)
	if(!api_can_click() || !istype(I) || I.gcDestroyed)
		return api_refuse("no valid item to pick up", NPC_FAIL_TARGET)
	if(I.anchored)
		return api_refuse("[I] is anchored", NPC_FAIL_TARGET)
	if(!I.Adjacent(body, MAX_ITEM_DEPTH))
		return api_refuse("[I] is out of reach", NPC_FAIL_TARGET)
	if(body.get_active_hand() == I)
		return TRUE
	body.face_atom(I)
	if(body.get_active_hand())
		body.uneq_active()
	if(body.get_active_hand())
		return api_refuse("hand is full", NPC_FAIL_GATE)
	var/mob/old_usr = usr
	usr = body
	I.attack_hand(body)
	usr = old_usr
	if(body.get_active_hand() == I)
		return TRUE
	if(!I.gcDestroyed && I.Adjacent(body, MAX_ITEM_DEPTH) && !I.anchored && body.put_in_active_hand(I))
		return TRUE
	return api_refuse("could not pick up [I]", NPC_FAIL_TARGET)

/datum/npc_actor/proc/api_drop(var/turf/T)
	if(!api_can_act() || !isturf(T))
		return FALSE
	var/obj/item/held = body.get_active_hand()
	if(!held)
		return api_refuse("not holding anything", NPC_FAIL_TARGET)
	if(body.module && (held in body.module.modules))
		return api_refuse("cannot drop an integrated module", NPC_FAIL_TARGET)
	if(T != get_turf(body) && get_dist(body, T) > 1)
		return api_refuse("[T] is out of reach", NPC_FAIL_TARGET)
	if(T.density)
		return api_refuse("[T] is blocked", NPC_FAIL_TARGET)
	body.face_atom(T)
	var/mob/old_usr = usr
	usr = body
	var/ok = body.drop_item(held, T)
	usr = old_usr
	return ok ? TRUE : api_refuse("could not drop [held]", NPC_FAIL_TARGET)

/datum/npc_actor/proc/api_use_on(var/atom/target, var/allow_unsafe = FALSE)
	if(!api_can_click() || !target || target.gcDestroyed)
		return FALSE
	if(ismob(target) && !allow_unsafe)
		return api_refuse("safety protocols prohibit targeting living subjects", NPC_FAIL_SAFETY)
	var/obj/item/I = body.get_active_hand()
	if(!I)
		return api_refuse("no active tool or item in hand", NPC_FAIL_NO_TOOL)
	if(!target.Adjacent(body, MAX_ITEM_DEPTH))
		return api_refuse("[target] is out of reach", NPC_FAIL_TARGET)
	if(ismob(target))
		busy = TRUE
		busy_deadline = world.time + NPC_ACTOR_BUSY_TIMEOUT
		// Run mob interactions asynchronously so sleeping do_mob/do_surgery steps do not block SSnpc_units.
		spawn(0)
			if(!gcDestroyed && body && !body.gcDestroyed && I && !I.gcDestroyed && target && !target.gcDestroyed)
				var/mob/async_old_usr = usr
				usr = body
				body.face_atom(target)
				if(!I.preattack(target, body, TRUE) && !target.gcDestroyed && !target.attackby(I, body, null) && I && !I.gcDestroyed && target && !target.gcDestroyed)
					I.afterattack(target, body, TRUE, null)
				usr = async_old_usr
			if(!gcDestroyed)
				busy = FALSE
		return TRUE
	var/mob/old_usr = usr
	usr = body
	body.face_atom(target)
	if(I.preattack(target, body, TRUE))
		usr = old_usr
		return TRUE
	if(target.gcDestroyed)
		usr = old_usr
		return TRUE
	if(target.attackby(I, body, null))
		usr = old_usr
		return TRUE
	if(I && target && !target.gcDestroyed)
		I.afterattack(target, body, TRUE, null)
	usr = old_usr
	return TRUE

/datum/npc_actor/proc/api_use_in_hand()
	if(!api_can_click())
		return FALSE
	var/obj/item/I = body.get_active_hand()
	if(!I)
		return api_refuse("no active tool or item in hand", NPC_FAIL_NO_TOOL)
	var/mob/old_usr = usr
	usr = body
	I.attack_self(body)
	usr = old_usr
	return TRUE

/datum/npc_actor/proc/api_interact(var/atom/target, var/allow_unsafe = FALSE)
	if(!api_can_click() || !target || target.gcDestroyed)
		return FALSE
	if(ismob(target) && !allow_unsafe)
		return api_refuse("safety protocols prohibit interacting with living subjects", NPC_FAIL_SAFETY)
	if(!target.Adjacent(body, MAX_ITEM_DEPTH))
		return api_refuse("[target] is out of reach", NPC_FAIL_TARGET)
	var/mob/old_usr = usr
	usr = body
	body.face_atom(target)
	if(istype(target, /obj/machinery))
		var/obj/machinery/M = target
		M.add_hiddenprint(body)
		if(M.is_pulselocked(body))
			usr = old_usr
			return api_refuse("[M] is locked out", NPC_FAIL_GATE)
		M.attack_hand(body)
	else if(istype(target, /obj))
		var/obj/O = target
		O.attack_robot(body)
	else
		target.attack_hand(body)
	usr = old_usr
	return TRUE

/datum/npc_actor/proc/api_pull(var/atom/movable/target, var/allow_unsafe = FALSE)
	if(!api_can_act() || !istype(target) || target.gcDestroyed)
		return api_refuse("no valid target to pull", NPC_FAIL_TARGET)
	if(ismob(target) && !allow_unsafe)
		return api_refuse("safety protocols prohibit pulling living subjects", NPC_FAIL_SAFETY)
	if(target.anchored)
		return api_refuse("[target] is anchored", NPC_FAIL_TARGET)
	if(!target.Adjacent(body, MAX_ITEM_DEPTH))
		return api_refuse("[target] is out of reach", NPC_FAIL_TARGET)
	body.face_atom(target)
	var/mob/old_usr = usr
	usr = body
	body.start_pulling(target)
	usr = old_usr
	return (body.pulling == target) ? TRUE : api_refuse("could not pull [target]", NPC_FAIL_TARGET)

/datum/npc_actor/proc/api_release()
	if(!usable())
		return FALSE
	if(body.pulling)
		body.stop_pulling()
	return TRUE
