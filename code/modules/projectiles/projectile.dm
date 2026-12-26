/*
#define BRUTE "brute"
#define BURN "burn"
#define TOX "tox"
#define OXY "oxy"
#define CLONE "clone"

#define ADD "add"
#define SET "set"
*/

var/list/impact_master = list()

/obj/item/projectile
	name = "projectile"
	icon = 'icons/obj/projectiles.dmi'
	icon_state = "bullet"
	density = 1
	plane = EFFECTS_PLANE
	anchored = 1 //There's a reason this is here, Mport. God fucking damn it -Agouri. Find&Fix by Pete. The reason this is here is to stop the curving of emitter shots.
	flags = FPRINT
	pass_flags = PASSTABLE | PASSRAILING
	mouse_opacity = 0
	var/bumped = 0		//Prevents it from hitting more than one guy at once
	var/def_zone = ""	//Aiming at
	var/mob/firer = null//Who shot it
	var/silenced = 0	//Attack message
	var/yo = null
	var/xo = null
	var/turf/current = null
	var/obj/shot_from = null // the object which shot us
	var/atom/original = null // the original target clicked
	var/turf/starting = null // the projectile's starting turf
	var/list/permutated = list() // we've passed through these atoms, don't try to hit them again

	var/p_x = WORLD_ICON_SIZE/2
	var/p_y = WORLD_ICON_SIZE/2 // the pixel location of the tile that the player clicked. Default is the center

	var/grillepasschance = 66
	var/damage = 10
	var/damage_type = BRUTE //BRUTE, BURN, TOX, OXY, CLONE are the only things that should be in here
	var/nodamage = 0 //Determines if the projectile will skip any damage inflictions
	var/flag = "bullet" //Defines what armor to use when it hits things.  Must be set to bullet, laser, energy,or bomb	//Cael - bio and rad are also valid
	var/kill_count = INFINITY //This will de-increment every process(). When 0, it will delete the projectile.
	var/total_steps = 0
		//Effects
	var/stun = 0
	var/weaken = 0
	var/paralyze = 0
	var/irradiate = 0
	var/stutter = 0
	var/eyeblur = 0
	var/drowsy = 0
	var/agony = 0
	var/jittery = 0

	hitsound = null

	var/destroy = 0	//if set to 1, will destroy wall, tables and racks on impact (or at least, has a chance to)

	var/reflected = 0
	var/reflections = 0 //How many times this projectile has been reflected by optics.

	var/bounce_sound = 'sound/items/metal_impact.ogg'
	var/bounce_type = null//PROJREACT_WALLS, PROJREACT_WINDOWS, PROJREACT_OBJS, PROJREACT_MOBS, PROJREACT_BLOB
	var/bounces = 0	//if set to -1, will always bounce off obstacles

	var/phase_type = null//PHASEHTROUGH_WALLS, PHASEHTROUGH_WINDOWS, PHASEHTROUGH_OBJS, PHASEHTROUGH_MOBS
	var/penetration = 0	//if set to -1, will always phase through obstacles
	var/mark_type = "trace"	//what marks will the bullet leave on a wall that it penetrates? from 'icons/effects/96x96.dmi'

	var/inaccurate = 0 //Will be rendered inaccurate and more likely to miss at a distance

	var/turf/target = null
	var/datum/tracker/tracker_datum = null
	var/tracking = FALSE

	var/dist_x = 0
	var/dist_y = 0
	var/dx = 0
	var/dy = 0
	var/error = 0
	var/target_angle = 0

	var/lock_angle = 0

	var/override_starting_X = 0
	var/override_starting_Y = 0
	var/override_target_X = 0
	var/override_target_Y = 0
	var/last_bump = null

	var/custom_impact = 0

	//update_pixel stuff
	var/PixelX = 0
	var/PixelY = 0

	var/initial_pixel_x = 0
	var/initial_pixel_y = 0

	animate_movement = 0
	var/linear_movement = 1

	var/projectile_speed = 1 //Time in deciseconds between steps. Lower is faster. Bear in mind that this should be divisible by (or close to) the server's tick_lag (at the time of writing this, 0.33)

	var/penetration_message = 1 //Message that is shown when a projectile penetrates an object
	var/fire_sound = 'sound/weapons/Gunshot.ogg' //sound that plays when the projectile is fired
	var/rotate = 1 //whether the projectile is rotated based on angle or not
	var/travel_range = 0	//if set, the projectile will be deleted when its distance from the firing location exceeds this
	var/decay_type = null	//if set, along with travel range, will drop a new item of this type when the projectile exceeds its course
	var/special_collision = PROJECTILE_COLLISION_DEFAULT
	var/has_special_suicide = FALSE //when set to true will invoke a custom_mouthshot() in place of the standard mouthshot effect.


	var/is_crit = FALSE
	var/point_blank = FALSE //If fired at point-blank, deals extra damage and doesn't miss.

	var/excessive_missing = FALSE //If toggled on, projectiles will always miss instead of hitting a different body part when missing
	var/projectile_miss_chance = 0 //Innate miss chance, often modified by the gun
	var/projectile_miss_message //If it has an unique miss message then it will be appended upon missing a hit
	var/projectile_miss_message_replace //If toggled on, the miss message will completely replace the message for missing targets instead

