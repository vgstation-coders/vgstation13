/obj/machinery/space_heater
	anchored = 0
	density = 1
	icon = 'icons/obj/atmos.dmi'
	icon_state = "sheater0"
	name = "space heater"
	desc = "Made by Space Amish using traditional space techniques, this heater is guaranteed not to set the station on fire."
	var/obj/item/weapon/cell/cell
	var/on = 0
	var/set_temperature = 50		// in celcius, add T0C for kelvin
	var/heating_power = 40000
	var/base_state = "sheater"
	var/nocell = SPACE_HEATER_NOCELL_NONE
	var/intake_rate = 0.25
	var/min_temperature = 20		// limits of set_temperature, in celcius
	var/max_temperature = 90
	var/window_id = "spaceheater"
	light_power_on = 0.75
	light_range_on = 2
	light_color = LIGHT_COLOR_ORANGE

	ghost_read = 0
	ghost_write = 0

	flags = FPRINT
	machine_flags = SCREWTOGGLE

/obj/machinery/space_heater/vesta
	name = "VESTA-class heater"
	desc = "Named for the Roman goddess of fire and the hearth, this heater takes in more air and warms it faster. It's immobile and expends 5x as much power, drawn from the local APC."

	intake_rate = 1
	heating_power = 1200000 //that's a spicy heater!
	light_power_on = 2
	set_temperature = 35 //so powerful, let's shut off early
	icon_state = "vheater0"
	base_state = "vheater"
	anchored = 1

/obj/machinery/space_heater/vesta/ispowered()
	return !(stat & NOPOWER)

/obj/machinery/space_heater/vesta/drain_powersource(var/amount = heating_power)
	use_power(amount/40000) //uses 10x the power but 2x as efficient (5x consumption)

/obj/machinery/space_heater/vesta/afterheat(var/datum/gas_mixture/G)
	if(G.temperature >= set_temperature + T0C)
		on = FALSE
		loc.visible_message("\The [src] clicks loudly as it shuts off.")
		playsound(src, 'sound/machines/click.ogg', 20, 1)
		update_icon()

/obj/machinery/space_heater/get_cell()
	return cell

/obj/machinery/space_heater/campfire
	name = "campfire"
	icon_state = "campfire0"
	base_state = "campfire"
	desc = "Warning: May attract Space Bears."
	light_power_on = 1.5
	light_range_on = 2
	light_color = LIGHT_COLOR_FIRE
	set_temperature = 35
	nocell = SPACE_HEATER_NOCELL_CAMPFIRE
	anchored = 1
	density = 0
	flags = null
	machine_flags = null
	is_cooktop = TRUE
	w_type = RECYK_WOOD
	var/lastcharge = null

/obj/machinery/space_heater/campfire/proc/is_lit()
	if(!on)
		return FALSE
	if(nocell == SPACE_HEATER_NOCELL_STOVE)
		return TRUE
	if(cell && cell.charge > 0)
		return TRUE
	return FALSE

/obj/machinery/space_heater/campfire/stove
	name = "stove"
	desc = "It's a stove, like the ones used over 6 centuries ago. Why is it in the future?"
	icon_state = "stove"
	base_state = "stove"
	density = 1
	nocell = SPACE_HEATER_NOCELL_STOVE
	machine_flags = WRENCHMOVE
	is_cooktop = FALSE
	w_type = NOT_RECYCLABLE

/obj/machinery/space_heater/New()

	..()
	cell = new(src)
	cell.charge = 1000
	cell.maxcharge = 1000
	update_icon()
	return

/obj/machinery/space_heater/campfire/stove/New()
	..()
	cell.charge = 0
	update_icon()
	return

/obj/machinery/space_heater/campfire/stove/Crossed()
	//empty on purpose

/obj/machinery/space_heater/update_icon()
	overlays.len = 0
	icon_state = "[base_state][on]"
	set_light(on ? light_range_on : 0, light_power_on)
	if(panel_open)
		overlays += image(icon = icon, icon_state = "[base_state]-open")
	return

