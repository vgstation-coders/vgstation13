//Chain link fences
//Can be cut with wirecutters up to 3 times, cutting takes 20 seconds
//If there's a wire placed under the fence, the fence is electrified and can't be touched/cut without gloves

//Fence smashing sound downloaded from http://freesound.org/people/hintringer/sounds/274768/

#define CLIMB_TIME (10 SECONDS)

#define NO_HOLE 0 //section is intact
#define SMALL_HOLE 1 //small hole in the section - can pass small items through.
#define MEDIUM_HOLE 2 //medium hole in the section - can climb through (takes 20 seconds)
#define LARGE_HOLE 3 //large hole in the section - can walk through
#define CUT_THROUGH 4 //entirely gone!

/obj/structure/fence
	name = "fence"
	desc = "A chain link fence. Not as effective as a wall, but generally it keeps people out."
	density = 1
	anchored = 1
	pass_flags_self = PASSGRILLE
	icon = 'icons/obj/structures/fence.dmi'
	icon_state = "straight0"
	plane = ABOVE_HUMAN_PLANE
	layer = FENCE_FRONT_LAYER
	flow_flags = ON_BORDER
	sheet_type = /obj/item/stack/sheet/plasteel
	sheet_amt = 2

	var/uncut_state = "straight"
	var/cut_time = 100
	var/cuttable = TRUE
	var/hole_size = NO_HOLE

/obj/structure/fence/initialize(mapload)
	. = ..(mapload)
	setup_border_dummy()
	update_dir()
	for(var/obj/structure/sign/S in loc)
		S.plane = ABOVE_HUMAN_PLANE
		S.layer = FENCE_SIGN_LAYER

/obj/structure/fence/Destroy()
	var/other_fence = FALSE
	for(var/obj/structure/fence/F in loc)
		if(F != src)
			other_fence = TRUE
			break
	if(!other_fence) // signs stay raised while any fence on the turf is left to hang them on
		for(var/obj/structure/sign/S in loc)
			S.plane = initial(S.plane)
			S.layer = initial(S.layer)
	. = ..()

/obj/structure/fence/examine(mob/user)
	.=..()

	switch(hole_size)
		if(SMALL_HOLE)
			user.show_message("There is a small hole in \the [src].", MESSAGE_SEE)
		if(MEDIUM_HOLE)
			user.show_message("There is a large hole in \the [src].", MESSAGE_SEE)
		if(LARGE_HOLE)
			user.show_message("\The [src] has been completely cut through.", MESSAGE_SEE)

/obj/structure/fence/canSmoothWith()
	var/static/list/smoothables = list(
		/obj/structure/fence,
		/obj/structure/grille,
		/obj/machinery/door,
		/turf/simulated/wall,
	)
	return smoothables

/obj/structure/fence/cannotSmoothWith()
	var/static/list/smoothables = list(
		/obj/machinery/door/window,
		/obj/machinery/door/firedoor,
	)
	return smoothables

/obj/structure/fence/isSmoothableNeighbor(atom/A, bordercheck)
	if(dir == NORTH && !(A.flow_flags & ON_BORDER)) // keep it to just other fences if facing this way, looks bad otherwise
		return FALSE
	. = ..()

/obj/structure/fence/relativewall()
	. = ..()
	overlays.len = 0
	if(dir == NORTH || dir == SOUTH)
		if(!(junction & EAST))
			var/image/I = image(icon,loc,"end",pixel_x = 14)
			overlays += I
		if(!(junction & WEST))
			var/image/I = image(icon,loc,"end",pixel_x = -14)
			overlays += I
	else if(dir == EAST || dir == WEST)
		if(!(junction & NORTH))
			var/image/I = image(icon,loc,"end",pixel_y = 30)
			overlays += I

/obj/structure/fence/change_dir(new_dir, changer)
	. = ..()
	relativewall()

/obj/structure/fence/update_dir()
	..()
	switch(dir)
		if(1)
			pixel_x = 0
			pixel_y = 30
			layer = FENCE_BACK_LAYER
		if(2)
			pixel_x = 0
			pixel_y = 0
			layer = FENCE_FRONT_LAYER
		if(4)
			pixel_x = 14
			pixel_y = 0
			layer = FENCE_MID_LAYER
		if(8)
			pixel_x = -14
			pixel_y = 0
			layer = FENCE_MID_LAYER

