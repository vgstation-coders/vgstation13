/obj/structure/shuttle
	name = "shuttle"
	icon = 'icons/turf/shuttle.dmi'

/obj/structure/shuttle/window
	name = "shuttle window"
	icon = 'icons/obj/podwindows.dmi'
	icon_state = "1"
	density = 1
	opacity = 0
	anchored = 1

/obj/structure/shuttle/window/map_element_rotate(angle) //WOW
	src.transform = turn(src.transform, angle)

/obj/structure/shuttle/window/Cross(atom/movable/mover, turf/target, height=1.5, air_group = 0)
	if(!height || air_group)
		return 0
	else
		return ..()

/obj/structure/shuttle/engine
	name = "engine"
	density = 1
	anchored = 1.0
	layer = BELOW_OBJ_LAYER
	/// In hyperspace, the hyperspace it stands over when it's on a space tile, so space doesn't show through around it
	var/image/hyperspace_underlay

/obj/structure/shuttle/engine/after_shuttle_move(datum/shuttle_move/move, turf/old_turf)
	..()
	update_hyperspace_underlay(move.shuttle.saved_ground_turfs["[x],[y],[z]"])

/// Shows the hyperspace its tile covers beneath it, or stops if it left hyperspace.
/// `ground` is what its tile covered, as /datum/shuttle/var/saved_ground_turfs keeps it.
/obj/structure/shuttle/engine/proc/update_hyperspace_underlay(list/ground)
	if(hyperspace_underlay)
		underlays -= hyperspace_underlay
		hyperspace_underlay = null
	if(!istype(loc, /turf/space) || !ground || !ispath(ground["type"], /turf/space/transit))
		return
	hyperspace_underlay = image(ground["icon"], icon_state = ground["icon_state"], dir = ground["dir"])
	underlays += hyperspace_underlay

/obj/structure/shuttle/engine/heater
	name = "heater"
	desc = "A pre-heater of a design so old nobody remembers what it burns. Nobody has ever had to refuel one, either."
	icon_state = "heater"

/obj/structure/shuttle/engine/heater/proc/activate()
	flick("heater_warmup",src)
	icon_state = "heater_on"

/obj/structure/shuttle/engine/heater/proc/deactivate()
	if(icon_state != "heater_on") // Never warmed up, like a departure called off early
		return
	flick("heater_cooldown",src)
	icon_state = "heater"

/obj/structure/shuttle/engine/heater/cultify()
	new /obj/structure/cult/pylon(loc)
	..()

/obj/structure/shuttle/engine/platform
	name = "platform"
	icon_state = "platform"

/obj/structure/shuttle/engine/propulsion
	name = "propulsion"
	desc = "A propulsion nozzle. It has flown for free since before anyone can remember, and it isn't about to start charging now."
	icon_state = "propulsion"
	opacity = 1
	var/exhaust_type = /obj/item/projectile/fire_breath/shuttle_exhaust
	var/destroyed = 0

/obj/structure/shuttle/engine/propulsion/ex_act(severity)
	switch(severity)
		if(1.0)
			die()
		if(2.0)
			if(prob(50))
				die()

/obj/structure/shuttle/engine/propulsion/proc/die()
	icon_state = "propulsion_dead"
	destroyed = 1

/obj/structure/shuttle/engine/heater/DIY
	name = "shuttle engine pre-igniter"
	desc = "A pre-igniter for a homemade shuttle engine. It has to face an engine on the next tile."
	var/obj/structure/shuttle/engine/propulsion/DIY/connected_engine
	anchored = FALSE
	verb_rotates = TRUE
	alt_click_rotates = TRUE

/obj/structure/shuttle/engine/heater/DIY/proc/try_connect()
	if(!anchored)
		desc = initial(desc)
		return FALSE
	disconnect()

	for(var/obj/structure/shuttle/engine/propulsion/DIY/D in range(1,src))
		if(D.anchored && !D.destroyed && !D.heater && D.dir == dir && D.loc == get_step(src,dir))
			D.heater = src
			connected_engine = D
			desc += " It is connected to an engine." // have to do both, because only one of the parts' try_connect()s runs
			D.desc = initial(D.desc) + " It is connected to a preheater."
			return TRUE
	desc = initial(desc)
	return FALSE