/obj/machinery/space_heater/campfire/update_icon()
	overlays.len = 0
	var/light_r = 0
	var/light_p = 0
	if(on)
		var/fireintensity = min(Floor((cell.charge-1)/(cell.maxcharge/4))+1,4)
		icon_state = "[base_state][fireintensity]"
		light_r = light_range_on+Floor(fireintensity/2)
		light_p = light_power_on+0.2*fireintensity
		set_temperature = 15 + 5*fireintensity

		var/image/I = image('icons/lighting/moody_lights.dmi',src,"overlay_[icon_state]")
		I.appearance_flags = RESET_COLOR
		I.blend_mode = BLEND_ADD
		I.plane = LIGHTING_PLANE
		overlays += I
	else icon_state = "[base_state][on]"
	set_light(on ? light_r : 0, light_p)
	render_cookvessel()

/////////////////////Cooking stuff

/obj/machinery/space_heater/can_cook()
	. = ..()
	if(!on)
		. = FALSE
	return

/obj/machinery/space_heater/on_cook_start()
	update_icon()

/obj/machinery/space_heater/on_cook_stop()
	update_icon()

/obj/machinery/space_heater/campfire/render_cookvessel(offset_x, offset_y = 2)
	..()

/////////////////////

/obj/machinery/space_heater/examine(mob/user)
	..()
	if(nocell == SPACE_HEATER_NOCELL_NONE)
		to_chat(user, "<span class='info'>[bicon(src)]\The [src.name] is [on ? "on" : "off"] and the hatch is [panel_open ? "open" : "closed"].</span>")
		if(panel_open)
			to_chat(user, "<span class='info'>The power cell is [cell ? "installed" : "missing"].</span>")
		else
			to_chat(user, "<span class='info'>The charge meter reads [cell ? round(cell.percent(),1) : 0]%</span>")

/obj/machinery/space_heater/emp_act(severity)
	if(stat & (BROKEN|NOPOWER|FORCEDISABLE))
		..(severity)
		return
	if((cell) && (nocell == SPACE_HEATER_NOCELL_NONE))
		cell.emp_act(severity)
		..(severity)

/obj/machinery/space_heater/attackby(obj/item/I, mob/user)
	..()
	if(istype(I, /obj/item/weapon/cell) && nocell == SPACE_HEATER_NOCELL_NONE)
		if(panel_open)
			if(cell)
				to_chat(user, "There is already a power cell inside.")
				return
			else
				// insert cell
				var/obj/item/weapon/cell/C = usr.get_active_hand()
				if(istype(C))
					if(user.drop_item(C, src))
						cell = C
						C.add_fingerprint(usr)
						user.visible_message("<span class='notice'>[user] inserts a power cell into [src].</span>", "<span class='notice'>You insert the power cell into [src].</span>")
		else
			to_chat(user, "The hatch must be open to insert a power cell.")
			return

/obj/machinery/space_heater/campfire/proc/addWood(obj/item/stack/sheet/wood/woody, mob/living/user)
	var/maxwood = min(woody.amount, 4, Floor((cell.maxcharge-cell.charge)/250))
	if(!maxwood)
		to_chat(user, "<span class='notice'>There isn't enough room in \the [src] for another whole plank.</span>")
		return
	var/woodnumber = input(user, "You may add a maximum of [maxwood] plank[maxwood == 1 ? "" : "s"].", "How much wood would you like to add to \the [src]?", 0) as null|num
	if(!isnull(woodnumber) && !QDELETED(src) && !QDELETED(woody) && user.is_holding_item(woody) && !user.incapacitated() && (!loc || Adjacent(user))) //no loc when called by the burnt out decal
		maxwood = min(woody.amount, 4, Floor((cell.maxcharge-cell.charge)/250))
		woodnumber = clamp(round(woodnumber), 0, maxwood)
		if(!woodnumber)
			return
		woody.use(woodnumber)
		user.visible_message("<span class='notice'>[user] adds some wood to \the [src].</span>", "<span class='notice'>You add some wood to \the [src].</span>")
		cell.charge = min(cell.charge+woodnumber*250,cell.maxcharge)
		update_icon()
		return woodnumber

/obj/machinery/space_heater/campfire/proc/recoverWood(mob/living/user)
	if(on || nocell != SPACE_HEATER_NOCELL_CAMPFIRE || !cell)
		return
	var/maxwood = Floor(cell.charge/250)
	if(!maxwood)
		to_chat(user, "<span class='notice'>There isn't enough usable wood left in \the [src] to recover a whole plank.</span>")
		return
	var/woodnumber = input(user, "You may recover a maximum of [maxwood] plank[maxwood == 1 ? "" : "s"].", "How much wood would you like to recover from \the [src]?", 0) as null|num
	if(isnull(woodnumber) || QDELETED(src) || on || nocell != SPACE_HEATER_NOCELL_CAMPFIRE || !cell || !Adjacent(user) || user.incapacitated())
		return
	maxwood = Floor(cell.charge/250)
	woodnumber = clamp(round(woodnumber), 0, maxwood)
	if(!woodnumber)
		return
	cell.charge -= woodnumber*250
	var/obj/item/stack/sheet/wood/W = new(get_turf(src), woodnumber)
	user.put_in_hands(W)
	user.visible_message("<span class='notice'>[user] recovers some wood from \the [src].</span>", "<span class='notice'>You recover [woodnumber] plank[woodnumber == 1 ? "" : "s"] from \the [src].</span>")
	update_icon()

