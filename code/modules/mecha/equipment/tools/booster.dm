// Mecha equipment: plasma-fed boosts (Quick Boost, Assault Boost) burning the mix in a gas tank.

/datum/mecha_booster
	var/obj/item/mecha_parts/mecha_equipment/booster/holder
	var/quick_armed_until = 0
	var/obj/mecha/boost_chassis
	var/boost_dir
	var/steps_left = 0
	var/step_delay = MECHA_BOOST_SLOWEST_STEP
	var/list/exhausts = list()
	var/image/assault_exhaust
	var/exhaust_colour = "#ffffff"
	var/burn_thrust = 0
	var/last_assault_end
	var/last_assault_thrust = 0

/datum/mecha_booster/New(obj/item/mecha_parts/mecha_equipment/booster/E)
	..()
	holder = E

/datum/mecha_booster/Destroy()
	end_boost()
	for(var/image/I in exhausts)
		hide_exhaust(I)
	holder = null
	..()

/datum/mecha_booster/proc/get_fuel() as /datum/gas_mixture
	return holder.fuel_tank?.air_contents

/datum/mecha_booster/proc/get_fuel_info()
	var/datum/gas_mixture/fuel = get_fuel()
	if(!fuel)
		return "\[No fuel tank\]"
	var/total = fuel.total_moles()
	var/plasma = total ? round(100 * fuel[GAS_PLASMA] / total) : 0
	var/oxygen = total ? round(100 * fuel[GAS_OXYGEN] / total) : 0
	return "\[[holder.fuel_tank.name]: [round(fuel.return_pressure())] kPa, [plasma]% plasma, [oxygen]% oxygen\]"

/// Burns the charge in place, with no turf to feed the fire.
/datum/mecha_booster/proc/burn(datum/gas_mixture/charge)
	var/energy_before = charge.temperature * charge.heat_capacity()
	charge.zburn(null, TRUE)
	return charge.temperature * charge.heat_capacity() - energy_before

/datum/mecha_booster/proc/get_gas_colour(datum/gas_mixture/mix)
	var/colour = "#ffffff"
	var/total = 0
	for(var/gas_id in mix.gas)
		var/datum/gas/G = XGM.gases[gas_id]
		var/moles = mix.gas[gas_id]
		if(!G || moles <= 0)
			continue
		colour = total ? BlendRGB(colour, G.color, moles / (total + moles)) : G.color
		total += moles
	return colour

/datum/mecha_booster/proc/show_exhaust(obj/mecha/M, state, direction, duration)
	var/image/I = image('icons/mecha/mecha_equipment.dmi', icon_state = state, dir = direction)
	I.color = exhaust_colour
	switch(direction)
		if(SOUTH)
			I.pixel_y = MECHA_BOOST_EXHAUST_END
		if(NORTH)
			I.pixel_y = -MECHA_BOOST_EXHAUST_END
		if(EAST)
			I.pixel_x = -MECHA_BOOST_EXHAUST_SIDE
		if(WEST)
			I.pixel_x = MECHA_BOOST_EXHAUST_SIDE
	M.underlays += I
	exhausts[I] = M
	if(duration)
		addtimer(new /callback(src, nameof(src::hide_exhaust()), I), duration)
	return I

/datum/mecha_booster/proc/hide_exhaust(image/I)
	var/obj/mecha/M = exhausts[I]
	exhausts -= I
	if(M)
		M.underlays -= I

/// Scales with the fuel energy the burn itself uses, so tuning ZAS doesn't change it.
/datum/mecha_booster/proc/get_thrust(released, charge_moles)
	var/reference = charge_moles * MECHA_BOOST_REFERENCE_ENERGY * ZAS_fuel_energy_release_rate / MECHA_BOOST_REFERENCE_FUEL_RELEASE
	if(reference <= 0)
		return 0
	return clamp(released / reference, 0, 1)

/datum/mecha_booster/proc/get_thruster_noise(thrust)
	if(thrust >= MECHA_BOOST_ROAR_THRUST)
		return "roar!"
	if(thrust >= MECHA_BOOST_CLEAN_THRUST)
		return "fire."
	if(thrust >= MECHA_BOOST_FIZZLE_THRUST)
		return "cough and sputter."
	return "fizzle out."

/datum/mecha_booster/proc/get_recent_assault_thrust(window)
	if(isnull(last_assault_end) || world.time - last_assault_end > window)
		return 0
	return last_assault_thrust

