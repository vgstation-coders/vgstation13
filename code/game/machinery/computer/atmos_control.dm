#define ACA_SCREEN_DETAILSVIEW 1
#define ACA_SCREEN_ADMINPANEL 2
#define ACA_SCREEN_BSCAPVIEW 3

var/global/list/atmos_controllers = list()
/obj/item/weapon/circuitboard/atmoscontrol
	name = "\improper Central Atmospherics Computer Circuitboard"
	build_path = /obj/machinery/computer/atmoscontrol

/obj/machinery/computer/atmoscontrol
	name = "\improper Central Atmospherics Computer"
	icon = 'icons/obj/computer.dmi'
	icon_state = "tank"
	density = 1
	anchored = 1.0
	circuit = "/obj/item/weapon/circuitboard/atmoscontrol"
	var/obj/machinery/alarm/current
	var/list/filter=null
	var/obj/item/weapon/card/id/log_in_id = null //the ID that's currently logged in
	var/screen = ACA_SCREEN_DETAILSVIEW //the current screen in the UI
	var/show_map = FALSE //the current screen is the map view
	var/datum/airalarm_configuration/preset/selected_preset = null //stores the preset settings while they're being edited
	var/map_z_level = 0 //the z level shown by the tracker map, kept on the server like the old NanoUI map config
	machine_flags = EMAGGABLE | SCREWTOGGLE | WRENCHMOVE | FIXED2WORK

	light_color = LIGHT_COLOR_CYAN

/obj/machinery/computer/atmoscontrol/initialize(mapload)
	. = ..()
	atmos_controllers += src
/obj/machinery/computer/atmoscontrol/Destroy()
	atmos_controllers -= src
	..()

/obj/machinery/computer/atmoscontrol/xeno
	name = "\improper Xenobiology Atmospherics Computer"
	filter=list(
		/area/science/xenobiology/specimen_1,
		/area/science/xenobiology/specimen_2,
		/area/science/xenobiology/specimen_3,
		/area/science/xenobiology/specimen_4,
		/area/science/xenobiology/specimen_5,
		/area/science/xenobiology/specimen_6
	)

/obj/machinery/computer/atmoscontrol/gas_chamber
	name = "\improper Gas Chamber Atmospherics Computer"
	filter=list(
		/area/security/gas_chamber
	)


/obj/machinery/computer/atmoscontrol/attack_paw(var/mob/user as mob)
	return interact(user)

/obj/machinery/computer/atmoscontrol/attack_hand(mob/user)
	if(..())
		return
	return interact(user)

/obj/machinery/computer/atmoscontrol/attackby(var/obj/item/I as obj, var/mob/user as mob)
	if(isEmag(I))
		return //lazy hackfix for the UI opening and not updating when using an emag with the UI closed
	return ..()

/obj/machinery/computer/atmoscontrol/interact(mob/user)
	return tgui_interact(user)

/obj/machinery/computer/atmoscontrol/emag_act(var/mob/user as mob, var/obj/item/weapon/card/E as obj)
	if(!emagged)
		emagged = 1
		spark(src, 1, FALSE)
		user.visible_message("<span class='warning'>\The [user] swipes \a [E] through \the [src], causing the screen to flash!</span>",\
			"<span class='warning'>You swipe \the [E] through \the [src], the screen flashing as you gain full control.</span>",\
			"You hear the swipe of a card through a reader, and an electronic warble.")
		SStgui.update_uis(src)
	return 1

// TODO: unify this with /obj/machinery/alarm/proc/set_threshold
/obj/machinery/computer/atmoscontrol/proc/set_threshold(var/datum/airalarm_threshold/threshold, var/threshold_name, var/index, var/value)
	if (value < 0)
		value = -1.0
	else
		if (threshold_name == "temperature")
			value = min(value, AIR_ALARM_THRESHOLD_MAX_TEMPERATURE)
		else if (threshold_name == "pressure")
			value = min(value, AIR_ALARM_THRESHOLD_MAX_PRESSURE)
		else
			value = min(value, AIR_ALARM_THRESHOLD_MAX_GAS)
		value = round(value,0.01)
	threshold.adjust_threshold(value, index)