/obj/item/projectile/initialize(mapload)
	. = ..()
	initial_pixel_x = pixel_x
	initial_pixel_y = pixel_y

/obj/item/projectile/proc/get_damage()
	return damage

/obj/item/projectile/proc/hit_apply(var/mob/living/X, var/blocked) // this is relevant because of projectile/energy/electrode
	// Random crits
	if ((Holiday == APRIL_FOOLS_DAY) && firer && X.client)
		firer.crit_rampup[num2text(world.time)] = damage
	X.apply_effects(stun, weaken, paralyze, irradiate, stutter, eyeblur, drowsy, agony, blocked)

/obj/item/projectile/proc/on_hit(var/atom/atarget, var/blocked = 0)

	QDEL_NULL(tracker_datum)

	if(blocked >= 100)
		return 0//Full block
	if(!isliving(atarget))
		return 0

	if(istype(shot_from,/obj/item/weapon/gun))
		var/obj/item/weapon/gun/G = shot_from
		G.bullet_hitting(src,atarget)

	// FUCK mice. - N3X
	if(ismouse(atarget) && (stun+weaken+paralyze+agony)>5)
		var/mob/living/simple_animal/mouse/M=atarget
		to_chat(M, "<span class='warning'>What would probably not kill a human completely overwhelms your tiny body.</span>")
		M.splat()
		return 1
	if(isanimal(atarget))
		return 0
	var/mob/living/L = atarget
	if(L.flags & INVULNERABLE)
		return 0
	hit_apply(L)
	if(jittery)
		L.Jitter(jittery)
	if(!isnull(hitsound))
		playsound(loc, hitsound, 35, 1)
	return 1

//A special on_hit variant that gets applied to robots, for when you want some things to affect robots but not everything.
//Code that checks for this is in code/modules/mob/living/silicon/silicon.dm
/obj/item/projectile/proc/robot_on_hit(var/atom/atarget, var/blocked = 0)
	return on_hit(atarget, blocked)

/obj/item/projectile/proc/check_fire(var/mob/living/target as mob, var/mob/living/user as mob)  //Checks if you can hit them or not.
	if(!istype(target) || !istype(user))
		return 0
	var/obj/item/projectile/test/in_chamber = new /obj/item/projectile/test(get_step_to(user, target)) //Making the test...)
	in_chamber.target = target
	in_chamber.ttarget = target //what the fuck
	in_chamber.flags = flags //Set the flags...
	in_chamber.pass_flags = pass_flags //And the pass flags to that of the real projectile...
	in_chamber.firer = user
	var/output = in_chamber.process() //Test it!
	//del(in_chamber) //No need for it anymore
	QDEL_NULL(in_chamber)
	return output //Send it back to the gun!

