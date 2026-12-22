#define JUMP_NONE 0
#define JUMP_COUNTDOWN 1
#define JUMP_COMMITTED 2

var/global/datum/shuttle/odyssey/odyssey_shuttle = new(starting_area = /area/shuttle/odyssey)
var/global/datum/shuttle/odyssey_transfer/odyssey_transfer_shuttle = new(starting_area = /area/shuttle/odyssey_transfer)

/datum/shuttle/odyssey
	name = "NTEV Odyssey"
	cant_leave_zlevel = list()
	dir = EAST
	can_rotate = FALSE
	dockability = SHUTTLE_DOCKING_VISIBLE

	cooldown = 60 SECONDS
	pre_flight_delay = 30 SECONDS
	transit_delay = 120 SECONDS
	transit_timeout = 0 // Disable transit safety recall - shuttle can remain in hyperspace indefinitely
	transit_buffer = 15 // Room for the vox skipjack, which sticks out 15 turfs past the hull at either breach, to ride along
	use_transit = TRANSIT_ALWAYS
	stable = 0
	console_glitch_flights = FALSE // An EMP or a kick, say from a bomb going off aboard, mustn't fly the whole station away (#39588)
	var/bluespace_jump_state = JUMP_NONE
	var/obj/docking_port/destination/dock_centcom
	var/obj/docking_port/destination/outpost_dock
	var/transit_end_time = 0
	var/liftoff_time = 0
	var/transit_destination_name = ""
	var/last_planet_dock_time = 0 //world.time of last time the shuttle docked at or departed a VZ_PLANET port.
	var/engines_jammed = FALSE // Whether the crew was last told the Vox raiders are jamming our engines, see update_engine_jam()

	req_access = list(access_captain)
	fuel_sensor_tags = list("gas_1_sensor", "gas_2_sensor") // Its two filtered gas tanks

/datum/shuttle/odyssey/initialize()
	// Shared with Theseus: the ship's name comes from the map rather than being hardcoded in strings
	follow_ship_name()
	.=..()
	outpost_dock = add_dock(/obj/docking_port/destination/odyssey/outpost)
	add_dock(/obj/docking_port/destination/odyssey/deep_space)
	add_dock(/obj/docking_port/destination/odyssey/dj_sat)
	add_dock(/obj/docking_port/destination/odyssey/derelict)
	dock_centcom = locate(/obj/docking_port/destination/odyssey/centcomm) in all_docking_ports

	var/obj/docking_port/destination/transit/transit = generate_transit_area(src)
	if(transit)
		set_transit_dock(transit)
		transit.areaname = "Hyperspace"
		add_dock(transit)
		// Lower transit turf plane so catwalks and shuttle objects render above hyperspace
		var/datum/virtual_z/tvz = transit.get_virtual_z()
		if(tvz)
			for(var/turf/space/transit/T in tvz.get_turfs())
				T.plane = BELOW_PLATING_PLANE

	var/obj/docking_port/destination/parking = generate_parking_area(src)
	if(parking)
		add_dock(parking)
		parking_port = parking

	// Set up transition channel for parking and space v-levels so they drift between each other
	var/list/datum/virtual_z/deep_space_vlevels = list()
	for(var/datum/virtual_z/vz in map.vLevels)
		if(vz.level_type == VZ_PARKING || vz.level_type == VZ_SPACE)
			deep_space_vlevels += vz

	if(deep_space_vlevels.len)
		var/channel = "[map.nameLong] Deep Space"
		if(!(channel in accessable_v_levels))
			accessable_v_levels[channel] = list()

		for(var/datum/virtual_z/vz in deep_space_vlevels)
			vz.movementJammed = FALSE
			vz.transition_channel = channel
			vz.gps_allowed = TRUE
			vz.teleJammed = VZ_TELEPORTATION_ALLOWED
			vz.update_settings()

	update_outpost_power()

	if(map)
		map.ship_shuttle = src

/datum/shuttle/odyssey/name_after_ship()
	var/old_name = name
	name = map.get_ship_name()
	if(old_name == name)
		return
	// Our deep space parking spot and transit level are named after us too, as is a destination we're announcing
	for(var/obj/docking_port/destination/D in docking_ports)
		D.areaname = replacetext(D.areaname, old_name, name)
	transit_destination_name = replacetext(transit_destination_name, old_name, name)
	for(var/datum/virtual_z/vz in map.getAllVLevels())
		if(vz.linked_shuttle == src)
			vz.name = replacetext(vz.name, old_name, name)

// The port the ship starts the round at. Its name locks when it first leaves here.
/datum/shuttle/odyssey/proc/get_home_port()
	return outpost_dock

/// The ship's home port for messages, with "the": the Orbital Reef on the Odyssey, the NT Outpost on Theseus
/proc/odyssey_home_port_name()
	var/obj/docking_port/destination/D = odyssey_shuttle?.get_home_port()
	return D ? "the [D.areaname]" : "the home port"

/datum/shuttle/odyssey/proc/update_outpost_power()
	var/at_outpost = outpost_dock && current_port == outpost_dock
	for(var/obj/machinery/power/battery/smes/S in shuttle_contents())
		S.external_power_supply = at_outpost

/datum/shuttle/odyssey/after_flight()
	..()
	update_outpost_power()
	var/datum/virtual_z/vz = current_port?.get_virtual_z()
	var/datum/climate/dest_climate = vz ? SSweather.get_climate(vz) : null
	// Re-resolve hull breaches against the new vLevel. A breach left by an explosion in
	// one vLevel is wrong-looking after we move to a different one — vacuum showing
	// through the floor while sitting on dirt, dirt showing through the floor while
	// drifting in space. Mirror /area/shuttle/odyssey/get_base_turf_type()'s logic so
	// the post-move appearance lines up with what fresh explosions would produce now.
	// We only convert turfs that look like exposed-base material (space turfs, or the
	// previous planet's surface still sitting inside a shuttle area), never normal
	// shuttle floors/walls/catwalks.
	var/turf/breach_replacement = null
	if(vz)
		switch(vz.level_type)
			if(VZ_PLANET)
				if(vz.base_turf && vz.base_turf != /turf/space)
					breach_replacement = vz.base_turf
				else if(vz.planet?.default_baseturf)
					breach_replacement = vz.planet.default_baseturf
			if(VZ_TRANSIT)
				breach_replacement = /turf/space/breach
	if(!breach_replacement)
		breach_replacement = /turf/space
	var/list/turf/daylit_turfs = list()
	for(var/turf/T in shuttle_contents())
		// Clean up lingering beach water effects on shuttle turfs after landing
		for(var/obj/effect/beach_water/unsimmed/W in T.vis_contents)
			T.vis_contents -= W
		// Heal/re-expose breaches as appropriate for the new vLevel.
		if(istype(T.loc, /area/shuttle/odyssey) && (T.turf_flags & SHUTTLE_TURF))
			if(should_resurface_breach(T, breach_replacement))
				T = T.ChangeTurf(breach_replacement, allow = 1)
		if(!istype(T.loc, /area/shuttle/odyssey/exterior))
			continue
		// The base shuttle move strips weather/daynight registrations from every
		// shuttle turf. Re-attach them for the exterior deck so it participates
		// in rain, sunset, etc. at the new destination.
		for(var/datum/virtual_z/other in map.vLevels)
			if(other != vz)
				other.daynight_turfs -= T
		// Only every other tile gets a light, like the rest of the level. The lights stay on the
		// ground when the ship leaves, so lighting every tile leaves a bright patch behind.
		if(vz && IsEven(T.x) && IsEven(T.y))
			vz.daynight_turfs |= T
			daylit_turfs += T
		if(dest_climate)
			dest_climate.register_weather_turf(T, TRUE)
	if(daylit_turfs.len)
		SSDayNight.update_turf_lighting(daylit_turfs, vz)
	if(vz && vz.level_type == VZ_PLANET)
		last_planet_dock_time = world.time

