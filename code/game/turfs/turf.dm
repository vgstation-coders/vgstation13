/turf
	icon = 'icons/turf/floors.dmi'
	plane = TURF_PLANE
	layer = TURF_LAYER
	luminosity = 0

	cardinal_reflect = TRUE

	//for floors, use is_plating(), is_metal_floor() and is_light_floor()
	var/intact = 1
	var/turf_flags = 0

	//icon stuff
	var/base_icon_state
	var/min_icon_states = 0
	var/max_icon_states = 0
	var/variance = 50 // % chance to use varied icon state
	var/edge_priority = 0 // higher priority edges are placed over lower-priority ones
	var/edge_flags = 0
	var/edge_overlay_type = /obj/effect/edge_overlay
	var/list/datum/weakref/edge_overlays

	//properties for open tiles (/floor)
	var/oxygen = 0
	var/carbon_dioxide = 0
	var/nitrogen = 0
	var/toxins = 0
	var/list/misc_gases //associative list of gas names and amounts. eg. to add N2O to a turf: misc_gases = list(GAS_SLEEPING = 36000)

	//properties for airtight tiles (/wall)
	var/thermal_conductivity = 0.05
	var/heat_capacity = 1

	//properties for both
	var/temperature = T20C

	var/blocks_air = 0

	// Bot shit
	var/targetted_by=null

	var/list/turfdecals

	// Flick animation shit
	var/atom/movable/overlay/c_animation = null

	// Powernet /datum/power_connections.  *Uninitialized until used to conserve memory*
	var/list/power_connections = null

	var/protect_infrastructure = FALSE //protect cables/pipes from explosive damage

	// holy water
	var/holy = 0

	// left by bullets that went all the way through
	var/bullet_marks = 0
	var/list/bullet_mark_icons // Their pictures, which are in our overlays, kept so a shuttle can carry them (see transfer_to())
	penetration_dampening = 10
	// if STANDING     ON THE EDGE        OF THE z-level will transition you to another
	var/can_border_transition = 0

/*
 * Technically obsoleted by base_turf
	//For building on the asteroid.
 	var/under_turf = /turf/space
 */

	var/turf_speed_multiplier = 1

	var/explosion_block = 0 //efficacy at blocking explosions. Invulnerable walls set to 9999

	// This is the placed to store data for the holomap.
	var/list/image/holomap_data

	// Map element which spawned this turf
	var/datum/map_element/map_element

	var/image/viewblock

	var/volume_mult = 1 //how loud are things on this turf?

	var/holomap_draw_override = HOLOMAP_DRAW_NORMAL

	var/last_beam_damage = 0

	var/mute_time = 0

	var/datum/paint_overlay/paint_overlay = null

	var/list/footstep_sound
	var/list/footstep_sound_barefoot
	var/list/footstep_sound_claw

	//reagent stuff
	var/list/turf_reagents //a list of reagent ids, associated with their relative amount. eg WATER=1 these numbers should sum to 1, though.
	var/reagent_interaction_flags = 0
	var/turf_reagent_amount = null // null = do not make any reagents and skip the code
	var/turf_reagent_method = TOUCH
	var/turf_reagents_limited = null // if a non-null value, will treat it as a limited resivoir and will drain by reducing this number.
	var/turf_reagents_temp = 0 //this uses strange reagent temperature stuff. i don't know what kind of unit method it's using but it's here regardless.

	var/datum/virtual_z/v = null // virtual z level

	var/player_entries = 0

/turf/examine(mob/user)
	..()
	if(bullet_marks)
		to_chat(user, "It has [bullet_marks > 1 ? "some holes" : "a hole"] in it.")

/turf/proc/process()
	set waitfor = FALSE
	universe.OnTurfTick(src)
	if((reagent_interaction_flags & TURF_REAGENT_PROCESS))
		for(var/mob/M in contents)
			GiveReagentsTo(M)

/turf/New()
	// Lazy list inits
	edge_overlays = list()
	footstep_sound = list()
	footstep_sound_barefoot = list()
	footstep_sound_claw = list()

	if(skip_turf_init)
		return

	..()

	footstep_sound = sounds_floor
	footstep_sound_barefoot = sounds_floor_barefoot
	footstep_sound_claw = sounds_floor_claw
	if(!base_icon_state)
		base_icon_state = icon_state
	pick_icon_state()

	// Fire stuff
	if(!thermal_material)
		flammable = FALSE
		return
	else
		if(!autoignition_temperature)
			autoignition_temperature = thermal_material.autoignition_temperature
		if(thermal_mass)
			initial_thermal_mass = thermal_mass
		fire_protection = world.time

/turf/proc/pick_icon_state()
	if(base_icon_state && max_icon_states && prob(variance))
		icon_state = "[base_icon_state][rand(min_icon_states,max_icon_states)]"

/turf/initialize()
	if(skip_turf_init)
		return
	..()
	if(loc)
		var/area/A = loc
		A.area_turfs += src
		if (A.alert_holder)
			A.alert_holder.add_turf(src)
	for(var/atom/movable/AM in src)
		src.Entered(AM)
		if(istype(AM, /obj/effect/edge_overlay))
			var/obj/effect/edge_overlay/edge = AM
			if(edge.turf_type == src.type || edge.priority <= edge_priority)
				qdel(edge)
	if(opacity)
		has_opaque_atom = TRUE
	if((edge_flags & EDGE_CARDINAL) && !(turf_flags & DEFER_EDGING))
		update_edges()

	// MultiZ support
	if(HasBelow(src.z))
		var/turf/below = GetBelow(src)
		if(below)
			below.openspace_update(src)