/datum/mecha_booster/proc/update_fuel_gauge()
	for(var/spell/mech/booster/S in holder?.extra_spells)
		S.connected_button?.update_charge(TRUE)

/datum/mecha_booster/proc/can_boost(charge)
	var/obj/mecha/M = holder.chassis
	if(!M || !M.occupant || !M.supports_boosters || !M.can_move || M.active_boost)
		return FALSE
	if(M.movement_locked())
		return FALSE
	if(holder.crit_fail)
		return FALSE
	if(M.hasInternalDamage(MECHA_INT_CONTROL_LOST))
		holder.occupant_message("Thruster control lost.", TRUE)
		return FALSE
	if(!M.has_charge(MECHA_BOOST_IGNITION_POWER))
		holder.occupant_message("Not enough power to ignite the thrusters.", TRUE)
		return FALSE
	var/datum/gas_mixture/fuel = get_fuel()
	if(!fuel)
		holder.occupant_message("No fuel tank loaded.", TRUE)
		return FALSE
	if(fuel.total_moles() < charge)
		holder.occupant_message("Not enough fuel to boost.", TRUE)
		return FALSE
	return TRUE

/datum/mecha_booster/proc/arm_quick()
	if(!can_boost(MECHA_QUICK_BOOST_CHARGE))
		return FALSE
	quick_armed_until = world.time + MECHA_QUICK_BOOST_ARM_TIME
	holder.occupant_message("Quick Boost armed. Pick a direction.")
	return TRUE

/datum/mecha_booster/proc/try_quick(direction)
	if(!quick_armed_until || world.time > quick_armed_until)
		quick_armed_until = 0
		return FALSE
	quick_armed_until = 0
	if(!can_boost(MECHA_QUICK_BOOST_CHARGE))
		return FALSE
	start_boost(direction, /spell/mech/booster/quick, "Quick Boost", MECHA_QUICK_BOOST_CHARGE, MECHA_QUICK_BOOST_MIN_TILES, MECHA_QUICK_BOOST_EXTRA_TILES, MECHA_QUICK_BOOST_MIN_COOLDOWN, MECHA_QUICK_BOOST_MAX_COOLDOWN)
	return TRUE

/datum/mecha_booster/proc/assault()
	if(!can_boost(MECHA_ASSAULT_BOOST_CHARGE))
		return FALSE
	start_boost(holder.chassis.dir, /spell/mech/booster/assault, "Assault Boost", MECHA_ASSAULT_BOOST_CHARGE, MECHA_ASSAULT_BOOST_MIN_TILES, MECHA_ASSAULT_BOOST_EXTRA_TILES, MECHA_ASSAULT_BOOST_MIN_COOLDOWN, MECHA_ASSAULT_BOOST_MAX_COOLDOWN)
	return TRUE

/datum/mecha_booster/proc/start_boost(direction, spell_type, boost_name, charge_moles, min_tiles, extra_tiles, min_cooldown, max_cooldown)
	var/obj/mecha/M = holder.chassis
	var/turf/origin = get_turf(M)
	var/datum/gas_mixture/charge = get_fuel().remove(charge_moles)
	charge.volume = MECHA_BOOST_CHAMBER_VOLUME
	charge.update_values()
	exhaust_colour = get_gas_colour(charge)
	var/thrust = get_thrust(burn(charge), charge_moles)
	var/cooldown = round(mix(max_cooldown, min_cooldown, thrust), 1)
	for(var/spell/mech/booster/S in holder.extra_spells)
		if(istype(S, spell_type))
			S.start_cooldown(cooldown, thrust)
	M.use_power(MECHA_BOOST_IGNITION_POWER)
	var/exhaust_temperature = charge.temperature
	origin.assume_air(charge)
	if(thrust < MECHA_BOOST_FIZZLE_THRUST)
		playsound(M, 'sound/mecha/boost_fizzle.ogg', 50, FALSE)
	else if(spell_type == /spell/mech/booster/assault)
		playsound(M, 'sound/mecha/boost_assault.ogg', 50, FALSE)
	else
		playsound(M, 'sound/mecha/boost_quick.ogg', 50, FALSE)
	holder.log_message("[boost_name] fired at [round(thrust * 100, 1)]% thrust.")
	holder.update_equip_info()
	update_fuel_gauge()
	var/noise = get_thruster_noise(thrust)
	holder.occupant_message("Your thrusters [noise]")
	for(var/mob/O in viewers(M))
		if(O != M.occupant)
			O.show_message("<span class='notice'>\The [M]'s thrusters [noise]</span>", 1)
	if(thrust < MECHA_BOOST_FIZZLE_THRUST)
		show_exhaust(M, "mecha_boost_fizzle", direction, MECHA_BOOST_FIZZLE_EXHAUST_TIME)
		return
	origin.hotspot_expose(exhaust_temperature, CELL_VOLUME)
	if(M.pr_inertial_movement.active())
		M.pr_inertial_movement.stop()
	boost_chassis = M
	M.active_boost = src
	boost_dir = direction
	burn_thrust = thrust
	if(spell_type == /spell/mech/booster/assault)
		assault_exhaust = show_exhaust(M, "mecha_boost_assault", direction)
	else
		show_exhaust(M, "mecha_boost_quick", direction, MECHA_QUICK_BOOST_EXHAUST_TIME)
	steps_left = round(mix(min_tiles, min_tiles + extra_tiles, thrust), 1)
	step_delay = round(mix(MECHA_BOOST_SLOWEST_STEP, MECHA_BOOST_FASTEST_STEP, thrust), 1)
	boost_step()

