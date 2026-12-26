#define MAX_SHELVES 4
#define MINIICONS_OFF 0
#define MINIICONS_ON 1
#define MINIICONS_UNCROPPED 2
/obj/machinery/smartfridge
	name = "\improper Foodstuff & Seeds Storage"
	icon = 'icons/obj/vending.dmi'
	icon_state = "smartfridge"
	density = 1
	opacity = 1
	anchored = 1
	use_power = MACHINE_POWER_USE_IDLE
	idle_power_usage = 5
	active_power_usage = 100
	flags = NOREACT
	source_temperature = T0C + 4
	var/icon_on = "smartfridge"
	var/icon_off = "smartfridge-off"
	var/icon_broken = "smartfridge-broken"
	var/icon_deny = null
	var/moody_state = "overlay_vending_smartfridge"
	var/list/datum/fridge_pile/piles = list()
	var/opened = 0.0
	var/display_miniicons = MINIICONS_ON

	var/list/accepted_types = list(	/obj/item/weapon/reagent_containers/food/snacks/grown,
									/obj/item/weapon/grown,
									/obj/item/seeds,
									/obj/item/weapon/reagent_containers/food/snacks/meat,
									/obj/item/weapon/reagent_containers/food/snacks/honeycomb,
									/obj/item/weapon/reagent_containers/food/snacks/egg,
									/obj/item/weapon/reagent_containers/food/condiment,
									/obj/item/weapon/reagent_containers/glass,
									/obj/item/weapon/reagent_containers/food/drinks,
									/obj/item/weapon/reagent_containers/food/condiment)

	machine_flags = SCREWTOGGLE | CROWDESTROY | EJECTNOTDEL | WRENCHMOVE | FIXED2WORK | EMAGGABLE

	light_color = LIGHT_COLOR_CYAN
	light_power_on = 1
	light_range_on = 2
	var/max_contained_allowed //If defined, sets a maximum amount of contents inside the fridge. Multiplied by rating of matter bins
	var/cached_total = 0 //Used to keep a rolling tally of contents without needing to iterate the list on every insert/removal

/obj/machinery/smartfridge/power_change()
	..()
	update_icon()

/obj/machinery/smartfridge/update_icon()
	if (stat & BROKEN)
		icon_state = icon_broken
		kill_moody_light()
		set_light(0)
	else if (stat & (NOPOWER|FORCEDISABLE))
		icon_state = icon_off
		kill_moody_light()
		set_light(0)
	else
		icon_state = icon_on
		update_moody_light('icons/lighting/moody_lights.dmi', moody_state)
		set_light(2)

/obj/machinery/smartfridge/proc/breakdown()
	stat |= BROKEN
	update_icon()

/obj/machinery/smartfridge/ex_act(var/severity)
	switch(severity)
		if(1)
			qdel(src)
		if(2)
			if (prob(50))
				qdel(src)
			else
				breakdown()
		if(3)
			if(prob(35))
				breakdown()

/obj/machinery/smartfridge/emp_act(var/severity)
	if(stat & (BROKEN))
		return
	switch(severity)
		if(1)
			if(prob(75))
				breakdown()
		if(2)
			if(prob(35))
				breakdown()

/obj/machinery/smartfridge/RefreshParts()
	..()
	if(!max_contained_allowed)
		return
	var/storage_mult = 0
	for(var/obj/item/weapon/stock_parts/matter_bin/B in component_parts)
		storage_mult += B.rating
	max_contained_allowed = initial(max_contained_allowed) * storage_mult

/datum/fridge_pile
	var/name = ""
	var/obj/machinery/smartfridge/fridge
	var/amount = 1
	var/shelf = 2
	var/mini_icon // Made the first time the fridge's window shows it, see get_mini_icon()
	var/datum/weakref/sample // An item of the pile, to draw mini_icon from

/datum/fridge_pile/New(var/name, var/fridge, var/amount, var/obj/item/sample_item)
	src.name = name
	src.fridge = fridge
	src.amount = amount
	sample = makeweakref(sample_item)