/obj/structure/shuttle/engine/heater/DIY/proc/disconnect()
	if(connected_engine)
		connected_engine.heater = null // prevent infinite recursion and subsequent serb CPU fire
		connected_engine.disconnect()
	connected_engine = null
	src.desc = initial(src.desc)

/obj/structure/shuttle/engine/heater/DIY/attackby(obj/item/I, mob/user)
	if(I.is_wrench(user) && wrenchAnchor(user, I, 5 SECONDS))
		return TRUE
	return ..()

/obj/structure/shuttle/engine/heater/DIY/canAffixHere(var/mob/user)
	if(src.anchored) // always allow unbolting, a la don't bug out if someone removes the engine
		return ..()
	for(var/obj/structure/shuttle/engine/propulsion/DIY/D in range(1,src))
		if(D.anchored && !D.heater && D.dir == dir && D.loc == get_step(src,dir))
			return ..()
	to_chat(user, "<span class = 'warning'>There is no engine within range of \the [src] it can connect to.</span>")
	return FALSE

/obj/structure/shuttle/engine/heater/DIY/wrenchAnchor(var/mob/user, var/obj/item/I, var/time_to_wrench = 3 SECONDS)
	.=..()
	if(.)
		if(!anchored)
			disconnect()
		else if(!connected_engine)
			try_connect()



/obj/structure/shuttle/engine/propulsion/DIY
	name = "shuttle engine"
	desc = "A homemade shuttle engine. It needs a pre-igniter behind it, facing the same way."
	var/obj/structure/shuttle/engine/heater/DIY/heater = null
	anchored = FALSE
	verb_rotates = TRUE
	alt_click_rotates = TRUE

/obj/structure/shuttle/engine/propulsion/DIY/proc/disconnect()
	if(heater)
		heater.disconnect()
	heater = null
	desc = initial(desc)

/obj/structure/shuttle/engine/propulsion/DIY/proc/try_connect()
	if(!anchored)
		desc = initial(desc)
		return FALSE
	disconnect()
	for(var/obj/structure/shuttle/engine/heater/DIY/D in range(1,src))
		if(D.anchored && !D.connected_engine && D.dir == dir && loc == get_step(D,D.dir))
			heater = D
			D.connected_engine = src
			desc += " It is connected to a preheater."
			D.desc = initial(D.desc) + " It is connected to an engine."
			return TRUE
	desc = initial(desc)
	return FALSE

// find and rectify black-swan type weirdness, i.e. varedit / singuloo unanchoring the engine parts or a push wizard teleporting them away
// the shuttle should NOT work if one of the heaters has been magicked halfway across the station, so check for it!
/obj/structure/shuttle/engine/propulsion/DIY/proc/retard_checks()
	if(!heater) // no point disconnecting if there is no heater
		return
	if(!heater.anchored || anchored) // we've somehow gotten unanchored
		disconnect()
		return
	if(loc != get_step(heater,heater.dir)) // we're not next to the heater anymore
		disconnect()
		return

/obj/structure/shuttle/engine/propulsion/DIY/attackby(obj/item/I, mob/user)
	if(I.is_wrench(user))
		return wrenchAnchor(user, I, 5 SECONDS)
	return ..()

/obj/structure/shuttle/engine/propulsion/DIY/wrenchAnchor(var/mob/user, var/obj/item/I, var/time_to_wrench = 3 SECONDS)
	.=..()
	if(.)
		if(!anchored)
			disconnect()
		else if(!heater)
			try_connect()

/obj/structure/shuttle/engine/propulsion/DIY/canAffixHere(var/mob/user)
	var/turf/T = get_step(src, dir)
	if(!istype(T, /turf/space) || !istype(T,/turf/unsimulated/floor/planetary))
		to_chat(user, "<span class = 'warning'>\The [src] must be facing and bordering space to be affixed.</span>")
		return FALSE
	for(var/obj/O in loc)
		if(O.flow_flags & ON_BORDER && dir == O.dir)
			to_chat(user, "<span class = 'warning''>\The [O] is blocking engine flow to space.</span>")
			return FALSE
	return ..()

