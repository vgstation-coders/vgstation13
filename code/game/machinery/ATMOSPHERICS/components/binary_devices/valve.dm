/obj/machinery/atmospherics/binary/valve
	icon = 'icons/obj/atmospherics/valve.dmi'
	icon_state = "hvalve0"

	name = "manual valve"
	desc = "A pipe valve."
	var/open = FALSE
	var/openDuringInit = 0

/obj/machinery/atmospherics/binary/valve/open
	open = TRUE
	icon_state = "hvalve1"

/obj/machinery/atmospherics/binary/valve/update_icon(var/adjacent_procd,var/animation)
	if(animation)
		flick("hvalve[src.open][!src.open]",src)
	else
		icon_state = "hvalve[open]"
	..()


/obj/machinery/atmospherics/binary/valve/network_expand(datum/pipe_network/new_network, obj/machinery/atmospherics/pipe/reference)
	..()

	if(open)
		if(reference == node1)
			if(node2)
				return node2.network_expand(new_network, src)
		else if(reference == node2)
			if(node1)
				return node1.network_expand(new_network, src)

	return null

/obj/machinery/atmospherics/binary/valve/proc/open()
	if(open)
		return 0

	update_icon(0,1)
	spawn(10)
		open = TRUE
		update_icon()

		if(network1&&network2)
			network1.merge(network2)
			network2 = network1

		if(network1)
			network1.update = 1
		else if(network2)
			network2.update = 1

	return 1

/obj/machinery/atmospherics/binary/valve/proc/close()
	if(!open)
		return 0

	update_icon(0,1)
	spawn(10)
		open = FALSE
		update_icon()

		if(network1)
			qdel(network1)
		if(network2)
			qdel(network2)

		build_network()

	return 1

/obj/machinery/atmospherics/binary/valve/proc/normalize_dir()
	if(dir==3)
		dir = 1
	else if(dir==12)
		dir = 4

/obj/machinery/atmospherics/binary/valve/attack_ai(mob/user as mob)
	return

/obj/machinery/atmospherics/binary/valve/attack_robot(mob/user as mob)
	if(isMoMMI(user))
		attack_hand(user)
	return

/obj/machinery/atmospherics/binary/valve/attack_hand(mob/user as mob)
	toggle_status(user)

/obj/machinery/atmospherics/binary/valve/investigation_log(var/subject, var/message)
	activity_log += ..()

/obj/machinery/atmospherics/binary/valve/build_network()
	..()
	// due to init order the valve can end up in a bad state if it
	//  initialises before its neighbouring pipes
	if (open && network1 && network2)
		network1.merge(network2)
		network2 = network1

/obj/machinery/atmospherics/binary/valve/initialize()
	normalize_dir()

	findAllConnections(initialize_directions)

	if(openDuringInit)
		open = TRUE
		openDuringInit = 0

	// No build_network() here: at round start a neighbouring pipe may not have found its own nodes yet, and the
	// network would miss whatever is past it. SSpipenet builds every network once all atmos machines are initialized.
	update_icon()

/obj/machinery/atmospherics/binary/valve/digital		// can be controlled by AI
	name = "digital valve"
	desc = "A digitally controlled valve."
	icon = 'icons/obj/atmospherics/digital_valve.dmi'
	frequency = 0

	var/datum/radio_frequency/radio_connection

	machine_flags = MULTITOOL_MENU

/obj/machinery/atmospherics/binary/valve/digital/attack_ai(mob/user)
	add_hiddenprint(user)
	return attack_hand(user)

/obj/machinery/atmospherics/binary/valve/digital/attack_robot(mob/user)
	add_hiddenprint(user)
	return attack_hand(user)

//Radio remote control

/obj/machinery/atmospherics/binary/valve/digital/set_frequency(new_frequency)
	radio_controller.remove_object(src, frequency)
	frequency = new_frequency
	if(frequency)
		radio_connection = radio_controller.add_object(src, frequency, RADIO_ATMOSIA)

/obj/machinery/atmospherics/binary/valve/digital/initialize()
	..()
	if(frequency)
		set_frequency(frequency)