/obj/item/projectile/proc/admin_warn(mob/living/M)
	if(istype(firer, /mob))
		if(firer == M)
			log_attack("<font color='red'>[key_name(firer)] shot himself with a [type].</font>")
			M.attack_log += "\[[time_stamp()]\] <b>[key_name(firer)]</b> shot himself with a <b>[type]</b>"
			firer.attack_log += "\[[time_stamp()]\] <b>[key_name(firer)]</b> shot himself with a <b>[type]</b>"
			if(firer.key || firer.ckey)
				msg_admin_attack("[key_name(firer)] shot himself with a [type], [pick("top kek!","for shame.","he definitely meant to do that","probably not the last time either.")] (<A HREF='?_src_=holder;adminplayerobservecoodjump=1;X=[firer.x];Y=[firer.y];Z=[firer.z]'>JMP</a>)")
			M.assaulted_by(firer)
		else
			log_attack("<font color='red'>[key_name(firer)] shot [key_name(M)] with a [type]</font>")
			M.attack_log += "\[[time_stamp()]\] <b>[key_name(firer)]</b> shot <b>[key_name(M)]</b> with a <b>[type]</b>"
			firer.attack_log += "\[[time_stamp()]\] <b>[key_name(firer)]</b> shot <b>[key_name(M)]</b> with a <b>[type]</b>"
			if((firer.key || firer.ckey) && (M.key || M.ckey))
				msg_admin_attack("[key_name(firer)] shot [key_name(M)] with a [type] (<A HREF='?_src_=holder;adminplayerobservecoodjump=1;X=[firer.x];Y=[firer.y];Z=[firer.z]'>JMP</a>)")
			M.assaulted_by(firer)
	else
		M.attack_log += "\[[time_stamp()]\] <b>UNKNOWN/(no longer exists)</b> shot <b>UNKNOWN/(no longer exists)</b> with a <b>[type]</b>"
		msg_admin_attack("UNKNOWN/(no longer exists) shot UNKNOWN/(no longer exists) with a [type]. Wait what the fuck?")
		log_attack("<font color='red'>UNKNOWN/(no longer exists) shot UNKNOWN/(no longer exists) with a [type]</font>")

/obj/item/projectile/proc/damage_falloff(var/atom/impact)
	if (Holiday != APRIL_FOOLS_DAY)
		return FALSE
	if (!firer)
		return FALSE
	if (is_crit)
		return FALSE

	var/total_falloff = calculate_falloff(impact)
	do_falloff(total_falloff)

/obj/item/projectile/proc/calculate_falloff(var/atom/impact)
	var/dist_falloff = (get_dist(firer, impact) - 2) // 10% per tile past 3 tiles, capped at 0.5. Firing close gives bonus damage !
	var/total_falloff = max(0.5, (1 - dist_falloff/10))
	return total_falloff

/obj/item/projectile/proc/do_falloff(var/total_falloff)
	damage *= total_falloff
	stun *= total_falloff
	weaken *= total_falloff
	stutter *= total_falloff
	jittery *= total_falloff
	agony *= total_falloff