/// True if `T` looks like a hull breach (i.e. the turf left behind by destroying a wall
/// or floor) rather than a real shuttle floor/wall the player is meant to walk on, so
/// after_flight() should re-resolve it against the new vLevel's base turf. We treat any
/// space subtype as a breach; on planets we additionally treat /turf/unsimulated/floor
/// (the planetary surface family) inside a shuttle area as a stale breach from a previous
/// planetary docking.
/datum/shuttle/odyssey/proc/should_resurface_breach(turf/T, turf/replacement)
	if(T.type == replacement)
		return FALSE
	if(istype(T, /turf/space))
		return TRUE
	if(istype(T, /turf/unsimulated/floor))
		return TRUE
	return FALSE

/datum/shuttle/odyssey/get_pre_flight_delay()
	// Skip countdown when already in hyperspace
	if(current_port == transit_port)
		return 0
	return ..()

/datum/shuttle/odyssey/animate_liftoff()
	// Skip liftoff when already in hyperspace
	if(current_port == transit_port)
		return
	// Delay liftoff animation to 4 seconds before the pre-flight countdown ends
	spawn(max(1, get_pre_flight_delay() - 4 SECONDS))
		..()

/datum/shuttle/odyssey/animate_landing()
	// Skip landing animation when entering hyperspace
	if(destination_port == transit_port)
		return
	..()

/datum/shuttle/odyssey/actually_travel_to(obj/docking_port/D, obj/machinery/computer/shuttle_control/broadcast, mob/user, eject)
	transit_destination_name = overmap_ship ? overmap_ship.destination_name(D) : capitalize(D.areaname)
	if(transit_port)
		transit_port.areaname = "Hyperspace"
	if(current_port != transit_port)
		captain_announce("The [map.get_ship_name()] will be departing to [transit_destination_name] in [round(get_pre_flight_delay() / 10)] seconds.")
		if(istype(odyssey_transfer_shuttle?.current_port, /obj/docking_port/destination/odyssey_transfer/transfer))
			for(var/obj/machinery/computer/shuttle_control/odyssey_transfer/C in odyssey_transfer_shuttle.control_consoles)
				C.announce("The [map.get_ship_name()] will be departing in [round(get_pre_flight_delay() / 10)] seconds. This shuttle will undock and return to [odyssey_home_port_name()].")
		liftoff_time = world.time + get_pre_flight_delay()
		// Seal the outer port/starboard airlocks before takeoff so nobody gets vented.
		for(var/obj/machinery/door/airlock/A in shuttle_contents())
			if(A.id_tag == "port_ext_airlock" || A.id_tag == "starboard_ext_airlock")
				spawn(0)
					A.close()
	return ..()

/datum/shuttle/odyssey/pre_flight()
	liftoff_time = 0
	if(current_port)
		var/datum/virtual_z/vz = current_port.get_virtual_z()
		if(vz && vz.level_type == VZ_PLANET)
			last_planet_dock_time = world.time
	if(!destination_port)
		return
	// Overmap trips keep transit_end_time and the arrival warning up to date through the on_overmap_* hooks
	if(!overmap_ship?.wants_transit(destination_port) && transit_port && get_transit_delay() && destination_port != transit_port)
		transit_end_time = world.time + get_transit_delay()
		var/dest_name = transit_destination_name
		var/announce_delay = get_transit_delay() - 10 SECONDS
		if(announce_delay > 0)
			spawn(announce_delay)
				if(destination_port)
					captain_announce("The [map.get_ship_name()] will be arriving at [dest_name] in 10 seconds.")
	..()
	// Start periodic engine firing if we're now in hyperspace transit
	if(current_port == transit_port)
		for(var/obj/structure/shuttle/engine/propulsion/odyssey/E in shuttle_contents())
			E.start_hyperspace_firing()

/datum/shuttle/odyssey/complete_flight()
	stop_transit_effects()
	..()

/datum/shuttle/odyssey/on_overmap_flight_abandoned()
	stop_transit_effects()

/// Stops periodic engine firing and the status displays' countdown once the ship is done with hyperspace
/datum/shuttle/odyssey/proc/stop_transit_effects()
	for(var/obj/structure/shuttle/engine/propulsion/odyssey/E in shuttle_contents())
		E.stop_hyperspace_firing()
	transit_end_time = 0
	transit_destination_name = ""

/datum/shuttle/odyssey/handle_failed_landing(obj/docking_port/destination/D)
	var/dest_name = D?.areaname
	. = ..()
	if(!.)
		// The rest of the crew heard the arrival announcement, let them know we're still in hyperspace
		captain_announce("The [map.get_ship_name()] was unable to land at [capitalize(dest_name)]: the landing zone is obstructed. The ship is holding in hyperspace until a new destination is selected.")

/datum/shuttle/odyssey/travel_to(obj/docking_port/D, obj/machinery/computer/shuttle_control/broadcast, mob/user, eject = FALSE)
	if(jump_blocks_travel(D, broadcast, user))
		return 0
	if(raid_blocks_travel(broadcast, user))
		return 0
	return ..()

/// Tells whoever asked if the Recall Jump keeps the ship from heading for D (see jump_refusal()). Returns TRUE if it does.
/datum/shuttle/odyssey/proc/jump_blocks_travel(obj/docking_port/D, obj/machinery/computer/shuttle_control/broadcast, mob/user)
	var/msg = jump_refusal(D)
	if(!msg)
		return FALSE
	if(broadcast)
		broadcast.announce(msg)
	else if(user)
		to_chat(user, "<span class='warning'>[msg]</span>")
	return TRUE

/datum/shuttle/odyssey/overmap_can_plot(obj/docking_port/destination/D, mob/user, obj/machinery/computer/shuttle_control/broadcast)
	return !jump_blocks_travel(D, broadcast, user) && !raid_blocks_travel(broadcast, user)

/datum/shuttle/odyssey/on_overmap_eta(eta)
	transit_end_time = eta > 0 ? world.time + eta : 0

/datum/shuttle/odyssey/on_overmap_arriving(destination_name)
	captain_announce("The [map.get_ship_name()] will be arriving at [destination_name] in 10 seconds.")