/datum/mecha_booster/proc/boost_step()
	if(!boost_chassis || QDELETED(boost_chassis) || !holder || holder.chassis != boost_chassis || steps_left <= 0)
		end_boost()
		return
	var/turf/next = get_step(boost_chassis, boost_dir)
	for(var/mob/living/L in next)
		if(L.density && boost_chassis.Adjacent(L))
			if(assault_exhaust)
				boost_chassis.ram_mob(L, round(mix(MECHA_BOOST_RAM_MIN_DAMAGE, MECHA_BOOST_RAM_MAX_DAMAGE, burn_thrust), 1))
			hit(L)
			return
	var/old_dir = boost_chassis.dir
	var/turf/vacated = get_turf(boost_chassis)
	boost_chassis.set_glide_size(DELAY2GLIDESIZE(step_delay))
	var/moved = step(boost_chassis, boost_dir)
	boost_chassis.dir = old_dir
	if(!moved)
		hit(get_blocker(next))
		return
	if(boost_chassis.visholder)
		boost_chassis.handle_vis_offset()
	anim(vacated, a_icon = 'icons/mecha/mecha_equipment.dmi', a_icon_state = "mecha_boost_wake", sleeptime = MECHA_BOOST_WAKE_TIME, col = exhaust_colour)
	steps_left--
	addtimer(new /callback(src, nameof(src::boost_step())), step_delay)

/datum/mecha_booster/proc/get_blocker(turf/next)
	if(!next)
		return
	for(var/obj/O in get_turf(boost_chassis))
		if(O.density && (O.flow_flags & ON_BORDER) && O.dir == boost_dir)
			return O
	if(next.density)
		return next
	for(var/obj/O in next)
		if(O.density && (!(O.flow_flags & ON_BORDER) || O.dir == opposite_dirs[boost_dir]))
			return O
	for(var/mob/living/L in next)
		if(L.density)
			return L

/datum/mecha_booster/proc/hit(atom/target)
	var/obj/mecha/M = boost_chassis
	var/assault = !!assault_exhaust
	var/thrust = burn_thrust
	end_boost()
	if(target && !QDELETED(target) && !QDELETED(M))
		M.on_boost_impact(target, thrust, assault)

/datum/mecha_booster/proc/end_boost()
	if(!boost_chassis)
		return
	var/obj/mecha/M = boost_chassis
	boost_chassis = null
	steps_left = 0
	if(assault_exhaust)
		hide_exhaust(assault_exhaust)
		assault_exhaust = null
		last_assault_end = world.time
		last_assault_thrust = burn_thrust
	if(M.active_boost == src)
		M.active_boost = null
	if(QDELETED(M))
		return
	COOLDOWN_START(M, move_cooldown, M.step_in)
	if(M.drifts && istype(M.loc, /turf/space) && !M.check_for_support())
		if(M.pr_inertial_movement.active())
			M.pr_inertial_movement.set_process_args(list(M, boost_dir))
		else
			M.pr_inertial_movement.start(list(M, boost_dir))

/spell/mech/booster
	still_recharging_msg = "<span class='notice'>The thrusters are still cooling.</span>"
	var/datum/mecha_booster/booster
	var/last_thrust

