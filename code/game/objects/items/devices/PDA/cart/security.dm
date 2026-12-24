/obj/item/weapon/cartridge/security
	name = "\improper R.O.B.U.S.T. Cartridge"
	icon_state = "cart-s"
	radio_type = /obj/item/radio/integrated/signal/bot/beepsky
	starting_apps = list(
		/datum/pda_app/cart/security_records,
		/datum/pda_app/cart/citations,
		/datum/pda_app/cart/scanner/hailer,
		/datum/pda_app/cart/secbot,
	)

/datum/pda_app/cart/citations
	name = "Citations"
	desc = "Issue Official Cautions and Fines, and review the station's citation log."
	category = "Security Functions"
	icon = "pda_cuffs"
	var/datum/citation/active_citation = null
	var/next_print_allowed = 0

/datum/pda_app/cart/citations/get_dat(var/mob/user)
	var/dat = "<h4><span class='pda_icon pda_cuffs'></span> Citation Log</h4>"
	switch(mode)
		if(0)
			dat += "<a href='byond://?src=\ref[src];action=caution'>Issue Caution</a> | <a href='byond://?src=\ref[src];action=fine'>Issue Fine</a><br><br>"
			if(!all_citations.len)
				dat += "No citations on file.<br>"
			for(var/datum/citation/C in all_citations)
				dat += "<a href='byond://?src=\ref[src];action=view;target=\ref[C]'>[C.issue_time] - [C.type_label()] ([C.status_label()]) - [html_encode(C.recipient_name)]</a><br>"
		if(1)
			if(!active_citation)
				dat += "Citation not found.<br>"
			else
				dat += active_citation.render_info()
				dat += "<br>"
				if(istype(active_citation, /datum/citation/fine))
					var/datum/citation/fine/F = active_citation
					if(F.fine_status == FINE_STATUS_PENDING)
						dat += "<a href='byond://?src=\ref[src];action=approve'>Approve</a> | "
					if(F.fine_status == FINE_STATUS_APPEALED && F.can_void(pda_device.id, user))
						dat += "<a href='byond://?src=\ref[src];action=deny'>Deny Appeal</a> | "
					if(F.can_void(pda_device.id, user))
						dat += "<a href='byond://?src=\ref[src];action=void'>[F.fine_status == FINE_STATUS_APPEALED ? "Grant Appeal (Void)" : "Void"]</a> | "
					if(F.can_file_appeal(pda_device.id, user))
						dat += "<a href='byond://?src=\ref[src];action=appeal'>Appeal</a> | "
				dat += "<a href='byond://?src=\ref[src];action=print'>Print Copy</a> | "
			dat += "<a href='byond://?src=\ref[src];action=list'>Back to list</a>"
	return dat

/datum/pda_app/cart/citations/Topic(href, href_list)
	if(..())
		return
	var/mob/living/U = usr
	switch(href_list["action"])
		if("list")
			mode = 0
			active_citation = null
		if("view")
			active_citation = locate(href_list["target"]) in all_citations
			mode = 1
		if("caution")
			issue_caution(U)
		if("fine")
			issue_fine(U)
		if("approve")
			approve_active(U)
		if("void")
			void_active(U)
		if("appeal")
			appeal_active(U)
		if("deny")
			deny_active(U)
		if("print")
			print_active(U)
	refresh_pda()

/datum/pda_app/cart/citations/proc/issue_caution(var/mob/living/U)
	if(!has_citation_access(U, pda_device.id))
		to_chat(U, "<span class='warning'>You need security access to do this.</span>")
		return
	var/cit_recipient = copytext(citation_clean_text(input(U, "Recipient name:", "Citations", "") as text),1,MAX_NAME_LEN)
	if(!pda_device.can_use(U) || !length(cit_recipient))
		return
	var/cit_reason = copytext(citation_clean_text(input(U, "Reason:", "Citations", "") as message, allow_newlines = TRUE),1,MAX_MESSAGE_LEN)
	if(!pda_device.can_use(U) || !length(trim(cit_reason)) || !has_citation_access(U, pda_device.id))
		return
	active_citation = new /datum/citation(U, pda_device.id, cit_recipient, cit_reason)
	mode = 1