/turf/ex_act(severity)
	return 0

/turf/can_mech_drill(obj/item/mecha_parts/mecha_equipment/tool/drill/drill)
	return MECHDRILL_DELAY_NORMAL

/turf/bullet_act(var/obj/item/projectile/Proj)
	if(istype(Proj ,/obj/item/projectile/bullet/gyro))
		explosion(src, -1, 0, 2)
	if(Proj.destroy)
		src.ex_act(2)
	..()
	return 0

/turf/Exit(atom/movable/mover, atom/target)
	if(reagent_interaction_flags & TURF_REAGENT_EXIT)
		GiveReagentsTo(mover)
	return TRUE

/turf/Exited(atom/movable/mover, atom/newloc)
	..()
	INVOKE_EVENT(src, /event/exited, "mover" = mover, "location" = src, "newloc" = newloc)

/turf/Enter(atom/movable/mover, atom/oldloc, check_contents = FALSE)
	. = ..()
	if(check_contents && .)
		for(var/atom/movable/AM in src)
			if(!AM.Cross(mover))
				return FALSE
	if(reagent_interaction_flags & TURF_REAGENT_ENTER)
		GiveReagentsTo(mover)


/turf/proc/AddTracks(var/typepath,var/bloodDNA,var/comingdir,var/goingdir,var/bloodcolor=DEFAULT_BLOOD,var/luminous=FALSE)
	var/obj/effect/decal/cleanable/blood/tracks/tracks = locate(typepath) in src
	if(!tracks)
		tracks = new typepath(src)
	tracks.AddTracks(bloodDNA,comingdir,goingdir,bloodcolor,luminous)

var/highest_player_entry = 0

/turf/Entered(atom/movable/A as mob|obj, atom/OldLoc)
	if(movement_disabled)
		to_chat(usr, "<span class='warning'>Movement is admin-disabled.</span>")//This is to identify lag problems
		return

	if(ismob(A))
		var/mob/M = A
		if(M.client)
			player_entries++
			if(player_entries > highest_player_entry)
				highest_player_entry = player_entries

		//footstep decal code
		if(istype(M, /mob/living/carbon/human))
			var/mob/living/carbon/human/Person = M
			if(Person.on_foot())
				// Tracking blood
				var/list/bloodDNA = null
				var/bloodcolor=""

				// Do we have shoes?
				if(Person.shoes)
					var/obj/item/clothing/shoes/S = Person.shoes
					if(S.track_blood && S.blood_DNA)
						bloodDNA   = S.blood_DNA
						bloodcolor = S.blood_color
						S.track_blood = max(round(S.track_blood - 1, 1),0)
				else
					if(Person.track_blood && Person.feet_blood_DNA)
						bloodDNA   = Person.feet_blood_DNA
						bloodcolor = Person.feet_blood_color
						Person.track_blood = max(round(Person.track_blood - 1, 1),0)

				if(bloodDNA)
					AddTracks(Person.get_footprint_type(),bloodDNA,Person.dir,0,bloodcolor,Person.luminous_feet()) // Coming
					if(Adjacent(OldLoc) && istype(OldLoc,/turf))
						var/turf/from = OldLoc
						from.AddTracks(Person.get_footprint_type(),bloodDNA,0,Person.dir,bloodcolor,Person.luminous_feet()) // Going

				bloodDNA = null
		//end footstep decal code


	//THIS IS OLD TURF ENTERED CODE
	var/loopsanity = 100



	var/obj/A_obj = A
	if(!src.has_gravity())
		inertial_drift(A)
	else if(istype(A_obj))
		var/obj/effect/overlay/puddle/ice/this_puddle = locate(/obj/effect/overlay/puddle/ice) in src
		if(!this_puddle || !A_obj.last_move)
			A.inertia_dir = 0
		else
			A.process_inertia_ignore_gravity(src)
	else
		A.inertia_dir = 0

	..()
	INVOKE_EVENT(src, /event/entered, "mover" = A, "location" = src, "oldloc" = OldLoc)
	var/objects = 0
	if(A && A.flags & PROXMOVE)
		for(var/atom/Obj in range(1, src))
			if(objects > loopsanity)
				break
			objects++
			if(Obj.flags & PROXMOVE)
				spawn( 0 )
					Obj.HasProximity(A, 1)
	if (ishuman(A) && paint_overlay)
		paint_overlay.add_paint_to_feet(A)
	// THIS IS NOW TRANSIT STUFF
	if ((!(A) || src != A.loc))
		return
	if (!(src.can_border_transition))
		return
	if(ticker && ticker.mode)
		// Okay, so let's make it so that people can travel z levels but not nuke disks!
		// if(ticker.mode.name == "nuclear emergency")	return
		if(!v)
			return
		if(v.movementJammed)
			return
		if(!v.can_be_drifted_across())
			v.movementJammed = TRUE // Too small to use any transitioning; fix incorrectly-set param
			return
		if(istype(A, /obj/item/projectile/meteor)) // Odyssey's micrometeors spawn from the edge of the map; without this they will immediately transition to a random v-level before striking the shuttle.
			return
		if(A.locked_to) // Goes where that goes
			return
		if (src.x <= v.x_min + TRANSITIONEDGE || src.x >= v.x_max - TRANSITIONEDGE || src.y <= v.y_min + TRANSITIONEDGE || src.y >= v.y_max - TRANSITIONEDGE)
			drift_off_edge(A)

	if(A && A.opacity)
		has_opaque_atom = TRUE // Make sure to do this before reconsider_lights(), incase we're on instant updates. Guaranteed to be on in this case.
		reconsider_lights()