// Drawing the icon can sleep (getFlatIconDeluxe() checks the tick), which a fridge filled in initialize() mustn't do
/datum/fridge_pile/proc/get_mini_icon()
	if(!mini_icon)
		var/obj/item/drawn = sample?.get()
		if(!drawn || drawn.loc != fridge) // Taken out since: any other item of the pile looks the same
			drawn = null
			for(var/obj/item/I in fridge)
				if(format_text(I.name) == name)
					drawn = I
					break
		if(drawn)
			mini_icon = costly_bicon(drawn)
	return mini_icon

/datum/fridge_pile/Destroy()
	fridge.piles -= src.name
	fridge = null
	..()

/datum/fridge_pile/proc/addAmount(var/amt)
	amount += amt

/datum/fridge_pile/proc/removeAmount(var/amt)
	amount -= amt
	if(amount <= 0)
		qdel(src)

/********************************************************************
**   Adding Stock Parts to VV so preconstructed shit has its candy **
********************************************************************/
/obj/machinery/smartfridge/initialize(mapload)
	. = ..()

	component_parts = newlist(
		/obj/item/weapon/circuitboard/smartfridge,
		/obj/item/weapon/stock_parts/manipulator,
		/obj/item/weapon/stock_parts/manipulator,
		/obj/item/weapon/stock_parts/matter_bin,
		/obj/item/weapon/stock_parts/matter_bin,
		/obj/item/weapon/stock_parts/matter_bin,
		/obj/item/weapon/stock_parts/matter_bin,
		/obj/item/weapon/stock_parts/scanning_module,
		/obj/item/weapon/stock_parts/console_screen,
		/obj/item/weapon/stock_parts/console_screen
	)

	RefreshParts()

	update_nearby_tiles()

/obj/machinery/smartfridge/Destroy()
	for(var/key in piles)
		qdel(piles[key])
	piles.Cut()

	update_nearby_tiles()

	..()

/obj/machinery/smartfridge/proc/accept_check(var/obj/item/O as obj, var/mob/user as mob)
	for(var/ac_type in accepted_types)
		if(istype(O, ac_type))
			return 1

/obj/machinery/smartfridge/thermal_energy_transfer()
	return -75 //slow

/obj/machinery/smartfridge/process()
	if(stat & (FORCEDISABLE|NOPOWER|BROKEN) || !anchored)
		return

	for(var/obj/item/I in contents)
		I.attempt_heating(src)

/obj/machinery/smartfridge/secure/medbay
	name = "\improper Secure Medicine Storage"
	desc = "A refrigerated storage unit for storing medicine and chemicals. Only medical staff are permitted to access it."
	icon_state = "medfridge"
	icon_on = "medfridge"
	icon_off = "medfridge-off"
	icon_broken = "medfridge-broken"
	icon_deny = "medfridge-deny"
	moody_state = "overlay_vending_medfridge"
	req_one_access = list(access_chemistry, access_medical)

	accepted_types = list(	/obj/item/weapon/reagent_containers/glass,
							/obj/item/weapon/storage/pill_bottle,
							/obj/item/weapon/reagent_containers/pill)

/obj/machinery/smartfridge/secure/medbay/initialize(mapload)
	. = ..()
	if(map.nameShort == "deff")
		icon = 'maps/defficiency/medbay.dmi'

	component_parts = newlist(
		/obj/item/weapon/circuitboard/smartfridge/medbay,
		/obj/item/weapon/stock_parts/manipulator,
		/obj/item/weapon/stock_parts/manipulator,
		/obj/item/weapon/stock_parts/matter_bin,
		/obj/item/weapon/stock_parts/matter_bin,
		/obj/item/weapon/stock_parts/matter_bin,
		/obj/item/weapon/stock_parts/matter_bin,
		/obj/item/weapon/stock_parts/scanning_module,
		/obj/item/weapon/stock_parts/console_screen,
		/obj/item/weapon/stock_parts/console_screen
	)

	RefreshParts()

/obj/machinery/smartfridge/chemistry
	name = "\improper Smart Chemical Storage"
	desc = "A refrigerated storage unit for medicine and chemical storage."
	icon_state = "smartfridge"
	icon_on = "smartfridge"
	icon_off = "smartfridge-off"
	icon_broken = "smartfridge-broken"
	icon_deny = null
	moody_state = "overlay_vending_smartfridge"

	accepted_types = list(	/obj/item/weapon/storage/pill_bottle,
							/obj/item/weapon/reagent_containers)

