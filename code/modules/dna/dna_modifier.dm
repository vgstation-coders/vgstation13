#define DNA_BLOCK_SIZE 3

#define MAX_RADIATION_DURATION 20
#define MAX_RADIATION_INTENSITY 10

//list("data" = null, "owner" = null, "label" = null, "type" = null, "ue" = 0),
/datum/dna2/record
	var/datum/dna/dna = null
	var/types=0
	var/name="Empty"

	// Stuff for cloners
	var/id=null
	var/ckey=null
	var/mind=null
	var/list/languages = list()
	var/list/attack_log = list()
	var/default_language=null
	var/times_cloned=0
	var/talkcount
	var/clown

/datum/dna2/record/proc/GetData()
	var/list/ser=list("data" = null, "owner" = null, "label" = null, "type" = null, "ue" = 0)
	if(dna)
		ser["ue"] = (types & DNA2_BUF_UE) == DNA2_BUF_UE
		if(types & DNA2_BUF_SE)
			ser["data"] = dna.SE
		else
			ser["data"] = dna.UI
		ser["owner"] = src.dna.real_name
		ser["label"] = name
		if(types & DNA2_BUF_UI)
			ser["type"] = "ui"
		else
			ser["type"] = "se"
	return ser

/datum/dna2/record/proc/Clone()
	var/datum/dna2/record/new_copy = new
	if(dna)
		new_copy.dna = dna.Clone()
	new_copy.types = types
	new_copy.name = name
	new_copy.id = id
	new_copy.ckey = ckey
	new_copy.mind = mind
	new_copy.languages = languages.Copy()
	new_copy.attack_log = attack_log.Copy()
	new_copy.default_language = default_language
	new_copy.times_cloned = times_cloned
	new_copy.clown = clown

	return new_copy

/////////////////////////// DNA MACHINES
/obj/machinery/dna_scannernew
	name = "\improper DNA modifier"
	desc = "A machine that scans the DNA structures of an organism for use with adjacent machinery. Can modify an organism's DNA as well as perform other functions with the use of a console."
	icon = 'icons/obj/Cryogenic2.dmi'
	icon_state = "scanner_0"
	density = 1
	anchored = 1.0
	use_power = MACHINE_POWER_USE_IDLE
	idle_power_usage = 50
	active_power_usage = 300
	var/locked = 0
	var/mob/living/carbon/occupant = null
	var/obj/item/weapon/reagent_containers/glass/beaker = null
	var/injector_cooldown = 150 //Used by attachment
	machine_flags = SCREWTOGGLE | CROWDESTROY
	var/list/obj/machinery/computer/connected = list()
	var/last_message // Used by go_out()

	light_color = LIGHT_COLOR_CYAN
	use_auto_lights = 1
	light_range_on = 3
	light_power_on = 2

/obj/machinery/dna_scannernew/splashable()
	return FALSE

/obj/machinery/dna_scannernew/New()
	. = ..()

	component_parts = newlist(
		/obj/item/weapon/circuitboard/clonescanner,
		/obj/item/weapon/stock_parts/scanning_module,
		/obj/item/weapon/stock_parts/manipulator,
		/obj/item/weapon/stock_parts/micro_laser,
		/obj/item/weapon/stock_parts/console_screen
	)

	RefreshParts()

/obj/machinery/dna_scannernew/RefreshParts()
	var/efficiency = 0
	for(var/obj/item/weapon/stock_parts/SP in component_parts)
		if(!istype(SP,/obj/item/weapon/stock_parts/console_screen))
			efficiency += SP.rating-1
	injector_cooldown = initial(injector_cooldown) - 15*(efficiency)

/obj/machinery/dna_scannernew/allow_drop()
	return 0

/obj/machinery/dna_scannernew/relaymove(mob/user as mob)
	if(user.stat)
		return
	src.go_out(ejector = user)
	return


/obj/machinery/dna_scannernew/verb/eject()
	set src in oview(1)
	set category = "Object"
	set name = "Eject DNA Scanner"

	if(usr.isUnconscious() || istype(usr, /mob/living/simple_animal))
		return

	go_out(ejector = usr)

	add_fingerprint(usr)
	return

/obj/machinery/dna_scannernew/crowbarDestroy(mob/user, obj/item/tool/crowbar/I)
	if(occupant)
		to_chat(user, "<span class='warning'>\The [src] is occupied.</span>")
		return FALSE
	return ..()

/obj/machinery/dna_scannernew/Destroy()

	locked = FALSE // A locked scanner won't eject, and would delete its occupant
	go_out() //Eject everything

	if(connected.len)
		for(var/obj/machinery/computer/cloning/C in connected)
			if(src in C.scanners)
				C.scanners -= src
		for(var/obj/machinery/computer/scan_consolenew/C in connected)
			C.connected = null
		connected.Cut()

	. = ..()

/obj/machinery/dna_scannernew/verb/move_inside()
	set src in oview(1)
	set category = "Object"
	set name = "Enter DNA Scanner"

	if(usr.incapacitated() || usr.lying) //are you cuffed, dying, lying, stunned or other
		return
	if (!ishuman(usr) && !ismonkey(usr)) //Make sure they're a mob that has dna
		to_chat(usr, "<span class='notice'>You cannot enter \the [src].</span>")
		return
	if (ismanifested(usr))
		to_chat(usr, "<span class='notice'> For some reason, the scanner is unable to read your genes.</span>")//to prevent a loophole that allows cultist to turn manifested ghosts into normal humans

		return
	if (src.occupant)
		to_chat(usr, "<span class='notice'> <B>The scanner is already occupied!</B></span>")
		return
	usr.stop_pulling()
	usr.forceMove(src)
	usr.reset_view()
	src.occupant = usr
	src.icon_state = "scanner_1"
	src.add_fingerprint(usr)

