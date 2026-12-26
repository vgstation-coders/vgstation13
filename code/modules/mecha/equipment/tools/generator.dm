// Mecha equipment: plasma and nuclear generators (split out of tools.dm).

/obj/item/mecha_parts/mecha_equipment/generator
	name = "\improper Plasma Converter Module"
	desc = "Generates power using solid plasma as fuel. Pollutes the environment."
	icon_state = "tesla"
	origin_tech = Tc_PLASMATECH + "=2;" + Tc_POWERSTORAGE + "=2;" + Tc_ENGINEERING + "=1"
	equip_cooldown = 10
	energy_drain = 0
	range = MELEE
	active = FALSE
	toggleable = TRUE
	var/datum/global_iterator/pr_mech_generator
	var/coeff = 100
	var/obj/item/stack/sheet/fuel
	var/max_fuel = 150000
	var/fuel_per_cycle_idle = 100
	var/fuel_per_cycle_active = 500
	var/power_per_cycle = 20
	reliability = 1000

/obj/item/mecha_parts/mecha_equipment/generator/initialize(mapload)
	. = ..()
	init()
	return

/obj/item/mecha_parts/mecha_equipment/generator/Destroy()
	QDEL_NULL(pr_mech_generator)
	..()

/obj/item/mecha_parts/mecha_equipment/generator/proc/init()
	fuel = new /obj/item/stack/sheet/mineral/plasma(src)
	fuel.amount = 0
	pr_mech_generator = new /datum/global_iterator/mecha_generator(list(src),0)
	pr_mech_generator.set_delay(equip_cooldown)
	return

/obj/item/mecha_parts/mecha_equipment/generator/detach()
	pr_mech_generator.stop()
	set_active(FALSE)
	..()
	return

/obj/item/mecha_parts/mecha_equipment/generator/alt_action()
	set_active(pr_mech_generator.toggle())
	if(active)
		log_message("Activated.")
	else
		log_message("Deactivated.")

/obj/item/mecha_parts/mecha_equipment/generator/Topic(href, href_list)
	if(..())
		return TRUE
	if(href_list["toggle"])
		set_active(pr_mech_generator.toggle())
		if(active)
			log_message("Activated.")
		else
			log_message("Deactivated.")
	return

/obj/item/mecha_parts/mecha_equipment/generator/emp_act()
	if(active)
		pr_mech_generator.stop()
		set_active(FALSE)
		log_message("Disabled.")
		to_chat(chassis.occupant, "<span class='warning'>Generator shut down.</span>")

/obj/item/mecha_parts/mecha_equipment/generator/get_equip_info()
	var/output = ..()
	if(output)
		return "[output] \[[fuel]: [round(fuel.amount*fuel.perunit,0.1)] cm<sup>3</sup>\] - <a href='?src=\ref[src];toggle=1'>[active?"Dea":"A"]ctivate</a>"
	return

/obj/item/mecha_parts/mecha_equipment/generator/get_tgui_controls()
	return list(
		"readouts" = list(
			tgui_readout("Fuel", "[round(fuel.amount*fuel.perunit,0.1)] cm³", fuel.amount <= 0),
		),
	)

/obj/item/mecha_parts/mecha_equipment/generator/action(target)
	if(chassis)
		var/result = load_fuel(target)
		var/message
		if(isnull(result))
			message = "<span class='red'>[fuel] traces in target minimal. [target] cannot be used as fuel.</span>"
		else if(!result)
			message = "Unit is full."
		else
			message = "[result] unit\s of [fuel] successfully loaded."
			send_byjax(chassis.occupant,"exosuit.browser","\ref[src]",src.get_equip_info())
		occupant_message(message)
	return

/obj/item/mecha_parts/mecha_equipment/generator/proc/load_fuel(var/obj/item/stack/sheet/P)
	if(P.type == fuel.type && P.amount)
		var/to_load = max(max_fuel - fuel.amount*fuel.perunit,0)
		if(to_load)
			var/units = min(max(round(to_load / P.perunit),1),P.amount)
			if(units)
				fuel.amount += units
				P.use(units)
				return units
		else
			return 0
	return