/datum/shuttle/odyssey/on_overmap_rerouted(destination_name)
	transit_destination_name = destination_name
	captain_announce("The [map.get_ship_name()] has changed course for [destination_name].")

/datum/shuttle/odyssey/on_overmap_holding(obj/docking_port/destination/D)
	captain_announce("[capitalize(D.areaname)] is occupied. The [map.get_ship_name()] is holding position in hyperspace.")

/datum/shuttle/odyssey/move_to_dock(var/obj/docking_port/D, var/ignore_innacuracy = 0, var/rotate_after = 0)
	// Covers regular flights (pre_flight() moving us into transit), the Recall Jump and admin moves.
	if(D)
		release_transfer_shuttle()
	var/leaving_home = D && D != current_port && current_port && current_port == get_home_port()
	. = ..()
	if(. && leaving_home)
		map.lock_ship_name()

// travel_to() checks the Recall Jump when a flight is asked for, but the jump can start during the departure countdown,
// e.g. when a bomb destroys the bridge communications console. Leaving then would override the jump.
/datum/shuttle/odyssey/flight_refusal(obj/docking_port/D)
	return jump_refusal(D)

/// Why the Recall Jump keeps the ship from heading for D, or null if it doesn't. While the jump charges the ship may only
/// head home, or stay put: under way it can still drop out to deep space, but stopped or docked it can't set
/// out into it, so a ship flown by hand can't spool up from a stop into free flight.
/datum/shuttle/odyssey/proc/jump_refusal(obj/docking_port/D)
	if(bluespace_jump_state == JUMP_COMMITTED)
		return "The Recall Jump is committed. The ship cannot be redirected."
	if(bluespace_jump_state != JUMP_COUNTDOWN || istype(D, /obj/docking_port/destination/odyssey/outpost))
		return null
	if(overmap_ship && D == overmap_ship.parking_port && overmap_ship.state == OVERMAP_SHIP_TRAVELING)
		return null
	return "The Recall Jump is charging. Only [odyssey_home_port_name()] is available as a destination."

/// While the Recall Jump charges or is committed, a ship flown by hand that stops near anywhere but home drops out
/// to deep space instead of arriving there
/datum/shuttle/odyssey/overmap_arrival_refusal(obj/docking_port/destination/D)
	if(bluespace_jump_state == JUMP_NONE || istype(D, /obj/docking_port/destination/odyssey/outpost))
		return null
	if(overmap_ship && D == overmap_ship.parking_port)
		return null
	return "The Recall Jump is [bluespace_jump_state == JUMP_COMMITTED ? "committed" : "charging"]. The ship can only head for [odyssey_home_port_name()]."

/// release_transfer_shuttle() sends the crew transfer shuttle home instead of carrying it along, as long as its home dock is free
/datum/shuttle/odyssey/will_carry_along(datum/shuttle/S)
	var/datum/shuttle/odyssey_transfer/T = odyssey_transfer_shuttle
	if(S == T && T.outpost_dock && (!T.outpost_dock.docked_with || T.outpost_dock.docked_with == T.linked_port))
		return FALSE
	return ..()

/// Whether the ship is parked in deep space and not about to leave, the only time the crew transfer shuttle may dock with it
/datum/shuttle/odyssey/proc/parked_for_transfer()
	var/datum/virtual_z/vz = current_port?.get_virtual_z()
	return !moving && vz?.level_type == VZ_PARKING

/// The crew transfer shuttle only docks with the ship while it is parked in deep space and was never meant to
/// ride along. If it's dragged along it can fail to follow us out of our transit vlevel, get stranded there and
/// have its contents wiped by cleaup_transit_level(). Send it home before the ship moves.
/datum/shuttle/odyssey/proc/release_transfer_shuttle()
	var/datum/shuttle/odyssey_transfer/T = odyssey_transfer_shuttle
	if(!T || !istype(T.current_port, /obj/docking_port/destination/odyssey_transfer/transfer))
		return
	var/obj/docking_port/destination/ship_dock = T.current_port
	T.auto_return_timer = 0
	if(!T.outpost_dock || T.outpost_dock.docked_with)
		message_admins("WARNING: [T.name] is docked to the departing [map.get_ship_name()] but its home dock is unavailable. It will be dragged along with the ship.")
		return
	for(var/obj/machinery/computer/shuttle_control/odyssey_transfer/C in T.control_consoles)
		C.announce("The [map.get_ship_name()] is departing. Emergency undock - returning to [odyssey_home_port_name()].")
	if(!T.move_to_dock(T.outpost_dock))
		message_admins("WARNING: [T.name] failed to undock from the departing [map.get_ship_name()]. It will be dragged along with the ship.")
		return
	log_game("[T.name] ([T.type]) was sent back to [odyssey_home_port_name()] because the [map.get_ship_name()] departed while it was docked.")
	if(T.moving)
		// Cancel whatever flight the transfer shuttle had queued, it's already home.
		ship_dock.stop_warning_lights()
		T.outpost_dock.stop_warning_lights()
		T.destination_port = null
		T.moving = 0
		T.reset_visuals()

/// The Vox raiders' skipjack, if it's docked to our hull (at one of the breaches)
/datum/shuttle/odyssey/proc/docked_skipjack()
	var/datum/shuttle/vox/V = vox_shuttle
	var/obj/docking_port/destination/D = V?.current_port
	if(!D || !V.linked_port || D.docked_with != V.linked_port || !has_area(get_area(D)))
		return null
	return V

/// TRUE while Vox raiders jam our engines: their skipjack is docked to our hull and their raid hasn't run out of time.
/// A skipjack with no raid behind it (spawned by an admin, say) jams nothing.
/datum/shuttle/odyssey/proc/raid_jams_engines()
	if(emergency_shuttle?.departed)
		return FALSE // Our Recall Jump left the raiders behind, see refuses_skipjack()
	if(!docked_skipjack())
		return FALSE
	var/datum/faction/vox_shoal/raid = find_active_faction_by_type(/datum/faction/vox_shoal)
	if(!raid || raid.completed || raid.time_left < 0)
		return FALSE
	return TRUE

/// Tells the crew when the jam starts or lifts, and returns whether it's on. Called whenever the skipjack moves and on
/// every tick of the raid, which is how the jam lifts when the raid runs out of time.
/datum/shuttle/odyssey/proc/update_engine_jam()
	var/jammed = raid_jams_engines()
	if(jammed == engines_jammed)
		return jammed
	engines_jammed = jammed
	if(jammed)
		captain_announce("A hostile vessel has docked with the [map.get_ship_name()] and its docking clamps are jamming our engines. No course can be set while it remains docked.")
		log_game("The Vox skipjack docked with the [map.get_ship_name()], jamming its engines.")
	else if(docked_skipjack())
		captain_announce("The docking clamps of the hostile vessel docked with the [map.get_ship_name()] have given out. Our engines are no longer jammed.")
		log_game("The Vox raiders' jam on the [map.get_ship_name()]'s engines lifted with their skipjack still docked.")
	else
		captain_announce("The hostile vessel has undocked from the [map.get_ship_name()]. Our engines are no longer jammed.")
		log_game("The Vox skipjack undocked from the [map.get_ship_name()], lifting the jam on its engines.")
	return jammed

