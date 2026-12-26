/obj/item/mecha_parts/mecha_equipment/tool/sleeper
	name = "\improper Mounted Sleeper"
	desc = "Mounted Sleeper. (Can be attached to: Medical Exosuits)"
	icon = 'icons/obj/Cryogenic2.dmi'
	icon_state = "sleeper_0"
	origin_tech = Tc_PROGRAMMING + "=2;" + Tc_BIOTECH + "=3"
	energy_drain = 20
	range = MELEE
	equipment_slot = MECHA_SLOT_MEDICAL
	reliability = 1000
	equip_cooldown = 20
	var/mob/living/carbon/occupant = null
	var/datum/global_iterator/pr_mech_sleeper
	var/inject_amount = 10
	salvageable = 0

/obj/item/mecha_parts/mecha_equipment/tool/sleeper/can_attach(obj/mecha/medical/M)
	if(..())
		if(istype(M))
			return 1
	return 0

/obj/item/mecha_parts/mecha_equipment/tool/sleeper/initialize(mapload)
	. = ..()
	pr_mech_sleeper = new /datum/global_iterator/mech_sleeper(list(src),0)
	pr_mech_sleeper.set_delay(equip_cooldown)
	return

/obj/item/mecha_parts/mecha_equipment/tool/sleeper/allow_drop()
	return 0

/obj/item/mecha_parts/mecha_equipment/tool/sleeper/Destroy()
	for(var/atom/movable/AM in src)
		AM.forceMove(get_turf(src))
	QDEL_NULL(pr_mech_sleeper)
	return ..()

/obj/item/mecha_parts/mecha_equipment/tool/sleeper/Exit(atom/movable/O)
	return 0

/obj/item/mecha_parts/mecha_equipment/tool/sleeper/action(var/mob/living/carbon/target)
	if(!action_checks(target))
		return
	if(!istype(target))
		return
	if(target.abiotic())
		occupant_message("<span class='notice'><B>Subject cannot have abiotic items on.</B></span>") //Leaving this one in for balance concerns
	if(target.locked_to)
		occupant_message("[target] will not fit into the sleeper because they are buckled to [target.locked_to].")
		return
	if(occupant)
		occupant_message("The sleeper is already occupied")
		return
	for(var/mob/living/carbon/slime/M in range(1,target))
		if(M.Victim == target)
			occupant_message("[target] will not fit into the sleeper because they have a slime latched onto their head.")
			return
	occupant_message("You start putting [target] into [src].")
	chassis.visible_message("[chassis] starts putting [target] into the [src].")
	var/C = chassis.loc
	var/T = target.loc
	var/delay_mult = 2
	start_cooldown(delay_mult)
	addtimer(new /callback(src, nameof(src::sleeper_load_finished()), target, C, T), equip_cooldown * delay_mult)
	return

/// Loads the patient into the sleeper after the cooldown, if the mech held still.
/obj/item/mecha_parts/mecha_equipment/tool/sleeper/proc/sleeper_load_finished(mob/living/carbon/target, turf/chassis_loc, turf/target_loc)
	set_ready_state(1)
	if(!chassis || QDELETED(target) || !chassis.Adjacent(target))
		return
	if(chassis.loc != chassis_loc || target.loc != target_loc)
		return
	if(occupant)
		occupant_message("<font color=\"red\"><B>The sleeper is already occupied!</B></font>")
		return
	target.forceMove(src)
	occupant = target
	target.reset_view(src)
	/*
	if(target.client)
		target.client.perspective = EYE_PERSPECTIVE
		target.client.eye = chassis
	*/
	set_ready_state(0)
	pr_mech_sleeper.start()
	occupant_message("<span class='notice'>[target] successfully loaded into [src]. Life support functions engaged.</span>")
	chassis.visible_message("[chassis] loads [target] into [src].")
	log_message("[target] loaded. Life support functions engaged.")
	msg_admin_attack("[chassis.occupant] has loaded [target] into a mecha-sleeper. ([formatJumpTo(chassis)])")