/obj/item/mecha_parts/mecha_equipment/generator/attackby(weapon,mob/user)
	var/result = load_fuel(weapon)
	if(isnull(result))
		user.visible_message("[user] tries to shove [weapon] into [src]. What a dumb-ass.","<span class='red'>[fuel] traces minimal. [weapon] cannot be used as fuel.</span>")
	else if(!result)
		to_chat(user, "Unit is full.")
	else
		user.visible_message("[user] loads [src] with [fuel].","[result] unit\s of [fuel] successfully loaded.")
	return

/obj/item/mecha_parts/mecha_equipment/generator/critfail()
	..()
	var/turf/simulated/T = get_turf(src)
	if(!T)
		return
	var/datum/gas_mixture/GM = new
	if(prob(10))
		GM.temperature = 1500+T0C //should be enough to start a fire
		GM.adjust_gas(GAS_PLASMA, 100)
		T.visible_message("The [src] suddenly disgorges a cloud of heated plasma.")
		qdel(src)
	else
		GM.temperature = istype(T) ? T.air.temperature : T20C
		GM.adjust_gas(GAS_PLASMA, 5)
		T.visible_message("The [src] suddenly disgorges a cloud of plasma.")
	T.assume_air(GM)
	return

/datum/global_iterator/mecha_generator/process(var/obj/item/mecha_parts/mecha_equipment/generator/EG)
	if(!EG.chassis)
		stop()
		EG.set_active(FALSE)
		return 0
	if(EG.fuel.amount<=0)
		stop()
		EG.log_message("Deactivated - no fuel.")
		EG.set_active(FALSE)
		return 0
	if(!prob(EG.reliability)) //reliability is the chance to work correctly, so a failed roll is the critfail
		critfail_shutdown(EG)
		return 0
	var/cur_charge = EG.chassis.get_charge()
	if(isnull(cur_charge))
		EG.set_active(FALSE)
		EG.occupant_message("No powercell detected.")
		EG.log_message("Deactivated.")
		stop()
		return 0
	var/use_fuel = EG.fuel_per_cycle_idle
	if(cur_charge<EG.chassis.cell.maxcharge)
		use_fuel = EG.fuel_per_cycle_active
		EG.chassis.give_power(EG.power_per_cycle)
	EG.fuel.amount -= min(use_fuel/EG.fuel.perunit,EG.fuel.amount)
	EG.update_equip_info()
	return 1

/datum/global_iterator/mecha_generator/proc/critfail_shutdown(var/obj/item/mecha_parts/mecha_equipment/generator/EG)
	EG.set_active(FALSE) //before critfail(), which can qdel the generator
	stop()
	EG.critfail()

/obj/item/mecha_parts/mecha_equipment/generator/nuclear
	name = "\improper ExoNuclear Reactor"
	desc = "Generates power using uranium. Pollutes the environment."
	icon_state = "tesla"
	origin_tech = Tc_POWERSTORAGE + "=3;" + Tc_ENGINEERING + "=3"
	max_fuel = 50000
	fuel_per_cycle_idle = 10
	fuel_per_cycle_active = 30
	power_per_cycle = 50
	var/rad_per_cycle = 0.3
	reliability = 1000

/obj/item/mecha_parts/mecha_equipment/generator/nuclear/init()
	fuel = new /obj/item/stack/sheet/mineral/uranium(src)
	fuel.amount = 0
	pr_mech_generator = new /datum/global_iterator/mecha_generator/nuclear(list(src),0)
	pr_mech_generator.set_delay(equip_cooldown)
	return

/obj/item/mecha_parts/mecha_equipment/generator/nuclear/critfail()
	return

/datum/global_iterator/mecha_generator/nuclear/process(var/obj/item/mecha_parts/mecha_equipment/generator/nuclear/EG)
	if(..())
		for(var/mob/living/carbon/M in view(EG.chassis))
			M.apply_radiation(EG.rad_per_cycle*3, RAD_EXTERNAL)
	return 1

/spell/mech/generator
	name = "\improper Plasma Converter Module"
	desc = "Generates power using solid plasma as fuel. Pollutes the environment."

/spell/mech/generator/nuclear
	name = "\improper ExoNuclear Reactor"
	desc = "Generates power using uranium. Pollutes the environment."

/spell/mech/generator/New(var/obj/mecha/M, var/obj/item/mecha_parts/mecha_equipment/generator/ME)
	src.linked_mech = M
	charge_counter = charge_cooldown_max
	name = ME.name

/spell/mech/generator/cast(list/targets, mob/user)
	linked_equipment.activate()
