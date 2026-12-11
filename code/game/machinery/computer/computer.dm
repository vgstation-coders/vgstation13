/obj/machinery/computer
	name = "computer"
	icon = 'icons/obj/computer.dmi'
	var/on_flick = "on"
	var/off_flick = "off"
	density = 1
	anchored = 1.0
	use_power = MACHINE_POWER_USE_IDLE
	idle_power_usage = 300
	active_power_usage = 300
	var/obj/item/weapon/circuitboard/circuit = null //if circuit==null, computer can't disassembly
	var/processing = 0
	var/empproof = FALSE // For plasma glass builds
	var/computer_flags = 0
	machine_flags = EMAGGABLE | SCREWTOGGLE | WRENCHMOVE | FIXED2WORK | MULTITOOL_MENU | SHUTTLEWRENCH
	pass_flags_self = PASSMACHINE
	use_auto_lights = 1
	light_power_on = 1
	light_range_on = 3
	var/moody_state = "overlay_computer"

/obj/machinery/computer/cultify()
	new /obj/structure/cult_legacy/tome(loc)
	..()

/obj/machinery/computer/initialize(mapload, obj/item/weapon/circuitboard/board)
	. = ..()
	if(board)
		apply_board(board)
	if(!mapload && !(computer_flags & NO_ONOFF_ANIMS))
		anim(target = src, a_icon = 'icons/obj/computer.dmi', flick_anim = on_flick)
	if (icon_state == "old")
		moody_state = "overlay_computer_old"//I hate doing that but a bunch of computers got varedited in maps so this covers them
	power_change(TRUE)
	
//Takes the settings a computer frame's board carries, before the computer sets itself up with them.
/obj/machinery/computer/proc/apply_board(obj/item/weapon/circuitboard/board)
	var/untyped = src // Only some computers have these vars.
	if(board.powernet)
		untyped:powernet = board.powernet
	if(board.id_tag)
		id_tag = board.id_tag
	if(board.records)
		untyped:records = board.records
	if(board.frequency)
		untyped:frequency = board.frequency
	if(istype(board, /obj/item/weapon/circuitboard/supplycomp))
		var/obj/machinery/computer/supplycomp/SC = src
		var/obj/item/weapon/circuitboard/supplycomp/C = board
		SC.can_order_contraband = C.contraband_enabled
	else if(istype(board, /obj/item/weapon/circuitboard/arcade))
		var/obj/machinery/computer/arcade/arcade = src
		var/obj/item/weapon/circuitboard/arcade/C = board
		arcade.import_game_data(C)

/obj/machinery/computer/Cross(atom/movable/mover, turf/target, height=1.5, air_group = 0)
	if(istype(mover) && mover.checkpass(pass_flags_self))
		return 1
	return ..()

/obj/machinery/computer/process()
	if(stat & (NOPOWER|BROKEN|FORCEDISABLE))
		return 0
	return 1

/obj/machinery/computer/emp_act(severity)
	if(prob(20/severity) && !empproof) // Don't EMP if proofed
		set_broken()
	..()


/obj/machinery/computer/ex_act(severity)
	switch(severity)
		if(1.0)
			qdel(src)
			return
		if(2.0)
			if (prob(25))
				qdel(src)
				return
			if (prob(50))
				for(var/x in verbs)
					verbs -= x
				set_broken()
		if(3.0)
			if (prob(25))
				for(var/x in verbs)
					verbs -= x
				set_broken()
		else
	return

/obj/machinery/computer/bullet_act(var/obj/item/projectile/Proj)
	if(prob(Proj.damage))
		set_broken()
	return ..()

/obj/machinery/computer/attack_construct(var/mob/user)
	if (!Adjacent(user))
		return 0
	if(istype(user,/mob/living/simple_animal/construct/armoured))
		if(!(stat & BROKEN))
			shake(1, 3)
			playsound(src, 'sound/weapons/heavysmash.ogg', 75, 1)
			set_broken()
		return 1
	return 0

/obj/machinery/computer/blob_act()
	if (prob(75))
		for(var/x in verbs)
			verbs -= x
		set_broken()
		setDensity(FALSE)



