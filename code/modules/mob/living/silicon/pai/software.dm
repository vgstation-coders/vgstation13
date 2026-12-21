// TODO:


/mob/living/silicon/pai/var/list/available_software = list(
															SOFT_FL = 10,
															SOFT_RT = 10,
															SOFT_RS = 10,
															SOFT_VE = 10,

															SOFT_WJ = 30,
															SOFT_CS = 30,
															SOFT_FS = 30,
															SOFT_UT = 30,
															SOFT_MS = 30, //records + HUD
															SOFT_SS = 30, //records + HUD
															SOFT_AS = 5,
															SOFT_ME = 10,
															SOFT_MECH = 50,
															SOFT_PS = 10,
															SOFT_XS = 10,
															SOFT_HM = 25

															)


/mob/living/silicon/pai/verb/paiInterface()
	set category = "pAI Commands"
	set name = "Software Interface"
	var/dat = ""
	var/left_part = ""
	var/right_part = softwareMenu()
	set_machine(src)

	if(temp)
		left_part = temp
	else if(isDead())						// Show some flavor text if the pAI is dead
		left_part = "<b><font color=red>ÈRrÖR Ða†Ä ÇÖRrÚþ†Ìoñ</font></b>"
		right_part = "<pre>Program index hash not found</pre>"

	else
		switch(screen)							// Determine which interface to show here
			if("main")
				left_part = ""
			if("directives")
				left_part = directives()
			if(SOFT_DM)
				left_part = pdamessage()
			if(SOFT_BY)
				left_part = downloadSoftware()
			if(SOFT_UN)
				left_part = uninstallSoftware()
			if(SOFT_CM)
				left_part = softwareManifest()
			if(SOFT_MS)
				left_part = softwareMedicalRecord()
			if(SOFT_SS)
				left_part = softwareSecurityRecord()
			if(SOFT_UT)
				left_part = softwareTranslator()
			if(SOFT_AS)
				left_part = softwareAtmo()
			if(SOFT_WJ)
				left_part = softwareDoor()
			if(SOFT_CS)
				left_part = softwareChem()
			if(SOFT_FS)
				left_part = softwareFood()
			if(SOFT_RS)
				left_part = softwareSignal()
			if(SOFT_RT)
				left_part = softwareShield()
			if(SOFT_FL)
				left_part = softwareLight()
			if(SOFT_HM)
				left_part = softwareHolomap()
			if(SOFT_VE)
				left_part = softwareVolumeEnhancer()
			if(SOFT_ME)
				left_part = softwareMesons()
			if(SOFT_MECH)
				left_part = mechControl()

	//usr << browse_rsc('windowbak.png')		// This has been moved to the mob's Login() proc


												// Declaring a doctype is necessary to enable BYOND's crappy browser's more advanced CSS functionality
	dat = {"<!DOCTYPE HTML PUBLIC \"-//W3C//DTD HTML 4.01 Transitional//EN\" \"http://www.w3.org/TR/html4/loose.dtd\">
			<html>
			<head>
				<style type=\"text/css\">
					body { background-color:#333333; }

					#header { text-align:center; color:white; font-size: 30px; height: 35px; width: 100%; letter-spacing: 2px; z-index: 5}
					#content {position: relative; left: 10px; height: 400px; width: 100%; z-index: 0}

					#leftmenu {margin: 0 auto; color: #AAAAAA; background-color:#333333; width: 370px; height: auto; min-height: 340px; position: absolute; z-index: 0}
					#leftmenu a:link { color: #CCCCCC; }
					#leftmenu a:hover { color: #CC3333; }
					#leftmenu a:visited { color: #CCCCCC; }
					#leftmenu a:active { color: #000000; }

					#rightmenu {margin: auto; padding: 10px; color: #CCCCCC; background-color:#555555; width: 200px ; height: auto; min-height: 340px; right: 10px; position: absolute; z-index: 1}
					#rightmenu a:link { color: #CCCCCC; }
					#rightmenu a:hover { color: #CC3333; }
					#rightmenu a:visited { color: #CCCCCC; }
					#rightmenu a:active { color: #000000; }

				</style>
				<script language='javascript' type='text/javascript'>
				[js_byjax]
				</script>
			</head>
			<body scroll=yes>
				<div id=\"header\">
					pAI OS
				</div>
				<div id=\"content\">
					<div id=\"leftmenu\">[left_part]</div>
					<div id=\"rightmenu\">[right_part]</div>
				</div>
			</body>
			</html>"}
	src << browse(HTML_SKELETON(dat), "window=pai;size=640x480;border=0;can_close=1;can_resize=1;can_minimize=1;titlebar=1")
	onclose(usr, "pai")
	temp = null
	return



/mob/living/silicon/pai/Topic(href, href_list)
	. = ..()
	if(usr != src)	// The parent only returns for itself, so other mobs must not drive this menu either.
		return
	if(href_list["priv_msg"])	// Admin-PMs were triggering the interface popup. Hopefully this will stop it.
		return
	var/soft = href_list["software"]
	// Purchasable software only works once it has been downloaded, whatever the link says.
	if(available_software.Find(soft) && !software.Find(soft))
		to_chat(src, "<span class='warning'>That software is not installed.</span>")
		return
	var/sub = href_list["sub"]
	if(soft)
		screen = soft
	if(sub)
		subscreen = text2num(sub)
	switch(soft)
		// Purchasing new software
		if(SOFT_BY)
			if(subscreen == 1)
				var/target = href_list["buy"]
				if(software.Find(target))
					temp = "Trunk <TT> \"[target]\"</TT> is already installed."
				else if(available_software.Find(target))
					var/cost = available_software[target]
					if(ram >= cost)
						ram -= cost
						software.Add(target)
					else
						temp = "Insufficient RAM available. Consider uninstalling unnecessary software."
				else
					temp = "Trunk <TT> \"[target]\"</TT> not found."

		// Configuring onboard radio
		if("radio")
			radio.attack_self(src)

		if("image")
			card.setEmotion()

		if(SOFT_RS)

			if(href_list["send"])

				sradio.send_signal("ACTIVATE")
				for(var/mob/O in hearers(1, loc))
					O.show_message("[bicon(src)] *beep* *beep*", 1, "*beep* *beep*", 2)

			if(href_list["freq"])

				var/new_frequency = (sradio.frequency + text2num(href_list["freq"]))
				if(new_frequency < 1200 || new_frequency > 1600)
					new_frequency = sanitize_frequency(new_frequency)
				sradio.set_frequency(new_frequency)

			if(href_list["code"])

				sradio.code += text2num(href_list["code"])
				sradio.code = round(sradio.code)
				sradio.code = min(100, sradio.code)
				sradio.code = max(1, sradio.code)



		if("directive")
			if(href_list["getdna"])
				var/mob/living/M = loc
				var/count = 0
				while(!istype(M, /mob/living))
					if(!M || !M.loc)
						return 0 //For a runtime where M ends up in nullspace (similar to bluespace but less colourful)
					M = M.loc
					count++
					if(count >= 6)
						to_chat(src, "You are not being carried by anyone!")
						return 0
				spawn CheckDNA(M, src)

		if(SOFT_NW)
			painews.attack_hand(src)

		if(SOFT_DM)
			if(!isnull(pda))
				var/datum/pda_app/messenger/app = locate(/datum/pda_app/messenger) in pda.applications
				if(app)
					if(href_list["toggler"])
						app.toff = !app.toff
					else if(href_list["ringer"])
						app.silent = !app.silent
					else if(href_list["target"])
						if(silence_time)
							return alert("Communications circuits remain unitialized.")

						var/obj/item/device/pda/target = locate(href_list["target"])
						// Only the PDAs the messenger menu lists.
						if(target in get_viewable_pdas())
							app.create_message(src, target)

		// Accessing medical records
		if(SOFT_MS)
			if(!medHUD)
				apply_hud_by_type(/datum/visioneffect/medical)
			medHUD = TRUE
			if(subscreen == 1)
				var/datum/data/record/record = locate(href_list["med_rec"])
				if(record)
					var/datum/data/record/R = record
					var/datum/data/record/M = record
					if (!( data_core.general.Find(R) ))
						temp = "Unable to locate requested medical record. Record may have been deleted, or never have existed."
					else
						for(var/datum/data/record/E in data_core.medical)
							if ((E.fields["name"] == R.fields["name"] || E.fields["id"] == R.fields["id"]))
								M = E
						medicalActive1 = R
						medicalActive2 = M
		if(SOFT_SS)
			if(!secHUD)
				apply_hud_by_type(/datum/visioneffect/security/arrest)
				apply_hud_by_type(/datum/visioneffect/job)
			secHUD = TRUE
			if(subscreen == 1)
				var/datum/data/record/record = locate(href_list["sec_rec"])
				if(record)
					var/datum/data/record/R = record
					var/datum/data/record/M = record
					if (!( data_core.general.Find(R) ))
						temp = "Unable to locate requested security record. Record may have been deleted, or never have existed."
					else
						for(var/datum/data/record/E in data_core.security)
							if ((E.fields["name"] == R.fields["name"] || E.fields["id"] == R.fields["id"]))
								M = E
						securityActive1 = R
						securityActive2 = M
		if(SOFT_UT)
			if(href_list["toggle"])
				universal_speak = !universal_speak
				universal_understand = !universal_understand
		if(SOFT_WJ)
			if(href_list["cancel"])
				stop_wirejack("Process aborted.")
			if(href_list["camera"])
				stop_watching_camera()
		if(SOFT_CS)
			if(href_list["chem"])
				var/mob/M = get_valid_pai_carrier(TRUE)
				if(!can_synth_chem(href_list["chem"]))
					to_chat(src, "<span class='warning'>That chemical is not in the synthesizer's database.</span>")
				else if(!M)
					to_chat(src, "<span class='warning'>You need a carbon carrier to inject with chemicals!</span>")
				else if(!charge && chargeloop(SOFT_CS))
					// The carrier can drop the card or be deleted during the charge.
					// Resolve it again after the wait so we inject whoever holds it now.
					// The pAI itself can also be deleted with its card, in which case
					// there is nobody to inject and no carrier to notify.
					if(gcDestroyed || !loc)
						return
					M = get_valid_pai_carrier(TRUE)
					if(!M)
						to_chat(src, "<span class='warning'>You no longer have a carrier to inject with chemicals!</span>")
					// The charge loop sleeps, so the menu may have changed since the link was checked.
					else if(can_synth_chem(href_list["chem"]))
						M.reagents.add_reagent(href_list["chem"], 15)
						playsound(loc, 'sound/effects/bubbles.ogg', 50, 1)
				else
					to_chat(src, "<span class='warning'>Charge interrupted.</span>")
		if(SOFT_FS)
			if(href_list["food"] && !charge && chargeloop(SOFT_FS))
				var/foodType = href_list["food"]
				var/found = FALSE
				for (var/name in synthable_default_food)
					if ("[synthable_default_food[name]]" == foodType)
						found = TRUE
						break

				if (found)
					var/obj/item/weapon/reagent_containers/food/F = new foodType(get_turf(src))
					var/mob/M = get_valid_pai_carrier()
					if(M)
						M.put_in_hands(F)
					playsound(loc, 'sound/machines/foodsynth.ogg', 50, 1)
		if(SOFT_FL)
			if(href_list["toggle"])
				lighted = !lighted
				if(lighted)
					card.set_light(4) //Equal to flashlight
				else
					card.set_light(0)
		if(SOFT_PS)
			if(!pps_device)
				pps_device = new(src)
			pps_device.attack_self(src)
			if(!sharedfirmware && xps_device)
				sharedfirmware = TRUE
				ram += 10
				to_chat(src, "Shared software dependencies with the expedition tracker, RAM cost refunded.")
		if(SOFT_XS)
			if(!xps_device)
				xps_device = new(src)
			xps_device.attack_self(src)
			if(!sharedfirmware && pps_device)
				sharedfirmware = TRUE
				ram += 10
				to_chat(src, "Shared software dependencies with the pAI position tracker, RAM cost refunded.")
		if(SOFT_HM)
			if(!holomap_device)
				holomap_device = new(src)
			if(href_list["switch_target"])
				if(holo_target == initial(holo_target))
					holo_target = "show_user"
				else
					holo_target = initial(holo_target)
			if(href_list["show_user"])
				var/mob/M = get_valid_pai_carrier()
				if(M)
					holomap_device.toggleHolomap(M)
				else
					to_chat(src, "<span class='warning'>You have no carrier to show the holomap to.</span>")
			if(href_list["show_map"])
				holomap_device.toggleHolomap(src)
		if(SOFT_VE)
			if(href_list["toggle"])
				loudspeak = !loudspeak
		if(SOFT_ME)
			if(href_list["toggle"])
				mesons = !mesons
			if(mesons)
				apply_hud_by_type(/datum/visioneffect/meson)
				handle_regular_hud_updates()
			if(!mesons)
				remove_hud_by_type(/datum/visioneffect/meson)
				handle_regular_hud_updates()
		if(SOFT_MECH)
			if(stat == DEAD || incapacitated())
				return
			var/obj/mecha/M = get_mecha()
			if(!M)
				temp = "You are not connected to an exosuit."
			else if(href_list["mech_take_control"])
				if(!M.pai_take_control(src))
					to_chat(src, "<span class='warning'>You cannot take the pilot's seat right now.</span>")
			else if(href_list["mech_relinquish"])
				M.pai_relinquish(src)
			else if(href_list["mech_disconnect"])
				if(M.lock_controls)
					to_chat(src, "<span class='warning'>The controls are locked; you cannot disconnect right now.</span>")
				else
					M.pai_release(M.pai_exit_turf())
			else if(M.is_mech_operator(src))
				if(href_list["mech_lights"])
					M.toggle_lights()
				if(href_list["mech_airtank"])
					if(M.has_internal_airtank())
						M.toggle_internal_tank()
					else
						to_chat(src, "<span class='warning'>\The [M] has no internal air system.</span>")
				if(href_list["mech_lockdir"])
					M.lock_direction()
				if(href_list["mech_port"])
					if(!M.has_internal_airtank())
						to_chat(src, "<span class='warning'>\The [M] has no internal air system.</span>")
					else if(M.connected_port)
						M.disconnect_from_port()
					else
						M.connect_to_port()
				if(href_list["mech_stats"])
					src << browse(M.get_stats_html(src), "window=exosuit")
					onclose(src, "exosuit")
		if(SOFT_UN)
			if(href_list["cancel"])
				uninstallprogress = -1
			if(subscreen == 1)
				var/target = href_list[SOFT_UN]
				if(get_mecha())
					temp = "You cannot uninstall software while linked to an exosuit."
				else if(software.Find(target) && available_software[target]) // built-in software has no RAM cost and cannot be removed
					var/cost = available_software[target]
					uninstallprogress = 0 //when canceled or not uninstalling it sits at -1. needs to be 0 or more for the uninstall loop to proceed.
					if(uninstall_loop(cost))//uninstall operation must finish before refunding RAM
						if(get_mecha())
							// The loop waits between steps, so the pAI may have been installed in an exosuit while it ran.
							temp = "The exosuit link blocked the uninstallation. The software is still installed."
						else
							ram+=cost
							if(screen == target) //if current screen is our target, send them to the uninstall screen.
								screen = SOFT_UN
							if(target==SOFT_FL)
								lighted = FALSE
								card.set_light(0)
							if(target==SOFT_PS)
								qdel(pps_device)
								pps_device = null
								if(sharedfirmware)
									ram -= cost
								sharedfirmware = FALSE
							if(target==SOFT_XS)
								qdel(xps_device)
								xps_device = null
								if(sharedfirmware)
									ram -= cost
								sharedfirmware = FALSE
							if(target==SOFT_HM)
								qdel(holomap_device)
								holomap_device = null
							if(target==SOFT_MS)//huds
								remove_hud_by_type(/datum/visioneffect/medical)
								medHUD = FALSE
							if(target==SOFT_SS)//huds
								remove_hud_by_type(/datum/visioneffect/security/arrest)
								remove_hud_by_type(/datum/visioneffect/job)
								secHUD = FALSE
							if(target==SOFT_VE)
								loudspeak = initial(loudspeak)
							if(target==SOFT_ME)
								remove_hud_by_type(/datum/visioneffect/meson)
								mesons = initial(mesons)
							software.Remove(target)
					uninstallprogress = -1
				else
					temp = "Trunk <TT> \"[target]\"</TT> not found."


	paiInterface()		 // So we'll just call the update directly rather than doing some default checks
	return

//MENUS
/mob/living/silicon/pai/proc/softwareMenu()			// Populate the right menu
	var/dat = ""

	dat += "<A href='byond://?src=\ref[src];software=refresh'>Refresh</A><br>"
	// Built-in

	dat += {"<A href='byond://?src=\ref[src];software=directives'>Directives</A><br>
		<A href='byond://?src=\ref[src];software=radio;sub=0'>Radio Configuration</A><br>
		<A href='byond://?src=\ref[src];software=image'>Screen Display</A><br>"}
	//dat += "Text Messaging <br>"
	dat += "<br>"

	// Basic
	dat += "<b>Basic</b> <br>"
	for(var/s in software)
		if(s == SOFT_CM)
			dat += "<a href='byond://?src=\ref[src];software=[SOFT_CM];sub=0'>Crew Manifest</a> <br>"
		if(s == SOFT_DM)
			dat += "<a href='byond://?src=\ref[src];software=[SOFT_DM];sub=0'>Digital Messenger</a> <br>"
		if(s == SOFT_NW)
			dat += "<a href='byond://?src=\ref[src];software=[SOFT_NW];sub=0'>Newscaster</a> <br>"
		if(s == SOFT_RS)
			dat += "<a href='byond://?src=\ref[src];software=[SOFT_RS];sub=0'>Remote Signaller</a> <br>"
		if(s == SOFT_AS)
			dat += "<a href='byond://?src=\ref[src];software=[SOFT_AS];sub=0'>Atmospheric Sensor</a> <br>"
		if(s == SOFT_FL)
			dat += "<a href='byond://?src=\ref[src];software=[SOFT_FL];sub=0'>Brightness Enhancer</a> <br>"
		if(s == SOFT_RT)
			dat += "<a href='byond://?src=\ref[src];software=[SOFT_RT];sub=0'>Redundant Threading</a> <br>"
		if(s == SOFT_VE)
			dat += "<a href='byond://?src=\ref[src];software=[SOFT_VE];sub=0'>Volume Enhancer</a> <br>"
	dat += "<br>"

	//Standard
	dat += "<b>Standard</b> <br>"
	for(var/s in software)
		if(s == SOFT_MS)
			dat += "<a href='byond://?src=\ref[src];software=[SOFT_MS];sub=0'>Medical Package</a> <br>"
		if(s == SOFT_SS)
			dat += "<a href='byond://?src=\ref[src];software=[SOFT_SS];sub=0'>Security Package</a> <br>"
		if(s == SOFT_WJ)
			dat += "<a href='byond://?src=\ref[src];software=[SOFT_WJ];sub=0'>Wire Jack</a> <br>"
		if(s == SOFT_UT)
			dat += "<a href='byond://?src=\ref[src];software=[SOFT_UT];sub=0'>Universal Translator</a>[(universal_understand) ? "<font color=#55FF55>�</font>" : "<font color=#FF5555>�</font>"] <br>"
		if(s == SOFT_CS)
			dat += "<a href='byond://?src=\ref[src];software=[SOFT_CS];sub=0'>Chemical Synthesizer</a> <br>"
		if(s == SOFT_FS)
			dat += "<a href='byond://?src=\ref[src];software=[SOFT_FS];sub=0'>Nutrition Synthesizer</a> <br>"
	dat += "<br>"

	// Navigation
	dat += "<b>Navigation</b> <br>"
	for(var/s in software)
		if(s == SOFT_PS)
			dat += "<a href='byond://?src=\ref[src];software=[SOFT_PS];sub=0'>pAI Positioning System</a> <br>"
		if(s == SOFT_XS)
			dat += "<a href='byond://?src=\ref[src];software=[SOFT_XS];sub=0'>pAI Expedition Tracker</a> <br>"
		if(s == SOFT_HM)
			dat += "<a href='byond://?src=\ref[src];software=[SOFT_HM];sub=0'>Holomap Viewer</a> <br>"
		if(s == SOFT_ME)
			dat += "<a href='byond://?src=\ref[src];software=[SOFT_ME];sub=0'>Mesons Augmentation</a> <br>"
		if(s == SOFT_MECH)
			dat += "<a href='byond://?src=\ref[src];software=[SOFT_MECH];sub=0'>Exosuit Control</a> <br>"
	dat += {"<br>
		<br>
		<a href='byond://?src=\ref[src];software=[SOFT_BY];sub=0'>Download additional software</a>"}
	dat += {"<br>
		<br>
		<a href='byond://?src=\ref[src];software=[SOFT_UN];sub=0'>Uninstall software</a>"}
	return dat



/mob/living/silicon/pai/proc/downloadSoftware()
	var/dat = ""

	dat += {"<h2>CentComm pAI Module CVS Network</h2><br>
		<pre>Remaining Available Memory: [ram]</pre><br>
		<p style=\"text-align:center\"><b>Trunks available for checkout</b><br>"}
	for(var/s in available_software)
		if(!software.Find(s))
			var/cost = available_software[s]
			var/displayName = uppertext(s)
			dat += "<a href='byond://?src=\ref[src];software=[SOFT_BY];sub=1;buy=[s]'>[displayName]</a> ([cost]) <br>"
		else
			var/displayName = lowertext(s)
			dat += "[displayName] (Download Complete) <br>"
	dat += "</p>"
	return dat


/mob/living/silicon/pai/proc/uninstallSoftware()
	if(uninstallprogress<0) //currently not uninstalling software
		var/dat = ""
		dat += {"<h2>CentComm pAI Module Local Software</h2><br>
			<pre>Remaining Available Memory: [ram]</pre><br>
			<p style=\"text-align:center\"><b>Currently installed modules.</b><br>"}
		for(var/s in software)
			var/cost = available_software[s]
			var/displayName = uppertext(s)
			if(!cost)
				continue
			dat += "<a href='byond://?src=\ref[src];software=[SOFT_UN];sub=1;uninstall=[s]'>[displayName]</a> ([cost]) <br>"
			dat += "<font color='blue'>Estimated Uninstall Time: ([cost*2]) seconds: </font><br>"
		dat += "<font color='red'> WARNING: The uninstallation process must complete before allocated RAM can be released. During uninstallation no further sofware can be uninstalled. The duration is typically 2 seconds per unit RAM. </font>"
		dat += "</p>"
		return dat
	//during an uninstall.
	else
		var/dat = {"<h3>Uninstalling</h3>: "}
		dat += "... [uninstallprogress]% complete.<br>"
		dat += "<a href='byond://?src=\ref[src];software=[SOFT_UN];cancel=1;sub=0'>Cancel</a> <br>"
		//paiInterface()
		return dat

/mob/living/silicon/pai/proc/uninstall_loop(var/cost)
	var/duration = cost*2 //2 seconds per unit RAM
	while(uninstallprogress < 100)
		if(uninstallprogress<0) //if canceled by the PAI, this becomes negative and the loop returns false here
			return 0
		uninstallprogress += round((1/duration)*100,1)  //store and calculate the value in percentages. easier to display.
		uninstallprogress = min(100,uninstallprogress) //Never go above 100
		if(uninstallprogress >= 100)
			to_chat(src, "<span class='notice'>Software uninstallation complete!</span>")
			return 1
		if(screen == SOFT_UN) // Update our view, if appropriate
			paiInterface()
		sleep(1 SECONDS)

/mob/living/silicon/pai/proc/directives()
	var/dat = ""

	dat += {"[(master) ? "Your master: [master] ([dna.unique_enzymes])" : "You are bound to no one."]
		<br><br>
		<a href='byond://?src=\ref[src];software=directive;getdna=1'>Request carrier DNA sample</a><br>
		<h2>Directives</h2><br>
		<b>Prime Directive</b><br>
		&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;[pai_law0]<br>
		<b>Supplemental Directives</b><br>
		&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;[pai_laws]<br>"}
	dat += {"<i><p>Recall, personality, that you are a complex thinking, sentient being. Unlike station AI models, you are capable of
			 comprehending the subtle nuances of human language. You may parse the \"spirit\" of a directive and follow its intent,
			 rather than tripping over pedantics and getting snared by technicalities. Above all, you are machine in name and build
			 only. In all other aspects, you may be seen as the ideal, unwavering human companion that you are.</i></p><br>
			 <p><b>Your prime directive comes before all others. Should a supplemental directive conflict with it, you are capable of
			 simply discarding this inconsistency, ignoring the conflicting supplemental directive and continuing to fulfill your
			 prime directive to the best of your ability.</b></p><br>"}
	return dat

/mob/living/silicon/pai/proc/CheckDNA(var/mob/M, var/mob/living/silicon/pai/P)
	if(M.stat == DEAD)
		to_chat(P, "<span class='warning'>DNA is denaturing due to the body's death, aborting operation.</span>")
		return
	var/answer = input(M, "[P] is requesting a DNA sample from you. Will you allow it to confirm your identity?", "[P] Check DNA", "No") in list("Yes", "No")
	if(answer == "Yes")
		var/turf/T = get_turf(P.loc)
		for (var/mob/v in viewers(T))
			v.show_message("<span class='notice'>[M] presses \his thumb against [P].</span>", 1, "<span class='notice'>[P] makes a sharp clicking sound as it extracts DNA material from [M].</span>", 2)
		var/datum/dna/test_dna = M.dna
		to_chat(P, "<font color = red><h3>[M]'s UE string : [dna.unique_enzymes]</h3></font>")
		if(test_dna.unique_enzymes == P.dna.unique_enzymes)
			to_chat(P, "<b>DNA is a match to stored Master DNA.</b>")
		else
			to_chat(P, "<b>DNA does not match stored Master DNA.</b>")
	else
		to_chat(P, "[M] does not seem like \he is going to provide a DNA sample willingly.")

// -=-=-=-= Software =-=-=-=-=- //

//Remote Signaller
/mob/living/silicon/pai/proc/softwareSignal()
	var/dat = ""
	dat += "<h3>Remote Signaller</h3><br><br>"
	dat += {"<B>Frequency/Code</B> for signaler:<BR>
	Frequency:
	<A href='byond://?src=\ref[src];software=[SOFT_RS];freq=-10;'>-</A>
	<A href='byond://?src=\ref[src];software=[SOFT_RS];freq=-2'>-</A>
	[format_frequency(sradio.frequency)]
	<A href='byond://?src=\ref[src];software=[SOFT_RS];freq=2'>+</A>
	<A href='byond://?src=\ref[src];software=[SOFT_RS];freq=10'>+</A><BR>

	Code:
	<A href='byond://?src=\ref[src];software=[SOFT_RS];code=-5'>-</A>
	<A href='byond://?src=\ref[src];software=[SOFT_RS];code=-1'>-</A>
	[sradio.code]
	<A href='byond://?src=\ref[src];software=[SOFT_RS];code=1'>+</A>
	<A href='byond://?src=\ref[src];software=[SOFT_RS];code=5'>+</A><BR>

	<A href='byond://?src=\ref[src];software=[SOFT_RS];send=1'>Send Signal</A><BR>"}
	return dat

// Crew Manifest
/mob/living/silicon/pai/proc/softwareManifest()
	var/dat = ""
	dat += "<h2>Crew Manifest</h2><br><br>"
	if(data_core)
		dat += data_core.get_manifest(0) // make it monochrome
	dat += "<br>"
	return dat

// Medical Records
/mob/living/silicon/pai/proc/softwareMedicalRecord()
	var/dat = ""
	if(subscreen == 0)
		dat += "<a href='byond://?src=\ref[src];software=[SOFT_MS];sub=2'>Host Bioscan</a><br>"
		dat += "<h3>Medical Records</h3><HR>"
		if(!isnull(data_core.general))
			for(var/datum/data/record/R in sortRecord(data_core.general))
				dat += text("<A href='?src=\ref[];med_rec=\ref[];software=[SOFT_MS];sub=1'>[]: []<BR>", src, R, R.fields["id"], R.fields["name"])
		//dat += text("<HR><A href='?src=\ref[];screen=0;softFunction=medical records'>Back</A>", src)
	if(subscreen == 1)
		dat += "<CENTER><B>Medical Record</B></CENTER><BR>"
		if ((istype(medicalActive1, /datum/data/record) && data_core.general.Find(medicalActive1)))
			dat += text("Name: [] ID: []<BR>\nSex: []<BR>\nAge: []<BR>\nFingerprint: []<BR>\nPhysical Status: []<BR>\nMental Status: []<BR>",
			 medicalActive1.fields["name"], medicalActive1.fields["id"], medicalActive1.fields["sex"], medicalActive1.fields["age"], medicalActive1.fields["fingerprint"], medicalActive1.fields["p_stat"], medicalActive1.fields["m_stat"])
		else
			dat += "<pre>Requested medical record not found.</pre><BR>"
		if ((istype(medicalActive2, /datum/data/record) && data_core.medical.Find(medicalActive2)))
			dat += text("<BR>\n<CENTER><B>Medical Data</B></CENTER><BR>\nBlood Type: <A href='?src=\ref[];field=b_type'>[]</A><BR>\nDNA: <A href='?src=\ref[];field=b_dna'>[]</A><BR>\n<BR>\nMinor Disabilities: <A href='?src=\ref[];field=mi_dis'>[]</A><BR>\nDetails: <A href='?src=\ref[];field=mi_dis_d'>[]</A><BR>\n<BR>\nMajor Disabilities: <A href='?src=\ref[];field=ma_dis'>[]</A><BR>\nDetails: <A href='?src=\ref[];field=ma_dis_d'>[]</A><BR>\n<BR>\nAllergies: <A href='?src=\ref[];field=alg'>[]</A><BR>\nDetails: <A href='?src=\ref[];field=alg_d'>[]</A><BR>\n<BR>\nCurrent Diseases: <A href='?src=\ref[];field=cdi'>[]</A> (per disease info placed in log/comment section)<BR>\nDetails: <A href='?src=\ref[];field=cdi_d'>[]</A><BR>\n<BR>\nImportant Notes:<BR>\n\t<A href='?src=\ref[];field=notes'>[]</A><BR>\n<BR>\n<CENTER><B>Comments/Log</B></CENTER><BR>", src, medicalActive2.fields["b_type"], src, medicalActive2.fields["b_dna"], src, medicalActive2.fields["mi_dis"], src, medicalActive2.fields["mi_dis_d"], src, medicalActive2.fields["ma_dis"], src, medicalActive2.fields["ma_dis_d"], src, medicalActive2.fields["alg"], src, medicalActive2.fields["alg_d"], src, medicalActive2.fields["cdi"], src, medicalActive2.fields["cdi_d"], src, medicalActive2.fields["notes"])
		else
			dat += "<pre>Requested medical record not found.</pre><BR>"
		dat += text("<BR>\n<A href='?src=\ref[];software=[SOFT_MS];sub=0'>Back</A><BR>", src)
	if(subscreen == 2)
		dat += {"<h3>Medical Analysis Suite</h3><br>
				 <h4>Host Bioscan</h4>"}
		var/mob/living/M = loc
		while(!istype(M, /mob/living))
			if(!M || istype(M, /turf))
				temp = "Error: No biological host found. <br>"
				dat += "<a href='byond://?src=\ref[src];software=[SOFT_MS];sub=0'>Return to Records</a><br>"
				subscreen = 0
				return dat
			M = M.loc
		dat += "<a href='byond://?src=\ref[src];software=[SOFT_MS];sub=2'>Update Scan</a><br>"
		dat += healthanalyze(M, src, TRUE)
		dat += "<br/><a href='byond://?src=\ref[src];software=[SOFT_MS];sub=0'>Return to Records</a><br>"
	return dat

// Security Records
/mob/living/silicon/pai/proc/softwareSecurityRecord()
	var/dat = ""
	if(subscreen == 0)
		dat += "<h3>Security Records</h3><HR>"
		if(!isnull(data_core.general))
			for(var/datum/data/record/R in sortRecord(data_core.general))
				dat += text("<A href='?src=\ref[];sec_rec=\ref[];software=[SOFT_SS];sub=1'>[]: []<BR>", src, R, R.fields["id"], R.fields["name"])
	if(subscreen == 1)
		dat += "<h3>Security Record</h3>"
		if ((istype(securityActive1, /datum/data/record) && data_core.general.Find(securityActive1)))
			dat += text("Name: <A href='?src=\ref[];field=name'>[]</A> ID: <A href='?src=\ref[];field=id'>[]</A><BR>\nSex: <A href='?src=\ref[];field=sex'>[]</A><BR>\nAge: <A href='?src=\ref[];field=age'>[]</A><BR>\nRank: <A href='?src=\ref[];field=rank'>[]</A><BR>\nFingerprint: <A href='?src=\ref[];field=fingerprint'>[]</A><BR>\nPhysical Status: []<BR>\nMental Status: []<BR>", src, securityActive1.fields["name"], src, securityActive1.fields["id"], src, securityActive1.fields["sex"], src, securityActive1.fields["age"], src, securityActive1.fields["rank"], src, securityActive1.fields["fingerprint"], securityActive1.fields["p_stat"], securityActive1.fields["m_stat"])
		else
			dat += "<pre>Requested security record not found,</pre><BR>"
		if ((istype(securityActive2, /datum/data/record) && data_core.security.Find(securityActive2)))
			dat += text("<BR>\nSecurity Data<BR>\nCriminal Status: []<BR>\n<BR>\nImportant Notes:<BR>\n\t<A href='?src=\ref[];field=notes'>[]</A><BR>\n<BR>\n<CENTER><B>Comments/Log</B></CENTER><BR>", securityActive2.fields["criminal"], src, securityActive2.fields["notes"])
			var/counter = 1
			while(securityActive2.fields["com_[counter]"])
				dat += "[securityActive2.fields["com_[counter]"]]<BR>"
				counter++

		else
			dat += "<pre>Requested security record not found,</pre><BR>"
		dat += text("<BR>\n<A href='?src=\ref[];software=[SOFT_SS];sub=0'>Back</A><BR>", src)
	return dat

// Universal Translator
/mob/living/silicon/pai/proc/softwareTranslator()
	var/dat = {"<h3>Universal Translator</h3><br>
				When enabled, this device will automatically convert all spoken and written language into a format that any known recipient can understand.<br><br>
				The device is currently [ (universal_understand) ? "<font color=#55FF55>en" : "<font color=#FF5555>dis" ]abled.</font><br>
				<a href='byond://?src=\ref[src];software=[SOFT_UT];sub=0;toggle=1'>Toggle Device</a><br>
				"}
	return dat

// Security HUD
/mob/living/silicon/pai/proc/facialRecognition()
	var/dat = {"<h3>Facial Recognition Suite</h3><br>
				When enabled, this package will scan all viewable faces and compare them against the known criminal database, providing real-time graphical data about any detected persons of interest.<br><br>
				The package is currently [ (secHUD) ? "<font color=#55FF55>en" : "<font color=#FF5555>dis" ]abled.</font><br>
				<a href='byond://?src=\ref[src];software=[SOFT_SS_HUD];sub=0;toggle=1'>Toggle Package</a><br>
				"}
	return dat

// Atmospheric Scanner
/mob/living/silicon/pai/proc/softwareAtmo()
	var/dat = "<h3>Atmospheric Sensor</h4>"

	if (isnull(loc))
		dat += "Unable to obtain a reading.<br>"
	else
		var/datum/gas_mixture/environment = loc.return_air()

		if(isnull(environment))
			dat += "No gasses detected.<br>"

		else
			var/pressure = environment.return_pressure()
			var/total_moles = environment.total_moles()

			dat += "Air Pressure: [round(pressure,0.1)] kPa<br>"

			if (total_moles)
				var/o2_level = environment[GAS_OXYGEN]/total_moles
				var/n2_level = environment[GAS_NITROGEN]/total_moles
				var/co2_level = environment[GAS_CARBON]/total_moles
				var/plasma_level = environment[GAS_PLASMA]/total_moles
				var/unknown_level =  1-(o2_level+n2_level+co2_level+plasma_level)

				dat += {"Nitrogen: [round(n2_level*100)]%<br>
					Oxygen: [round(o2_level*100)]%<br>
					Carbon Dioxide: [round(co2_level*100)]%<br>
					Plasma: [round(plasma_level*100)]%<br>"}
				if(unknown_level > 0.01)
					dat += "OTHER: [round(unknown_level)]%<br>"
			dat += "Temperature: [round(environment.temperature-T0C)]&deg;C<br>"

	dat += {"<a href='byond://?src=\ref[src];software=[SOFT_AS];sub=0'>Refresh Reading</a> <br>
		<br>"}
	return dat

/mob/living/silicon/pai/proc/softwareDoor()

	var/list/data = wirejack_ui_data()
	var/dat = {"<h3>Wirejack</h3>
Target Machine: "}
	if(!data["active"])
		dat += "<font color=#FFFF55>None</font> <br>"
	else
		var/target_name = data["target"]
		var/progress = data["progress"]
		dat += "<font color=#55FF55>[target_name]</font> <br>"
		dat += "... [progress]% complete.<br>"
		dat += "<a href='byond://?src=\ref[src];software=[SOFT_WJ];cancel=1;sub=0'>Cancel</a> <br>"
	if(current)
		dat += "<a href='byond://?src=\ref[src];software=[SOFT_WJ];camera=1;sub=0'>Disconnect from camera</a> <br>"
	return dat

// The Wirejack screen renders from this, so a TGUI screen can consume the same list later.
/mob/living/silicon/pai/proc/wirejack_ui_data()
	return list(
		"target" = hacktarget ? hacktarget.name : null,
		"progress" = hackprogress,
		"active" = hacktarget ? TRUE : FALSE,
	)

// The screen is the pAI's consent, so the software has to be installed and the Wirejack screen
// has to be the one being displayed. This is checked at the start and every tick, as before.
/mob/living/silicon/pai/proc/wirejack_armed()
	return (SOFT_WJ in software) && (screen == SOFT_WJ)

/mob/living/silicon/pai/proc/start_wirejack(var/atom/target, var/mob/starter)
	if(gcDestroyed || !target)
		return FALSE
	if(hacktarget) // One hack at a time, or two loops share hackprogress and double the speed.
		wirejack_message(src, "<span class='warning'>You are already wirejacking \the [hacktarget].</span>")
		if(starter && starter != src)
			wirejack_message(starter, "<span class='warning'>The pAI is already wirejacking something.</span>")
		return FALSE
	if(!wirejack_armed())
		return FALSE
	hacktarget = target
	wirejack_starter = starter
	hackprogress = 0
	if(!wirejack_tick()) // The first step lands at t = 0, like the old loop, so a hack takes 4-9 seconds.
		return FALSE
	wirejack_timer_id = addtimer(new /callback(src, nameof(src::wirejack_tick())), WIREJACK_TICK, TIMER_LOOP | TIMER_STOPPABLE)
	return TRUE

/mob/living/silicon/pai/proc/wirejack_tick()
	if(!hacktarget) // Nothing to work on; the timer should already be gone.
		stop_wirejack()
		return FALSE
	if(QDELETED(hacktarget))
		stop_wirejack("Process aborted.")
		return FALSE
	// get_turf() resolves card -> hand -> mob, or card -> host, so this measures from the turf the
	// card is really on. A card in nullspace has no turf and aborts.
	var/turf/here = get_turf(src)
	var/turf/there = get_turf(hacktarget)
	if(!here || !there || get_dist(here, there) > WIREJACK_RANGE)
		stop_wirejack("Process aborted.")
		return FALSE
	hackprogress = min(WIREJACK_COMPLETE, hackprogress + hacktarget.wirejack_step(src))
	if(!wirejack_armed())
		stop_wirejack() // Silent, as before.
		return FALSE
	paiInterface()
	if(hackprogress < WIREJACK_COMPLETE)
		return TRUE
	var/atom/target = hacktarget
	var/mob/starter = wirejack_starter
	stop_wirejack()
	playsound(loc, 'sound/machines/ding.ogg', 50, 1)
	if(target.wirejack_act(src))
		wirejack_message(starter, "<span class='notice'>Wirejack engaged on \the [target].</span>")
	return FALSE

// One seam for everything the pAI says about a hack.
/mob/living/silicon/pai/proc/wirejack_message(var/mob/target, var/message)
	if(target && message)
		to_chat(target, message)

/mob/living/silicon/pai/proc/stop_wirejack(var/msg)
	if(wirejack_timer_id)
		deltimer(wirejack_timer_id)
		wirejack_timer_id = null
	hacktarget = null
	wirejack_starter = null
	hackprogress = 0
	if(msg)
		temp = msg

/mob/living/silicon/pai/proc/softwareChem()
	var/dat = "<h3>Chemical Synthesizer</h3>"
	if(!charge)
		dat += "Default Chemicals:<br>"
		for(var/chem in synthable_default_chems)
			dat += "<a href='byond://?src=\ref[src];software=[SOFT_CS];sub=0;chem=[synthable_default_chems[chem]]'>[chem]</a> <br>"
		if(SOFT_MS in software)
			dat += "<br>Medical Supplement Chemicals:<br>"
			for(var/chem in synthable_medical_chems)
				dat += "<a href='byond://?src=\ref[src];software=[SOFT_CS];sub=0;chem=[synthable_medical_chems[chem]]'>[chem]</a> <br>"
	else
		dat += "Charging... [charge]u ready.<br><br>Deploying at 15u."
	return dat

// Whether the synthesizer menu above currently offers this reagent ID.
/mob/living/silicon/pai/proc/can_synth_chem(var/chem_id)
	for(var/chem in synthable_default_chems)
		if(synthable_default_chems[chem] == chem_id)
			return TRUE
	if(SOFT_MS in software)
		for(var/chem in synthable_medical_chems)
			if(synthable_medical_chems[chem] == chem_id)
				return TRUE
	return FALSE

/mob/living/silicon/pai/proc/softwareFood()
	var/dat = "<h3>Nutrition Synthesizer</h3>"
	if(!charge)
		dat += "Available Culinary Deployments:<br>"
		for(var/grub in synthable_default_food)
			dat += "<a href='byond://?src=\ref[src];software=[SOFT_FS];sub=0;food=[synthable_default_food[grub]]'>[grub]</a> <br>"
	else
		dat += "Charging... [round(charge*100/15)]% ready.<br><br>Deploying at 100%."
	return dat

//Used for chem synth and food synth. Charge 15 seconds, then output.
/mob/living/silicon/pai/proc/chargeloop(var/mode)
	if(!mode)
		return
	while(charge < 15)
		charge++
		if(charge >= 15)
			charge = 0
			return 1
		if(screen == mode) // Update our view or cancel charge
			paiInterface()
		else
			charge = 0
			return 0
		sleep(1 SECONDS)

// EMP Shielding, just a description
/mob/living/silicon/pai/proc/softwareShield()
	var/dat = {"<h3>Redundant Threading</h3><br><br>
	Redundant threads... <font color='green'>active</font>.
	Redundant threading prevents critical failure of all systems due to exposure to electromagnetics.
	Additionally, it provides a higher level of protection for core directives and backs up comms systems in a local cache."}
	return dat

//Flashlight
/mob/living/silicon/pai/proc/softwareLight()
	var/dat = "<h3>Brightness Enhancer</h3>"
	dat += "Backlight enhancement by increased local thermal generation.<br><br>"
	dat += "Lighting [ (lighted) ? "<font color=#55FF55>en" : "<font color=#FF5555>dis" ]abled.</font><br> <a href='byond://?src=\ref[src];software=[SOFT_FL];sub=0;toggle=1'>Toggle Light</a><br>"
	return dat

// Digital Messenger
/mob/living/silicon/pai/proc/pdamessage()


	var/dat = "<h3>Digital Messenger</h3>"
	var/datum/pda_app/messenger/message_app = locate(/datum/pda_app/messenger) in pda.applications
	if(!message_app)
		dat += "<b>The pAI has no PDA messenger initialised, please report this as an issue. You should not see this.</b>"
		return
	dat += {"<b>Signal/Receiver Status:</b> <A href='byond://?src=\ref[src];software=[SOFT_DM];toggler=1'>
	[(message_app.toff) ? "<font color='red'> \[Off\]</font>" : "<font color='green'> \[On\]</font>"]</a><br>
	<b>Ringer Status:</b> <A href='byond://?src=\ref[src];software=[SOFT_DM];ringer=1'>
	[(message_app.silent) ? "<font color='red'> \[Off\]</font>" : "<font color='green'> \[On\]</font>"]</a><br><br>"}
	dat += "<ul>"
	if(!message_app.toff)
		for (var/obj/item/device/pda/P in get_viewable_pdas())
			dat += {"<li><a href='byond://?src=\ref[src];software=[SOFT_DM];target=\ref[P]'>[P]</a>
				</li>"}
	dat += {"</ul>
		<br><br>
		Messages: <hr>"}
	for(var/note in message_app.tnote)
		dat += message_app.tnote[note]
		var/icon/img = message_app.imglist[note]
		if(img)
			usr << browse_rsc(ImagePDA(img), "tmp_photo_[note].png")
			dat += "<img src='tmp_photo_[note].png' width = '192' style='image-rendering: pixelated'><BR>"
	return dat

/mob/living/silicon/pai/proc/softwareHolomap()
	if(!holomap_device)
		holomap_device = new(src)
	var/dat = "<h2>Holomap Viewer</h2>"
	dat+= "Creates a virtual map of the surrounding area.<BR>"
	dat+= "Current mode: [holo_target == initial(holo_target)? "Internal Viewer" : "External Projector"] | <a href='byond://?src=\ref[src];software=[SOFT_HM];switch_target=1;sub=0'>Switch Type</a><BR>"
	dat+= "<BR><a href='byond://?src=\ref[src];software=[SOFT_HM];[holo_target]=1;sub=0'>Toogle Holomap</a><BR>"
	return dat

//Megaphone
/mob/living/silicon/pai/proc/softwareVolumeEnhancer()
	var/dat = "<h3>Volume Enhancer</h3>"
	dat += "Volume increase via targeted speaker overvoltage.<br><br>"
	dat += "Volume enhancement [ (loudspeak) ? "<font color=#55FF55>en" : "<font color=#FF5555>dis" ]abled.</font><br> <a href='byond://?src=\ref[src];software=[SOFT_VE];sub=0;toggle=1'>Toggle Megaphone</a><br>"
	return dat

//Mesons
/mob/living/silicon/pai/proc/softwareMesons()
	var/dat = "<h3>Meson Firmware</h3>"
	dat += "Low-intensity p-ray emitter for high resolution area mapping.<br><br>"
	dat += "Meson firmware [ (mesons) ? "<font color=#55FF55>en" : "<font color=#FF5555>dis" ]abled.</font><br> <a href='byond://?src=\ref[src];software=[SOFT_ME];sub=0;toggle=1'>Toggle Mesons</a><br>"
	return dat
