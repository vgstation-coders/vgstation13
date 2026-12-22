/turf/simulated
	var/zone/zone
	var/open_directions

/turf
	var/needs_air_update = 0
	var/datum/gas_mixture/air
	var/tmp/list/connection/connections

//Replaces this turf's gas overlays with one random variant for each gas whose XGM.overlay_flags bit is set in graphic. Call with no argument to clear them.
/turf/simulated/proc/update_graphic(graphic = 0)
	//Look for the overlays themselves, so ones whose gas has since lost its overlay are removed too.
	for(var/obj/effect/overlay/gas_overlay/old_overlay in vis_contents)
		vis_contents -= old_overlay
	if(!graphic)
		return
	for(var/g in XGM.overlay_limit)
		if(graphic & XGM.overlay_flags[g])
			vis_contents += pick(XGM.tile_overlay[g])

/turf/proc/update_air_properties()
	var/block = c_airblock(src)
	if(block & AIR_BLOCKED)
		//dbg(blocked)
		return 1

	#ifdef ZLEVELS
	for(var/d = 1, d < 64, d *= 2)
	#else
	for(var/d = 1, d < 16, d *= 2)
	#endif

		var/turf/unsim = get_step(src, d)

		if(!unsim) // Edge of map.
			continue

		block = unsim.c_airblock(src)

		if(block & AIR_BLOCKED)
			//unsim.dbg(air_blocked, turn(180,d))
			continue

		var/r_block = c_airblock(unsim)

		if(r_block & AIR_BLOCKED)
			continue

		if(istype(unsim, /turf/simulated))

			var/turf/simulated/sim = unsim
			if(SSair.has_valid_zone(sim))

				SSair.connect(sim, src)

/turf/simulated/update_air_properties()
	if(zone && zone.invalid)
		c_copy_air()
		zone = null //Easier than iterating through the list at the zone.

	var/s_block = c_airblock(src)
	if(s_block & AIR_BLOCKED)
		#ifdef ZASDBG
		to_chat(if(verbose) world, "Self-blocked.")
		//dbg(blocked)
		#endif
		if(zone)
			var/zone/z = zone
			if(locate(/obj/machinery/door/airlock) in src) //Hacky, but prevents normal airlocks from rebuilding zones all the time
				z.remove(src)
			else
				z.rebuild()

		return 1

	var/previously_open = open_directions
	open_directions = 0

	var/list/postponed
	#ifdef ZLEVELS
	for(var/d = 1, d <= 32, d *= 2)
	#else
	for(var/d = 1, d <= 8, d *= 2)
	#endif

		#ifdef ZLEVELS
		var/turf/unsim
		if(d == UP)
			unsim = GetAbove(src)
		else if(d == DOWN)
			unsim = GetBelow(src)
		else
			unsim = get_step(src, d)
		#else
		var/turf/unsim = get_step(src, d)
		#endif

		if(!unsim) // Edge of map.
			continue

		if(istype(unsim,/turf/portal))
			var/turf/portal/port = unsim // Area portal handling.
			if(port.target_turf)
				unsim = port.target_turf

		if(!unsim) // Above check should be fine, but sanity
			continue

		var/block = unsim.c_airblock(src)
		if(block & AIR_BLOCKED)

			#ifdef ZASDBG
			to_chat(if(verbose) world, "[d] is blocked.")
			//unsim.dbg(air_blocked, turn(180,d))
			#endif

			continue

		var/r_block = c_airblock(unsim)
		if(r_block & AIR_BLOCKED)

			#ifdef ZASDBG
			to_chat(if(verbose) world, "[d] is blocked.")
			//dbg(air_blocked, d)
			#endif

			//Check that our zone hasn't been cut off recently.
			//This happens when windows move or are constructed. We need to rebuild.
			if((previously_open & d) && istype(unsim, /turf/simulated))
				var/turf/simulated/sim = unsim
				if(istype(zone) && sim.zone == zone)
					zone.rebuild()
					return

			continue

		open_directions |= d

		if(istype(unsim, /turf/simulated))

			var/turf/simulated/sim = unsim
			if(SSair.has_valid_zone(sim))

				//Might have assigned a zone, since this happens for each direction.
				if(!zone)

					//if((block & ZONE_BLOCKED) || (r_block & ZONE_BLOCKED && !(s_block & ZONE_BLOCKED)))
					if(((block & ZONE_BLOCKED) && !(r_block & ZONE_BLOCKED)) || (r_block & ZONE_BLOCKED && !(s_block & ZONE_BLOCKED)))
						#ifdef ZASDBG
						to_chat(if(verbose) world, "[d] is zone blocked.")
						//dbg(zone_blocked, d)
						#endif

						//Postpone this tile rather than exit, since a connection can still be made.
						if(!postponed)
							postponed = list()
						postponed.Add(sim)

					else

						sim.zone.add(src)

						#ifdef ZASDBG
						dbg(assigned)
						to_chat(if(verbose) world, "Added to [zone]")
						#endif

				else if(sim.zone != zone)

					#ifdef ZASDBG
					to_chat(if(verbose) world, "Connecting to [sim.zone]")
					#endif

					SSair.connect(src, sim)


			#ifdef ZASDBG
				to_chat(else if(verbose) world, "[d] has same zone.")

			to_chat(else if(verbose) world, "[d] has invalid zone.")
			#endif

		else

			//Postponing connections to tiles until a zone is assured.
			if(!postponed)
				postponed = list()
			postponed.Add(unsim)

	if(!SSair.has_valid_zone(src)) //Still no zone, make a new one.
		var/zone/newzone = new/zone()
		newzone.add(src)

	#ifdef ZASDBG
		dbg(created)

	ASSERT(zone)
	#endif

	//At this point, a zone should have happened. If it hasn't, don't add more checks, fix the bug.

	for(var/turf/T in postponed)
		SSair.connect(src, T)