/obj/machinery/computer/atmoscontrol/proc/apply_preset(var/presetname)
	var/list/done_areas = list() //a little optimization to avoid needlessly repeating apply_mode()
	for(var/obj/machinery/alarm/alarm in air_alarms)
		if(alarm.preset_key != presetname)
			continue
		if(alarm.rcon_setting == RCON_NO)
			continue //no messing with alarms with no remote control
		if(log_in_id)
			if(!emagged && !usr.hasFullAccess() && !alarm.check_access(log_in_id))
				continue //The logged in ID has no access to this card, and the user isn't an all-access user (eg. admin ghost, AI, etc.)
		else
			if(!emagged && !usr.hasFullAccess())
				continue
		var/area/alarm_area = get_area(alarm)
		if(alarm_area in done_areas)
			continue
		alarm.apply_preset(1, 1) //no cycle, propagate
		done_areas += alarm_area

//switches all air alarms from old preset to new preset
/obj/machinery/computer/atmoscontrol/proc/switch_preset(var/oldpreset, var/newpreset, var/no_cycle_after=1)
	if(!(newpreset in airalarm_presets))
		return

	var/list/done_areas = list() //a little optimization to avoid needlessly repeating apply_mode()
	for(var/obj/machinery/alarm/alarm in machines)
		if(alarm.preset_key != oldpreset)
			continue
		if(alarm.rcon_setting == RCON_NO)
			continue //no messing with alarms with no remote control
		if(log_in_id)
			if(!emagged && !usr.hasFullAccess() && !alarm.check_access(log_in_id))
				continue //The logged in ID has no access to this card, and the user isn't an all-access user (eg. admin ghost, AI, etc.)
		else
			if(!emagged && !usr.hasFullAccess())
				continue
		var/area/alarm_area = get_area(alarm)
		if(alarm_area in done_areas)
			continue
		alarm.preset_key = newpreset
		alarm.apply_preset(no_cycle_after, 1) //optionally cycle, propagate
		done_areas += alarm_area

/obj/machinery/computer/atmoscontrol/proc/mass_set_mode(var/mode)
	if(!mode)
		return

	var/list/done_areas = list() //a little optimization to avoid needlessly repeating apply_mode()
	for(var/obj/machinery/alarm/alarm in air_alarms)
		if(alarm.mode == mode)
			continue
		if(alarm.rcon_setting == RCON_NO)
			continue //no messing with alarms with no remote control
		if(! ( emagged || usr.hasFullAccess() || (log_in_id&&(alarm.check_access(log_in_id)))))
			continue
		var/area/alarm_area = get_area(alarm)
		if(alarm_area in done_areas)
			continue
		alarm.mode = mode
		alarm.apply_mode()
		done_areas += alarm_area

/obj/machinery/computer/atmoscontrol/tgui_interact(mob/user, datum/tgui/ui)
	// The map view loads the pre-rendered minimaps through the legacy asset
	// transport; send them before the window opens.
	var/datum/tg_asset/nanoui/nano_assets = get_tg_asset_datum(/datum/tg_asset/nanoui)
	if(nano_assets && user.client)
		nano_assets.ensure_ready()
		SSassets.transport.send_assets(user.client, nano_assets.minimaps)
	ui = SStgui.try_update_ui(user, src, ui)
	if(!ui)
		ui = new(user, src, "AtmosControl", name)
		ui.open()
	// The list/map/preset screens are static; only the selected alarm view needs the live air
	// readings, like the NanoUI window. Every refresh runs through here, so it follows `current`.
	ui.set_autoupdate(!!current)

/obj/machinery/computer/atmoscontrol/proc/has_config_access(mob/user)
	return (log_in_id && (access_ce in log_in_id.GetAccess())) || emagged || user.hasFullAccess()

/// Whether this console lists the alarm for the user: the same rule ui_data uses for its alarm list.
/obj/machinery/computer/atmoscontrol/proc/can_access_alarm(mob/user, obj/machinery/alarm/alarm)
	if(emagged || user.hasFullAccess())
		return TRUE
	return log_in_id && alarm.check_access(log_in_id)