/obj/machinery/dna_scannernew/MouseDropTo(atom/movable/O as mob|obj, mob/user as mob)
	if(!ismob(O)) //mobs only
		return
	if(O.loc == user || !isturf(O.loc) || !isturf(user.loc) || !user.Adjacent(O)) //no you can't pull things out of your ass
		return
	if(user.incapacitated() || user.lying) //are you cuffed, dying, lying, stunned or other
		return
	if(!Adjacent(user) || !user.Adjacent(src) || user.contents.Find(src)) // is the mob too far away from you, or are you too far away from the source
		return

	var/mob/living/L = O
	if(!istype(L))
		return

	put_in(L,user)

/obj/machinery/dna_scannernew/MouseDropFrom(over_object, src_location, var/turf/over_location, src_control, over_control, params)
	if(!ishigherbeing(usr) && !isrobot(usr) || usr.incapacitated() || usr.lying || !Adjacent(usr))
		return
	if(!occupant)
		to_chat(usr, "<span class='warning'>The sleeper is unoccupied!</span>")
		return
	if(isrobot(usr))
		var/mob/living/silicon/robot/robit = usr
		if(!HAS_MODULE_QUIRK(robit, MODULE_CAN_HANDLE_MEDICAL))
			to_chat(usr, "<span class='warning'>You do not have the means to do this!</span>")
			return
	over_location = get_turf(over_location)
	if(!istype(over_location) || over_location.density)
		return
	if(!Adjacent(over_location))
		return
	if(!(occupant == usr) && (!Adjacent(usr) || !usr.Adjacent(over_location)))
		return
	for(var/atom/movable/A in over_location.contents)
		if(A.density)
			if((A == src) || istype(A, /mob))
				continue
			return
	if(occupant == usr)
		visible_message("[usr] climbs out of \the [src].")
	else
		visible_message("[usr] removes [occupant.name] from \the [src].")
	go_out(over_location, ejector = usr)

/obj/machinery/dna_scannernew/attackby(var/obj/item/weapon/item as obj, var/mob/user as mob)
	if(istype(item, /obj/item/weapon/reagent_containers/glass))
		if(item.w_class > W_CLASS_SMALL)
			to_chat(user, "<span class='warning'>\The [item] is too big to fit.</span>")
			return
		if(beaker)
			to_chat(user, "<span class='warning'>A beaker is already loaded into the machine.</span>")
			return
		if(user.drop_item(beaker, src))
			beaker = item
			user.visible_message("[user] adds \a [item] to \the [src]!", "You add \a [item] to \the [src]!")
			if(connected.len)
				for(var/obj/machinery/computer/C in connected)
					SStgui.update_uis(C)
			return
	else if(istype(item, /obj/item/weapon/grab)) //sanity checks, you chucklefucks
		var/obj/item/weapon/grab/G = item
		if (!ismob(G.affecting))
			return
		if(put_in(G.affecting, user))
			qdel(G)
		return 1
	return ..()

/obj/machinery/dna_scannernew/proc/put_in(var/mob/M, var/mob/user)
	if(!istype(M))
		return FALSE
	if(M.locked_to)
		var/datum/locking_category/category = M.locked_to.get_lock_cat_for(M)
		if(!istype(category, /datum/locking_category/buckle/bed/roller))
			return FALSE
	else if(M.anchored)
		return FALSE

	if(ismanifested(M) || (!iscarbon(M) && !istype(M, /mob/living/slime_pile)))
		if(user)
			to_chat(user, "<span class='notice'>For some reason, the scanner is unable to read that organisms's genes.</span>")
		return

	if(user)
		if(!ishigherbeing(user) && !isrobot(user)) //No ghosts or mice putting people into the scanner
			return
		if(isrobot(user))
			var/mob/living/silicon/robot/robit = user
			if(!HAS_MODULE_QUIRK(robit, MODULE_CAN_HANDLE_MEDICAL))
				to_chat(user, "<span class='warning'>You do not have the means to do this!</span>")
				return

	for(var/mob/living/carbon/slime/S in range(1,M))
		if(S.Victim == M)
			if(user)
				to_chat(user, "<span class='warning'>[M] will not fit into \the [src] because they have a slime latched onto their head.</span>")
			return

	if(occupant)
		if(user)
			to_chat(user, "<span class='notice'>\The [src] is already occupied!</span>")
		return FALSE

	if(user && user.pulling == M)
		user.stop_pulling()
	if(user)
		add_fingerprint(user)
	M.unlock_from() //We checked above that they can ONLY be buckled to a rollerbed to allow this to happen!
	M.forceMove(src)
	M.reset_view()
	src.occupant = M
	src.icon_state = "scanner_1"
	if(connected.len)
		for(var/obj/machinery/computer/C in connected)
			SStgui.update_uis(C)

	if(user)
		if(M == user)
			visible_message("[user] climbs into \the [src].")
		else
			visible_message("[user] places [M] into \the [src].")
	else
		visible_message("\The [M] is placed into \the [src].")

	// search for ghosts, if the corpse is empty and the scanner is connected to a cloner
	for(dir in cardinal)
		var/obj/machinery/computer/cloning/C = locate(/obj/machinery/computer/cloning) in get_step(src, dir)
		if(C)
			C.update_icon()
			C.updateUsrDialog()
			M.ghost_reenter_alert("Your corpse has been placed into a cloning scanner. Return to your body if you want to be cloned!")
			break
	return TRUE