// A has reached the edge of this turf's vLevel. Takes it to the opposite edge of the vLevel it leads to, along with what
// it's pulling and whoever they're cuffed to.
/turf/proc/drift_off_edge(atom/movable/A)
	var/edge
	if(src.x <= v.x_min + TRANSITIONEDGE)
		edge = WEST
	else if(src.x >= v.x_max - TRANSITIONEDGE)
		edge = EAST
	else if(src.y <= v.y_min + TRANSITIONEDGE)
		edge = SOUTH
	else
		edge = NORTH

	var/list/contents_brought = get_drifting_contents(A)
	for(var/obj/item/weapon/disk/nuclear/nuclear in contents_brought)
		qdel(nuclear)
	if(QDELETED(A))
		return

	var/datum/virtual_z/move_to_v = v.get_crosswrap(edge)
	var/randomize_drift_position = !move_to_v // if true, randomizes where you'll end up on the new V-level
	if(!move_to_v)
		move_to_v = v.transitionLoops ? v : v.pick_drift_destination()

	// Prevent MoMMIs from leaving the derelict and to ensure Exile Implants work properly.
	for(var/mob/living/L in contents_brought)
		if(L.locked_to_v)
			if(v != L.locked_to_v)
				to_chat(L, "<span class='warning'>You find your way back.</span>")
			if(move_to_v != L.locked_to_v)
				move_to_v = L.locked_to_v
				randomize_drift_position = TRUE

	var/turf/destination = move_to_v.get_drift_landing(edge, randomize_drift_position ? null : src)
	if(!destination)
		return

	var/list/companions = list()
	for(var/atom/movable/AM in get_drift_companions(A))
		if(can_drift_along(AM, move_to_v))
			companions += AM

	// Cuffs break when one of the two is suddenly far from the other, which they would be until both have moved
	for(var/mob/living/carbon/C in companions + A)
		C.mutual_cuffs_drifting = TRUE

	var/heading = A.last_move
	A.forceMove(destination)
	A.last_move = heading // Not the direction of the jump
	for(var/atom/movable/AM in companions)
		if(!QDELETED(AM))
			AM.forceMove(destination)

	for(var/mob/living/carbon/C in companions + A)
		C.mutual_cuffs_drifting = FALSE

	spawn(0) // Once the move that got A here is over
		if(!QDELETED(A) && A.loc == destination)
			if(!destination.has_gravity())
				destination.inertial_drift(A)
			if(istype(A, /obj/item/projectile))
				var/obj/item/projectile/P = A
				P.reset()//fixing linear projectile movement

// A, everything in it, and the same for whatever is locked to it, such as a vehicle's riders
/turf/proc/get_drifting_contents(atom/movable/A)
	. = recursive_type_check(A)
	for(var/atom/movable/AM in A.locked_atoms)
		. |= recursive_type_check(AM)

// What A is pulling, and whoever either of them is cuffed to
/turf/proc/get_drift_companions(atom/movable/A)
	. = list()
	var/mob/living/puller = A
	if(istype(puller) && puller.pulling && !puller.pulling.anchored && get_dist(A, puller.pulling) <= 2) // They're a step behind
		. += puller.pulling
	for(var/mob/living/carbon/C in list(A) + .)
		var/mob/living/carbon/partner = C.mutual_handcuffed_to
		if(partner && partner != A && get_dist(C, partner) <= 3) // As far as the cuffs stretch
			. |= partner

// Whether a companion can come along to this vLevel. The nuclear disk is lost in space either way.
/turf/proc/can_drift_along(atom/movable/AM, datum/virtual_z/move_to_v)
	if(!isturf(AM.loc) || AM.locked_to)
		return FALSE
	var/list/contents_brought = get_drifting_contents(AM)
	for(var/mob/living/L in contents_brought)
		if(L.locked_to_v && L.locked_to_v != move_to_v)
			return FALSE
	for(var/obj/item/weapon/disk/nuclear/nuclear in contents_brought)
		qdel(nuclear)
	return !QDELETED(AM)

// Whether there's any room between the vLevel's edges for something to land clear of them
/datum/virtual_z/proc/can_be_drifted_across()
	return size_x >= TRANSITIONEDGE * 2 + 5 && size_y >= TRANSITIONEDGE * 2 + 5

// The vLevel this edge was set to lead to, if any
/datum/virtual_z/proc/get_crosswrap(edge)
	if(transition_crosswrap_v?.len != 4)
		return null
	var/datum/virtual_z/crosswrap = transition_crosswrap_v[list(NORTH, SOUTH, EAST, WEST).Find(edge)]
	if(isnum(crosswrap))
		crosswrap = map.getVLevel(crosswrap)
	if(istype(crosswrap) && crosswrap.can_be_drifted_across())
		return crosswrap
	return null

