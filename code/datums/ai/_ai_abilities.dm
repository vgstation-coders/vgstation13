// An ability is an action that different trees can share. Each ability tracks
// its own cooldown.

/datum/ai_ability
	/// Deciseconds between uses. 0 means every tick is allowed.
	var/cooldown = 0
	/// world.time before which can_use() returns FALSE.
	var/next_use_time = 0

/// Returns TRUE when the ability is ready for this controller.
/datum/ai_ability/proc/can_use(datum/ai_controller/controller)
	return world.time + AI_PASS_SLACK >= next_use_time

/// Return AI_BEHAVIOR_* flags. Some attacks call mob-specific procs that can
/// sleep.
/datum/ai_ability/proc/perform(datum/ai_controller/controller, atom/target)
	return AI_BEHAVIOR_FAILED

/// Starts the ability cooldown; called by the leaf on success.
/datum/ai_ability/proc/start_cooldown(datum/ai_controller/controller)
	if(cooldown > 0)
		next_use_time = world.time + cooldown

/// Allow at most one ranged attack every two seconds. The mob's own cooldown can
/// make it wait longer.
/datum/ai_ability/ranged_attack
	cooldown = AI_ACTION_INTERVAL

/datum/ai_ability/ranged_attack/can_use(datum/ai_controller/controller)
	if(!..())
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
	return AI_BEHAVIOR_SUCCEEDED

/// Closes the distance to the target by up to two tiles in one use.
/datum/ai_ability/charge
	cooldown = 2 SECONDS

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
