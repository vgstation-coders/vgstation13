
var/global/list/synth_designs = list(
list("category" = "resources", "name" = "sulfuric acid bottle", "path" = /obj/item/weapon/reagent_containers/glass/bottle/sacid, "cost" = 100),
list("category" = "resources", "name" = "20 iron", "path" = /obj/item/stack/sheet/metal/bigstack, "cost" = 100),
list("category" = "resources", "name" = "20 glass", "path" = /obj/item/stack/sheet/glass/glass/bigstack, "cost" = 100),
list("category" = "resources", "name" = "20 plasteel", "path" = /obj/item/stack/sheet/plasteel/bigstack, "cost" = 100),
list("category" = "resources", "name" = "20 plasmaglass", "path" = /obj/item/stack/sheet/glass/plasmaglass/bigstack, "cost" = 100),
list("category" = "resources", "name" = "20 wood", "path" = /obj/item/stack/sheet/wood/bigstack, "cost" = 100),
list("category" = "resources", "name" = "20 plastic", "path" = /obj/item/stack/sheet/mineral/plastic/bigstack, "cost" = 200),
list("category" = "resources", "name" = "aluminum foam grenade", "path" = /obj/item/weapon/grenade/chem_grenade/metalfoam, "cost" = 100),
list("category" = "resources", "name" = "iron foam grenade", "path" = /obj/item/weapon/grenade/chem_grenade/ironfoam, "cost" = 100),
list("category" = "resources", "name" = "camera assembly", "path" = /obj/item/weapon/camera_assembly, "cost" = 100),


list("category" = "tools", "name" = "socket wrench", "path" = /obj/item/tool/wrench/socket, "cost" = 1000), //One gigawatt
list("category" = "tools", "name" = "foam extinguisher", "path" = /obj/item/weapon/extinguisher/foam, "cost" = 1000),
list("category" = "tools", "name" = "empty O2 tank", "path" = /obj/item/weapon/tank/oxygen/empty, "cost" = 1000),
list("category" = "tools", "name" = "empty plasma tank", "path" = /obj/item/weapon/tank/plasma/empty, "cost" = 1000),
list("category" = "tools", "name" = "flare gun ammunition", "path" =/obj/item/ammo_storage/box/flare, cost = 700),
list("category" = "tools", "name" = "flare gun", "path" =/obj/item/weapon/gun/projectile/flare, cost = 2000),

list("category" = "machinery", "name" = "air pump", "path" = /obj/machinery/portable_atmospherics/pump, "cost" = 500),
list("category" = "machinery", "name" = "portable scrubber", "path" = /obj/machinery/portable_atmospherics/scrubber, "cost" = 500),
list("category" = "machinery", "name" = "space heater", "path" = /obj/machinery/space_heater, "cost" = 500),
list("category" = "machinery", "name" = "air conditioner", "path" = /obj/machinery/space_heater/air_conditioner, "cost" = 500),
list("category" = "machinery", "name" = "cart", "path" = /obj/machinery/cart/cargo, "cost" = 200),
list("category" = "machinery", "name" = "tractor", "path" = /obj/structure/bed/chair/vehicle/tractor, "cost" = 2000),
list("category" = "machinery", "name" = "rad collector", "path" = /obj/machinery/power/rad_collector, "cost" = 1000),
list("category" = "machinery", "name" = "emitter", "path" = /obj/machinery/power/emitter, "cost" = 1000),
list("category" = "machinery", "name" = "prism", "path" = /obj/machinery/prism, "cost" = 2000),
list("category" = "machinery", "name" = "MSGS", "path" = /obj/machinery/atmospherics/binary/msgs/unanchored, "cost" = 2000),
)

/obj/machinery/power/antiquesynth
	name = "antique matter synthesizer"
	desc = "An ancient piece of salvaged tech from a period before matter synthesizers were small enough to be moved around. This one is designed with industrial purposes in mind and consumes huge amounts of power."

	icon = 'icons/obj/xenoarchaeology.dmi'
	icon_state = "scanner_0old"

	use_power = MACHINE_POWER_USE_IDLE
	power_priority = POWER_PRIORITY_EXCESS
	is_priority_locked = TRUE
	monitoring_enabled = TRUE
	density = 1
	anchored = 0
	machine_flags = WRENCHMOVE | FIXED2WORK | EMAGGABLE
	req_access = list()


	var/consumption = 0 //How much are we set to draw off the net? Clamped between 0 and 2 GIGAWATT (2,000,000,000 Watts)
	var/old_consumption = 0 //How much did we request the previous tick?
	var/on = 0
	var/max_charge = 2*GIGAWATT
	var/charge = 0 //How much we've stored. Also capped at 2 GIGAWATT.
	var/charged_last_tick = FALSE
	var/category = "resources" //which list to display
	var/list/categories = list(list("category" = "resources"), list("category" = "tools"), list("category" = "machinery")) //Yes it is necessary to write the list like this
	ui_while_inoperable = TRUE //Screen displays unpowered state and internal charge buffer

