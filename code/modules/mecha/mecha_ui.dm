// Mecha subsystem: HTML status window, equipment menu and Topic handling (split out of mecha.dm).

////////////////////////////////////
///// Rendering stats window ///////
////////////////////////////////////

/obj/mecha/proc/get_stats_html(mob/viewer = occupant)
	var/output = {"<html>
						<head><title>[src.name] data</title>
						<style>
						body {color: #00ff00; background: #000000; font-family:"Lucida Console",monospace; font-size: 12px;}
						hr {border: 1px solid #0f0; color: #0f0; background-color: #0f0;}
						a {padding:2px 5px;;color:#0f0;}
						.wr {margin-bottom: 5px;}
						.header {cursor:pointer;}
						.open, .closed {background: #32CD32; color:#000; padding:1px 2px;}
						.links a {margin-bottom: 2px;padding-top:3px;}
						.visible {display: block;}
						.hidden {display: none;}
						</style>
						<script language='javascript' type='text/javascript'>
						[js_byjax]
						[js_dropdowns]
						function ticker() {
						    setInterval(function(){
						        window.location='byond://?src=\ref[src]&update_content=1';
						    }, 1000);
						}

						window.onload = function() {
							dropdowns();
							ticker();
						}
						</script>
						</head>
						<body>
						<div id='content'>
						[src.get_stats_part()]
						</div>
						<div id='eq_list'>
						[src.get_equipment_list()]
						</div>
						<hr>
						<div id='commands'>
						[src.get_commands(viewer)]
						</div>
						</body>
						</html>
					 "}
	return output

/obj/mecha/proc/report_internal_damage()
	var/output = null
	var/list/dam_reports = list(
										"[MECHA_INT_FIRE]" = "<font color='red'><b>INTERNAL FIRE</b></font>",
										"[MECHA_INT_TEMP_CONTROL]" = "<font color='red'><b>LIFE SUPPORT SYSTEM MALFUNCTION</b></font>",
										"[MECHA_INT_TANK_BREACH]" = "<font color='red'><b>GAS TANK BREACH</b></font>",
										"[MECHA_INT_CONTROL_LOST]" = "<font color='red'><b>COORDINATION SYSTEM CALIBRATION FAILURE</b></font> - <a href='?src=\ref[src];repair_int_control_lost=1'>Recalibrate</a>",
										"[MECHA_INT_SHORT_CIRCUIT]" = "<font color='red'><b>SHORT CIRCUIT</b></font>"
										)
	for(var/tflag in dam_reports)
		var/intdamflag = text2num(tflag)
		if(hasInternalDamage(intdamflag))
			output += dam_reports[tflag]
			output += "<br />"
	if(return_pressure() > WARNING_HIGH_PRESSURE)
		output += "<font color='red'><b>DANGEROUSLY HIGH CABIN PRESSURE</b></font><br />"
	return output

/obj/mecha/proc/get_stats_part()
	var/integrity = get_health()
	var/cell_charge = get_charge()
	var/tank_pressure = internal_tank ? round(internal_tank.return_pressure(),0.01) : "None"
	var/tank_temperature = internal_tank ? internal_tank.return_temperature() : "Unknown"
	var/cabin_pressure = round(return_pressure(),0.01)
	var/output = {"[report_internal_damage()]
						[integrity<30?"<font color='red'><b>DAMAGE LEVEL CRITICAL</b></font><br>":null]
						<b>Integrity: </b> [display_percent(integrity)]%<br>
						<b>Powercell charge: </b>[isnull(cell_charge)?"No powercell installed":"[display_percent(cell.exact_percent())]%"]<br>
						<b>Air source: </b>[internal_tank?"[use_internal_tank?"Internal Airtank":"Environment"]":"Environment"]<br>
						<b>Airtank pressure: </b>[internal_tank?"[tank_pressure]kPa":"N/A"]<br>
						<b>Airtank temperature: </b>[internal_tank?"[tank_temperature]&deg;K|[tank_temperature - T0C]&deg;C":"N/A"]<br>
						<b>Cabin pressure: </b>[cabin_pressure>WARNING_HIGH_PRESSURE ? "<font color='red'>[cabin_pressure]</font>": cabin_pressure]kPa<br>
						<b>Cabin temperature: </b> [return_temperature()]K|[return_temperature() - T0C]&deg;C<br>
						<b>Lights: </b>[lights?"on":"off"]<br>
						[src.dna?"<b>DNA-locked:</b><br> <span style='font-size:10px;letter-spacing:-1px;'>[src.dna]</span> \[<a href='?src=\ref[src];reset_dna=1'>Reset</a>\]<br>":null]
					"}
	return output

/obj/mecha/proc/get_commands(mob/viewer = occupant)
	if(viewer && viewer != occupant && pai_role(viewer) == MECH_PAI_COPILOT)
		var/airtank_section = ""
		if(has_internal_airtank())
			airtank_section = {"<div class='wr'>
						<div class='header'>Airtank</div>
						<div class='links'>
						[(/obj/mecha/verb/toggle_internal_tank in src.verbs)?"<a href='?src=\ref[src];toggle_airtank=1'>Toggle Internal Airtank Usage</a><br>":null]
						[(/obj/mecha/verb/disconnect_from_port in src.verbs)?"<a href='?src=\ref[src];port_disconnect=1'>Disconnect from port</a><br>":null]
						[(/obj/mecha/verb/connect_to_port in src.verbs)?"<a href='?src=\ref[src];port_connect=1'>Connect to port</a><br>":null]
						</div>
						</div>"}
		return {"<div class='wr'>
						<div class='header'>Electronics</div>
						<div class='links'>
						<a href='?src=\ref[src];toggle_lights=1'>Toggle Lights</a><br>
						</div>
						</div>
						[airtank_section]"}
	var/dna_link = ispAI(occupant) ? null : "<a href='?src=\ref[src];dna_lock=1'>DNA-lock</a><br>"
	var/output = {"<div class='wr'>
						<div class='header'>Electronics</div>
						<div class='links'>
						<a href='?src=\ref[src];toggle_lights=1'>Toggle Lights</a><br>
						<a href='?src=\ref[src];toggle_cursor=1'>Toggle Cursor</a><br>
						<b>Radio settings:</b><br>
						Microphone: <a href='?src=\ref[src];rmictoggle=1'><span id="rmicstate">[radio.broadcasting?"Engaged":"Disengaged"]</span></a><br>
						Speaker: <a href='?src=\ref[src];rspktoggle=1'><span id="rspkstate">[radio.listening?"Engaged":"Disengaged"]</span></a><br>
						Frequency:
						<a href='?src=\ref[src];rfreq=-10'>-</a>
						<a href='?src=\ref[src];rfreq=-2'>-</a>
						<span id="rfreq">[format_frequency(radio.frequency)]</span>
						<a href='?src=\ref[src];rfreq=2'>+</a>
						<a href='?src=\ref[src];rfreq=10'>+</a><br>
						Subspace transmission: <a href='?src=\ref[src];subtoggle=1'><span id="substate">[radio.subspace_transmission?"Enabled":"Disabled"]</span></a><br>
						</div>
						</div>
						<div class='wr'>
						<div class='header'>Airtank</div>
						<div class='links'>
						[(/obj/mecha/verb/toggle_internal_tank in src.verbs)?"<a href='?src=\ref[src];toggle_airtank=1'>Toggle Internal Airtank Usage</a><br>":null]
						[(/obj/mecha/verb/disconnect_from_port in src.verbs)?"<a href='?src=\ref[src];port_disconnect=1'>Disconnect from port</a><br>":null]
						[(/obj/mecha/verb/connect_to_port in src.verbs)?"<a href='?src=\ref[src];port_connect=1'>Connect to port</a><br>":null]
						</div>
						</div>
						<div class='wr'>
						<div class='header'>Permissions & Logging</div>
						<div class='links'>
						<a href='?src=\ref[src];toggle_id_upload=1'><span id='t_id_upload'>[add_req_access?"L":"Unl"]ock ID upload panel</span></a><br>
						<a href='?src=\ref[src];toggle_maint_access=1'><span id='t_maint_access'>[maint_access?"Forbid":"Permit"] maintenance protocols</span></a><br>
						[dna_link]
						<a href='?src=\ref[src];view_log=1'>View internal log</a><br>
						<a href='?src=\ref[src];change_name=1'>Change exosuit name</a><br>
						</div>
						</div>
						<div id='equipment_menu'>[get_equipment_menu()]</div>
						<hr>
						[(/obj/mecha/verb/eject in src.verbs)?"<a href='?src=\ref[src];eject=1'>Eject</a><br>":null]
						[(integratedpai && occupant && !ispAI(occupant))?"<a href='?src=\ref[src];eject_pai=1'>Eject pAI card</a><br>":null]
						"}
	return output

/obj/mecha/proc/get_equipment_menu() //outputs mecha html equipment menu
	var/output
	if(equipment.len)
		output += {"<div class='wr'>
						<div class='header'>Equipment</div>
						<div class='links'>"}
		for(var/obj/item/mecha_parts/mecha_equipment/W in equipment)
			output += "[W.name] <a href='?src=\ref[W];detach=1'>Detach</a><br>"

		output += {"<b>Available equipment slots:</b> [max_equip-equipment.len]
			</div></div>"}
	return output

/obj/mecha/proc/get_equipment_list() //outputs mecha equipment list in html
	if(!equipment.len)
		return
	var/output = "<b>Equipment:</b><div style=\"margin-left: 15px;\">"
	for(var/obj/item/mecha_parts/mecha_equipment/MT in equipment)
		output += "<div id='\ref[MT]'>[MT.get_equip_info()]</div>"
	output += "</div>"
	return output

//returns an equipment object if we have one of that type, useful since is_type_in_list won't return the object
//since is_type_in_list uses caching, this is a slower operation, so only use it if needed
/obj/mecha/proc/get_equipment(var/equip_type)
	for(var/obj/item/mecha_parts/mecha_equipment/ME in equipment)
		if(istype(ME,equip_type))
			return ME
	return null

/// Returns every attached module of exactly this type, not subtypes.
/obj/mecha/proc/get_equipment_of_exact_type(equip_type)
	. = list()
	for(var/obj/item/mecha_parts/mecha_equipment/E in equipment)
		if(E.type == equip_type)
			. += E

/obj/mecha/proc/get_log_html()
	var/output = "<html><head><title>[src.name] Log</title></head><body style='font: 13px 'Courier', monospace;'>"
	for(var/list/entry in log)
		output += {"<div style='font-weight: bold;'>[time2text(entry["time"],"DDD MMM DD hh:mm:ss")] [game_year]</div>
						<div style='margin-left:15px; margin-bottom:10px;'>[entry["message"]]</div>
						"}
	output += "</body></html>"
	return output

/obj/mecha/proc/output_access_dialog(obj/item/weapon/card/id/id_card, mob/user)
	if(!id_card || !user)
		return
	var/output = {"<html>
						<head><style>
						h1 {font-size:15px;margin-bottom:4px;}
						body {color: #00ff00; background: #000000; font-family:"Courier New", Courier, monospace; font-size: 12px;}
						a {color:#0f0;}
						</style>
						</head>
						<body>
						<h1>Following keycodes are present in this system:</h1>"}

	for(var/a in operation_req_access)
		output += "[get_access_desc(a)] - <a href='?src=\ref[src];del_req_access=[a];user=\ref[user];id_card=\ref[id_card]'>Delete</a><br>"

	output += "<a href='?src=\ref[src];del_all_req_access=1;user=\ref[user];id_card=\ref[id_card]'><br><b>Delete All</b></a><br>"

	output += "<hr><h1>Following keycodes were detected on portable device:</h1>"
	for(var/a in id_card.access)
		if(a in operation_req_access)
			continue
		if(!get_access_desc(a))
			continue //there's some strange access without a name
		output += "[get_access_desc(a)] - <a href='?src=\ref[src];add_req_access=[a];user=\ref[user];id_card=\ref[id_card]'>Add</a><br>"

	output += "<a href='?src=\ref[src];add_all_req_access=1;user=\ref[user];id_card=\ref[id_card]'><br><b>Add All</b></a><br>"

	output += {"<hr><a href='?src=\ref[src];finish_req_access=1;user=\ref[user];id_card=\ref[id_card]'>Finish</a> <font color='red'>(Warning! The ID upload panel will be locked. It can be unlocked only through Exosuit Interface.)</font>
		</body></html>"}
	user << browse(output, "window=exosuit_add_access")
	onclose(user, "exosuit_add_access")
	return

/obj/mecha/proc/output_maintenance_dialog(obj/item/weapon/card/id/id_card,mob/user)
	if(!id_card || !user)
		return
	var/output = {"<html>
						<head>
						<style>
						body {color: #00ff00; background: #000000; font-family:"Courier New", Courier, monospace; font-size: 12px;}
						a {padding:2px 5px; background:#32CD32;color:#000;display:block;margin:2px;text-align:center;text-decoration:none;}
						</style>
						</head>
						<body>
						[add_req_access?"<a href='?src=\ref[src];req_access=1;id_card=\ref[id_card];user=\ref[user]'>Edit operation keycodes</a>":null]
						[maint_access?"<a href='?src=\ref[src];maint_access=1;id_card=\ref[id_card];user=\ref[user]'>[state ? "Terminate" : "Initiate"] maintenance protocol</a>":null]
						[(state>0) ?"<a href='?src=\ref[src];set_internal_tank_valve=1;id_card=\ref[id_card];user=\ref[user]'>Set Cabin Air Pressure</a>\
						<a href='?src=\ref[src];eject=1'>Eject Occupant</a>":null]
						</body>
						</html>"}
	user << browse(output, "window=exosuit_maint_console")
	onclose(user, "exosuit_maint_console")
	return

// Whether a mob can use the maintenance and ID windows, which open when it swipes a card.
// It must still have that card, in any hand or pocket. As when swiping, the access can also come from the ID it wears.
/obj/mecha/proc/can_use_maintenance(mob/user, obj/item/weapon/card/id/id_card)
	if(!in_range(src, user) || user.incapacitated())
		return FALSE
	if(!id_card || !is_holder_of(user, id_card))
		to_chat(user, "<span class='warning'>You no longer have the ID you swiped.</span>")
		return FALSE
	if(!check_access(id_card, internals_req_access) && !internals_access_allowed(user))
		to_chat(user, "<span class='warning'>Invalid ID: Access denied.</span>")
		return FALSE
	return TRUE

/////////////////
///// Topic /////
/////////////////

/obj/mecha/Topic(href, href_list)
	..()
	if(href_list["update_content"])
		if(!is_mech_operator(usr))
			return
		send_byjax(usr,"exosuit.browser","content",src.get_stats_part())
		return
	if(href_list["close"])
		return
	if(usr.isUnconscious())
		return
	var/datum/topic_input/topic_filter = new /datum/topic_input(href,href_list)
	var/obj/item/weapon/card/id/id_card = locate(href_list["id_card"])
	if(!istype(id_card))
		id_card = null
	if(href_list["select_equip"])
		if(usr != src.occupant)
			return
		var/obj/item/mecha_parts/mecha_equipment/equip = locate(href_list["select_equip"]) in equipment
		if(equip)
			src.selected = equip
			src.occupant_message("You switch to [equip]")
			src.visible_message("[src] raises [equip]")
			send_byjax(src.occupant,"exosuit.browser","eq_list",src.get_equipment_list())
		return
	if(href_list["eject"])
		if(usr != src.occupant && (ispAI(usr) || get_dist(usr, src) > 1 || state != STATE_BOLTSEXPOSED))
			return
		go_out()
	if(href_list["eject_pai"])
		if(usr != src.occupant || ispAI(usr) || !integratedpai)
			return
		src.pai_release(src.pai_exit_turf())
		return
	if(href_list["toggle_lights"])
		if(!is_mech_operator(usr))
			return
		src.toggle_lights()
		return
	if (href_list["toggle_cursor"])
		if(usr != src.occupant)
			return
		src.toggle_cursor()
		return
	if(href_list["toggle_airtank"])
		if(!is_mech_operator(usr))
			return
		src.toggle_internal_tank()
		return
	if(href_list["rmictoggle"])
		if(usr != src.occupant)
			return
		radio.broadcasting = !radio.broadcasting
		send_byjax(src.occupant,"exosuit.browser","rmicstate",(radio.broadcasting?"Engaged":"Disengaged"))
		return
	if(href_list["rspktoggle"])
		if(usr != src.occupant)
			return
		radio.listening = !radio.listening
		send_byjax(src.occupant,"exosuit.browser","rspkstate",(radio.listening?"Engaged":"Disengaged"))
		return
	if(href_list["rfreq"])
		if(usr != src.occupant)
			return
		var/new_frequency = (radio.frequency + topic_filter.getNum("rfreq"))
		if (!radio.freerange || (radio.frequency < 1200 || radio.frequency > 1600))
			new_frequency = sanitize_frequency(new_frequency)
		radio.set_frequency(new_frequency)
		send_byjax(src.occupant,"exosuit.browser","rfreq","[format_frequency(radio.frequency)]")
		return
	if (href_list["subtoggle"])
		if(usr != src.occupant)
			return
		radio.subspace_transmission = !radio.subspace_transmission
		send_byjax(src.occupant,"exosuit.browser","substate",(radio.subspace_transmission?"Enabled":"Disabled"))
		return
	if(href_list["port_disconnect"])
		if(!is_mech_operator(usr))
			return
		src.disconnect_from_port()
		return
	if (href_list["port_connect"])
		if(!is_mech_operator(usr))
			return
		src.connect_to_port()
		return
	if (href_list["view_log"])
		if(usr != src.occupant)
			return
		src.occupant << browse(src.get_log_html(), "window=exosuit_log")
		onclose(occupant, "exosuit_log")
		return
	if (href_list["change_name"])
		if(usr != src.occupant)
			return
		var/newname = stripped_input(occupant,"Choose new exosuit name","Rename exosuit",initial(name),MAX_NAME_LEN)
		if(newname && trim(newname))
			name = newname
		else
			alert(occupant, "nope.avi")
		return
	if (href_list["toggle_id_upload"])
		if(usr != src.occupant)
			return
		add_req_access = !add_req_access
		send_byjax(src.occupant,"exosuit.browser","t_id_upload","[add_req_access?"L":"Unl"]ock ID upload panel")
		return
	if(href_list["toggle_maint_access"])
		if(usr != src.occupant)
			return
		if(state)
			occupant_message("<span class='red'>Maintenance protocols in effect.</span>")
			return
		maint_access = !maint_access
		send_byjax(src.occupant,"exosuit.browser","t_maint_access","[maint_access?"Forbid":"Permit"] maintenance protocols")
		return
	if(href_list["req_access"] && add_req_access)
		if(!can_use_maintenance(usr, id_card))
			return
		output_access_dialog(id_card, usr)
		return
	if(href_list["maint_access"] && maint_access)
		if(!can_use_maintenance(usr, id_card))
			return
		var/mob/user = usr
		if(user)
			if(state==STATE_BOLTSHIDDEN)
				state = STATE_BOLTSEXPOSED
				to_chat(user, "The securing bolts are now exposed.")
				log_message("Maintenance protocols engaged.")
				if(occupant)
					occupant_message("<span class='red'>Maintenance protocols engaged.</span>")
					occupant << sound('sound/mecha/mechlockdown.ogg',wait=0)
			else if(state==STATE_BOLTSEXPOSED)
				state = STATE_BOLTSHIDDEN
				to_chat(user, "The securing bolts are now hidden.")
				log_message("Maintenance protocols terminated.")
				if(occupant)
					occupant_message("Maintenance protocols terminated.")
					occupant << sound('sound/mecha/mechentry.ogg',wait=0)
			else
				to_chat(user, "You can't toggle maintenance mode with the securing bolts unfastened.")
			output_maintenance_dialog(id_card, user)
		return
	if(href_list["set_internal_tank_valve"] && state >=STATE_BOLTSEXPOSED)
		if(!can_use_maintenance(usr, id_card))
			return
		var/mob/user = usr
		if(user)
			var/new_pressure = input(user,"Input new output pressure","Pressure setting",internal_tank_valve) as num
			if(new_pressure > 0 && state >= STATE_BOLTSEXPOSED && can_use_maintenance(user, id_card))
				internal_tank_valve = new_pressure
				to_chat(user, "The internal pressure valve has been set to [internal_tank_valve]kPa.")
	if(href_list["add_req_access"] && add_req_access && id_card)
		if(!can_use_maintenance(usr, id_card))
			return
		var/new_access = topic_filter.getNum("add_req_access")
		if(new_access in id_card.access)
			operation_req_access |= new_access
		output_access_dialog(id_card, usr)
		return
	if(href_list["add_all_req_access"] && add_req_access && id_card)
		if(!can_use_maintenance(usr, id_card))
			return
		var/list/myaccess = id_card.access
		for(var/a in myaccess)
			operation_req_access |= a
		output_access_dialog(id_card, usr)
		return
	if(href_list["del_req_access"] && add_req_access && id_card)
		if(!can_use_maintenance(usr, id_card))
			return
		operation_req_access -= topic_filter.getNum("del_req_access")
		output_access_dialog(id_card, usr)
		return
	if(href_list["del_all_req_access"] && add_req_access && id_card)
		if(!can_use_maintenance(usr, id_card))
			return
		operation_req_access = list()
		output_access_dialog(id_card, usr)
		return
	if(href_list["finish_req_access"])
		if(!can_use_maintenance(usr, id_card))
			return
		add_req_access = 0
		usr << browse(null,"window=exosuit_add_access")
		return
	if(href_list["dna_lock"])
		if(usr != src.occupant)
			return
		// A pAI's DNA is its master's or none, so no sample is taken from it.
		if(!src.occupant || ispAI(src.occupant) || !src.occupant.dna)
			src.occupant_message("<span class='warning'>The DNA-lock cannot take a sample from this pilot.</span>")
			return
		if(src.occupant && (!istype(src.occupant, /obj/item/device/mmi/posibrain) || !istype(src.occupant, /obj/item/device/mmi)))
			src.dna = src.occupant.dna.unique_enzymes
			src.occupant_message("You feel a prick as the needle takes your DNA sample.")
		return
	if(href_list["reset_dna"])
		if(usr != src.occupant)
			return
		src.dna = null
	if(href_list["repair_int_control_lost"])
		if(usr != src.occupant)
			return
		src.occupant_message("Recalibrating coordination system.")
		src.log_message("Recalibration of coordination system started.")
		if(!do_after(usr, src, 10 SECONDS, needhand = FALSE))
			src.occupant_message("<span class='red'>Recalibration failed.</span>")
			src.log_message("Recalibration of coordination system failed with 1 error.",1)
			return
		src.clearInternalDamage(MECHA_INT_CONTROL_LOST)
		src.occupant_message("<span class='notice'>Recalibration successful.</span>")
		src.log_message("Recalibration of coordination system finished with 0 errors.")

	//debug
	/*
	if(href_list["debug"])
		if(href_list["set_i_dam"])
			setInternalDamage(topic_filter.getNum("set_i_dam"))
		if(href_list["clear_i_dam"])
			clearInternalDamage(topic_filter.getNum("clear_i_dam"))
		return
	*/

/*

	if (href_list["ai_take_control"])
		var/mob/living/silicon/ai/AI = locate(href_list["ai_take_control"])
		var/duration = text2num(href_list["duration"])
		var/mob/living/silicon/ai/O = new /mob/living/silicon/ai(src)
		var/cur_occupant = src.occupant
		O.invisibility = 0
		O.canmove = 1
		O.name = AI.name
		O.real_name = AI.real_name
		O.anchored = 1
		O.aiRestorePowerRoutine = 0
		O.control_disabled = 1 // Can't control things remotely if you're stuck in a card!
		O.laws = AI.laws
		O.stat = AI.stat
		O.oxyloss = AI.getOxyLoss()
		O.fireloss = AI.getFireLoss()
		O.bruteloss = AI.getBruteLoss()
		O.toxloss = AI.toxloss
		O.updatehealth()
		src.occupant = O
		if(AI.mind)
			AI.mind.transfer_to(O)
		AI.name = "Inactive AI"
		AI.real_name = "Inactive AI"
		AI.icon_state = "ai-empty"
		spawn(duration)
			AI.name = O.name
			AI.real_name = O.real_name
			if(O.mind)
				O.mind.transfer_to(AI)
			AI.control_disabled = 0
			AI.laws = O.laws
			AI.oxyloss = O.getOxyLoss()
			AI.fireloss = O.getFireLoss()
			AI.bruteloss = O.getBruteLoss()
			AI.toxloss = O.toxloss
			AI.updatehealth()
			del(O)
			if (!AI.stat)
				AI.icon_state = "ai"
			else
				AI.icon_state = "ai-crash"
			src.occupant = cur_occupant
*/
	return