/mob/proc/ghost_reenter_alert(var/message) //!M.client = mob has ghosted out of their body
	if(!client && mind)
		var/mob/dead/observer/ghost = mind_can_reenter(mind)
		if(ghost)
			var/mob/ghostmob = ghost.get_top_transmogrification()
			if(ghostmob)
				ghostmob << 'sound/effects/adminhelp.ogg'
				to_chat(ghostmob, "<span class='interface big'><span class='bold'>[message]</span> \
					(Verbs -> Ghost -> Re-enter corpse, or <a href='?src=\ref[ghost];reentercorpse=1'>click here!</a>)</span>")
				return TRUE
	return FALSE

/obj/machinery/dna_scannernew/conveyor_act(var/atom/movable/AM, var/obj/machinery/conveyor/CB)
	if(isliving(AM))
		var/mob/living/L = AM
		if(L.lying)
			if(put_in(L))
				return TRUE
	return FALSE

#define DNASCANNER_MESSAGE_INTERVAL 1 SECONDS

/obj/machinery/dna_scannernew/Exited(var/atom/movable/O) // Used for teleportation from within the scanner.
	if (O == occupant)
		occupant = null
		icon_state = "scanner_0"
		for(dir in cardinal)
			var/obj/machinery/computer/cloning/C = locate(/obj/machinery/computer/cloning) in get_step(src, dir)
			if(C)
				C.update_icon()
				C.updateUsrDialog()

/obj/machinery/dna_scannernew/proc/go_out(var/exit = src.loc, var/mob/ejector)
	if(!occupant)
		for(var/mob/M in src)//Failsafe so you can get mobs out
			if(!M.gcDestroyed)
				M.forceMove(get_turf(src))
		return 0
	if(locked)
		if(world.time - last_message > DNASCANNER_MESSAGE_INTERVAL)
			say("Can't eject occupants while \the [src] is locked.")
			last_message = world.time
		return 0
	if(!occupant.gcDestroyed)
		occupant.forceMove(exit)
		occupant.reset_view()
		if(istype(ejector) && ejector != occupant)
			var/obj/structure/bed/roller/B = locate() in exit
			if(B)
				B.buckle_mob(occupant, ejector)
				ejector.start_pulling(B)
	occupant = null
	icon_state = "scanner_0"

	for(var/atom/movable/x in src.contents) //Ejects items that manage to get in there (exluding the components and beaker)
		if((x in component_parts) || (x == src.beaker))
			continue
		x.forceMove(src.loc)

	for(dir in cardinal)
		var/obj/machinery/computer/cloning/C = locate(/obj/machinery/computer/cloning) in get_step(src, dir)
		if(C)
			C.update_icon()
			C.updateUsrDialog()

	if(connected.len)
		for(var/obj/machinery/computer/C in connected)
			SStgui.update_uis(C)

	return 1

#undef DNASCANNER_MESSAGE_INTERVAL

/obj/machinery/dna_scannernew/proc/contains_husk()
	if(occupant && (M_HUSK in occupant.mutations))
		return 1
	return 0

/obj/machinery/dna_scannernew/on_login(var/mob/M)
	if(locate(/obj/machinery/computer/cloning) in range(src, 1))
		M.ghost_reenter_alert("Your corpse has been placed into a cloning scanner. Return to your body if you want to be cloned!")

/obj/machinery/dna_scannernew/ex_act(severity)
	//This is by far the oldest code I have ever seen, please appreciate how it's preserved in comments for distant posterity. Have some perspective of where we came from.
	switch(severity)
		if(1.0)
			for(var/atom/movable/A as mob|obj in src)
				//A.loc = src.loc
				A.forceMove(src.loc)
				//ex_act(severity)
				A.ex_act(severity)
				//Foreach goto(35)
			//SN src = null
			qdel(src)
			return
		if(2.0)
			if (prob(50))
				for(var/atom/movable/A as mob|obj in src)
					//A.loc = src.loc
					A.forceMove(src.loc)
					//ex_act(severity)
					A.ex_act(severity)
					//Foreach goto(108)
				//SN src = null
				qdel(src)
				return
		if(3.0)
			if (prob(25))
				for(var/atom/movable/A as mob|obj in src)
					A.forceMove(src.loc)
					ex_act(severity)
					//Foreach goto(181)
				//SN src = null
				qdel(src)
				return
		//else
	//return


/obj/machinery/dna_scannernew/blob_act()
	if(prob(75))
		qdel(src)