/obj/machinery/power/antiquesynth/proc/toggle_power()
	on = !on
	if(!get_powernet())
		on = FALSE
		visible_message("<span class='warning'>\The [src] buzzes and shuts off.</span>")
	update_icon()

/obj/machinery/power/antiquesynth/get_monitor_status()
	if (!(monitoring_enabled && on))
		return null

	var/list/template = get_monitor_status_template()
	template["demand"] = consumption
	template["isbattery"] = TRUE
	template["charge"] = round(100 * charge/max_charge)
	if (charged_last_tick)
		template["charging"] = MONITOR_STATUS_BATTERY_CHARGING
	return list("\ref[src]" = template)

/obj/machinery/power/antiquesynth/update_icon()
	return
	//Maybe I'll add more?

/obj/machinery/power/antiquesynth/process()
	if(!on)
		return
	if(!anchored || !get_powernet())
		toggle_power()
		return
	if(charge >= max_charge)
		charge = min(charge, max_charge)
		return //We can't get more charged than this!

	if(get_satisfaction() == 1.0)
		charged_last_tick = TRUE
		charge += old_consumption
		SStgui.update_uis(src)
	else if (charged_last_tick != FALSE)
		charged_last_tick = FALSE
		SStgui.update_uis(src)
	old_consumption = consumption
	add_load(old_consumption)

/obj/machinery/power/antiquesynth/attack_ai(mob/user)
	if(isAdminGhost(user))
		attack_hand(user)
	else
		to_chat(user, "<span class='warning'>You aren't equipped to interface with technology this old!</span>")

/obj/machinery/power/antiquesynth/attack_hand(mob/user)
	return tgui_interact(user)

/obj/machinery/power/antiquesynth/tgui_interact(mob/user, datum/tgui/ui)
	if (gcDestroyed || !get_turf(src) || !anchored)
		if(ui)
			ui.close()
		else
			SStgui.close_user_uis(user, src)
		return
	ui = SStgui.try_update_ui(user, src, ui)
	if (!ui)
		ui = new(user, src, "AntiqueSynth", "Antique Matter Synthesizer")
		ui.open()

/obj/machinery/power/antiquesynth/ui_data(mob/user)
	var/list/data = list()
	data["name"] = name
	data["powered"] = !(stat & NOPOWER)
	data["charge"] = charge/MEGAWATT
	data["charging"] = charged_last_tick
	data["consumption"] = round(consumption/MEGAWATT,0.1)
	data["active"] = on
	data["synthList"] = synth_designs
	data["selectedCategory"] = category
	data["categories"] = categories
	return data

/obj/machinery/power/antiquesynth/ui_act(action, list/params, datum/tgui/ui, datum/ui_state/state)
	. = ..()
	if(.)
		return
	if(stat & (BROKEN|FORCEDISABLE))
		return TRUE
	if(usr.incapacitated() || (!Adjacent(usr)&&!isAdminGhost(usr)) || !usr.dexterity_check())
		return TRUE
	if(!allowed(usr) && !emagged)
		to_chat(usr,"<span class='warning'>Access denied.</span>")
		return TRUE
	if(issilicon(usr))
		to_chat(usr,"<span class='warning'>You are not compatible with this device.</span>")
		return TRUE

	if(action == "toggle")
		toggle_power()
		update_icon()
		return TRUE

	if(action == "set_draw")
		var/draw = tgui_input_number(usr, "Megajoules to draw per tick", "1MW = 1000kW = 1000000W", consumption/MEGAWATT, max_charge/MEGAWATT, 0, round_value = FALSE)
		if(isnull(draw))
			return TRUE
		consumption = round(clamp(draw*MEGAWATT, 0, max_charge))
		update_icon()
		return TRUE

	if(action == "synth")
		locate_data(params["synth"])
		update_icon()
		return TRUE

	if(action == "category")
		category = params["category"]
		update_icon()
		return TRUE

	add_fingerprint(usr)
	return TRUE

/obj/machinery/power/antiquesynth/proc/locate_data(var/name)
	for(var/element in synth_designs)
		if(element["name"] == name)
			synth(element["path"],element["cost"])
			return //Exit

/obj/machinery/power/antiquesynth/proc/synth(var/obj/O,var/cost)
	if(charge >= cost*MEGAWATT)
		charge = max(0, charge - cost*MEGAWATT)
		SStgui.update_uis(src)
		new O(get_turf(src))
	else
		playsound(src, 'sound/machines/buzz-sigh.ogg', 50, 0)
	spark(src, 8, FALSE)


/obj/machinery/power/antiquesynth/wrenchAnchor(var/mob/user, var/obj/item/I)
	if(!..())
		return
	if(anchored)
		connect_to_network()
	else
		disconnect_from_network()
	power_change()
	update_icon()
