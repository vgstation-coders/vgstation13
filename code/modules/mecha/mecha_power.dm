// Mecha subsystem: cell charge, power use and beam damage (split out of mecha.dm).

///////////////////////
///// Power stuff /////
///////////////////////

/obj/mecha/proc/has_charge(amount)
	return (get_charge()>=amount)

/obj/mecha/proc/get_charge()
	if(!src.cell)
		return
	for(var/obj/item/mecha_parts/mecha_equipment/E in equipment)
		var/charge = E.get_mecha_charge()
		if(!isnull(charge))
			return charge
	return max(0, src.cell.charge)

/obj/mecha/proc/use_power(amount)
	if(!src.cell)
		return 0
	if(get_charge())
		cell.use(amount)
		return 1
	return 0

/obj/mecha/proc/give_power(amount)
	if(!src.cell)
		return 0
	if(!isnull(get_charge()))
		cell.give(amount)
		return 1
	return 0

/obj/mecha/can_mech_stake()
	return TRUE

/obj/mecha/dissolvable()
	return 0

/obj/mecha/beam_connect(var/obj/effect/beam/B)
	..()
	apply_beam_damage(B)

/obj/mecha/beam_disconnect(var/obj/effect/beam/B)
	..()
	apply_beam_damage(B)

/obj/mecha/apply_beam_damage(var/obj/effect/beam/B)
	// Actually apply damage
	take_damage(B.get_damage(), damage_type = "emitter laser")