/obj/structure/fence/map_element_rotate(angle)
	..()
	update_dir() // the parent rotates pixel offsets that update_dir() already set for the new dir; set them again

/obj/structure/fence/north
	dir = NORTH
	pixel_y = 30
	layer = FENCE_BACK_LAYER

/obj/structure/fence/east
	dir = EAST
	pixel_x = 14
	layer = FENCE_MID_LAYER

/obj/structure/fence/west
	dir = WEST
	pixel_x = -14
	layer = FENCE_MID_LAYER

/obj/structure/fence/post
	icon_state = "post0"
	uncut_state = "post"
	cuttable = FALSE

/obj/structure/fence/post/north
	dir = NORTH
	pixel_y = 30
	layer = FENCE_BACK_LAYER

/obj/structure/fence/post/east
	dir = EAST
	pixel_x = 14
	layer = FENCE_MID_LAYER

/obj/structure/fence/post/west
	dir = WEST
	pixel_x = -14
	layer = FENCE_MID_LAYER

/obj/structure/fence/cut/initialize(mapload)
	. = ..()
	update_cut_status()

/obj/structure/fence/cut/small
	hole_size = SMALL_HOLE

/obj/structure/fence/cut/small/north
	dir = NORTH
	pixel_y = 30
	layer = FENCE_BACK_LAYER

/obj/structure/fence/cut/small/east
	dir = EAST
	pixel_x = 14
	layer = FENCE_MID_LAYER

/obj/structure/fence/cut/small/west
	dir = WEST
	pixel_x = -14
	layer = FENCE_MID_LAYER

/obj/structure/fence/cut/medium
	hole_size = MEDIUM_HOLE

/obj/structure/fence/cut/medium/north
	dir = NORTH
	pixel_y = 30
	layer = FENCE_BACK_LAYER

/obj/structure/fence/cut/medium/east
	dir = EAST
	pixel_x = 14
	layer = FENCE_MID_LAYER

/obj/structure/fence/cut/medium/west
	dir = WEST
	pixel_x = -14
	layer = FENCE_MID_LAYER

/obj/structure/fence/cut/large
	hole_size = LARGE_HOLE

/obj/structure/fence/cut/large/north
	dir = NORTH
	pixel_y = 30
	layer = FENCE_BACK_LAYER

/obj/structure/fence/cut/large/east
	dir = EAST
	pixel_x = 14
	layer = FENCE_MID_LAYER

/obj/structure/fence/cut/large/west
	dir = WEST
	pixel_x = -14
	layer = FENCE_MID_LAYER

/obj/structure/fence/attackby(obj/item/W, mob/user)
	if(istype(W,/obj/item/weapon/pickaxe/drill))
		user.visible_message("<span class='danger'>\The [user] starts cutting through \the [src] with \the [W].</span>",\
							"<span class='danger'>You start cutting through \the [src] with \the [W].</span>")
		if(do_after(user, src, cut_time/2))
			user.visible_message("<span class='notice'>\The [user] cuts through \the [src] with \the [W].</span>",
							"<span class='info'>You cut \the [src] back into rods with \the [W].</span>")
			dismantle(user)
		return

	if((W.sharpness_flags & SHARP_BLADE) && !shock(user, 100, W.siemens_coefficient))
		if(!cuttable)
			to_chat(user, "<span class='notice'>This section of the fence can't be cut.</span>")
			return

		var/current_stage = hole_size

		if(cut_time)
			user.visible_message("<span class='danger'>\The [user] starts cutting through \the [src] with \the [W].</span>",\
			"<span class='danger'>You start cutting through \the [src] with \the [W].</span>")

		if(do_after(user, src, cut_time/W.sharpness))
			if(current_stage == hole_size)

				switch(++hole_size)
					if(SMALL_HOLE)
						visible_message("<span class='notice'>\The [user] creates a small opening in \the [src] with \the [W].</span>")
						to_chat(user, "<span class='info'>This hole seems to be [user.is_fat() ? "way " : ""]too small to climb though, but you probably could throw something through it.</span>")
					if(MEDIUM_HOLE)
						visible_message("<span class='notice'>\The [user] cuts into \the [src] some more.</span>")
						if(user.is_fat())
							to_chat(user, "<span class='info'>While a thinner person could climb through this hole, it's still too small for you.</span>")
						else
							to_chat(user, "<span class='info'>You could probably fit yourself through that hole now. Although climbing through would be much faster if you made it even bigger.</span>")
					if(LARGE_HOLE)
						visible_message("<span class='notice'>\The [user] cuts into \the [src] even more.</span>")
						to_chat(user, "<span class='info'>The hole in \the [src] is now big enough to walk through.</span>")
					if(CUT_THROUGH)
						visible_message("<span class='notice'>\The [user] completely cuts through \the [src].</span>")
						to_chat(user, "<span class='info'>\The [src] is now rods again.</span>")
						dismantle(user)
						return

				update_cut_status()
		return

	if(hole_size && istype(W,sheet_type))
		var/obj/item/stack/S = W
		if(S.use(1))
			to_chat(user, "<span class='info'>You repair \the [src] with a rod.</span>")
			hole_size = NO_HOLE
			update_cut_status()
			return

	if(hole_size >= SMALL_HOLE)
		var/turf/drop = get_turf(src)
		if(get_turf(user) == drop)
			drop = get_step(src,dir)
		if(!drop || drop.density)
			to_chat(user, "<span class='warning'>There's no room on the other side of \the [src] to push \the [W] through.</span>")
			return
		if(user.drop_item(W, drop))
			return

	. = ..()

