// Mecha equipment: mounted extinguisher (split out of tools.dm).

/obj/item/mecha_parts/mecha_equipment/tool/extinguisher
	name = "\improper Exosuit-Mounted Foam Extinguisher"
	desc = "A fire extinguisher module for an exosuit. (Can be attached to: Firefighting and Engineering exosuits)"
	icon_state = "mecha_exting"
	origin_tech = Tc_MATERIALS + "=1;" + Tc_ENGINEERING + "=2"
	equip_cooldown = 15
	energy_drain = 0
	range = MELEE|RANGED

/obj/item/mecha_parts/mecha_equipment/tool/extinguisher/can_attach(obj/mecha/working/M)
	if(..())
		if(istype(M, /obj/mecha/working/ripley/mk2/firefighter) || istype(M, /obj/mecha/working/clarke))
			return 1
	return 0

/obj/item/mecha_parts/mecha_equipment/tool/extinguisher/action(atom/target) //copypasted from extinguisher. TODO: Rewrite from scratch.
	if(!action_checks(target) || get_dist(chassis, target)>5)
		return
	set_ready_state(0)
	start_cooldown()
	addtimer(new /callback(src, nameof(src::extinguisher_finished()), target), equip_cooldown)
	return 1

/// Fires the extinguisher (or refills it) after the cooldown.
/obj/item/mecha_parts/mecha_equipment/tool/extinguisher/proc/extinguisher_finished(atom/target)
	set_ready_state(1)
	if(!chassis || QDELETED(target))
		return
	if(istype(target, /obj/structure/reagent_dispensers/watertank) && get_dist(chassis,target) <= 1)
		var/obj/o = target
		o.reagents.trans_to(src, 200)
		occupant_message("<span class='notice'>Extinguisher refilled.</span>")
		playsound(chassis, 'sound/effects/refill.ogg', 50, 1, -6)
	else
		if(src.reagents.total_volume > 0)
			playsound(chassis, 'sound/effects/extinguish.ogg', 75, 1, -3)
			var/direction = get_dir(chassis,target)
			var/turf/T = get_turf(target)
			var/turf/T1 = get_step(T,turn(direction, 90))
			var/turf/T2 = get_step(T,turn(direction, -90))

			var/list/the_targets = list(T,T1,T2)
			for(var/a=0, a<5, a++)
				spawn(0)
					var/datum/reagents/R = new/datum/reagents(5)
					reagents.trans_to_holder(R,1)
					var/obj/effect/foam/fire/W = new /obj/effect/foam/fire(get_turf(chassis), R)
					if(!W || !src)
						return
					var/turf/my_target = pick(the_targets)
					for(var/b=0, b<4, b++)
						var/turf/oldturf = get_turf(W)
						step_towards(W,my_target)
						if(!W || !W.reagents)
							return
						var/turf/W_turf = get_turf(W)
						W.reagents.reaction(W_turf, TOUCH)
						for(var/atom/atm in W_turf)
							if(!W || !W.reagents)
								return
							W.reagents.reaction(atm, TOUCH) // Touch, since we sprayed it.
							if(W.reagents.has_reagent(WATER))
								if(isliving(atm)) // For extinguishing mobs on fire
									var/mob/living/M = atm // Why isn't this handled by the reagent? - N3X
									M.extinguish()
								if(atm.on_fire) // For extinguishing objects on fire
									atm.extinguish()
								if(atm.molten) // Molten shit.
									atm.molten=0
									atm.solidify()

						var/obj/effect/foam/fire/F = locate() in oldturf
						if(!istype(F) && oldturf != get_turf(src))
							F = new /obj/effect/foam/fire( get_turf(oldturf) , W.reagents)

						if(W.loc == my_target)
							break
						sleep(2)

/obj/item/mecha_parts/mecha_equipment/tool/extinguisher/get_equip_info()
	return "[..()] \[[src.reagents.total_volume]\]"

/obj/item/mecha_parts/mecha_equipment/tool/extinguisher/get_tgui_controls()
	return list(
		"readouts" = list(
			tgui_readout("Foam", "[reagents.total_volume]/[reagents.maximum_volume]", reagents.total_volume <= 0),
		),
	)

/obj/item/mecha_parts/mecha_equipment/tool/extinguisher/on_reagent_change()
	return

/obj/item/mecha_parts/mecha_equipment/tool/extinguisher/initialize(mapload)
	. = ..()
	create_reagents(200)
	reagents.add_reagent(WATER, 200)
