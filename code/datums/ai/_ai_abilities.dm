// AI abilities for the behavior tree port.
//
// An ability is a reusable action a tree can trigger through the use_ability
// leaf, keeping the decision tree free of mob-specific combat code. Abilities
// own their own cooldown and must not sleep; anything slower belongs in a
// behavior leaf with AI_BEHAVIOR_DELAY.

/datum/ai_ability
	/// Deciseconds between uses. 0 means every tick is allowed.
	var/cooldown = 0
	/// world.time before which can_use() returns FALSE.
	var/next_use_time = 0

/// Returns TRUE when the ability is ready for this controller.
/datum/ai_ability/proc/can_use(datum/ai_controller/controller)
	return world.time + AI_PASS_SLACK >= next_use_time

/// Runs the ability against target. Returns AI_BEHAVIOR_* flags.
/// Abilities wrap legacy shots/charges whose overrides may sleep; no
/// SHOULD_NOT_SLEEP annotation is applied here.
/datum/ai_ability/proc/perform(datum/ai_controller/controller, atom/target)
	return AI_BEHAVIOR_FAILED

/// Starts the ability cooldown; called by the leaf on success.
/datum/ai_ability/proc/start_cooldown(datum/ai_controller/controller)
	if(cooldown > 0)
		next_use_time = world.time + cooldown

/// Fires the pawn's legacy ranged attack (hostile projectiletype/ranged_mode).
/// The mob keeps its own ranged_cooldown, so the ability respects both timers.
/// Its own cooldown is one legacy Life() tick: MoveToTarget() fired at most once
/// per 2 s tick, and mobs with a ranged_cooldown_cap of 0 or 1 (nazis, hivelords,
/// hexes) fired on every one of them. The mob's ranged_cooldown, which Life()
/// still counts down, paces everything slower.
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
	// ranged_mode() overrides (vox raiders) read the legacy target to decide
	// between shooting and running to loot; answer with the blackboard target.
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
	// Some legacy Shoot() overrides (mummy priests, jackal firebreathers) ignore
	// their arguments and read src.target. Point it at the blackboard target for
	// the shot; the legacy Life() GiveTarget(null) clears it again on its next
	// idle tick, which also keeps rapid multi-shot spawns working.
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
