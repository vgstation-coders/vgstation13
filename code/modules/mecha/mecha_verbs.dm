// Mecha subsystem: pilot verbs for lights, ports and internal air (split out of mecha.dm).

/////////////////////////
////////  Verbs  ////////
/////////////////////////

/obj/mecha/verb/connect_to_port()
	set name = "Connect to port"
	set category = "Exosuit Interface"
	set src = usr.loc
	set popup_menu = 0
	if(!src.occupant)
		return
	if(!is_mech_operator(usr))
		return
	var/obj/machinery/atmospherics/unary/portables_connector/possible_port = locate(/obj/machinery/atmospherics/unary/portables_connector/) in loc
	if(possible_port)
		if(connect(possible_port))
			src.occupant_message("<span class='notice'>[name] connects to the port.</span>")
			src.verbs += /obj/mecha/verb/disconnect_from_port
			src.verbs -= /obj/mecha/verb/connect_to_port
			return
		else
			src.occupant_message("<span class='warning'>[name] failed to connect to the port.</span>")
			return
	else
		src.occupant_message("Nothing happens.")

/obj/mecha/verb/disconnect_from_port()
	set name = "Disconnect from port"
	set category = "Exosuit Interface"
	set src = usr.loc
	set popup_menu = 0
	if(!src.occupant)
		return
	if(!is_mech_operator(usr))
		return
	if(disconnect())
		src.occupant_message("<span class='notice'>[name] disconnects from the port.</span>")
		src.verbs -= /obj/mecha/verb/disconnect_from_port
		src.verbs += /obj/mecha/verb/connect_to_port
	else
		src.occupant_message("<span class='warning'>[name] is not connected to the port at the moment.</span>")

/obj/mecha/verb/toggle_lights()
	set name = "Toggle Lights"
	set category = "Exosuit Interface"
	set src = usr.loc
	set popup_menu = 0
	if(!is_mech_operator(usr))
		return
	lights = !lights
	if(lights)
		light_power = light_brightness_on
		set_light(light_range_on)
	else
		light_power = light_brightness_off
		set_light(light_range_off)
	src.occupant_message("Toggled lights [lights?"on":"off"].")
	log_message("Toggled lights [lights?"on":"off"].")
	return

/obj/mecha/verb/toggle_cursor()
	set name = "Toggle Cursor"
	set category = "Exosuit Interface"
	set src = usr.loc
	set popup_menu = 0
	if(!is_mech_operator(usr))
		return
	cursor_enabled = !cursor_enabled
	if(cursor_enabled)
		if(src.occupant && src.occupant.client)
			src.occupant.client.mouse_pointer_icon = file("icons/mouse/mecha_mouse.dmi")
	else
		if(src.occupant && src.occupant.client)
			src.occupant.client.mouse_pointer_icon = initial(src.occupant.client.mouse_pointer_icon)
	src.occupant_message("Toggled cursor [cursor_enabled?"on":"off"].")
	log_message("Toggled cursor [cursor_enabled?"on":"off"].")
	return

/obj/mecha/verb/toggle_internal_tank()
	set name = "Toggle internal airtank usage."
	set category = "Exosuit Interface"
	set src = usr.loc
	set popup_menu = 0
	if(!is_mech_operator(usr))
		return
	if(!internal_tank)
		return
	use_internal_tank = !use_internal_tank
	src.occupant_message("Now taking air from [use_internal_tank?"internal airtank":"environment"].")
	src.log_message("Now taking air from [use_internal_tank?"internal airtank":"environment"].")
	return
