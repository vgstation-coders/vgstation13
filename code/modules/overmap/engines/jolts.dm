// Jolts: a sudden change of speed on a ship flown by hand knocks loose people and things about. See
// code/modules/overmap/_docs.dm, "Helm". They replace the knockdown every shuttle move gives (see after_flight()).

/// How hard a sudden change of speed jolts the ship: SHIP_JOLT_NONE, SHIP_JOLT_TRIP or SHIP_JOLT_THROW, by its share of
/// the rated speed
/datum/overmap_object/ship/proc/jolt_class(change)
	if(rated_speed <= 0)
		return SHIP_JOLT_NONE
	var/share = abs(change) / rated_speed
	if(share >= SHIP_JOLT_THROW_SHARE)
		return SHIP_JOLT_THROW
	if(share >= SHIP_JOLT_TRIP_SHARE)
		return SHIP_JOLT_TRIP
	return SHIP_JOLT_NONE

/// Jolts everyone and everything loose aboard for a sudden change of speed: slowing down throws them toward the bow,
/// speeding up toward the stern. Returns the jolt's class.
/datum/overmap_object/ship/proc/jolt(change)
	. = jolt_class(change)
	last_jolt = .
	if(. == SHIP_JOLT_NONE || !shuttle)
		return
	var/aft = shuttle.aft_dir()
	shuttle.jolt(., change < 0 ? turn(aft, 180) : aft, change < 0)

/// The way its nozzles point, which is aft: the way most of them face. Its dir if it has none.
/datum/shuttle/proc/aft_dir()
	var/list/counts = list()
	for(var/obj/structure/shuttle/engine/propulsion/P in shuttle_contents())
		counts["[P.dir]"]++
	. = dir
	var/most = 0
	for(var/D in counts)
		if(counts[D] > most)
			most = counts[D]
			. = text2num(D)

/// Everything aboard, and aboard the ships it carries along
/datum/shuttle/proc/contents_with_carried()
	. = shuttle_contents()
	for(var/datum/shuttle/S in carried_shuttles())
		. += S.shuttle_contents()

/// Knocks about everyone and everything loose aboard, toward `direction`. forward: whether that's toward the bow.
/datum/shuttle/proc/jolt(class, direction, forward)
	for(var/atom/movable/AM in contents_with_carried())
		if(isliving(AM))
			jolt_mob(AM, class, direction, forward)
		else if(isitem(AM))
			jolt_item(AM, class, direction)

/// Whether M rides out a jolt: buckled, in magboots, anchored, flying, or off the floor
/proc/rides_out_jolt(mob/living/M)
	if(M.locked_to || M.anchored || M.flying || !istype(M.loc, /turf/simulated/floor))
		return TRUE
	return M.CheckSlip() == SLIP_HAS_MAGBOOTS

/// A jolt trips M, or throws it a few tiles, unless it rides it out
/proc/jolt_mob(mob/living/M, class, direction, forward)
	if(rides_out_jolt(M))
		shake_camera(M, 3, 1)
		return
	if(class == SHIP_JOLT_THROW)
		shake_camera(M, 6, 2)
		to_chat(M, "<span class='danger'>The ship lurches and throws you [forward ? "forward" : "backward"]!</span>")
		M.Knockdown(3)
		M.throw_at(get_ranged_target_turf(M, direction, SHIP_JOLT_THROW_RANGE), SHIP_JOLT_THROW_RANGE, 1)
	else
		shake_camera(M, 4, 1)
		to_chat(M, "<span class='warning'>The ship lurches and you lose your footing!</span>")
		M.Knockdown(1)

/// A jolt slides a loose item on the floor a tile, or two for a throw, without hurting anyone
/proc/jolt_item(obj/item/I, class, direction)
	if(I.anchored || !istype(I.loc, /turf/simulated/floor))
		return
	step(I, direction)
	if(class == SHIP_JOLT_THROW)
		spawn(2)
			if(I && !I.anchored && istype(I.loc, /turf/simulated/floor))
				step(I, direction)

/// A sudden move the helm didn't make, such as the Odyssey's Recall Jump yanking it into hyperspace. A ship on engines
/// gets no knockdown when it moves (see after_flight()), so it jolts everyone and everything loose aboard instead: toward
/// the stern, or toward the bow if forward.
/datum/shuttle/proc/jolt_on_engines(class, forward = FALSE)
	if(!rides_on_engines())
		return
	var/aft = aft_dir()
	jolt(class, forward ? turn(aft, 180) : aft, forward)

/// Whether this shuttle moves as part of a ship flown on engines, whose jolts replace the knockdown when it moves:
/// that ship itself, one docked at a port aboard it, or one docked alongside that comes along
/datum/shuttle/proc/rides_on_engines()
	if(overmap_ship?.engine_driven)
		return TRUE
	if(active_dock?.state == SDR_STATE_DOCKED && active_dock.target.overmap_ship?.engine_driven && active_dock.target.will_carry_along(src))
		return TRUE
	if(!current_port)
		return FALSE
	for(var/datum/shuttle/S in all_shuttle_datums)
		if(S != src && S.overmap_ship?.engine_driven && (current_port in S.docking_ports_aboard))
			return TRUE
	return FALSE