/obj/item/projectile/to_bump(atom/A as mob|obj|turf|area)
	if (!A)	//This was runtiming if by chance A was null.
		return 0
	if((A == firer) && !reflected)
		loc = A.loc
		return 0 //cannot shoot yourself, unless an ablative armor sent back the projectile

	if(bumped)
		return 0
	special_collision = PROJECTILE_COLLISION_DEFAULT
	bumped = 1
	if (is_crit)
		playsound(A, 'sound/weapons/criticalshit.ogg', 75, 0, -1, channel = CHANNEL_CRITSOUNDS)
		var/atom/movable/overlay/crit/animation = new(get_turf(A))
		animation.master = A
		animate(animation, alpha = 255, time = 2)
		animate(alpha = 0, time = 6)
		spawn(8)
			animation.master = null
			qdel(animation)

	damage_falloff(A)

	if(firer && istype(A, /mob))
		var/mob/M = A
		if(!istype(A, /mob/living))
			loc = A.loc
			return 0// nope.avi

		//Lower accurancy/longer range tradeoff. Distance matters a lot here, so at
		// close distance, actually RAISE the chance to hit.
		var/distance = get_dist(starting,loc)
		var/miss_modifier = ((is_crit ? -99999 : -30) + projectile_miss_chance) // Crits never miss
		if (istype(shot_from,/obj/item/weapon/gun))	//If you aim at someone beforehead, it'll hit more often.
			var/obj/item/weapon/gun/daddy = shot_from //Kinda balanced by fact you need like 2 seconds to aim
			if (daddy.target && (original in daddy.target)) //As opposed to no-delay pew pew
				miss_modifier += -30
		if(point_blank) //Accurate at point blank.
			miss_modifier += -50
		if(istype(src, /obj/item/projectile/beam/lightning)) //Lightning is quite accurate
			miss_modifier += -200
			if(inaccurate)
				miss_modifier += (abs(miss_modifier))
			def_zone = get_zone_with_miss_chance(def_zone, M, miss_modifier)
			var/turf/simulated/floor/f = get_turf(A.loc)
			if(f && istype(f))
				f.break_tile()
				f.hotspot_expose(1000,FULL_FLAME,1)
		else
			if(inaccurate)
				miss_modifier += 8*distance
				miss_modifier += (abs(miss_modifier))

			def_zone = get_zone_with_miss_chance(def_zone, M, miss_modifier, excessive_missing)

		var/missing_due_to_no_limb_text //Offers an unique missing sound message to clue players in as to why they missed
		if(ishuman(M)) //Human check
			var/mob/living/carbon/human/H = M
			var/datum/organ/external/affecting = H.get_organ(def_zone)
			if(affecting.status & ORGAN_DESTROYED) //Target zone ended up on a missing limb, count it as a miss
				missing_due_to_no_limb_text = "\The [src] misses [H] narrowly due to flying through where their <span class='danger'>[affecting.display_name]</span> used to be!"
				def_zone = null
		if(!def_zone) //The miss messages have an extra space at the beginning in order to be spaced properly
			if(projectile_miss_message_replace)
				M.visible_message(projectile_miss_message)
			else if(missing_due_to_no_limb_text)
				M.visible_message("<span class='notice'>[missing_due_to_no_limb_text][projectile_miss_message ? " [projectile_miss_message]" : ""]</span>")
			else
				M.visible_message("<span class='notice'>\The [src] misses [M] narrowly![projectile_miss_message ? " [projectile_miss_message]" : ""]</span>")
			special_collision = PROJECTILE_COLLISION_MISS
		else
			if(!custom_impact)
				if(silenced)
					to_chat(M, "<span class='warning'>You've been shot in the [parse_zone(def_zone)] by the [src.name]!</span>")
				else
					M.visible_message("<span class='warning'>[M.name] is hit by the [src.name] in the [parse_zone(def_zone)]!</span>")//X has fired Y is now given by the guns so you cant tell who shot you if you could not see the shooter
			admin_warn(M)
			if(istype(firer, /mob))
				M.do_hitmarker(firer)
				M.assaulted_by(firer)

	if(!A)
		return 1

	if(A)
		if(firer && istype(A, /obj/structure/bed/chair/vehicle))//This is very sloppy but there's no way to get the firer after its passed to bullet_act, we'll just have to assume the admins will use their judgement
			var/obj/structure/bed/chair/vehicle/JC = A
			if(JC.occupant)
				var/mob/BM = JC.occupant
				if(istype(firer, /mob))
					admin_warn(BM)
				BM.assaulted_by(firer)

	var/turf/A_turf = get_turf(A) //Store the location of A for later use in case it is destroyed in bullet_act()

	if (special_collision != PROJECTILE_COLLISION_MISS)
		special_collision = A.bullet_act(src, def_zone) // searches for return value
	if(special_collision != PROJECTILE_COLLISION_DEFAULT && special_collision != PROJECTILE_COLLISION_BLOCKED) // the bullet is still flying, either from missing its target, bouncing off it, or going through a portal
		bumped = 0 // reset bumped variable!

		forceMove(get_turf(A))

		if(permutated)
			permutated.Add(A)

		return 0
	else if(!custom_impact)
		var/impact_icon = null
		var/impact_sound = null
		if(ismob(A))
			if(issilicon(A))
				impact_icon = "default_solid"
				impact_sound = 'sound/items/metal_impact.ogg'
			else
				impact_icon = "default_mob"//todo: blood_colors
				impact_sound = 'sound/weapons/pierce.ogg'
		else
			impact_icon = "default_solid"
			impact_sound = bounce_sound
		var/PixelX = 0
		var/PixelY = 0
		switch(get_dir(src,A))
			if(NORTH)
				PixelY = -WORLD_ICON_SIZE/2
			if(SOUTH)
				PixelY = WORLD_ICON_SIZE/2
			if(EAST)
				PixelX = -WORLD_ICON_SIZE/2
			if(WEST)
				PixelX = WORLD_ICON_SIZE/2

		var/image/impact = image('icons/obj/projectiles_impacts.dmi',loc,impact_icon)
		impact.pixel_x = PixelX
		impact.pixel_y = PixelY

		var/turf/T = get_turf(A)
		if(T) //Trying to fix a runtime that happens when a flare hits a window, T somehow becomes null.
			T.overlays += impact

			spawn(3)
				T.overlays -= impact

			playsound(T, impact_sound, 30, 1)

	if(istype(A,/turf))
		for(var/obj/O in A)
			O.bullet_act(src)
		for(var/mob/M in A)
			M.bullet_act(src, def_zone)

	if(!A)
		return 1

	//the bullets first checks if it can bounce off the obstacle, and if it cannot it then checks if it can phase through it, if it cannot either then it dies.
	var/reaction_type = A.projectile_check()
	if(bounces && (bounce_type & reaction_type))
		rebound(A)
		bounces--
		return 1
	else if(penetration && (phase_type & reaction_type))
		if((penetration > 0) && (penetration < A.penetration_dampening))	//if the obstacle is too resistant, we don't go through it.
			penetration = 0
			bullet_die()
			return 1
		if(penetration_message)
			A.visible_message("<span class='warning'>\The [src] goes right through \the [A]!</span>")
		if(penetration > 0)//a negative penetration value means that the projectile can keep moving through obstacles
			penetration = max(0, penetration - A.penetration_dampening)
		if(isturf(A))				//if the bullet goes through a wall, we leave a nice mark on it
			damage -= (damage/4)	//and diminish the bullet's damage a bit
			if(!destroy)//destroying projectiles don't leave marks, as they would then appear on the resulting plating.
				var/turf/T = A
				T.add_bullet_mark(mark_type,target_angle)

		var/turf/target = get_step(loc, dir)
		if(loc == A_turf) //Special case where we collided with something while exiting a turf, instead of while entering.
			var/atom/to_hit
			if(!target.Cross(src))
				to_hit = target
			else
				for(var/atom/movable/AM in target)
					if(!AM.Cross(src))
						to_hit = AM
						break

			if(to_hit)
				bumped = FALSE
				to_bump(to_hit)
				return 1

		forceMove(target)
		if(linear_movement)
			update_pixel()
			pixel_x = PixelX
			pixel_y = PixelY

		return 1

	bullet_die()
	return 1