/// Unlike other modules, a boost's cooldown is its own, so it is enforced here.
/spell/mech/booster/check_charge(skipcharge, mob/user)
	return ..(FALSE, user)

/spell/mech/booster/New(obj/mecha/M, obj/item/mecha_parts/mecha_equipment/ME, datum/mecha_booster/B)
	booster = B
	..(M, ME)

/spell/mech/booster/generate_tooltip(previous_data = "")
	if(!isnull(last_thrust))
		previous_data += "<br>Last burn: [round(last_thrust * 100, 1)]% thrust, [charge_cooldown_max / (1 SECONDS)] s cooldown."
	return ..(previous_data)

/spell/mech/booster/Destroy()
	booster = null
	charge_counter = charge_cooldown_max
	..()

/spell/mech/booster/sync_equipment_cooldown()
	return

/spell/mech/booster/get_button_gauge()
	var/datum/gas_mixture/fuel = booster?.get_fuel()
	if(!fuel)
		return list(0, MECHA_BOOST_FUEL_COLOUR)
	var/moles = fuel.total_moles()
	return list(clamp(moles / MECHA_BOOST_FULL_TANK_MOLES, 0, 1), moles < MECHA_ASSAULT_BOOST_CHARGE ? MECH_READOUT_CRITICAL : MECHA_BOOST_FUEL_COLOUR)

/spell/mech/booster/proc/start_cooldown(duration, thrust)
	var/recharging = charge_counter < charge_cooldown_max
	charge_cooldown_max = duration
	last_thrust = thrust
	charge_counter = 0
	if(!recharging)
		process()

/spell/mech/booster/quick
	charge_cooldown_max = MECHA_QUICK_BOOST_MAX_COOLDOWN

/spell/mech/booster/quick/New(obj/mecha/M, obj/item/mecha_parts/mecha_equipment/ME, datum/mecha_booster/B)
	..()
	name = "Quick Boost"
	desc = name
	hud_state = "mecha_booster_quick"
	override_icon = 'icons/mecha/mecha_equipment.dmi'

/spell/mech/booster/quick/cast_check(skipcharge = FALSE, mob/user = usr)
	return ..() && booster.can_boost(MECHA_QUICK_BOOST_CHARGE)

/spell/mech/booster/quick/cast(list/targets, mob/user)
	booster.arm_quick()
	return TRUE

/spell/mech/booster/assault
	charge_cooldown_max = MECHA_ASSAULT_BOOST_MAX_COOLDOWN

/spell/mech/booster/assault/New(obj/mecha/M, obj/item/mecha_parts/mecha_equipment/ME, datum/mecha_booster/B)
	..()
	name = "Assault Boost"
	desc = name
	hud_state = "mecha_booster_assault"
	override_icon = 'icons/mecha/mecha_equipment.dmi'

/spell/mech/booster/assault/cast_check(skipcharge = FALSE, mob/user = usr)
	return ..() && booster.can_boost(MECHA_ASSAULT_BOOST_CHARGE)

/spell/mech/booster/assault/cast(list/targets, mob/user)
	booster.assault()
	return TRUE

/obj/mecha/verb/quick_boost()
	set name = "Quick Boost"
	set category = "Exosuit Interface"
	set src = usr.loc
	set popup_menu = 0
	cast_boost_spell(/spell/mech/booster/quick, usr)

/obj/mecha/verb/assault_boost()
	set name = "Assault Boost"
	set category = "Exosuit Interface"
	set src = usr.loc
	set popup_menu = 0
	cast_boost_spell(/spell/mech/booster/assault, usr)

/obj/mecha/proc/cast_boost_spell(spell_type, mob/user)
	if(user != occupant)
		return
	var/obj/item/mecha_parts/mecha_equipment/booster/B = get_equipment(/obj/item/mecha_parts/mecha_equipment/booster)
	for(var/spell/mech/booster/S in B?.extra_spells)
		if(istype(S, spell_type))
			S.perform(user)
			return
	occupant_message("No boosters installed.", TRUE)

/obj/mecha/proc/update_boost_verbs()
	if(get_equipment(/obj/item/mecha_parts/mecha_equipment/booster))
		addVerb(/obj/mecha/verb/quick_boost)
		addVerb(/obj/mecha/verb/assault_boost)
	else
		removeVerb(/obj/mecha/verb/quick_boost)
		removeVerb(/obj/mecha/verb/assault_boost)

