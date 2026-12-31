// What's left of the station-wide Christmas that the Santa bundle used to cause: the same snow, but only around the caster.
/spell/aoe_turf/winter
	name = "Winter Wonderland"
	desc = "Brings winter wherever you go. Floors around you are covered in snow and it snows in space, until the spell runs out and it all melts. This spell does not require robes."
	abbreviation = "WW"
	user_type = USER_TYPE_WIZARD
	specialization = SSUTILITY

	school = "conjuration"
	charge_cooldown_max = 60 SECONDS
	cooldown_min = 30 SECONDS
	spell_flags = 0
	invocation = "L'T IT SN'W!"
	invocation_type = SP_INV_SHOUT
	selection_type = "range"
	range = 3
	duration = 30 SECONDS

	price = 0 //Free, but the upgrades aren't
	spell_levels = list(SP_SPEED = 0, SP_RANGE = 0)
	level_max = list(SP_TOTAL = 5, SP_SPEED = 3, SP_RANGE = 2)

	hud_state = "gen_ice"

	var/duration_per_level = 10 SECONDS
	var/range_per_level = 2

/spell/aoe_turf/winter/in_season()
	return is_smissmas_season()

/spell/aoe_turf/winter/choose_targets(mob/user = usr)
	return list(get_turf(user)) //The aura finds its own turfs, as it does each time the caster moves

/spell/aoe_turf/winter/cast(list/targets, mob/user)
	var/datum/winter_aura/aura = get_winter_aura(user) || new /datum/winter_aura
	aura.begin(user, range, duration)
	user.visible_message("<span class='notice'>Snow starts to fall around [user].</span>", "<span class='notice'>You feel a sudden chill in the air...</span>")

/spell/aoe_turf/winter/on_removed(mob/user)
	..()
	var/datum/winter_aura/aura = get_winter_aura(user)
	aura?.end()

/spell/aoe_turf/winter/can_improve(upgrade_type)
	return spell_levels[upgrade_type] < level_max[upgrade_type]

/spell/aoe_turf/winter/get_upgrade_price(upgrade_type)
	return 0.25 * SP_BASE_PRICE

/spell/aoe_turf/winter/quicken_spell()
	. = ..()
	if(!.)
		return
	name = initial(name)
	duration += duration_per_level
	return "[name] now lasts [duration / 10] seconds and recharges in [charge_cooldown_max / 10] seconds."

/spell/aoe_turf/winter/apply_upgrade(upgrade_type)
	if(upgrade_type != SP_RANGE)
		return ..()
	spell_levels[SP_RANGE]++
	range += range_per_level
	return "[name] now reaches [range] tiles away."

/spell/aoe_turf/winter/get_upgrade_info(upgrade_type)
	switch(upgrade_type)
		if(SP_SPEED)
			if(!can_improve(SP_SPEED))
				return "The winter can't get any longer than this!"
			return "Reduce this spell's cooldown by [(initial_charge_cooldown_max - cooldown_min) / level_max[SP_SPEED] / 10] seconds and make it last [duration_per_level / 10] seconds longer."
		if(SP_RANGE)
			if(!can_improve(SP_RANGE))
				return "The winter can't reach any further than this!"
			return "Make the winter reach [range_per_level] tiles further."

var/list/active_winter_auras = list()

/proc/get_winter_aura(mob/caster)
	for(var/datum/winter_aura/aura in active_winter_auras)
		if(aura.caster == caster)
			return aura

// Keeps the turfs around its caster snowy. It belongs to the caster rather than to the spell, as arcane golems cast with
// their master's own spell. The snow melts by itself once no aura covers it, whichever one made it.
/datum/winter_aura
	var/mob/caster //null while the aura is over
	var/radius

// Casting again before the aura is over starts its duration anew.
/datum/winter_aura/proc/begin(mob/new_caster, new_radius, duration)
	end()
	caster = new_caster
	radius = new_radius
	active_winter_auras += src
	caster.register_event(/event/moved, src, nameof(src::caster_moved()))
	caster.register_event(/event/destroyed, src, nameof(src::caster_destroyed()))
	addtimer(new /callback(src, nameof(src::end())), duration, TIMER_UNIQUE | TIMER_OVERRIDE | TIMER_NO_HASH_WAIT)
	spread()

/datum/winter_aura/proc/end()
	if(!caster)
		return
	active_winter_auras -= src
	caster.unregister_event(/event/moved, src, nameof(src::caster_moved()))
	caster.unregister_event(/event/destroyed, src, nameof(src::caster_destroyed()))
	caster = null

/datum/winter_aura/proc/caster_moved(atom/movable/mover)
	spread()

/datum/winter_aura/proc/caster_destroyed(datum/thing)
	end()

// The turf the snow surrounds. None while the caster is jaunting or inside something, as the snow would give them away.
/datum/winter_aura/proc/get_center()
	if(caster && isturf(caster.loc) && !caster.incorporeal_move)
		return caster.loc

/datum/winter_aura/proc/spread()
	var/turf/center = get_center()
	if(!center)
		return
	for(var/turf/T in trange(radius, center))
		if(istype(T, /turf/simulated/floor))
			if(!(locate(/obj/structure/snow) in T))
				melt_later(new /obj/structure/snow(T))
		else if(istype(T, /turf/space) && !istype(T, /turf/space/transit))
			if(!(locate(/obj/effect/winter_snowfall) in T))
				melt_later(new /obj/effect/winter_snowfall(T))

/datum/winter_aura/proc/covers(turf/T)
	var/turf/center = get_center()
	return center && T && center.z == T.z && get_dist(center, T) <= radius

/datum/winter_aura/proc/is_covered(obj/snow)
	var/turf/T = get_turf(snow)
	for(var/datum/winter_aura/aura in active_winter_auras)
		if(aura.covers(T))
			return TRUE
	return FALSE

/datum/winter_aura/proc/melt_later(obj/snow)
	addtimer(new /callback(src, nameof(src::try_melt()), snow), rand(5 SECONDS, 10 SECONDS))

/datum/winter_aura/proc/try_melt(obj/snow)
	if(QDELETED(snow)) //Dug up
		return
	if(is_covered(snow))
		melt_later(snow)
		return
	animate(snow, alpha = 0, time = 1 SECONDS)
	addtimer(new /callback(src, nameof(src::melt()), snow), 1 SECONDS)

/datum/winter_aura/proc/melt(obj/snow)
	if(QDELETED(snow))
		return
	if(is_covered(snow)) //A caster came by while it was fading
		animate(snow, alpha = initial(snow.alpha), time = 0)
		melt_later(snow)
		return
	qdel(snow)

/obj/effect/winter_snowfall
	name = "snowfall"
	icon = 'icons/turf/weatherfx.dmi'
	icon_state = "snowfall_calm1"
	plane = ABOVE_PARALLAX_PLANE //On space's own plane, the parallax hides it
	anchored = TRUE
	mouse_opacity = 0

/obj/effect/winter_snowfall/New()
	..()
	overlays += image(icon = icon, icon_state = "snowfall_calm2")