/// travel_to() refuses every destination while the raiders jam our engines, unless we're holding in hyperspace after a
/// failed landing: the jam mustn't strand us there.
/datum/shuttle/odyssey/proc/raid_blocks_travel(obj/machinery/computer/shuttle_control/broadcast, mob/user)
	if(!update_engine_jam())
		return FALSE
	if(current_port == transit_port)
		return FALSE
	var/msg = "The engines are jammed by the hostile vessel docked with us. No course can be set until it undocks."
	if(broadcast)
		broadcast.announce(msg)
	else if(user)
		to_chat(user, "<span class='warning'>[msg]</span>")
	return TRUE

/// The round-end Recall Jump leaves the raiders' skipjack behind, adrift where we were. Otherwise move_to_dock() would
/// carry it along with us, through our transit level and on to Central Command. A flight to one of our breaches that's
/// still counting down is called off too: refuses_skipjack() only stops new ones.
/datum/shuttle/odyssey/proc/release_skipjack()
	var/datum/shuttle/vox/V = vox_shuttle
	var/obj/docking_port/destination/D = V?.destination_port
	// Not once it's in its own hyperspace, where cancel_flight() can't stop it. The skipjack has none on our maps.
	if(D && (!V.transit_port || V.current_port != V.transit_port) && refuses_skipjack(D))
		V.cancel_flight()
		for(var/obj/machinery/computer/shuttle_control/C in V.control_consoles)
			C.announce("Flight to [D.areaname] called off: the [map.get_ship_name()] is making its Recall Jump.")
		log_game("[V.name] ([V.type])'s flight to [D.areaname] was called off by the [map.get_ship_name()]'s Recall Jump.")

	V = docked_skipjack()
	if(!V)
		return
	cast_off_docked_shuttle(V, "the [map.get_ship_name()] is making its Recall Jump")
	log_game("[V.name] ([V.type]) was undocked from the [map.get_ship_name()] before its Recall Jump.")
	engines_jammed = FALSE // We're leaving, the crew doesn't need to hear that the jam lifted

/// Once our Recall Jump has started, the raiders' skipjack can't dock at our breaches (D) again. release_skipjack()
/// left it behind, and docking again would carry it along to Central Command.
/datum/shuttle/odyssey/proc/refuses_skipjack(obj/docking_port/D)
	if(!emergency_shuttle?.departed || !D)
		return FALSE
	return has_area(get_area(D))

/obj/item/weapon/circuitboard/shuttle_control/odyssey
	build_path = /obj/machinery/computer/shuttle_control/odyssey

// Things named after the ship follow_ship_name() when they're made: BYOND doesn't allow non-constant strings at
// type level, and the ship can be renamed during the round.
/obj/item/weapon/circuitboard/shuttle_control/odyssey/New()
	..()
	follow_ship_name()

/obj/item/weapon/circuitboard/shuttle_control/odyssey/name_after_ship()
	name = "Circuit board ([map.get_ship_name()] Shuttle Control)"
	desc = "A circuit board for running the [map.get_ship_name()]'s shuttle control computer."

/obj/machinery/computer/shuttle_control/odyssey
	circuit = "/obj/item/weapon/circuitboard/shuttle_control/odyssey"

/obj/machinery/computer/shuttle_control/odyssey/New()
	link_to(odyssey_shuttle)
	.=..()
	follow_ship_name()

/obj/machinery/computer/shuttle_control/odyssey/name_after_ship()
	name = "[map.get_ship_name()] shuttle control computer"

/obj/docking_port/destination/odyssey/outpost
	areaname = "NT Outpost"

/obj/docking_port/destination/odyssey/deep_space
	areaname = "deep space"

/obj/docking_port/destination/odyssey/dj_sat
	areaname = "abandoned dj satellite"

/obj/docking_port/destination/odyssey/derelict
	areaname = "derelict space station"

/obj/docking_port/destination/odyssey/centcomm
	areaname = "Central Command"

/obj/machinery/status_display/odyssey
	name = "shuttle status display"

/obj/machinery/status_display/odyssey/update()
	// Shuttle transit countdown takes priority
	if(odyssey_shuttle && odyssey_shuttle.transit_end_time > world.time)
		var/timeleft = max(0, round((odyssey_shuttle.transit_end_time - world.time) / 10, 1))
		update_display("TRNST", "[add_zero(num2text((timeleft / 60) % 60), 2)]:[add_zero(num2text(timeleft % 60), 2)]")
		return
	// Pre-flight liftoff countdown
	if(odyssey_shuttle && odyssey_shuttle.liftoff_time > world.time)
		var/timeleft = max(0, round((odyssey_shuttle.liftoff_time - world.time) / 10, 1))
		update_display("DEPART", "[add_zero(num2text((timeleft / 60) % 60), 2)]:[add_zero(num2text(timeleft % 60), 2)]")
		return
	// Recall Jump countdown
	if(emergency_shuttle && emergency_shuttle.online)
		var/line2 = emergency_shuttle.get_shuttle_timer()
		if(length(line2) > 5)
			line2 = "Error"
		update_display("-JUMP", line2)
		return
	..()

/datum/shuttle/odyssey_transfer
	name = "odyssey transfer shuttle"
	dir = SOUTH
	can_rotate = TRUE
	dockability = SHUTTLE_DOCKING_VISIBLE
	var/obj/docking_port/destination/odyssey_transfer/nt_outpost/outpost_dock
	var/auto_return_timer = 0

/datum/shuttle/odyssey_transfer/initialize()
	follow_ship_name()
	.=..()
	add_dock(/obj/docking_port/destination/odyssey_transfer/transfer)
	add_dock(/obj/docking_port/destination/odyssey_transfer/nt_outpost)
	outpost_dock = locate(/obj/docking_port/destination/odyssey_transfer/nt_outpost) in docking_ports

/datum/shuttle/odyssey_transfer/name_after_ship()
	name = "[map.get_ship_name()] transfer shuttle"

// The transfer shuttle shares the starboard airlock with the dynamic docking port there, so it won't fly to its dock while
// another shuttle is docked at, or approaching, that port
/datum/shuttle/odyssey_transfer/travel_to(var/obj/docking_port/D, var/obj/machinery/computer/shuttle_control/broadcast = null, var/mob/user, var/eject = FALSE)
	if(istype(D, /obj/docking_port/destination/odyssey_transfer/transfer) && odyssey_starboard_port_in_use())
		var/message = "Another shuttle is docked at the [map.get_ship_name()]'s starboard airlock. Wait until it leaves."
		if(broadcast)
			broadcast.announce(message)
		else if(user)
			to_chat(user, message)
		return 0
	return ..()

