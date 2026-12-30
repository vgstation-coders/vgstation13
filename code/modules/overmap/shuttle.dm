// Overmap hooks on /datum/shuttle. Maps override the on_overmap_* procs to announce things.

/datum/shuttle
	/// This shuttle's ship on the overmap, if the map has one and the shuttle is on the chart
	var/datum/overmap_object/ship/overmap_ship

/// Moves into hyperspace for an overmap trip to destination_port. Returns FALSE if that isn't possible.
/datum/shuttle/proc/enter_overmap_transit()
	if(!overmap_ship || !destination_port)
		return FALSE
	if(!transit_port)
		var/obj/docking_port/destination/transit/T = generate_transit_area(src)
		if(!T)
			return FALSE
		set_transit_dock(T)
	close_all_doors()
	previous_port = current_port
	overmap_ship.begin_transit(destination_port)
	// Already in hyperspace after an aborted landing: no need to move
	if(current_port != transit_port && !move_to_dock(transit_port))
		overmap_ship.cancel_travel()
		previous_port = null
		reset_visuals()
		return TRUE // We handled it: the trip is off
	for(var/atom/A in shuttle_contents())
		animate(A)
		if(istype(A, /mob/living))
			var/mob/living/M = A
			M << sound("sound/machines/hyperspace_progress.ogg", repeat = 0, wait = 1, channel = CHANNEL_AMBIENCE, volume = 75)
	return TRUE

/// Extra checks before a course to D is plotted or rerouted (round-end jumps and the like)
/datum/shuttle/proc/overmap_can_plot(obj/docking_port/destination/D, mob/user, obj/machinery/computer/shuttle_control/broadcast)
	return !links_block_travel(D, broadcast, user)

/// Checked every tick of an overmap trip to another ship. Returns why the trip should turn back, or null to carry on.
/datum/shuttle/proc/overmap_stop_chasing(datum/overmap_object/ship/chased)
	return null

/// Tells everyone at this shuttle's control consoles
/datum/shuttle/proc/overmap_announce(message)
	for(var/obj/machinery/computer/shuttle_control/C in control_consoles)
		C.announce(message)

/// Entered hyperspace on an overmap course
/datum/shuttle/proc/on_overmap_departed(destination_name)
	return

/// Every tick in flight; eta in deciseconds (0 when the trip ends)
/datum/shuttle/proc/on_overmap_eta(eta)
	return

/// OVERMAP_ARRIVAL_WARNING before arrival
/datum/shuttle/proc/on_overmap_arriving(destination_name)
	return

/// A ship flown by hand came within range of its target: stopping now arrives there
/datum/shuttle/proc/on_overmap_in_range(destination_name)
	overmap_announce("In range of [destination_name]. Stop to arrive.")

/datum/shuttle/proc/on_overmap_rerouted(destination_name)
	overmap_announce("Course changed. Now heading for [destination_name].")

/// Arrived, but the destination port is taken
/datum/shuttle/proc/on_overmap_holding(obj/docking_port/destination/D)
	overmap_announce("[capitalize(D.areaname)] is occupied. Holding position until it is clear.")

/// An overmap trip ended without landing, and destination_port and moving are already cleared. Undo what complete_flight() would have.
/datum/shuttle/proc/on_overmap_flight_abandoned()
	return
