/spell/targeted/pacify
	name = "Pacify"
	desc = "Generates a burst of calming energies which inhibit hostile behavior in living beings. The caster is slightly affected by channeling these energies."
	user_type = USER_TYPE_WIZARD
	specialization = SSDEFENSIVE

	charge_cooldown_max = 45 SECONDS
	cooldown_reduc = 15 SECONDS
	cooldown_min = 15 SECONDS

	spell_levels = list(SP_SPEED = 0, SP_RANGE = 0, SP_POWER = 0)
	level_max = list(SP_TOTAL = 3, SP_SPEED = 2, SP_RANGE = 1, SP_POWER = 2)

	spell_flags = WAIT_FOR_CLICK
	invocation = "YUKKRI SHEETI NAY"
	invocation_type = SP_INV_SHOUT
	range = 6

	max_targets = 1

	hud_state = "wiz_pacify"

/spell/targeted/pacify/cast(list/targets, mob/user)
	if(!isturf(targets[1])) //If something or someone that wasn't a turf gets directly clicked, we get the target's turf instead
		var/list/turf_target = list()
		turf_target.Add(get_turf(targets[1]))
		targets = turf_target
	if(targets)
		if(user.reagents)
			user.reagents.add_reagent(CHILLWAX, 4 + (spell_levels[SP_POWER]/2))
		var/turf/target = targets[1]
		target.vis_contents += new /obj/effect/overlay/pacify_aoe(target, spell_levels[SP_POWER], spell_levels[SP_RANGE])

/spell/targeted/pacify/apply_upgrade(upgrade_type)
	switch(upgrade_type)
		if(SP_SPEED)
			return quicken_spell()
		if(SP_POWER)
			spell_levels[SP_POWER]++
		if(SP_RANGE)
			spell_levels[SP_RANGE]++

/spell/targeted/pacify/get_upgrade_info(upgrade_type)
	switch(upgrade_type)
		if(SP_POWER)
			if(spell_levels[SP_POWER] >= level_max[SP_POWER])
				return "The spell can't be made any more powerful than this!"
			var/duration = 2/REAGENTS_METABOLISM*2 //2 extra units of Chillwax per rank, multiplied by 2 due to Life() happening every 2 seconds
			return "Increases how long targets are pacified for by around [duration] seconds."
		if(SP_RANGE)
			if(spell_levels[SP_RANGE] >= level_max[SP_RANGE])
				return "This spell's area of effect is at its maximum!"
			return "Increases the area of the spell's impact by 1 tile."
	return ..()

/spell/targeted/pacify/is_valid_target(atom/target, mob/user, options, bypass_range = 0)
	if(!istype(target))
		return 0
	return (get_turf(target) in view(range, user))

/obj/effect/overlay/pacify_aoe
	name = "energy field"
	desc = "A field of magical calming energy."
	icon = 'icons/effects/96x96.dmi'
	icon_state = "explosion"
	color = "blue"
	alpha = 127
	pixel_x = -32
	pixel_y = -32
	layer = DECAL_LAYER
	plane = ABOVE_TURF_PLANE

/obj/effect/overlay/pacify_aoe/initialize(mapload, var/power, var/size)
	. = ..()
	var/turf/T = loc
	src.transform *= (size + 1)
	for(var/mob/living/M in range(size + 1, src))
		if(M.reagents)
			M.reagents.add_reagent(CHILLWAX, 4 + (power + 4)/ 2)
			M.reagents.add_reagent(OXYCODONE, 1 + (power + 1)/ 2)
	animate(src, alpha = 0, time = 2 SECONDS)
	spawn(2 SECONDS)
		T.vis_contents -= src
		qdel(src)
