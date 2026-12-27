// Mecha subsystem: movement, stepping, dashing and collision (split out of mecha.dm).

//////////////////////////////////
////////  Movement procs  ////////
//////////////////////////////////

/obj/mecha/relaymove(mob/user,direction)
	..()
	if(user != src.occupant) //While not "realistic", this piece is player friendly.
		user.forceMove(get_turf(src))
		to_chat(user, "You climb out from [src]")
		return 0
	if(movement_locked())
		return 0
	return domove(direction)

/obj/mecha/proc/movement_locked()
	if(connected_port)
		occupant_message("Unable to move while connected to the air system port.", TRUE)
		return TRUE
	if(lock_controls) //No moving while using the Gravpult!
		return TRUE
	if(throwing)
		return TRUE
	if(state)
		occupant_message("<span class='red'>Maintenance protocols in effect.</span>", TRUE)
		return TRUE
	return FALSE

/obj/mecha/proc/set_control_lock(var/lock=0,var/delay=0)
	spawn(delay)
		lock_controls = lock

/obj/mecha/proc/domove(direction)
	if(active_boost)
		return FALSE
	for(var/obj/item/mecha_parts/mecha_equipment/E in equipment)
		if(E.intercept_domove(direction))
			return TRUE
	for(var/obj/item/mecha_parts/mecha_equipment/E in equipment)
		if(E.on_mech_domove(direction))
			return TRUE
	return default_domove(direction)

/obj/mecha/proc/default_domove(direction)
	stopMechWalking()
	if(!can_move)
		return 0
	if(!COOLDOWN_FINISHED(src, move_cooldown))
		return 0
	if(src.pr_inertial_movement.active())
		return 0
	if(!has_charge(step_energy_drain))
		return 0
	if(lock_controls) //No moving while using the Gravpult!
		return 0
	var/move_result = 0
	startMechWalking()
	var/stepped = TRUE
	if(hasInternalDamage(MECHA_INT_CONTROL_LOST))
		move_result = mechsteprand()
	else if(src.dir!=direction && !lock_dir)
		move_result = mechturn(direction)
		stepped = FALSE
	else
		move_result	= mechstep(direction)
	if(move_result)
		if(visholder)
			handle_vis_offset()
		for(var/obj/item/mecha_parts/mecha_equipment/ME in equipment)
			if(stepped)
				ME.on_mech_step()
			else
				ME.on_mech_turn()
		COOLDOWN_START(src, move_cooldown, step_in)
		use_power(step_energy_drain)
		if(drifts && istype(src.loc, /turf/space))
			if(!src.check_for_support())
				src.pr_inertial_movement.start(list(src,direction))
				src.log_message("Movement control lost. Inertial movement started.")
		return 1
	return 0

/obj/mecha/proc/startMechWalking()
/obj/mecha/proc/stopMechWalking()
	icon_state = initial_icon

/obj/mecha/proc/mechturn(direction)
	dir = direction
	playsound(src,'sound/mecha/mechturn.ogg',40,1)
	return 1

/obj/mecha/proc/mechstep(direction)
	var/current_dir = dir
	set_glide_size(DELAY2GLIDESIZE(step_in))
	var/result = step(src,direction)
	if(lock_dir)
		dir = current_dir
	if(result)
	 playsound(src, get_sfx("mechstep"),40,1)
	return result

/obj/mecha/proc/mechsteprand()
	set_glide_size(DELAY2GLIDESIZE(step_in))
	var/result = step_rand(src)
	if(result)
	 playsound(src, get_sfx("mechstep"),40,1)
	return result

/obj/mecha/to_bump(atom/obstacle)
	.=..()
	var/atom/obstacle_loc = obstacle.loc
	if(ismovable(obstacle))
		var/atom/movable/A = obstacle
		if(!A.anchored)
			step(obstacle, src.dir)
	if(active_boost && obstacle.loc == obstacle_loc)
		active_boost.blocker = obstacle

/// Returns TRUE if the mob was knocked down.
/obj/mecha/proc/ram_mob(mob/living/L, damage = 5)
	if(L.flags & INVULNERABLE)
		return FALSE
	if(occupant)
		add_attacklogs(occupant, L, "rammed", src)
	L.take_overall_damage(damage,0)
	if(L.locked_to)
		L.locked_to.unlock_atom(L)
	//Can't be knocked down? You'll still take the damage.
	if(!(L.status_flags & CANKNOCKDOWN) || (M_HULK in L.mutations) || istype(L,/mob/living/silicon))
		return FALSE
	L.Stun(5)
	L.Knockdown(5)
	L.apply_effect(5, STUTTER)
	playsound(src, pick('sound/weapons/genhit1.ogg','sound/weapons/genhit2.ogg','sound/weapons/genhit3.ogg'), 50, 0, 0)
	return TRUE

/obj/mecha/throw_impact(atom/obstacle)
	var/breakthrough = 0
	if(istype(obstacle, /obj/structure/window/))
		var/obj/structure/window/W = obstacle
		W.shatter()
		breakthrough = 1

	else if(istype(obstacle, /obj/structure/grille/))
		var/obj/structure/grille/G = obstacle
		G.health = (0.25*initial(G.health))
		G.healthcheck()
		breakthrough = 1

	else if(istype(obstacle, /obj/structure/table))
		var/obj/structure/table/T = obstacle
		T.destroy()
		breakthrough = 1

	else if(istype(obstacle, /obj/structure/rack))
		new /obj/item/weapon/rack_parts(obstacle.loc)
		qdel(obstacle)
		breakthrough = 1

	else if(istype(obstacle, /obj/structure/reagent_dispensers))
		var/obj/structure/reagent_dispensers/R = obstacle
		R.explode(src.occupant)

	else if(istype(obstacle, /mob/living))
		if(ram_mob(obstacle))
			breakthrough = 1
		else
			stopMechWalking()
			src.throwing = 0
			src.crashing = null
	else
		stopMechWalking()
		src.throwing = 0//so mechas don't get stuck when landing after being sent by a Mass Driver
		src.crashing = null

	if(breakthrough)
		if(crashing && !istype(crashing,/turf/space))
			spawn(1)
				src.throw_at(crashing, 50, src.throw_speed)
		else
			spawn(1)
				crashing = get_distant_turf(get_turf(src), dir, 3)//don't use get_dir(src, obstacle) or the mech will stop if he bumps into a one-direction window on his tile.
				src.throw_at(crashing, 50, src.throw_speed)
