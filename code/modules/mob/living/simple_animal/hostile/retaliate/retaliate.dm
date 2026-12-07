/mob/living/simple_animal/hostile/retaliate
	var/list/enemies = list()
	var/hostile = 0 //Reverts back into a hostile mob when toggle to 1

/mob/living/simple_animal/hostile/retaliate/inherit_mind(mob/living/simple_animal/from)
	..()

	var/mob/living/simple_animal/hostile/retaliate/R = from
	if(istype(R))
		src.friends = R.friends.Copy()

/mob/living/simple_animal/hostile/retaliate/proc/Retaliate()
	if(stat) //can't attack if we're dead - no point in targeting
		return

	var/list/around = view(src, vision_range)

	for(var/atom/movable/A in around)
		if(A == src)
			continue
		if(isliving(A))
			var/mob/living/M = A
			if(!attack_same && M.faction != faction)
				enemies |= M
		else if(istype(A, /obj/mecha))
			var/obj/mecha/M = A
			if(M.occupant)
				enemies |= M
				enemies |= M.occupant

	for(var/mob/living/simple_animal/hostile/retaliate/H in around)
		if(!attack_same && !H.attack_same && H.faction == faction)
			H.enemies |= enemies
			H.ai_controller?.wake()
	ai_controller?.wake()
	return 0

/// Installs the retaliating combat tree on this mob. Subtypes keep their
/// own Life() and legacy `enemies` list; the tree only consumes it.
/mob/living/simple_animal/hostile/retaliate/proc/use_retaliating_tree()
	return set_ai_tree(bt_hostile_combat_tree(/datum/target_source/enemies/retaliate))

/mob/living/simple_animal/hostile/retaliate/adjustBruteLoss(var/damage)
	..(damage)
	Retaliate()