/obj/machinery/computer/atmoscontrol/ui_data(mob/user)
	var/list/data = list()
	data["alarm"] = null

	if(log_in_id)
		data["logged_in"] = TRUE
		data["login_name"] = log_in_id.registered_name + (log_in_id.assignment ? ", [log_in_id.assignment]" : null)
	else if(user.hasFullAccess())
		data["logged_in"] = TRUE
		data["login_name"] = user.name
	else
		data["logged_in"] = FALSE

	if(emagged)
		data["logged_in"] = TRUE
		data["login_name"] = "Robert');DROP TABLE users;" //honk
	data["emagged"] = emagged

	if(current)
		data += current.get_nano_data(user, TRUE)
		data["alarm"] = "\ref[current]"
		data["name"] = current.name
	else
		var/list/alarms = list()
		for(var/obj/machinery/alarm/alarm in sortNames(air_alarms))
			if(!can_access_alarm(user, alarm))
				continue
			var/area/alarm_area = get_area(alarm)
			var/turf/pos = get_turf(alarm)
			var/list/alarm_data = list()
			alarm_data["ID"] = "\ref[alarm]"
			alarm_data["danger"] = max(alarm.local_danger_level, alarm_area.atmosalm-1)
			alarm_data["name"] = "[alarm]"
			alarm_data["area"] = get_area(alarm)
			var/list/alarm_coords = pos.get_display_coords()
			alarm_data["x"] = alarm_coords[1]
			alarm_data["y"] = alarm_coords[2]
			alarm_data["z"] = alarm_coords[3]
			alarms += list(alarm_data)
		data["alarms"] = alarms

	var/list/tmplist = list()
	for(var/preset in airalarm_presets)
		var/datum/airalarm_configuration/preset/preset_datum = airalarm_presets[preset]
		tmplist[++tmplist.len] = preset_datum.preset_data()
	data["presets"] = tmplist

	if(selected_preset)
		data["selected_preset"] = selected_preset.preset_data()
		data["selected_preset_name"] = selected_preset.name
	else
		data["selected_preset"] = null
		data["selected_preset_name"] = null

	if(log_in_id && (access_ce in log_in_id.GetAccess()) || emagged || user.hasFullAccess())
		data["admin_access"] = TRUE
	else
		data["admin_access"] = FALSE
		if(screen == ACA_SCREEN_ADMINPANEL)
			screen = ACA_SCREEN_DETAILSVIEW

	data["aca_screen"] = screen
	data["show_map"] = show_map

	var/list/gas_datums = list()
	for(var/gas_id in XGM.noteworthy_gases)
		var/datum/gas/gas_datum = XGM.gases[gas_id]
		var/list/datum_data = list()
		datum_data["id"] = gas_id
		datum_data["name"] = gas_datum.name
		datum_data["short_name"] = gas_datum.short_name || gas_datum.name
		gas_datums += list(datum_data)
	data["gas_datums"] = gas_datums

	if(bspipe_list.len > 0)
		data["bspipe_exist"] = TRUE
	var/list/bspipes = list()
	for(var/obj/machinery/atmospherics/unary/cap/bluespace/bscap in bspipe_list)
		var/list/pipe_data = list()
		pipe_data["name"] = bscap.name
		var/list/pipe_coords = bscap.get_display_coords()
		pipe_data["x"] = pipe_coords?[1]
		pipe_data["y"] = pipe_coords?[2]
		pipe_data["z"] = pipe_coords?[3]
		bspipes += list(pipe_data)
	data["bspipes"] = bspipes

	// Data for the tgui map view, mirroring the NanoUI map config.
	data["map_name"] = map.nameShort
	data["map_zlevels"] = get_nanoui_map_zlevels()
	data["map_z"] = map_z_level || get_nanoui_default_map_z()
	data["minimap_tiles"] = MAX_ICON_DIMENSION / ICON_SIZE
	data["worldmaxx"] = world.maxx
	data["worldmaxy"] = world.maxy

	return data