// Another vLevel in the same channel, or this one if there are none
/datum/virtual_z/proc/pick_drift_destination()
	var/list/destinations = list()
	var/list/listed = accessable_v_levels[transition_channel]
	for(var/key in listed)
		var/datum/virtual_z/vz = map.getVLevel(text2num(key))
		if(vz && vz != src && !vz.movementJammed && vz.can_be_drifted_across())
			destinations[vz] = listed[key]
	return pickweight(destinations) || src

// Where something that left another vLevel by this edge appears: just inside the opposite one. If it came straight
// across from a turf, that's level with it, otherwise anywhere along the edge, on open ground if there is any.
/datum/virtual_z/proc/get_drift_landing(edge, turf/across_from)
	if(!can_be_drifted_across())
		return null
	var/turf/landing
	for(var/i in 1 to 20)
		var/landing_x = rand(x_min + TRANSITIONEDGE + 2, x_max - TRANSITIONEDGE - 2)
		var/landing_y = rand(y_min + TRANSITIONEDGE + 2, y_max - TRANSITIONEDGE - 2)
		if(across_from)
			landing_x = clamp(x_min + across_from.x - across_from.v.x_min, x_min + TRANSITIONEDGE + 1, x_max - TRANSITIONEDGE - 1)
			landing_y = clamp(y_min + across_from.y - across_from.v.y_min, y_min + TRANSITIONEDGE + 1, y_max - TRANSITIONEDGE - 1)
		switch(edge)
			if(WEST)
				landing_x = x_max - TRANSITIONEDGE - 2
			if(EAST)
				landing_x = x_min + TRANSITIONEDGE + 1
			if(SOUTH)
				landing_y = y_max - TRANSITIONEDGE - 2
			if(NORTH)
				landing_y = y_min + TRANSITIONEDGE + 1
		landing = locate(landing_x, landing_y, z())
		if(across_from || !landing || !is_blocked_turf(landing))
			break
	return landing

/turf/proc/is_plating()
	return 0
/turf/proc/can_place_cables(var/override_space = FALSE)
	return is_plating()
/turf/proc/is_asteroid_floor()
	return 0
/turf/proc/is_metal_floor()
	return 0
/turf/proc/is_light_floor()
	return 0
/turf/proc/is_grass_floor()
	return 0
/turf/proc/is_wood_floor()
	return 0
/turf/proc/is_carpet_floor()
	return 0
/turf/proc/is_arcade_floor()
	return 0
/turf/proc/is_slime_floor()
	return 0
/turf/proc/is_mineral_floor()
	return 0
/turf/proc/is_plated_catwalk()
	return 0
/turf/proc/return_siding_icon_state()		//used for grass floors, which have siding.
	return 0

/turf/proc/inertial_drift(atom/movable/A as mob|obj)
	if(!(A.last_move))
		return

	if(src.x > 2 && src.x < (world.maxx - 1) && src.y > 2 && src.y < (world.maxy - 1))
		A.process_inertia(src)

	return

/turf/proc/levelupdate()
	for(var/obj/O in src)
		if(O.level == 1)
			O.hide(src.intact)

// override for space turfs, since they should never hide anything
/turf/space/levelupdate()
	for(var/obj/O in src)
		if(O.level == 1)
			O.hide(0)

// Removes all signs of lattice on the pos of the turf -Donkieyo
/turf/proc/RemoveLattice()
	var/obj/structure/lattice/L = locate(/obj/structure/lattice, src)
	if(L)
		QDEL_NULL (L)

/turf/proc/add_dust()
	return

/// Lightweight turf change for procedural planet generation (space -> unsimulated only).
/// Skips connections, zones, SSair, universe notifications, holomap, and edge processing.
/// Falls back to full ChangeTurf if source is not /turf/space.
/turf/proc/ChangeTurfPlanetGen(var/turf/N)
	if(!N)
		return
	if(!istype(src, /turf/space)) // Safety: fall back for non-space turfs (e.g. ruin turfs)
		return ChangeTurf(N, defer_edges = TRUE)

	// Remove from old area's turf tracking to prevent stale references
	var/area/A = loc
	if(A)
		A.area_turfs -= src

	var/old_opacity = opacity
	var/old_dynamic_lighting = dynamic_lighting
	var/old_affecting_lights = affecting_lights
	var/old_lighting_overlay = lighting_overlay
	var/old_corners = corners

	turf_flags |= DEFER_EDGING
	var/turf/W = new N(src)
	W.turf_flags |= DEFER_EDGING
	// Skip initialize() — DEFER_EDGING is set, no movables on fresh space turfs, area tracking done here
	// Skip levelupdate() — fresh turfs from space have no level-1 objects to hide
	var/area/WA = W.loc
	if(WA)
		WA.area_turfs += W

	has_opaque_atom = opacity
	if(SSlighting && SSlighting.initialized)
		lighting_overlay = old_lighting_overlay
		affecting_lights = old_affecting_lights
		corners = old_corners
		if((old_opacity != opacity) || (dynamic_lighting != old_dynamic_lighting))
			reconsider_lights()
		if(dynamic_lighting != old_dynamic_lighting)
			if(dynamic_lighting)
				lighting_build_overlay()
			else
				lighting_clear_overlay()
	return W

