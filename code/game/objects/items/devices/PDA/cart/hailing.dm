// Hail Alerts: tells a PDA's owner when another ship hails their ship (code/game/machinery/hailing.dm).
// It only alerts. Hails are answered at the bridge's hailing console, never from the PDA.
//
// A cartridge follows the ship it was made aboard, so a spare mapped onto a shuttle follows that shuttle. One made
// anywhere else follows default_hail_shuttle(). Swiping a PDA at a hailing console moves it to that console's ship.

/obj/item/weapon/cartridge
	/// The ship whose hails this cartridge's Hail Alerts report. Read it with get_hail_shuttle().
	var/datum/shuttle/hail_shuttle
	/// Where a cartridge with Hail Alerts was made
	var/area/hail_area

/obj/item/weapon/cartridge/proc/has_hail_alerts()
	return locate(/datum/pda_app/cart/hail_alerts) in applications

/// Called once the cartridge's apps exist
/obj/item/weapon/cartridge/proc/setup_hail_alerts()
	if(!has_hail_alerts())
		return
	hail_area = get_area(src)
	hail_cartridges += src

/obj/item/weapon/cartridge/proc/get_hail_shuttle()
	if(!hail_shuttle)
		hail_shuttle = hail_shuttle_for_area(hail_area) || default_hail_shuttle()
	return hail_shuttle

/// The ship a cartridge follows when it wasn't made aboard one
/obj/item/weapon/cartridge/proc/default_hail_shuttle()
	return null

/obj/item/weapon/cartridge/captain/hailing
	name = "\improper Value-PAK Bridge Cartridge"
	desc = "Now with 200% more value, and Hail Alerts for your ship."

/obj/item/weapon/cartridge/captain/hailing/initialize(mapload)
	starting_apps += /datum/pda_app/cart/hail_alerts
	. = ..()

/obj/item/weapon/cartridge/captain/hailing/default_hail_shuttle()
	return map.ship_shuttle

/obj/item/weapon/cartridge/trader/default_hail_shuttle()
	return trade_shuttle

/// Hail Alerts alone, for a ship whose pilot has no cartridge of their own
/obj/item/weapon/cartridge/hailing
	name = "\improper Hail Pager Cartridge"
	desc = "Alerts you when another ship hails yours."
	icon_state = "cart-c"
	starting_apps = list(/datum/pda_app/cart/hail_alerts)

/datum/pda_app/cart/hail_alerts
	name = "Hail Alerts"
	desc = "Alerts you when another ship hails yours. Answer at the hailing console."
	category = "Utilities"
	icon = "pda_bell"

/datum/pda_app/cart/hail_alerts/get_dat(mob/user)
	var/dat = "<h4><span class='pda_icon pda_bell'></span> Hail Alerts</h4>"
	var/datum/shuttle/S = cart_device?.get_hail_shuttle()
	if(!S)
		return dat + "No ship. Swipe this PDA at a hailing console to link it."
	dat += "Ship: [hail_ship_name(S)]<BR>"
	var/datum/hail/H = hail_for_ship(S)
	if(!H)
		dat += "No hail."
	else if(H.state == HAIL_CONNECTED)
		dat += "On a hail with the [hail_ship_name(H.caller_ship == S ? H.target_ship : H.caller_ship)]."
	else if(H.caller_ship == S)
		dat += "Hailing the [hail_ship_name(H.target_ship)]."
	else
		dat += "<B>Incoming hail from the [hail_ship_name(H.caller_ship)].</B>"
	var/list/missed = list()
	for(var/obj/machinery/computer/hailing/C in hailing_consoles)
		if(C.get_ship() == S)
			missed += C.missed_hails
	if(missed.len)
		dat += "<BR><BR>Missed:<BR>"
		for(var/list/entry in missed)
			dat += "[entry["time"]] [entry["ship"]]<BR>"
	return dat
