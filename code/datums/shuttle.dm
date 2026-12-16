#define NO_TRANSIT 0 //Don't use transit areas
#define TRANSIT_ACROSS_Z_LEVELS 1 //Only use transit areas if moving to another z-level
#define TRANSIT_ALWAYS 2 //Always use transit areas
#define CHEAP_TRANSIT 3 //Only use transit areas when moving to another z-level, with free travel between the station and roid

//Whether this shuttle can be linked to a shuttle control console.
#define LINK_FREE 0
#define LINK_PASSWORD_ONLY 1
#define LINK_FORBIDDEN 2

//Whether the shuttle destroys stuff it collides with, or displaces it
#define COLLISION_DESTROY 0
#define COLLISION_DISPLACE 1 //this is same as COLLISION_DISPLACE as for now

//One of these values is returned at initialize()
#define INIT_SUCCESS	1 //everything is good
#define INIT_NO_AREA	2 //can't find starting area
#define INIT_NO_PORT	3 //can't find shuttle's docking port
#define INIT_NO_START	4 //shuttle's docking port isn't connected to a destination port

/datum/shuttle
	var/name = "shuttle"

	//List of ALL docking ports the shuttle can move to
	var/list/docking_ports = list()

	// Shuttle-to-shuttle docking, see code/datums/docking.dm
	var/dockability = SHUTTLE_DOCKING_PROHIBITED
	var/auto_accept_requests = FALSE
	var/datum/shuttle_dock_request/pending_request = null // Request awaiting an answer, sent or received
	var/datum/shuttle_dock_request/active_dock = null // Our accepted request to dock at another shuttle, while on the way or docked
	var/datum/shuttle_dock_request/rendezvous_request = null // An agreed rendezvous with another shuttle, sent or received, while both fly to the point
	var/list/visiting_requests = list() // Accepted requests of shuttles on their way to us or docked with us
	var/list/dynamic_ports = list() // Dynamic docking ports aboard. Set up by initialize().
	var/list/temporary_destinations = list() // Destination ports made for our docks. Each is deleted once we leave it.

	//The shuttle's main area - it contains the linked_port
	var/area/linked_area

	//All areas that compose this shuttle (for multi-area shuttles)
	var/list/linked_areas = list()

	//The shuttle's linked shuttle docking port - essential
	var/obj/docking_port/shuttle/linked_port

	//The shuttle's current location
	var/obj/docking_port/destination/current_port

	//The shuttle's transit location
	var/obj/docking_port/destination/transit_port

	//The shuttle's destination
	var/obj/docking_port/destination/destination_port

	//List of ALL docking ports on the shuttle. Setup at initialize(), the shuttle can only move docking ports in this list
	//(which means those which are placed in the shuttle's area on the map). This exists to prevent shuttles from moving on top
	//of another docking port and then moving it away
	var/list/docking_ports_aboard = list()

	var/use_transit = TRANSIT_ACROSS_Z_LEVELS

	var/dir = NORTH

	var/can_rotate = 1

	//This is the time it takes for the shuttle to depart (if there's a transit area) or to travel (if there are no transit areas)
	var/pre_flight_delay = 50

	//If there is a transit port, this is the time the shuttle spends in it
	//If there isn't a transit port, this has no effect. Use the pre_flight_delay var instead
	var/transit_delay = 100

	//Space left around the shuttle on each side of its transit level, in turfs (null: world.view). Shuttles docked
	//to us travel through it too, so raise this for a ship that others dock to: one that doesn't fit is left behind.
	var/transit_buffer = null

	//If the shuttle is currently moving
	var/moving = 0

	var/list/cant_leave_zlevel = list(
		/obj/item/weapon/disk/nuclear = "The nuclear authentication disk can't be transported on a shuttle.",
		)

	//This list is transferred to all linked shuttle control consoles
	var/list/req_access = list()

	var/last_moved = 0
	var/last_moved_before_flight = 0 //last_moved before the current flight was scheduled, put back if the flight is called off before the shuttle leaves (see cancel_flight())
	var/cooldown = 100

	var/obj/docking_port/destination/previous_port //Last port used before entering a transit area
	var/transit_timeout = 45 SECONDS //Longest time the shuttle can stay in a transit area before getting recalled to the previous location
	var/flight_id = 0 //Incremented by every pre_flight(), so a transit timeout only ever acts on the flight that started it

	//When the shuttle moves, coordinates of its final location will be offset by rand(-innacuracy, innacuracy)
	var/innacuracy = 0

	//When the shuttle moves, if stable is 0 then all unbuckled mobs will be stunned
	var/stable = 0

	var/password = null
	var/can_link_to_computer = LINK_FORBIDDEN

	//Whether the shuttle gibs or displaces stuff. Change this to COLLISION_DISPLACE to make all shuttles displace stuff by default
	var/collision_type = COLLISION_DESTROY

	var/list/control_consoles = list()

	var/lockdown = 0

	var/destroy_everything = 0

	// Saves original turf data at the destination when shuttle turfs overwrite them.
	// Used to restore the ground when the shuttle departs, keyed by "[x],[y],[z]".
	var/list/saved_ground_turfs = list()

	// Original starting-area typepath passed to New(). Stored so initialize() can re-resolve
	// linked_areas if the shuttle's area only became available after New() ran (e.g. shuttles
	// whose areas live in a fixedvault loaded via load_map_elements, or in a map element
	// loaded dynamically by a gamemode/event). Holds a typepath, not an instance.
	var/starting_area_path

	// The destination port in the shuttle's own parking vLevel, if it has one: placed by the shuttle loader
	// for shuttles loaded through a /datum/map_element/shuttle, or by shuttles that call generate_parking_area().
	// Also one of docking_ports.
	var/obj/docking_port/destination/parking_port

/datum/shuttle/New(var/area/starting_area)
	.=..()
	all_shuttle_datums += src

	if(starting_area)
		if(ispath(starting_area))
			starting_area_path = starting_area
			resolve_linked_areas()
		else if(isarea(starting_area))
			linked_area = starting_area
			linked_areas += starting_area
		else
			warning("Unable to find area [starting_area] in world - [src.type] ([src.name]) won't be able to function properly.")

	if(istype(linked_area) || starting_area_path)
		shuttles |= src
	if(password)
		password = rand(10000,99999)

// Looks up world areas matching starting_area_path and populates linked_areas / linked_area.
// Safe to call multiple times; additional matching areas are unioned in. Used by both New()
// and initialize() so shuttles whose areas load after global var init (fixedvaults or
// dynamically loaded map elements) can self-recover without per-shuttle backfill code.
/datum/shuttle/proc/resolve_linked_areas()
	if(!starting_area_path)
		return
	for(var/area/A in world)
		if(istype(A, starting_area_path))
			linked_areas |= A
	// Set linked_area to the first area that has turfs (for z-level checks, etc.)
	// An empty linked_area is replaced too, since the area may have existed before its turfs were loaded.
	if(!linked_area || !linked_area.contents.len)
		linked_area = null
		for(var/area/A in linked_areas)
			if(A.contents.len)
				linked_area = A
				break
		if(!linked_area && linked_areas.len)
			linked_area = linked_areas[1]

// Called for every shuttle with a docking port at the end of setup_shuttles(), after all shuttles are initialized and
// loaded shuttles have their parking and transit docks. Also called after a runtime load_shuttle().
// Override for setup that needs those docks (announcements, transit decoration, etc.).
/datum/shuttle/proc/post_setup()
	return

// The shuttle's main docking port: the first /obj/docking_port/shuttle in its areas that isn't a dynamic docking port
/datum/shuttle/proc/find_primary_docking_port()
	for(var/obj/docking_port/shuttle/S in shuttle_contents())
		if(!istype(S, /obj/docking_port/shuttle/dynamic))
			return S

// Returns the combined contents of all linked areas
/datum/shuttle/proc/shuttle_contents()
	. = list()
	for(var/area/A in linked_areas)
		. += A.contents

// Checks if an area is part of this shuttle
/datum/shuttle/proc/has_area(var/area/A)
	return (A in linked_areas)

//initialize() proc - called automatically in proc/setup_shuttles() below.
//Returns INIT_SUCCESS, INIT_NO_AREA, INIT_NO_START or INIT_NO_PORT, depending on whether there were any errors
/datum/shuttle/initialize()
	if(!linked_area && starting_area_path)
		resolve_linked_areas()
		if(linked_area)
			shuttles |= src

	. = INIT_SUCCESS
	src.docking_ports = list()
	src.docking_ports_aboard = list()
	src.transit_port = null

	if(!linked_area || !istype(linked_area))
		//No linked area - the shuttle doesn't exist (very bad)
		return INIT_NO_AREA

	//This line below used to cause weird bugs with some maps (https://github.com/d3athrow/vgstation13/issues/6773)

	//var/obj/docking_port/shuttle/shuttle_docking_port = locate() in linked_area.contents.Copy()

	//I have no idea what was causing it, but after replacing it with the following five lines everything started working as intended
	var/obj/docking_port/shuttle/shuttle_docking_port = find_primary_docking_port()

	if(shuttle_docking_port)
		//In case this shuttle already has a shuttle docking port, unlink it
		if(linked_port)
			linked_port.unlink_from_shuttle(src)

		shuttle_docking_port.link_to_shuttle(src)

		//The following few lines ensure that if there's a docking port at the shuttle's starting location, the shuttle is docked to it
		var/turf/check_turf = shuttle_docking_port.get_docking_turf()
		if(check_turf)
			// Only a free destination port. Another shuttle's ports, or a port someone else is docked to, don't count.
			for(var/obj/docking_port/destination/P in check_turf.contents)
				if(P.docked_with)
					continue
				shuttle_docking_port.dock(P)
				src.current_port = shuttle_docking_port.docked_with
				break

		if(!src.current_port)
			//This isn't really a problem, but if the shuttle moves somewhere it won't be able to return to its starting location
			. = INIT_NO_START

	else
		//No docking port - the shuttle can't be moved (bad but fixable with admin intervention)
		. = INIT_NO_PORT


	dynamic_ports = list()
	for(var/obj/docking_port/D in shuttle_contents())
		docking_ports_aboard |= D
		if(istype(D, /obj/docking_port/shuttle/dynamic))
			var/obj/docking_port/shuttle/dynamic/dyn = D
			dyn.linked_shuttle = src
			dynamic_ports |= dyn

	// A shuttle that allows docking but has no dynamic ports mapped gets one on its main docking port
	if(dockability != SHUTTLE_DOCKING_PROHIBITED && linked_port && !dynamic_ports.len)
		var/turf/port_turf = get_turf(linked_port)
		if(port_turf)
			var/obj/docking_port/shuttle/dynamic/dyn = new(port_turf)
			dyn.dir = linked_port.dir
			dyn.linked_shuttle = src
			docking_ports_aboard |= dyn
			dynamic_ports |= dyn

	for(var/obj/structure/shuttle/engine/propulsion/P in shuttle_contents()) // Use any shuttle engine to set the shuttle's direction
		if(istype(P))
			dir = P.dir
			break

	var/list/all_area_turfs = list()
	for(var/area/shuttle_area in linked_areas)
		all_area_turfs += shuttle_area.area_turfs
	for(var/turf/T in all_area_turfs)
		if(isshuttleturf(T))
			T.turf_flags |= SHUTTLE_TURF
			continue
		// Non-shuttle-type turfs containing shuttle exterior structures (engines,
		// corners, catwalks) are ground the shuttle sits on — space, planetary
		// surface, or another shuttle's hangar floor. Only the objects should
		// move with the shuttle; the underlying turf stays behind.
		var/has_shuttle_structure = FALSE
		for(var/obj/O in T.contents)
			if(istype(O, /obj/structure/shuttle/diag_wall) || istype(O, /obj/structure/catwalk))
				has_shuttle_structure = TRUE
				break
		if(!has_shuttle_structure)
			T.turf_flags |= SHUTTLE_TURF
	return