/turf/proc/add_bullet_mark(var/mark_type,var/target_angle)
	bullet_marks++
	var/icon/trace = icon('icons/effects/96x96.dmi',mark_type)	//first we take the 96x96 icon with the overlay we want to blend on the wall
	trace.Turn(target_angle+45)									//then we rotate it so it matches the bullet's angle
	trace.Crop(WORLD_ICON_SIZE+1-pixel_x,WORLD_ICON_SIZE+1-pixel_y,WORLD_ICON_SIZE*2-pixel_x,WORLD_ICON_SIZE*2-pixel_y)		//lastly we crop a 32x32 square in the icon whose offset matches the projectile's pixel offset *-1
	overlays += trace
	if(!bullet_mark_icons)
		bullet_mark_icons = list()
	bullet_mark_icons += trace

// Fills every hole in, pictures and all
/turf/proc/remove_bullet_marks()
	bullet_marks = 0
	for(var/icon/mark in bullet_mark_icons)
		overlays -= mark
	bullet_mark_icons = null

/obj/item/projectile/Cross(atom/movable/mover, turf/target, height=1.5, air_group = 0)
	if(air_group || (height==0))
		return 1

	if(istype(mover, /obj/item/projectile))
		return prob(95)
	else
		return 1

/obj/item/projectile/proc/OnDeath()	//if assigned, allows for code when the projectile disappears
	return 1

/obj/item/projectile/proc/become_crit()
	var/matrix/M = matrix()*3
	animate(src, transform = M, time = 0.5 SECONDS)
	is_crit = TRUE
	damage *= 3
	projectile_speed = max(1, projectile_speed - 3)
	penetration++