/obj/machinery/atmospherics/binary/valve/digital/multitool_menu(var/mob/user,var/obj/item/device/multitool/P)
	return {"
	<ul>
		<li><b>Frequency:</b> <a href="?src=\ref[src];set_freq=-1">[format_frequency(frequency)] GHz</a> (<a href="?src=\ref[src];set_freq=[1439]">Reset</a>)</li>
		<li>[format_tag("ID Tag","id_tag","set_id")]</a></li>
	</ul>
	"}

/obj/machinery/atmospherics/binary/valve/digital/Topic(href, href_list)
	if(..())
		return

	if(!issilicon(usr))
		if(!istype(usr.get_active_hand(), /obj/item/device/multitool))
			return

	if("set_id" in href_list)
		var/newid = copytext(reject_bad_text(input(usr, "Specify the new ID tag for this machine", src, id_tag) as null|text),1,MAX_MESSAGE_LEN)
		if(newid)
			id_tag = newid
			initialize()
	if("set_freq" in href_list)
		var/newfreq=frequency
		if(href_list["set_freq"]!="-1")
			newfreq=text2num(href_list["set_freq"])
		else
			newfreq = input(usr, "Specify a new frequency (GHz). Decimals assigned automatically.", src, frequency) as null|num
		if(newfreq)
			if(findtext(num2text(newfreq), "."))
				newfreq *= 10 // shift the decimal one place
			if(newfreq < 10000)
				frequency = newfreq
				initialize()

	update_multitool_menu(usr)

/obj/machinery/atmospherics/binary/valve/digital/receive_signal(datum/signal/signal)
	if(!signal.data["tag"] || (signal.data["tag"] != id_tag))
		return 0

	var/state_changed=0
	var/opening = !open //open() and close() only change `open` a second later, once the animation is done
	switch(signal.data["command"])
		if("valve_open")
			if(!open)
				open()
				state_changed=1

		if("valve_close")
			if(open)
				close()
				state_changed=1

		if("valve_set")
			if(signal.data["state"])
				if(!open)
					open()
					state_changed=1
			else
				if(open)
					close()
					state_changed=1

		if("valve_toggle")
			if(open)
				close()
			else
				open()
			state_changed=1
	if(state_changed)
		investigation_log(I_ATMOS,"was [(opening ? "opened" : "closed")] by a signal")

/obj/machinery/atmospherics/binary/valve/npc_tamper_act(mob/living/L)
	var/opening = !open //open() and close() only change `open` a second later, once the animation is done
	if(open)
		close()
	else
		open()
	investigation_log(I_ATMOS,"was [(opening ? "opened" : "closed")] by [key_name(L)]")

/obj/machinery/atmospherics/binary/valve/toggle_status(var/mob/user)
	if(!Adjacent(user))
		return
	if(issilicon(user) && !isMoMMI(user))
		return //these are robotproof
	if(isobserver(user) && !canGhostWrite(user,src,"toggles"))
		to_chat(user, "<span class='warning'>Nope.</span>")
		return
	if(!user.dexterity_check()) //preventing mice and stuff from just doing it
		to_chat(user, "<span class='warning'>You don't have the dexterity to do this!</span>")
		return FALSE
	src.add_fingerprint(usr)
	var/opening = !open //open() and close() only change `open` a second later, once the animation is done
	if (src.open)
		src.close()
	else
		src.open()
	investigation_log(I_ATMOS,"was [opening ? "opened" : "closed"] by [key_name(usr)]")
	return TRUE

/obj/machinery/atmospherics/binary/valve/digital/toggle_status(var/mob/user)
	if(isobserver(user) && !canGhostWrite(user,src,"toggles"))
		to_chat(user, "<span class='warning'>Nope.</span>")
		return
	if(!user.dexterity_check()) //preventing mice and stuff from just doing it
		to_chat(user, "<span class='warning'>You don't have the dexterity to do this!</span>")
		return FALSE
	src.add_fingerprint(usr)
	var/opening = !open //open() and close() only change `open` a second later, once the animation is done
	if (src.open)
		src.close()
	else
		src.open()
	investigation_log(I_ATMOS,"was [opening ? "opened" : "closed"] by [key_name(usr)]")
	return TRUE