/datum/shuttle/Destroy()
	end_all_docking("[name] no longer exists.")
	shuttles -= src
	all_shuttle_datums -= src
	QDEL_NULL(overmap_ship)
	..()

/datum/shuttle/proc/get_transit_delay()
	return transit_delay

/datum/shuttle/proc/get_transit_buffer()
	return isnull(transit_buffer) ? world.view : transit_buffer

/datum/shuttle/proc/get_pre_flight_delay()
	if(overmap_ship?.spooling) // Throttled up from a stop in deep space: see code/modules/overmap/engines/helm.dm
		return SHIP_HELM_SPOOL_TIME
	return pre_flight_delay

/datum/shuttle/proc/get_cooldown()
	return cooldown

//Shuttles like the emergency shuttle (which moves to pre-defined locations) and vox shuttle (which ends the round once moved to a pre-defined location)
//should have this proc return 1, so they can't be deleted.
/datum/shuttle/proc/is_special()
	return 0

//Special shuttles that not every map has at roundstart return 1, so a missing starting area isn't warned about
/datum/shuttle/proc/may_be_absent()
	return 0

//Adds a docking port to list of travel destinations, accepts path or the port itself
/datum/shuttle/proc/add_dock(var/D)
	if(ispath(D))
		for(var/obj/docking_port/destination/dock in all_docking_ports)
			if(istype(dock,D))
				dock.link_to_shuttle(src)
				return dock
	else if(istype(D,/obj/docking_port/destination))
		var/obj/docking_port/destination/dock = D
		dock.link_to_shuttle(src)
		return dock

	return D

//The reverse
/datum/shuttle/proc/remove_dock(var/D)
	if(ispath(D))
		for(var/obj/docking_port/destination/dock in all_docking_ports)
			if(istype(dock,D))
				dock.unlink_from_shuttle(src)
				return dock
	else if(istype(D,/obj/docking_port/destination))
		var/obj/docking_port/destination/dock = D
		dock.unlink_from_shuttle(src)
		return dock

	return D

//Adds a docking port as a transit area, accepts path or the port itself
/datum/shuttle/proc/set_transit_dock(var/D)
	if(ispath(D))
		for(var/obj/docking_port/destination/dock in all_docking_ports)
			if(istype(dock,D))
				transit_port = dock
				return dock
	else if(istype(D,/obj/docking_port/destination))
		transit_port = D
	return D

/datum/shuttle/proc/can_move()
	if(lockdown)
		return 0
	if(last_moved + cooldown < world.time)
		return 1

//Checks the shuttle for any offending atoms
/datum/shuttle/proc/forbid_movement()
	var/atom/A
	for(var/area/shuttle_area in linked_areas)
		A = shuttle_area.contains_atom_from_list(cant_leave_zlevel) //code/game/atoms.dm, 243
		if(A)
			return A
	for(var/area/shuttle_area in linked_areas)
		for(var/mob/living/M in get_contents_in_object(shuttle_area, /mob/living))
			var/datum/virtual_z/destination_port_vz = destination_port.get_virtual_z()
			if(M.locked_to_v && M.locked_to_v != destination_port_vz)
				return M
	return 0

//Whether the shuttle may be sent to D from broadcast (a console, if any): it isn't locked down, and D is one of its own
//ports, the inserted disk's destination, or the console may pick any port. travel_to() and overmap course changes use it.
/datum/shuttle/proc/can_select_destination(var/obj/docking_port/D, var/obj/machinery/computer/shuttle_control/broadcast = null, var/mob/user)
	if(lockdown)
		if(broadcast)
			broadcast.announce( "This shuttle is locked down." )
		else if(user)
			to_chat(user, "The shuttle can't move (locked down)")
		return FALSE

	if(broadcast)
		//Check if the selected docking port is valid (can be selected)
		if(!broadcast.allow_selecting_all && !(D in docking_ports))
			//Check disks too
			if(!broadcast.disk)
				if(user)
					to_chat(user, "<span class='warning'>No disk detected.</span>")
				return FALSE
			if(!broadcast.disk.compatible(src))
				if(user)
					to_chat(user, "<span class='warning'>Current disk not compatible with current shuttle.</span>")
				return FALSE
			if(broadcast.disk.destination != D)
				if(user)
					to_chat(user, "<span class='warning'>Currently selected docking port not valid.</span>")
				return FALSE
	return TRUE