//Creates a new turf
/turf/proc/ChangeTurf(var/turf/N, var/tell_universe=1, var/force_lighting_update = 0, var/allow = 1,var/defer_edges = FALSE)
	if (!N || !allow)
		return

	// ChangeTurf rebuilds src in place and never fires /event/destroyed.
	if(stuck_stickers)
		for(var/obj/item/weapon/S in stuck_stickers.Copy())
			S.on_host_destroyed(src)

	var/area/original_area = loc
	if(loc)
		var/area/A = loc
		A.area_turfs -= src
		if(istype(A, /area/shuttle))
			turf_flags |= SHUTTLE_TURF

	var/preserved_shuttle_flag = turf_flags & SHUTTLE_TURF

	if(istype(src, /turf/simulated/floor))
		original_area.total_floors--
	remove_particles()

	var/datum/gas_mixture/env
	var/old_opacity = opacity
	var/old_dynamic_lighting = dynamic_lighting
	var/old_affecting_lights = affecting_lights
	var/old_lighting_overlay = lighting_overlay
	var/old_corners = corners
	var/old_density = density
	var/old_holomap_draw_override = holomap_draw_override
	var/old_registered_events = registered_events
	var/datum/virtual_z/old_v = v
	var/old_holomap = holomap_data

	if(light)
		light.destroy()
		light = null

//	to_chat(world, "Replacing [src.type] with [N]")

	//The following two lines are an optimization. Without them, each connection would search connections when erased to remove itself.
	var/list/connection/connections = src.connections
	src.connections = null

	for(var/turf/T in connections)
		connections[T].erase()

	connections = null

	if(N == /turf/space)
		for(var/obj/effect/decal/cleanable/C in src)
			qdel(C)//enough with footprints floating in space

	if(!istype(N, /turf/simulated))
		for(var/obj/effect/overlay/puddle/ice/P in src)
			qdel(P)

	if(edge_overlays && edge_overlays.len)
		for(var/datum/weakref/EO in edge_overlays)
			var/obj/effect/edge_overlay/E = EO.get()
			if(E)
				var/turf/T = E.loc
				if(T)
					var/edge_dir = get_dir(src, T)
					E.remove_direction(edge_dir, src)
		edge_overlays.len = 0

	//Rebuild turf
	var/turf/T = src
	env = T.air //Get the air before the change
	if(istype(src,/turf/simulated))
		var/turf/simulated/S = src
		if(S.zone)
			S.zone.rebuild()

	if(istype(src,/turf/simulated/floor))
		var/turf/simulated/floor/F = src
		//No longer phazon, not a teleport destination
		if(F.material=="phazon")
			phazontiles -= src
		if(F.floor_tile)
			QDEL_NULL(F.floor_tile)
		F = null

	if(defer_edges)
		turf_flags |= DEFER_EDGING
	if(ispath(N, /turf/simulated/floor))
		//if the old turf had a zone, connect the new turf to it as well - Cael
		//Adjusted by SkyMarshal 5/10/13 - The air master will handle the addition of the new turf.
		//if(zone)
		//	zone.RemoveTurf(src)
		//	if(!zone.CheckStatus())
		//		zone.SetStatus(ZONE_ACTIVE)

		var/turf/simulated/W = new N(src)
		W.v = old_v
		if(preserved_shuttle_flag)
			W.turf_flags |= SHUTTLE_TURF
		if(defer_edges)
			W.turf_flags |= DEFER_EDGING
		if(world.has_round_started())
			W.initialize()
		if(env)
			W.air = env //Copy the old environment data over if both turfs were simulated

		if (istype(W,/turf/simulated/floor) && !W.can_exist_under_lattice)
			W.RemoveLattice()

		if(tell_universe)
			universe.OnTurfChange(W)

		if(SS_READY(SSair))
			SSair.mark_for_update(src)

		W.levelupdate()
		W.post_change() //What to do after changing the turf. Handles stuff like zshadow updates.
		. = W

	else
		//if(zone)
		//	zone.RemoveTurf(src)
		//	if(!zone.CheckStatus())
		//		zone.SetStatus(ZONE_ACTIVE)

		var/turf/W = new N(src)
		W.v = old_v
		if(preserved_shuttle_flag)
			W.turf_flags |= SHUTTLE_TURF
		if(defer_edges)
			W.turf_flags |= DEFER_EDGING
		if(world.has_round_started())
			W.initialize()

		if(tell_universe)
			universe.OnTurfChange(W)

		if(SS_READY(SSair))
			SSair.mark_for_update(src)

		W.levelupdate()

		. = W

	recalc_atom_opacity()
	if (SSlighting && SSlighting.initialized)
		lighting_overlay = old_lighting_overlay
		affecting_lights = old_affecting_lights
		corners = old_corners
		if((old_opacity != opacity) || (dynamic_lighting != old_dynamic_lighting) || force_lighting_update)
			reconsider_lights()
		if(dynamic_lighting != old_dynamic_lighting)
			if(dynamic_lighting)
				lighting_build_overlay()
			else
				lighting_clear_overlay()

	if (!ticker)
		holomap_draw_override = old_holomap_draw_override//we don't want roid/snowmap cave tunnels appearing on holomaps
	holomap_data = old_holomap // Holomap persists through everything
	registered_events = old_registered_events
	if(density != old_density)
		densityChanged()
	if(!defer_edges)
		for(var/turf/adj in range(1,src))
			adj.update_edges()
	// Drop the cached shuttle-interior lighting overlay when a turf is restored to any outdoor surface area; otherwise the corner lum cache "ghosts" until SSlighting catches up.
	if(isopensurface(loc) && !isopensurface(original_area))
		if(.)
			var/turf/NewTurf=.
			NewTurf.affecting_lights=list()
			NewTurf.lighting_clear_overlay()
			NewTurf.lighting_build_overlay()
			// On OpenDream the sky over an outdoor area lights it, see update_opendream_sky()