/obj/machinery/computer/scan_consolenew
	name = "DNA Modifier Access Console"
	desc = "Uses a DNA modifier to manipulate DNA via radiation as well as perform other functions."
	icon = 'icons/obj/computer.dmi'
	icon_state = "dna"
	density = 1

	anchored = 1
	idle_power_usage = 200
	active_power_usage = 400
	circuit = "/obj/item/weapon/circuitboard/scan_consolenew"

	var/selected_ui_block = 1.0
	var/selected_ui_subblock = 1.0
	var/selected_se_block = 1.0
	var/selected_se_subblock = 1.0
	var/selected_ui_target = 1
	var/selected_ui_target_hex = 1
	var/radiation_duration = 2.0
	var/radiation_intensity = 1.0
	var/list/datum/dna2/record/buffers[3]
	var/irradiating = 0
	var/list/datum/block_label/labels[DNA_SE_LENGTH]
	var/injector_ready = 0
	var/obj/machinery/dna_scannernew/connected
	var/obj/item/weapon/disk/data/disk
	var/selected_menu_key
	var/waiting_for_user_input = 0

	light_color = LIGHT_COLOR_BLUE

/obj/machinery/computer/scan_consolenew/Destroy()
	if(connected)
		connected.connected -= src
		connected = null
	for(var/datum/block_label/label in labels)
		qdel(label)
	labels.Cut()
	buffers.Cut()
	if(disk)
		QDEL_NULL(disk)
	..()

/datum/block_label
	var/name = ""
	var/color = "#1c1c1c"
/datum/block_label/proc/overwriteLabel(var/datum/block_label/L)
	L.name = src.name
	L.color = src.color

/obj/machinery/computer/scan_consolenew/attackby(obj/O as obj, mob/user as mob)
	..()
	if (istype(O, /obj/item/weapon/disk/data)) //INSERT SOME diskS
		if (!disk)
			if (user.drop_item(O, src))
				disk = O
				to_chat(user, "You insert [O].")
				SStgui.update_uis(src)
	return

/obj/machinery/computer/scan_consolenew/New()
	..()
	for(var/i=1;i<=3;i++)
		buffers[i] = new /datum/dna2/record
	for(var/i=1;i<=DNA_SE_LENGTH;i++)
		labels[i] = new /datum/block_label
	if(world.has_round_started())
		initialize()
	spawn(250)
		setInjectorReady()

/obj/machinery/computer/scan_consolenew/initialize()
	connected = findScanner()
	if(connected)
		connected.connected += src

/obj/machinery/computer/scan_consolenew/ex_act(severity)
	switch(severity)
		if(1.0)
			qdel(src)
			return
		if(2.0)
			if (prob(50))
				qdel(src)
				return

/obj/machinery/computer/scan_consolenew/blob_act()
	if(prob(75))
		qdel(src)

/obj/machinery/computer/scan_consolenew/proc/findScanner()
	for(var/obj/machinery/dna_scannernew/DN in oview(1, src)) // All 8 directions.
		return DN

/obj/machinery/computer/scan_consolenew/proc/all_dna_blocks(var/list/buffer)
	var/list/arr = list()
	for(var/i = 1, i <= buffer.len, i++)
		arr += "[i]:[EncodeDNABlock(buffer[i])]"
	return arr

//So that we can get the number of the block.
/obj/machinery/computer/scan_consolenew/proc/find_block_number(var/blk)
	var/pos = findtext(blk,":")
	if(!pos)
		return
	var/id = text2num(copytext(blk,1,pos))
	if(!id)
		return
	return id

/obj/machinery/computer/scan_consolenew/proc/setInjectorBlock(var/obj/item/weapon/dnainjector/I, var/blk, var/datum/dna2/record/buffer)
	var/id = find_block_number(blk)
	if(!id)
		return 0
	I.block = id
	I.buf = buffer
	return 1

/obj/machinery/computer/scan_consolenew/proc/ejectDisk()
	if (!disk)
		return
	disk.forceMove(get_turf(src))
	disk = null

/obj/machinery/computer/scan_consolenew/process()
	if (connected && connected.occupant)
		use_power = MACHINE_POWER_USE_ACTIVE
	else
		use_power = MACHINE_POWER_USE_IDLE

/obj/machinery/computer/scan_consolenew/attack_hand(user as mob)
	if(!..())
		if(!connected)
			connected = findScanner() //lets get that machine
			if(connected)
				connected.connected += src
		tgui_interact(user)

/obj/machinery/computer/scan_consolenew/AltClick()
	if(disk)
		ejectDisk()
	else
		..()
/obj/machinery/computer/scan_consolenew/tgui_interact(mob/user, datum/tgui/ui)
	if(!connected)
		src.visible_message("[bicon(src)]<span class='notice'>No scanner connected!<span>")
		return
	if(user == connected.occupant)
		return
	ui = SStgui.try_update_ui(user, src, ui)
	if (!ui)
		ui = new(user, src, "DnaModifier", "DNA Modifier Console")
		ui.open()
		ui.set_autoupdate(TRUE)