/obj/machinery/smartfridge/chemistry/initialize(mapload)
	. = ..()
	if(map.nameShort == "deff")
		icon = 'maps/defficiency/medbay.dmi'

	component_parts = newlist(
		/obj/item/weapon/circuitboard/smartfridge/chemistry,
		/obj/item/weapon/stock_parts/manipulator,
		/obj/item/weapon/stock_parts/manipulator,
		/obj/item/weapon/stock_parts/matter_bin,
		/obj/item/weapon/stock_parts/matter_bin,
		/obj/item/weapon/stock_parts/matter_bin,
		/obj/item/weapon/stock_parts/matter_bin,
		/obj/item/weapon/stock_parts/scanning_module,
		/obj/item/weapon/stock_parts/console_screen,
		/obj/item/weapon/stock_parts/console_screen
	)

	RefreshParts()

/obj/machinery/smartfridge/condiments/initialize(mapload)
	. = ..()

	for(var/i = 0 to 2)
		insert_item(new /obj/item/weapon/reagent_containers/food/condiment/honey(src))
		insert_item(new /obj/item/weapon/reagent_containers/food/condiment/hotsauce(src))
		insert_item(new /obj/item/weapon/reagent_containers/food/condiment/coldsauce(src))
		insert_item(new /obj/item/weapon/reagent_containers/food/condiment/ketchup(src))
		insert_item(new /obj/item/weapon/reagent_containers/food/condiment/gravy/gravybig(src))
		insert_item(new /obj/item/weapon/reagent_containers/food/condiment/cinnamon(src))
		insert_item(new /obj/item/weapon/reagent_containers/food/condiment/soysauce(src))
		insert_item(new /obj/item/weapon/reagent_containers/food/condiment/vinegar(src))
		insert_item(new /obj/item/weapon/reagent_containers/food/drinks/ice(src))
		insert_item(new /obj/item/weapon/reagent_containers/food/condiment/small/discount(src))

/obj/machinery/smartfridge/extract
	name = "\improper Slime Extract Storage"
	desc = "A refrigerated storage unit for slime extracts."
	icon_state = "slimefridge"
	icon_on = "slimefridge"
	icon_off = "slimefridge-off"
	icon_broken = "slimefridge-broken"
	icon_deny = null
	moody_state = "overlay_vending_slimefridge"

	accepted_types = list(
		/obj/item/slime_extract,
		/obj/item/weapon/slimepotion,
		/obj/item/weapon/slimepotion2,
		/obj/item/weapon/slimesteroid,
		/obj/item/weapon/slimesteroid2,
		/obj/item/weapon/slimenutrient,
		/obj/item/weapon/slimedupe,
		/obj/item/weapon/slimeres
	)

/obj/machinery/smartfridge/extract/initialize(mapload)
	. = ..()

	component_parts = newlist(
		/obj/item/weapon/circuitboard/smartfridge/extract,
		/obj/item/weapon/stock_parts/manipulator,
		/obj/item/weapon/stock_parts/manipulator,
		/obj/item/weapon/stock_parts/matter_bin,
		/obj/item/weapon/stock_parts/matter_bin,
		/obj/item/weapon/stock_parts/matter_bin,
		/obj/item/weapon/stock_parts/matter_bin,
		/obj/item/weapon/stock_parts/scanning_module,
		/obj/item/weapon/stock_parts/console_screen,
		/obj/item/weapon/stock_parts/console_screen
	)

	RefreshParts()

/obj/machinery/smartfridge/bloodbank
	name = "\improper Refrigerated Blood Bank"
	desc = "A refrigerated storage unit for blood packs."
	icon_state = "bloodbank"
	icon_on = "bloodbank"
	icon_off = "bloodbank-off"
	icon_broken = "bloodbank-broken"
	icon_deny = null
	moody_state = "overlay_vending_bloodbank"

	accepted_types = list(/obj/item/weapon/reagent_containers/blood)