/obj/mecha/proc/on_boost_impact(atom/target, thrust, assault)
	for(var/obj/item/mecha_parts/mecha_equipment/E in equipment)
		E.on_boost_impact(target, thrust, assault)

/obj/item/mecha_parts/mecha_equipment/booster
	name = "\improper Exosuit Booster Module"
	desc = "Plasma-fed thrusters for sudden bursts of speed: a short Quick Boost in any direction, or a long Assault Boost forward. Burns the mix in a gas tank bolted into it during maintenance: a richer burn carries it further, faster, and cools down sooner."
	icon_state = "mecha_booster"
	origin_tech = Tc_MATERIALS + "=4;" + Tc_ENGINEERING + "=4;" + Tc_PLASMATECH + "=3"
	is_activateable = FALSE
	var/datum/mecha_booster/booster
	var/obj/item/weapon/tank/fuel_tank

/obj/item/mecha_parts/mecha_equipment/booster/New()
	booster = new(src)
	..()

/obj/item/mecha_parts/mecha_equipment/booster/Destroy()
	var/obj/mecha/M = chassis
	if(fuel_tank)
		var/turf/T = get_turf(src)
		if(T)
			fuel_tank.forceMove(T)
		else
			QDEL_NULL(fuel_tank)
	QDEL_NULL(booster)
	..()
	M?.update_boost_verbs()

/obj/item/mecha_parts/mecha_equipment/booster/detach(atom/moveto = null)
	var/obj/mecha/M = chassis
	..()
	M?.update_boost_verbs()

/obj/item/mecha_parts/mecha_equipment/booster/Exited(atom/movable/Obj, atom/newloc)
	..()
	if(Obj == fuel_tank)
		fuel_tank = null
		update_equip_info()
		booster?.update_fuel_gauge()

/obj/item/mecha_parts/mecha_equipment/booster/can_attach(obj/mecha/M)
	if(!M.supports_boosters || M.get_equipment(type))
		return FALSE
	return ..()

/obj/item/mecha_parts/mecha_equipment/booster/attach(obj/mecha/M)
	extra_spells = list(new /spell/mech/booster/quick(M, src, booster), new /spell/mech/booster/assault(M, src, booster))
	..()
	M.update_boost_verbs()

/obj/item/mecha_parts/mecha_equipment/booster/proc/load_tank(obj/item/weapon/tank/T, mob/user)
	if(fuel_tank)
		to_chat(user, "<span class='warning'>There's already a fuel tank in \the [src].</span>")
	else if(user.drop_item(T, src))
		fuel_tank = T
		to_chat(user, "<span class='notice'>You bolt \the [T] into \the [src].</span>")
		log_message("Fuel tank loaded.")
		update_equip_info()
		booster.update_fuel_gauge()
		return TRUE
	return FALSE

/obj/item/mecha_parts/mecha_equipment/booster/on_mech_maintenance_attackby(obj/item/W, mob/user)
	return istype(W, /obj/item/weapon/tank) && load_tank(W, user)

/obj/item/mecha_parts/mecha_equipment/booster/get_pryable_parts()
	if(fuel_tank)
		return list("[name] fuel tank" = fuel_tank)

/obj/item/mecha_parts/mecha_equipment/booster/on_part_pried(obj/part)
	log_message("Fuel tank removed.")

/obj/item/mecha_parts/mecha_equipment/booster/intercept_domove(direction)
	return booster.try_quick(direction)

/obj/item/mecha_parts/mecha_equipment/booster/attackby(obj/item/W, mob/user)
	if(istype(W, /obj/item/weapon/tank))
		load_tank(W, user)
		return
	if(iscrowbar(W) && fuel_tank)
		to_chat(user, "<span class='notice'>You pry \the [fuel_tank] out of \the [src].</span>")
		var/obj/item/weapon/tank/T = fuel_tank
		T.forceMove(get_turf(user))
		on_part_pried(T)
		return
	..()

/obj/item/mecha_parts/mecha_equipment/booster/get_equip_info()
	if(!chassis)
		return
	return "[..()] [booster.get_fuel_info()]"

/obj/item/mecha_parts/mecha_equipment/booster/examine(mob/user)
	..()
	to_chat(user, "<span class='info'>[booster.get_fuel_info()]</span>")