/obj/machinery/computer/scan_consolenew/ui_data(mob/user)
	var/list/data = list()
	data["selectedMenuKey"] = selected_menu_key
	data["locked"] = src.connected.locked
	data["hasOccupant"] = connected.occupant ? 1 : 0
	data["isInjectorReady"] = injector_ready
	data["hasDisk"] = disk ? 1 : 0
	data["isDiskProtected"] = disk && disk.read_only

	var/list/diskData = list()
	if (!disk || !disk.buf)
		diskData["data"] = null
		diskData["owner"] = null
		diskData["label"] = null
		diskData["type"] = null
		diskData["ue"] = null
	else
		diskData = disk.buf.GetData()
	data["disk"] = diskData

	var/list/new_buffers = list()
	for(var/datum/dna2/record/buf in src.buffers)
		new_buffers += list(buf.GetData())
	data["buffers"] = new_buffers

	data["radiationIntensity"] = radiation_intensity
	data["radiationDuration"] = radiation_duration
	data["irradiating"] = irradiating

	data["dnaBlockSize"] = DNA_BLOCK_SIZE
	data["selectedUIBlock"] = selected_ui_block
	data["selectedUISubBlock"] = selected_ui_subblock
	data["selectedSEBlock"] = selected_se_block
	data["selectedSESubBlock"] = selected_se_subblock
	data["selectedUITarget"] = selected_ui_target
	data["selectedUITargetHex"] = selected_ui_target_hex
	var/list/new_labels = list()
	for(var/datum/block_label/lmao2list in src.labels)
		new_labels += list(list("name" = lmao2list.name, "color" = lmao2list.color))
	data["block_labels"] = new_labels

	var/list/occupantData = list()
	if (!src.connected.occupant || !src.connected.occupant.dna)
		occupantData["name"] = null
		occupantData["stat"] = null
		occupantData["isViableSubject"] = null
		occupantData["health"] = null
		occupantData["maxHealth"] = null
		occupantData["minHealth"] = null
		occupantData["uniqueEnzymes"] = null
		occupantData["uniqueIdentity"] = null
		occupantData["structuralEnzymes"] = null
		occupantData["radiationLevel"] = null
	else
		occupantData["name"] = connected.occupant.name
		occupantData["stat"] = connected.occupant.stat
		occupantData["isViableSubject"] = 1
		if ((M_NOCLONE in connected.occupant.mutations) || !src.connected.occupant.dna)
			occupantData["isViableSubject"] = 0
		occupantData["health"] = connected.occupant.health
		occupantData["maxHealth"] = connected.occupant.maxHealth
		occupantData["minHealth"] = config.health_threshold_dead
		occupantData["uniqueEnzymes"] = connected.occupant.dna.unique_enzymes
		occupantData["uniqueIdentity"] = connected.occupant.dna.uni_identity
		occupantData["structuralEnzymes"] = connected.occupant.dna.struc_enzymes
		occupantData["radiationLevel"] = connected.occupant.radiation
	data["occupant"] = occupantData

	data["isBeakerLoaded"] = connected.beaker ? 1 : 0
	data["beakerLabel"] = null
	data["beakerVolume"] = 0
	if(connected.beaker)
		data["beakerLabel"] = connected.beaker.labeled ? connected.beaker.labeled : null
		if (connected.beaker.reagents && connected.beaker.reagents.reagent_list.len)
			for(var/datum/reagent/R in connected.beaker.reagents.reagent_list)
				data["beakerVolume"] += R.volume
	return data

// Split out of the block-label editor so the colour step can be exercised by
// tests: it is the BYOND colour picker, as it was before the TGUI conversion.
/obj/machinery/computer/scan_consolenew/proc/prompt_block_label_name(mob/user, current)
	return tgui_input_text(user, "New Label:", "Edit Label", html_decode(current), MAX_NAME_LEN, encode = FALSE) // the caller sanitizes it

/obj/machinery/computer/scan_consolenew/proc/prompt_block_label_color(mob/user, current)
	return input(user, "Select Tab Color", "Edit Label", current) as color|null