#ifndef OPENDREAM_SKY_EXISTS
			var/datum/virtual_z/refresh_vz = NewTurf.get_virtual_z()
			var/refresh_power = refresh_vz?.current_light_power || SSDayNight.next_light_power
			var/refresh_tod = refresh_vz?.current_timeOfDay || SSDayNight.current_timeOfDay
			NewTurf.set_light(SSDayNight.next_light_range, refresh_power, refresh_tod)
#endif



/turf/proc/AddDecal(var/image/decal)
	if(!turfdecals)
		turfdecals = new

	turfdecals += decal
	overlays += decal

/turf/proc/ClearDecals()
	if(!turfdecals)
		return

	for(var/image/decal in turfdecals)
		overlays -= decal

	turfdecals.len = 0

/turf/proc/ReapplyDecals()
	if(!turfdecals)
		return

	for(var/image/decal in turfdecals)
		overlays -= decal
		overlays += decal

// A shuttle is moving us. new_turf, where we're going, has just been rebuilt as our type: copy our own state onto it,
// and let go of what it takes, as we become the ground the shuttle leaves behind straight after. Whatever we don't
// hand over is lost. Each turf type hands over its own state and calls ..().
/turf/proc/transfer_to(turf/new_turf)
	new_turf.pixel_y = pixel_y
	if(transform)
		new_turf.transform = transform
	new_turf.underlays = underlays
	new_turf.bullet_marks = bullet_marks
	new_turf.bullet_mark_icons = bullet_mark_icons
	for(var/icon/mark in bullet_mark_icons)
		new_turf.overlays += mark
	bullet_mark_icons = null
	new_turf.player_entries = player_entries // For the heatmap
	player_entries = 0

	new_turf.dir = dir
	new_turf.icon = icon
	new_turf.icon_state = icon_state
	new_turf.plane = plane
	new_turf.layer = layer
	new_turf.color = color

	new_turf.paint_overlay = paint_overlay
	if(paint_overlay)
		paint_overlay.my_turf = new_turf
		new_turf.update_paint_overlay()
		paint_overlay = null
	for(var/image/decal in turfdecals)
		new_turf.AddDecal(decal)
	ClearDecals()
	overlays.len = 0

	for(var/obj/item/weapon/S in stuck_stickers?.Copy())
		var/px = S.stuck_px
		var/py = S.stuck_py
		S.detach_from_host()
		S.attach_to_host(new_turf, px, py)

// Space picks its own look when it's made
/turf/space/transfer_to(turf/new_turf)
	new_turf.pixel_y = pixel_y
	if(transform)
		new_turf.transform = transform
	new_turf.underlays = underlays
	new_turf.player_entries = player_entries
	player_entries = 0

/turf/after_shuttle_move(datum/shuttle_move/move, turf/old_turf)
	if(move.to_vz)
		v = move.to_vz
	for(var/obj/effect/edge_overlay/E in src) // Edges of the ground around us, which we're not part of
		qdel(E)

// We were one of a shuttle's own turfs, and it has just left us behind: we're the ground it was on, in the refill area
/turf/proc/after_shuttle_left(datum/shuttle_move/move)
	return

/turf/apply_luminol()
	if(!..())
		return FALSE
	if(!(locate(/obj/effect/decal/cleanable/blueglow) in src))
		new /obj/effect/decal/cleanable/blueglow(src)

/turf/proc/get_underlying_turf()
	var/area/A = loc
	var/area_base = A.get_base_turf_type(src)
	if(area_base)
		return area_base

	var/datum/virtual_z/vz = get_virtual_z()
	return vz?.base_turf || get_base_turf(z)

/turf/proc/ReplaceWithLattice()
	src.ChangeTurf(get_underlying_turf())
	if(istype(src, /turf/space))
		new /obj/structure/lattice(src)

/turf/proc/kill_creatures(mob/U = null)//Will kill people/creatures and damage mechs./N
//Useful to batch-add creatures to the list.
	for(var/mob/living/M in src)
		if(M==U)
			continue//Will not harm U. Since null != M, can be excluded to kill everyone.
		spawn(0)
			M.gib()
	for(var/obj/mecha/M in src)//Mecha are not gibbed but are damaged.
		spawn(0)
			M.take_damage(100, "brute")

/turf/bless()
	..()
	if (holy)
		return
	holy = 1
	new /obj/effect/overlay/holywaterpuddle(src)

/////////////////////////////////////////////////////////////////////////
// Navigation procs
// Used for A-star pathfinding
////////////////////////////////////////////////////////////////////////