/datum/shuttle/odyssey_transfer/after_flight()
	..()
	if(istype(current_port, /obj/docking_port/destination/odyssey_transfer/transfer))
		// Arrived just as the ship is departing (or after it left deep space)? Don't ride along, go straight home.
		if(odyssey_shuttle && !odyssey_shuttle.parked_for_transfer())
			odyssey_shuttle.release_transfer_shuttle()
			return
		for(var/obj/machinery/computer/shuttle_control/odyssey_transfer/C in control_consoles)
			C.announce("Docked with the [map.get_ship_name()]. Auto-return to [odyssey_home_port_name()] in 60 seconds.")
		auto_return_timer = world.time + 60 SECONDS
		spawn(60 SECONDS)
			if(auto_return_timer && world.time >= auto_return_timer && istype(current_port, /obj/docking_port/destination/odyssey_transfer/transfer) && outpost_dock)
				travel_to(outpost_dock)
				auto_return_timer = 0

/// The shuttle may only set out for the ship while it is parked in deep space (see try_move() below).
/// If the ship sets off while the shuttle is on its way, the shuttle turns back to the port it left.
/datum/shuttle/odyssey_transfer/overmap_stop_chasing(datum/overmap_object/ship/chased)
	if(!odyssey_shuttle || chased.shuttle != odyssey_shuttle || odyssey_shuttle.parked_for_transfer())
		return null
	if(odyssey_shuttle.moving)
		return "The [map.get_ship_name()] is departing."
	return "The [map.get_ship_name()] has left deep space."

/obj/docking_port/destination/odyssey_transfer/transfer/New()
	..()
	follow_ship_name()

/obj/docking_port/destination/odyssey_transfer/transfer/name_after_ship()
	areaname = "[map.get_ship_name()] Crew Transfer Dock"

/obj/docking_port/destination/odyssey_transfer/nt_outpost/New()
	..()
	follow_ship_name()

/obj/docking_port/destination/odyssey_transfer/nt_outpost/name_after_ship()
	areaname = odyssey_transfer_landing_zone_name()

/proc/odyssey_transfer_landing_zone_name()
	return "[map.get_ship_name()] Crew Transfer Shuttle Landing Zone"

// Docking lights find their dock by its areaname, which here is named after the ship
/obj/machinery/docklight/odyssey_transfer
	name = "Transfer Shuttle Docking Light"

/obj/machinery/docklight/odyssey_transfer/New()
	..()
	follow_ship_name()

/obj/machinery/docklight/odyssey_transfer/name_after_ship()
	id_tag = odyssey_transfer_landing_zone_name()

// Dynamic docking port on the starboard airlock, where the transfer shuttle docks too. It takes visiting shuttles only while
// the transfer shuttle isn't docked at, or flying to, its dock there.
/obj/docking_port/shuttle/dynamic/odyssey_starboard
	name = "starboard airlock docking port"

/obj/docking_port/shuttle/dynamic/odyssey_starboard/allows_shuttle(datum/shuttle/S)
	if(!..())
		return FALSE
	if(S == odyssey_transfer_shuttle)
		return FALSE // It docks here through its own port
	return !odyssey_transfer_dock_in_use()

// TRUE while the transfer shuttle is docked at, or flying to, its dock on the starboard airlock
/proc/odyssey_transfer_dock_in_use()
	var/datum/shuttle/T = odyssey_transfer_shuttle
	if(!T)
		return FALSE
	return istype(T.current_port, /obj/docking_port/destination/odyssey_transfer/transfer) || istype(T.destination_port, /obj/docking_port/destination/odyssey_transfer/transfer)

// TRUE while a shuttle is docked at, or approaching, the dynamic docking port on the starboard airlock
/proc/odyssey_starboard_port_in_use()
	if(!odyssey_shuttle)
		return FALSE
	for(var/obj/docking_port/shuttle/dynamic/odyssey_starboard/P in odyssey_shuttle.dynamic_ports)
		if(P.reserved_by)
			return TRUE
	return FALSE

/obj/machinery/computer/shuttle_control/odyssey_transfer
	icon_state = "syndishuttle"

/obj/machinery/computer/shuttle_control/odyssey_transfer/New()
	link_to(odyssey_transfer_shuttle)
	.=..()
	follow_ship_name()

/obj/machinery/computer/shuttle_control/odyssey_transfer/name_after_ship()
	name = "[map.get_ship_name()] Crew Transfer Shuttle control computer"

/obj/machinery/computer/shuttle_control/odyssey_transfer/try_move(mob/user)
	if(istype(selected_port, /obj/docking_port/destination/odyssey_transfer/transfer))
		var/datum/virtual_z/odyssey_vz = odyssey_shuttle?.current_port?.get_virtual_z()
		if(!odyssey_vz || odyssey_vz.level_type != VZ_PARKING)
			announce("The [map.get_ship_name()] is not in deep space. Transfer shuttle cannot dock with the [map.get_ship_name()].")
			return
		if(odyssey_shuttle.moving)
			announce("The [map.get_ship_name()] is preparing to depart. Transfer shuttle cannot dock with the [map.get_ship_name()].")
			return
	return ..()

/obj/item/weapon/circuitboard/communications/odyssey
	build_path = /obj/machinery/computer/communications/odyssey

// On this map every communications board builds the ship's bridge console
/obj/item/weapon/circuitboard/communications/New()
	..()
	if(build_path == /obj/machinery/computer/communications)
		build_path = /obj/machinery/computer/communications/odyssey
	if(build_path == /obj/machinery/computer/communications/odyssey)
		follow_ship_name()

/obj/item/weapon/circuitboard/communications/name_after_ship()
	name = "Circuit board ([map.get_ship_name()] Bridge Communications)"
	desc = "A circuit board for running the [map.get_ship_name()] bridge communications console."

/obj/machinery/computer/communications/odyssey
	circuit = "/obj/item/weapon/circuitboard/communications/odyssey"
	ignore_station_z_check = TRUE

/obj/machinery/computer/communications/odyssey/Topic(href, href_list)
	if(href_list && href_list["operation"] == "cancelshuttle" && (authenticated || isAdminGhost(usr)))
		if(!map.linked_to_centcomm && !isAdminGhost(usr))
			to_chat(usr, "<span class='danger'>Error: No connection can be made to central command.</span>")
			return
		if(issilicon(usr))
			return
		if(istype(usr, /mob/living/simple_animal/hostile/pulse_demon))
			to_chat(usr, "<span class='warning'>This machinery resists your hijacking attempt!</span>")
			return FALSE
		usr.set_machine(src)
		var/response = alert("Are you sure you wish to cancel the Recall Jump?", "Confirm", "Yes", "No")
		if(response != "Yes")
			return
		if(!emergency_shuttle.online || emergency_shuttle.direction != EMERGENCY_SHUTTLE_GOING_TO_STATION)
			to_chat(usr, "<span class='warning'>There is no jump in progress to cancel.</span>")
			return
		if(istype(emergency_shuttle, /datum/emergency_shuttle/odyssey))
			if(odyssey_shuttle?.bluespace_jump_state == JUMP_COMMITTED)
				to_chat(usr, "<span class='warning'>The Recall Jump is already committed and cannot be cancelled.</span>")
				return
		emergency_shuttle.recall()
		log_game("[key_name(usr)] has cancelled the Recall Jump.")
		message_admins("[key_name_admin(usr)] has cancelled the Recall Jump.", 1)
		if(!isobserver(usr))
			shuttle_log += "\[[worldtime2text()]] Cancelled from [get_area(usr)] ([usr.x-get_world_x_offset(usr.vz())], [usr.y-get_world_y_offset(usr.vz())], [usr.vz()])."
		setMenuState(usr, COMM_SCREEN_MAIN)
		return
	return ..()