/obj/machinery/space_heater/campfire/Destroy()
	if(cookvessel)
		cookvessel.cook_stop()
		cookvessel.forceMove(get_turf(src))
		cookvessel = null
	..()

/obj/machinery/space_heater/campfire/examine(mob/user)
	..()
	if(!on && nocell == SPACE_HEATER_NOCELL_CAMPFIRE)
		to_chat(user, "<span class='info'>It looks cool enough to recover usable wood or scatter it by hand.</span>")

/obj/machinery/space_heater/campfire/attackby(obj/item/I, mob/living/user)
	..()
	if (!isliving(user))
		return
	if(istype(I, /obj/item/stack/sheet/wood))
		addWood(I, user)
		return
	var/turf/T = get_turf(src)
	var/datum/gas_mixture/env = T.return_air()
	if(env.molar_density(GAS_OXYGEN) < 5 / CELL_VOLUME)
		to_chat(user, "<span class='notice'>You try to light \the [name], but it won't catch on fire!")
		return
	if(!on && cell.charge > 0)
	//Items with special messages go first - yes, this is all stolen from cigarette code. sue me.
		if(iswelder(I))
			var/obj/item/tool/weldingtool/WT = I
			if(WT.is_hot()) //Badasses dont get blinded while lighting their !!campfire!! with a welding tool
				light("<span class='notice'>[user] casually lights \the [name] with \the [I], what a badass.</span>")
		else if(istype(I, /obj/item/weapon/lighter/zippo))
			var/obj/item/weapon/lighter/zippo/Z = I
			if(Z.is_hot())
				if (clumsy_check(user) && (prob(50)))
					light("<span class='rose'>With a single flick of their wrist, [user] smoothly lights \the [name] </span><span class='danger'>as well as themselves</span><span class='rose'> with \the [I]. Damn, that's cool.</span>")
					user.adjust_fire_stacks(0.5)
					user.on_fire = 1
					user.update_icon = 1
					playsound(user.loc, 'sound/effects/bamf.ogg', 50, 0)
				else
					light("<span class='rose'>With a single flick of their wrist, [user] smoothly lights \the [name] with \the [I]. Damn, that's cool.</span>")
		else if(istype(I, /obj/item/weapon/lighter))
			var/obj/item/weapon/lighter/L = I
			if(L.is_hot())
				light("<span class='notice'>After some fiddling, [user] manages to light \the [name] with \the [I].</span>")
		else if(istype(I, /obj/item/weapon/melee/energy/sword))
			var/obj/item/weapon/melee/energy/sword/S = I
			if(S.is_hot())
				light("<span class='warning'>[user] raises \his [I.name], lighting \the [src]. Holy fucking shit.</span>")
		else if(istype(I, /obj/item/device/assembly/igniter))
			var/obj/item/device/assembly/igniter/Ig = I
			if(Ig.is_hot())
				light("<span class='notice'>[user] fiddles with \his [I.name], and manages to light \the [name].</span>")
		//All other items are included here, any item that is hot can light the campfire
		else if(I.is_hot())
			light("<span class='notice'>[user] lights \the [name] with \the [I].</span>")
		return
	if(on && istype(I,/obj/item/clothing/mask/cigarette))
		var/obj/item/clothing/mask/cigarette/fag = I
		fag.light("<span class='notice'>[user] lights \the [fag] using \the [src]'s flames.</span>")

/obj/machinery/space_heater/campfire/proc/light(var/flavourtext = "<span class='notice'>[usr] lights \the [src].</span>")
	if(on)
		return
	var/turf/T = get_turf(src)
	T.visible_message(flavourtext)
	on = 1
	update_icon()
	add_particles(PS_CANDLE)
	add_particles(PS_CANDLE2)
	for (var/atom/movable/overlay/animation in T)
		qdel(animation)//embers