/obj/item/projectile/proc/OnFired(var/proj_target = original)	//if assigned, allows for code when the projectile gets fired
	target = get_turf(proj_target)

	if(!original || !target)
		qdel(src) //If for some reason the target stops existing as the weapon is fired, just delete the projectile
		return

	// 2 % chance to crit
	if (firer && is_ranged_crit(src, firer))
		become_crit()

	if (tracking)
		if (istype(proj_target, /atom/movable))
			var/atom/movable/the_target = proj_target
			var/datum/tracker/T = new
			T.name = "[src] tracker on [proj_target]"
			T.target = target
			src.tracker_datum = T
			the_target.add_tracker(T)

	dist_x = abs(target.x - starting.x)
	dist_y = abs(target.y - starting.y)

	override_starting_X = starting.x
	override_starting_Y = starting.y
	override_target_X = target.x
	override_target_Y = target.y

	if (target.x > starting.x)
		dx = EAST
	else
		dx = WEST

	if (target.y > starting.y)
		dy = NORTH
	else
		dy = SOUTH

	if(dist_x > dist_y)
		error = dist_x/2 - dist_y
	else
		error = dist_y/2 - dist_x

	if(!rotate)
		return 1

	target_angle = round(Get_Angle(starting,target))

	if(linear_movement && !lock_angle)
		var/matrix/projectile_matrix = turn(matrix(),target_angle+45)
		transform = projectile_matrix
		icon_state = "[icon_state]_pixel"

	return 1


/obj/item/projectile/proc/on_step()
	return

/obj/item/projectile/proc/process_step()
	if(src.loc)
		var/sleeptime = projectile_speed
		if(dist_x > dist_y)
			sleeptime *= bresenham_step(dist_x,dist_y,dx,dy)
		else
			sleeptime *= bresenham_step(dist_y,dist_x,dy,dx)
		if(linear_movement)
			update_pixel()
			pixel_x = PixelX
			pixel_y = PixelY
		if (sleeptime)//so we don't act twice on the the same frame
			kill_count--
			on_step()
		bumped = 0

		if (tracker_datum && tracker_datum.changed)
			tracker_datum.changed = FALSE
			var/dist = get_dist(tracker_datum.target, src)
			if (tracker_datum.lost_position_distance && (dist > tracker_datum.lost_position_distance))
				tracker_datum.active = FALSE
			else
				target = tracker_datum.target
				var/turf/current = get_turf(src)

				// recalculate trajectory based on new tracker data
				if (target.x > current.x)
					dx = EAST
				else
					dx = WEST

				if (target.y > current.y)
					dy = NORTH
				else
					dy = SOUTH

				dist_x = abs(target.x - current.x)
				dist_y = abs(target.y - current.y)

				if(dist_x > dist_y)
					error = dist_x/2 - dist_y
				else
					error = dist_y/2 - dist_x
				if(rotate)
					target_angle = round(Get_Angle(current,target))

		sleep(sleeptime)


/obj/item/projectile/proc/bresenham_step(var/distA, var/distB, var/dA, var/dB)
	if(kill_count < 1)
		bullet_die()
		return 1
	if(travel_range)
		var/turf/T = get_turf(src)
		if(get_exact_dist(starting, T) > travel_range)
			if (decay_type)
				new decay_type(T)
			bullet_die()
			return 1
	total_steps++
	if(error < 0)
		var/atom/step = get_step(src, dB)
		if(!step)
			bullet_die()
		src.Move(step)
		error += distA
		bump_original_check()
		return 0//so that bullets going in diagonals don't move twice slower
	else
		var/atom/step = get_step(src, dA)
		if(!step)
			bullet_die()
		src.Move(step)
		error -= distB
		dir = dA
		if(error < 0)
			dir = dA + dB
		bump_original_check()
		return 1

/obj/item/projectile/proc/update_pixel()
	if(src && starting && target)
		var/AX = (override_starting_X - src.x)*WORLD_ICON_SIZE
		var/AY = (override_starting_Y - src.y)*WORLD_ICON_SIZE
		var/BX = (override_target_X - src.x)*WORLD_ICON_SIZE
		var/BY = (override_target_Y - src.y)*WORLD_ICON_SIZE
		var/XXcheck = ((BX-AX)*(BX-AX))+((BY-AY)*(BY-AY))
		if(!XXcheck)
			return
		var/XX = (((BX-AX)*(-BX))+((BY-AY)*(-BY)))/XXcheck

		PixelX = round(BX+((BX-AX)*XX))
		PixelY = round(BY+((BY-AY)*XX))
		switch(last_bump)
			if(NORTH)
				PixelY -= 16
			if(SOUTH)
				PixelY += 16
			if(EAST)
				PixelX -= 16
			if(WEST)
				PixelX += 16

		PixelX += initial_pixel_x
		PixelY += initial_pixel_y
	return

/obj/item/projectile/proc/bullet_die()
	OnDeath()
	qdel(src)