/obj/machinery/computer/scan_consolenew/ui_act(action, list/params, datum/tgui/ui, datum/ui_state/state)
	. = ..()
	if(.)
		return
	if(!istype(usr.loc, /turf))
		return TRUE
	if(!src || !src.connected)
		return TRUE
	if(irradiating)
		return TRUE

	add_fingerprint(usr)

	if (action == "selectMenuKey")
		selected_menu_key = params["selectMenuKey"]
		return TRUE

	if (action == "toggleLock")
		if ((src.connected && src.connected.occupant))
			src.connected.locked = !( src.connected.locked )
		return TRUE

	if (action == "pulseRadiation")
		pulse_radiation(usr)
		return TRUE

	if (action == "radiationDuration")
		if (text2num(params["radiationDuration"]) > 0)
			if (src.radiation_duration < MAX_RADIATION_DURATION)
				src.radiation_duration = min(radiation_duration + 2, MAX_RADIATION_DURATION)
		else
			if (src.radiation_duration > 2)
				src.radiation_duration -= 2
		return TRUE

	if (action == "radiationIntensity")
		if (text2num(params["radiationIntensity"]) > 0)
			if (src.radiation_intensity < MAX_RADIATION_INTENSITY)
				src.radiation_intensity++
		else
			if (src.radiation_intensity > 1)
				src.radiation_intensity--
		return TRUE

	if (action == "changeUITarget" && text2num(params["changeUITarget"]) > 0)
		if (src.selected_ui_target < 15)
			src.selected_ui_target++
			src.selected_ui_target_hex = src.selected_ui_target
			switch(selected_ui_target)
				if(10)
					src.selected_ui_target_hex = "A"
				if(11)
					src.selected_ui_target_hex = "B"
				if(12)
					src.selected_ui_target_hex = "C"
				if(13)
					src.selected_ui_target_hex = "D"
				if(14)
					src.selected_ui_target_hex = "E"
				if(15)
					src.selected_ui_target_hex = "F"
		else
			src.selected_ui_target = 0
			src.selected_ui_target_hex = 0
		return TRUE

	if (action == "changeUITarget" && text2num(params["changeUITarget"]) < 1)
		if (src.selected_ui_target > 0)
			src.selected_ui_target--
			src.selected_ui_target_hex = src.selected_ui_target
			switch(selected_ui_target)
				if(10)
					src.selected_ui_target_hex = "A"
				if(11)
					src.selected_ui_target_hex = "B"
				if(12)
					src.selected_ui_target_hex = "C"
				if(13)
					src.selected_ui_target_hex = "D"
				if(14)
					src.selected_ui_target_hex = "E"
		else
			src.selected_ui_target = 15
			src.selected_ui_target_hex = "F"
		return TRUE

	if (action == "selectUIBlock" && !isnull(params["selectUISubblock"]))
		var/select_block = text2num(params["selectUIBlock"])
		var/select_subblock = text2num(params["selectUISubblock"])
		if ((select_block <= 13) && (select_block >= 1))
			src.selected_ui_block = select_block
		if ((select_subblock <= DNA_BLOCK_SIZE) && (select_subblock >= 1))
			src.selected_ui_subblock = select_subblock
		return TRUE

	if (action == "pulseUIRadiation")
		if(connected.contains_husk())
			to_chat(usr, "<span class='notice'>The organism inside does not have DNA.</span>")
			return TRUE
		var/block = src.connected.occupant.dna.GetUISubBlock(src.selected_ui_block,src.selected_ui_subblock)

		irradiating = src.radiation_duration
		var/obj/machinery/dna_scannernew/scanner = connected // Either one can be destroyed during the pulse
		var/lock_state = scanner.locked
		scanner.locked = 1

		SStgui.update_uis(src)
		sleep(10*src.radiation_duration)
		irradiating = 0
		scanner.locked = lock_state

		if (!src.connected?.occupant)
			return TRUE

		if (prob((80 + (src.radiation_duration / 2))))
			block = miniscrambletarget(num2text(selected_ui_target), src.radiation_intensity, src.radiation_duration)
			src.connected.occupant.dna.SetUISubBlock(src.selected_ui_block,src.selected_ui_subblock,block)
			src.connected.occupant.UpdateAppearance()
			src.connected.occupant.radiation += (src.radiation_intensity+src.radiation_duration)
		else
			if	(prob(20+src.radiation_intensity))
				randmutb(src.connected.occupant)
				domutcheck(src.connected.occupant,src.connected)
			else
				randmuti(src.connected.occupant)
				src.connected.occupant.UpdateAppearance()
			src.connected.occupant.radiation += ((src.radiation_intensity*2)+src.radiation_duration)
		return TRUE

	if (action == "injectRejuvenators")
		if (!connected.occupant)
			return TRUE
		var/inject_amount = round(text2num(params["injectRejuvenators"]), 5)
		if (inject_amount < 0)
			inject_amount = 0
		if (inject_amount > 50)
			inject_amount = 50
		connected.beaker.reagents.trans_to(connected.occupant, inject_amount)
		connected.beaker.reagents.reaction(connected.occupant)
		return TRUE

	if (action == "selectSEBlock" && !isnull(params["selectSESubblock"]))
		var/select_block = text2num(params["selectSEBlock"])
		var/select_subblock = text2num(params["selectSESubblock"])
		if ((select_block <= DNA_SE_LENGTH) && (select_block >= 1))
			src.selected_se_block = select_block
		if ((select_subblock <= DNA_BLOCK_SIZE) && (select_subblock >= 1))
			src.selected_se_subblock = select_subblock
		return TRUE

	if (action == "pulseSERadiation")
		if(connected.contains_husk())
			to_chat(usr, "<span class='notice'>The organism inside does not have DNA.</span>")
			return TRUE
		var/block = src.connected.occupant.dna.GetSESubBlock(src.selected_se_block,src.selected_se_subblock)

		irradiating = src.radiation_duration
		var/obj/machinery/dna_scannernew/scanner = connected // Either one can be destroyed during the pulse
		var/lock_state = scanner.locked
		scanner.locked = 1

		SStgui.update_uis(src)
		sleep(10*src.radiation_duration)
		irradiating = 0
		scanner.locked = lock_state

		if(src.connected?.occupant)
			if (prob((80 + (src.radiation_duration / 2))))
				var/real_SE_block=selected_se_block
				block = miniscramble(block, src.radiation_intensity, src.radiation_duration)
				if(prob(20))
					if (src.selected_se_block > 1 && src.selected_se_block < DNA_SE_LENGTH/2)
						real_SE_block++
					else if (src.selected_se_block > DNA_SE_LENGTH/2 && src.selected_se_block < DNA_SE_LENGTH)
						real_SE_block--

				connected.occupant.dna.SetSESubBlock(real_SE_block,selected_se_subblock,block)
				src.connected.occupant.radiation += (src.radiation_intensity+src.radiation_duration)
				domutcheck(src.connected.occupant,src.connected)
			else
				src.connected.occupant.radiation += ((src.radiation_intensity*2)+src.radiation_duration)
				if	(prob(80-src.radiation_duration))
					randmutb(src.connected.occupant)
					domutcheck(src.connected.occupant,src.connected)
				else
					randmuti(src.connected.occupant)
					src.connected.occupant.UpdateAppearance()
		return TRUE

	if (action == "ejectBeaker")
		if(connected.beaker)
			var/obj/item/weapon/reagent_containers/glass/B = connected.beaker
			B.forceMove(connected.loc)
			connected.beaker = null
		return TRUE

	if (action == "changeBlockLabel")
		var/which = text2num(params["changeBlockLabel"])
		if(!isnum(which) || which < 1 || which > labels.len)
			return TRUE
		var/datum/block_label/label = labels[which]
		var/raw_name = prompt_block_label_name(usr, label.name)
		if(!Adjacent(usr) || usr.incapacitated() || (stat & (FORCEDISABLE | BROKEN | NOPOWER | EMPED)))
			return TRUE
		if(!isnull(raw_name))
			var/new_name = copytext(sanitize(raw_name), 1, MAX_NAME_LEN)
			if(new_name)
				label.name = new_name
		var/newcolor = prompt_block_label_color(usr, label.color)
		if(!Adjacent(usr) || usr.incapacitated() || (stat & (FORCEDISABLE | BROKEN | NOPOWER | EMPED)))
			return TRUE
		if(newcolor)
			label.color = newcolor
		if(disk && !disk.read_only)
			for(var/i=1;i<=DNA_SE_LENGTH;i++)
				var/datum/block_label/L = labels[i]
				L.overwriteLabel(disk.labels[i])
		return TRUE

	if (action == "copyLabelsFromDisk")
		if(disk)
			for(var/i=1;i<=DNA_SE_LENGTH;i++)
				var/datum/block_label/L = disk.labels[i]
				L.overwriteLabel(labels[i])
		return TRUE

	if (action == "copyLabelsToDisk")
		if(disk)
			if(disk.read_only)
				to_chat(usr, "<span class='warning'>The disk's write-protect tab is set to read-only.</span>")
				return TRUE
			for(var/i=1;i<=DNA_SE_LENGTH;i++)
				var/datum/block_label/L = labels[i]
				L.overwriteLabel(disk.labels[i])
		return TRUE

	if (action == "ejectOccupant")
		connected.go_out()
		return TRUE

	if (action == "bufferOption")
		var/bufferOption = params["bufferOption"]

		if (bufferOption == "wipeDisk")
			if ((isnull(src.disk)) || (src.disk.read_only))
				return TRUE
			src.disk.buf=null
			return TRUE

		if (bufferOption == "ejectDisk")
			ejectDisk()
			return TRUE

		if (isnull(params["bufferId"]))
			return TRUE

		var/bufferId = text2num(params["bufferId"])

		if (bufferId < 1 || bufferId > 3)
			return TRUE

		if (bufferOption == "saveUI")
			if(connected.contains_husk())
				to_chat(usr, "<span class='notice'>The organism inside does not have DNA.</span>")
				return TRUE
			if(src.connected.occupant && src.connected.occupant.dna)
				var/datum/dna2/record/databuf=new
				databuf.types = DNA2_BUF_UI
				databuf.dna = src.connected.occupant.dna.Clone()
				if(ishuman(connected.occupant))
					var/datum/data/record/med_record = data_core.find_medical_record_by_dna(connected.occupant.dna.unique_enzymes)
					if(med_record)
						databuf.dna.real_name = med_record.fields["name"]
					else
						databuf.dna.real_name=connected.occupant.name
					databuf.dna.flavor_text=connected.occupant.flavor_text
				databuf.name = "Unique Identifier"
				src.buffers[bufferId] = databuf
			return TRUE

		if (bufferOption == "saveUIAndUE")
			if(connected.contains_husk())
				to_chat(usr, "<span class='notice'>The organism inside does not have DNA.</span>")
				return TRUE
			if(src.connected.occupant && src.connected.occupant.dna)
				var/datum/dna2/record/databuf=new
				databuf.types = DNA2_BUF_UI|DNA2_BUF_UE
				databuf.dna = src.connected.occupant.dna.Clone()
				if(ishuman(connected.occupant))
					var/datum/data/record/med_record = data_core.find_medical_record_by_dna(connected.occupant.dna.unique_enzymes)
					if(med_record)
						databuf.dna.real_name = med_record.fields["name"]
					else
						databuf.dna.real_name=connected.occupant.name
					databuf.dna.flavor_text=connected.occupant.flavor_text
				databuf.name = "Unique Identifier + Unique Enzymes"
				src.buffers[bufferId] = databuf
			return TRUE

		if (bufferOption == "saveSE")
			if(connected.contains_husk())
				to_chat(usr, "<span class='notice'>The organism inside does not have DNA.</span>")
				return TRUE
			if(src.connected.occupant && src.connected.occupant.dna)
				var/datum/dna2/record/databuf=new
				databuf.types = DNA2_BUF_SE
				databuf.dna = src.connected.occupant.dna.Clone()
				if(ishuman(connected.occupant))
					var/datum/data/record/med_record = data_core.find_medical_record_by_dna(connected.occupant.dna.unique_enzymes)
					if(med_record)
						databuf.dna.real_name = med_record.fields["name"]
					else
						databuf.dna.real_name=connected.occupant.name
				databuf.name = "Structural Enzymes"
				src.buffers[bufferId] = databuf
			return TRUE

		if (bufferOption == "clear")
			src.buffers[bufferId]=new /datum/dna2/record()
			return TRUE

		if (bufferOption == "changeLabel")
			var/datum/dna2/record/buf = src.buffers[bufferId]
			var/raw_label = tgui_input_text(usr, "New Label:", "Edit Label", html_decode(buf.name), MAX_NAME_LEN, encode = FALSE) // sanitized below
			if(isnull(raw_label) || !can_act(usr))
				return TRUE
			var/new_label = copytext(sanitize(raw_label), 1, MAX_NAME_LEN)
			buf.name = new_label
			src.buffers[bufferId] = buf
			return TRUE

		if (bufferOption == "transfer")
			if(connected.contains_husk())
				to_chat(usr, "<span class='notice'>The organism inside does not have DNA.</span>")
				return TRUE
			if (!src.connected.occupant || (M_NOCLONE in src.connected.occupant.mutations) || !src.connected.occupant.dna)
				return TRUE

			irradiating = 2
			var/obj/machinery/dna_scannernew/scanner = connected
			var/lock_state = scanner.locked
			scanner.locked = 1

			sleep(2 SECONDS)

			irradiating = 0
			scanner.locked = lock_state
			if(!src.connected || !src.connected.occupant || !src.connected.occupant.dna)
				return TRUE

			var/datum/dna2/record/buf = src.buffers[bufferId]

			if ((buf.types & DNA2_BUF_UI))
				if ((buf.types & DNA2_BUF_UE))
					src.connected.occupant.dna.unique_enzymes = buf.dna.unique_enzymes
					src.connected.occupant.real_name = buf.dna.real_name
					src.connected.occupant.name = buf.dna.real_name
					src.connected.occupant.flavor_text = buf.dna.flavor_text
				src.connected.occupant.UpdateAppearance(buf.dna.UI.Copy())
			else if (buf.types & DNA2_BUF_SE)
				src.connected.occupant.dna.SE = buf.dna.SE
				src.connected.occupant.dna.UpdateSE()
				domutcheck(src.connected.occupant,src.connected)
			src.connected.occupant.radiation += rand(1,10)
			return TRUE

		if (bufferOption == "createInjector")
			if (src.injector_ready || waiting_for_user_input)

				var/success = TRUE
				var/obj/item/weapon/dnainjector/I = new /obj/item/weapon/dnainjector
				if(arcanetampered)
					I.arcanetampered = arcanetampered
				var/datum/dna2/record/buf = src.buffers[bufferId]
				var/name_to_give = " ([buf.name])"
				if(!isnull(params["createBlockInjector"]))
					waiting_for_user_input=1
					var/list/selectedbuf
					if(buf.types & DNA2_BUF_SE)
						selectedbuf=buf.dna.SE
					else
						selectedbuf=buf.dna.UI
					var/blk = tgui_input_list(usr,"Select Block","Block", all_dna_blocks(selectedbuf))
					if(!isnull(blk) && injector_ready && connected && can_act(usr))
						success = setInjectorBlock(I,blk,buf)
						name_to_give += " (Block [find_block_number(blk)])"
					else
						qdel(I)
						success = FALSE

				else
					I.buf = buf
				waiting_for_user_input=0
				if(success)
					I.forceMove(src.loc)
					I.name += name_to_give
					injector_ready = 0
					spawn(connected.injector_cooldown)
						setInjectorReady()
			return TRUE

		if (bufferOption == "loadDisk")
			if ((isnull(src.disk)) || (!src.disk.buf))
				return TRUE
			src.buffers[bufferId]=src.disk.buf
			return TRUE

		if (bufferOption == "saveDisk")
			if ((isnull(src.disk)) || (src.disk.read_only))
				return TRUE
			var/datum/dna2/record/buf = src.buffers[bufferId]
			src.disk.buf = buf
			src.disk.name = "data disk - '[buf.dna.real_name]'"
			return TRUE

	return TRUE