/obj/structure/fence/attack_paw(mob/user)
	if(M_HULK in user.mutations)
		if(prob(50))
			user.do_attack_animation(src, user)
			visible_message("<span class='danger'>[user] smashes [src] apart!</span>")
			user.say(pick(";RAAAAAAAARGH!", ";HNNNNNNNNNGGGGGGH!", ";GWAAAAAAAARRRHHH!", "NNNNNNNNGGGGGGGGHH!", ";AAAAAAARRRGH!" ))
			dismantle(user)

/obj/structure/fence/attack_alien(mob/living/user)
	if(prob(50))
		user.do_attack_animation(src, user)
		visible_message("<span class='danger'>[user] slices [src] apart!</span>")
		playsound(src, 'sound/effects/fence_smash.ogg', 100, 1)
		dismantle(user)

/obj/structure/fence/attack_animal(mob/living/simple_animal/user)
	if(user.environment_smash_flags & SMASH_WALLS)
		if(prob(50))
			user.do_attack_animation(src, user)
			visible_message("<span class='danger'>[user] smashes [src] apart!</span>")
			playsound(src, 'sound/effects/fence_smash.ogg', 100, 1)
			dismantle(user)

/obj/structure/fence/attack_hand(mob/user)
	if(user.a_intent == I_HURT)
		var/strength = 1
		var/mob/living/carbon/human/H = user
		if(istype(H))
			strength = H.get_strength()

		user.visible_message("<span class='danger'>\The [user] hits \the [src]!</span>")
		playsound(src, 'sound/effects/fence_smash.ogg', 30 * strength, 1) //Sound is louder the stronger you are
		shock(user, 100)
		attack_paw(user)
		return 1

	if(hole_size == MEDIUM_HOLE)
		if(user.is_fat())
			to_chat(user, "<span class='info'>You're too fat to fit through that hole.</span>")
			return

		var/turf/T = get_turf(src)
		if(get_turf(user) == T)
			T = get_step(src,dir)
		if(climb_blocked(T))
			to_chat(user,"<span class='danger'>You cannot climb through \the [src], the way is blocked!</span>")
			return

		if(shock(user, 70)) //70% chance to get shocked
			return

		user.visible_message("<span class='danger'>\The [user] starts climbing through \the [src]!</span>",\
		"<span class='info'>You start climbing through \the [src]. This will take about [CLIMB_TIME / 10] seconds.</span>")
		if(do_after(user, src, CLIMB_TIME))
			if(hole_size < MEDIUM_HOLE || climb_blocked(T)) // repaired or blocked while climbing
				to_chat(user,"<span class='danger'>You cannot climb through \the [src], the way is blocked!</span>")
				return 1
			user.forceMove(T)
			user.visible_message("<span class='danger'>\The [user] climbs through \the [src]!</span>")

	return 1