/obj/structure/shuttle/engine/propulsion/proc/shoot_exhaust(forward=9, backward=9, var/turf/source_turf)
	if(!anchored || destroyed)
		return
	var/turf/target = get_edge_target_turf(src,dir)
	var/turf/T = source_turf
	if (!T)
		T = get_turf(src)
	var/kind = current_exhaust_type()
	engine_behind()?.fired() // A ship engine behind it lights up while it fires
	var/obj/item/projectile/fire_breath/A = new kind(T)
	A.max_range = forward

	for(var/i=0, i<2, i++)
		A.original = target
		A.starting = T
		A.shot_from = src
		A.current = T
		A.yo = target.y - T.y
		A.xo = target.x - T.x
		A.OnFired()
		spawn()
			A.process()

		target = get_edge_target_turf(src,opposite_dirs[dir])
		sleep(6)
		A = new kind(T)
		A.max_range = backward

/obj/structure/shuttle/engine/propulsion/left
	icon_state = "propulsion_l"

/obj/structure/shuttle/engine/propulsion/right
	icon_state = "propulsion_r"


/obj/structure/shuttle/engine/propulsion/cultify()
	var/turf/T = get_turf(src)
	if(T)
		T.ChangeTurf(/turf/simulated/wall/cult)
	..()

/obj/structure/shuttle/engine/propulsion/burst
	name = "burst"

/obj/structure/shuttle/engine/propulsion/burst/left
	icon_state = "burst_l"

/obj/structure/shuttle/engine/propulsion/burst/right
	icon_state = "burst_r"

/obj/structure/shuttle/engine/router
	name = "router"
	icon_state = "router"

// -- NRV HORIZON --

var/ship_has_power = TRUE
var/list/large_engines = list()

/obj/structure/shuttle/engine/propulsion/horizon
	var/largeness = 0 // How much extra turfs we are on.

	plane = EFFECTS_PLANE
	layer = HORIZON_EXHAUST_LAYER
	exhaust_type = /obj/item/projectile/fire_breath/shuttle_exhaust/horizon

/obj/structure/shuttle/engine/propulsion/horizon/initialize(mapload)
	. = ..()
	large_engines += src

/obj/structure/shuttle/engine/propulsion/horizon/Destroy()
	large_engines -= src
	. = ..()

// Calls the parents on all the turfs we occupy.
/obj/structure/shuttle/engine/propulsion/horizon/shoot_exhaust(forward=9, backward=9, var/turf/source_turf)
	for (var/dx = 0 to largeness)
		spawn()
			var/turf/T = locate(src.x + dx, src.y, src.z)
			..(forward, backward, T)

/obj/structure/shuttle/engine/propulsion/horizon/large_engine
	bound_height = 64
	bound_width = 64
	icon = 'icons/2x2.dmi'
	icon_state = "large_engine"
	largeness = 1

/obj/structure/shuttle/engine/propulsion/horizon/huge_engine
	bound_height = 96
	bound_width = 96
	icon = 'icons/3x3.dmi'
	icon_state = "huge_engine"
	largeness = 2

// -- NTEV ODYSSEY --

/obj/structure/shuttle/engine/propulsion/odyssey
	icon_state = "propulsion"
	opacity = 0 // Doesn't block line of sight
	var/hyperspace_firing = FALSE
	var/hyperspace_fire_delay = 5 SECONDS

// Named after the ship, which can be a new one every round (see get_ship_name()) and renamed during it
/obj/structure/shuttle/engine/propulsion/odyssey/initialize(mapload)
	. = ..()
	follow_ship_name()

/obj/structure/shuttle/engine/propulsion/odyssey/name_after_ship()
	name = "[map.get_ship_name()] propulsion engine"

/obj/structure/shuttle/engine/propulsion/odyssey/proc/start_hyperspace_firing()
	if(hyperspace_firing || destroyed)
		return
	hyperspace_firing = TRUE
	hyperspace_fire_loop()

/obj/structure/shuttle/engine/propulsion/odyssey/proc/stop_hyperspace_firing()
	hyperspace_firing = FALSE

/obj/structure/shuttle/engine/propulsion/odyssey/fires_in_hyperspace()
	return hyperspace_firing

/obj/structure/shuttle/engine/propulsion/odyssey/proc/hyperspace_fire_loop()
	set waitfor = FALSE
	while(hyperspace_firing && !destroyed && !QDELETED(src))
		sleep(hyperspace_fire_delay)
		if(hyperspace_firing && !destroyed && !QDELETED(src) && fires_exhaust())
			shoot_exhaust(backward = 3)

/obj/structure/shuttle/engine/propulsion/odyssey/left
	icon_state = "propulsion_l"

/obj/structure/shuttle/engine/propulsion/odyssey/right
	icon_state = "propulsion_r"