/obj/machinery/space_heater/togglePanelOpen(var/obj/toggleitem, mob/user)
	..()
	update_icon()
	if(!panel_open && user.machine == src)
		user << browse(null, "window=[window_id]")
		user.unset_machine()

/obj/machinery/space_heater/attack_hand(mob/user as mob)
	src.add_fingerprint(user)
	if(cookvessel)
		return ..()
	interact(user)

/obj/machinery/space_heater/interact(mob/user as mob)

	if(panel_open)

		var/dat
		dat = "Power cell: "
		if(cell)
			dat += "<A href='byond://?src=\ref[src];op=cellremove'>Installed</A><BR>"
		else
			dat += "<A href='byond://?src=\ref[src];op=cellinstall'>Removed</A><BR>"


		dat += {"Power Level: [cell ? round(cell.percent(),1) : 0]%<BR><BR>
			Set Temperature:
			<A href='?src=\ref[src];op=temp;val=-5'>-</A>
			[set_temperature]&deg;C
			<A href='?src=\ref[src];op=temp;val=5'>+</A><BR>"}
		user.set_machine(src)
		user << browse(HTML_SKELETON_TITLE("Space Heater Control Panel", "<TT>[dat]</TT>"), "window=spaceheater")
		onclose(user, "spaceheater")

	else
		on = !on
		user.visible_message("<span class='notice'>[user] switches [on ? "on" : "off"] the [src].</span>","<span class='notice'>You switch [on ? "on" : "off"] the [src].</span>")
		update_icon()
	return

/obj/machinery/space_heater/campfire/interact(mob/user as mob)
	if(on)
		user.delayNextAttack(50)
		if(do_after(user,src,50))
			var/mob/living/M = user
			if (clumsy_check(M) && (prob(50)))
				user.visible_message("<span class='danger'>[user] slides \his hands straight into \the [src]!</span>", "<span class='danger'>You accidentally slide your hands into \the [src]!</span>")

				M.apply_damage(10,BURN,pick(LIMB_LEFT_HAND, LIMB_RIGHT_HAND))
			else
				user.visible_message("<span class='notice'>[user] warms \his hands around \the [src].</span>", "<span class='notice'>You warm your hands around \the [src].</span>")
			M.bodytemperature += 2
		return

	if(nocell != SPACE_HEATER_NOCELL_CAMPFIRE || !isliving(user) || !Adjacent(user))
		return

	var/recoverable_wood = Floor(cell.charge/250)
	var/woodtext
	if(recoverable_wood)
		woodtext = "\The [src] contains [recoverable_wood] recoverable whole plank[recoverable_wood == 1 ? "" : "s"]"
		if(cell.charge > recoverable_wood*250)
			woodtext += " and some partly-burnt wood."
		else
			woodtext += "."
	else if(cell.charge)
		woodtext = "Almost no usable wood remains; only partly-burnt fuel is left."
	else
		woodtext = "No usable wood remains."

	var/choice = alert(user, "[woodtext]\nWhat would you like to do?", "Extinguished Campfire", "Recover wood", "Scatter campfire", "Cancel")
	if(choice == "Cancel" || QDELETED(src) || on || nocell != SPACE_HEATER_NOCELL_CAMPFIRE || !Adjacent(user) || user.incapacitated())
		return

	switch(choice)
		if("Recover wood")
			recoverWood(user)

		if("Scatter campfire")
			user.visible_message("<span class='notice'>[user] begins scattering \the [src].</span>", "<span class='notice'>You begin scattering \the [src].</span>")
			user.delayNextAttack(30)
			if(do_after(user,src,30) && !QDELETED(src) && !on && nocell == SPACE_HEATER_NOCELL_CAMPFIRE)
				recoverable_wood = Floor(cell.charge/250)
				if(recoverable_wood)
					new /obj/item/stack/sheet/wood(get_turf(src), recoverable_wood)
				user.visible_message("<span class='notice'>[user] scatters \the [src].</span>", "<span class='notice'>You scatter \the [src].</span>")
				qdel(src)

/obj/machinery/space_heater/Topic(href, href_list)
	if (usr.stat)
		return
	if (panel_open && ((in_range(src, usr) && istype(src.loc, /turf)) || (istype(usr, /mob/living/silicon)))) //the panel is behind the hatch: with it closed, updateDialog() would have interact() flip the power switch
		usr.set_machine(src)

		var/hands_on = Adjacent(usr) //silicons and telekinetics can use the panel from afar, but can't take the cell in hand

		switch(href_list["op"])

			if("temp")
				var/value = text2num(href_list["val"])

				if(value in list(-5, -1, 1, 5))
					set_temperature = clamp(set_temperature + value, min_temperature, max_temperature)

			if("cellremove")
				if(cell && (!hands_on || issilicon(usr) || !usr.get_active_hand())) //a silicon's "active hand" is its selected module, which doesn't stop a gripper from taking the cell
					cell.updateicon()
					cell.add_fingerprint(usr)
					if(hands_on)
						if(!usr.put_in_hands(cell)) //nothing to hold it with
							cell.forceMove(get_turf(src))
						usr.visible_message("<span class='notice'>[usr] removes the power cell from \the [src].</span>", "<span class='notice'>You remove the power cell from \the [src].</span>")
					else //ejected from afar
						cell.forceMove(get_turf(src))
						visible_message("<span class='notice'>The power cell pops out of \the [src].</span>")
					cell = null

			if("cellinstall")
				if(!cell && hands_on) //the cell can be ejected from afar, but not teleported in
					var/obj/item/weapon/cell/C = usr.get_active_hand()
					if(istype(C))
						if(usr.drop_item(C, src))
							cell = C
							C.add_fingerprint(usr)

							usr.visible_message("<span class='notice'>[usr] inserts a power cell into \the [src].</span>", "<span class='notice'>You insert the power cell into \the [src].</span>")

		updateDialog()
	else
		usr << browse(null, "window=[window_id]")
		usr.unset_machine()
	return

/obj/machinery/space_heater/proc/ispowered()
	return cell && cell.charge > 0

/obj/machinery/space_heater/proc/drain_powersource(var/amount = heating_power)
	cell.use(heating_power/20000)

/obj/machinery/space_heater/proc/afterheat(var/datum/gas_mixture/G)
	return

/obj/machinery/space_heater/process()
	if(on)
		if(ispowered() && !(stat & FORCEDISABLE))
			var/turf/simulated/L = loc
			if(istype(L))
				var/datum/gas_mixture/env = L.return_air()
				if (env.total_moles > 0)//we cannot manipulate temperature in a vacuum
					if(env.temperature != set_temperature + T0C)

						var/datum/gas_mixture/removed = env.remove_volume(intake_rate * CELL_VOLUME)

	//					to_chat(world, "got [transfer_moles] moles at [removed.temperature]")

						if(removed)

							var/heat_capacity = removed.heat_capacity()
	//						to_chat(world, "heating ([heat_capacity])")
							if(heat_capacity) // Added check to avoid divide by zero (oshi-) runtime errors -- TLE
								if(removed.temperature < set_temperature + T0C)
									removed.temperature = min(removed.temperature + heating_power/heat_capacity, 1000) // Added min() check to try and avoid wacky superheating issues in low gas scenarios -- TLE
								else
									removed.temperature = max(removed.temperature - heating_power/heat_capacity, TCMB)
								drain_powersource(heating_power)

	//						to_chat(world, "now at [removed.temperature]")

						env.merge(removed)
						afterheat(L.return_air())

			 if(!istype(loc,/turf/space))
			 	for (var/mob/living/carbon/M in view(src,light_range_on))
			 		M.bodytemperature += 0.01 * set_temperature * 1/((get_dist(src,M)+1)) // this is a temporary algorithm until we fix life to not have body temperature change so willy-nilly.
		else
			putOutFire()

/obj/machinery/space_heater/campfire/process()
	..()
	if(!on)
		return
	var/turf/T = loc
	var/datum/gas_mixture/env = T?.return_air()
	if(Floor(cell.charge/10) != lastcharge)
		update_icon()
	if((!(cell && cell.charge > 0) && (nocell != SPACE_HEATER_NOCELL_STOVE)) || !T || (env.molar_density(GAS_OXYGEN) < 5 / CELL_VOLUME))
		putOutFire()
		return
	lastcharge = Floor(cell.charge/10)
	if(on)
		playsound(src, pick(comfyfire), (cell.charge/250)*5, 1, -1,channel = 124)

	if(!can_cook())
		return

	for(var/obj/structure/reagent_dispensers/cauldron/C in loc)
		if(C.reagents?.total_volume)
			C.reagents.heating(cook_energy(), cook_temperature())

/obj/machinery/space_heater/proc/putOutFire()
	on = 0
	update_icon()

/obj/machinery/space_heater/campfire/putOutFire()
	remove_particles(PS_CANDLE)
	remove_particles(PS_CANDLE2)
	if (cell.charge)
		on = 0
		update_icon()

	else
		var/obj/effect/decal/cleanable/campfire/burnt_campfire = new (loc)
		var/atom/movable/overlay/animation = anim(target = burnt_campfire, a_icon = icon, a_icon_state = "campfire_embers", sleeptime = 300, lay = ABOVE_LIGHTING_LAYER, plane = ABOVE_LIGHTING_PLANE)
		animate(animation, alpha = 0, time = 300)
		qdel(src)

/obj/machinery/space_heater/campfire/stove/putOutFire()
	remove_particles(PS_CANDLE)
	remove_particles(PS_CANDLE2)
	if(on)
		visible_message("<span class='warning'>\The [src] dies down.</span>")
	on = FALSE
	update_icon()
	var/atom/movable/overlay/animation = anim(target = src, a_icon = icon, a_icon_state = "stove_embers", sleeptime = 300, lay = ABOVE_LIGHTING_LAYER, plane = ABOVE_LIGHTING_PLANE)
	animate(animation, alpha = 0, time = 300)


/obj/machinery/space_heater/campfire/Crossed(mob/user as mob)
	if(istype(user,/mob/living/carbon) && on)
		var/mob/living/carbon/absolutemadman = user
		absolutemadman.adjust_fire_stacks(1)
		if(absolutemadman.ignite())
			absolutemadman.visible_message("<span class='danger'>[user] walks into \the [src], and is set alight!</span>", "<span class='danger'>You walk into \the [src], and are set alight!</span>")

/obj/machinery/space_heater/campfire/stove/fireplace
	name = "fireplace"
	icon = 'icons/obj/fireplace.dmi'
	icon_state = "fireplace"
	base_state = "fireplace"
	desc = "The wood cracks and pops as the fire dances across its grainy surface. The sweet and smokey smell reminds you of smores and hot chocolate."
	light_power_on = 0.8
	light_range_on = 0
	nocell = SPACE_HEATER_NOCELL_STOVE
	density = 0
	pixel_x = -WORLD_ICON_SIZE/2
	pixel_y = WORLD_ICON_SIZE/2

/obj/machinery/space_heater/campfire/stove/fireplace/attackby(obj/item/I, mob/user)
	var/shoesfound = 0
	for(var/obj/W in contents)
		if(istype(W,/obj/item/clothing/shoes))
			shoesfound = 1
//		if(istype(W,/obj/item/weapon/gun/projectile))
//			gunfound = 1
	if(istype(I,/obj/item/clothing/shoes) && !(shoesfound))
		user.drop_item(I,src)
		src.update_icon()
//	else if(istype(I,/obj/item/weapon/gun/projectile) && !(gunfound))
	else
		..()

/obj/machinery/space_heater/campfire/stove/fireplace/update_icon()
	overlays.len = 0
	var/light_r = 0
	if(on)
		var/fireintensity = min(Floor((cell.charge-1)/(cell.maxcharge/4))+1,4)
		if(cell.charge > 150)
			var/image/glow_image1 = image(icon,"fireplace_glow",ABOVE_LIGHTING_LAYER)
			glow_image1.plane = ABOVE_LIGHTING_PLANE
			overlays += glow_image1
		var/glow_level
		switch(cell.charge)
			if(15 to 149)
				glow_level = 0
			if(150 to 249)
				glow_level = 1
			if(250 to 499)
				glow_level = 2
			if(500 to 749)
				glow_level = 3
			if(750 to INFINITY)
				glow_level = 4
		var/image/glow_image2 = image(icon,"fireplace_fire[glow_level]",ABOVE_LIGHTING_LAYER)
		glow_image2.plane = ABOVE_LIGHTING_PLANE
		overlays += glow_image2
		light_r = max(1.1,cell.charge/100)
		set_temperature = 15 + 5*fireintensity
	set_light(on ? light_r : 0, light_power_on)
//	var/gunfound = 0
	for(var/obj/W in contents)
		if(istype(W,/obj/item/clothing/shoes))
			src.overlays += image(icon,"fireplace_stocking")
//		var/icon/img = image(I.icon,I.icon_state)
//		img.Scale(12,12)
//		//img.pixel_y += 12
//		src.overlays += img
//		user.drop_item(I,src)