/obj/machinery/computer/communications/odyssey/proc/trigger_bluespace_jump()
	if(!emergency_shuttle || emergency_shuttle.online || emergency_shuttle.departed || emergency_shuttle.shutdown)
		return
	emergency_shuttle.incall()
	captain_announce("The [map.get_ship_name()]'s bridge communications array has been destroyed; Central Command cannot authorize continued exploration operations. Automated emergency protocol engaged: the Recall Jump is now charging for immediate return to Central Command.")
	log_game("Communications Console destroyed. Recall Jump initiated.")
	message_admins("Communications Console destroyed. Recall Jump initiated.", 1)

/obj/machinery/computer/communications/odyssey/set_broken()
	. = ..()
	if(.)
		trigger_bluespace_jump()

/obj/machinery/computer/communications/odyssey/Destroy()
	if(!(stat & BROKEN))
		trigger_bluespace_jump()
	return ..()

// Odyssey-specific emergency shuttle controller
// Instead of calling a separate escape shuttle, the Odyssey itself performs a Recall Jump to CentComm

#define ODYSSEY_TRANSIT_TIME 90 // 90 seconds in transit

/datum/emergency_shuttle/odyssey
	var/obj/effect/overlay/bluespacify/bs_overlay // Single shared overlay instance
	var/comms_down_since = 0 // world.time since nobody aboard could call the Recall Jump, 0 while someone can. See check_comms_outage().
	var/comms_outage_delay = 5 MINUTES // Longer than a grid check, which cuts the power for up to 4 minutes

// Nobody aboard can call the Recall Jump when no communications console works and no AI is awake. Destroying or
// breaking the bridge console starts the jump at once (trigger_bluespace_jump()), but a console that loses its power,
// say to the explosion that wrecked the engine, can't call it either. If that lasts comms_outage_delay, the jump
// starts by itself, so the round can still end. Bring a console back and it can cancel the jump as usual.
// It's called like any crew call, so whatever would refuse one holds it too (the start-of-round grace period, no link
// to Central Command, a faction's lockdown). It's tried again every tick until it goes through or a console is back.
/datum/emergency_shuttle/odyssey/proc/check_comms_outage()
	if(online || departed || shutdown || location != SHUTTLE_ON_STANDBY || !world.has_round_started() || jump_caller_available())
		comms_down_since = 0
		return
	if(!comms_down_since)
		comms_down_since = world.time
		return
	if(world.time - comms_down_since < comms_outage_delay)
		return
	call_shuttle_proc(null, "Contact with the [map.get_ship_name()]'s bridge has been lost for [round(comms_outage_delay / (1 MINUTES))] minutes. Automated emergency protocol engaged.")

// Whether a communications console or an AI aboard could call the Recall Jump right now.
// Only the ship's own areas count: the home port's console and Central Command's share the ship's z-level.
/datum/emergency_shuttle/odyssey/proc/jump_caller_available()
	if(!odyssey_shuttle)
		return TRUE
	for(var/obj/machinery/computer/communications/C in communications_consoles)
		if(isturf(C.loc) && odyssey_shuttle.has_area(get_area(C)) && !(C.stat & (BROKEN|NOPOWER|FORCEDISABLE)))
			return TRUE
	for(var/mob/living/silicon/ai/A in player_list)
		if(!A.stat && A.client && isturf(A.loc) && odyssey_shuttle.has_area(get_area(A)))
			return TRUE
	return FALSE

/datum/emergency_shuttle/odyssey/get_linked_port()
	return odyssey_shuttle ? odyssey_shuttle.linked_port : null

// Admin panel overrides
/datum/emergency_shuttle/odyssey/uses_escape_pods()
	return FALSE

/datum/emergency_shuttle/odyssey/supports_phase(phase)
	if(phase == "station")
		return FALSE
	return ..()

/datum/emergency_shuttle/odyssey/manages_shuttle_docks()
	return FALSE

/datum/emergency_shuttle/odyssey/panel_title()
	return "Recall Jump Control ([map.get_ship_name()])"

/datum/emergency_shuttle/odyssey/get_panel_jump_turf()
	if(odyssey_shuttle?.linked_area?.area_turfs?.len)
		return pick(odyssey_shuttle.linked_area.area_turfs)
	return null

/datum/emergency_shuttle/odyssey/get_status_label()
	switch(location)
		if(SHUTTLE_ON_STANDBY)
			switch(direction)
				if(EMERGENCY_SHUTTLE_RECALLED)
					return "<b>Recall Jump cancelled</b> (returning to standby)"
				if(EMERGENCY_SHUTTLE_STANDBY)
					return "<b>Idle</b> (engines cold)"
				if(EMERGENCY_SHUTTLE_GOING_TO_STATION)
					return "<b>Charging engines</b> (countdown to Recall Jump)"
				if(EMERGENCY_SHUTTLE_GOING_TO_CENTCOMM)
					return "<b>Recall Jump in progress</b> (en route to Central Command)"
		if(SHUTTLE_ON_CENTCOM)
			return "<b>Docked at Central Command</b> (round ended)"
	return "<b>Unknown</b>"

/datum/emergency_shuttle/odyssey/process()
#if !UNIT_TESTS_AUTORUN // Tests unpower consoles and move the ship; a jump starting partway through would upset them
	check_comms_outage()
