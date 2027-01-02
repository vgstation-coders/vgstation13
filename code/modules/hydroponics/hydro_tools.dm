//Analyzer, pestkillers, weedkillers, nutrients, hatchets, cutters.

/obj/item/tool/wirecutters/clippers
	name = "plant clippers"
	desc = "A tool used to take samples from plants."
	inhand_states = list("left_hand" = 'icons/mob/in-hand/left/misc_tools.dmi', "right_hand" = 'icons/mob/in-hand/right/misc_tools.dmi')
	icon_state = "plantclippers"
	item_state = "plantclippers"

/obj/item/tool/wirecutters/clippers/New()
	..()
	icon_state = "plantclippers"
	item_state = "plantclippers"

/obj/item/device/analyzer/plant_analyzer
	name = "plant analyzer"
	desc = "A hand-held botanical scanner that reports detailed information about seeds, plants and produce."
	icon = 'icons/obj/device.dmi'
	icon_state = "hydro"
	item_state = "analyzer"
	starting_materials = list(MAT_IRON = 100, MAT_GLASS = 40)
	origin_tech = Tc_MAGNETS + "=2;" + Tc_ENGINEERING + "=2;" + Tc_BIOTECH + "=2;"
	var/form_title //Descriptive title of the last plant scanned, example: mutant watermelon (#81)
	var/last_data  //Stores the entire last scan, for printing purposes.
	var/tmp/last_print = 0 //When was the last printing, works as a cooldown to prevent paperspam

/obj/item/device/analyzer/plant_analyzer/afterattack(obj/target, mob/user, flag)
	if(!flag)
		return

	var/datum/seed/grown_seed
	var/datum/reagents/grown_reagents
	if(istype(target,/obj/structure/rack) || istype(target,/obj/structure/table))
		return ..()
	else if(istype(target,/obj/item/weapon/reagent_containers/food/snacks/grown))

		var/obj/item/weapon/reagent_containers/food/snacks/grown/G = target
		grown_seed = SSplant.seeds[G.plantname]
		grown_reagents = G.reagents

	else if(istype(target,/obj/item/weapon/grown))

		var/obj/item/weapon/grown/G = target
		grown_seed = SSplant.seeds[G.plantname]
		grown_reagents = G.reagents

	else if(istype(target,/obj/item/seeds))

		var/obj/item/seeds/S = target
		grown_seed = S.seed

	else if(istype(target,/obj/machinery/portable_atmospherics/hydroponics))

		var/obj/machinery/portable_atmospherics/hydroponics/H = target
		grown_seed = H.seed
		grown_reagents = H.reagents

	else if(istype(target,/obj/effect/plantsegment))

		var/obj/effect/plantsegment/K = target
		grown_seed = K.seed

	if(!grown_seed)
		to_chat(user, "<span class='warning'>[bicon(src)] [src] can tell you nothing about [target].</span>")
		return

	form_title = "[grown_seed.seed_name] (#[grown_seed.uid])"
	if(loc == user) //Don't show this message if we are not inhand
		user.visible_message("<span class='notice'>[user] runs the scanner over [target].</span>")

	var/dat = list()
	dat += "<h3>Plant data for [form_title]</h3>"

	dat += "<h2>General Data</h2>"

	dat += "<table>"
	dat += "<tr><td><b>Endurance</b></td><td>[round(grown_seed.endurance, 0.01)]</td></tr>"
	dat += "<tr><td><b>Yield</b></td><td>[round(grown_seed.yield, 0.01)]</td></tr>"
	dat += "<tr><td><b>Lifespan</b></td><td>[round(grown_seed.lifespan, 0.01)]</td></tr>"
	dat += "<tr><td><b>Maturation time</b></td><td>[round(grown_seed.maturation, 0.01)]</td></tr>"
	dat += "<tr><td><b>Production time</b></td><td>[round(grown_seed.production, 0.01)]</td></tr>"
	dat += "<tr><td><b>Potency</b></td><td>[round(grown_seed.potency, 0.01)]</td></tr>"
	dat += "</table>"

	dat += "<h2>Reagent Data</h2>"

	if(!grown_reagents || istype(target,/obj/machinery/portable_atmospherics/hydroponics))
		dat += "This plant will produce: "
		var/datum/reagent/N
		for (var/rid in grown_seed.chems)
			N = chemical_reagents_list[rid]
			dat += "<br>- [N.id]"
		dat += "<br>" //so it doesn't overlap with the next part

	if(grown_reagents && grown_reagents.reagent_list && grown_reagents.reagent_list.len)
		dat += "This sample contains: "
		for(var/datum/reagent/R in grown_reagents.reagent_list)
			dat += "<br>- [R.id], [grown_reagents.get_reagent_amount(R.id)] unit[grown_reagents.get_reagent_amount(R.id) == 1 ? "" : "s"]"

	var/list/other_data = grown_seed.get_analyzer_other_data()
	if(other_data.len)
		dat += "<h2>Other Data</h2>"
		dat += other_data

	if(dat)
		dat = jointext(dat,"")
		last_data = dat
		dat += "<br>\[<a href='?src=\ref[src];print=1'>print report</a>\] \[<a href='?src=\ref[src];clear=1'>clear</a>\]"
		user << browse(HTML_SKELETON(dat),"window=plant_analyzer_\ref[src];size=500x600")
	return