///////////////////////////
//Cardinal only movements
///////////////////////////

// Returns the surrounding cardinal turfs with open links
// Don't check for ID, doors passable only if open
/turf/proc/CardinalTurfs()
	var/list/L = new()
	var/turf/simulated/T

	for(var/dir in cardinal)
		T = get_step(src, dir)
		if(istype(T) && !T.density)
			if(!LinkBlocked(src, T))
				L.Add(T)
	return L

///////////////////////////
//All directions movements
///////////////////////////

//Returns the surrounding simulated turfs with open links (through open doors only)
/turf/proc/AdjacentTurfs(var/list/closed)
	var/list/L = new()
	var/turf/simulated/T
	for(var/dir in list(NORTHWEST,NORTHEAST,SOUTHEAST,SOUTHWEST,NORTH,EAST,SOUTH,WEST)) //arbitrarily ordered list to favor non-diagonal moves in case of ties
		T = get_step(src,dir)
		if(T in closed) //turf already proceeded by A*
			continue
		if(istype(T) && !T.density)
			if(!LinkBlocked(src, T))
				L.Add(T)
	return L

////////////////////////////////////////////////////


/turf/proc/cultify()
	if(istype(src, get_underlying_turf())) //Don't cultify the base turf, ever
		return
	ChangeTurf(get_underlying_turf())

/turf/proc/decultify()
	update_icon()

/turf/proc/clockworkify()
	return

/turf/projectile_check()
	return PROJREACT_WALLS

/turf/singularity_act()
	if(istype(src, get_underlying_turf())) //Don't singulo the base turf, ever
		return
	if(intact)
		for(var/obj/O in contents)
			if(O.level != 1)
				continue
			if(O.invisibility == 101)
				O.singularity_act()
	ChangeTurf(get_underlying_turf())
	score.turfssingulod++
	return(2)

//Return a lattice to allow catwalk building
/turf/proc/canBuildCatwalk()
	return BUILD_FAILURE

//Return true to allow lattice building
/turf/proc/canBuildLattice()
	return BUILD_FAILURE

//Return a lattice to allow plating building, return 0 for error message, return -1 for silent fail.
/turf/proc/canBuildPlating()
	return BUILD_SILENT_FAILURE

//Return true to allow floor tile coverings
/turf/proc/canBuildFloortile(var/tiletype)
	return !ispath(tiletype,/obj/item/stack/tile/metal/plasteel) && is_plating()

/turf/simulated/floor/canBuildFloortile(var/tiletype)
	return ..() && !burnt && !broken

/turf/simulated/floor/engine/canBuildFloortile(var/tiletype)
	return ispath(tiletype,/obj/item/stack/tile/metal/plasteel) && is_plating()

/turf/proc/dismantle_wall()
	return

/////////////////////////////////////////////////////

/turf/proc/spawn_powerup()
	spawn(5)
		var/powerup = pick(
			50;/obj/structure/powerup/bombup,
			50;/obj/structure/powerup/fire,
			50;/obj/structure/powerup/skate,
			10;/obj/structure/powerup/kick,
			10;/obj/structure/powerup/line,
			10;/obj/structure/powerup/power,
			10;/obj/structure/powerup/skull,
			5;/obj/structure/powerup/full,
			)
		new powerup(src)

// Holomap stuff!
/turf/proc/add_holomap(var/atom/movable/AM)
	var/image/I = new
	I.appearance = AM.appearance
	I.appearance_flags = RESET_COLOR | RESET_ALPHA | RESET_TRANSFORM
	I.loc = src
	I.dir = AM.dir
	I.alpha = 128
	// Since holomaps are overlays of the turf
	// This'll make them always be just above the turf and not block interaction.
	I.plane = FLOAT_PLANE + 1
	// When I said above turfs I mean it.
	I.layer = HOLOMAP_LAYER

	if (!holomap_data)
		holomap_data = list()
	holomap_data += I

// This is a MULTIPLIER OVER THE MOB'S USUAL MOVEMENT DELAY.
// Return a high number to make the mob move slower.
// Return a low number to make the mob move superfast.
/turf/proc/adjust_slowdown(mob/living/L, base_slowdown)
	for(var/atom/A in src)
		if(A.slowdown_modifier)
			base_slowdown *= A.slowdown_modifier
	base_slowdown *= turf_speed_multiplier
	return base_slowdown

/turf/proc/has_gravity(mob/M)
	if(istype(M) && M.CheckSlip() == SLIP_HAS_MAGBOOTS) //Wearing magboots - good enough
		return 1

	var/area/A = loc
	if(istype(A))
		return A.gravity

	return 1

/turf/proc/set_area(area/A)
	if(ispath(A))
		A = get_area_of_type(A)
	if(!isarea(A))
		return FALSE

	var/area/old_area = loc

	old_area.contents.Remove(src)
	old_area.area_turfs.Remove(src)
	A.contents.Add(src)
	A.area_turfs.Add(src)

	if(istype(src, /turf/simulated/floor))
		old_area.total_floors--
		A.total_floors++
	if(old_area)
		change_area(old_area, A)
		if(isopensurface(old_area) != isopensurface(A))
			update_open_sky()
		for(var/atom/AM in contents)
			AM.change_area(old_area, A)