/obj/item/projectile/beam/lightning/spell/bullet_die()
	spawn()
		OnDeath()
		qdel(src)

/obj/item/projectile/proc/bump_original_check()
	if(!bumped && !isturf(original) && !istype(original, /obj/effect/portal) && !istype(original, /obj/machinery/teleport/hub))
		if(loc == get_turf(original))
			if(!(original in permutated))
				to_bump(original)
				return 1//so laser beams visually stop when they hit their target
	return 0

//For a target that shares the tile we are fired from. There is no path to fly, so we arrive at once and the shot ends there.
/obj/item/projectile/proc/hit_on_own_tile(var/atom/A)
	if(A == firer)
		reflected = 1 //to_bump() refuses to hit our firer otherwise, and people do shoot themselves.
	to_bump(A)
	if(!gcDestroyed)
		bullet_die()

/obj/item/projectile/process()
	var/first = 1
	var/tS = 0
	spawn while(loc)
		if(first && timestopped)
			tS = 1
			timestopped = 0
		while((loc.timestopped || timestopped) && !first)
			sleep(projectile_speed)
		first = 0
		src.process_step()
		if(tS)
			timestopped = loc.timestopped
			tS = 0
	return

/obj/item/projectile/proc/dumbfire(var/dir) // for spacepods, go snowflake go
	if(!dir)
		//del(src)
		OnDeath()
		qdel(src)
	if(kill_count < 1)
		//del(src)
		OnDeath()
		qdel(src)
	kill_count--
	var/first = 1
	var/tS = 0
	spawn while(loc)
		if(first && timestopped)
			tS = 1
			timestopped = 0
		var/turf/T = get_step(src, dir)
		if(!step_towards(src, T))
			break
		if(!bumped && !isturf(original))
			if(loc == get_turf(original))
				if(!(original in permutated))
					to_bump(original)
					sleep(1)
		while((loc.timestopped || timestopped) && !first)
			sleep(3)
		first = 0
		if(tS)
			timestopped = loc.timestopped
			tS = 0
		sleep(1)
	return

/obj/item/projectile/bullet_act(/obj/item/projectile/bullet)
	return PROJECTILE_COLLISION_MISS

/obj/item/projectile/proc/reset()
	starting = get_turf(src)
	if(isnull(starting))
		return
	override_starting_X = starting.x
	override_starting_Y = starting.y
	override_target_X = override_starting_X+dist_x
	override_target_Y = override_starting_Y+dist_y
	target = locate(override_target_X,override_target_Y,z)

/obj/item/projectile/proc/rebound(var/atom/A)//Projectiles bouncing off walls and obstacles
	var/turf/T = get_turf(src)
	var/turf/W = get_turf(A)
	if (bounce_sound)
		playsound(T, bounce_sound, 30, 1)
	reflected = 1
	var/orientation = SOUTH
	if(T == W)
		orientation = dir
	else
		orientation = get_dir(T,W)
	last_bump = orientation
	switch(orientation)
		if(NORTH)
			dy = SOUTH
			override_starting_Y = (W.y * 2) - override_starting_Y
			override_target_Y = (W.y * 2) - override_target_Y
		if(SOUTH)
			dy = NORTH
			override_starting_Y = (W.y * 2) - override_starting_Y
			override_target_Y = (W.y * 2) - override_target_Y
		if(EAST)
			dx = WEST
			override_starting_X = (W.x * 2) - override_starting_X
			override_target_X = (W.x * 2) - override_target_X
		if(WEST)
			dx = EAST
			override_starting_X = (W.x * 2) - override_starting_X
			override_target_X = (W.x * 2) - override_target_X
	var/newdiffX = override_target_X - override_starting_X
	var/newdiffY = override_target_Y - override_starting_Y

	if(!W)
		W = T
	override_starting_X = W.x
	override_starting_Y = W.y
	override_target_X = W.x + newdiffX
	override_target_Y = W.y + newdiffY

	if(!rotate)
		return

	var/disty
	var/distx
	var/newangle
	disty = (WORLD_ICON_SIZE * override_target_Y)-(WORLD_ICON_SIZE * override_starting_Y)
	distx = (WORLD_ICON_SIZE * override_target_X)-(WORLD_ICON_SIZE * override_starting_X)
	if(!disty)
		if(distx >= 0)
			newangle = 90
		else
			newangle = 270
	else
		newangle = arctan(distx/disty)
		if(disty < 0)
			newangle += 180
		else if(distx < 0)
			newangle += 360

	target_angle = round(newangle)

	if(linear_movement && !lock_angle)
		var/matrix/projectile_matrix = turn(matrix(),target_angle+45)
		transform = projectile_matrix