/obj/item/device/analyzer/plant_analyzer/attack_self(mob/user as mob)
	if(last_data)
		user << browse(HTML_SKELETON(last_data),"window=plant_analyzer_\ref[src];size=400x500")
	else
		to_chat(user, "<span class='notice'>[bicon(src)] No plant scan data in memory.</span>")
	return 0

/obj/item/device/analyzer/plant_analyzer/proc/print_report_verb()
	set name = "Print Plant Report"
	set category = "Object"
	set src in usr

	if (!usr || usr.isUnconscious() || usr.restrained() || !Adjacent(usr))
		return
	print_report(usr)

/obj/item/device/analyzer/plant_analyzer/Topic(href, href_list)
	if(..())
		return
	if(href_list["print"])
		print_report(usr)
	if(href_list["clear"])
		last_data = ""
		usr << browse(null, "window=plant_analyzer")

/obj/item/device/analyzer/plant_analyzer/proc/print_report(var/mob/living/user) //full credits to Zuhayr
	if(!last_data)
		to_chat(user, "<span class='warning'>[bicon(src)] There is no plant scan data to print.</span>")
		return
	if (world.time < last_print + 4 SECONDS)
		to_chat(user, "<span class='warning'>[bicon(src)] \The [src] is not yet ready to print again.</span>")
		return
	last_print = world.time
	var/obj/item/weapon/paper/P = new /obj/item/weapon/paper(get_turf(src))
	P.name = "paper - [form_title]"
	P.info = "[last_data]"
	if(istype(user,/mob/living/carbon/human))
		user.put_in_hands(P)
	user.visible_message("<span class='notice'>\The [src] spits out a piece of paper.</span>")
	return

//Hatchets and things
/obj/item/weapon/minihoe
	name = "mini hoe"
	desc = "It's used for removing weeds or scratching your back."
	icon = 'icons/obj/weapons.dmi'
	icon_state = "hoe"
	item_state = "hoe"
	flags = FPRINT
	siemens_coefficient = 1
	force = 5.0
	throwforce = 7.0
	w_class = W_CLASS_SMALL
	starting_materials = list(MAT_IRON = 50)
	w_type = RECYK_METAL
	attack_verb = list("slashes", "slices", "cuts", "claws")

/obj/item/weapon/hatchet
	name = "hatchet"
	desc = "A very sharp axe blade upon a short wooden handle. It has a long history of chopping things, but now it is used for chopping wood."
	icon = 'icons/obj/weapons.dmi'
	icon_state = "hatchet"
	flags = FPRINT
	siemens_coefficient = 1
	force = 12.0
	w_class = W_CLASS_SMALL
	starting_materials = list(MAT_IRON = 50)
	w_type = RECYK_METAL
	throwforce = 15.0
	throw_speed = 4
	throw_range = 4
	sharpness = 1.2
	sharpness_flags = SHARP_BLADE | CHOPWOOD
	origin_tech = Tc_MATERIALS + "=2;" + Tc_COMBAT + "=1"
	attack_verb = list("chops", "tears", "cuts")
	surgerysound = 'sound/items/hatchetsurgery.ogg'
	toolsounds = list('sound/effects/woodcuttingshort.ogg')