/obj/machinery/smartfridge/bloodbank/initialize(mapload)
	. = ..()
	if(map.nameShort == "deff")
		icon = 'maps/defficiency/medbay.dmi'

	component_parts = newlist(
		/obj/item/weapon/circuitboard/smartfridge/bloodbank,
		/obj/item/weapon/stock_parts/manipulator,
		/obj/item/weapon/stock_parts/manipulator,
		/obj/item/weapon/stock_parts/matter_bin,
		/obj/item/weapon/stock_parts/matter_bin,
		/obj/item/weapon/stock_parts/matter_bin,
		/obj/item/weapon/stock_parts/matter_bin,
		/obj/item/weapon/stock_parts/scanning_module,
		/obj/item/weapon/stock_parts/console_screen,
		/obj/item/weapon/stock_parts/console_screen
	)

	RefreshParts()

//Separate subtype for mapping so that all newly constructed blood banks don't get filled with blood packs
/obj/machinery/smartfridge/bloodbank/filled/initialize()
	. = ..()
	for(var/i = 0 to 2)
		insert_item(new /obj/item/weapon/reagent_containers/blood/APlus(src))
		insert_item(new /obj/item/weapon/reagent_containers/blood/AMinus(src))
		insert_item(new /obj/item/weapon/reagent_containers/blood/BPlus(src))
		insert_item(new /obj/item/weapon/reagent_containers/blood/BMinus(src))
		insert_item(new /obj/item/weapon/reagent_containers/blood/OPlus(src))
		insert_item(new /obj/item/weapon/reagent_containers/blood/OMinus(src))
	for(var/i = 0 to 5)
		insert_item(new /obj/item/weapon/reagent_containers/blood/empty(src))

/obj/machinery/smartfridge/mini
	name = "\improper Minifridge"
	desc = "A refrigerated storage unit for just about anything, with limited space."
	icon = 'icons/obj/kitchen.dmi'
	icon_state = "minifridge"
	icon_on = "minifridge"
	icon_off = "minifridge-off"
	icon_broken = "minifridge-broken"
	icon_deny = null
	moody_state = "overlay_vending_minifridge"
	opacity = 0
	pass_flags = PASSTABLE | PASSMACHINE
	max_contained_allowed = 11 //the silent minifridge standard, 5 pizzas and 7 drinks

	accepted_types = list(	/obj/item/weapon/reagent_containers,
							/obj/item/weapon/grown,
							/obj/item/seeds,
							/obj/item/weapon/storage/pill_bottle,)

/obj/machinery/smartfridge/mini/initialize(mapload)
	. = ..()
	if(map.nameShort == "deff")
		icon_state = "minifridge_black"
		icon_on = "minifridge_black"
		icon_off = "minifridge_black-off"
		icon_broken = "minifridge_black-broken"

	component_parts = newlist(
		/obj/item/weapon/circuitboard/small/minifridge,
		/obj/item/weapon/stock_parts/manipulator,
		/obj/item/weapon/stock_parts/matter_bin,
		/obj/item/weapon/stock_parts/matter_bin,
		/obj/item/weapon/stock_parts/scanning_module,
		/obj/item/weapon/stock_parts/console_screen,
	)

	RefreshParts()

/obj/machinery/smartfridge/mini/attackby(obj/item/W, mob/user)
	if (istype(W, /obj/item/toy/crayon/black) && icon_on == "minifridge")
		user.visible_message("<span class='notice'>[user] starts coloring the case of \the [src].</span>", \
							"<span class='notice'>You start coloring the case of \the [src].</span>")
		if(do_after(user,src,3 SECONDS))
			user.visible_message("<span class='notice'>[user] finishes coloring \the [src].</span>", \
							"<span class='notice'>You finish coloring \the [src].</span>")
			icon_state = "minifridge_black"
			icon_on = "minifridge_black"
			icon_off = "minifridge_black-off"
			icon_broken = "minifridge_black-broken"
			update_icon()
		return
	if (istype(W, /obj/item/weapon/soap) && icon_on != "minifridge")
		user.visible_message("<span class='notice'>[user] starts cleaning the color off of the case of \the [src].</span>", \
							"<span class='notice'>You start cleaning the color off of the case of \the [src].</span>")
		if(do_after(user,src,3 SECONDS))
			user.visible_message("<span class='notice'>[user] finishes cleaning \the [src].</span>", \
							"<span class='notice'>You finish cleaning \the [src].</span>")
			var/obj/item/weapon/soap/used_soap = W
			used_soap.on_successful_use(user)
			icon_state = "minifridge"
			icon_on = "minifridge"
			icon_off = "minifridge-off"
			icon_broken = "minifridge-broken"
			update_icon()
		return
	. = ..()

