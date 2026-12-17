//This file was auto-corrected by findeclaration.exe on 25.5.2012 20:42:31

/obj/machinery/computer/card
	name = "Identification Computer"
	desc = "Terminal for programming Nanotrasen employee ID cards to access parts of the station."
	icon_state = "id"
	req_access = list(access_change_ids)
	circuit = "/obj/item/weapon/circuitboard/card"
	var/obj/item/weapon/card/id/modify = null
	var/mode = 0.0
	var/printing = null
	var/list/card_skins = list(
		"data",
		"id",
		"gold",
		"silver",
		"centcom_old",
		"centcom",
		"HoS",
		"CMO",
		"RD",
		"CE",
		"security",
		"medical",
		"research",
		"engineering",
		"cargo",
		"clown",
		"mime",
		"trader",
		"syndie" // yes no?
	)

	var/list/cent_card_skins = list(
		"data",
		"id",
		"centcom_old",
		"centcom",
		"syndie",
		"deathsquad",
		"creed",
		"ERT_leader",
		"ERT_security",
		"ERT_engineering",
		"ERT_medical",
		"ERT_empty",
		"TDred",
		"TDgreen",
	)

	light_color = LIGHT_COLOR_BLUE

/obj/machinery/computer/card/proc/is_centcom()
	return istype(src, /obj/machinery/computer/card/centcom)

/obj/machinery/computer/card/proc/is_authenticated()
	return scan ? check_access(scan) : 0

/obj/machinery/computer/card/proc/get_target_rank()
	return modify && modify.assignment ? modify.assignment : "Unassigned"

/obj/machinery/computer/card/proc/format_jobs(list/jobs,region)
	if(modify && modify.dchip && modify.dchip.stamped.len)
		for(var/stamptype in modify.dchip.stamped)
			if(region == stamptype2region[stamptype] || (stamptype2region[stamptype] == 6 && region == 7))
				return list()
	var/list/formatted = list()
	for(var/job in jobs)
		formatted.Add(list(list(
			"display_name" = replacetext(job, " ", "&nbsp;"),
			"target_rank" = get_target_rank(),
			"job" = job)))

	return formatted

/obj/machinery/computer/card/proc/format_card_skins(list/card_skins)
	var/list/formatted = list()
	for(var/skin in card_skins)
		if(modify && modify.dchip && modify.dchip.stamped.len && skin == "gold")
			continue
		formatted.Add(list(list(
			"display_name" = replacetext(skin, " ", "&nbsp;"),
			"skin" = skin)))

	return formatted

/obj/machinery/computer/card/verb/eject_id()
	set category = "Object"
	set name = "Eject ID Card"
	set src in oview(1)

	if(!usr || usr.isUnconscious() || usr.lying)
		return

	if(!usr.dexterity_check())
		to_chat(usr, "<span class='warning'>You don't have the dexterity to do this!</span>")
		return

	if(scan)
		to_chat(usr, "You remove \the [scan] from \the [src].")
		scan.forceMove(get_turf(src))
		if(Adjacent(usr) && !usr.get_active_hand())
			usr.put_in_hands(scan)
		scan = null
	else if(modify)
		to_chat(usr, "You remove \the [modify] from \the [src].")
		modify.forceMove(get_turf(src))
		if(Adjacent(usr) && !usr.get_active_hand())
			usr.put_in_hands(modify)
		modify = null
	else
		to_chat(usr, "There is nothing to remove from the console.")
	return

/obj/machinery/computer/card/attackby(obj/item/weapon/card/id/id_card, mob/user)
	if(!istype(id_card))
		return ..()

	//Past this point, we are for sure inserting an ID.
	if(!user.dexterity_check()) //Since we can't remove the ID, let's not put it in, to prevent tragic ID stuckness.
		to_chat(user, "<span class='warning'>You don't have the dexterity to do this!</span>")
		return
	if(id_card.loc == src) //With telekinesis, someone can retain the reference to a card after it's put inside via TKgrab, thus attacking us with a card we already had
		return

	if(!is_centcom() && !scan && (access_change_ids in id_card.access))
		if(user.drop_item(id_card, src))
			scan = id_card
	else if(is_centcom() && !scan && ((access_cent_creed in id_card.access) || (access_cent_captain in id_card.access)))
		if(user.drop_item(id_card, src))
			scan = id_card
	else if(!modify)
		if(user.drop_item(id_card, src))
			modify = id_card

	SStgui.update_uis(src)
	attack_hand(user)

/obj/machinery/computer/card/attack_paw(var/mob/user as mob)
	return attack_hand(user)

/obj/machinery/computer/card/attack_hand(mob/user as mob)
	if(..())
		return
	if(stat & (NOPOWER|BROKEN|FORCEDISABLE))
		return
	tgui_interact(user)

/obj/machinery/computer/card/tgui_interact(mob/user, datum/tgui/ui)
	if(stat & (NOPOWER|BROKEN|FORCEDISABLE))
		return
	user.set_machine(src)
	ui = SStgui.try_update_ui(user, src, ui)
	if (!ui)
		ui = new(user, src, "IdentificationComputer", src.name)
		ui.open()