/obj/item/weapon/hatchet/attack(mob/living/carbon/M as mob, mob/living/carbon/user as mob)
	playsound(loc, 'sound/weapons/bladeslice.ogg', 50, 1, -1)
	return ..()

/obj/item/weapon/hatchet/unathiknife
	name = "dueling knife"
	desc = "A length of leather-bound wood studded with razor-sharp teeth. How crude."
	icon = 'icons/obj/weapons.dmi'
	icon_state = "unathiknife"
	attack_verb = list("rips", "tears", "cuts")

/obj/item/weapon/hatchet/metalhandle
	name = "hatchet"
	desc = "A soulless attempt at upgrading the traditional hatchet, clearly a mass produced inferior tool compared to the ones made by elder botanist master-crafstmen."
	icon = 'icons/obj/weapons.dmi'
	icon_state = "lamehatchet"

/obj/item/weapon/scythe
	icon_state = "scythe0"
	name = "scythe"
	desc = "A sharp and curved blade on a long fibremetal handle, this tool makes it easy to reap what you sow."
	force = 13.0
	throwforce = 5.0
	throw_speed = 1
	throw_range = 3
	sharpness = 1.0
	sharpness_flags = SHARP_TIP | SHARP_BLADE
	w_class = W_CLASS_LARGE
	flags = FPRINT
	slot_flags = SLOT_BACK
	origin_tech = Tc_MATERIALS + "=2;" + Tc_COMBAT + "=2"
	attack_verb = list("chops", "slices", "cuts", "reaps")

/obj/item/weapon/scythe/afterattack(atom/A, mob/user as mob, proximity)
	if(!proximity)
		return
	if(istype(A, /obj/effect/plantsegment) || istype(A, /turf/simulated/floor) || istype(A, /obj/effect/biomass) || istype(A, /obj/structure/cable/powercreeper))
		for(var/obj/effect/plantsegment/B in range(user,1))
			if(is_hot() || (is_sharp() && !B.seed.ligneous && (!B.seed.chitinous || (sharpness_flags & CHOPWOOD))))
				B.take_damage(force * 4)
			else
				B.take_damage(force)
		for(var/obj/effect/biomass/BM in range(user,1))
			BM.adjust_health(rand(15,45))
		for(var/obj/structure/cable/powercreeper/C in range(user,1))
			C.die()
		user.delayNextAttack(10)

/obj/item/claypot
	name = "clay pot"
	desc = "Plants placed in those stop aging, but cannot be retrieved either."
	icon = 'icons/obj/hydroponics/hydro_tools.dmi'
	icon_state = "claypot-item"
	item_state = "claypot"
	inhand_states = list("left_hand" = 'icons/mob/in-hand/left/misc_tools.dmi', "right_hand" = 'icons/mob/in-hand/right/misc_tools.dmi')
	w_class = W_CLASS_MEDIUM
	force = 5.0
	throwforce = 20.0
	throw_speed = 1
	throw_range = 3
	flags = FPRINT
	var/being_potted = FALSE
	var/list/paint_layers = list("paint-full" = null, "paint-rim" = null, "paint-stripe" = null)

/obj/item/claypot/attackby(var/obj/item/O,var/mob/user)
	if(istype(O,/obj/item/weapon/reagent_containers/food/snacks/grown) || istype(O,/obj/item/weapon/grown))
		to_chat(user, "<span class='warning'>You have to transplant the plant into the pot directly from the hydroponic tray, using a spade.</span>")
	else if(isshovel(O))
		to_chat(user, "<span class='warning'>There is no plant to remove in \the [src].</span>")
	else if(istype(O, /obj/item/painting_brush))
		var/obj/item/painting_brush/P = O
		if (P.paint_color)
			paint_act(P.paint_color,user, P.nano_paint != PAINTLIGHT_NONE)
		else
			to_chat(user, "<span class='warning'>There is no paint on \the [P].</span>")
		return 1
	else if(istype(O, /obj/item/paint_roller))
		var/obj/item/paint_roller/P = O
		if (P.paint_color)
			paint_act(P.paint_color,user, P.nano_paint != PAINTLIGHT_NONE)
		else
			to_chat(user, "<span class='warning'>There is no paint on \the [P].</span>")
		return 1
	else
		to_chat(user, "<span class='warning'>You cannot plant \the [O] in \the [src].</span>")