//Default wrench time is standard for a minifridge, no 10 SECONDS wait needed!
/obj/machinery/smartfridge/mini/wrenchAnchor(var/mob/user, var/obj/item/I, var/time_to_wrench = 3 SECONDS)
	. = ..()

/obj/machinery/smartfridge/mini/table_shift()
	pixel_x = -3
	pixel_y = 6

/obj/machinery/smartfridge/mini/table_unshift()
	pixel_x = 0
	pixel_y = 0

/*******************
*   Item Adding
********************/



// Returns TRUE on success
/obj/machinery/smartfridge/proc/try_insert_item(var/obj/item/O, var/mob/user)
	if(!allowed(user) && !emagged)
		to_chat(user, "<span class='warning'>[bicon(src)] Access denied.</span>")
		flick(icon_deny,src)
		return FALSE
	if(max_contained_allowed && cached_total >= max_contained_allowed)
		to_chat(user, "<span class='warning'>[bicon(src)] \The [src] is full.</span>")
		return FALSE
	if(accept_check(O))
		if(max_contained_allowed && (cached_total+O.w_class) > max_contained_allowed)
			to_chat(user, "<span class='warning'>[bicon(src)] \The [O] is too large to fit, make some space.</span>")
			return FALSE
		if(!user.drop_item(O, src))
			return FALSE
		insert_item(O)
		cached_total += O.w_class
		user.visible_message(	"<span class='notice'>[user] has added \the [O] to \the [src].", \
								"<span class='notice'>You add \the [O] to \the [src].")
		updateUsrDialog()
		return TRUE
	else
		return dump_bag(O, user)

/obj/machinery/smartfridge/proc/insert_item(var/obj/item/O)
	var/formatted_name = format_text(O.name)
	var/datum/fridge_pile/thisPile = piles[formatted_name]
	if(istype(thisPile))
		thisPile.addAmount(1)
	else
		piles[formatted_name] = new/datum/fridge_pile(formatted_name, src, 1, O)


/obj/machinery/smartfridge/proc/dump_bag(var/obj/item/weapon/storage/bag/B, var/mob/user)
	if(!istype(B))
		return FALSE
	if(!allowed(user) && !emagged)
		to_chat(user, "<span class='warning'>[bicon(src)] Access denied.</span>")
		flick(icon_deny,src)
		return FALSE
	var/objects_loaded = 0
	for(var/obj/G in B.contents)
		if(!accept_check(G))
			continue
		if(max_contained_allowed)
			if(cached_total >= max_contained_allowed)
				to_chat(user, "<span class='warning'>[bicon(src)] \The [src] is now full.</span>")
				break
			if((cached_total+G.w_class) > max_contained_allowed)
				continue
		if(!B.remove_from_storage(G, src))
			continue
		insert_item(G)
		cached_total += G.w_class
		objects_loaded++
	if(objects_loaded)
		user.visible_message("<span class='notice'>[user] loads \the [src] with \the [B].</span>", \
							"<span class='notice'>You load \the [src] with \the [B].</span>")
		if(B.contents.len > 0)
			to_chat(user, "<span class='notice'>Some items are refused.</span>")
	updateUsrDialog()
	return TRUE

//Unwrenching a SmartFridge is especially longer to make it much easier to intervene
/obj/machinery/smartfridge/wrenchAnchor(var/mob/user, var/obj/item/I, var/time_to_wrench = 10 SECONDS)

	. = ..()
	if(.)
		update_nearby_tiles()

/obj/machinery/smartfridge/conveyor_act(var/atom/movable/AM, var/obj/machinery/conveyor/CB)
	if((stat & (FORCEDISABLE|NOPOWER)) || (contents.len >= MAX_N_OF_ITEMS))
		return FALSE
	if(accept_check(AM))
		piles = sortList(piles)
		AM.forceMove(src)
		insert_item(AM)
		return TRUE
	else if(istype(AM,/obj/item/weapon/storage/bag))
		var/obj/item/weapon/storage/bag/B = AM
		var/objects_loaded = 0
		for(var/obj/G in B.contents)
			if(!accept_check(G))
				continue
			if(!B.remove_from_storage(G, src))
				continue
			insert_item(G)
			objects_loaded++
		if(objects_loaded)
			return TRUE
	return FALSE