// Whether something on T stops a climber coming through src's hole.
// Border objects (other fences, windows, railings) only block the edge they sit on,
// so only one on the edge the climber enters T through counts.
/obj/structure/fence/proc/climb_blocked(turf/T)
	if(!T || T.density)
		return TRUE
	var/entry_dir = (T == get_turf(src)) ? dir : opposite_dirs[dir]
	for(var/atom/movable/AM in T)
		if(AM == src || !AM.density)
			continue
		if(AM.flow_flags & ON_BORDER)
			if(AM.dir == entry_dir)
				return TRUE
			continue
		return TRUE
	return FALSE

/obj/structure/fence/proc/update_cut_status()
	setDensity(TRUE)

	if(!cuttable)
		icon_state = "[uncut_state]0"
		return

	icon_state = "[uncut_state][hole_size]"
	if(hole_size == LARGE_HOLE)
		setDensity(FALSE)

	cut_time = hole_size < LARGE_HOLE ? initial(cut_time) : 0

/obj/structure/fence/proc/dismantle(mob/user)
	drop_stack(sheet_type,get_turf(src),sheet_amt,user)
	qdel(src)

/obj/structure/fence/Bumped(atom/user)
	if(ismob(user))
		shock(user, 60)

//Mostly copied from grille.dm
/obj/structure/fence/Cross(atom/movable/mover, turf/target, height = 1.5, air_group = 0)
	if(air_group || (height == 0))
		return 1
	if(istype(mover) && mover.checkpass(pass_flags_self))
		return 1
	if(!density || bounds_dist(border_dummy, mover) >= 0)
		return 1
	// mover is coming in through the fence from outside
	if(istype(mover, /obj/item/projectile))
		var/obj/item/projectile/projectile = mover
		return prob(projectile.grillepasschance) //Fairly hit chance
	return 0

/obj/structure/fence/border_dummy_Cross(atom/movable/mover)
	if(!density)
		return 1
	if(istype(mover) && mover.checkpass(pass_flags_self))
		return 1
	// only roll when the projectile is leaving through the fence from its own tile, not when it merely passes in front of it
	if(istype(mover, /obj/item/projectile) && bounds_dist(src, mover) < 0)
		var/obj/item/projectile/projectile = mover
		return prob(projectile.grillepasschance) //Fairly hit chance
	return ..()

//Mostly copied from grille.dm
/obj/structure/fence/proc/shock(mob/user, prb = 100, siemens_coefficient = 1)
	if(!prob(prb)) //If the probability roll failed, don't go further
		return 0
	if(!in_range(src, user)) //To prevent TK and mech users from getting shocked
		return 0
	//Process the shocking via powernet, our job is done here
	var/turf/T = get_turf(src)
	var/obj/structure/cable/C = T.get_cable_node()
	if(C)
		if(electrocute_mob(user, C, src, siemens_coefficient))
			spark(src)
			return 1
		else
			return 0
	return 0

/obj/structure/fence/bullet_act(var/obj/item/projectile/Proj)
	if(Proj.destroy)
		new /obj/item/stack/rods(loc,1)
		qdel(src)
	return ..()

/obj/structure/fence/ex_act(severity)
	switch(severity)
		if(1.0)
			qdel(src)
			return
		if(2.0)
			if(prob(50))
				new /obj/item/stack/rods(loc,1)
				qdel(src)
				return
		if(3.0)
			return

//FENCE DOORS

/obj/structure/fence/door
	name = "fence door"
	desc = "Not very useful without a real lock."
	icon_state = "door_closed"
	cuttable = FALSE
	var/open = FALSE
	var/inverted = FALSE //for relativewalling

/obj/structure/fence/door/north
	dir = NORTH
	pixel_y = 30
	layer = FENCE_BACK_LAYER

/obj/structure/fence/door/east
	dir = EAST
	pixel_x = 14
	layer = FENCE_MID_LAYER

/obj/structure/fence/door/west
	dir = WEST
	pixel_x = -14
	layer = FENCE_MID_LAYER

/obj/structure/fence/door/initialize(mapload)
	. = ..()
	set_up_access()
	update_door_status()