/obj/machinery/computer/update_icon()
	..()

	// Broken
	if(stat & BROKEN)
		icon_state = "[initial(icon_state)]b"
		update_moody_light('icons/lighting/moody_lights.dmi', moody_state)

	// Unpowered/Disabled
	else if(stat & (FORCEDISABLE|NOPOWER))
		if(icon_state != "[initial(icon_state)]0" && !(computer_flags & NO_ONOFF_ANIMS))
			anim(target = src, a_icon = 'icons/obj/computer.dmi', flick_anim = off_flick)
		icon_state = "[initial(icon_state)]0"
		kill_moody_light()

	// Functional
	else
		if(icon_state == "[initial(icon_state)]0" && !(computer_flags & NO_ONOFF_ANIMS))
			anim(target = src, a_icon = 'icons/obj/computer.dmi', flick_anim = on_flick)
		icon_state = initial(icon_state)
		update_moody_light('icons/lighting/moody_lights.dmi', moody_state)


/obj/machinery/computer/power_change(var/nodelay = 0)

	if(nodelay)
		..()
		update_icon()
	else
		spawn(rand(0,16))
			..()
			update_icon()

// This is a wierd workaround.
// power_change(TRUE) should be called on wrench move but I want to avoid overriding /obj/machinery/attackby()
/obj/machinery/computer/wrenchAnchor()
	. = ..()
	if(. == TRUE)
		state = anchored
		power_change(TRUE)
	return FALSE // dont execute duplicate code in parent proc


/obj/machinery/computer/proc/set_broken()
	if(empproof && prob(50)) // Halves chance if reinforced with plasma glass
		return FALSE
	stat |= BROKEN
	update_icon()
	return TRUE

/obj/machinery/computer/suicide_act(var/mob/living/user)
	to_chat(viewers(user), "<span class='danger'>[user] is smashing \his head against \the [src] screen! It looks like \he's trying to commit suicide.</span>")
	stat |= BROKEN
	update_icon()
	playsound(src, "shatter", 70, 1)
	return(SUICIDE_ACT_BRUTELOSS)

/obj/machinery/computer/togglePanelOpen(var/obj/item/toggleitem, mob/user, var/obj/item/weapon/circuitboard/CC = null)
	if(!circuit) //we can't disassemble with no circuit, so add some fucking circuits if you want disassembly
		return
	toggleitem.playtoolsound(src, 50)
	user.visible_message(	"[user] begins to unscrew \the [src]'s monitor.",
							"You begin to unscrew the monitor...")
	if (do_after(user, src, 20) && (circuit || CC))
		var/obj/structure/computerframe/A = new /obj/structure/computerframe( src.loc )
		if(!(computer_flags & NO_ONOFF_ANIMS))
			anim(target = A, a_icon = 'icons/obj/computer.dmi', flick_anim = off_flick)
		src.transfer_fingerprints_to(A)
		if(!CC)
			CC = new circuit( A )
		else
			CC.forceMove(A)
		A.circuit = CC
		A.anchored = 1
		A.empproof = empproof // Transfer status
		for (var/obj/C in src)
			C.forceMove(src.loc)
		if (src.stat & BROKEN)
			to_chat(user, "<span class='notice'>[bicon(src)] The broken glass falls out.</span>")
			if(empproof) // Return plasma or normal glass shard if variable is set or not
				new /obj/item/weapon/shard/plasma(loc)
				A.empproof = FALSE // Since there's no type of glass now
			else
				new /obj/item/weapon/shard(loc)
			A.state = 3
			A.icon_state = "3"
		else
			to_chat(user, "<span class='notice'>[bicon(src)] You disconnect the monitor.</span>")
			A.state = 4
			A.icon_state = "4"
		circuit = null // Used by the busy check to avoid multiple 'You disconnect the monitor' messages
		qdel(src)
		return 1
	else
		return 1 // Needed, otherwise the computer UI will pop open

/obj/machinery/computer/attackby(I as obj, user as mob)
	if(..(I,user))
		return
	else
		src.attack_hand(user)
