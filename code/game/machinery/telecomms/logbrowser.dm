var/list/static/list_of_human_types = typesof(/mob/living/carbon/human, /mob/living/carbon/brain)
var/list/static/list_of_monkey_types = typesof(/mob/living/carbon/monkey)
var/list/static/list_of_silicon_types = typesof(/mob/living/silicon)
var/list/static/list_of_slime_types = typesof(/mob/living/carbon/slime)
var/list/static/list_of_animal_types = typesof(/mob/living/simple_animal)

//This file was auto-corrected by findeclaration.exe on 25.5.2012 20:42:31
/obj/machinery/computer/telecomms

	light_color = LIGHT_COLOR_GREEN

/obj/machinery/computer/telecomms/server
	name = "telecommunications server monitoring console"
	icon = 'icons/obj/machines/telecomms.dmi'
	icon_state = "server_monitor"

	var/screen = 0				// the screen number:
	var/list/servers = list()	// the servers located by the computer
	var/obj/machinery/telecomms/server/SelectedServer

	var/network = "NULL"		// the network to probe
	var/temp = ""				// temporary feedback messages

	var/universal_translate = 0 // set to 1 if it can translate nonhuman speech

	var/long_range_scan = FALSE // set to TRUE to also reach servers through a working relay on this z-level and the hub it links to
	circuit = "/obj/item/weapon/circuitboard/comm_server"

	req_access = list(access_tcomsat)