/obj/machinery/computer/card/ui_data(mob/user)
	var/list/data = list()
	data["src"] = "\ref[src]"
	data["station_name"] = station_name()
	data["mode"] = mode
	data["printing"] = printing
	data["manifest"] = data_core ? data_core.get_manifest(0) : null
	data["target_name"] = modify ? modify.name : "-----"
	data["target_owner"] = modify && modify.registered_name ? modify.registered_name : "-----"
	data["target_rank"] = get_target_rank()
	data["scan_name"] = scan ? scan.name : "-----"
	data["authenticated"] = is_authenticated()
	data["has_modify"] = !!modify
	data["account_number"] = modify ? modify.associated_account_number : null
	data["target_bio"] = (modify && modify.dna_hash == "\[UNSET\]") ? "Undetected - Use Body Scanner" : "Detected"
	data["centcom_access"] = is_centcom()
	data["all_centcom_access"] = null
	data["regions"] = null

	data["head_jobs"] = format_jobs(command_positions,5)
	data["engineering_jobs"] = format_jobs(engineering_positions,4)
	data["medical_jobs"] = format_jobs(medical_positions,2)
	data["science_jobs"] = format_jobs(science_positions,3)
	data["security_jobs"] = format_jobs(security_positions,1)
	data["cargo_jobs"] = format_jobs(cargo_positions,7)
	data["civilian_jobs"] = format_jobs(civilian_positions,6)
	data["centcom_jobs"] = format_jobs(get_all_centcom_jobs())
	data["card_skins"] = format_card_skins(card_skins)
	data["cent_card_skins"] = format_card_skins(cent_card_skins)

	if(modify)
		data["current_skin"] = modify.icon_state

	if (modify && is_centcom())
		var/list/all_centcom_access = list()
		for(var/access in get_all_centcom_access())
			if (get_centcom_access_desc(access))
				all_centcom_access.Add(list(list(
					"desc" = replacetext(get_centcom_access_desc(access), " ", "&nbsp"),
					"ref" = access,
					"allowed" = (access in modify.access) ? 1 : 0)))

		data["all_centcom_access"] = all_centcom_access
	else if (modify)
		var/list/regions = list()
		for(var/i = 1; i <= 7; i++)
			var/list/accesses = list()
			var/addaccess = TRUE
			if(modify.dchip && modify.dchip.stamped.len)
				for(var/stamptype in modify.dchip.stamped)
					if(i == stamptype2region[stamptype] || (stamptype2region[stamptype] == 6 && i == 7))
						addaccess = FALSE
						break
			if(addaccess)
				for(var/access in get_region_accesses(i))
					if (get_access_desc(access))
						accesses.Add(list(list(
							"desc" = replacetext(get_access_desc(access), " ", "&nbsp"),
							"ref" = access,
							"allowed" = (access in modify.access) ? 1 : 0)))

			regions.Add(list(list(
				"name" = get_region_accesses_name(i),
				"accesses" = accesses)))

		data["regions"] = regions
	return data