#endif
	if(!online || shutdown)
		return

	var/timeleft = timeleft()
	if(timeleft > 1e5)
		timeleft = 0
	if(timeleft < 0)
		timeleft = 0

	if(timeleft > 6)
		warmup_sound = 0

	// Update the odyssey shuttle's jump state based on time remaining
	if(direction == EMERGENCY_SHUTTLE_GOING_TO_STATION)
		if(timeleft > 120) // More than 2 min left - can still cancel, can fly to outpost
			odyssey_shuttle.bluespace_jump_state = JUMP_COUNTDOWN
		else if(timeleft > 0) // 2 min or less - committed, no flying
			odyssey_shuttle.bluespace_jump_state = JUMP_COMMITTED

	switch(location)
		if(SHUTTLE_ON_STANDBY)

			// --- Odyssey is in transit to centcom (3 min phase) ---
			if(direction == EMERGENCY_SHUTTLE_GOING_TO_CENTCOMM)
				if(timeleft <= 0)
					// Arrived at centcom
					shuttle_phase("centcom", 0)
					hyperspace_sounds("end")
					return 1

				// Engine exhaust during transit
				for(var/obj/structure/shuttle/engine/propulsion/P in odyssey_shuttle.firing_nozzles())
					spawn()
						P.shoot_exhaust(backward = 3)
				return 0

			// --- Shuttle recalled back to centcom ---
			if(timeleft > timelimit)
				online = 0
				direction = 0
				endtime = null
				odyssey_shuttle.bluespace_jump_state = JUMP_NONE
				return 0

			else if((fake_recall != 0) && (timeleft <= fake_recall))
				recall()
				fake_recall = 0
				return 0

			// --- Timer hit zero: begin the Recall Jump ---
			else if(timeleft <= 0)
				shuttle_phase("transit", 0)
				return 1

		// SHUTTLE_ON_STATION is unused for Odyssey - the ship IS the station

	return 0

/datum/emergency_shuttle/odyssey/incall(coeff = 1)
	if(shutdown)
		return
	if((!universe.OnShuttleCall(null) || deny_shuttle) && alert == 1)
		return
	if(endtime)
		setdirection(EMERGENCY_SHUTTLE_GOING_TO_STATION)
	else
		settimeleft(300 * coeff) // 5 minutes
		online = 1
		setdirection(EMERGENCY_SHUTTLE_GOING_TO_STATION)
		if(always_fake_recall)
			fake_recall = rand(150, 250)
	if(alert == 0)
		for(var/area/A in areas)
			if(istype(A, /area/hallway))
				A.readyalert()

/datum/emergency_shuttle/odyssey/recall()
	if(shutdown)
		return
	if(!can_recall)
		return
	if(direction == EMERGENCY_SHUTTLE_GOING_TO_STATION)
		var/timeleft = timeleft()
		if(alert == 0)
			if(timeleft >= 300)
				return
			command_alert(/datum/command_alert/emergency_shuttle_recalled)
			setdirection(EMERGENCY_SHUTTLE_RECALLED)
			online = 1
			odyssey_shuttle.bluespace_jump_state = JUMP_NONE
			for(var/area/A in areas)
				if(istype(A, /area/hallway))
					A.readyreset()
			return
		else
			captain_announce("The Recall Jump has been cancelled.")
			setdirection(EMERGENCY_SHUTTLE_RECALLED)
			online = 1
			odyssey_shuttle.bluespace_jump_state = JUMP_NONE
			return

/datum/emergency_shuttle/odyssey/shuttle_phase(phase, casual = 1)
	switch(phase)
		if("station")
			message_admins("Emergency shuttle panel: 'move to station' is not applicable for the Odyssey Recall Jump.")
			return

		if("transit")
			// Move Odyssey to its transit port
			location = SHUTTLE_ON_STANDBY
			departed = 1
			direction = EMERGENCY_SHUTTLE_GOING_TO_CENTCOMM
			settimeleft(ODYSSEY_TRANSIT_TIME)

			command_alert(/datum/command_alert/emergency_shuttle_left)
			vote_preload()

			odyssey_shuttle.bluespace_jump_state = JUMP_COMMITTED

			// Leave the raiders' skipjack behind instead of dragging it along
			odyssey_shuttle.release_skipjack()

			// Close doors
			for(var/obj/machinery/door/unpowered/shuttle/D in odyssey_shuttle.shuttle_contents())
				spawn(0)
					D.close()
					D.locked = 1

			// Fire engines
			for(var/obj/structure/shuttle/engine/propulsion/P in odyssey_shuttle.firing_nozzles())
				spawn()
					P.shoot_exhaust(backward = 3)

			// The jump takes over from any overmap course, and calls off a departure that hasn't left: one counting
			// down, or warm and waiting for the helm to throttle up
			if(odyssey_shuttle.overmap_ship?.state == OVERMAP_SHIP_TRAVELING)
				odyssey_shuttle.overmap_ship.cancel_travel() // Stops the engines too, see on_overmap_flight_abandoned()
			else
				odyssey_shuttle.overmap_ship?.cancel_departure()

			// Move to transit
			if(odyssey_shuttle.current_port != odyssey_shuttle.transit_port && !odyssey_shuttle.move_to_dock(odyssey_shuttle.transit_port, 0, turn(odyssey_shuttle.dir, 180)))
				message_admins("WARNING: THE ODYSSEY COULDN'T MOVE TO TRANSIT! PANIC PANIC PANIC")
			else
				odyssey_shuttle.jolt_on_engines(SHIP_JOLT_THROW) // Yanked into hyperspace

			hyperspace_sounds("progression")

			// Add bluespacify overlay to all hyperspace turfs in transit VZ
			if(odyssey_shuttle.transit_port)
				var/datum/virtual_z/transit_vz = odyssey_shuttle.transit_port.get_virtual_z()
				if(transit_vz)
					bs_overlay = new /obj/effect/overlay/bluespacify()
					bs_overlay.plane = FLOAT_PLANE // Render at transit turf's plane so it stays below catwalks and shuttle objects
					for(var/turf/space/transit/T in transit_vz.get_turfs())
						T.vis_contents += bs_overlay

			// Switch all sound systems on the shuttle to the emergency shuttle frequency and play music
			for(var/obj/machinery/media/receiver/boombox/wallmount/R in odyssey_shuttle.shuttle_contents())
				R.disconnect_frequency()
				R.media_frequency = 953
				R.connect_frequency()
			spawn()
				for(var/obj/machinery/media/jukebox/superjuke/shuttle/SJ in machines)
					SJ.playing = 1
					SJ.update_music()
					SJ.update_icon()

		if("centcom")
			vote_preload()
			location = EMERGENCY_SHUTTLE_GOING_TO_CENTCOMM

			// Sell items the crew brought
			for(var/atom/movable/MA in odyssey_shuttle.shuttle_contents())
				if(MA.anchored && !ismecha(MA))
					continue
				if(istype(MA, /obj/structure/closet/crate))
					for(var/obj/A in MA)
						SSsupply_shuttle.SellObjToOrders(A, 1, TRUE)
				else
					SSsupply_shuttle.SellObjToOrders(MA, 0, TRUE)

				for(var/datum/centcomm_order/O in SSsupply_shuttle.centcomm_orders)
					O.cargo_contribution = 0
					if(O.CheckFulfilled())
						if(!istype(O, /datum/centcomm_order/per_unit))
							O.Pay()
						SSsupply_shuttle.centcomm_orders.Remove(O)
						for(var/obj/machinery/computer/supplycomp/S in SSsupply_shuttle.supply_consoles)
							S.say("Central Command request fulfilled!")
							playsound(S, 'sound/machines/info.ogg', 50, 1)

			if(ticker)
				ticker.mode.ShuttleDocked(2)

			// Get the heatmap before the shuttle moves to Centcomm to remove noise
			var/datum/virtual_z/current_vz = odyssey_shuttle.current_port?.get_virtual_z()
			if(current_vz)
				heatmap_snapshot = string_heatmap(current_vz)

			// Move Odyssey to centcom dock
			odyssey_shuttle.open_all_doors()
			if(!odyssey_shuttle.move_to_dock(odyssey_shuttle.dock_centcom, 0, odyssey_shuttle.dir))
				message_admins("WARNING: THE ODYSSEY COULDN'T MOVE TO CENTCOMM! PANIC PANIC PANIC")

			// Unbolt and open the starboard airlocks
			for(var/obj/machinery/door/airlock/A in odyssey_shuttle.shuttle_contents())
				if(A.id_tag == "starboard_int_airlock" || A.id_tag == "starboard_ext_airlock")
					spawn(0)
						A.locked = 0
						A.open(1)

			online = 0