/obj/machinery/computer/telecomms/server/attack_hand(mob/user as mob)
	if(stat & (BROKEN|NOPOWER|FORCEDISABLE))
		return
	user.set_machine(src)
	var/dat = "<TITLE>Telecommunication Server Monitor</TITLE><center><b>Telecommunications Server Monitor</b></center>"

	switch(screen)


	  // --- Main Menu ---

		if(0)

			dat += {"<br>[temp]<br>
				<br>Current Network: <a href='?src=\ref[src];network=1'>[network]</a><br>"}
			if(servers.len)
				dat += "<br>Detected Telecommunication Servers:<ul>"
				for(var/obj/machinery/telecomms/T in servers)
					dat += "<li><a href='?src=\ref[src];viewserver=[T.id]'>\ref[T] [T.name]</a> ([T.id])</li>"

				dat += {"</ul>
					<br><a href='?src=\ref[src];operation=release'>\[Flush Buffer\]</a>"}
			else
				dat += "<br>No servers detected. Scan for servers: <a href='?src=\ref[src];operation=scan'>\[Scan\]</a>"


		 // --- Viewing Server ---

		if(1)

			dat += {"<br>[temp]<br>
				<center><a href='?src=\ref[src];operation=mainmenu'>\[Main Menu\]</a>     <a href='?src=\ref[src];operation=refresh'>\[Refresh\]</a></center>
				<br>Current Network: [network]
				<br>Selected Server: [SelectedServer.id]"}
			if(SelectedServer.totaltraffic >= 1024)
				dat += "<br>Total recorded traffic: [round(SelectedServer.totaltraffic / 1024)] Terrabytes<br><br>"
			else
				dat += "<br>Total recorded traffic: [SelectedServer.totaltraffic] Gigabytes<br><br>"

			dat += "Stored Logs: <ol>"

			var/i = 0
			for(var/datum/comm_log_entry/C in SelectedServer.log_entries)
				i++

				// If the log is a speech file
				if(C.input_type == "Speech File")

					dat += "<li><font color = #008F00>[C.name]</font color>  <font color = #FF0000><a href='?src=\ref[src];delete=[i]'>\[X\]</a></font color><br>"

					// -- Determine race of orator --

					var/race			   // The actual race of the mob
					var/language = "Human" // MMIs, pAIs, Cyborgs and humans all speak Human
					var/mobtype = C.parameters["mobtype"]

					if(mobtype in list_of_human_types)
						race = "Human"
						language = race

					else if(mobtype in list_of_monkey_types)
						race = "Monkey"
						language = race

					else if((mobtype in list_of_silicon_types) || (C.parameters["job"] == "AI")) // sometimes M gets deleted prematurely for AIs... just check the job
						race = "Artificial Life"

					else if(mobtype in list_of_slime_types) // NT knows a lot about slimes, but not aliens. Can identify slimes
						race = "slime"
						language = race

					else if(istype(mobtype, /obj))
						race = "Machinery"
						language = race

					else if(mobtype in list_of_animal_types)
						race = "Domestic Animal"
						language = race

					else
						race = "<i>Unidentifiable</i>"
						language = race

					// -- If the orator is a human, or universal translate is active, OR mob has universal speech on --

					if(language == "Human" || universal_translate || C.parameters["uspeech"])

						dat += {"<u><font color = #18743E>Data type</font color></u>: [C.input_type]<br>
							<u><font color = #18743E>Source</font color></u>: [C.parameters["name"]] (Job: [C.parameters["job"]])<br>
							<u><font color = #18743E>Class</font color></u>: [race]<br>
							<u><font color = #18743E>Contents</font color></u>: \"[html_encode(C.parameters["message"])]\"<br>"}
					// -- Orator is not human and universal translate not active --

					else

						dat += {"<u><font color = #18743E>Data type</font color></u>: Audio File<br>
							<u><font color = #18743E>Source</font color></u>: <i>Unidentifiable</i><br>
							<u><font color = #18743E>Class</font color></u>: [race]<br>
							<u><font color = #18743E>Contents</font color></u>: <i>Unintelligble</i><br>"}

					dat += "</li><br>"

				else if(C.input_type == "Execution Error")


					dat += {"<li><font color = #990000>[C.name]</font color>  <font color = #FF0000><a href='?src=\ref[src];delete=[i]'>\[X\]</a></font color><br>
						<u><font color = #787700>Output</font color></u>: \"[html_encode(C.parameters["message"])]\"<br>
						</li><br>"}

				CHECK_TICK

			dat += "</ol>"



	user << browse(HTML_SKELETON(dat), "window=comm_monitor;size=575x400")
	onclose(user, "server_control")

	temp = ""
	return


/obj/machinery/computer/telecomms/server/Topic(href, href_list)
	if(..())
		return


	add_fingerprint(usr)
	usr.set_machine(src)

	if(href_list["viewserver"])
		screen = 1
		for(var/obj/machinery/telecomms/T in servers)
			if(T.id == href_list["viewserver"])
				SelectedServer = T
				break

	if(href_list["operation"])
		switch(href_list["operation"])

			if("release")
				servers = list()
				screen = 0

			if("mainmenu")
				screen = 0

			if("scan")
				if(servers.len > 0)
					temp = "<font color = #D70B00>- FAILED: CANNOT PROBE WHEN BUFFER FULL -</font color>"

				else
					find_servers()

					if(!servers.len)
						temp = "<font color = #D70B00>- FAILED: UNABLE TO LOCATE SERVERS IN \[[network]\] -</font color>"
					else
						temp = "<font color = #336699>- [servers.len] SERVERS PROBED & BUFFERED -</font color>"

					screen = 0

	if(href_list["delete"])

		if(!src.allowed(usr) && !emagged)
			to_chat(usr, "<span class='warning'>ACCESS DENIED.</span>")
			return

		if(SelectedServer)

			var/datum/comm_log_entry/D = SelectedServer.log_entries[text2num(href_list["delete"])]

			temp = "<font color = #336699>- DELETED ENTRY: [D.name] -</font color>"

			SelectedServer.log_entries.Remove(D)
			QDEL_NULL(D)

		else
			temp = "<font color = #D70B00>- FAILED: NO SELECTED MACHINE -</font color>"

	if(href_list["network"])
		var/newnet = sanitize(input(usr, "Which network do you want to view?", "Comm Monitor", network) as null|text)
		if(newnet && ((usr in range(1, src)) || issilicon(usr)))
			if(length(newnet) > 15)
				temp = "<font color = #D70B00>- FAILED: NETWORK TAG STRING TOO LENGHTLY -</font color>"

			else

				network = newnet
				screen = 0
				servers = list()
				temp = "<font color = #336699>- NEW NETWORK TAG SET IN ADDRESS \[[network]\] -</font color>"

	updateUsrDialog()
	return

/obj/machinery/computer/telecomms/server/attackby(var/obj/item/weapon/D as obj, var/mob/user as mob)
	if(..())
		return 1
	src.updateUsrDialog()

/obj/machinery/computer/telecomms/server/emag_act(mob/user)
	if(!emagged)
		playsound(src, 'sound/effects/sparks4.ogg', 75, 1)
		emagged = 1
		if(user)
			to_chat(user, "<span class='notice'>You disable the security protocols</span>")
		return 1

/obj/machinery/computer/telecomms/server/proc/find_servers()
	var/turf/our_turf = get_turf(src)
	if(!our_turf)
		return
	for(var/obj/machinery/telecomms/server/T in telecomms_list)
		if(T.network != network)
			continue
		var/turf/server_turf = get_turf(T)
		if(server_turf && server_turf.z == our_turf.z && get_dist(our_turf, server_turf) <= 25)
			servers |= T

	if(!long_range_scan)
		return
	// Piggyback on a relay on our z-level: it reaches the hubs it is linked to, which reach their servers
	for(var/obj/machinery/telecomms/relay/R in telecomms_list)
		if(!R.on || !R.receiving)
			continue
		var/turf/relay_turf = get_turf(R)
		if(!relay_turf || relay_turf.z != our_turf.z)
			continue
		for(var/obj/machinery/telecomms/hub/H in R.links)
			if(!H.on)
				continue
			for(var/obj/machinery/telecomms/server/T in H.links)
				if(T.network == network)
					servers |= T

//This one can reach the station's servers through a relay on its z-level, like the mining outpost relay
/obj/machinery/computer/telecomms/server/hackershack
	name = "hacked telecommunications server monitoring console"
	desc = "This one seems to have been upgraded with extremely fragile custom-built subspace amplifiers and hyperwave filters."
	circuit = "/obj/item/weapon/circuitboard/comm_server/hackershack"
	network = "tcommsat"
	emagged = 1
	long_range_scan = TRUE