/turf/proc/post_update_air_properties()
	for(var/turf/T in connections) //Attempting to loop through null just doesn't do anything.
		connections[T].update()

/turf/assume_air(datum/gas_mixture/giver) //use this for machines to adjust air
	return 0

/turf/return_air()
	RETURN_TYPE(/datum/gas_mixture)
	//Create gas mixture to hold data for passing
	var/datum/gas_mixture/unsimulated/GM = new

	GM[GAS_OXYGEN] = oxygen
	GM[GAS_CARBON] = carbon_dioxide
	GM[GAS_NITROGEN] = nitrogen
	GM[GAS_PLASMA] = toxins
	if(misc_gases?.len)
		for(var/G in misc_gases)
			GM[G] = misc_gases[G]

	GM.temperature = temperature
	GM.update_values()

	return GM

/turf/remove_air(amount as num)
	var/datum/gas_mixture/GM = new

	var/sum = oxygen + carbon_dioxide + nitrogen + toxins + misc_gases_sum()
	if(sum>0)
		GM[GAS_OXYGEN] = (oxygen/sum)*amount
		GM[GAS_CARBON] = (carbon_dioxide/sum)*amount
		GM[GAS_NITROGEN] = (nitrogen/sum)*amount
		GM[GAS_PLASMA] = (toxins/sum)*amount
		if(misc_gases?.len)
			for(var/G in misc_gases)
				GM[G] = (misc_gases[G]/sum)*amount

	GM.temperature = temperature
	GM.update_values()

	return GM

/turf/proc/misc_gases_sum()
	var/sum = 0
	if(misc_gases?.len)
		for(var/G in misc_gases)
			sum += misc_gases[G]
	return sum

/turf/simulated/assume_air(datum/gas_mixture/giver)
	var/datum/gas_mixture/my_air = return_air()
	my_air.merge(giver)

/turf/simulated/remove_air(amount as num)
	var/datum/gas_mixture/my_air = return_air()
	return my_air.remove(amount)

/turf/simulated/return_air()
	if(zone)
		if(!zone.invalid)
			SSair.mark_zone_update(zone)
			return zone.air
		else
			c_copy_air()
			return air
	else
		if(!air)
			make_air()
		return air

/turf/proc/make_air()
	air = get_initial_air()

// A shuttle is moving us: our zone's air goes along, and we leave the zone
/turf/simulated/transfer_to(turf/new_turf)
	..()
	if(!zone)
		return
	if(!new_turf.air)
		new_turf.make_air()
	new_turf.air.copy_from(zone.air)
	zone.remove(src)

// A new mixture holding the air this turf starts with, as set by its gas vars.
/turf/proc/get_initial_air()
	RETURN_TYPE(/datum/gas_mixture)
	var/datum/gas_mixture/initial_air = new
	initial_air.temperature = temperature
	initial_air.volume = CELL_VOLUME
	initial_air.adjust_multi(
		GAS_OXYGEN, oxygen,
		GAS_CARBON, carbon_dioxide,
		GAS_NITROGEN, nitrogen,
		GAS_PLASMA, toxins)
	if(misc_gases?.len)
		for(var/G in misc_gases)
			initial_air.adjust_gas(G, misc_gases[G])
	return initial_air

/turf/simulated/proc/c_copy_air()
	if(!air)
		air = new/datum/gas_mixture
	air.copy_from(zone.air)