/obj/machinery/computer/atmoscontrol/ui_act(action, list/params, datum/tgui/ui, datum/ui_state/state)
	. = ..()
	if(.)
		return

	add_fingerprint(usr)

	if(action == "set_screen")
		screen = text2num(params["set_screen"])
		return TRUE

	if(action == "show_map")
		show_map = text2num(params["show_map"])
		return TRUE

	// The old NanoUI tracker map kept its z level on the server (nanoui.dm's mapZLevel
	// href); the window's z buttons have to do the same instead of resetting on reopen.
	if(action == "mapZLevel")
		var/newz = text2num(params["mapZLevel"])
		// Only the whole levels the window lists have a minimap.
		if(!isnum(newz) || newz != round(newz) || !(newz in get_nanoui_map_zlevels()))
			return TRUE
		map_z_level = newz
		return TRUE

	if(action == "login")
		screen = ACA_SCREEN_DETAILSVIEW
		if(log_in_id || emagged)
			return TRUE
		var/mob/M = usr
		var/obj/item/weapon/card/id/I = M.get_active_hand()
		if(istype(I, /obj/item/device/pda))
			var/obj/item/device/pda/pda = I
			I = pda.id
		emag_check(I, M)
		if(I && istype(I))
			log_in_id = I
		return TRUE

	if(action == "logout")
		if(!emagged)
			log_in_id = null
		return TRUE

	if(action == "reset")
		current = null
		return TRUE

	if(action == "alarm")
		// The window can send any reference: only an alarm the console lists is allowed.
		var/obj/machinery/alarm/selected = locate(params["alarm"])
		if(istype(selected) && (selected in air_alarms) && can_access_alarm(usr, selected))
			current = selected
		return TRUE

	if(action == "select_preset")
		if(!has_config_access(usr))
			return TRUE
		var/datum/airalarm_configuration/preset/select = airalarm_presets[params["select_preset"]]
		if(select)
			selected_preset = select.deep_preset_copy() // We make a copy to be edited locally.
		return TRUE

	if(action == "add_preset")
		if(!has_config_access(usr))
			return TRUE
		var/name = tgui_input_text(usr, "Enter the name for the preset (max 12 characters).", "Preset name", "", 12)
		if(isnull(name))
			return TRUE
		name = trimcenter(trim(name, 1, 12))
		if(!name || name == "")
			to_chat(usr, "<span class='warning'>Invalid name.</span>")
			return TRUE
		if(name in airalarm_presets)
			to_chat(usr, "<span class='warning'>Preset with that name already exists.</span>")
			return TRUE
		var/desc = tgui_input_text(usr, "Enter the description for the preset (max 50 characters).", "Preset name", "", 50)
		if(isnull(desc))
			return TRUE
		desc = trimcenter(trim(desc, 1, 50))
		if(!desc || desc == "")
			to_chat(usr, "<span class='warning'>Invalid description.</span>")
			return TRUE
		//use the settings from whatever was previously selected to add this new one, but make sure it's not core (ie. can be deleted)
		if(selected_preset)
			selected_preset = selected_preset.deep_preset_copy()
		else
			var/datum/airalarm_configuration/preset/human = airalarm_presets["Human"]
			selected_preset = human.deep_preset_copy()
		selected_preset.name = name
		selected_preset.desc = desc
		selected_preset.core = FALSE
		airalarm_presets[name] = selected_preset.deep_preset_copy()
		return TRUE

	if(action == "save_preset_setting")
		if(!has_config_access(usr))
			return TRUE
		var/name = selected_preset.name
		airalarm_presets[name] = selected_preset.deep_preset_copy()
		//re-apply preset on all air alarms that have it enabled
		apply_preset(name)
		to_chat(usr, "<span class='notice'>Preset saved and reapplied to alarms.</span>")
		return TRUE

	if(action == "rename_preset")
		if(!has_config_access(usr))
			return TRUE
		//renames the currently selected preset
		if(selected_preset.core)
			to_chat(usr, "<span class='warning'>This preset cannot be renamed.</span>")
			return TRUE
		var/newname = tgui_input_text(usr, "Enter the name for the preset (max 12 characters).", "Preset name", "", 12)
		if(isnull(newname))
			return TRUE
		newname = trimcenter(trim(newname, 1, 12))
		if(!newname || newname == "")
			to_chat(usr, "<span class='warning'>Invalid name.</span>")
			return TRUE
		if(newname in airalarm_presets)
			to_chat(usr, "<span class='warning'>Preset with that name already exists.</span>")
			return TRUE
		var/newdesc = tgui_input_text(usr, "Enter the description for the preset (max 50 characters).", "Preset name", "", 50)
		if(isnull(newdesc))
			return TRUE
		newdesc = trimcenter(trim(newdesc, 1, 50))
		if(!newdesc || newdesc == "")
			to_chat(usr, "<span class='warning'>Invalid description.</span>")
			return TRUE
		//add the fresh preset to the list first
		var/datum/airalarm_configuration/preset/new_preset = selected_preset.deep_preset_copy()
		new_preset.name = newname
		new_preset.desc = newdesc
		airalarm_presets[newname] = new_preset

		//transfer all the alarms from old preset to new preset
		var/oldname = selected_preset.name
		switch_preset(oldname, newname)
		//delete the old preset and set the new one as selected
		selected_preset = new_preset.deep_preset_copy()
		airalarm_presets.Remove(oldname)
		return TRUE

	if(action == "delete_preset")
		if(!has_config_access(usr))
			return TRUE
		//deletes the currently selected preset if possible
		if(selected_preset.core)
			to_chat(usr, "<span class='warning'>This preset cannot be deleted.</span>")
			return TRUE
		//put every alarm that used to be on this preset to the Human preset
		var/oldname = selected_preset.name
		switch_preset(oldname, "Human")
		var/datum/airalarm_configuration/preset/human_preset = airalarm_presets["Human"]
		selected_preset = human_preset.deep_preset_copy()
		airalarm_presets.Remove(oldname)
		return TRUE

	if(action == "reset_preset")
		if(!has_config_access(usr))
			return TRUE
		//resets the currently selected core preset
		if(!selected_preset.core)
			to_chat(usr, "<span class='warning'>This preset cannot be reset.</span>")
			return TRUE
		//this is some shitcode
		var/name = selected_preset.name
		switch(name)
			if("Human")
				selected_preset = new /datum/airalarm_configuration/preset/human
			if("Vox")
				selected_preset = new /datum/airalarm_configuration/preset/vox
			if("Coldroom")
				selected_preset = new /datum/airalarm_configuration/preset/coldroom
			if("Plasmaman")
				selected_preset = new /datum/airalarm_configuration/preset/plasmaman
			if("Fire Suppression")
				selected_preset = new /datum/airalarm_configuration/preset/fire_suppression
		return TRUE

	if(action == "apply_preset_batch")
		if(!has_config_access(usr))
			return TRUE
		//save preset
		var/newname = selected_preset.name
		airalarm_presets[newname] = selected_preset.deep_preset_copy()
		var/list/preset_names = list()
		for(var/preset_name in airalarm_presets)
			preset_names += preset_name
		var/oldname = tgui_input_list(usr, "Select the preset you want to switch over from.\n\nAll air alarms currently on this preset will be switched over to the [newname] preset.", "Select preset", preset_names, newname)
		if(!oldname)
			to_chat(usr, "<span class='warning'>Invalid selection!</span>")
			return TRUE
		var/no_cycle_after = tgui_alert(usr, "Cycle (remove air then refill) after switching?", "Preset batch", list("Yes", "No")) == "Yes" ? 0 : 1
		switch_preset(oldname, newname, no_cycle_after)
		to_chat(usr, "<span class='notice'>Preset batch applied.</span>")
		return TRUE

	if(action == "set_preset_setting")
		if(!has_config_access(usr) || !selected_preset)
			return TRUE
		if(params["set_preset_setting"] == "target_temperature")
			var/max_temperature = MAX_TARGET_TEMPERATURE - T0C //these defines should come from code\game\machinery\alarm.dm
			var/min_temperature = MIN_TARGET_TEMPERATURE - T0C
			var/default_temp = clamp(0, min_temperature, max_temperature)
			var/input_temperature = tgui_input_number(usr, "What temperature (in C) would you like the system to target? (Capped between [min_temperature]C and [max_temperature]C).\n\nNote that the cooling unit in this air alarm can not go below [MIN_TEMPERATURE - T0C]C or above [MAX_TARGET_TEMPERATURE - T0C]C by itself. ", "Thermostat Controls", default_temp, max_temperature, min_temperature, round_value = FALSE)
			if(isnull(input_temperature) || !can_act(usr) || !has_config_access(usr) || !selected_preset)
				return TRUE
			input_temperature = round(clamp(input_temperature, min_temperature, max_temperature) + T0C, 0.01)
			selected_preset.target_temperature = input_temperature
			return TRUE
		else if(params["set_preset_setting"] == "scrubbed_gases")
			var/gas = params["gas"]
			if(gas)
				// This "toggle" isn't greatest for performance... but it should only occur once per user input.
				if(!selected_preset.scrubbed_gases.Remove(gas))
					selected_preset.scrubbed_gases += gas
			return TRUE
		else
			//this could be better...
			var/datum/airalarm_threshold/selected = null
			var/target_name = params["set_preset_setting"]
			if(target_name in selected_preset.gas_thresholds)
				selected = selected_preset.gas_thresholds[target_name]
			else
				switch(params["set_preset_setting"])
					if("other")
						selected = selected_preset.other_gas_threshold
					if("pressure")
						selected = selected_preset.pressure_threshold
					if("temperature")
						selected = selected_preset.temperature_threshold
			if(selected == null)
				return TRUE
			var/env = params["set_preset_setting"]
			var/index = text2num(params["index"])
			var/list/thresholds = list("lower bound", "low warning", "high warning", "upper bound")
			if(!isnum(index) || index < 1 || index > thresholds.len)
				return TRUE
			// Bound the prompt to the same range set_threshold() clamps to.
			var/threshold_max = AIR_ALARM_THRESHOLD_MAX_GAS
			if(env == "temperature")
				threshold_max = AIR_ALARM_THRESHOLD_MAX_TEMPERATURE
			else if(env == "pressure")
				threshold_max = AIR_ALARM_THRESHOLD_MAX_PRESSURE
			var/current_val = clamp(selected.get_index(index), -1, threshold_max)
			var/newval = tgui_input_number(usr, "Enter [thresholds[index]] for [env]", "Alarm triggers", current_val, threshold_max, -1, round_value = FALSE)
			if(isnull(newval) || !can_act(usr) || !has_config_access(usr) || !selected_preset)
				return TRUE
			set_threshold(selected, env, index, newval)
			return TRUE

	if(action == "set_mass_mode")
		if(!has_config_access(usr))
			return TRUE

		var/list/scrubmodes = list(
		"SCRUBBING MODE" = AALARM_MODE_SCRUBBING,
		"REPLACEMENT MODE" = AALARM_MODE_REPLACEMENT,
		"PANIC SIPHON MODE" = AALARM_MODE_PANIC,
		"AIR CYCLE MODE" = AALARM_MODE_CYCLE,
		"FILL MODE" = AALARM_MODE_FILL,
		"OFF MODE" = AALARM_MODE_OFF
		)
		var/choice = tgui_input_list(usr, "Select the scrubber-mode you wish to set all air alarms to.\n\nAll air alarms will be set to this mode.", "Select mode", scrubmodes)
		if(choice)
			var/newmode = scrubmodes[choice]
			var/areyouforreal = (tgui_alert(usr, "Are you sure you wish to change the mode of every air alarm to [choice]?", "Mass Set Mode", list("Yes", "No")) == "Yes")
			if(areyouforreal && has_config_access(usr))
				if(!usr.incapacitated() && (Adjacent(usr) || issilicon(usr)) && !(stat & (FORCEDISABLE|NOPOWER)) && usr.dexterity_check())
					mass_set_mode(newmode)
		return TRUE

	if(current)
		var/obj/machinery/alarm/alarm = current // Another user can select a different one, or it can be destroyed, while a prompt is open
		if(log_in_id)
			if(!emagged && !usr.hasFullAccess() && !current.check_access(log_in_id) && !issilicon(usr))
				return TRUE //The logged in ID has no access to this card, and the user isn't an all-access user (eg. admin ghost, AI, etc.)
		else
			if(!emagged && !usr.hasFullAccess() && !issilicon(usr))
				return TRUE

		if(action == "command")
			if(current.rcon_setting == RCON_NO)
				return TRUE
			var/device_id = params["id_tag"]
			var/command = params["command"]
			if(command in XGM.gases)
				var/val = text2num(params["val"])
				current.send_signal(device_id, list(command+"_scrub" = val ))
			else
				switch(command)
					if( "power",
						"set_external_pressure",
						"set_internal_pressure",
						"checks",
						"panic_siphon",
						"scrubbing",
						"direction")
						var/val
						if(!isnull(params["val"]))
							val = text2num(params["val"])
						else
							var/newval = tgui_input_number(usr, "Enter new value", "Set value", 0, 100000, 0, round_value = FALSE)
							if(isnull(newval) || !can_act(usr) || QDELETED(alarm))
								return TRUE
							if(command == "set_external_pressure")
								newval = clamp(newval, 0, 1000+ONE_ATMOSPHERE)
							val = newval

						// list(command = val) would use the text "command" as the key, not what the variable holds.
						var/list/device_command = list()
						device_command[command] = val
						alarm.send_signal(device_id, device_command)

					if("set_threshold")
						var/env = params["env"]
						var/threshold = text2num(params["var"])
						var/list/thresholds = list("lower bound", "low warning", "high warning", "upper bound")
						var/newval = tgui_input_number(usr, "Enter [thresholds[threshold]] for [env]", "Alarm triggers", 0, 100000, -1, round_value = FALSE)
						if(isnull(newval) || !can_act(usr) || QDELETED(alarm))
							return TRUE
						alarm.set_threshold(env, threshold, newval, 1)
					else
						return FALSE
			return TRUE

		if(action == "reset_thresholds")
			if(current.rcon_setting == RCON_NO)
				return TRUE
			current.apply_preset(1) //just apply the preset without cycling
			return TRUE

		if(action == "screen")
			current.screen = text2num(params["screen"])
			return TRUE

		if(action == "atmos_alarm")
			if(current.rcon_setting == RCON_NO)
				return TRUE
			current.set_alarm(1)
			return TRUE

		if(action == "atmos_reset")
			if(current.rcon_setting == RCON_NO)
				return TRUE
			current.set_alarm(0)
			return TRUE

		if(action == "enable_override")
			if(current.rcon_setting == RCON_NO)
				return TRUE
			var/area/this_area = get_area(current)
			this_area.doors_overridden = TRUE
			this_area.UpdateFirelocks()
			current.update_icon()
			return TRUE

		if(action == "disable_override")
			if(current.rcon_setting == RCON_NO)
				return TRUE
			var/area/this_area = get_area(current)
			this_area.doors_overridden = FALSE
			this_area.UpdateFirelocks()
			current.update_icon()
			return TRUE

		if(action == "mode")
			if(current.rcon_setting == RCON_NO)
				return TRUE
			current.mode = text2num(params["mode"])
			current.apply_mode()
			return TRUE

		if(action == "toggle_cycle_after_preset")
			if(current.rcon_setting == RCON_NO)
				return TRUE
			current.cycle_after_preset = !current.cycle_after_preset
			return TRUE

		if(action == "preset")
			if(current.rcon_setting == RCON_NO)
				return TRUE
			if(params["preset"] in airalarm_presets)
				current.preset_key = params["preset"]
				current.apply_preset(!current.cycle_after_preset)
			return TRUE

		if(action == "auto_suppress")
			current.auto_suppress = !current.auto_suppress
			return TRUE

		if(action == "temperature")
			if(current.rcon_setting == RCON_NO)
				return TRUE
			var/datum/airalarm_threshold/temperature_threshold = current.config.temperature_threshold
			var/max_temperature
			var/min_temperature
			if(!current.locked)
				max_temperature = MAX_TARGET_TEMPERATURE - T0C //these defines should come from code\game\machinery\alarm.dm
				min_temperature = MIN_TARGET_TEMPERATURE - T0C
			else
				max_temperature = temperature_threshold.max_1() - T0C
				min_temperature = temperature_threshold.min_1() - T0C
			var/input_temperature = tgui_input_number(usr, "What temperature (in C) would you like the system to target? (Capped between [min_temperature]C and [max_temperature]C).\n\nNote that the cooling unit in this air alarm can not go below [MIN_TEMPERATURE - T0C]C or above [MAX_TARGET_TEMPERATURE - T0C]C by itself. ", "Thermostat Controls", current.config.target_temperature - T0C, max_temperature, min_temperature, round_value = FALSE)
			if(isnull(input_temperature) || !can_act(usr) || QDELETED(alarm))
				return TRUE
			input_temperature = round(clamp(input_temperature, min_temperature, max_temperature) + T0C, 0.01)
			alarm.set_temperature(input_temperature)
			return TRUE

	return FALSE

#undef ACA_SCREEN_DETAILSVIEW
#undef ACA_SCREEN_ADMINPANEL
#undef ACA_SCREEN_BSCAPVIEW