/obj/item/mecha_parts/mecha_equipment/tool/sleeper/proc/go_out()
	if(!occupant)
		return
	occupant.forceMove(get_turf(src))
	occupant_message("[occupant] ejected. Life support functions disabled.")
	log_message("[occupant] ejected. Life support functions disabled.")
	occupant.reset_view()
	/*
	if(occupant.client)
		occupant.client.eye = occupant.client.mob
		occupant.client.perspective = MOB_PERSPECTIVE
	*/
	occupant = null
	pr_mech_sleeper.stop()
	set_ready_state(1)

	chassis.empty_bad_contents()

	return

/obj/item/mecha_parts/mecha_equipment/tool/sleeper/detach()
	if(occupant)
		occupant_message("Unable to detach [src] - equipment occupied.")
		return
	pr_mech_sleeper.stop()
	return ..()

/obj/item/mecha_parts/mecha_equipment/tool/sleeper/get_equip_info()
	var/output = ..()
	if(output)
		var/temp = ""
		if(occupant)
			temp = "<br />\[Occupant: [occupant] (Health: [occupant.health]%)\]<br /><a href='?src=\ref[src];view_stats=1'>View stats</a>|<a href='?src=\ref[src];eject=1'>Eject</a>"
		return "[output] [temp]"
	return

/obj/item/mecha_parts/mecha_equipment/tool/sleeper/get_tgui_controls()
	return list(
		"readouts" = list(
			tgui_readout("Occupant", occupant ? "[occupant]" : "None", !occupant),
			tgui_readout("Health", occupant ? "[occupant.health]%" : "N/A", occupant && occupant.health <= 0),
		),
		"buttons" = list(
			tgui_button("stats", "View stats", "heart", list("view_stats" = 1), FALSE, !occupant),
			tgui_button("eject", "Eject patient", "eject", list("eject" = 1), FALSE, !occupant),
		),
	)

/obj/item/mecha_parts/mecha_equipment/tool/sleeper/alt_action()
	if(!occupant)
		return
	chassis.occupant << browse(get_occupant_stats(),"window=msleeper")
	onclose(chassis.occupant, "msleeper")

/obj/item/mecha_parts/mecha_equipment/tool/sleeper/Topic(href,href_list)
	if(..())
		return TRUE
	var/datum/topic_input/topic_filter = new /datum/topic_input(href,href_list)
	if(topic_filter.get("eject"))
		go_out()
	if(topic_filter.get("view_stats"))
		chassis.occupant << browse(get_occupant_stats(),"window=msleeper")
		onclose(chassis.occupant, "msleeper")
		return
	if(topic_filter.get("inject"))
		inject_reagent(topic_filter.getType("inject",/datum/reagent),topic_filter.getObj("source"))
	return