/datum/emergency_shuttle/odyssey/hyperspace_sounds(phase)
	var/frequency = get_rand_frequency()
	switch(phase)
		if("progression")
			for(var/mob/M in player_list)
				if(M && M.client)
					var/turf/M_turf = get_turf(M)
					if(M_turf.z == odyssey_shuttle.linked_port.z)
						M.playsound_local(odyssey_shuttle.linked_port, 'sound/machines/hyperspace_progress.ogg', 75 - (get_dist(odyssey_shuttle.linked_port, M_turf) * 2), 1, frequency, falloff = 5)
		if("end")
			for(var/mob/M in player_list)
				if(M && M.client)
					var/turf/M_turf = get_turf(M)
					if(M_turf.z == odyssey_shuttle.linked_port.z)
						M.playsound_local(odyssey_shuttle.linked_port, 'sound/machines/hyperspace_end.ogg', 75 - (get_dist(odyssey_shuttle.linked_port, M_turf) * 2), 1, frequency, falloff = 5)

/turf/space/transit/Entered(atom/movable/A, atom/OldLoc)
	if(isliving(A) && !isobserver(A))
		var/datum/virtual_z/transit_v = src.v
		if(transit_v && transit_v.level_type == VZ_TRANSIT)
			var/datum/emergency_shuttle/odyssey/ES = emergency_shuttle
			if(istype(ES) && ES.bs_overlay)
				A.visible_message("<span class='warning'>\The [A] is engulfed by crackling bluespace energy and flashes out of existence!</span>",\
					"<span class='danger'>You pass beyond the ship's protective field. Raw bluespace energy tears through you at the molecular level. There is a brilliant flash, and then nothing.</span>",\
					"<span class='warning'>You hear a deafening crack of displaced energy.</span>")
				playsound(src, 'sound/effects/supermatter.ogg', 50, 1)
				A.supermatter_act(src)
				return
			var/list/datum/virtual_z/destinations = list()
			for(var/datum/virtual_z/vz in map.vLevels)
				if((vz.level_type == VZ_PARKING || vz.level_type == VZ_SPACE) && !vz.movementJammed)
					destinations += vz
			if(destinations.len)
				var/datum/virtual_z/dest = pick(destinations)
				for(var/i = 1 to 50)
					var/tx = rand(dest.x_min + TRANSITIONEDGE, dest.x_max - TRANSITIONEDGE)
					var/ty = rand(dest.y_min + TRANSITIONEDGE, dest.y_max - TRANSITIONEDGE)
					var/turf/T = locate(tx, ty, dest.z())
					if(istype(T, /turf/space) && !istype(T, /turf/space/transit) && !istype(T, /turf/unsimulated/border))
						to_chat(A, "<span class='warning'>You are violently thrown out of hyperspace!</span>")
						var/mob/living/L = A
						transit_v.mob_exited(L)
						A.forceMove(T)
						dest.mob_entered(L)
						return
	..()

// Hyperspace that doesn't teleport people; used for breaches on shuttles.
/turf/space/breach
	name = "exposed bluespace"
	desc = "A swirling void where the ship's hull used to be. Looking at it makes your eyes ache."
	plane = TURF_PLANE
	var/pushdirection = EAST
	/// Flickers with the hyperspace around the ship (see /turf/space/transit)
	var/speed_band = HYPERSPACE_FAST

/turf/space/breach/set_speed_band(band)
	if(speed_band == band)
		return
	speed_band = band
	update_icon()

/turf/space/breach/New()
	..()
	update_icon()

/turf/space/breach/initialize()
	if(loc)
		var/area/A = loc
		A.area_turfs += src
	update_icon()

/turf/space/breach/update_icon()
	var/dira = "ns"
	var/i = 1
	var/area/A = loc
	if(!istype(A))
		pushdirection = null
	else
		pushdirection = null
		for(var/datum/shuttle/S in shuttles)
			if(S.has_area(A))
				pushdirection = S.dir
				break

	switch(pushdirection)
		if(NORTH, SOUTH)
			dira = "ns"
			i = 1 + (abs((x ^ 2) - y) % 15)
		if(EAST, WEST)
			dira = "ew"
			i = 1 + (((y ^ 2) + x) % 15)
		else
			icon_state = "black"
			return
	icon_state = speedspace_state(dira, i, speed_band)

/datum/map_element/dungeon/vox_shuttle
	name = "Vox Shuttle"
	file_path = "maps/odyssey/voxshuttle.dmm"
	unique = TRUE

/obj/docking_port/destination/vox/starboard_breach/New()
	..()
	follow_ship_name()

/obj/docking_port/destination/vox/starboard_breach/name_after_ship()
	areaname = "breach into the [map.get_ship_name()] from the starboard side"

/obj/docking_port/destination/vox/port_breach/New()
	..()
	follow_ship_name()

/obj/docking_port/destination/vox/port_breach/name_after_ship()
	areaname = "breach into the [map.get_ship_name()] from the port side"

/datum/shuttle/vox/initialize()
	.=..()
	add_dock(/obj/docking_port/destination/vox/starboard_breach)
	add_dock(/obj/docking_port/destination/vox/port_breach)
	destroy_everything = 1

// The skipjack left behind by the Recall Jump can't fly back to the ship's breaches
/datum/shuttle/vox/travel_to(obj/docking_port/D, obj/machinery/computer/shuttle_control/broadcast, mob/user, eject = FALSE)
	if(odyssey_shuttle?.refuses_skipjack(D))
		var/msg = "The [map.get_ship_name()] is making its Recall Jump and can't be boarded."
		if(broadcast)
			broadcast.announce(msg)
		else if(user)
			to_chat(user, "<span class='warning'>[msg]</span>")
		return 0
	return ..()

// Docking at one of our breaches jams the ship's engines, leaving lifts the jam
/datum/shuttle/vox/after_flight()
	. = ..()
	odyssey_shuttle?.update_engine_jam()

// The jam also lifts when the raid runs out of time
/datum/faction/vox_shoal/process()
	. = ..()
	odyssey_shuttle?.update_engine_jam()

#undef ODYSSEY_TRANSIT_TIME
#undef JUMP_NONE
#undef JUMP_COUNTDOWN
#undef JUMP_COMMITTED