/datum/pda_app/cart/citations/proc/issue_fine(var/mob/living/U)
	if(!has_citation_access(U, pda_device.id))
		to_chat(U, "<span class='warning'>You need security access to do this.</span>")
		return
	var/datum/money_account/recipient_account = citation_pick_fine_recipient(U)
	if(!recipient_account || !pda_device.can_use(U))
		return
	var/cit_reason = copytext(citation_clean_text(input(U, "Reason:", "Citations", "") as message, allow_newlines = TRUE),1,MAX_MESSAGE_LEN)
	if(!pda_device.can_use(U) || !length(trim(cit_reason)))
		return
	var/cit_amount = round(input(U, "Fine amount ($):", "Citations", 50) as num)
	if(!cit_amount || cit_amount <= 0 || !pda_device.can_use(U) || !has_citation_access(U, pda_device.id))
		return
	if(cit_amount > FINE_MAX_AMOUNT)
		to_chat(U, "<span class='warning'>Fines cannot exceed $[FINE_MAX_AMOUNT].</span>")
		return
	var/datum/citation/fine/F = new(U, pda_device.id, recipient_account, cit_reason, cit_amount)
	if(F.can_approve(pda_device.id, U))
		F.approve(U, pda_device.id)
	active_citation = F
	mode = 1

/datum/pda_app/cart/citations/proc/approve_active(var/mob/living/U)
	if(!istype(active_citation, /datum/citation/fine))
		return
	var/datum/citation/fine/F = active_citation
	if(F.fine_status != FINE_STATUS_PENDING)
		return
	if(!F.can_approve(pda_device.id, U))
		to_chat(U, "<span class='warning'>You don't have the access to approve a fine this size.</span>")
		return
	F.approve(U, pda_device.id)

/datum/pda_app/cart/citations/proc/void_active(var/mob/living/U)
	if(!istype(active_citation, /datum/citation/fine))
		return
	var/datum/citation/fine/F = active_citation
	if(F.fine_status == FINE_STATUS_VOIDED)
		to_chat(U, "<span class='warning'>This fine's status has changed.</span>")
		return
	if(!F.can_void(pda_device.id, U))
		to_chat(U, "<span class='warning'>You need head of security, captain, or full access to void a fine.</span>")
		return
	var/void_reason = copytext(citation_clean_text(input(U, "Reason for voiding this fine:", "Citations", "") as message, allow_newlines = TRUE),1,MAX_MESSAGE_LEN)
	if(!pda_device.can_use(U) || !length(trim(void_reason)))
		return
	if(F.fine_status == FINE_STATUS_VOIDED)
		to_chat(U, "<span class='warning'>This fine's status has changed.</span>")
		return
	if(!F.can_void(pda_device.id, U))
		to_chat(U, "<span class='warning'>You need head of security, captain, or full access to void a fine.</span>")
		return
	F.void(U, pda_device.id, void_reason)

/datum/pda_app/cart/citations/proc/appeal_active(var/mob/living/U)
	if(!istype(active_citation, /datum/citation/fine))
		return
	var/datum/citation/fine/F = active_citation
	if((F.fine_status != FINE_STATUS_PENDING && F.fine_status != FINE_STATUS_UNPAID) || F.appeal_denied)
		to_chat(U, "<span class='warning'>This fine's status has changed.</span>")
		return
	if(!F.can_file_appeal(pda_device.id, U))
		to_chat(U, "<span class='warning'>You need Internal Affairs access to file an appeal.</span>")
		return
	var/appeal_reason = copytext(citation_clean_text(input(U, "Reason for appeal:", "Citations", "") as message, allow_newlines = TRUE),1,MAX_MESSAGE_LEN)
	if(!pda_device.can_use(U) || !length(trim(appeal_reason)))
		return
	if((F.fine_status != FINE_STATUS_PENDING && F.fine_status != FINE_STATUS_UNPAID) || F.appeal_denied)
		to_chat(U, "<span class='warning'>This fine's status has changed.</span>")
		return
	if(!F.can_file_appeal(pda_device.id, U))
		to_chat(U, "<span class='warning'>You need Internal Affairs access to file an appeal.</span>")
		return
	F.file_appeal(U, pda_device.id, appeal_reason)

/datum/pda_app/cart/citations/proc/deny_active(var/mob/living/U)
	if(!istype(active_citation, /datum/citation/fine))
		return
	var/datum/citation/fine/F = active_citation
	if(F.fine_status != FINE_STATUS_APPEALED)
		to_chat(U, "<span class='warning'>This fine's status has changed.</span>")
		return
	if(!F.deny_appeal(U, pda_device.id))
		to_chat(U, "<span class='warning'>You need head of security, captain, or full access to resolve an appeal.</span>")

