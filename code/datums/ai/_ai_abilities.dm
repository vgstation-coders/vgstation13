/datum/ai_ability
	/// 0 allows a use on every tick.
	var/cooldown_deciseconds = 0
	var/next_use_time = 0

/datum/ai_ability/proc/can_use(datum/ai_controller/controller)
	return world.time + AI_PASS_SLACK >= next_use_time

/// Some attacks call mob-specific procs that can sleep.
/datum/ai_ability/proc/perform(datum/ai_controller/controller, atom/target)
	return AI_BEHAVIOR_FAILED

/datum/ai_ability/proc/start_cooldown(datum/ai_controller/controller)
	if(cooldown_deciseconds > 0)
		next_use_time = world.time + cooldown_deciseconds

/// The mob's own cooldown can make it wait longer.
/datum/ai_ability/ranged_attack
	cooldown_deciseconds = AI_ACTION_INTERVAL

/datum/ai_ability/ranged_attack/can_use(datum/ai_controller/controller)
	if(!..())
		return FALSE
	// Legacy made one choice per Life(): a shot from two tiles or a bite when adjacent.
	if(world.time + AI_PASS_SLACK < controller.blackboard[BB_NEXT_ATTACK_TIME])
		return FALSE
	var/mob/living/simple_animal/hostile/hostile = controller.pawn
	// projectiletype is optional: mobs like the mummy priests override Shoot()
	// with a spell instead of firing a projectile.
	if(!istype(hostile) || !hostile.ranged_mode())
		return FALSE
	// Vox raiders check their target to decide whether to shoot or collect loot.
	var/atom/aim = controller.blackboard[BB_TARGET]
	var/atom/old_target = hostile.target
	if(aim)
		hostile.target = aim
	var/can_fire = hostile.ranged_mode()
	hostile.target = old_target
	if(!can_fire)
		return FALSE
	return hostile.ranged_cooldown <= 0

/datum/ai_ability/ranged_attack/perform(datum/ai_controller/controller, atom/target)
	var/mob/living/simple_animal/hostile/hostile = controller.pawn
	if(!target || QDELETED(target) || !hostile || QDELETED(hostile))
		return AI_BEHAVIOR_FAILED
	// Some mobs read their own target field instead of the argument to Shoot().
	hostile.target = target
	hostile.OpenFire(target)
	// Legacy checked for a bite right after the shot, then not until the next Life().
	if(!target.Adjacent(hostile))
		controller.blackboard[BB_NEXT_ATTACK_TIME] = max(controller.blackboard[BB_NEXT_ATTACK_TIME], world.time + AI_ACTION_INTERVAL)
	return AI_BEHAVIOR_SUCCEEDED

/datum/ai_ability/charge
	cooldown_deciseconds = 2 SECONDS

/datum/ai_ability/charge/perform(datum/ai_controller/controller, atom/target)
	var/mob/living/pawn = controller.pawn
	if(!target || QDELETED(target) || !pawn || QDELETED(pawn))
		return AI_BEHAVIOR_FAILED

	// Move() can return null on a living mob even when it moves, so compare
	// turfs instead of trusting the return value.
	var/turf/from_turf = get_turf(pawn)
	var/turf/next_step = get_step_towards(pawn, target)
	if(!next_step)
		return AI_BEHAVIOR_FAILED
	pawn.Move(next_step)
	if(get_turf(pawn) == from_turf)
		return AI_BEHAVIOR_FAILED

	next_step = get_step_towards(pawn, target)
	if(next_step)
		pawn.Move(next_step)
	return AI_BEHAVIOR_SUCCEEDED