// The turf moved between an outdoor area and an indoor one (a room drawn on blueprints, say): give it its level's
// weather and daylight, or take them away
/turf/proc/update_open_sky()
	if(!v)
		return
	var/datum/climate/climate = SSweather.get_climate(v)
	climate?.register_weather_turf(src) // Drops the turf if it's indoors
	if(isopensurface(loc))
		v.add_daylight_turfs(list(src))
	else if(v.daynight_turfs[src])
		v.daynight_turfs -= src
		set_light(0, 0)

/turf/spawned_by_map_element(datum/map_element/ME, list/objects)
	.=..()

	src.map_element = ME

/turf/send_to_past(var/duration)
	var/current_type = type
	being_sent_to_past = TRUE
	spawn(duration)
		being_sent_to_past = FALSE
		ChangeTurf(current_type)

/turf/attack_hand(mob/user as mob)
	user.Move_Pulled(src)

/turf/proc/remove_rot()
	return

/turf/attackby(var/obj/item/I, var/mob/user)
	//if you're using this and it's not triggering, ensure your turf is calling ..() properly
	if(turf_reagent_amount!=null && (reagent_interaction_flags & TURF_REAGENT_FILLS_CONTAINERS) && istype(I,/obj/item/weapon/reagent_containers))
		to_chat(user,"<span class='notice'>You fill \the [I] from \the [src]</span>")
		var/obj/item/weapon/reagent_containers/RC=I
		if(!turf_reagents)
			turf_reagents = list()
		for(var/RID in turf_reagents)
			RC.reagents.add_reagent(RID,turf_reagents[RID]*RC.amount_per_transfer_from_this)
		if(turf_reagents_limited!=null)
			turf_reagents_limited-=RC.amount_per_transfer_from_this
			if(turf_reagents_limited<=0)
				OnEmptyReagents()
		return TRUE
	return ..()

/turf/clean_act(var/cleanliness)
	..()
	if (cleanliness >= CLEANLINESS_BLEACH)
		remove_paint_overlay(TRUE)

//reagent things

/turf/proc/GiveReagentsTo(var/atom/A)
	if(!A)
		return
	if(turf_reagent_amount==null)
		return
	if(!turf_reagents)
		turf_reagents = list()
	for(var/RID in turf_reagents)
		var/datum/reagent/D = chemical_reagents_list[RID]
		if(D)
			var/datum/reagent/R = new D.type()
			R.volume = turf_reagent_amount * turf_reagents[RID]
			R.adj_temp = turf_reagents_temp

			if (ismob(A))
				var/mob/M=A
				if( (!(M.flags & INVULNERABLE)) || (reagent_interaction_flags & TURF_REAGENT_INGORES_INVULNERABLE) )
					if (isanimal(A))
						R.reaction_animal(A, turf_reagent_method , turf_reagent_amount)
					else
						R.reaction_mob(A, turf_reagent_method , turf_reagent_amount, ALL_LIMBS)
			else if ( istype(A,/obj/machinery) || istype(A,/obj/item)  || istype(A,/obj/structure) )
				R.reaction_obj(A, turf_reagent_amount)

			qdel(R)

	if(turf_reagents_limited!=null)
		turf_reagents_limited-=turf_reagent_amount
		if(turf_reagents_limited<=0)
			OnEmptyReagents()

/turf/proc/OnEmptyReagents()
	turf_reagent_amount = null

/turf/proc/mob_life_effects(mob/living/affected) //apply effects to mobs standing on this turf every life() tick
	return

/turf/get_virtual_z()
	if(v)
		return v
	else
		for(var/datum/virtual_z/check_vz in map.getAllVLevels())
			if(check_vz.parent_z?.z != z)
				continue
			if(check_vz.x_min <= x && check_vz.x_max >= x && check_vz.y_min <= y && check_vz.y_max >= y)
				return check_vz
	return null

// Turf-to-turf link blocking, used by turf adjacency and by projectiles.
/proc/LinkBlocked(turf/A, turf/B)
	if(A == null || B == null)
		return 1
	var/adir = get_dir(A,B)
	var/rdir = get_dir(B,A)
	if(adir & (adir-1)) //diagonal
		var/turf/iStep = get_step(A,adir & (NORTH|SOUTH)) //check the north/south component
		if(!iStep.density && !LinkBlocked(A,iStep) && !LinkBlocked(iStep,B))
			return 0

		var/turf/pStep = get_step(A,adir & (EAST|WEST)) //check the east/west component
		if(!pStep.density && !LinkBlocked(A,pStep) && !LinkBlocked(pStep,B))
			return 0

		return 1

	if(DirBlocked(A,adir))
		return 1
	if(DirBlocked(B,rdir))
		return 1

	for(var/obj/O in B)
		if(O.density && !istype(O, /obj/machinery/door) && !(O.flow_flags & ON_BORDER))
			return 1

	return 0

// Returns true if direction is blocked from loc
// Checks if doors are open
/proc/DirBlocked(turf/loc,var/dir)
	for(var/obj/structure/window/D in loc)
		if(!D.density)
			continue
		if(D.dir == SOUTHWEST)
			return 1 //full-tile window
		if(D.dir == dir)
			return 1 //matching border window

	for(var/obj/machinery/door/D in loc)
		if(D.density)// if closed, it's a real, air blocking door
			return 1

	return 0
