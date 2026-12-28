//This file was auto-corrected by findeclaration.exe on 25.5.2012 20:42:31

#define MEDDATA_DEFAULT 1
#define MEDDATA_LIST_RECORDS 2
#define MEDDATA_RECORDS_MAINT 3
#define MEDDATA_PHOTO 4 // unsued
#define MEDDATA_PATHOGEN_DATABASE 5
#define MEDDATA_MEDBOT_TRACKING 6

/obj/machinery/computer/med_data//TODO:SANITY
	name = "Medical Records"
	desc = "This can be used to check medical records."
	icon_state = "medcomp"
	req_one_access = list(access_medical, access_forensics_lockers)
	circuit = "/obj/item/weapon/circuitboard/med_data"
	var/authenticated = null
	var/rank = null
	var/screen = null
	var/datum/data/record/active1 = null
	var/datum/data/record/active2 = null
	var/a_id = null
	var/temp = null
	var/printing = null

	light_color = LIGHT_COLOR_BLUE

/obj/machinery/computer/med_data/attack_paw(user as mob)
	return attack_hand(user)

/obj/machinery/computer/med_data/attack_hand(var/mob/user)
	. = ..()

	if(.)
		return
	var/dat
	if (temp)
		dat = text("<TT>[temp]</TT><BR><BR><A href='?src=\ref[src];temp=1'>Clear Screen</A>")
	else
		dat = text("Confirm Identity: <A href='?src=\ref[];scan=1'>[]</A><HR>", src, (scan ? text("[]", scan.name) : "----------"))
		if (authenticated)
			switch(screen)
				if(MEDDATA_DEFAULT)
					dat += {"
<A href='?src=\ref[src];search=1'>Search Records</A>
<BR><A href='?src=\ref[src];screen=[MEDDATA_LIST_RECORDS]'>List Records</A>
<BR>
<BR><A href='?src=\ref[src];screen=[MEDDATA_PATHOGEN_DATABASE]'>Pathogen Database</A>
<BR><A href='?src=\ref[src];screen=[MEDDATA_MEDBOT_TRACKING]>Medbot Tracking</A>
<BR>
<BR><A href='?src=\ref[src];screen=[MEDDATA_RECORDS_MAINT]'>Record Maintenance</A>
<BR><A href='?src=\ref[src];logout=1'>{Log Out}</A><BR>
"}
				if(MEDDATA_LIST_RECORDS)
					dat += "<B>Record List</B>:<HR>"
					if(!isnull(data_core.general))
						for(var/datum/data/record/R in sortRecord(data_core.general))
							dat += text("<A href='?src=\ref[];d_rec=\ref[]'>[]: []<BR>", src, R, R.fields["id"], R.fields["name"])
					dat += text("<HR><A href='?src=\ref[];screen=1'>Back</A>", src)
				if(MEDDATA_RECORDS_MAINT)
					dat += text("<B>Records Maintenance</B><HR>\n<A href='?src=\ref[];back=1'>Backup To Disk</A><BR>\n<A href='?src=\ref[];u_load=1'>Upload From disk</A><BR>\n<A href='?src=\ref[];del_all=1'>Delete All Records</A><BR>\n<BR>\n<A href='?src=\ref[];screen=1'>Back</A>", src, src, src, src)
				if(4.0)
					var/icon/front = new(active1.fields["photo"], dir = SOUTH)
					var/icon/side = new(active1.fields["photo"], dir = WEST)
					user << browse_rsc(front, "front.png")
					user << browse_rsc(side, "side.png")
					dat += "<CENTER><B>Medical Record</B></CENTER><BR>"
					if ((istype(active1, /datum/data/record) && data_core.general.Find(active1)))
						dat += "<table><tr><td>Name: [active1.fields["name"]] \
								ID: [active1.fields["id"]]<BR>\n	\
								Sex: <A href='?src=\ref[src];field=sex'>[active1.fields["sex"]]</A><BR>\n	\
								Age: <A href='?src=\ref[src];field=age'>[active1.fields["age"]]</A><BR>\n	\
								Fingerprint: <A href='?src=\ref[src];field=fingerprint'>[active1.fields["fingerprint"]]</A><BR>\n	\
								Physical Status: <A href='?src=\ref[src];field=p_stat'>[active1.fields["p_stat"]]</A><BR>\n	\
								Mental Status: <A href='?src=\ref[src];field=m_stat'>[active1.fields["m_stat"]]</A><BR></td><td align = center valign = top> \
								Photo:<br><img src=front.png height=64 width=64 border=5><img src=side.png height=64 width=64 border=5></td></tr></table>"
					else
						dat += "<B>General Record Lost!</B><BR>"
					if ((istype(active2, /datum/data/record) && data_core.medical.Find(active2)))
						dat += text("<BR>\n<CENTER><B>Medical Data</B></CENTER><BR>\nBlood Type: <A href='?src=\ref[];field=b_type'>[]</A><BR>\nDNA: <A href='?src=\ref[];field=b_dna'>[]</A><BR>\n<BR>\nMinor Disabilities: <A href='?src=\ref[];field=mi_dis'>[]</A><BR>\nDetails: <A href='?src=\ref[];field=mi_dis_d'>[]</A><BR>\n<BR>\nMajor Disabilities: <A href='?src=\ref[];field=ma_dis'>[]</A><BR>\nDetails: <A href='?src=\ref[];field=ma_dis_d'>[]</A><BR>\n<BR>\nAllergies: <A href='?src=\ref[];field=alg'>[]</A><BR>\nDetails: <A href='?src=\ref[];field=alg_d'>[]</A><BR>\n<BR>\nCurrent Diseases: <A href='?src=\ref[];field=cdi'>[]</A> (per disease info placed in log/comment section)<BR>\nDetails: <A href='?src=\ref[];field=cdi_d'>[]</A><BR>\n<BR>\nImportant Notes:<BR>\n\t<A href='?src=\ref[];field=notes'>[]</A><BR>\n<BR>\n<CENTER><B>Comments/Log</B></CENTER><BR>", src, active2.fields["b_type"], src, active2.fields["b_dna"], src, active2.fields["mi_dis"], src, active2.fields["mi_dis_d"], src, active2.fields["ma_dis"], src, active2.fields["ma_dis_d"], src, active2.fields["alg"], src, active2.fields["alg_d"], src, active2.fields["cdi"], src, active2.fields["cdi_d"], src, active2.fields["notes"])
						var/counter = 1
						while(active2.fields[text("com_[]", counter)])
							dat += text("[]<BR><A href='?src=\ref[];del_c=[]'>Delete Entry</A><BR><BR>", active2.fields[text("com_[]", counter)], src, counter)
							counter++
						dat += text("<A href='?src=\ref[];add_c=1'>Add Entry</A><BR><BR>", src)
						dat += text("<A href='?src=\ref[];del_r=1'>Delete Record (Medical Only)</A><BR><BR>", src)
					else
						dat += "<B>Medical Record Lost!</B><BR>"
						dat += text("<A href='?src=\ref[src];new=1'>New Record</A><BR><BR>")
					dat += text("\n<A href='?src=\ref[];print_p=1'>Print Record</A><BR>\n<A href='?src=\ref[];screen=2'>Back</A><BR>", src, src)
				if(MEDDATA_PATHOGEN_DATABASE)
					dat += "<CENTER><B>Pathogen Database</B></CENTER>"
					/*	Advanced diseases is weak! Feeble! Glory to virus2!
					for(var/Dt in typesof(/datum/disease/))
						var/datum/disease/Dis = new Dt(0)
						if(istype(Dis, /datum/disease/advance))
							continue // TODO (tm): Add advance diseases to the virus database which no one uses.
						if(!Dis.desc)
							continue
						dat += "<br><a href='?src=\ref[src];vir=[Dt]'>[Dis.name]</a>"
					*/
					for (var/ID in virusDB)
						var/datum/data/record/v = virusDB[ID]
						var/virusname = v.fields["name"]
						var/virusnickname = v.fields["nickname"]
						if (virusnickname)
							virusnickname = " ([virusnickname])" // Adding parenthesis for style and emphasis.
						dat += " <br><a href='?src=\ref[src];vir=\ref[v]'>[virusname][virusnickname]</a>"

					dat += "<br><a href='?src=\ref[src];screen=1'>Back</a>"
				if(MEDDATA_MEDBOT_TRACKING)

					dat += {"<center><b>Medical Robot Monitor</b></center>
						<a href='?src=\ref[src];screen=1'>Back</a>
						<br><b>Medical Robots:</b>"}
					var/bdat = null
					for(var/obj/machinery/bot/medbot/M in machines)

						if(M.get_virtual_z() != get_virtual_z())
							continue	//only find medibots on the same vLevel as the computer
						var/turf/bl = get_turf(M)
						if(bl)	//if it can't find a turf for the medibot, then it probably shouldn't be showing up
							var/list/bot_coords = bl.get_display_coords()
							bdat += "[M.name] - <b>\[[bot_coords[1]],[bot_coords[2]]\]</b> - [M.on ? "Online" : "Offline"]<br>"
							if((!isnull(M.reagent_glass)) && M.use_beaker)
								bdat += "Reservoir: \[[M.reagent_glass.reagents.total_volume]/[M.reagent_glass.reagents.maximum_volume]\]<br>"
							else
								bdat += "Using Internal Synthesizer.<br>"
					if(!bdat)
						dat += "<br><center>None detected</center>"
					else
						dat += "<br>[bdat]"

				else
		else
			dat += text("<A href='?src=\ref[];login=1'>{Log In}</A>", src)
	user << browse(HTML_SKELETON_TITLE("Medical Records", "<TT>[dat]</TT>"), "window=med_rec")
	onclose(user, "med_rec")
	return


/obj/machinery/computer/med_data/attackby(var/obj/item/O, var/mob/living/user)
	if(istype(O, /obj/item/weapon/card/id) && !scan)
		if(usr.drop_item(O, src))
			scan = O
			to_chat(user, "You insert \the [O].")
	if (istype(user) && authenticated && (screen == 4.0) && active1)
		if(istype(O, /obj/item/weapon/photo/id))
			var/obj/item/weapon/photo/id/photo_id = O
			if (photo_id.four_sides)
				if (alert("Do you want to update the records with this ID photo?",,"Yes","No") == "Yes")
					if (user && !user.incapacitated() && Adjacent(user) && photo_id && (photo_id == user.get_active_hand()) && authenticated && (screen == 4.0) && active1)
						active1.fields["photo"] = photo_id.four_sides
						visible_message("<span class='notice'>[bicon(src)] Database updated.</span>")
						playsound(src, 'sound/machines/twobeep.ogg', 50, 0)
						updateUsrDialog()
		if(istype(O,/obj/item/device/detective_scanner/forger))
			var/obj/item/device/detective_scanner/forger/F = O
			if(active1.fields["fingerprint"])
				var/list/customprints = list()
				var/print = active1.fields["fingerprint"]
				to_chat(user,"<span class='notice'>You scan the fingerprints from the active record and add them to the custom fingerprints. It will be tied to the next applicable scanned item.</span>")
				customprints[print] = print
				F.custom_forgery[1] = customprints ? customprints.Copy() : null
			if(active2 && active2.fields["b_dna"] && active2.fields["b_type"])
				var/list/customblood = list()
				var/blood = active2.fields["b_dna"]
				var/bloodtype = active2.fields["b_type"]
				to_chat(user,"<span class='notice'>You scan the blood type and DNA from the active record and add them to the custom blood data. It will be tied to the next applicable scanned item.</span>")
				customblood[blood] = bloodtype
				F.custom_forgery[3] = customblood ? customblood.Copy() : null
	..()

/obj/machinery/computer/med_data/proc/pathogen_dat(var/datum/data/record/v)
	var/dat = {"<center><b>GNAv2 [v.fields["name"]][v.fields["nickname"] ? " \"[v.fields["nickname"]]\"" : ""]</b></center>
	<br><b>Nickname:</b> <A href='?src=\ref[src];field=vir_nickname;edit_vir=\ref[v]'>[v.fields["nickname"] ? "[v.fields["nickname"]]" : "(input)"]</A>
	<br><b>Dangerousness:</b> <A href='?src=\ref[src];field=danger_vir;edit_vir=\ref[v]'>[v.fields["danger"]]</A>
	<br><b>Antigen:</b> [v.fields["antigen"]]
	<br><b>Spread:</b> [v.fields["spread type"]]
	<br><b>Details:</b><br>[v.fields["description"]]<br/>
	<A href='?src=\ref[src];field=vir_desc;edit_vir=\ref[v]'>[v.fields["custom_desc"]]</A>
	<br><b>Management:</b><br> <A href='?src=\ref[src];field=del_vir;del_vir=\ref[v]'>Delete</A>"}
	return dat

// The pathogen record a link is about, which has to be in the database.
/obj/machinery/computer/med_data/proc/find_pathogen(var/ref)
	for(var/ID in virusDB)
		if("\ref[virusDB[ID]]" == ref)
			return virusDB[ID]

/obj/machinery/computer/med_data/Topic(href, href_list)
	if(..())
		return
	if (!( data_core.general.Find(active1) ))
		active1 = null
	if (!( data_core.medical.Find(active2) ))
		active2 = null
	if ((usr.contents.Find(src) || (in_range(src, usr) && istype(loc, /turf))) || isAdminGhost(usr) || (istype(usr, /mob/living/silicon)))
		usr.set_machine(src)
		if (href_list["temp"])
			temp = null
		if (href_list["scan"])
			if (scan)

				if(ishuman(usr))
					scan.forceMove(usr.loc)

					if(!usr.get_active_hand())
						usr.put_in_hands(scan)

					scan = null

				else
					scan.forceMove(loc)
					scan = null

			else
				var/obj/item/I = usr.get_active_hand()
				if (istype(I, /obj/item/weapon/card/id))
					if(usr.drop_item(I, src))
						scan = I
		else if (href_list["logout"])
			authenticated = null
			screen = null
			active1 = null
			active2 = null

		else if (href_list["login"])
			if(isAdminGhost(usr))
				active1 = null
				active2 = null
				authenticated = "Commander Green"
				rank = "Central Commander"
				screen = 1

			if (istype(usr, /mob/living/silicon/ai))
				active1 = null
				active2 = null
				authenticated = usr.name
				rank = "AI"
				screen = 1

			else if (istype(usr, /mob/living/silicon/robot))
				active1 = null
				active2 = null
				authenticated = usr.name
				var/mob/living/silicon/robot/R = usr
				rank = "[R.modtype] [R.braintype]"
				screen = 1

			else if (istype(scan, /obj/item/weapon/card/id))
				active1 = null
				active2 = null
				if (check_access(scan))
					authenticated = scan.registered_name
					rank = scan.assignment
					screen = 1
		if (authenticated)

			if(href_list["screen"])
				screen = text2num(href_list["screen"])
				if(screen < 1)
					screen = 1

				active1 = null
				active2 = null

			if(href_list["vir"])
				var/datum/data/record/v = find_pathogen(href_list["vir"])
				if(v)
					temp = pathogen_dat(v)

			if (href_list["del_all"])
				temp = text("Are you sure you wish to delete all records?<br>\n\t<A href='?src=\ref[];temp=1;del_all2=1'>Yes</A><br>\n\t<A href='?src=\ref[];temp=1'>No</A><br>", src, src)

			if (href_list["del_all2"])
				for(var/datum/data/record/R in data_core.medical)
					QDEL_NULL(R)
					//Foreach goto(494)
				temp = "All records deleted."

			if (href_list["field"])
				var/a1 = active1
				var/a2 = active2
				switch(href_list["field"])
					if("fingerprint")
						if (istype(active1, /datum/data/record))
							var/t1 = copytext(sanitize(input("Please input fingerprint hash:", "Med. records", active1.fields["fingerprint"], null)  as text),1,MAX_MESSAGE_LEN)
							if ((!( t1 ) || !( authenticated ) || usr.stat || usr.restrained() || (!in_range(src, usr) && (!istype(usr, /mob/living/silicon))) || active1 != a1))
								return
							active1.fields["fingerprint"] = t1
					if("sex")
						if (istype(active1, /datum/data/record))
							if (active1.fields["sex"] == "Male")
								active1.fields["sex"] = "Female"
							else
								active1.fields["sex"] = "Male"
					if("age")
						if (istype(active1, /datum/data/record))
							var/t1 = input("Please input age:", "Med. records", active1.fields["age"], null)  as num
							if ((!( t1 ) || !( authenticated ) || usr.stat || usr.restrained() || (!in_range(src, usr) && (!istype(usr, /mob/living/silicon))) || active1 != a1))
								return
							active1.fields["age"] = t1
					if("mi_dis")
						if (istype(active2, /datum/data/record))
							var/t1 = copytext(sanitize(input("Please input minor disabilities list:", "Med. records", active2.fields["mi_dis"], null)  as text),1,MAX_MESSAGE_LEN)
							if ((!( t1 ) || !( authenticated ) || usr.stat || usr.restrained() || (!in_range(src, usr) && (!istype(usr, /mob/living/silicon))) || active2 != a2))
								return
							active2.fields["mi_dis"] = t1
					if("mi_dis_d")
						if (istype(active2, /datum/data/record))
							var/t1 = copytext(sanitize(input("Please summarize minor dis.:", "Med. records", active2.fields["mi_dis_d"], null)  as message),1,MAX_MESSAGE_LEN)
							if ((!( t1 ) || !( authenticated ) || usr.stat || usr.restrained() || (!in_range(src, usr) && (!istype(usr, /mob/living/silicon))) || active2 != a2))
								return
							active2.fields["mi_dis_d"] = t1
					if("ma_dis")
						if (istype(active2, /datum/data/record))
							var/t1 = copytext(sanitize(input("Please input major diabilities list:", "Med. records", active2.fields["ma_dis"], null)  as text),1,MAX_MESSAGE_LEN)
							if ((!( t1 ) || !( authenticated ) || usr.stat || usr.restrained() || (!in_range(src, usr) && (!istype(usr, /mob/living/silicon))) || active2 != a2))
								return
							active2.fields["ma_dis"] = t1
					if("ma_dis_d")
						if (istype(active2, /datum/data/record))
							var/t1 = copytext(sanitize(input("Please summarize major dis.:", "Med. records", active2.fields["ma_dis_d"], null)  as message),1,MAX_MESSAGE_LEN)
							if ((!( t1 ) || !( authenticated ) || usr.stat || usr.restrained() || (!in_range(src, usr) && (!istype(usr, /mob/living/silicon))) || active2 != a2))
								return
							active2.fields["ma_dis_d"] = t1
					if("alg")
						if (istype(active2, /datum/data/record))
							var/t1 = copytext(sanitize(input("Please state allergies:", "Med. records", active2.fields["alg"], null)  as text),1,MAX_MESSAGE_LEN)
							if ((!( t1 ) || !( authenticated ) || usr.stat || usr.restrained() || (!in_range(src, usr) && (!istype(usr, /mob/living/silicon))) || active2 != a2))
								return
							active2.fields["alg"] = t1
					if("alg_d")
						if (istype(active2, /datum/data/record))
							var/t1 = copytext(sanitize(input("Please summarize allergies:", "Med. records", active2.fields["alg_d"], null)  as message),1,MAX_MESSAGE_LEN)
							if ((!( t1 ) || !( authenticated ) || usr.stat || usr.restrained() || (!in_range(src, usr) && (!istype(usr, /mob/living/silicon))) || active2 != a2))
								return
							active2.fields["alg_d"] = t1
					if("cdi")
						if (istype(active2, /datum/data/record))
							var/t1 = copytext(sanitize(input("Please state diseases:", "Med. records", active2.fields["cdi"], null)  as text),1,MAX_MESSAGE_LEN)
							if ((!( t1 ) || !( authenticated ) || usr.stat || usr.restrained() || (!in_range(src, usr) && (!istype(usr, /mob/living/silicon))) || active2 != a2))
								return
							active2.fields["cdi"] = t1
					if("cdi_d")
						if (istype(active2, /datum/data/record))
							var/t1 = copytext(sanitize(input("Please summarize diseases:", "Med. records", active2.fields["cdi_d"], null)  as message),1,MAX_MESSAGE_LEN)
							if ((!( t1 ) || !( authenticated ) || usr.stat || usr.restrained() || (!in_range(src, usr) && (!istype(usr, /mob/living/silicon))) || active2 != a2))
								return
							active2.fields["cdi_d"] = t1
					if("notes")
						if (istype(active2, /datum/data/record))
							var/t1 = copytext(sanitize(input("Please summarize notes:", "Med. records", active2.fields["notes"], null)  as message),1,MAX_MESSAGE_LEN)
							if ((!( t1 ) || !( authenticated ) || usr.stat || usr.restrained() || (!in_range(src, usr) && (!istype(usr, /mob/living/silicon))) || active2 != a2))
								return
							active2.fields["notes"] = t1
					if("p_stat")
						if (istype(active1, /datum/data/record))
							temp = text("<B>Physical Condition:</B><BR>\n\t<A href='?src=\ref[];temp=1;p_stat=ssd'>*SSD*</A><BR>\n\t<A href='?src=\ref[];temp=1;p_stat=deceased'>*Deceased*</A><BR>\n\t<A href='?src=\ref[];temp=1;p_stat=unconscious'>*Unconscious*</A><BR>\n\t<A href='?src=\ref[];temp=1;p_stat=active'>Active</A><BR>\n\t<A href='?src=\ref[];temp=1;p_stat=unfit'>Physically Unfit</A><BR>", src, src, src, src, src)
					if("m_stat")
						if (istype(active1, /datum/data/record))
							temp = text("<B>Mental Condition:</B><BR>\n\t<A href='?src=\ref[];temp=1;m_stat=insane'>*Insane*</A><BR>\n\t<A href='?src=\ref[];temp=1;m_stat=unstable'>*Unstable*</A><BR>\n\t<A href='?src=\ref[];temp=1;m_stat=watch'>*Watch*</A><BR>\n\t<A href='?src=\ref[];temp=1;m_stat=stable'>Stable</A><BR>", src, src, src, src)
					if("b_type")
						if (istype(active2, /datum/data/record))
							temp = text("<B>Blood Type:</B><BR>\n\t<A href='?src=\ref[];temp=1;b_type=an'>A-</A> <A href='?src=\ref[];temp=1;b_type=ap'>A+</A><BR>\n\t<A href='?src=\ref[];temp=1;b_type=bn'>B-</A> <A href='?src=\ref[];temp=1;b_type=bp'>B+</A><BR>\n\t<A href='?src=\ref[];temp=1;b_type=abn'>AB-</A> <A href='?src=\ref[];temp=1;b_type=abp'>AB+</A><BR>\n\t<A href='?src=\ref[];temp=1;b_type=on'>O-</A> <A href='?src=\ref[];temp=1;b_type=op'>O+</A><BR>", src, src, src, src, src, src, src, src)
					if("b_dna")
						if (istype(active1, /datum/data/record))
							var/t1 = copytext(sanitize(input("Please input DNA hash:", "Med. records", active1.fields["dna"], null)  as text),1,MAX_MESSAGE_LEN)
							if ((!( t1 ) || !( authenticated ) || usr.stat || usr.restrained() || (!in_range(src, usr) && (!istype(usr, /mob/living/silicon))) || active1 != a1))
								return
							active1.fields["dna"] = t1
					/*
					if("vir_name")
						var/datum/data/record/v = find_pathogen(href_list["edit_vir"])
						if (v)
							var/t1 = copytext(sanitize(input("Please input pathogen name:", "VirusDB", v.fields["name"], null)  as text),1,MAX_MESSAGE_LEN)
							if ((!( t1 ) || !( authenticated ) || usr.stat || usr.restrained() || (!in_range(src, usr) && (!istype(usr, /mob/living/silicon))) || active1 != a1))
								return
							v.fields["name"] = t1
					*/
					if("vir_nickname")
						var/datum/data/record/v = find_pathogen(href_list["edit_vir"])
						if (v)
							var/t1 = copytext(sanitize(input("Please input pathogen nickname:", "VirusDB", v.fields["nickname"], null)  as text),1,MAX_MESSAGE_LEN)
							if ((!( t1 ) || !( authenticated ) || usr.stat || usr.restrained() || (!in_range(src, usr) && (!istype(usr, /mob/living/silicon))) || active1 != a1))
								return
							v.fields["nickname"] = t1
							temp = pathogen_dat(v)
					if("vir_desc")
						var/datum/data/record/v = find_pathogen(href_list["edit_vir"])
						if (v)
							var/t1 = copytext(sanitize(input("Please input information about pathogen:", "VirusDB", v.fields["custom_desc"], null)  as message),1,MAX_MESSAGE_LEN)
							if ((!( t1 ) || !( authenticated ) || usr.stat || usr.restrained() || (!in_range(src, usr) && (!istype(usr, /mob/living/silicon))) || active1 != a1))
								return
							v.fields["custom_desc"] = t1
							temp = pathogen_dat(v)
					if("danger_vir")
						var/datum/data/record/v = find_pathogen(href_list["edit_vir"])
						if (v)
							temp = text("<B>Pathogen Dangerousness:</B><BR>\n\t<A href='?src=\ref[];temp=1;danger_vir=dangerous;edit_vir=\ref[v]'>*DANGEROUS*</A><BR>\n\t<A href='?src=\ref[];temp=1;danger_vir=undetermined;edit_vir=\ref[v]'>Undetermined</A><BR>\n\t<A href='?src=\ref[];temp=1;danger_vir=safe;edit_vir=\ref[v]'>Safe</A><BR>", src, src, src)
					if("del_vir")
						var/datum/data/record/V = find_pathogen(href_list["del_vir"])
						if(V)
							virusDB.Remove("[V.fields["id"]]-[V.fields["sub"]]")
							qdel(V)
							temp = "Record Deleted."
							screen = MEDDATA_PATHOGEN_DATABASE

			if (href_list["p_stat"])
				if (active1)
					switch(href_list["p_stat"])
						if("deceased")
							active1.fields["p_stat"] = "*Deceased*"
						if("ssd")
							active1.fields["p_stat"] = "*SSD*"
						if("active")
							active1.fields["p_stat"] = "Active"
						if("unfit")
							active1.fields["p_stat"] = "Physically Unfit"
						if("disabled")
							active1.fields["p_stat"] = "Disabled"

			if (href_list["m_stat"])
				if (active1)
					switch(href_list["m_stat"])
						if("insane")
							active1.fields["m_stat"] = "*Insane*"
						if("unstable")
							active1.fields["m_stat"] = "*Unstable*"
						if("watch")
							active1.fields["m_stat"] = "*Watch*"
						if("stable")
							active1.fields["m_stat"] = "Stable"


			if (href_list["b_type"])
				if (active2)
					switch(href_list["b_type"])
						if("an")
							active2.fields["b_type"] = "A-"
						if("bn")
							active2.fields["b_type"] = "B-"
						if("abn")
							active2.fields["b_type"] = "AB-"
						if("on")
							active2.fields["b_type"] = "O-"
						if("ap")
							active2.fields["b_type"] = "A+"
						if("bp")
							active2.fields["b_type"] = "B+"
						if("abp")
							active2.fields["b_type"] = "AB+"
						if("op")
							active2.fields["b_type"] = "O+"

			if (href_list["danger_vir"])
				var/datum/data/record/v = find_pathogen(href_list["edit_vir"])
				if (v)
					switch(href_list["danger_vir"])
						if("dangerous")
							v.fields["danger"] = "*DANGEROUS*"
						if("undetermined")
							v.fields["danger"] = "Undetermined"
						if("safe")
							v.fields["danger"] = "Safe"
					temp = pathogen_dat(v)

			if (href_list["del_r"])
				if (active2)
					temp = text("Are you sure you wish to delete the record (Medical Portion Only)?<br>\n\t<A href='?src=\ref[];temp=1;del_r2=1'>Yes</A><br>\n\t<A href='?src=\ref[];temp=1'>No</A><br>", src, src)

			if (href_list["del_r2"])
				if (active2)
					QDEL_NULL(active2)

			if (href_list["d_rec"])
				var/datum/data/record/R = locate(href_list["d_rec"])
				var/datum/data/record/M = locate(href_list["d_rec"])
				if (!( data_core.general.Find(R) ))
					temp = "Record Not Found!"
					return
				for(var/datum/data/record/E in data_core.medical)
					if ((E.fields["name"] == R.fields["name"] || E.fields["id"] == R.fields["id"]))
						M = E
					else
						//Foreach continue //goto(2540)
				active1 = R
				active2 = M
				screen = 4

			if (href_list["new"])
				if ((istype(active1, /datum/data/record) && !( istype(active2, /datum/data/record) )))
					var/datum/data/record/R = new /datum/data/record(  )
					R.fields["name"] = active1.fields["name"]
					R.fields["id"] = active1.fields["id"]
					R.name = text("Medical Record #[]", R.fields["id"])
					R.fields["b_type"] = "Unknown"
					R.fields["b_dna"] = "Unknown"
					R.fields["mi_dis"] = "None"
					R.fields["mi_dis_d"] = "No minor disabilities have been declared."
					R.fields["ma_dis"] = "None"
					R.fields["ma_dis_d"] = "No major disabilities have been diagnosed."
					R.fields["alg"] = "None"
					R.fields["alg_d"] = "No allergies have been detected in this patient."
					R.fields["cdi"] = "None"
					R.fields["cdi_d"] = "No diseases have been diagnosed at the moment."
					R.fields["notes"] = "No notes."
					data_core.medical += R
					active2 = R
					screen = 4

			if (href_list["add_c"])
				if (!( istype(active2, /datum/data/record) ))
					return
				var/a2 = active2
				var/t1 = copytext(sanitize(input("Add Comment:", "Med. records", null, null)  as message),1,MAX_MESSAGE_LEN)
				if ((!( t1 ) || !( authenticated ) || usr.stat || usr.restrained() || (!in_range(src, usr) && (!istype(usr, /mob/living/silicon))) || active2 != a2))
					return
				var/counter = 1
				while(active2.fields[text("com_[]", counter)])
					counter++
				active2.fields[text("com_[counter]")] = text("Made by [authenticated] ([rank]) on [time2text(world.realtime, "DDD MMM DD")] [worldtime2text(give_seconds = TRUE)], [game_year]<BR>[t1]")

			if (href_list["del_c"])
				if ((istype(active2, /datum/data/record) && active2.fields[text("com_[]", href_list["del_c"])]))
					active2.fields[text("com_[]", href_list["del_c"])] = "<B>Deleted</B>"

			if (href_list["search"])
				var/norange = (usr.mutations && usr.mutations.len && (M_TK in usr.mutations))
				var/t1 = copytext(sanitize(input("Search String: (Name, DNA, or ID)", "Med. records", null, null)  as text),1,MAX_MESSAGE_LEN)
				if ((!( t1 ) || usr.stat || !( authenticated ) || usr.restrained() || ((!in_range(src, usr)) && (!istype(usr, /mob/living/silicon)) && !norange)))
					return
				active1 = null
				active2 = null
				t1 = lowertext(t1)
				for(var/datum/data/record/R in data_core.medical)
					if ((lowertext(R.fields["name"]) == t1 || t1 == lowertext(R.fields["id"]) || t1 == lowertext(R.fields["b_dna"])))
						active2 = R
					else
						//Foreach continue //goto(3229)
				if (!( active2 ))
					temp = text("Could not locate record [].", sanitize(t1))
				else
					for(var/datum/data/record/E in data_core.general)
						if ((E.fields["name"] == active2.fields["name"] || E.fields["id"] == active2.fields["id"]))
							active1 = E
						else
							//Foreach continue //goto(3334)
					screen = 4

			if (href_list["print_p"])
				if (!( printing ))
					printing = 1
					sleep(50)
					var/obj/item/weapon/paper/P = new /obj/item/weapon/paper( loc )
					P.info = "<CENTER><B>Medical Record</B></CENTER><BR>"
					if ((istype(active1, /datum/data/record) && data_core.general.Find(active1)))
						P.info += text("Name: [] ID: []<BR>\nSex: []<BR>\nAge: []<BR>\nFingerprint: []<BR>\nPhysical Status: []<BR>\nMental Status: []<BR>", active1.fields["name"], active1.fields["id"], active1.fields["sex"], active1.fields["age"], active1.fields["fingerprint"], active1.fields["p_stat"], active1.fields["m_stat"])
					else
						P.info += "<B>General Record Lost!</B><BR>"
					if ((istype(active2, /datum/data/record) && data_core.medical.Find(active2)))
						P.info += text("<BR>\n<CENTER><B>Medical Data</B></CENTER><BR>\nBlood Type: []<BR>\nDNA: []<BR>\n<BR>\nMinor Disabilities: []<BR>\nDetails: []<BR>\n<BR>\nMajor Disabilities: []<BR>\nDetails: []<BR>\n<BR>\nAllergies: []<BR>\nDetails: []<BR>\n<BR>\nCurrent Diseases: [] (per disease info placed in log/comment section)<BR>\nDetails: []<BR>\n<BR>\nImportant Notes:<BR>\n\t[]<BR>\n<BR>\n<CENTER><B>Comments/Log</B></CENTER><BR>", active2.fields["b_type"], active2.fields["b_dna"], active2.fields["mi_dis"], active2.fields["mi_dis_d"], active2.fields["ma_dis"], active2.fields["ma_dis_d"], active2.fields["alg"], active2.fields["alg_d"], active2.fields["cdi"], active2.fields["cdi_d"], active2.fields["notes"])
						var/counter = 1
						while(active2.fields[text("com_[]", counter)])
							P.info += text("[]<BR>", active2.fields[text("com_[]", counter)])
							counter++
					else
						P.info += "<B>Medical Record Lost!</B><BR>"
					P.info += "</TT>"
					P.name = "paper- 'Medical Record'"
					printing = null

	add_fingerprint(usr)
	updateUsrDialog()
	return

/obj/machinery/computer/med_data/emp_act(severity)
	if(stat & (BROKEN|NOPOWER|FORCEDISABLE))
		..(severity)
		return

	for(var/datum/data/record/R in data_core.medical)
		if(prob(10/severity))
			switch(rand(1,6))
				if(1)
					R.fields["name"] = "[pick(pick(first_names_male), pick(first_names_female))] [pick(last_names)]"
				if(2)
					R.fields["sex"]	= pick("Male", "Female")
				if(3)
					R.fields["age"] = rand(5, 85)
				if(4)
					R.fields["b_type"] = pick("A-", "B-", "AB-", "O-", "A+", "B+", "AB+", "O+")
				if(5)
					R.fields["p_stat"] = pick("*SSD*", "Active", "Physically Unfit", "Disabled")
				if(6)
					R.fields["m_stat"] = pick("*Insane*", "*Unstable*", "*Watch*", "Stable")
			continue

		else if(prob(1))
			QDEL_NULL(R)
			continue

	..(severity)


/obj/machinery/computer/med_data/laptop
	name = "Medical Laptop"
	desc = "A cheap laptop connected to the medical records."
	icon_state = "medlaptop"
	moody_state = "overlay_laptop"
	pass_flags = PASSTABLE | PASSRAILING
	machine_flags = 0

	anchored = 0
	density = 0

	light_color = LIGHT_COLOR_GREEN

	computer_flags = NO_ONOFF_ANIMS