/obj/machinery/smartfridge/attackby(var/obj/item/O as obj, var/mob/user as mob, params)
	if(..())
		return 1
	if(stat & BROKEN)
		to_chat(user, "<span class='notice'>\The [src] cannot accept items while it remains broken.</span>")
		return 1
	if(stat & (FORCEDISABLE|NOPOWER))
		to_chat(user, "<span class='notice'>\The [src] is unpowered and useless.</span>")
		return 1
	if(contents.len >= MAX_N_OF_ITEMS)
		to_chat(user, "<span class='notice'>\The [src] is full.</span>")
		return 1
	if(try_insert_item(O, user))
		piles = sortList(piles)
		return 1
	else if(istype(O, /obj/item/weapon/paper) && user.drop_item(O, src.loc))
		if(O.loc == src.loc && params)
			O.setPixelOffsetsFromParams(params)
			O.layer = MACHINERY_LAYER + 0.1 //so it layers below the pills we'll be ejecting from the fridge. resets when picked up - i guess someone COULD drag the paper away but I'm not about to lose sleep over that
			to_chat(user, "<span class='notice'>You hang \the [O.name] on the fridge.</span>")
	else
		to_chat(user, "<span class='notice'>\The [src] smartly refuses [O].</span>")
		return 1
	updateUsrDialog()
	return 1

/obj/machinery/smartfridge/attack_paw(mob/user as mob)
	return src.attack_hand(user)

/obj/machinery/smartfridge/attack_hand(mob/user as mob)
	user.set_machine(src)
	interact(user)

/obj/machinery/smartfridge/emag_act(mob/user)
	spark(src)
	emagged = !emagged
	if(emagged)
		to_chat(user, "<span class='warning'>You disable the security protocols.</span>")
	else
		to_chat(user, "<span class='warning'>You restore the security protocols.</span>")

/*******************
*   SmartFridge Menu
********************/

/obj/machinery/smartfridge/interact(mob/user as mob)
	if(stat & (BROKEN|FORCEDISABLE|NOPOWER))
		return

	var/dat = list()

	if(contents.len == 0)
		dat += "<font color = 'red'><TT>No product loaded!</TT></font>"
	else
		var/imagedesc
		switch(display_miniicons)
			if(MINIICONS_ON)
				imagedesc = "On"
			if(MINIICONS_UNCROPPED)
				imagedesc = "Uncropped"
			if(MINIICONS_OFF)
				imagedesc = "Off"
		dat += "<span class='imageToggleButton'><TT>Images: <a href='byond://?src=\ref[src];display_miniicons=1;'>[imagedesc]</A></TT></span>"
		var/fullness = round(100*contents.len / MAX_N_OF_ITEMS,1)
		if(max_contained_allowed)
			fullness = max(fullness, round(100*cached_total/max_contained_allowed,1))
		dat += "<TT><b>Select an item:</b> ([fullness]% full)</TT>"

		var/list/shelves[MAX_SHELVES]
		for(var/i = 1 to MAX_SHELVES)
			shelves[i] = list()

		for(var/key in piles)
			var/datum/fridge_pile/P = piles[key]
			shelves[P.shelf] += P

		var/shelfcounter = 1
		for(var/list/shelf in shelves)
			var/pilecounter = 1

			if(shelfcounter != 1)
				dat += "<hr>"
			dat += "<table>"

			for(var/datum/fridge_pile/P in shelf)
				var/escaped_name = url_encode(P.name) //This is necessary to contain special characters in Topic() links, otherwise, BYOND sees "Dex+" and drops the +.
				var/color = pilecounter % 2 == 0 ? "#e6e6e6" : "#f2f2f2"
				dat += "<tr style='background-color:[color]'>"
				if(display_miniicons)
					dat += "<td class='fridgeIcon [display_miniicons == MINIICONS_UNCROPPED ? "" : "cropped"]'>[P.get_mini_icon()]</td>"
				dat += "<td class='pileName'><TT>"
				dat += "<FONT color = 'blue'><B>[sanitize(P.name)]</B>: [P.amount] </font>"
				dat += "<a href='byond://?src=\ref[src];pile=[escaped_name];amount=1'>Vend</A> "
				if(P.amount > 5)
					dat += "(<a href='byond://?src=\ref[src];pile=[escaped_name];amount=5'>x5</A>)"
					if(P.amount > 10)
						dat += "(<a href='byond://?src=\ref[src];pile=[escaped_name];amount=10'>x10</A>)"
						if(P.amount > 25)
							dat += "(<a href='byond://?src=\ref[src];pile=[escaped_name];amount=25'>x25</A>)"
				if(P.amount > 1)
					dat += "(<a href='?src=\ref[src];pile=[escaped_name];amount=[P.amount]'>All</A>)"
				dat += "</TT></td>"

				dat += "<td class='shelfButton'><TT>"
				dat += P.shelf > 1 ? "<a href='?src=\ref[src];pile=[escaped_name];shelf=up'>&#8743;</A>" : "&nbsp"
				dat += P.shelf < MAX_SHELVES ? "<a href='?src=\ref[src];pile=[escaped_name];shelf=down'>&#8744;</A>" : "&nbsp"
				dat += "</TT></td>"

				dat += "</tr>"
				pilecounter++

			dat += "</table>"
			shelfcounter++

	dat = jointext(dat,"") //Optimize BYOND's shittiness by making "dat" actually a list of strings and join it all together afterwards! Yes, I'm serious, this is actually a big deal

	var/datum/browser/clean/popup = new(user, "smartfridge", "[src] Supplies", 450, 500)
	popup.add_stylesheet("common", 'html/browser/smartfridge.css') //Completely fucking nuke common.css, because clean.css doesn't clean shit.
	popup.set_content(dat)
	popup.open()