/obj/item/claypot/proc/paint_act(var/_color, var/mob/user, var/nano_paint)
	var/list/choices = list("Full" = "paint-full", "Rim" = "paint-rim", "Stripe" = "paint-stripe")
	var/paint_target = input("Which part do you want to paint?","Clay Pot Painting",1) as null|anything in choices
	if (!paint_target)
		return
	switch(paint_target)
		if ("Full")
			to_chat(user, "<span class='notice'>You begin to cover \the [src] in paint.</span>")
		if ("Rim")
			to_chat(user, "<span class='notice'>You begin to paint \the [src]'s rim.</span>")
		if ("Stripe")
			to_chat(user, "<span class='notice'>You begin to paint a stripe on \the [src].</span>")
	playsound(loc, "mop", 10, 1)
	if (do_after(user, src, 20))
		if (_color == "#FFFFFF")
			_color = "#FEFEFE" //null color prevention
		if (paint_target == "Full")
			paint_layers["paint-rim"] = null
			paint_layers["paint-stripe"] = null
		paint_layers[choices[paint_target]]	= list(_color, nano_paint)
		update_icon()
		user.regenerate_icons()

/obj/item/claypot/update_icon()
	overlays.len = 0
	dynamic_overlay["[HAND_LAYER]-[GRASP_LEFT_HAND]"] = null
	dynamic_overlay["[HAND_LAYER]-[GRASP_RIGHT_HAND]"] = null
	var/image/left_I = image(inhand_states["left_hand"], src, "")
	var/image/right_I = image(inhand_states["right_hand"], src, "")

	for (var/entry in paint_layers)
		if (!paint_layers[entry])
			kill_moody_light_index(entry)
		else
			var/list/paint_layer = paint_layers[entry]
			var/image/I = image(icon, src, "[icon_state]-[entry]")
			I.color = paint_layer[1]
			overlays += I

			//dynamic in-hands
			var/image/left_layer = image(inhand_states["left_hand"], src, "[item_state]-[entry]")
			var/image/right_layer = image(inhand_states["right_hand"], src, "[item_state]-[entry]")
			left_layer.appearance_flags = RESET_COLOR
			left_layer.color = paint_layer[1]
			left_I.overlays += left_layer
			right_layer.appearance_flags = RESET_COLOR
			right_layer.color = paint_layer[1]
			right_I.overlays += right_layer

			if (paint_layer[2])
				update_moody_light_index(entry, image_override = I)

				//dynamic in-hands moody lights
				var/image/left_moody = image(left_layer)
				var/image/right_moody = image(right_layer)
				left_moody.blend_mode = BLEND_ADD
				left_moody.plane = LIGHTING_PLANE
				left_moody.color = paint_layer[1]
				left_I.overlays += left_moody
				right_moody.blend_mode = BLEND_ADD
				right_moody.plane = LIGHTING_PLANE
				right_moody.color = paint_layer[1]
				right_I.overlays += right_moody

			else
				kill_moody_light_index(entry)

	dynamic_overlay["[HAND_LAYER]-[GRASP_LEFT_HAND]"] = left_I
	dynamic_overlay["[HAND_LAYER]-[GRASP_RIGHT_HAND]"] = right_I
	set_blood_overlay()
	if (on_fire && fire_overlay)
		overlays += fire_overlay

/obj/item/claypot/throw_impact(atom/hit_atom)
	if(!..() && prob(40))
		playsound(loc, 'sound/effects/hit_on_shattered_glass.ogg', 75, 1)
		new/obj/effect/decal/cleanable/clay_fragments(src.loc)
		src.visible_message("<span class='warning'>\The [src.name] has been smashed.</span>","<span class='warning'>You hear a crashing sound.</span>")
		qdel(src)

/obj/item/claypot/clean_act(var/cleanliness)
	..()
	if (cleanliness >= CLEANLINESS_BLEACH)
		paint_layers = list("paint_full" = null, "paint_rim" = null, "paint_stripe" = null)
		update_icon()