/obj/machinery/computer/scan_consolenew/proc/pulse_radiation(mob/user)
	if(connected.contains_husk())
		to_chat(user, "<span class='notice'>The organism inside does not have DNA.</span>")
		return 1
	irradiating = src.radiation_duration
	var/obj/machinery/dna_scannernew/scanner = connected
	var/lock_state = scanner.locked
	scanner.locked = 1//lock it

	SStgui.update_uis(src)
	sleep(10*src.radiation_duration) // sleep for radiation_duration seconds
	irradiating = 0
	scanner.locked = lock_state

	if(!src.connected?.occupant)
		return 1

	if (prob(95))
		if(prob(75))
			randmutb(src.connected.occupant)
		else
			randmuti(src.connected.occupant)
	else
		if(prob(95))
			randmutg(src.connected.occupant)
		else
			randmuti(src.connected.occupant)

	src.connected.occupant.radiation += ((src.radiation_intensity*3)+src.radiation_duration*3)
	SStgui.update_uis(src)

/obj/machinery/computer/scan_consolenew/proc/setInjectorReady()
	injector_ready = 1
	SStgui.update_uis(src)

/obj/machinery/computer/scan_consolenew/npc_tamper_act(mob/living/L)
	radiation_duration = rand(1, MAX_RADIATION_DURATION)
	radiation_intensity= rand(1, MAX_RADIATION_INTENSITY)

	pulse_radiation(L)

/////////////////////////// DNA MACHINES

#undef MAX_RADIATION_DURATION
#undef MAX_RADIATION_INTENSITY