/obj/machinery/computer/card/ui_act(action, list/params, datum/tgui/ui, datum/ui_state/state)
	. = ..()
	if(.)
		return

	switch(action)
		if ("modify")
			if (modify)
				data_core.manifest_modify(modify.registered_name, modify.assignment)
				modify.name = text("[modify.registered_name]'s ID Card ([modify.assignment])")
				modify.forceMove(get_turf(src))
				if(Adjacent(usr) && !usr.get_active_hand())
					usr.put_in_hands(modify)
				modify = null
			else
				var/obj/item/I = usr.get_active_hand()
				if (istype(I, /obj/item/weapon/card/id))
					if(usr.drop_item(I, src))
						modify = I

		if ("scan")
			if(scan)
				scan.forceMove(get_turf(src))
				if(Adjacent(usr) && !usr.get_active_hand())
					usr.put_in_hands(scan)
				scan = null
			else
				var/obj/item/I = usr.get_active_hand()
				if (istype(I, /obj/item/weapon/card/id))
					if(usr.drop_item(I, src))
						scan = I

		if("access")
			if(!isnull(params["allowed"]))
				if(is_authenticated() && modify)
					var/access_type = text2num(params["access_target"])
					var/access_allowed = text2num(params["allowed"])
					if(access_type in (is_centcom() ? get_all_centcom_access() : get_all_accesses()))
						modify.access -= access_type
						if(!access_allowed)
							var/canadd = TRUE
							if(modify.dchip && modify.dchip.stamped.len)
								for(var/stamptype in modify.dchip.stamped)
									if(access_type in get_region_accesses(stamptype2region[stamptype]))
										canadd = FALSE
										break
							if(canadd)
								modify.access += access_type
		if("skin")
			if(is_authenticated() && modify)
				var/skin_target = params["skin_target"]
				var/list/allowed_skins = is_centcom() ? (card_skins + cent_card_skins) : card_skins
				if(skin_target in allowed_skins)
					if(!(modify.dchip && modify.dchip.stamped.len && skin_target == "gold"))
						modify.icon_state = skin_target

		if ("assign")
			if (is_authenticated() && modify)
				var/t1 = params["assign_target"]
				if(t1 == "Custom")
					var/temp_t = tgui_input_text(usr, "Enter a custom job assignment.", "Assignment", null, 45)
					if(isnull(temp_t) || !can_act(usr) || !is_authenticated() || !modify)
						return TRUE
					temp_t = copytext(sanitize(temp_t), 1, 45)
					if(!temp_t)
						return TRUE
					modify.assignment = temp_t
					if (!(temp_t in all_jobs_txt))
						var/new_dept = tgui_input_list(usr, "Choose the departement this job belongs to.", "Assignment", departement_list)
						if (new_dept && can_act(usr) && is_authenticated() && modify)
							for (var/list/L in list(data_core.general, data_core.medical, data_core.security,data_core.locked))
								if (L.len)
									var/datum/data/record/R = find_record("name", modify.registered_name, L)
									if (R)
										R.fields["override_dept"] = new_dept

				else
					var/list/access = list()
					var/canadd = TRUE
					if(is_centcom())
						access = get_centcom_access(t1)
					else
						var/datum/job/jobdatum
						for(var/jobtype in typesof(/datum/job))
							var/datum/job/J = new jobtype
							if(ckey(J.title) == ckey(t1))
								jobdatum = J
								break
						if(!jobdatum)
							to_chat(usr, "<span class='warning'>No log exists for this job: [t1]</span>")
							return TRUE

						access = jobdatum.get_access()
						if(modify.dchip && modify.dchip.stamped.len)
							for(var/stamptype in modify.dchip.stamped)
								if(jobdatum.title in get_region_accesses_positions(stamptype2region[stamptype]))
									canadd = FALSE
									break

					if(canadd)
						modify.access = access
						modify.assignment = t1
						modify.rank = t1

		if ("reg")
			if (is_authenticated() && modify)
				if ((in_range(src, usr) || (istype(usr, /mob/living/silicon))) && istype(loc, /turf))
					var/temp_name = reject_bad_name(params["reg"])
					if(temp_name)
						modify.registered_name = temp_name
						modify.name = "[modify.registered_name]'s ID Card ([modify.assignment])"
					else
						src.visible_message("<span class='notice'>[src] buzzes rudely.</span>")
					modify.update_virtual_wallet()
			return TRUE

		if ("account")
			if (is_authenticated() && modify)
				if ((in_range(src, usr) || (istype(usr, /mob/living/silicon))) && istype(loc, /turf))
					var/account_num = text2num(params["account"])
					if(!isnum(account_num))
						return TRUE
					var/datum/money_account/MA = get_money_account(account_num)
					if(!MA)
						to_chat(usr, "<span class='warning'>That account number was invalid.</span>")
						return TRUE
					if(MA.hidden)
						to_chat(usr, "<span class='warning'>That account number is reserved.</span>")
						return TRUE
					modify.associated_account_number = account_num
			return TRUE

		if ("mode")
			mode = text2num(params["mode_target"])
			return TRUE

		if ("print")
			if (!printing)
				printing = 1
				spawn(50)
					printing = null
					SStgui.update_uis(src)

					var/obj/item/weapon/paper/P = new(loc)
					if (mode)
						P.name = text("crew manifest ([])", worldtime2text())
						P.info = {"<h4>Crew Manifest</h4>
							<br>
							[data_core ? data_core.get_manifest(0) : ""]
						"}
					else if (modify)
						P.name = "access report"
						P.info = {"<h4>Access Report</h4>
							<u>Prepared By:</u> [scan?.registered_name ? scan.registered_name : "Unknown"]<br>
							<u>For:</u> [modify.registered_name ? modify.registered_name : "Unregistered"]<br>
							<hr>
							<u>Assignment:</u> [modify.assignment]<br>
							<u>Account Number:</u> #[modify.associated_account_number]<br>
							<u>Blood Type:</u> [modify.blood_type]<br>
							<u>DNA:</u> [modify.dna_hash]<br>
							<u>Fingerprint:</u> [modify.fingerprint_hash]<br><br>
							<u>Access:</u><br>
						"}

						P.info += "<ul>"
						for(var/A in modify.access)
							P.info += "<li>[get_access_desc(A)]</li>"
						P.info += "</ul>"
			return TRUE

	if (modify)
		modify.name = text("[modify.registered_name]'s ID Card ([modify.assignment])")

	return TRUE

/obj/machinery/computer/card/kick_act(mob/living/H)
	..()
	if(modify)
		if(prob(50))
			modify.forceMove(get_turf(src))
			visible_message("<span class='notice'>\A [modify] pops out of \the [src]!</span>")
			modify = null

/obj/machinery/computer/card/centcom
	name = "CentCom Identification Computer"
	circuit = "/obj/item/weapon/circuitboard/card/centcom"
	req_access = list(
		access_cent_creed,
		access_cent_captain,
		)