/obj/machinery/smartfridge/Topic(href, href_list)
	. = ..()
	if(stat & BROKEN)
		to_chat(usr, "<span class='warning'>\The [src] has broken down and must be re-assembled.</span>")
		return 1
	if(stat & (NOPOWER|FORCEDISABLE))
		to_chat(usr, "<span class='warning'>\The [src] doesn't respond as it is unpowered.</span>")
		return 1

	if(.)
		return 1

	if(href_list["close"])
		if(usr.machine == src)
			usr.unset_machine()
		return 1

	if(!allowed(usr) && !emagged) //this explicitly means all topic() options below this line require access
		to_chat(usr, "<span class='warning'>[bicon(src)] Access denied.</span>")
		flick(icon_deny,src)
		return

	usr.set_machine(src)

	var/formatted_name = format_text(href_list["pile"])
	if(href_list["amount"])
		var/amount = text2num(href_list["amount"])
		var/datum/fridge_pile/thisPile = piles[formatted_name]
		if(!istype(thisPile)) // Sanity check, there are probably ways to press the button when it shouldn't be possible.
			return
		amount = clamp(round(amount), 1, thisPile.amount)

		thisPile.removeAmount(amount)

		var/i = amount
		for(var/obj/O in contents)
			if(format_text(O.name) == formatted_name)
				O.forceMove(src.loc)
				cached_total -= O.w_class
				i--
				if(i <= 0)
					break

	else if(href_list["shelf"])
		var/datum/fridge_pile/thisPile = piles[formatted_name]
		if(href_list["shelf"] == "up" && thisPile.shelf > 1)
			thisPile.shelf -= 1
		else if(href_list["shelf"] == "down" && thisPile.shelf < MAX_SHELVES)
			thisPile.shelf += 1

	else if(href_list["display_miniicons"])
		switch(display_miniicons)
			if(MINIICONS_ON)
				display_miniicons = MINIICONS_UNCROPPED
			if(MINIICONS_UNCROPPED)
				display_miniicons = MINIICONS_OFF
			if(MINIICONS_OFF)
				display_miniicons = MINIICONS_ON

	src.updateUsrDialog()

/obj/machinery/smartfridge/Cross(atom/movable/mover, turf/target, height=1.5, air_group = 0)
	if(!istype(mover))
		return !anchored
	return ..()

/obj/machinery/smartfridge/get_heat_conductivity()
	return HEAT_CONDUCTIVITY_REFRIGERATOR

#undef MAX_SHELVES
#undef MINIICONS_ON
#undef MINIICONS_OFF
#undef MINIICONS_UNCROPPED