/obj/structure/fence/door/opened
	icon_state = "door_opened"
	open = TRUE

/obj/structure/fence/door/opened/north
	dir = NORTH
	pixel_y = 30
	layer = FENCE_BACK_LAYER

/obj/structure/fence/door/opened/east
	dir = EAST
	pixel_x = 14
	layer = FENCE_MID_LAYER

/obj/structure/fence/door/opened/west
	dir = WEST
	pixel_x = -14
	layer = FENCE_MID_LAYER

/obj/structure/fence/door/emag_act(mob/user)
	if(!emagged)
		to_chat(user, "<span class='warning'>You short out the access on \the [src].</span>")
		emagged = TRUE
		if(!open)
			open = TRUE
			update_door_status()
			playsound(src, 'sound/machines/click.ogg', 100, 1)

/obj/structure/fence/door/attack_hand(mob/user)
	if(can_open(user))
		if(open || check_access(user) || emagged)
			toggle(user)
		else
			playsound(loc, 'sound/machines/denied.ogg', 50, 1)
	return 1

/obj/structure/fence/door/proc/toggle(mob/user)
	switch(open)
		if(FALSE)
			visible_message("<span class='notice'>\The [user] opens \the [src].</span>")
			open = TRUE
		if(TRUE)
			visible_message("<span class='notice'>\The [user] closes \the [src].</span>")
			open = FALSE

	update_door_status()
	playsound(src, 'sound/machines/click.ogg', 100, 1)

/obj/structure/fence/door/proc/update_door_status()
	switch(open)
		if(FALSE)
			setDensity(TRUE)
			icon_state = "door_closed"
		if(TRUE)
			setDensity(FALSE)
			icon_state = "door_opened"

/obj/structure/fence/door/proc/can_open(mob/user)
	return TRUE

//Secure doors - can only be opened/closed from one direction
//For example, you can open and close them if you're standing south of them, but can't if you're standing north
/obj/structure/fence/door/secure
	name = "secure fence door"
	desc = "A fence door with a door latch. It can only be opened and closed from one direction."

/obj/structure/fence/door/secure/north
	dir = NORTH
	pixel_y = 30
	layer = FENCE_BACK_LAYER

/obj/structure/fence/door/secure/east
	dir = EAST
	pixel_x = 14
	layer = FENCE_MID_LAYER

/obj/structure/fence/door/secure/west
	dir = WEST
	pixel_x = -14
	layer = FENCE_MID_LAYER

/obj/structure/fence/door/secure/inverted
	inverted = TRUE

/obj/structure/fence/door/secure/inverted/north
	dir = NORTH
	pixel_y = 30
	layer = FENCE_BACK_LAYER

/obj/structure/fence/door/secure/inverted/east
	dir = EAST
	pixel_x = 14
	layer = FENCE_MID_LAYER

/obj/structure/fence/door/secure/inverted/west
	dir = WEST
	pixel_x = -14
	layer = FENCE_MID_LAYER

/obj/structure/fence/door/secure/can_open(mob/user)
	//User must be standing in the turf of the permitted direction from the door, or must have telekinesis
	if(M_TK in usr.mutations)
		return TRUE
	var/turf/turf_check = get_turf(src)
	if(inverted)
		turf_check = get_step(src,dir)
	if(get_turf(user) == turf_check)
		return TRUE
	else
		to_chat(user, "<span class='warning'>You can't reach the door latch from here!</span>")
		return FALSE

/obj/structure/fence/door/secure/AltClick(mob/user)
	// must be on same turf
	if(!user.incapacitated() && get_turf(user) == get_turf(src) && user.dexterity_check() && (allowed(user) || emagged))
		inverted = !inverted
		// not inverted: opened from the fence's own turf, on the side opposite dir. inverted: from the turf in dir
		var/print_dir = inverted ? dir : opposite_dirs[dir]
		to_chat(user, "<span class='notice'>You flip the door latch to the other side of the door. It now faces [dir2text(print_dir)].</span>")
	. = ..()

#undef CLIMB_TIME

#undef NO_HOLE
#undef SMALL_HOLE
#undef MEDIUM_HOLE
#undef LARGE_HOLE
#undef CUT_THROUGH