/obj/item/projectile/test //Used to see if you can hit them.
	invisibility = 101 //Nope!  Can't see me!
	yo = null
	xo = null
	var/ttarget = null
	var/result = 0 //To pass the message back to the gun.

/obj/item/projectile/test/to_bump(atom/A as mob|obj|turf|area)
	if(A == firer)
		loc = A.loc
		return //cannot shoot yourself
	if(istype(A, /obj/item/projectile))
		return
	if(ismovable(A))
		var/atom/movable/AM = A
		if(isliving(AM) || (locate(/mob/living) in AM) || (locate(/mob/living) in AM.locked_atoms))
			result = 2 //We hit someone, return 1!
			return
	result = 1
	return

/obj/item/projectile/test/process()
	var/turf/curloc = get_turf(src)
	var/turf/targloc = get_turf(ttarget)
	if(!curloc || !targloc)
		return 0
	yo = targloc.y - curloc.y
	xo = targloc.x - curloc.x
	target = targloc
	while(loc) //Loop on through!
		if(result)
			return (result - 1)

		var/mob/living/M = locate() in get_turf(src)
		if(istype(M)) //If there is someting living...
			return 1 //Return 1
		else
			M = locate() in get_step(src,ttarget)
			if(istype(M))
				return 1

		if((!( ttarget ) || loc == ttarget))
			ttarget = locate(min(max(x + xo, 1), world.maxx), min(max(y + yo, 1), world.maxy), z) //Finding the target turf at map edge
		step_towards(src, ttarget)

/obj/item/projectile/kick_act() //Can't be kicked around
	return

/obj/item/projectile/attack_hand(mob/user)
	if(timestopped)
		..()

/obj/item/projectile/friendlyCheck
	invisibility = 101
	rotate = 0
	damage = 0
	nodamage = 1
	var/atom/impact = null

/obj/item/projectile/friendlyCheck/process()
	OnFired()
	while(!impact && loc && (kill_count > 0))
		if(dist_x > dist_y)
			bresenham_step(dist_x,dist_y,dx,dy)
		else
			bresenham_step(dist_y,dist_x,dy,dx)
	return impact

/obj/item/projectile/proc/get_hit_atom(var/atom/A)
	if(istype(A, /obj/structure/bed/chair/vehicle))
		var/obj/structure/bed/chair/vehicle/JC = A
		if(JC.occupant)
			return JC.occupant
	return A

/obj/item/projectile/friendlyCheck/to_bump(var/atom/A)
	if(bumped)
		return 0
	bumped = 1

	if(ismob(A) || isturf(A) || isobj(A))
		impact = get_hit_atom(A)

/obj/item/projectile/dissolvable()
	return 0

/obj/item/projectile/proc/launch_at(var/atom/target,var/tar_zone = "chest",var/atom/curloc = get_turf(src),var/from = null,var/variance_angle = 0) // doot doot shitcode alert
	original = target
	starting = curloc
	shot_from = from
	current = curloc
	var/angle = rand(-variance_angle/2, variance_angle/2) + get_angle(starting, original)
	var/launch_at_range = 7 // Increasing this should make the bullet spread smoother or something
	yo = launch_at_range * cos(angle)
	xo = launch_at_range * sin(angle)
	var/trajectory = locate(src.x + xo, src.y + yo, src.z) //Send projectile towards a not-original tile while preserving original for targetting stunned/lying mobs.
	OnFired(trajectory)
	def_zone = tar_zone
	if(!isturf(target) && get_turf(target) == get_turf(curloc))
		if(!gcDestroyed)
			hit_on_own_tile(target)
		return
	spawn()
		process()

/obj/item/projectile/proc/apply_projectile_color(var/proj_color)
	color = proj_color

/obj/item/projectile/proc/apply_projectile_color_shift(var/proj_color_shift)
	return

/obj/item/projectile/proc/teleport_act()
	return

/obj/item/projectile/proc/custom_mouthshot(mob/living/user)
	return