/datum/pda_app/cart/citations/proc/print_active(var/mob/living/U)
	if(!active_citation)
		return
	if(world.time < next_print_allowed)
		to_chat(U, "<span class='warning'>The printer is still warming up.</span>")
		return
	next_print_allowed = world.time + CITATION_PRINT_COOLDOWN
	playsound(U, 'sound/effects/dotmatrixprinter.ogg', 40, 1)
	var/obj/item/weapon/paper/citation/P = active_citation.print_copy(get_turf(U))
	U.put_in_hands(P)

/datum/pda_app/cart/security_records
	name = "Security Records"
	desc = "Access the crew security records history."
	category = "Security Functions"
	icon = "pda_cuffs"
	var/datum/data/record/active1 = null //General
	var/datum/data/record/active2 = null //Security

/datum/pda_app/cart/security_records/get_dat(var/mob/user)
	var/menu = ""
	switch(mode)
		if (0)
			menu = "<h4><span class='pda_icon pda_cuffs'></span> Security Record List</h4>"
			if(!isnull(data_core.general))
				for (var/datum/data/record/R in sortRecord(data_core.general))
					menu += "<a href='byond://?src=\ref[src];Security Records=\ref[R]'>[R.fields["id"]]: [R.fields["name"]]<br>"

			menu += "<br>"
		if(1)
			menu = "<h4><span class='pda_icon pda_cuffs'></span> Security Record</h4>"

			if (istype(active1, /datum/data/record) && (active1 in data_core.general))

				menu += {"Name: [active1.fields["name"]] ID: [active1.fields["id"]]<br>
					Sex: [active1.fields["sex"]]<br>
					Age: [active1.fields["age"]]<br>
					Rank: [active1.fields["rank"]]<br>
					Fingerprint: [active1.fields["fingerprint"]]<br>
					Physical Status: [active1.fields["p_stat"]]<br>
					Mental Status: [active1.fields["m_stat"]]<br>"}
			else
				menu += "<b>Record Lost!</b><br>"


			menu += {"<br>
				<h4><span class='pda_icon pda_cuffs'></span> Security Data</h4>"}
			if (istype(active2, /datum/data/record) && (active2 in data_core.security))

				menu += {"Criminal Status: [active2.fields["criminal"]]<br>
					Important Notes:<br>
					[active2.fields["notes"]]
					Comments/Log:<br>"}
				var/counter = 1
				while(active2.fields["com_[counter]"])
					menu += "[active2.fields["com_[counter]"]]<BR>"
					counter++

			else
				menu += "<b>Record Lost!</b><br>"

			menu += "<br>"
	return menu

/datum/pda_app/cart/security_records/Topic(href, href_list)
	if(..())
		return
	if(href_list["Security Records"])
		var/datum/data/record/R = locate(href_list["Security Records"])
		var/datum/data/record/S = locate(href_list["Security Records"])
		mode = 1
		if (R in data_core.general)
			for (var/datum/data/record/E in data_core.security)
				if ((E.fields["name"] == R.fields["name"] || E.fields["id"] == R.fields["id"]))
					S = E
					break
			active1 = R
			active2 = S
	refresh_pda()

/datum/pda_app/cart/scanner/hailer
	base_name = "Integrated Hailer"
	desc = "Used to hail a criminal to a you."
	category = "Security Functions"
	icon = "pda_signaler"

/datum/pda_app/cart/scanner/hailer/afterattack(atom/A, mob/user, proximity_flag)
	if(!cart_device.integ_hailer)
		return
	cart_device.integ_hailer.cant_drop = 1
	cart_device.integ_hailer.afterattack(A, user, proximity_flag)

/datum/pda_app/cart/secbot
	name = "Security Bot Access"
	desc = "Used to control a secbot."
	category = "Security Functions"
	icon = "pda_cuffs"

/datum/pda_app/cart/secbot/get_dat(var/mob/user)
	var/dat = ""
	if (!cart_device)
		dat += {"<span class='pda_icon pda_cuffs'></span> Could not find radio peripheral connection <br/>"}
		return
	if (!istype(cart_device.radio, /obj/item/radio/integrated/signal/bot/beepsky))
		dat += {"<span class='pda_icon pda_cuffs'></span> Commlink bot error <br/>"}
		return
	dat += {"<span class='pda_icon pda_cuffs'></span><b>Securitron Interlink</b><br/>"}
	dat += {"<ul>"}
	for (var/obj/machinery/bot/secbot/seccie in bots_list)
		if (seccie.z != user.z)
			continue
		dat += {"<li>
				<i>[seccie]</i>: [seccie.return_status()] in [get_area_name(seccie)] <br/>
				<a href='?src=\ref[cart_device.radio];bot=\ref[seccie];command=summon;user=\ref[user]'>[seccie.summoned ? "Halt" : "Summon"]</a> <br/>
				<a href='?src=\ref[cart_device.radio];bot=\ref[seccie];command=switch_power;user=\ref[user]'>Turn [seccie.on ? "off" : "on"]</a> <br/>
				Auto-patrol: <a href='?src=\ref[cart_device.radio];bot=\ref[seccie];command=auto_patrol;user=\ref[user]'>[seccie.auto_patrol ? "Enabled" : "Disabled"]</a> <br/>
				Arrest for no ID: <a href='?src=\ref[cart_device.radio];bot=\ref[seccie];command=arrest_for_ids;user=\ref[user]'>[seccie.idcheck ? "Yes" : "No"]</a> <br/>
				</li>"}
	for (var/obj/machinery/bot/ed209/seccie in bots_list)
		dat += {"<li>
				<i>[seccie]</i>: [seccie.return_status()] in [get_area_name(seccie)] <br/>
				<a href='?src=\ref[cart_device.radio];bot=\ref[seccie];command=summon;user=\ref[user]'>[seccie.summoned ? "Halt" : "Summon"]</a> <br/>
				Auto-patrol: <a href='?src=\ref[cart_device.radio];bot=\ref[seccie];command=auto_patrol;user=\ref[user]'>[seccie.auto_patrol ? "Enabled" : "Disabled"]</a> <br/>
				Arrest for no ID: <a href='?src=\ref[cart_device.radio];bot=\ref[seccie];command=arrest_for_ids;user=\ref[user]'>[seccie.idcheck ? "Yes" : "No"]</a> <br/>
				</li>"}
	dat += {"</ul>"}
	return dat

/obj/item/weapon/cartridge/detective
	name = "\improper D.E.T.E.C.T. Cartridge"
	icon_state = "cart-s"
	starting_apps = list(
		/datum/pda_app/cart/medical_records,
		/datum/pda_app/cart/scanner/medical,
        /datum/pda_app/cart/medbot,
		/datum/pda_app/cart/security_records,
		/datum/pda_app/cart/citations,
		/datum/pda_app/cart/scanner/hailer,
		/datum/pda_app/cart/secbot,
	)

/*/datum/pda_app/cart/scanner/detective
	base_name = "Forensic Scanner"
	desc = "Used to detect fingerprints or DNA on items."
	category = "Security Functions"
	var/list/stored_data = list()

/datum/pda_app/cart/scanner/detective/attack(mob/living/carbon/C, mob/living/user as mob)
	if (istype(C))
		if (!istype(C:dna, /datum/dna))
			to_chat(user, "<span class='notice'>No fingerprints found on [C]</span>")
		else if(!istype(C, /mob/living/carbon/monkey))
			if(!isnull(C:gloves))
				to_chat(user, "<span class='notice'>No fingerprints found on [C]</span>")
		else
			to_chat(user, text("<span class='notice'>[C]'s Fingerprints: [md5(C.dna.uni_identity)]</span>"))
		if ( !(C:blood_DNA) )
			to_chat(user, "<span class='notice'>No blood found on [C]</span>")
			if(C:blood_DNA)
				QDEL_NULL(C:blood_DNA)
		else
			to_chat(user, "<span class='notice'>Blood found on [C]. Analysing...</span>")
			spawn(15)
				for(var/blood in C:blood_DNA)
					to_chat(user, "<span class='notice'>Blood type: [C:blood_DNA[blood]]\nDNA: [blood]</span>")*/

/obj/item/weapon/cartridge/lawyer
	name = "\improper P.R.O.V.E. Cartridge"
	icon_state = "cart-s"
	fax_pings = TRUE
	starting_apps = list(
		/datum/pda_app/cart/security_records,
		/datum/pda_app/cart/citations,
		/datum/pda_app/cart/scanner/hailer,
		/datum/pda_app/cart/secbot,
	)