/obj/item/mecha_parts/mecha_equipment/tool/sleeper/proc/get_occupant_stats()
	if(!occupant)
		return
	return {"<html>
				<head>
				<title>[occupant] statistics</title>
				<script language='javascript' type='text/javascript'>
				[js_byjax]
				</script>
				<style>
				h3 {margin-bottom:2px;font-size:14px;}
				#lossinfo, #reagents, #injectwith {padding-left:15px;}
				</style>
				</head>
				<body>
				<h3>Health statistics</h3>
				<div id="lossinfo">
				[get_occupant_dam()]
				</div>
				<h3>Reagents in bloodstream</h3>
				<div id="reagents">
				[get_occupant_reagents()]
				</div>
				<div id="injectwith">
				[get_available_reagents()]
				</div>
				</body>
				</html>"}

/obj/item/mecha_parts/mecha_equipment/tool/sleeper/proc/get_occupant_dam()
	var/t1
	switch(occupant.stat)
		if(0)
			t1 = "Conscious"
		if(1)
			t1 = "Unconscious"
		if(2)
			t1 = "*dead*"
		else
			t1 = "Unknown"
	return {"<font color="[occupant.health > 50 ? "blue" : "red"]"><b>Health:</b> [occupant.health]% ([t1])</font><br />
				<font color="[occupant.bodytemperature > 50 ? "blue" : "red"]"><b>Core Temperature:</b> [src.occupant.bodytemperature-T0C]&deg;C ([src.occupant.bodytemperature*1.8-459.67]&deg;F)</font><br />
				<font color="[occupant.getBruteLoss() < 60 ? "blue" : "red"]"><b>Brute Damage:</b> [occupant.getBruteLoss()]%</font><br />
				<font color="[occupant.getOxyLoss() < 60 ? "blue" : "red"]"><b>Respiratory Damage:</b> [occupant.getOxyLoss()]%</font><br />
				<font color="[occupant.getToxLoss() < 60 ? "blue" : "red"]"><b>Toxin Content:</b> [occupant.getToxLoss()]%</font><br />
				<font color="[occupant.getFireLoss() < 60 ? "blue" : "red"]"><b>Burn Severity:</b> [occupant.getFireLoss()]%</font><br />
				"}

/obj/item/mecha_parts/mecha_equipment/tool/sleeper/proc/get_occupant_reagents()
	if(occupant.reagents)
		for(var/datum/reagent/R in occupant.reagents.reagent_list)
			if(R.volume > 0)
				. += "[R]: [round(R.volume,0.01)]<br />"
	return . || "None"

/obj/item/mecha_parts/mecha_equipment/tool/sleeper/proc/get_available_reagents()
	var/output
	var/obj/item/mecha_parts/mecha_equipment/tool/syringe_gun/SG = locate(/obj/item/mecha_parts/mecha_equipment/tool/syringe_gun) in chassis
	if(SG && SG.reagents && islist(SG.reagents.reagent_list))
		for(var/datum/reagent/R in SG.reagents.reagent_list)
			if(R.volume > 0)
				output += "<a href=\"?src=\ref[src];inject=\ref[R];source=\ref[SG]\">Inject [R.name]</a><br />"
	return output

/obj/item/mecha_parts/mecha_equipment/tool/sleeper/proc/inject_reagent(var/datum/reagent/R,var/obj/item/mecha_parts/mecha_equipment/tool/syringe_gun/SG)
	if(!R || !occupant || !SG || !(SG in chassis.equipment))
		return 0
	var/to_inject = min(R.volume, inject_amount)
	if(to_inject && occupant.reagents.get_reagent_amount(R.id) + to_inject <= inject_amount*2)
		occupant_message("Injecting [occupant] with [to_inject] units of [R.name].")
		log_message("Injecting [occupant] with [to_inject] units of [R.name].")
		SG.reagents.trans_id_to(occupant,R.id,to_inject)
		update_equip_info()
	return

/obj/item/mecha_parts/mecha_equipment/tool/sleeper/relaymove(mob/user)
	if(user.isStunned())
		return
	occupant_message("[occupant] is self ejecting at [(occupant.health/occupant.maxHealth)*100]% health.")
	go_out()

/obj/item/mecha_parts/mecha_equipment/tool/sleeper/update_equip_info()
	if(..())
		send_byjax(chassis.occupant,"msleeper.browser","lossinfo",get_occupant_dam())
		send_byjax(chassis.occupant,"msleeper.browser","reagents",get_occupant_reagents())
		send_byjax(chassis.occupant,"msleeper.browser","injectwith",get_available_reagents())
		return 1
	return

/datum/global_iterator/mech_sleeper/process(var/obj/item/mecha_parts/mecha_equipment/tool/sleeper/S)
	if(!S.chassis)
		S.set_ready_state(1)
		return stop()
	if(!S.chassis.has_charge(S.energy_drain))
		S.set_ready_state(1)
		S.log_message("Deactivated.")
		S.occupant_message("[S] deactivated - no power.")
		S.go_out()
		return stop()
	var/mob/living/carbon/M = S.occupant
	if(!M)
		return
	if(M.health > 0)
		M.adjustOxyLoss(-1)
		M.updatehealth()
	M.AdjustStunned(-4)
	M.AdjustKnockdown(-4)
	if(M.reagents.get_reagent_amount(INAPROVALINE) < 5)
		M.reagents.add_reagent(INAPROVALINE, 5)
	S.chassis.use_power(S.energy_drain)
	S.update_equip_info()
	return

/obj/item/mecha_parts/mecha_equipment/tool/syringe_gun
	name = "\improper Exosuit-Mounted Syringe Gun"
	desc = "Exosuit-mounted chem synthesizer with syringe gun. Reagents inside are held in stasis, so no reactions will occur. (Can be attached to: Medical Exosuits)"
	icon = 'icons/obj/gun.dmi'
	icon_state = "syringegun"
	var/list/syringes
	var/list/known_reagents
	var/list/processed_reagents
	var/max_syringes = 10
	var/max_volume = 75 //max reagent volume
	var/synth_speed = 5 //[num] reagent units per cycle
	energy_drain = 10
	var/mode = 0 //0 - fire syringe, 1 - analyze reagents.
	var/datum/global_iterator/mech_synth/synth
	/// Pending [id, name, analysable] entries for the running reagent analysis.
	var/list/analysis_pending = null
	/// Beaker being analysed; the chain aborts if it goes away.
	var/atom/analysis_beaker = null
	var/analysis_index = 0
	var/analysis_success = FALSE
	/// TRUE once an analysable reagent has started a cooldown.
	var/analysis_started = FALSE
	range = MELEE|RANGED
	equipment_slot = MECHA_SLOT_MEDICAL
	equip_cooldown = 10
	origin_tech = Tc_MATERIALS + "=3;" + Tc_BIOTECH + "=4;" + Tc_MAGNETS + "=4;" + Tc_PROGRAMMING + "=3"

/obj/item/mecha_parts/mecha_equipment/tool/syringe_gun/initialize(mapload)
	// Before ..(): mech equipment attaches itself to its mech there, which lists these.
	flags |= NOREACT
	syringes = new
	known_reagents = list(INAPROVALINE="Inaprovaline",ANTI_TOXIN="Dylovene")
	processed_reagents = new
	create_reagents(max_volume)
	synth = new (list(src),0)
	. = ..()

/obj/item/mecha_parts/mecha_equipment/tool/syringe_gun/detach()
	synth.stop()
	return ..()

/obj/item/mecha_parts/mecha_equipment/tool/syringe_gun/Destroy()
	QDEL_NULL(synth)
	return ..()

/obj/item/mecha_parts/mecha_equipment/tool/syringe_gun/critfail()
	..()
	flags &= ~NOREACT
	return

/obj/item/mecha_parts/mecha_equipment/tool/syringe_gun/can_attach(obj/mecha/medical/M)
	if(..())
		if(istype(M))
			return 1
	return 0

/obj/item/mecha_parts/mecha_equipment/tool/syringe_gun/get_equip_info()
	var/output = ..()
	if(output)
		return "[output] \[<a href=\"?src=\ref[src];toggle_mode=1\">[mode? "Analyze" : "Launch"]</a>\]<br />\[Syringes: [syringes.len]/[max_syringes] | Reagents: [reagents.total_volume]/[reagents.maximum_volume]\]<br /><a href='?src=\ref[src];show_reagents=1'>Reagents list</a>"
	return

/obj/item/mecha_parts/mecha_equipment/tool/syringe_gun/get_tgui_controls()
	return list(
		"readouts" = list(
			tgui_readout("Mode", mode ? "Analyze" : "Launch"),
			tgui_readout("Syringes", "[syringes.len]/[max_syringes]", syringes.len <= 0),
			tgui_readout("Reagents", "[reagents.total_volume]/[reagents.maximum_volume]", reagents.total_volume <= 0),
		),
		"buttons" = list(
			tgui_button("mode", "Toggle mode", "sync", list("toggle_mode" = 1)),
			tgui_button("reagents", "Reagents list", "list", list("show_reagents" = 1)),
		),
	)

/obj/item/mecha_parts/mecha_equipment/tool/syringe_gun/alt_action()
	mode = !mode
	occupant_message("[mode?"Analyze":"Fire"] mode enabled.")
	update_equip_info()

/obj/item/mecha_parts/mecha_equipment/tool/syringe_gun/action(atom/movable/target)
	if(!action_checks(target))
		return
	if(istype(target,/obj/item/weapon/reagent_containers/syringe))
		return load_syringe(target)
	if(istype(target,/obj/item/weapon/storage))//Loads syringes from boxes
		for(var/obj/item/weapon/reagent_containers/syringe/S in target.contents)
			load_syringe(S)
		return
	if(mode)
		return analyze_reagents(target)
	if(!syringes.len)
		occupant_message("<span class=\"alert\">No syringes loaded.</span>")
		return
	if(reagents.total_volume<=0)
		occupant_message("<span class=\"alert\">No available reagents to load syringe with.</span>")
		return
	set_ready_state(0)
	chassis.use_power(energy_drain)
	var/turf/curloc = get_turf(chassis)
	var/turf/trg = get_turf(target)
	var/obj/item/weapon/reagent_containers/syringe/S = syringes[1]
	reagents.trans_to(S, min(S.volume, reagents.total_volume))
	syringes -= S
	S.icon = 'icons/obj/chemical.dmi'
	S.icon_state = "syringeproj"
	playsound(chassis, 'sound/items/syringeproj.ogg', 50, 1)
	log_message("Launched [S] from [src], targeting [target].")
	var/obj/item/projectile/bullet/syringe/A = new (src, S)
	A.firer = chassis.occupant
	A.original = target
	A.current = curloc
	A.starting = curloc
	A.yo = trg.y - curloc.y
	A.xo = trg.x - curloc.x
	A.OnFired()
	A.process()
	start_cooldown()
	return 1

/obj/item/mecha_parts/mecha_equipment/tool/syringe_gun/Topic(href,href_list)
	if(..())
		return TRUE
	var/datum/topic_input/topic_filter = new (href,href_list)
	if(topic_filter.get("toggle_mode"))
		mode = !mode
		update_equip_info()
		return
	if(topic_filter.get("select_reagents"))
		processed_reagents.len = 0
		var/m = 0
		var/message
		for(var/i=1 to known_reagents.len)
			if(m>=synth_speed)
				break
			var/reagent = topic_filter.get("reagent_[i]")
			if(reagent && (reagent in known_reagents))
				message = "[m ? ", " : null][known_reagents[reagent]]"
				processed_reagents += reagent
				m++
		if(processed_reagents.len)
			message += " added to production"
			synth.start()
			occupant_message(message)
			occupant_message("Reagent processing started.")
			log_message("Reagent processing started.")
		return
	if(topic_filter.get("show_reagents"))
		chassis.occupant << browse(get_reagents_page(),"window=msyringegun")
	if(topic_filter.get("purge_reagent"))
		var/reagent = topic_filter.get("purge_reagent")
		if(reagent)
			reagents.del_reagent(reagent)
		return
	if(topic_filter.get("purge_all"))
		reagents.clear_reagents()
		return
	return

/obj/item/mecha_parts/mecha_equipment/tool/syringe_gun/proc/get_reagents_page()
	var/output = {"<html>
						<head>
						<title>Reagent Synthesizer</title>
						<script language='javascript' type='text/javascript'>
						[js_byjax]
						</script>
						<style>
						h3 {margin-bottom:2px;font-size:14px;}
						#reagents, #reagents_form {}
						form {width: 90%; margin:10px auto; border:1px dotted #999; padding:6px;}
						#submit {margin-top:5px;}
						</style>
						</head>
						<body>
						<h3>Current reagents:</h3>
						<div id="reagents">
						[get_current_reagents()]
						</div>
						<h3>Reagents production:</h3>
						<div id="reagents_form">
						[get_reagents_form()]
						</div>
						</body>
						</html>
						"}
	return output

/obj/item/mecha_parts/mecha_equipment/tool/syringe_gun/proc/get_reagents_form()
	var/r_list = get_reagents_list()
	var/inputs
	if(r_list)

		inputs += {"<input type=\"hidden\" name=\"src\" value=\"\ref[src]\">
			<input type=\"hidden\" name=\"select_reagents\" value=\"1\">
			<input id=\"submit\" type=\"submit\" value=\"Apply settings\">"}
	var/output = {"<form action="byond://" method="get">
						[r_list || "No known reagents"]
						[inputs]
						</form>
						[r_list? "<span style=\"font-size:80%;\">Only the first [synth_speed] selected reagent\s will be added to production</span>" : null]
						"}
	return output

/obj/item/mecha_parts/mecha_equipment/tool/syringe_gun/proc/get_reagents_list()
	var/output
	for(var/i=1 to known_reagents.len)
		var/reagent_id = known_reagents[i]
		output += {"<input type="checkbox" value="[reagent_id]" name="reagent_[i]" [(reagent_id in processed_reagents)? "checked=\"1\"" : null]> [known_reagents[reagent_id]]<br />"}
	return output

/obj/item/mecha_parts/mecha_equipment/tool/syringe_gun/proc/get_current_reagents()
	var/output
	for(var/datum/reagent/R in reagents.reagent_list)
		if(R.volume > 0)
			output += "[R]: [round(R.volume,0.001)] - <a href=\"?src=\ref[src];purge_reagent=[R.id]\">Purge Reagent</a><br />"
	if(output)
		output += "Total: [round(reagents.total_volume,0.001)]/[reagents.maximum_volume] - <a href=\"?src=\ref[src];purge_all=1\">Purge All</a>"
	return output || "None"

/obj/item/mecha_parts/mecha_equipment/tool/syringe_gun/proc/load_syringe(obj/item/weapon/reagent_containers/syringe/S)
	if(syringes.len<max_syringes)
		if(get_dist(src,S) >= 2)
			occupant_message("The syringe is too far away.")
			return 0
		for(var/obj/structure/D in S.loc)//Basic level check for structures in the way (Like grilles and windows)
			if(!(D.Cross(S,src.loc)))
				occupant_message("Unable to load syringe.")
				return 0
		for(var/obj/machinery/door/D in S.loc)//Checks for doors
			if(!(D.Cross(S,src.loc)))
				occupant_message("Unable to load syringe.")
				return 0
		S.reagents.trans_to(src, S.reagents.total_volume)
		S.forceMove(src)
		syringes += S
		occupant_message("Syringe loaded.")
		update_equip_info()
		return 1
	occupant_message("The [src] syringe chamber is full.")
	return 0

/obj/item/mecha_parts/mecha_equipment/tool/syringe_gun/proc/analyze_reagents(atom/A)
	if(get_dist(src,A) >= 4)
		occupant_message("The object is too far away.")
		return 0
	if(!A.reagents || istype(A,/mob))
		occupant_message("<span class=\"alert\">No reagent info gained from [A].</span>")
		return 0
	if(analysis_pending)
		return
	occupant_message("Analyzing reagents...")
	var/list/pending = list()
	for(var/datum/reagent/R in A.reagents.reagent_list)
		pending += list(list(R.id, R.name, R.dupeable && R.reagent_state == REAGENT_STATE_LIQUID))
	if(!length(pending))
		return
	analysis_pending = pending
	analysis_beaker = A
	analysis_index = 1
	analysis_success = FALSE
	analysis_started = FALSE
	analyze_reagent_advance()

/// Reports the non-analysable reagents at once, then starts the next analysable
/// reagent's cooldown; finishes the chain when none are left. Bleeding-Edge only
/// spent a cooldown on analysable reagents, so a failure never waited.
/obj/item/mecha_parts/mecha_equipment/tool/syringe_gun/proc/analyze_reagent_advance()
	if(!analysis_pending)
		return
	if(QDELETED(src) || !chassis || QDELETED(analysis_beaker))
		analysis_abort()
		return
	while(analysis_index <= length(analysis_pending))
		var/list/entry = analysis_pending[analysis_index]
		if(!entry[3])
			occupant_message("<span class=\"alert\">Analysis of [entry[2]] failed, unit not equipped for synthesis of this reagent.</span>")
			analysis_index++
			continue
		analysis_started = TRUE
		set_ready_state(0)
		start_cooldown()
		addtimer(new /callback(src, nameof(src::analyze_reagent_step())), equip_cooldown)
		return
	analysis_pending = null
	analysis_beaker = null
	analysis_index = 0
	if(analysis_started)
		set_ready_state(1)
	if(analysis_success)
		occupant_message("Analysis complete.")
	analysis_success = FALSE
	analysis_started = FALSE

/// Stops the chain when the gun, chassis or beaker went away mid-analysis. The
/// cooldown that was running has elapsed, so the gun is made ready again.
/obj/item/mecha_parts/mecha_equipment/tool/syringe_gun/proc/analysis_abort()
	analysis_pending = null
	analysis_beaker = null
	analysis_index = 0
	analysis_success = FALSE
	analysis_started = FALSE
	set_ready_state(1)

/// Learns the reagent whose cooldown just elapsed, then continues the chain.
/obj/item/mecha_parts/mecha_equipment/tool/syringe_gun/proc/analyze_reagent_step()
	if(QDELETED(src) || !chassis || QDELETED(analysis_beaker) || !analysis_pending)
		analysis_abort()
		return
	var/list/entry = analysis_pending[analysis_index]
	if(entry[3] && add_known_reagent(entry[1], entry[2]))
		occupant_message("Reagent analyzed, identified as [entry[2]] and added to database.")
		send_byjax(chassis.occupant,"msyringegun.browser","reagents_form",get_reagents_form())
		analysis_success = TRUE
	else
		occupant_message("<span class=\"alert\">Analysis of [entry[2]] failed, unit not equipped for synthesis of this reagent.</span>")
	analysis_index++
	analyze_reagent_advance()

/obj/item/mecha_parts/mecha_equipment/tool/syringe_gun/proc/add_known_reagent(r_id,r_name)
	if(!(r_id in known_reagents))
		known_reagents += r_id
		known_reagents[r_id] = r_name
		return 1
	return 0

/obj/item/mecha_parts/mecha_equipment/tool/syringe_gun/update_equip_info()
	if(..())
		send_byjax(chassis.occupant,"msyringegun.browser","reagents",get_current_reagents())
		send_byjax(chassis.occupant,"msyringegun.browser","reagents_form",get_reagents_form())
		return 1
	return

/obj/item/mecha_parts/mecha_equipment/tool/syringe_gun/on_reagent_change()
	..()
	update_equip_info()
	return

/datum/global_iterator/mech_synth
	delay = 100

/datum/global_iterator/mech_synth/process(var/obj/item/mecha_parts/mecha_equipment/tool/syringe_gun/S)
	if(!S.chassis)
		return stop()
	var/energy_drain = S.energy_drain*10
	if(!S.processed_reagents.len || S.reagents.total_volume >= S.reagents.maximum_volume || !S.chassis.has_charge(energy_drain))
		S.occupant_message("<span class=\"alert\">Reagent processing stopped.</a>")
		S.log_message("Reagent processing stopped.")
		return stop()
	if(!prob(S.reliability)) //reliability is the chance to work correctly, so a failed roll is the critfail
		S.critfail()
	var/amount = S.synth_speed / S.processed_reagents.len
	for(var/reagent in S.processed_reagents)
		S.reagents.add_reagent(reagent,amount)
		S.chassis.use_power(energy_drain)
	return 1