//This is the proc you generally want to use when moving a shuttle. Runs all sorts of checks (cooldown, if already moving, etc)
//If you want to bypass it, set destination_port to something and call pre_flight()
//Alternatively, call move_to_dock(destination)
/datum/shuttle/proc/travel_to(var/obj/docking_port/D, var/obj/machinery/computer/shuttle_control/broadcast = null, var/mob/user, var/eject = FALSE)
	if(!D)
		return 0 //no docking port
	if(!linked_port)
		return 0 //no shuttle port

	if(refuse_flight(D, broadcast, user))
		return 0

	if(destination_port)
		if(broadcast)
			broadcast.announce( "The shuttle is currently in process of moving." )
		else if(user)
			to_chat(user, "The shuttle is currently moving")
		return 0 //shuttle already travelling

	if(!can_select_destination(D, broadcast, user))
		return 0

	if(!can_move())
		if(broadcast)
			broadcast.announce( "The engines are still cooling down from the previous trip." )
		else if(user)
			to_chat(user, "The shuttle can't move (on cooldown)")
		return 0

	// A ship on engines needs one giving thrust: for a course, a landing and a takeoff alike. Landing on a planet or
	// lifting off from one also takes enough thrust for its weight.
	if(overmap_ship && !overmap_ship.engines_allow_travel(broadcast, user, D))
		return 0

	// A ship parked in deep space can fly to another point and park on the same port there, or spool up and fly free
	var/reparking = overmap_ship && D == overmap_ship.parking_port && D.docked_with == linked_port && (overmap_ship.planned_point || overmap_ship.spooling)
	if(D.docked_with && !reparking)
		if(broadcast)
			broadcast.announce( "[capitalize(D.areaname)] is currently used by another shuttle. Please wait until the docking port is free, or select another destination." )
		else if(user)
			to_chat(user, "The shuttle can't move ([D.areaname] is used by another shuttle)")
		return 0

	if(overmap_ship && !overmap_ship.can_reach(D, user, broadcast))
		return 0

	if(D.require_admin_permission && !isAdminGhost(user))
		if(broadcast)
			broadcast.announce( "Currently requesting permission to reach [D.areaname]..." )
		else if(user)
			to_chat(user, "Waiting for permission...")
		if(user)
			var/reason = input(user, "State your reasons for wanting to dock at [D.areaname].", "Docking Request", "")
			message_admins("[key_name(user)] is requesting permission to fly their [name] to [D.areaname]. [reason ? "Reason:[reason]" : "They didn't give a reason"]. (<a href='?_src_=holder;shuttlepermission=1;shuttle=\ref[src];docking_port=\ref[D];broadcast=\ref[broadcast];user=\ref[user];answer=1'>ACCEPT</a>/<a href='?_src_=holder;shuttlepermission=1;shuttle=\ref[src];docking_port=\ref[D];broadcast=\ref[broadcast];user=\ref[user];answer=0'>DENY</a>)")
	else
		actually_travel_to(D, broadcast, user, eject)

/datum/shuttle/proc/actually_travel_to(var/obj/docking_port/D, var/obj/machinery/computer/shuttle_control/broadcast = null, var/mob/user, var/eject = FALSE)
	//Handle the message
	var/time = "as soon as possible"
	switch(get_pre_flight_delay())
		if(0)
			time = "immediately"
		if(1 to 30)
			time = "in a few seconds"
		if(31 to 50)
			time = "shortly"
		if(51 to 80)
			time = "after a short delay"
		if(81 to INFINITY)
			time = "in [max(round(get_pre_flight_delay() / 10, 1), 0)] seconds"
	if(broadcast)
		broadcast.announce("The shuttle has received your message and will be sent [time].")

	// Retract all deployed ROSAs on the shuttle before takeoff
	for(var/obj/machinery/power/rosa/rosa in rosa_machines)
		if(rosa.deployed && has_area(get_area(rosa)))
			spawn()
				rosa.retract()

	// A ship on engines warms them up over the countdown and lifts off once thrust is applied (see depart())
	if(overmap_ship?.engine_driven)
		overmap_ship.schedule_warm_up(D)
	else
		animate_liftoff()
	if(eject)
		eject_mobs()

	destination_port = D
	last_moved_before_flight = last_moved
	last_moved = world.time
	moving = 1
	docking_departure_scheduled(D)

	log_game("[usr ? key_name(usr) : "Something"] sent [name] ([type]) to [D.areaname]")

	if(get_pre_flight_delay() && !overmap_ship?.engine_driven)
		spawn(max(1,get_pre_flight_delay()-5))
			for(var/obj/structure/shuttle/engine/propulsion/P in firing_nozzles())
				spawn()
					P.shoot_exhaust()
	if(current_port)
		current_port.start_warning_lights()
	destination_port.start_warning_lights()

	spawn(get_pre_flight_delay())
		if(destination_port != D)
			return // The flight was called off during the countdown (see cancel_flight())
		// A ship on engines warmed up at 0% throttle waits, its engines warm, until the helm throttles up
		if(overmap_ship?.hold_departure(D, broadcast, user, eject))
			return
		depart(D, broadcast, user, eject)

	return 1

// The countdown to D is over: the shuttle leaves, unless the flight is refused (see refuse_flight()) or something aboard
// can't leave the z-level
/datum/shuttle/proc/depart(obj/docking_port/D, obj/machinery/computer/shuttle_control/broadcast = null, mob/user, eject = FALSE)
	if(eject)
		eject_mobs(TRUE) //Make sure there aren't any stowaways
	if(current_port)
		current_port.stop_warning_lights()
	if(destination_port)
		destination_port.stop_warning_lights()
	//Things can change during the countdown, or while a ship on engines waits for thrust: the shuttle gets bombed, or the
	//Odyssey's Recall Jump starts
	if(refuse_flight(D, broadcast, user))
		cancel_flight()
		docking_flight_aborted(D)
		return
	//If moving to another zlevel, check for items which can't leave the zlevel (nuke disk, primarily)
	if(linked_port.z != D.z)
		var/atom/A = forbid_movement()
		if( A )
			if(cant_leave_zlevel[A.type])
				if(broadcast)
					broadcast.announce("ERROR: [cant_leave_zlevel[A.type]]")
				else if(user)
					to_chat(user, cant_leave_zlevel[A.type])
			else
				if(broadcast)
					broadcast.announce("ERROR: [A.name] is preventing the shuttle from departing.")
				else if(user)
					to_chat(user, "[A.name] is preventing the shuttle from departing.")
			moving = 0
			destination_port = null
			reset_visuals()
			docking_flight_aborted(D)
			return
		for(var/atom/movable/AA in shuttle_contents())
			INVOKE_EVENT(AA, /event/v_transition, "user" = AA, "to_v" = D.get_virtual_z(), "from_v" = linked_port.get_virtual_z())
	if(D.get_virtual_z() != linked_port.get_virtual_z())
		var/datum/virtual_z/to_v = D.get_virtual_z()
		var/datum/virtual_z/from_v = linked_port.get_virtual_z()
		for(var/atom/movable/AA in shuttle_contents())
			if(!istype(AA, /mob/living))
				continue
			var/mob/living/LL = AA
			to_v.mob_entered(LL)
			from_v.mob_exited(LL)

	docking_departure_committed(D)

	if(transit_port && get_transit_delay())
		if(broadcast)
			broadcast.announce( "The shuttle has departed and is now moving towards [D.areaname]." )
		else if(user)
			to_chat(user, "The shuttle has departed towards [D.areaname]")
	else
		if(broadcast)
			broadcast.announce( "The shuttle has arrived at [D.areaname]." )
		else if(user)
			to_chat(user, "The shuttle has arrived at [D.areaname]")

	if(overmap_ship?.engine_driven)
		overmap_ship.lift_off() // Thrust is applied now
	pre_flight()

/datum/shuttle/proc/pre_flight()
	if(!destination_port)
		return
	var/this_flight = ++flight_id

	// Safety: force-retract any ROSAs that haven't finished retracting
	for(var/obj/machinery/power/rosa/rosa in rosa_machines)
		if(rosa.deployed && has_area(get_area(rosa)))
			rosa.force_retract()

	var/datum/virtual_z/vz = destination_port.get_virtual_z()
	if(vz.planet)
		vz.spawn_lz_warnings(src)
	// Trips across the overmap wait in hyperspace until SSovermap lands them; see code/modules/overmap
	if(overmap_ship?.wants_transit(destination_port))
		if(enter_overmap_transit())
			return
	else
		overmap_ship?.begin_local_hop(destination_port)
	if(transit_port && get_transit_delay() && destination_port != transit_port)
		if(transit_check())
			close_all_doors()
			previous_port = current_port
			if(current_port != transit_port) //Already in transit (e.g. after an aborted landing), no need to move
				move_to_dock(transit_port)
			overmap_ship?.begin_cruise(destination_port, get_transit_delay()) //Chart-only sectors draw the trip on the star map
			spawn(max(1,get_transit_delay()-5))
				for(var/obj/structure/shuttle/engine/propulsion/P in firing_nozzles())
					spawn()
						P.shoot_exhaust()
			for(var/atom/A in shuttle_contents())
				animate(A)
				if(istype(A,/mob/living))
					var/mob/living/M = A
					M << sound("sound/machines/hyperspace_progress.ogg", repeat = 0, wait = 1, channel = CHANNEL_AMBIENCE, volume = 75)
			spawn(get_transit_delay())
				complete_flight()
			if(transit_timeout > 0)
				spawn(transit_timeout)
					//A later flight (e.g. a relaunch after an aborted landing) must not be cancelled by this flight's timer, even if it goes to the same port
					if(flight_id == this_flight && destination_port && current_port == transit_port)
						log_game("[name] ([type]) timed out in transit after [transit_timeout / 10] seconds, returning to previous port.")
						var/obj/docking_port/destination/return_port = previous_port
						destination_port = null
						if(return_port && !return_port.docked_with)
							move_to_dock(return_port)
							open_all_doors()
						moving = 0
						previous_port = null
			return

	complete_flight()

/datum/shuttle/proc/complete_flight()
	if(overmap_ship?.engine_driven)
		overmap_ship.cool_engines() // Its engines fade as it lands, with its heaters
	if(destination_port)
		var/obj/docking_port/destination/D = destination_port
		var/landed = move_to_dock(D)
		// Animate after the move: the destination's turfs are new, and animating before it would leave
		// them behind while the objects on them slide, so wall mounts float off their walls.
		if(landed)
			animate_landing()
		destination_port = null
		if(!landed)
			if(handle_failed_landing(D))
				animate_landing()
			// After handle_failed_landing(): ending a docking approach deletes its temporary port
			docking_flight_aborted(D)

	moving = 0
	previous_port = null
	// Short hops, like lifting off into a planet's orbit, would otherwise wait for SSovermap's next shuttle scan
	overmap_ship?.refresh_anchor()

//Called by complete_flight() when the shuttle couldn't move to its destination (usually because something, like another shuttle, is in the way)
//Planetary landing zones get one retry at a freshly picked landing zone. Otherwise the shuttle stays where it is so the crew can pick another destination
//Returns 1 if the shuttle managed to land somewhere, 0 otherwise
/datum/shuttle/proc/handle_failed_landing(var/obj/docking_port/destination/D)
	if(!D)
		return 0
	var/dest_name = D.areaname

	if(istype(D, /obj/docking_port/destination/planet_surface))
		var/datum/virtual_z/vz = D.get_virtual_z()
		if(vz?.planet)
			//This deletes the obstructed landing zone (and D with it) and picks a new one
			var/obj/docking_port/destination/planet_surface/new_port = vz.get_shuttle_landing_zone(src, get_size(), force_new = TRUE)
			if(new_port)
				new_port.link_to_shuttle(src)
				if(move_to_dock(new_port))
					log_game("[name] ([type]) was unable to land at its landing zone on [dest_name], landed at a new landing zone instead.")
					return 1
			vz.clear_lz_warnings(src)

	log_game("[name] ([type]) was unable to land at [dest_name], destination obstructed. Landing aborted.")
	for(var/obj/machinery/computer/shuttle_control/C in control_consoles)
		C.announce("Landing at [dest_name] aborted: the destination is obstructed. Please select another destination.")
	reset_visuals()
	return 0

/datum/shuttle/proc/transit_check()
	if(use_transit == NO_TRANSIT) // no transit
		return FALSE
	else if(use_transit == TRANSIT_ALWAYS) // always transit
		return TRUE
	else if(linked_area.z == destination_port.z) // same z-level
		if(istype(destination_port,/obj/docking_port/destination/planet_surface) || istype(linked_port,/obj/docking_port/destination/planet_surface)) //transit to/from a planet
			return TRUE
		else
			return FALSE
	else if(use_transit == CHEAP_TRANSIT) // station <-> roid no transit
		if(linked_area.z == map.zMainStation) // no transit from station to the roid
			if(destination_port.z == map.zAsteroid)
				return FALSE
			else
				return TRUE
		else if(destination_port.z == map.zMainStation) // no transit from roid to station
			if(linked_area.z == map.zAsteroid)
				return FALSE
			else
				return TRUE
		else
			return TRUE
	else if(use_transit == TRANSIT_ACROSS_Z_LEVELS) // transit across a z-level
		if(linked_area.z != destination_port.z)
			return TRUE
		else
			return FALSE
	else
		return FALSE

/datum/shuttle/proc/animate_liftoff()
	var/variation = rand(1,2)
	for(var/atom/A in shuttle_contents())
		var/skip = FALSE
		if(istype(A,/obj/structure/shuttle/engine/heater))
			var/obj/structure/shuttle/engine/heater/H = A
			H.activate()
		if(istype(A,/mob/living))
			var/mob/living/M = A
			M << sound("sound/machines/hyperspace_begin.ogg", repeat = 0, wait = 0, channel = CHANNEL_AMBIENCE, volume = 50)
		if(istype(A,/turf))
			var/turf/T = A
			for(var/obj/O in T.contents)
				if(istype(O,/obj/structure/shuttle/diag_wall))
					skip = TRUE
					break
		if(skip)
			continue
		var/base_y = A.pixel_y + 5
		animate(A, pixel_y = base_y, time = 5, easing = SINE_EASING | EASE_OUT)
		animate(pixel_y = base_y + variation, time = 10, easing = SINE_EASING, loop = -1)
		animate(pixel_y = base_y - variation, time = 10, easing = SINE_EASING)
		A.pixel_y = base_y - 5

/datum/shuttle/proc/animate_landing()
	for(var/atom/A in shuttle_contents())
		var/skip = FALSE
		if(istype(A,/mob/living))
			var/mob/living/M = A
			M << sound("sound/machines/hyperspace_end.ogg", repeat = 0, wait = 0, channel = CHANNEL_AMBIENCE, volume = 50)
		if(istype(A,/turf))
			var/turf/T = A
			for(var/obj/O in T.contents)
				if(istype(O,/obj/structure/shuttle/diag_wall))
					skip = TRUE
					break
		if(skip)
			continue
		A.pixel_y += 5
		animate(A, pixel_y = A.pixel_y - 5, time = 10, easing = SINE_EASING|EASE_OUT)
	spawn(15)
		reset_visuals()

/datum/shuttle/proc/reset_visuals()
	for(var/atom/A in shuttle_contents())
		if(istype(A,/obj/structure/shuttle/engine/heater))
			var/obj/structure/shuttle/engine/heater/H = A
			H.deactivate()
		animate(A)

//This is the proc you want to use to FORCE a shuttle to move. It always moves it, unless the shuttle or its area don't exist. Transit is skipped, after_flight() is called
/datum/shuttle/proc/move_to_dock(var/obj/docking_port/D, var/ignore_innacuracy = 0, var/rotate_after = 0) //A direct proc with no bullshit
	if(!D)
		return
	if(!linked_port)
		return

	// Track source virtual_z before moving for departure event (use current_port, not linked_port)
	var/datum/virtual_z/source_vz = current_port?.get_virtual_z()

	//List of all shuttles docked to this shuttle. They will be moved together with their parent.
	//In the list, shuttles are associated with the docking port they are docked to
	var/list/docked_shuttles = list()

	//To prevent two shuttles that are docked to each other from potentially breaking everything, all moved shuttles are added to this list
	var/list/moved_shuttles = list()

	moved_shuttles += src

	//See all destination ports that move with us. A port that's merely sitting in our area, like the one under a
	//shuttle docked alongside us or one we landed on, stays behind, and so does whatever is docked to it.
	for(var/obj/docking_port/destination/dock in docking_ports_aboard)
		//If somebody is docked to it (and it isn't us (that would be weird but better be sure)), get its shuttle
		var/datum/shuttle/S = carried_shuttle_at(dock)
		if(S)
			docked_shuttles[S] = dock

	//******Handle rotation*********
	var/rotate = 0
	if(src.can_rotate)

		if(linked_port.dir != turn(D.dir,180))

			rotate = dir2angle(turn(D.dir,180)) - dir2angle(linked_port.dir)

			rotate += rotate_after

			if(rotate < 0)
				rotate += 360
			else if(rotate >= 360)
				rotate -= 360

	//******Get the turf to move to**
	var/turf/target_turf = D.get_docking_turf()

	if(!ignore_innacuracy && innacuracy && !(D in temporary_destinations)) //Handle innacuracy. Docking alongside another shuttle has to be exact.
		var/list/turf_list = list()

		for(var/turf/T in orange(innacuracy,D.get_docking_turf()))
			turf_list|=T

		target_turf = pick(turf_list)

	//Already sitting exactly where we'd land, e.g. let go here and the ship we were docked to came back: just dock.
	//move_area_to() refuses to move a shuttle onto its own turfs. Nothing moves, so this isn't a flight: no after_flight().
	if(!rotate && target_turf == get_turf(linked_port))
		linked_port.dock(D)
		current_port = D
		log_game("[name] ([type]) docked in place at [D.areaname]")
		return 1

	//Let go of docked shuttles that couldn't come along, while they're still somewhere safe. When heading into transit,
	//that includes the ones that couldn't come along to where the flight ends: they'd be stranded in our transit level.
	var/list/legs = list(D)
	if(D == transit_port && destination_port && destination_port != D)
		legs += destination_port
	var/list/cast_off = list()
	for(var/datum/shuttle/S in docked_shuttles)
		for(var/obj/docking_port/P in legs)
			if(!docked_shuttle_can_follow(S, docked_shuttles[S], P))
				cast_off[S] = P
				break
	for(var/datum/shuttle/S in cast_off)
		var/obj/docking_port/P = cast_off[S]
		docked_shuttles -= S
		cast_off_docked_shuttle(S, "the [name] is departing for [P.areaname], where there's no room for us alongside it")
		message_admins("<span class='notice'>[S.name] ([S.type]) was undocked from [name] ([type]) before it left, because it couldn't come along to [P.areaname]. [formatJumpTo(S.linked_port)]</span>")
		log_game("[S.name] ([S.type]) was undocked from [name] ([type]) before it left, because it couldn't come along to [P.areaname].")

	//****Finally, move the area***
	if(move_area_to(get_turf(linked_port), target_turf, rotate))

		linked_port.dock(D) //Dock our docking port with the destination

		//****Move shuttles docked to us**
		if(docked_shuttles.len)
			for(var/datum/shuttle/S in docked_shuttles)
				if(S in moved_shuttles)
					continue
				var/obj/docking_port/destination/our_moved_dock = docked_shuttles[S]
				if(!our_moved_dock)
					continue

				moved_shuttles |= S
				if(!S.move_to_dock(our_moved_dock, ignore_innacuracy = 1))
					// It's still where we were and its dock has left with us: undock it, so it doesn't think it's
					// still docked to us (and isn't dragged along from afar next time) and its crew can fly it away.
					// docked_shuttle_can_follow() normally catches this before we move; it can't predict rotations.
					cast_off_docked_shuttle(S, "the [name] departed without us")
					message_admins("<span class='notice'>WARNING: [S.name] ([S.type]) was docked to [name] ([type]) but failed to follow it to [D.areaname]. It was undocked and left behind at [formatJumpTo(S.linked_port)].</span>")
					log_game("[S.name] ([S.type]) was docked to [name] ([type]) but failed to follow it to [D.areaname]. It was undocked and left behind.")

		log_game("[name] ([type]) moved to [D.areaname]")

		var/obj/docking_port/old_port = current_port
		current_port = D
		docking_moved(old_port, D)
		update_engine_underlays()

		if(source_vz)
			INVOKE_EVENT(src, /event/shuttle_departed, "vz" = source_vz, "shuttle" = src)
		var/datum/virtual_z/dest_vz = D.get_virtual_z()
		if(dest_vz)
			INVOKE_EVENT(src, /event/shuttle_arrived, "vz" = dest_vz, "shuttle" = src)

		if(source_vz && source_vz.level_type == VZ_TRANSIT && source_vz.linked_shuttle == src)
			spawn(10 SECONDS)
				if(current_port?.get_virtual_z() == source_vz)
					return
				cleaup_transit_level(source_vz)

		after_flight() //Shake the shuttle, weaken unbuckled mobs, etc.

		return 1
	return

// Engines standing on space tiles at the ship's edge, like nozzles, show the hyperspace their tiles cover beneath them
/datum/shuttle/proc/update_engine_underlays()
	for(var/obj/structure/shuttle/engine/E in shuttle_contents())
		E.update_hyperspace_underlay(saved_ground_turfs["[E.x],[E.y],[E.z]"])

//Undocks S, which is docked to us but won't be coming along, and tells its crew why.
/datum/shuttle/proc/cast_off_docked_shuttle(datum/shuttle/S, reason)
	S.linked_port.undock()
	S.current_port = null
	for(var/obj/machinery/computer/shuttle_control/C in S.control_consoles)
		C.announce("Docking clamps released: [reason]. The shuttle is adrift.")

//Could S, docked to us at dock, come along if we moved to P? A docked shuttle sits beside us, so when we move without
//rotating it moves by the same offset (see the docked shuttles loop in move_to_dock()). Returns TRUE when that can't be
//predicted (we'd rotate, or land off target): the move itself then decides.
/datum/shuttle/proc/docked_shuttle_can_follow(datum/shuttle/S, obj/docking_port/destination/dock, obj/docking_port/P)
	if(P in temporary_destinations) //Docking alongside another shuttle, which predicts rotations and keeps clear of the vlevel's edges
		return carried_shuttle_fits_at_dock(S, dock, P)
	var/turf/our_turf = get_turf(linked_port)
	var/turf/their_turf = get_turf(S.linked_port)
	if(!our_turf || !their_turf || their_turf != dock.get_docking_turf())
		return TRUE
	if(innacuracy || (can_rotate && linked_port.dir != turn(P.dir, 180)))
		return TRUE
	var/turf/target = P.get_docking_turf()
	if(!target)
		return FALSE
	return S.fits_when_shifted(target.x - our_turf.x, target.y - our_turf.y, target.z, P.get_virtual_z())

//Would every turf of ours have somewhere to go if we were shifted by (dx, dy) onto z-level z? Mirrors the checks
//move_area_to() makes before moving anything, for a move without rotation. If vz is given we must also fit inside it,
//so we don't crush whatever is in the vlevel next door.
/datum/shuttle/proc/fits_when_shifted(dx, dy, z, datum/virtual_z/vz)
	var/list/our_own_turfs = list()
	var/list/our_turfs = list()
	for(var/area/shuttle_area in linked_areas)
		for(var/turf/T in shuttle_area.contents)
			our_turfs += T
			our_own_turfs["[T.x];[T.y];[T.z]"] = TRUE
	for(var/turf/T in our_turfs)
		var/new_x = T.x + dx
		var/new_y = T.y + dy
		if(vz && (new_x < vz.x_min || new_x > vz.x_max || new_y < vz.y_min || new_y > vz.y_max))
			return FALSE
		var/area/A = get_area(locate(new_x, new_y, z))
		if(!A)
			return FALSE
		if(!destroy_everything && !A.shuttle_can_crush)
			return FALSE
		if(our_own_turfs["[new_x];[new_y];[z]"])
			return FALSE
	return TRUE

//Why src can't safely set off for D right now, or null if it can. Checked by travel_to() and again when the countdown runs out.
//Only flights are refused: move_to_dock() still forces a move, as the Odyssey's Recall Jump does.
//A stopgap until shuttles have a flight state of their own.
/datum/shuttle/proc/flight_refusal(obj/docking_port/D)
	//An EMP or a kick from a bomb going off aboard must not fly the shuttle off mid-explosion
	for(var/list/E in recent_explosions)
		var/turf/epicenter = E[1]
		if(E[3] < world.time || !linked_port || epicenter.z != linked_port.z)
			continue
		for(var/turf/T in trange(E[2], epicenter))
			if(has_area(T.loc))
				return "Explosion detected aboard. The shuttle can't depart."

//Tells whoever asked for the flight why it was refused. Returns TRUE if it was.
/datum/shuttle/proc/refuse_flight(obj/docking_port/D, obj/machinery/computer/shuttle_control/broadcast, mob/user)
	var/reason = flight_refusal(D)
	if(!reason)
		return FALSE
	if(broadcast)
		broadcast.announce(reason)
	else if(user)
		to_chat(user, "<span class='warning'>[reason]</span>")
	log_game("[name] ([type]) refused a flight to [D.areaname]: [reason]")
	return TRUE

//Wipes any obj/mob left behind in a transit vlevel after the shuttle has moved out.
//Turfs belonging to a shuttle area are skipped, so a shuttle stranded in the transit vlevel (e.g. one that was docked to us and failed to follow) isn't wiped.
/datum/shuttle/proc/cleaup_transit_level(var/datum/virtual_z/vz)
	if(!vz)
		return
	for(var/turf/T in vz.get_turfs())
		if(istype(T.loc, /area/shuttle))
			continue
		for(var/mob/living/L in T)
			if(L.client)
				L.gib()
			else
				qdel(L)
		for(var/obj/O in T)
			if(istype(O, /obj/docking_port))
				continue
			qdel(O)

/datum/shuttle/proc/close_all_doors()
	for(var/obj/machinery/door/unpowered/shuttle/D in shuttle_contents())
		spawn(0)
			D.close()

/datum/shuttle/proc/open_all_doors()
	for(var/obj/machinery/door/unpowered/shuttle/D in shuttle_contents())
		spawn(0)
			D.open()

//Shakes cameras for mobs
/datum/shuttle/proc/after_flight()
	overmap_ship?.update_hyperspace_band() // Entering its hyperspace, the streaks start at the throttle's speed
	var/datum/virtual_z/vz = current_port.get_virtual_z()
	if(vz.planet)
		vz.clear_lz_warnings(src)
	// Ships flown on engines jolt people when their speed changes instead (code/modules/overmap/engines/jolts.dm)
	var/jolts = rides_on_engines()
	for(var/atom/movable/AM in shuttle_contents())
		if(AM.anchored)
			continue

		if(istype(AM,/mob/living))
			var/mob/living/M = AM

			if(!M.locked_to)
				shake_camera(M, 10, 1) // unbuckled, HOLY SHIT SHAKE THE ROOM

				if(!src.stable && !jolts)
					if(istype(M, /mob/living/carbon))
						M.Knockdown(3)
			else
				shake_camera(M, 3, 1) // buckled, not a lot of shaking

//Gibs or moves mobs and stuff
/datum/shuttle/proc/collide(var/atom/movable/AM as mob|obj)
	AM.shuttle_act(src)

//This is awful
/datum/shuttle/proc/supercharge()
	cooldown = 0
	pre_flight_delay = 0
	transit_delay = 0

//Like (input() in shuttles), but better
/proc/select_shuttle_from_all(var/mob/user, var/message = "Select a shuttle", var/title = "Shuttle selection", var/list/omit_shuttles = null, var/show_lockdown = 0, var/show_cooldown = 0)
	if(!user)
		return

	var/list/shuttle_list = list()
	for(var/datum/shuttle/S in shuttles)
		if(omit_shuttles)
			if(S.type in omit_shuttles)
				continue
			if(S in omit_shuttles)
				continue
			if(S.name in omit_shuttles)
				continue
		var/name = S.name
		if(show_lockdown && S.lockdown)
			name = "[name] (LOCKDOWN)"
		else
			if(show_cooldown && !S.can_move())
				name = "[name] (ON COOLDOWN)"
		shuttle_list += name
		shuttle_list[name]=S

	var/my_shuttle = input(usr, message, title) as null|anything in shuttle_list

	if( my_shuttle && shuttle_list[my_shuttle] && istype(shuttle_list[my_shuttle], /datum/shuttle) )
		return shuttle_list[my_shuttle]

/datum/shuttle/proc/move(var/mob/user) //a very simple proc which selects a random area and sends the shuttle there
	var/list/possible_locations = list()
	for(var/obj/docking_port/destination/S in src.docking_ports)
		if(S == current_port)
			continue
		if(S.docked_with)
			continue

		possible_locations += S

	if(!possible_locations.len)
		return
	var/obj/docking_port/destination/target = pick(possible_locations)

	travel_to(target,,user)

/datum/shuttle/proc/get_occupants(var/find_stowaways)
	var/list/occupants = list()
	if(!find_stowaways)
		for(var/mob/living/L in shuttle_contents()) //Yeah they could be hiding in lockers, but that's a stowaway not an occupant
			occupants.Add(L)
	else
		for(var/mob/living/L in mob_list)
			if(has_area(get_area(L)))
				occupants.Add(L)
	return occupants

/datum/shuttle/proc/get_size()
	if(!linked_area)
		return null

	var/low_x = world.maxx
	var/low_y = world.maxy
	var/high_x = 1
	var/high_y = 1

	for(var/turf/T in shuttle_contents())
		if(T.x < low_x)
			low_x = T.x
		if(T.x > high_x)
			high_x = T.x
		if(T.y < low_y)
			low_y = T.y
		if(T.y > high_y)
			high_y = T.y

	return list(abs(high_x - low_x) + 1, abs(high_y - low_y) + 1)

/proc/get_refill_area(var/obj/docking_port/destination/D)
	if(ispath(D?.refill_area))
		return locate(D.refill_area)
	else
		return get_space_area()

//The proc that does most of the work
//RETURNS: 1 if everything is good, 0 if everything is bad
/datum/shuttle/proc/move_area_to(var/turf/our_center, var/turf/new_center, var/rotate = 0)
	if(!our_center)
		return
	if(!new_center)
		return
	if((rotate % 90) != 0) //If not divisible by 90, make it
		rotate += (rotate % 90)

	var/datum/coords/our_center_coords = new(our_center.x,our_center.y)
	var/datum/coords/new_center_coords = new(new_center.x,new_center.y)

	var/datum/coords/offset = new_center_coords.subtract(our_center_coords)

	//For displacing
	var/throwy = world.maxy

	var/obj/docking_port/destination/D = linked_port.docked_with
	var/area/refill_area //the area that will be stamped over where the shuttle left

	refill_area = get_refill_area(D)
	if(!refill_area)
		warning("Unable to find refill area for shuttle [src.type]")

	//Make a list of coordinates of turfs to move, and associate the coordinates with the turfs they represent
	var/list/turfs_to_move = list()

	//Now here's the dumb part - since there's no fast way I know to check if a coord datum has a coord datum with the same values in a list,
	//this coordinates list stores every coordinate of a moved turf as a string (example: "52;61").
	var/list/our_own_turfs = list()

	//Go through all turfs in our areas
	var/list/turf_source_areas = list() // Maps turfs to their original area (for multi-area shuttles)
	for(var/area/shuttle_area in linked_areas)
		for(var/turf/T in shuttle_area.contents)
			var/datum/coords/C = new(T.x,T.y)
			turfs_to_move += C
			turfs_to_move[C] = T
			turf_source_areas[T] = shuttle_area

			our_own_turfs += "[T.x];[T.y];[T.z]"

	var/cosine	= cos(rotate)
	var/sine	= sin(rotate)

	//Calculate new coordinates
	var/list/new_turfs = list() //Coordinates of turfs that WILL be created
	for(var/datum/coords/C in turfs_to_move)
		var/datum/coords/new_coords = C.add(offset) //Get the coordinates of new turfs by adding offset

		new_turfs += new_coords
		new_turfs[new_coords] = C //Associate the old coordinates with the new ones for an easier time

		if(rotate != 0)
			//Oh god this works

			var/newX = (cosine	* (new_coords.x_pos - new_center.x))	+ (sine		* (new_coords.y_pos - new_center.y))	+ new_center.x
			var/newY = -(sine	* (new_coords.x_pos - new_center.x))	+ (cosine	* (new_coords.y_pos - new_center.y))	+ new_center.y

			new_coords.x_pos = newX
			new_coords.y_pos = newY

		if(new_coords.y_pos < throwy)
			throwy = new_coords.y_pos

		var/area/A = get_area( locate(new_coords.x_pos, new_coords.y_pos, new_center.z) )

		if(!A)
			message_admins("<span class='notice'>WARNING: Unable to find an area at [new_coords.x_pos];[new_coords.y_pos];[new_center.z]. [src.name] ([src.type]) will not be moved.")
			return
		if(!destroy_everything && !A.shuttle_can_crush) //Breaking blueprint areas and space is fine, breaking the station is not. Breaking randomly generated vaults is fine, in case they spawn in a bad spot!
			message_admins("<span class='notice'>WARNING: [src.name] ([src.type]) attempted to destroy [A] ([A.type]).</span> If you want [src.name] to be able to move freely and destroy areas, change its \"destroy_everything\" variable to 1.")
			return
		//If any of the new turfs are in the moved shuttle's current area, EMERGENCY ABORT (this leads to the shuttle destroying itself & potentially gibbing everybody inside)
		if("[new_coords.x_pos];[new_coords.y_pos];[new_center.z]" in our_own_turfs)
			warning("Shuttle ([src.name]; [src.type]) has attempted to move to a location which overlaps with its current position. Offending turf: [new_coords.x_pos];[new_coords.y_pos];[new_center.z]")
			message_admins("WARNING: A shuttle ([src.name]; [src.type]) has attempted to move to a location which overlaps with its current position. The shuttle will not be moved.")
			return


	var/list/turfs_to_update = list()
	var/list/corner_turfs = list()
	var/list/old_turfs = list() // Turfs that need weather re-registered after shuttle leaves
	var/list/multi_tile_atoms = list() // Atoms covering several turfs, each with the turf it's put down on once every turf has moved (see move_atom())

	//Move turfs
	for(var/datum/coords/C in new_turfs)
		//Get old turf type
		var/datum/coords/old_C = new_turfs[C]
		var/turf/old_turf = turfs_to_move[old_C]
		var/turf/new_turf = locate(C.x_pos,C.y_pos,new_center.z)
		var/add_underlay = 0

		if(!old_turf)
			message_admins("ERROR when moving [src.name] ([src.type]) - failed to get original turf at [old_C.x_pos];[old_C.y_pos];[our_center.z]")
			continue

		if(!new_turf)
			message_admins("ERROR when moving [src.name] ([src.type]) - failed to get new turf at [C.x_pos];[C.y_pos];[new_center.z]")
			continue

		// stop the shuttle corners from stealing turfs
		if(locate(/obj/structure/shuttle/diag_wall) in old_turf)
			corner_turfs[new_turf] = 1

		var/turf/displace_to = locate(C.x_pos,throwy,new_center.z)
		for(var/atom/movable/AM as mob|obj in new_turf.contents)
			if(AM.anchored || src.collision_type == COLLISION_DESTROY)
				src.collide(AM)
			else
				AM.forceMove(displace_to)

		var/area/old_area = get_area(new_turf) //this is the area that is being replaced by shuttle area in the destination
		if(!old_area)
			old_area = get_space_area()

		for(var/O in old_turf.overlays)
			var/image/I = O
			if(I.icon == 'icons/obj/projectiles.dmi')
				old_turf.overlays.Remove(I)		//remove beam overlays so they don't stay on the new turfs forever

		//Get the turf's image before it's gone!
		var/image/undlay
		if(add_underlay)
			undlay = image("icon"=new_turf.icon,"icon_state"=new_turf.icon_state,"dir"=new_turf.dir)
			undlay.overlays = new_turf.overlays

		//****Add the new turf to shuttle's area****

		var/area/source_area = turf_source_areas[old_turf] || linked_area
		source_area.contents.Add(new_turf)
		new_turf.change_area(old_area,source_area)
		var/is_shuttle_turf = isshuttleturf(old_turf) || (old_turf.turf_flags & SHUTTLE_TURF)
		if(is_shuttle_turf)
			// Save the destination turf's original data before overwriting with shuttle type
			saved_ground_turfs["[new_turf.x],[new_turf.y],[new_center.z]"] = list("type" = new_turf.type, "icon" = new_turf.icon, "icon_state" = new_turf.icon_state, "dir" = new_turf.dir)
			new_turf.ChangeTurf(old_turf.type, allow = 1)
			new_turf.turf_flags |= SHUTTLE_TURF
			old_turf.turf_flags &= ~SHUTTLE_TURF
		new_turfs[C] = new_turf

		old_turf.pixel_y = initial(old_turf.pixel_y)

		//***Remove old turf from shuttle's area****

		refill_area.contents.Add(old_turf)
		old_turf.change_area(source_area,refill_area)

		//All objects which can't be moved by the shuttle have their area changed to refill_area!
		for(var/atom/movable/AM in old_turf.contents)
			if(!AM.can_shuttle_move(src))
				AM.change_area(source_area,refill_area)

		// Only copy turf visual properties for actual shuttle turfs.
		// Non-shuttle turfs (planetary ground, space with exterior structures)
		// should not have their appearance transferred to the destination.
		if(is_shuttle_turf)
			new_turf.pixel_y = old_turf.pixel_y

			if(old_turf.transform)
				new_turf.transform = old_turf.transform

			//****Prepare underlays**** (only do this if add_underlay is 1 -> see above)
			if(add_underlay && undlay)
				new_turf.underlays = list(undlay) //Remove all old underlays, add space
			else
				new_turf.underlays = old_turf.underlays

			if(!istype(old_turf, /turf/space))
				new_turf.dir = old_turf.dir
				new_turf.icon_state = old_turf.icon_state
				new_turf.icon = old_turf.icon
				new_turf.plane = old_turf.plane
				new_turf.layer = old_turf.layer
				new_turf.color = old_turf.color

				//***Moving the paint overlay****
				new_turf.paint_overlay = old_turf.paint_overlay
				if (new_turf.paint_overlay)
					new_turf.paint_overlay.my_turf = new_turf
					new_turf.update_paint_overlay()
					old_turf.overlays.len = 0
					old_turf.paint_overlay = null

				//***Moving decals****
				if (old_turf.turfdecals && old_turf.turfdecals.len > 0)
					for (var/image/decal in old_turf.turfdecals)
						new_turf.AddDecal(decal)

			// Hack: transfer the ownership of old_turf's floor_tile to new_tile.
			// Floor turfs create their `floor_tile` in New() if it's null.
			// The better solution would be to not do that at all in New(), or use
			// something like the map loader's atom preloader to transfer the
			// floor_tile before New().
			if(istype(old_turf, /turf/simulated/floor) && istype(new_turf, /turf/simulated/floor))
				var/turf/simulated/floor/ancient = old_turf
				var/turf/simulated/floor/modern = new_turf
				// Drop the tile create_floor_tile() made for us during New() before adopting the ancient one, otherwise it leaks.
				if(modern.floor_tile)
					qdel(modern.floor_tile)
				modern.floor_tile = ancient.floor_tile
				ancient.floor_tile = null
				modern.fireproof = ancient.fireproof
				modern.update_surface()
				modern.thermal_mass = ancient.thermal_mass // Keep what has already burnt away
				modern.intact = ancient.intact
				modern.broken = ancient.broken
				modern.burnt = ancient.burnt
				modern.icon_regular_floor = ancient.icon_regular_floor
				if(istype(modern, /turf/simulated/floor/plated_catwalk))
					var/turf/simulated/floor/plated_catwalk/modern_pc = modern
					if(istype(ancient, /turf/simulated/floor/plated_catwalk))
						var/turf/simulated/floor/plated_catwalk/ancient_pc = ancient
						modern_pc.hatch_installed = ancient_pc.hatch_installed
						modern_pc.hatch_open = ancient_pc.hatch_open
						modern_pc.catwalk_suffix = ancient_pc.catwalk_suffix
					// Rebuild catwalk overlays against the icon_state copied from the ancient turf above.
					// Avoid calling update_icon()/relativewall() here because neighbors are still being processed in this loop and would re-smooth against a half-old destination.
					if(modern_pc.is_plated_catwalk())
						modern_pc.overlays.Cut()
						modern_pc.overlays += mutable_appearance(icon = 'icons/turf/floors.dmi', icon_state = "plating", layer = CATWALK_LAYER, plane = ABOVE_PLATING_PLANE)
						if(!modern_pc.hatch_open && modern_pc.hatch_installed)
							modern_pc.overlays += mutable_appearance(icon = 'icons/turf/catwalks.dmi', icon_state = "[modern_pc.icon_state]_olay", layer = PAINT_LAYER, plane = TURF_PLANE)
				// The new turf starts with no overlays, so carry the dents and scorch marks over along with broken and burnt.
				if(ancient.broken_overlay && (ancient.broken || ancient.burnt))
					modern.broken_overlay = image(ancient.broken_overlay.icon, modern, ancient.broken_overlay.icon_state)
					modern.overlays += modern.broken_overlay
				// Re-resolve below-floor visibility now that floor_tile and intact reflect the ancient turf's actual state.
				modern.levelupdate()
			if(rotate)
				new_turf.map_element_rotate(rotate)

		//*****Move air*****

		var/turf/simulated/S_OLD = old_turf

		if(istype(S_OLD) && S_OLD.zone)
			var/turf/simulated/S_NEW = new_turf

			if(!S_NEW.air)
				S_NEW.make_air()

			S_NEW.air.copy_from(S_OLD.zone.air)
			S_OLD.zone.remove(S_OLD)

		//*****Move objects and mobs*****
		for(var/mob/M in old_turf)	//mobs first
			if(!M.can_shuttle_move(src))
				continue
			move_atom(M, new_turf, rotate, multi_tile_atoms)
		for(var/atom/movable/AM in old_turf)
			if(!AM.can_shuttle_move(src))
				continue
			move_atom(AM, new_turf, rotate, multi_tile_atoms)


		//Move landmarks - for moving the arrivals shuttle
		for(var/list/L in moved_landmarks) //moved_landmarks: code/game/area/areas.dm, 527 (above the move_contents_to proc)
			if(old_turf in L)
				L -= old_turf
				L += new_turf

		//For heatmaps
		new_turf.player_entries = old_turf.player_entries
		old_turf.player_entries = 0

		//Add the new turf to the list of turfs to update
		turfs_to_update += new_turf

		//Replace the old turf: restore saved ground data if available, otherwise fall back to base turf.
		//Non-shuttle turfs keep their original type since they were never overwritten.
		if(is_shuttle_turf)
			var/ground_key = "[old_turf.x],[old_turf.y],[our_center.z]"
			var/list/ground_data = saved_ground_turfs[ground_key]
			if(ground_data)
				old_turf.ChangeTurf(ground_data["type"], allow = 1)
				old_turf.icon = ground_data["icon"]
				old_turf.icon_state = ground_data["icon_state"]
				old_turf.dir = ground_data["dir"]
				saved_ground_turfs -= ground_key
			else
				var/replacing_turf_type = old_turf.get_underlying_turf()

				if(D && istype(D) && D.base_turf_type)
					replacing_turf_type = D.base_turf_type

				old_turf.ChangeTurf(replacing_turf_type, allow = 1)

				if(D && istype(D))
					if(D.base_turf_icon)
						old_turf.icon = D.base_turf_icon
					if(D.base_turf_icon_state)
						old_turf.icon_state = D.base_turf_icon_state

			if(istype(old_turf,/turf/space))
				old_turf.lighting_clear_overlay() //A horrible band-aid fix for lighting overlays appearing over space

		old_turfs += old_turf

	//Put down the atoms covering several turfs, now that none of the turfs landing here can crush them
	for(var/atom/movable/AM in multi_tile_atoms)
		if(QDELETED(AM))
			continue
		AM.forceMove(multi_tile_atoms[AM])
		var/obj/machinery/camera/moved_camera = get_moved_camera(AM)
		if(moved_camera)
			cameranet.addCamera(moved_camera) //And joining the chunks at its new position.

	// shuttle corner adjustments
	for(var/turf/diag_turf in corner_turfs)
		var/obj/structure/shuttle/diag_wall/wall = locate(/obj/structure/shuttle/diag_wall) in diag_turf
		if(!wall)
			continue

		if(istype(diag_turf, /turf/space))
			var/turf/space/nextturf = null
			for(var/direction in list(NORTH, SOUTH, EAST, WEST))
				var/turf/check_turf = get_step(diag_turf, direction)
				if(check_turf && istype(check_turf, /turf/space))
					nextturf = check_turf
					break

			if(nextturf)
				diag_turf.icon = nextturf.icon
				diag_turf.icon_state = nextturf.icon_state
			else
				diag_turf.icon = initial(diag_turf.icon)
				diag_turf.icon_state = initial(diag_turf.icon_state)

	//Update doors
	if(turfs_to_update.len)
		for(var/turf/simulated/T1 in turfs_to_update)
			for(var/obj/machinery/door/D2 in T1)
				D2.update_nearby_tiles()

	// Unregister shuttle turfs from weather system
	// doing this for source and destination in case we move between planets
	var/datum/virtual_z/source_v = our_center.get_virtual_z()
	var/datum/climate/source_climate = SSweather.get_climate(source_v)
	if(!source_climate)
		source_climate = SSweather.get_climate(source_v)
	var/datum/virtual_z/dest_v = new_center.get_virtual_z()
	var/datum/climate/dest_climate = SSweather.get_climate(dest_v)
	if(!dest_climate)
		dest_climate = SSweather.get_climate(dest_v)

	var/list/turf/covered_turfs = list()
	for(var/turf/T in shuttle_contents())
		for(var/obj/effect/edge_overlay/E in T)
			qdel(E)
		if(T in corner_turfs)
			continue
		covered_turfs += T
		if(dest_v)
			T.v = dest_v
		if(source_climate)
			source_climate.unregister_weather_turf(T)
		if(dest_climate)
			dest_climate.unregister_weather_turf(T)
		for(var/obj/effect/weather_holder/WH in T.vis_contents)
			T.vis_contents -= WH

	// The shuttle's turfs are indoors now. Left on the destination's day/night list (from the level's
	// own sampling, or from a shuttle that parked here before), the next time of day lights up the interior.
	if(dest_v)
		dest_v.daynight_turfs -= covered_turfs

	// Re-register turfs left behind by the shuttle with the source climate and daynight
	for(var/turf/old_turf in old_turfs)
		if(source_climate)
			source_climate.register_weather_turf(old_turf, TRUE)
	source_v?.add_daylight_turfs(old_turfs)

	return 1

//Moves AM to new_turf along with its shuttle. An atom covering several turfs is only taken off the map and added to
//multi_tile_atoms, with new_turf: move_area_to() puts it down once every turf has moved
/datum/shuttle/proc/move_atom(var/atom/movable/AM, var/new_turf, var/rotate, var/list/multi_tile_atoms)
	var/obj/machinery/camera/moved_camera = get_moved_camera(AM)
	if(moved_camera)
		cameranet.removeCamera(moved_camera) //The camera is leaving its old chunks.

	if(AM.locs.len > 1) //If the moved object is on multiple tiles, move it after everything else
		AM.forceMove(null) //Without this, ALL neighbouring turfs attempt to move this object too, resulting in the object getting shifted to north/east
		multi_tile_atoms[AM] = new_turf

	else
		AM.forceMove(new_turf)
		if(moved_camera)
			cameranet.addCamera(moved_camera)

	if(rotate)
		AM.map_element_rotate(rotate)

//Returns the camera that moves along with this atom, if any.
/datum/shuttle/proc/get_moved_camera(var/atom/movable/AM)
	if(istype(AM, /obj/machinery/camera))
		return AM
	if(isrobot(AM))
		var/mob/living/silicon/robot/R = AM
		return R.camera
	return null

/proc/setup_shuttles()

	// Iterate a copy because we may prune the list below.
	var/list/to_init = shuttles.Copy()
	for(var/datum/shuttle/S in to_init)
		switch(S.initialize())
			if(INIT_NO_AREA)
				shuttles -= S
				if(S.is_special() && !S.may_be_absent())
					var/msg = S.starting_area_path ? "- \"[S.starting_area_path]\" was given as a starting area." : ""
					warning("Invalid or missing starting area for [S.name] ([S.type]) [msg]")
				else
					var/msg = S.starting_area_path ? "- \"[S.starting_area_path]\" was given as a starting area." : ""
					log_debug("Invalid or missing starting area for [S.name] ([S.type]) [msg]")
			if(INIT_NO_PORT)
				if(S.is_special())
					warning("Couldn't find a shuttle docking port for [S.name] ([S.type]).")
				else
					log_debug("Couldn't find a shuttle docking port for [S.name] ([S.type]).")
			if(INIT_NO_START)
				if(S.is_special())
					warning("[S.name] ([S.type]) couldn't connect to a destination port on init - unless this is intended, there might be problems.")
				else
					log_debug("[S.name] ([S.type]) couldn't connect to a destination port on init - unless this is intended, there might be problems.")

	// Shuttles from map.load_shuttles get their parking and transit docks now that they're initialized.
	for(var/datum/map_element/shuttle/ME in loaded_shuttle_elements)
		ME.finalize()

	for(var/datum/shuttle/S in shuttles)
		if(S.linked_port) // A shuttle with no docking port can't have docks to set up
			S.post_setup()

	//THE MOST IMPORTANT PIECE OF CODE HERE
	emergency_shuttle.shuttle = escape_shuttle

	if(!emergency_shuttle || !emergency_shuttle.shuttle)
		warning("Emergency shuttle is broken.")

//Custom shuttles
/datum/shuttle/custom
	name = "custom shuttle"
	can_link_to_computer = LINK_FREE
	dockability = SHUTTLE_DOCKING_VISIBLE

/datum/shuttle/proc/show_outline(var/mob/user, var/turf/centered_at)
	if(!user)
		return

	if(!centered_at)
		var/turf/user_turf = get_turf(user)
		if(!user_turf)
			to_chat(user, "You must be standing on a turf!")
			return

		centered_at = get_step(user_turf,usr.dir)

	var/turf/original_center = get_turf(linked_port)

	if(!centered_at)
		to_chat(user, "ERROR: Unable to find center turf!")
		return

	var/offsetX = centered_at.x - original_center.x
	var/offsetY = centered_at.y - original_center.y
	var/datum/coords/offset = new(offsetX,offsetY)

	var/rotate = dir2angle(turn(user.dir,180)) - dir2angle(linked_port.dir)

	var/list/original_coords = list()
	for(var/turf/T in shuttle_contents())
		var/datum/coords/C = new(T.x,T.y)
		original_coords += C

	var/list/new_coords = list()

	var/cosine	= cos(rotate)
	var/sine	= sin(rotate)

	for(var/datum/coords/C in original_coords)
		var/datum/coords/NC = C.add(offset)
		new_coords += NC

		if(rotate)
			var/newX = (cosine	* (NC.x_pos - centered_at.x))	+ (sine		* (NC.y_pos - centered_at.y))	+ centered_at.x
			var/newY = -(sine	* (NC.x_pos - centered_at.x))	+ (cosine	* (NC.y_pos - centered_at.y))	+ centered_at.y

			NC.x_pos = newX
			NC.y_pos = newY

	var/list/images = list()
	for(var/datum/coords/C in new_coords)
		var/turf/T = locate(C.x_pos,C.y_pos,centered_at.z)
		if(!T)
			continue

		var/image/I = image('icons/turf/areas.dmi', icon_state="bluenew")
		I.loc = T
		images += I
		user << I

	var/image/center_img = image('icons/turf/areas.dmi', icon_state="blue") //This is actually RED, honk
	center_img.loc = centered_at
	images += center_img
	user << center_img

	alert(usr,"Press \"Ok\" to remove the images","Magic","Ok")

	if(usr.client)
		for(var/image/I in images)
			usr.client.images -= I
	return

//Throws people off a shuttle back into the station
/datum/shuttle/proc/eject_mobs(var/harder = FALSE)
	var/turf/initial_turf
	var/turf/target_turf
	if(!harder)
		initial_turf = get_step(get_turf(linked_port), opposite_dirs[linked_port.dir])
		target_turf = get_ranged_target_turf(initial_turf, linked_port.dir, 10)

		// Open any doors along the ejection path
		var/turf/check_turf = initial_turf
		var/safety = 0
		var/list/doors_to_open = list()
		while(check_turf)
			for(var/obj/machinery/door/D in check_turf)
				doors_to_open += D
			if(check_turf == target_turf)
				break
			check_turf = get_step(check_turf, linked_port.dir)
			safety++
			if(safety > 12)
				break

		for(var/obj/machinery/door/D in doors_to_open)
			D.open()

	var/list/mobs_to_eject = get_occupants(TRUE)

	if(harder)
		var/obj/structure/inflatable/shelter/S = new(get_turf(linked_port))
		for(var/mob/living/M in mobs_to_eject)
			M.anchored = FALSE
			M.forceMove(S)
			to_chat(M, "<span class='warning'>\The [src] has ejected you!</span>")
		S.ThrowAtStation()
	else
		for(var/mob/living/M in mobs_to_eject)
			M.anchored = FALSE
			M.forceMove(initial_turf)
			M.throw_at(target_turf, rand(5,10), 2)
			M.Knockdown(3)
			to_chat(M, "<span class='warning'>\The [src] has ejected you!</span>")

/datum/shuttle/proc/get_docking_port_offset()
	if(!linked_port)
		return null

	var/low_x = world.maxx
	var/low_y = world.maxy

	for(var/turf/T in shuttle_contents())
		if(T.x < low_x)
			low_x = T.x
		if(T.y < low_y)
			low_y = T.y

	var/offset_x = linked_port.x - low_x
	var/offset_y = linked_port.y - low_y

	return list(offset_x, offset_y)

/datum/shuttle/proc/update_appearance(obj/item/O, mob/user)
	if(!O || !user)
		return
	var/obj/item/device/shuttle_holopainter/sam = O
	if(!istype(sam))
		return
	if(sam.emagged)
		for(var/turf/simulated/wall/shuttle/W in shuttle_contents())
			W.walltype = "swall"
			W.relativewall()
			W.color = "#ff00dd"
		for(var/obj/structure/shuttle/diag_wall/WD in shuttle_contents())
			WD.icon_state = "diagonalWallS"
			WD.color = "#ff00dd"
		for(var/turf/simulated/floor/shuttle/F in shuttle_contents())
			F.icon_state = "clown"
		return
	if(sam.target == "Walls")
		var/used_walltype
		switch(sam.preset)
			if("White Smoothed")
				used_walltype = "swall"
			if("Black Smoothed")
				used_walltype = "bswall"
			if("White Unsmoothed")
				used_walltype = "wall1"
			if("Black Unsmoothed")
				used_walltype = "wall3"
			if("Syndicate")
				used_walltype = "satwall"
			if("Layered")
				used_walltype = "vwall"
			else
				used_walltype = "swall"
		for(var/turf/simulated/wall/shuttle/W in shuttle_contents())
			W.walltype = used_walltype
			W.relativewall()
			if(sam.sel_color)
				W.color = sam.sel_color
		for(var/obj/structure/shuttle/diag_wall/WD in shuttle_contents())
			if(sam.sel_color)
				if(istype(WD,/obj/structure/shuttle/diag_wall/smooth))
					WD.icon_state = "diagonalWallS"
				else
					WD.icon_state = "diagonalWall"
				WD.color = sam.sel_color
			else
				switch(sam.preset)
					if("White Smoothed")
						used_walltype = "diagonalWallS"
					if("Black Smoothed")
						used_walltype = "diagonalWall3S"
					if("White Unsmoothed")
						used_walltype = "diagonalWall"
					if("Black Unsmoothed")
						used_walltype = "diagonalWall3"
					if("Syndicate")
						used_walltype = "diagonalWall3"
					if("Layered")
						used_walltype = "vwall"
					else
						used_walltype = "diagonalWallS"
				WD.icon_state = used_walltype
	else if(sam.target == "Floors")
		var/used_floortype
		switch(sam.preset)
			if("White")
				used_floortype = "floor3"
			if("Blue")
				used_floortype = "floor"
			if("Yellow")
				used_floortype = "floor2"
			if("Red")
				used_floortype = "floor4"
			if("Purple")
				used_floortype = "floor5"
			if("Plated")
				used_floortype = "vfloor"
			if("Cult")
				used_floortype = "cult"
			else
				used_floortype = "floor_recolor"

		for(var/turf/simulated/floor/shuttle/F in shuttle_contents())
			F.icon_state = used_floortype
			if(sam.sel_color)
				F.color = sam.sel_color
	else
		for(var/turf/simulated/floor/shuttle/F in shuttle_contents())
			F.icon_state = initial(F.icon_state)
			F.color = initial(F.color)
		for(var/turf/simulated/wall/shuttle/W in shuttle_contents())
			W.walltype = initial(W.walltype)
			W.update_icon()
			W.color = initial(W.color)
		for(var/obj/structure/shuttle/diag_wall/WD in shuttle_contents())
			WD.icon_state = initial(WD.icon_state)
			WD.color = initial(WD.color)

//Planetary landing zone datum
/datum/landing_zone
	var/list/turf/turf_list = list()
	var/list/saved_turf_data = list() // Saves original turf types/appearance for restoration on departure
	var/datum/weakref/shuttle_ref
	var/datum/weakref/planet_ref
	var/datum/virtual_z/vz
	var/obj/docking_port/destination/planet_surface/docking_port
	var/min_x = 0
	var/min_y = 0
	var/max_x = 0
	var/max_y = 0
	var/port_x = 0
	var/port_y = 0
	var/safe_turfs = 0 // How many turfs under the shuttle were safe to land on (see is_safe_landing_turf()) when the spot was picked

/datum/landing_zone/New(var/datum/shuttle/shuttle, var/datum/planet_type/planet)
	. = ..()
	if(!shuttle || !planet)
		qdel(src)
		return

	if(!shuttle.linked_port || !shuttle.linked_area)
		qdel(src)
		return

	vz = planet.v
	if(!vz)
		qdel(src)
		return

	shuttle_ref = makeweakref(shuttle)
	planet_ref = makeweakref(planet)

	var/list/size = shuttle.get_size()
	if(!size)
		qdel(src)
		return

	var/width = size[1]
	var/height = size[2]

	var/list/landing_info = find_landing_location(shuttle, width, height)
	if(!landing_info)
		qdel(src)
		return

	var/turf/bottom_left = landing_info["bottom_left"]
	min_x = bottom_left.x
	min_y = bottom_left.y
	max_x = bottom_left.x + width - 1
	max_y = bottom_left.y + height - 1
	safe_turfs = landing_info["safe_turfs"]
	var/turf/port_turf = landing_info["port_turf"]
	port_x = port_turf.x
	port_y = port_turf.y
	var/port_dir = landing_info["port_dir"]

	// Populate turf list
	turf_list = block(locate(min_x, min_y, vz.z()), locate(max_x, max_y, vz.z()))

	// Create the docking port
	docking_port = new(port_turf)
	docking_port.dir = port_dir
	docking_port.areaname = "[planet.planet_name] surface"
	docking_port.planet = planet

	if(planet.default_baseturf)
		docking_port.base_turf_type = planet.default_baseturf

	// Save original turf data so we can restore it when the shuttle departs
	for(var/turf/T in turf_list)
		saved_turf_data["[T.x],[T.y]"] = list("type" = T.type, "icon" = T.icon, "icon_state" = T.icon_state, "dir" = T.dir)

/datum/landing_zone/proc/update_turfs()
	turf_list = block(locate(min_x, min_y, vz.z()), locate(max_x, max_y, vz.z()))

//Picks a spot for the shuttle's bottom left corner, at least LANDING_ZONE_EDGE_BUFFER turfs from the vlevel's edges (fewer on a
//planet too small for that). Every turf under the shuttle must be in an area shuttles may crush (not other shuttles, see
//can_land_in()), outside other shuttles' landing zones. Within that the shuttle always lands, on the spot with the most of it safe
//to land on (see is_safe_landing_turf()), then the least rock: open ground of any mix of types first, picked at random, then rock,
//which comes back when the shuttle leaves. Only where there's no room for either does it land on walls, open sea, lava and ruins,
//as few as it can.
//Each spot is checked in constant time against running counts (see landing_zone_sums()): checking every turf of every spot
//one by one takes millions of steps on a big planet, and trips BYOND's infinite loop check.
/datum/landing_zone/proc/find_landing_location(var/datum/shuttle/shuttle, var/x_dim, var/y_dim)
	if(!shuttle?.linked_port || !vz)
		return null

	var/list/offsets = shuttle.get_docking_port_offset()
	if(!offsets || offsets.len < 2)
		return null
	var/port_offset_x = offsets[1]
	var/port_offset_y = offsets[2]

	// Only this window, the vlevel minus its edge buffer, is searched. On a planet too small for the whole buffer it's thinner,
	// but it keeps a turf for the destination port, which sits right outside the shuttle.
	var/buffer_x = min(LANDING_ZONE_EDGE_BUFFER, round((vz.size_x - x_dim) / 2))
	var/buffer_y = min(LANDING_ZONE_EDGE_BUFFER, round((vz.size_y - y_dim) / 2))
	if(buffer_x < 1 || buffer_y < 1)
		return null // The shuttle doesn't fit on the planet
	var/wide = vz.size_x - 2 * buffer_x
	var/high = vz.size_y - 2 * buffer_y
	var/origin_x = vz.x_min + buffer_x // The window's bottom left turf
	var/origin_y = vz.y_min + buffer_y
	var/last_x = min(origin_x + wide - 1, world.maxx)
	var/last_y = min(origin_y + high - 1, world.maxy)
	if(last_x < origin_x || last_y < origin_y)
		return null

	// What each turf in the window is, row by row from the bottom left: TRUE for turfs a shuttle may land on at all,
	// safe to land on, and open ground (safe and not rock), null otherwise
	var/list/crushable_cells = new /list(wide * high)
	var/list/safe_cells = new /list(wide * high)
	var/list/open_cells = new /list(wide * high)
	var/z = vz.z()
	for(var/turf/T in block(locate(origin_x, origin_y, z), locate(last_x, last_y, z)))
		if(!can_land_in(T.loc))
			continue
		var/cell = (T.y - origin_y) * wide + T.x - origin_x + 1
		crushable_cells[cell] = TRUE
		if(is_safe_landing_turf(T))
			safe_cells[cell] = TRUE
			if(!istype(T, /turf/unsimulated/mineral))
				open_cells[cell] = TRUE

	// Other shuttles' landing zones are taken
	for(var/datum/shuttle/S in vz.shuttle_landing_zones)
		if(S == shuttle)
			continue
		var/datum/landing_zone/other = vz.shuttle_landing_zones[S]
		if(!other || other == src || !other.docking_port?.loc)
			continue
		for(var/y = max(other.min_y, origin_y) to min(other.max_y, last_y))
			for(var/x = max(other.min_x, origin_x) to min(other.max_x, last_x))
				crushable_cells[(y - origin_y) * wide + x - origin_x + 1] = null

	var/list/crushable_sums = landing_zone_sums(crushable_cells, wide, high)
	var/list/safe_sums = landing_zone_sums(safe_cells, wide, high)
	var/list/open_sums = landing_zone_sums(open_cells, wide, high)
	var/footprint = x_dim * y_dim
	var/row_len = wide + 1
	var/best_safe = -1 // The most turfs safe to land on of any spot so far, and the most open ground of those spots
	var/best_open = -1
	var/list/best_spots = list() // Each as left + bottom * wide
	for(var/bottom = 0 to high - y_dim)
		var/top = bottom + y_dim
		for(var/left = 0 to wide - x_dim)
			// The spot covers the window's columns left + 1 to right and rows bottom + 1 to top
			var/right = left + x_dim
			var/top_right = top * row_len + right + 1
			var/top_left = top * row_len + left + 1
			var/bottom_right = bottom * row_len + right + 1
			var/bottom_left = bottom * row_len + left + 1
			if(crushable_sums[top_right] - crushable_sums[top_left] - crushable_sums[bottom_right] + crushable_sums[bottom_left] != footprint)
				continue
			var/safe = safe_sums[top_right] - safe_sums[top_left] - safe_sums[bottom_right] + safe_sums[bottom_left]
			if(safe < best_safe)
				continue
			var/open = open_sums[top_right] - open_sums[top_left] - open_sums[bottom_right] + open_sums[bottom_left]
			if(safe == best_safe && open < best_open)
				continue
			if(safe > best_safe || open > best_open)
				best_safe = safe
				best_open = open
				best_spots.len = 0
			best_spots += left + bottom * wide
	if(!best_spots.len)
		return null

	var/spot = pick(best_spots)
	var/turf/T = locate(origin_x + spot % wide, origin_y + round(spot / wide), z)
	var/unsafe = footprint - best_safe
	if(unsafe)
		log_debug("[shuttle.name] found nowhere safe to land on [vz.name], so it lands on [unsafe] turf\s of wall, open sea, lava or ruin at [T.x],[T.y],[z].", FALSE)

	// Calculate the destination docking port position
	var/port_x = T.x + port_offset_x
	var/port_y = T.y + port_offset_y
	var/turf/port_base_turf = locate(port_x, port_y, z)
	var/turf/port_turf = get_step(port_base_turf, shuttle.linked_port.dir)

	// The destination port direction is opposite to the shuttle's port direction
	var/port_dir = turn(shuttle.linked_port.dir, 180)

	return list("bottom_left" = T, "port_turf" = port_turf, "port_dir" = port_dir, "safe_turfs" = best_safe)

//Whether a shuttle may land in this area at all: not in one it can't crush, such as another shuttle's
/datum/landing_zone/proc/can_land_in(var/area/A)
	return A?.shuttle_can_crush

//Whether T is planet surface that is safe to land on: anything but walls, open sea and lava, in any mix. Rock is safe, a shuttle
//can sit in it and it comes back when the shuttle leaves. Walls aren't, even the planets' rock walls: they can't be mined through.
/datum/landing_zone/proc/is_safe_landing_turf(var/turf/T)
	if(!istype(T.loc, /area/planet))
		return FALSE
	if(istype(T, /turf/simulated/wall) || istype(T, /turf/unsimulated/wall) || istype(T, /turf/unsimulated/beach/water) || istype(T, /turf/unsimulated/floor/planetary/lava))
		return FALSE
	return TRUE

//Running counts for find_landing_location(): sums[y * (wide + 1) + x + 1] is how many of the turfs in the window's first x columns
//and first y rows are flagged in cells, so any rectangle's count takes four lookups.
/datum/landing_zone/proc/landing_zone_sums(var/list/cells, var/wide, var/high)
	var/row_len = wide + 1
	var/list/sums = new /list(row_len * (high + 1))
	for(var/i = 1 to row_len)
		sums[i] = 0
	var/cell = 0
	for(var/y = 1 to high)
		var/row = y * row_len
		var/below = row - row_len
		var/row_count = 0
		sums[row + 1] = 0
		for(var/x = 1 to wide)
			cell++
			if(cells[cell])
				row_count++
			sums[row + x + 1] = sums[below + x + 1] + row_count
	return sums

//Returns TRUE if the given rectangle (absolute coordinates) overlaps the landing zone of any other shuttle in this virtual z
/datum/landing_zone/proc/overlaps_other_lz(var/datum/shuttle/shuttle, var/x1, var/y1, var/x2, var/y2)
	if(!vz)
		return FALSE
	for(var/datum/shuttle/S in vz.shuttle_landing_zones)
		if(S == shuttle)
			continue
		var/datum/landing_zone/other = vz.shuttle_landing_zones[S]
		if(!other || other == src || !other.docking_port?.loc)
			continue
		if(x1 <= other.max_x && x2 >= other.min_x && y1 <= other.max_y && y2 >= other.min_y)
			return TRUE
	return FALSE

//Returns TRUE if the shuttle can still land here: nothing it can't crush has come into the footprint (e.g. another shuttle), no less
//of it is safe to land on than when the spot was picked (e.g. a room drawn with blueprints, which a new search avoids), and no other
//shuttle's landing zone overlaps it
/datum/landing_zone/proc/is_still_valid(var/datum/shuttle/shuttle)
	if(!vz || !docking_port?.loc)
		return FALSE
	if(shuttle && (shuttle.current_port == docking_port || shuttle.destination_port == docking_port)) //We're sitting on it or already flying to it, complete_flight() handles that case
		return TRUE
	update_turfs()
	var/safe = 0
	for(var/turf/T in turf_list)
		if(!can_land_in(T.loc))
			return FALSE
		if(is_safe_landing_turf(T))
			safe++
	if(safe < safe_turfs)
		return FALSE
	return !overlaps_other_lz(shuttle, min_x, min_y, max_x, max_y)

/datum/landing_zone/proc/spawn_warnings()
	clear_warnings()
	for(var/turf/T in turf_list)
		var/is_corner = is_corner_turf(T)
		new /obj/effect/landing_zone(T, corner = is_corner)

/datum/landing_zone/proc/clear_warnings()
	update_turfs()
	for(var/turf/T in turf_list)
		for(var/obj/effect/landing_zone/overlay in T)
			qdel(overlay)

/datum/landing_zone/proc/reset_turfs()
	// Turf type restoration is handled by move_area_to's saved_ground_turfs mechanism.
	// Re-fetch turf references and re-register weather/daynight for the restored turfs.
	update_turfs()
	var/datum/climate/C = SSweather.get_climate(vz)
	for(var/turf/T in turf_list)
		C?.register_weather_turf(T, TRUE)
	vz?.add_daylight_turfs(turf_list)

/datum/landing_zone/proc/is_corner_turf(var/turf/T)
	if(!turf_list.len || !T)
		return FALSE

	var/min_x = world.maxx
	var/max_x = 0
	var/min_y = world.maxy
	var/max_y = 0

	for(var/turf/check in turf_list)
		if(check.x < min_x) min_x = check.x
		if(check.x > max_x) max_x = check.x
		if(check.y < min_y) min_y = check.y
		if(check.y > max_y) max_y = check.y

	return (T.x == min_x || T.x == max_x) && (T.y == min_y || T.y == max_y)

/datum/landing_zone/Destroy()
	clear_warnings()
	if(docking_port)
		qdel(docking_port)
		docking_port = null
	turf_list = null
	saved_turf_data = null
	shuttle_ref = null
	planet_ref = null
	return ..()

#undef INIT_SUCCESS
#undef INIT_NO_AREA
#undef INIT_NO_PORT
#undef INIT_NO_START
