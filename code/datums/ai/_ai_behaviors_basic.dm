// Starter behavior leaves for the behavior tree port.
// These are intentionally small and use simple_animal primitives; the full
// basic mob behavior set is still to be ported.

// Shared starter trees for hostile consumers. These are building blocks: a mob
// can use bt_basic_hostile_tree() directly or compose it with extra branches.
// Try to attack an adjacent target, otherwise acquire and walk to it, then attack.
/proc/bt_hostile_combat_tree(target_source_type = /datum/target_source/enemies, attack_leaf_type = /datum/bt_node/ai_behavior/attack_target)
	return list(
		BT_DESC_TYPE = /datum/bt_node/composite/selector,
		BT_DESC_CHILDREN = list(
			// Legacy MoveToTarget() attacked an adjacent target and then backed
			// off whenever it was inside retreat_distance. This branch mirrors
			// that for melee mobs whose mood/adrenaline sets the var at runtime
			// (hogs, deer, spiderlings); it is inert when the var is null.
			list(
				BT_DESC_TYPE = /datum/bt_node/composite/sequence,
				BT_DESC_CHILDREN = list(
					list(BT_DESC_TYPE = /datum/bt_node/ai_behavior/require_retreat_distance),
					list(
						BT_DESC_TYPE = /datum/bt_node/ai_behavior/acquire_target,
						target_source_type = target_source_type,
					),
					list(
						BT_DESC_TYPE = /datum/bt_node/composite/selector,
						BT_DESC_CHILDREN = list(
							list(BT_DESC_TYPE = attack_leaf_type),
							list(BT_DESC_TYPE = /datum/bt_node/ai_behavior/idle),
						),
					),
					list(
						BT_DESC_TYPE = /datum/bt_node/ai_behavior/flee_target/retreat,
						use_pawn_retreat_distance = TRUE,
					),
				),
			),
			list(
				BT_DESC_TYPE = /datum/bt_node/composite/sequence,
				BT_DESC_CHILDREN = list(
					list(
						BT_DESC_TYPE = /datum/bt_node/ai_behavior/acquire_target,
						target_source_type = target_source_type,
					),
					list(BT_DESC_TYPE = attack_leaf_type),
				),
			),
			list(
				BT_DESC_TYPE = /datum/bt_node/composite/sequence,
				BT_DESC_CHILDREN = list(
					list(
						BT_DESC_TYPE = /datum/bt_node/ai_behavior/acquire_target,
						target_source_type = target_source_type,
					),
					list(BT_DESC_TYPE = /datum/bt_node/ai_behavior/move_to_target),
					list(
						BT_DESC_TYPE = /datum/bt_node/ai_behavior/acquire_target,
						target_source_type = target_source_type,
					),
					list(BT_DESC_TYPE = attack_leaf_type),
				),
			),
			// Last resort when the chase branch could not move: break what is in
			// the way instead of standing still forever.
			list(
				BT_DESC_TYPE = /datum/bt_node/composite/sequence,
				BT_DESC_CHILDREN = list(
					list(
						BT_DESC_TYPE = /datum/bt_node/ai_behavior/acquire_target,
						target_source_type = target_source_type,
					),
					list(BT_DESC_TYPE = /datum/bt_node/ai_behavior/smash_surroundings),
				),
			),
		),
	)

/// Idle layer: wander occasionally, otherwise rest. Used by non-hostile mobs
/// and as the fallback of the idle hostile tree. With blocking_wait the rest leaf
/// returns RUNNING, so a selector holds it instead of re-running acquisition every
/// tick; hostile trees pass FALSE so combat is re-checked each tick.
/proc/bt_idle_tree(wander_chance = 50, wander_cooldown = 5 SECONDS, rest_time = 4 SECONDS, blocking_wait = TRUE)
	var/list/rest_leaf
	if(blocking_wait)
		rest_leaf = list(
			BT_DESC_TYPE = /datum/bt_node/ai_behavior/wait,
			wait_time = rest_time,
		)
	else
		rest_leaf = list(BT_DESC_TYPE = /datum/bt_node/ai_behavior/idle)
	return list(
		BT_DESC_TYPE = /datum/bt_node/composite/selector,
		BT_DESC_CHILDREN = list(
			list(
				BT_DESC_TYPE = /datum/bt_node/ai_behavior/wander,
				move_chance = wander_chance,
				cooldown = wander_cooldown,
			),
			rest_leaf,
		),
	)

/// Hostile tree with an idle layer: fight when there is a target, otherwise
/// wander/rest. The rest leaf does not hold the selector, so a mob that is
/// provoked (or whose legacy enemies list fills) reacts on the next tick.
/proc/bt_idle_hostile_tree(target_source_type = /datum/target_source/enemies, wander_chance = 50, wander_cooldown = 5 SECONDS, rest_time = 4 SECONDS)
	return list(
		BT_DESC_TYPE = /datum/bt_node/composite/selector,
		BT_DESC_CHILDREN = list(
			bt_hostile_combat_tree(target_source_type),
			bt_idle_tree(wander_chance, wander_cooldown, rest_time, FALSE),
		),
	)

/// Hunts a specific prey type with the hunt leaf; otherwise wanders/rests.
/proc/bt_hunting_idle_tree(prey_type)
	return list(
		BT_DESC_TYPE = /datum/bt_node/composite/selector,
		BT_DESC_CHILDREN = list(
			list(
				BT_DESC_TYPE = /datum/bt_node/composite/sequence,
				BT_DESC_CHILDREN = list(
					list(
						BT_DESC_TYPE = /datum/bt_node/ai_behavior/acquire_target,
						target_source_type = /datum/target_source/prey,
						target_source_config = list("prey_type" = prey_type),
						search_range = BT_HUNT_SEARCH_RANGE,
					),
					list(BT_DESC_TYPE = /datum/bt_node/ai_behavior/hunt_target),
				),
			),
			bt_idle_tree(),
		),
	)

/// Hostile tree with an idle-work branch: fight first, then run the pawn's
/// ai_idle_work() (evolving, burrowing, nest dragging, egg laying), then
/// wander/rest. The work leaf is async and has its own cooldown. Ranged pawns
/// keep their keep-distance combat tree.
/proc/bt_idle_hostile_work_tree(target_source_type = /datum/target_source/enemies, work_cooldown = 5 SECONDS, ranged = FALSE, retreat_distance = 0)
	var/list/combat_tree
	if(ranged)
		combat_tree = bt_ranged_hostile_tree(retreat_distance = retreat_distance)
	else
		combat_tree = bt_hostile_combat_tree(target_source_type)
	return list(
		BT_DESC_TYPE = /datum/bt_node/composite/selector,
		BT_DESC_CHILDREN = list(
			combat_tree,
			list(
				BT_DESC_TYPE = /datum/bt_node/ai_behavior/idle_work,
				cooldown = work_cooldown,
			),
			bt_idle_tree(50, 5 SECONDS, 4 SECONDS, FALSE),
		),
	)

/// Follows the pawn's leader when it wanders off, otherwise wanders/rests.
/proc/bt_following_idle_tree(wander_chance = 50, wander_cooldown = 5 SECONDS, rest_time = 4 SECONDS)
	return list(
		BT_DESC_TYPE = /datum/bt_node/composite/selector,
		BT_DESC_CHILDREN = list(
			list(BT_DESC_TYPE = /datum/bt_node/ai_behavior/follow_leader),
			bt_idle_tree(wander_chance, wander_cooldown, rest_time),
		),
	)

/// Default combat tree used by migrated mobs. Kept as a named entry point so
/// call sites do not depend on the composition details.
/proc/bt_basic_hostile_tree()
	return bt_hostile_combat_tree()

/// Companion tree for mobs that follow their owner instead of chasing: attack
/// only when a target is already adjacent, otherwise trail the follow target
/// (ai_get_follow_target). The arcane golem uses this.
/proc/bt_companion_hostile_tree(target_source_type = /datum/target_source/enemies)
	return list(
		BT_DESC_TYPE = /datum/bt_node/composite/selector,
		BT_DESC_CHILDREN = list(
			list(
				BT_DESC_TYPE = /datum/bt_node/composite/sequence,
				BT_DESC_CHILDREN = list(
					list(
						BT_DESC_TYPE = /datum/bt_node/ai_behavior/acquire_target,
						target_source_type = target_source_type,
					),
					list(BT_DESC_TYPE = /datum/bt_node/ai_behavior/attack_target),
				),
			),
			list(BT_DESC_TYPE = /datum/bt_node/ai_behavior/follow_leader, follow_distance = 2, max_distance = 40),
		),
	)

/// Combat tree that prefers to flee while badly hurt. The decorator self-aborts
/// (through the polling observer) once health recovers, so combat resumes.
/proc/bt_fleeing_hostile_tree(flee_below_health = 0.3, flee_distance = 5)
	return list(
		BT_DESC_TYPE = /datum/bt_node/composite/selector,
		BT_DESC_CHILDREN = list(
			list(
				BT_DESC_TYPE = /datum/bt_node/decorator/pawn_health_below,
				threshold = flee_below_health,
				observer_abort = BT_ABORT_SELF,
				BT_DESC_CHILDREN = list(
					list(
						BT_DESC_TYPE = /datum/bt_node/ai_behavior/flee_target,
						flee_distance = flee_distance,
						hold_while_target_alive = TRUE,
					),
				),
			),
			bt_hostile_combat_tree(),
		),
	)

/// Ranged tree: melee when adjacent, fire when ready, keep the retreat distance,
/// and only then chase. The melee branch comes first so a cornered ranged mob
/// fights instead of failing to back off. use_ability comes before the retreat so
/// a backing-off mob still fires: legacy MoveToTarget() called OpenFire() and
/// then walk_away() in the same Life() tick. Both movement branches are
/// non-blocking, so the selector re-checks the gun instead of holding on a
/// RUNNING walk (the bug that made a chasing bot stop firing).
/proc/bt_ranged_hostile_tree(target_source_type = /datum/target_source/enemies, ability_type = /datum/ai_ability/ranged_attack, min_distance = 2, max_distance = 7, retreat_distance = 0)
	return list(
		BT_DESC_TYPE = /datum/bt_node/composite/selector,
		BT_DESC_CHILDREN = list(
			list(
				BT_DESC_TYPE = /datum/bt_node/composite/sequence,
				BT_DESC_CHILDREN = list(
					list(
						BT_DESC_TYPE = /datum/bt_node/ai_behavior/acquire_target,
						target_source_type = target_source_type,
					),
					list(BT_DESC_TYPE = /datum/bt_node/ai_behavior/attack_target),
				),
			),
			list(
				BT_DESC_TYPE = /datum/bt_node/ai_behavior/use_ability,
				ability_type = ability_type,
				min_distance = min_distance,
				max_distance = max_distance,
			),
			list(
				BT_DESC_TYPE = /datum/bt_node/ai_behavior/flee_target/retreat,
				flee_distance = retreat_distance,
				use_pawn_retreat_distance = TRUE,
			),
			// Legacy MoveToTarget() kept closing to the pawn's own minimum
			// distance while the attack was on cooldown. Holding position here
			// left goliaths (no retreat distance, minimum 1) standing at range
			// and never punching, so the chase reads minimum_distance at runtime.
			list(
				BT_DESC_TYPE = /datum/bt_node/composite/sequence,
				BT_DESC_CHILDREN = list(
					list(
						BT_DESC_TYPE = /datum/bt_node/ai_behavior/acquire_target,
						target_source_type = target_source_type,
					),
					list(
						BT_DESC_TYPE = /datum/bt_node/ai_behavior/move_to_target,
						non_blocking = TRUE,
					),
				),
			),
			bt_hostile_combat_tree(target_source_type),
		),
	)

/// Finds a living target in view and stores it in the blackboard. The pawn's
/// ai_target_acquired()/ai_target_lost() hooks are called on changes so mobs can
/// react (emotes, sounds) without replacing this leaf. The candidate list and
/// priority come from target_source_type.
/datum/bt_node/ai_behavior/acquire_target
	var/target_key = BB_TARGET
	/// How far to look for a target, in tiles. 0 means "inherit": hostile mobs
	/// scan their legacy vision_range, everything else keeps the 7-tile fallback.
	var/search_range = 0
	/// Target source that decides which candidates exist and which one wins.
	var/target_source_type = /datum/target_source/enemies
	/// Optional config list applied to the target source instance.
	var/list/target_source_config = null
	/// Lazily built instance of target_source_type.
	var/datum/target_source/target_source = null

/datum/bt_node/ai_behavior/acquire_target/Destroy()
	QDEL_NULL(target_source)
	return ..()

/datum/bt_node/ai_behavior/acquire_target/proc/get_target_source()
	if(isnull(target_source) || target_source.type != target_source_type)
		QDEL_NULL(target_source)
		if(ispath(target_source_type, /datum/target_source))
			target_source = new target_source_type
			if(target_source_config)
				target_source.configure(target_source_config)
	return target_source

/// Returns the radius used to look for (and keep) targets. An explicit value on
/// the node wins; otherwise legacy hostiles keep scanning oview(vision_range)
/// (Aggro()/LoseAggro() switch that between the aggro and idle radii), and other
/// pawns keep the old 7-tile fallback.
/datum/bt_node/ai_behavior/acquire_target/proc/get_search_range(mob/living/pawn)
	if(search_range > 0)
		return search_range
	if(istype(pawn, /mob/living/simple_animal/hostile))
		var/mob/living/simple_animal/hostile/hostile_pawn = pawn
		return hostile_pawn.vision_range
	return BT_DEFAULT_SEARCH_RANGE

/// Returns TRUE while the stored target is still worth chasing. The target
/// source owns the "would I still attack this" rule.
/datum/bt_node/ai_behavior/acquire_target/proc/is_still_valid(datum/ai_controller/controller, atom/existing)
	if(!existing || QDELETED(existing))
		return FALSE
	// Dead targets are not rejected here: legacy AttackTarget() deferred to
	// CanAttack(), whose stat_attack/stat_exclusive rules decide whether a corpse
	// is still a valid target (hungry wolves and nurse spiders keep eating). The
	// target source below asks the same question, so a target base would keep no
	// longer churns through LoseAggro()/Aggro() every tick.
	var/datum/target_source/source = get_target_source()
	if(!source)
		return TRUE
	var/range = get_search_range(controller.pawn)
	// Legacy AttackTarget(): if(!(target in ListTargets())) LostTarget(). A target
	// that left the view or was put inside a container (a cocoon, a locker) has to
	// be dropped instead of being attacked forever.
	if(!source.is_reachable_target(controller, controller.pawn, existing, range))
		return FALSE
	return source.is_valid_target(controller, controller.pawn, existing)

/// Drops a target that stopped being valid, like the legacy LostTarget() did:
/// clear it, tell the pawn and stop the walker. Also used by chase leaves that
/// notice the invalid target before this leaf runs again.
/datum/bt_node/ai_behavior/acquire_target/proc/drop_target(datum/ai_controller/controller, atom/existing)
	var/mob/living/pawn = controller.pawn
	controller.blackboard.Remove(target_key)
	controller.target_acquirer = null
	if(!pawn || QDELETED(pawn))
		return
	pawn.ai_target_lost(existing)
	// Legacy LostTarget() called walk(src, 0): a chase anchored on a target
	// that no longer exists must not keep the movement ticker walking to the
	// stale goal.
	if(controller.ai_movement)
		controller.ai_movement.stop_moving_towards(controller)
	// Legacy LostTarget() also called LoseAggro(): back to the idle vision
	// radius and out of the object-searching suspension.
	if(istype(pawn, /mob/living/simple_animal/hostile))
		var/mob/living/simple_animal/hostile/hostile_pawn = pawn
		hostile_pawn.target = null
		hostile_pawn.LoseAggro()
		hostile_pawn.ai_search_objects_suspended = FALSE

/datum/bt_node/ai_behavior/acquire_target/perform(seconds_per_tick, datum/ai_controller/controller)

	var/mob/living/pawn = controller.pawn
	if(!pawn || QDELETED(pawn))
		return AI_BEHAVIOR_FAILED

	var/datum/target_source/source = get_target_source()
	if(!source)
		return AI_BEHAVIOR_FAILED

	var/atom/existing = controller.blackboard[target_key]
	if(existing)
		if(is_still_valid(controller, existing))
			return AI_BEHAVIOR_SUCCEEDED
		// Drop dead or otherwise invalid targets instead of chasing them forever.
		drop_target(controller, existing)

	var/atom/picked = source.pick_target(controller, pawn, source.find_targets(controller, pawn, get_search_range(pawn)))
	if(!picked)
		controller.blackboard.Remove(target_key)
		controller.target_acquirer = null
		// Legacy LoseAggro(): once there is nothing to fight, resume looking for
		// objects (nurse spiders go back to cocooning, mining drones to mining).
		// Also stop the walker: the legacy LoseTarget() did walk(src, 0) and a
		// non-blocking chase leaves the ticker running past this decision.
		if(controller.ai_movement)
			controller.ai_movement.stop_moving_towards(controller)
		if(istype(pawn, /mob/living/simple_animal/hostile))
			var/mob/living/simple_animal/hostile/hostile_pawn = pawn
			hostile_pawn.target = null
			if(hostile_pawn.ai_search_objects_suspended)
				hostile_pawn.search_objects = initial(hostile_pawn.search_objects)
				hostile_pawn.ai_search_objects_suspended = FALSE
		return AI_BEHAVIOR_FAILED

	controller.blackboard[target_key] = picked
	controller.target_acquirer = src
	pawn.ai_target_acquired(picked)
	// Fidelity: legacy GiveTarget() called Aggro(), which resets vision range and
	// drives mob overrides (spider icon swap, russian taunt). Only on a new target.
	if(istype(pawn, /mob/living/simple_animal/hostile))
		var/mob/living/simple_animal/hostile/hostile_pawn = pawn
		hostile_pawn.target = picked
		hostile_pawn.Aggro()
	return AI_BEHAVIOR_SUCCEEDED

/// Walks the pawn towards the blackboard target using the controller's movement adapter.
/datum/bt_node/ai_behavior/move_to_target
	var/target_key = BB_TARGET
	var/max_distance = 30
	/// Seconds to chase one target before giving up; 0 reads ai_get_chase_timeout().
	var/max_chase_time = 0
	/// TRUE for a "plan, do not step" chase: the leaf seeds the path and reports
	/// success instead of holding the selector until the pawn arrives. The selector
	/// can then re-check higher-priority branches (a ranged mob's use_ability,
	/// which a RUNNING chase used to starve) every planning tick while
	/// SSai_movement steps the path. The walker is kept alive across those
	/// successes until the chase actually ends.
	var/non_blocking = FALSE
	/// Target the chase timer started for.
	var/atom/chase_target = null
	/// world.time the current chase started.
	var/chase_started = 0

/datum/bt_node/ai_behavior/move_to_target/setup(datum/ai_controller/controller)
	var/atom/target = controller.blackboard[target_key]
	var/mob/living/pawn = controller.pawn
	if(!target || QDELETED(target) || !pawn || QDELETED(pawn) || !controller.ai_movement)
		return FALSE
	// Sleeping, restrained or caged pawns do not walk.
	if(pawn.stat != CONSCIOUS || pawn.locked_to)
		return FALSE
	// Legacy MoveToTarget() also required canmove && space_check().
	if(!pawn.canmove || !isturf(pawn.loc))
		return FALSE
	if(istype(pawn, /mob/living/simple_animal))
		var/mob/living/simple_animal/animal = pawn
		if(!animal.space_check())
			return FALSE
	if(target != chase_target)
		chase_target = target
		chase_started = world.time
	var/timeout = max_chase_time || pawn.ai_get_chase_timeout()
	if(timeout && world.time - chase_started >= timeout)
		controller.clear_blackboard_key(target_key)
		chase_target = null
		return FALSE
	return TRUE

/datum/bt_node/ai_behavior/move_to_target/perform(seconds_per_tick, datum/ai_controller/controller)

	var/atom/target = controller.blackboard[target_key]
	var/mob/living/pawn = controller.pawn
	if(!target || QDELETED(target) || !pawn || QDELETED(pawn))
		return AI_BEHAVIOR_FAILED

	// A blocking chase resumes here every tick and never re-runs the acquire leaf
	// before it, so the target is revalidated with that leaf's own rules (legacy
	// MoveToTarget(): CanAttack() every tick, LostTarget() once the target left
	// view or range; a target hiding in a smashable container still counts).
	if(!controller.is_target_still_valid(target, target_key))
		var/datum/bt_node/ai_behavior/acquire_target/validator = controller.get_target_validator(target_key)
		if(validator)
			validator.drop_target(controller, target)
		else
			controller.clear_blackboard_key(target_key)
		chase_target = null
		return AI_BEHAVIOR_FAILED

	var/timeout = max_chase_time || pawn.ai_get_chase_timeout()
	if(timeout && target == chase_target && world.time - chase_started >= timeout)
		controller.clear_blackboard_key(target_key)
		chase_target = null
		return AI_BEHAVIOR_FAILED

	// Legacy MoveToTarget() chased to the pawn's minimum_distance, not to
	// adjacency: ranged mobs keep their spacing while the attack cools down.
	var/stop_distance = 1
	// A target hiding in a closet/disposal/sleeper is chased through the
	// container: the legacy FindHidden() branch called Goto(A) on `target.loc`
	// and only attacked once the container was adjacent (hostile.dm:309-314).
	// Everything else is chased directly.
	var/atom/anchor = target
	if(istype(pawn, /mob/living/simple_animal/hostile))
		var/mob/living/simple_animal/hostile/hostile_pawn = pawn
		anchor = hostile_pawn.ai_chase_anchor(target)
		if(hostile_pawn.ranged_mode() && hostile_pawn.minimum_distance > stop_distance)
			stop_distance = hostile_pawn.minimum_distance
	if(get_dist(pawn, anchor) <= stop_distance)
		if(controller.ai_movement)
			controller.ai_movement.stop_moving_towards(controller)
		return AI_BEHAVIOR_SUCCEEDED

	if(!controller.ai_movement)
		return AI_BEHAVIOR_FAILED

	// A blocked step is consumed once so the selector can try the smash branch
	// instead of retrying the same wall forever.
	if(controller.ai_movement.take_blocked(controller))
		return AI_BEHAVIOR_FAILED

	// The pathfinder fallback is a single greedy step, so recompute whenever the
	// moved path runs out; this also recovers from a target that moved.
	if(controller.ai_movement.needs_repath(controller, anchor) && !controller.ai_movement.start_moving_towards(controller, anchor, max_distance))
		return AI_BEHAVIOR_FAILED

	if(non_blocking)
		// The path is seeded (or already live); report success so the selector can
		// re-evaluate from its first child on the next planning tick. The ticker
		// owns the stepping and finish_action() leaves it running.
		return AI_BEHAVIOR_SUCCEEDED

	// SSai_movement steps the pawn at the legacy rate; this leaf only keeps the
	// path fresh and yields until the target is in range.
	return AI_BEHAVIOR_DELAY

/datum/bt_node/ai_behavior/move_to_target/reset_tick_state()
	// A cancelled plan (controller parked, target cleared) must not leave the
	// chase timer anchored on the old target.
	chase_target = null
	return ..()

/datum/bt_node/ai_behavior/move_to_target/finish_action(datum/ai_controller/controller, succeeded)
	if(controller?.ai_movement)
		// A non-blocking success only means "the path is seeded": the walker must
		// keep stepping until the target is in range or the chase is cancelled.
		// Every other end (arrival, failure, abort) stops it.
		if(!non_blocking || !succeeded || !controller.ai_movement.has_path(controller))
			controller.ai_movement.stop_moving_towards(controller)
			// A finished chase resets the timer so a later chase starts fresh.
			chase_target = null
	return ..()

/// Attacks the blackboard target when adjacent. Returns failure when the target
/// is not adjacent so a selector can fall through to a movement branch.
/datum/bt_node/ai_behavior/attack_target
	var/target_key = BB_TARGET
	/// Legacy hostile Life() attacked once per 2 s tick; the controller ticks at
	/// 1 s, so the leaf keeps the legacy rate instead of doubling melee DPS.
	var/attack_cooldown = 2 SECONDS
	/// world.time of the next allowed attack.
	var/next_attack_time = 0

/datum/bt_node/ai_behavior/attack_target/setup(datum/ai_controller/controller)
	var/atom/target = controller.blackboard[target_key]
	if(!target || QDELETED(target) || !controller.pawn)
		return FALSE
	return can_attack(controller, target)

/// Returns TRUE when the blackboard target is still adjacent and attackable.
/datum/bt_node/ai_behavior/attack_target/proc/can_attack(datum/ai_controller/controller, atom/target)
	var/mob/living/pawn = controller.pawn
	if(!target || QDELETED(target) || !pawn || QDELETED(pawn))
		return FALSE
	// Legacy AttackTarget()/MoveToTarget() gated melee on `target.Adjacent(src)`
	// (hostile.dm:347), not on Chebyshev distance: a border window, an airlock
	// edge or a wall corner blocks the attack even when get_dist() is 1. The
	// target is the receiver so a target inside a container is unreachable, as
	// with the legacy call (`atom/movable/Adjacent()` returns 0 when its own loc
	// is not a turf).
	if(!isturf(pawn.loc))
		return FALSE
	return target.Adjacent(pawn)

/// Runs the attack (or the mob's legacy AttackingTarget override) once.
/datum/bt_node/ai_behavior/attack_target/proc/do_attack(datum/ai_controller/controller, atom/target)
	var/mob/living/pawn = controller.pawn
	if(world.time < next_attack_time)
		return AI_BEHAVIOR_SUCCEEDED
	next_attack_time = world.time + attack_cooldown
	// Bridge to the legacy combat hook so mob overrides keep working: the queen
	// roach lays eggs, the flying skull plays its bite animation, and so on.
	// The legacy hook reads src.target; keep it pointing at the blackboard target
	// so external readers also see the current target between attacks.
	if(istype(pawn, /mob/living/simple_animal/hostile))
		var/mob/living/simple_animal/hostile/hostile_pawn = pawn
		hostile_pawn.target = target
		hostile_pawn.AttackingTarget()
	else
		pawn.UnarmedAttack(target)
	return AI_BEHAVIOR_SUCCEEDED

/datum/bt_node/ai_behavior/attack_target/perform(seconds_per_tick, datum/ai_controller/controller)
	var/atom/target = controller.blackboard[target_key]
	if(!can_attack(controller, target))
		return AI_BEHAVIOR_FAILED
	return do_attack(controller, target)

/// Attack variant for mobs whose attack sleeps (nurse spider cocooning with
/// do_after). perform() hands off to async_perform() so the tick never blocks.
/datum/bt_node/ai_behavior/attack_target/async
/datum/bt_node/ai_behavior/attack_target/async/perform(seconds_per_tick, datum/ai_controller/controller)
	var/atom/target = controller.blackboard[target_key]
	if(!can_attack(controller, target))
		return AI_BEHAVIOR_FAILED
	return AI_BEHAVIOR_ASYNC

/datum/bt_node/ai_behavior/attack_target/async/async_perform(seconds_per_tick, datum/ai_controller/controller)
	var/atom/target = controller.blackboard[target_key]
	if(!can_attack(controller, target))
		return AI_BEHAVIOR_FAILED
	return do_attack(controller, target)

/// Runs away from the blackboard target until it is farther than flee_distance.
/// With hold_while_target_alive the leaf stays RUNNING once safe, so a
/// respond-to-damage branch keeps the pawn away instead of re-engaging.
/// With gate_on_distance the leaf is a retreat stance: it only activates while
/// closer than flee_distance and finishes once that distance is reached.
/datum/bt_node/ai_behavior/flee_target
	var/target_key = BB_TARGET
	var/flee_distance = 5
	var/max_distance = 30
	var/hold_while_target_alive = FALSE
	/// When TRUE, act as a keep-distance stance instead of a full flee.
	var/gate_on_distance = FALSE
	/// When TRUE, read the keep distance from the pawn's `retreat_distance`
	/// every activation instead of the configured `flee_distance`.
	var/use_pawn_retreat_distance = FALSE
	/// TRUE for a non-blocking keep-distance stance: seed/refresh the flee path
	/// and report success instead of holding the selector. The selector can then
	/// re-check use_ability on the next planning tick while SSai_movement steps
	/// the pawn away, mirroring legacy MoveToTarget() (which fired and then
	/// walked away in the same tick).
	var/non_blocking = FALSE

/datum/bt_node/ai_behavior/flee_target/setup(datum/ai_controller/controller)
	var/atom/threat = controller.blackboard[target_key]
	if(!threat || QDELETED(threat) || !controller.pawn || !controller.ai_movement)
		return FALSE
	if(use_pawn_retreat_distance)
		var/mob/living/simple_animal/hostile/hostile_pawn = controller.pawn
		// Mobs flip retreat_distance at runtime (the nazi switches to melee when
		// out of ammo, the grey grenadier reloads farther away).
		if(!istype(hostile_pawn) || !hostile_pawn.retreat_distance)
			return FALSE
		flee_distance = hostile_pawn.retreat_distance
	if(flee_distance <= 0)
		return FALSE
	if(gate_on_distance && get_dist(controller.pawn, threat) >= flee_distance)
		return FALSE
	return TRUE

/datum/bt_node/ai_behavior/flee_target/perform(seconds_per_tick, datum/ai_controller/controller)
	var/atom/threat = controller.blackboard[target_key]
	var/mob/living/pawn = controller.pawn
	if(!threat || QDELETED(threat) || !pawn || QDELETED(pawn))
		return AI_BEHAVIOR_FAILED

	if(get_dist(pawn, threat) >= flee_distance)
		if(controller.ai_movement)
			controller.ai_movement.stop_moving_towards(controller)
		if(hold_while_target_alive)
			return AI_BEHAVIOR_DELAY
		return AI_BEHAVIOR_SUCCEEDED

	if(!controller.ai_movement)
		return AI_BEHAVIOR_FAILED

	// Legacy MoveToTarget() called before_retreat() before walking away; the hog
	// uses it to panic when its escape tile is blocked.
	if(istype(pawn, /mob/living/simple_animal/hostile))
		var/mob/living/simple_animal/hostile/hostile_pawn = pawn
		hostile_pawn.target = threat
		hostile_pawn.before_retreat()

	var/away_dir = get_dir(threat, pawn)
	if(!away_dir)
		return AI_BEHAVIOR_FAILED
	// A keep-distance stance mirrors walk_away(): stop at flee_distance measured
	// from the threat. The full flee instead runs to the map edge in that
	// direction.
	var/turf/flee_turf
	if(gate_on_distance)
		flee_turf = get_ranged_target_turf(threat, away_dir, max(1, round(flee_distance)))
	else
		flee_turf = get_edge_target_turf(pawn, away_dir)
	if(!flee_turf)
		return AI_BEHAVIOR_FAILED
	if(controller.ai_movement.take_blocked(controller))
		return AI_BEHAVIOR_FAILED
	if(controller.ai_movement.needs_repath(controller, flee_turf) && !controller.ai_movement.start_moving_towards(controller, flee_turf, max_distance))
		return AI_BEHAVIOR_FAILED

	if(non_blocking)
		// The flee path is seeded; report success so the selector re-evaluates
		// from its first child (a ranged mob's use_ability) on the next tick.
		// finish_action() keeps the walker alive across those successes.
		return AI_BEHAVIOR_SUCCEEDED

	// SSai_movement advances the flee; the leaf just keeps the path fresh.
	return AI_BEHAVIOR_DELAY

/datum/bt_node/ai_behavior/flee_target/finish_action(datum/ai_controller/controller, succeeded)
	if(controller?.ai_movement)
		// A non-blocking success only means "the flee path is seeded": keep the
		// walker stepping away until the safe distance is reached or the branch
		// is cancelled. Every other end stops it.
		if(!non_blocking || !succeeded || !controller.ai_movement.has_path(controller))
			controller.ai_movement.stop_moving_towards(controller)
	return ..()

/// Keep-distance stance for ranged mobs: backs off while the target is closer
/// than flee_distance and yields once the distance is restored. Subtype of
/// flee_target so it shares the pathing/stop logic.
/datum/bt_node/ai_behavior/flee_target/retreat
	gate_on_distance = TRUE
	// Legacy MoveToTarget() fired before walk_away, so the retreat must not
	// starve use_ability. Seed the keep-distance path and let the selector move
	// on; SSai_movement owns the stepping.
	non_blocking = TRUE

/// Backs away from the nearest instance of hazard_type in view. Fails when no
/// hazard is close enough, so a selector can fall through to combat/idle.
/datum/bt_node/ai_behavior/flee_hazard
	/// Typepath of the hazard to avoid (campfires for wendigos/wolves).
	var/hazard_type = null
	/// Keep at least this many tiles between the pawn and the hazard.
	var/flee_distance = 5
	/// Pathing budget while fleeing.
	var/max_distance = 10
	/// How far to look for a hazard.
	var/search_range = 7

/datum/bt_node/ai_behavior/flee_hazard/proc/find_nearest_hazard(datum/ai_controller/controller)
	var/mob/living/pawn = controller.pawn
	if(!pawn || QDELETED(pawn) || !hazard_type)
		return null
	var/atom/best = null
	for(var/atom/hazard in view(search_range, pawn))
		if(!istype(hazard, hazard_type))
			continue
		if(!best || get_dist(pawn, hazard) < get_dist(pawn, best))
			best = hazard
	return best

/datum/bt_node/ai_behavior/flee_hazard/setup(datum/ai_controller/controller)
	var/atom/hazard = find_nearest_hazard(controller)
	if(!hazard)
		return FALSE
	return get_dist(controller.pawn, hazard) < flee_distance

/datum/bt_node/ai_behavior/flee_hazard/perform(seconds_per_tick, datum/ai_controller/controller)
	var/mob/living/pawn = controller.pawn
	var/atom/hazard = find_nearest_hazard(controller)
	if(!pawn || QDELETED(pawn) || !hazard)
		return AI_BEHAVIOR_FAILED
	if(get_dist(pawn, hazard) >= flee_distance)
		if(controller.ai_movement)
			controller.ai_movement.stop_moving_towards(controller)
		return AI_BEHAVIOR_SUCCEEDED
	if(!controller.ai_movement)
		return AI_BEHAVIOR_FAILED
	var/away_dir = get_dir(hazard, pawn)
	if(!away_dir)
		return AI_BEHAVIOR_FAILED
	var/turf/flee_turf = get_edge_target_turf(pawn, away_dir)
	if(!flee_turf)
		return AI_BEHAVIOR_FAILED
	if(controller.ai_movement.take_blocked(controller))
		return AI_BEHAVIOR_FAILED
	if(controller.ai_movement.needs_repath(controller, flee_turf) && !controller.ai_movement.start_moving_towards(controller, flee_turf, max_distance))
		return AI_BEHAVIOR_FAILED
	// SSai_movement advances the flee; the leaf just keeps the path fresh.
	return AI_BEHAVIOR_DELAY

/datum/bt_node/ai_behavior/flee_hazard/finish_action(datum/ai_controller/controller, succeeded)
	if(controller?.ai_movement)
		controller.ai_movement.stop_moving_towards(controller)
	return ..()

/// Basic hostile tree with a hazard-avoidance branch in front of combat.
/proc/bt_hazard_hostile_tree(hazard_type)
	return list(
		BT_DESC_TYPE = /datum/bt_node/composite/selector,
		BT_DESC_CHILDREN = list(
			list(
				BT_DESC_TYPE = /datum/bt_node/ai_behavior/flee_hazard,
				hazard_type = hazard_type,
			),
			bt_basic_hostile_tree(),
		),
	)

/// Says one of the provided lines (or the pawn's speak list) on a cooldown.
/// Note: simple animals that keep legacy speech (handle_automated_speech) should
/// pass an explicit lines list to avoid double-speaking from pawn.speak.
/datum/bt_node/ai_behavior/speak_line
	var/list/lines = null
	/// Percent chance to say something on a perform tick.
	var/speak_chance = 100
	/// Cooldown between speak attempts.
	var/cooldown = 5 SECONDS

/datum/bt_node/ai_behavior/speak_line/get_cooldown(datum/ai_controller/controller)
	return cooldown

/datum/bt_node/ai_behavior/speak_line/perform(seconds_per_tick, datum/ai_controller/controller)
	var/mob/living/pawn = controller.pawn
	if(!pawn || QDELETED(pawn))
		return AI_BEHAVIOR_FAILED

	if(prob(speak_chance))
		var/list/choices = lines
		if(!choices || !length(choices))
			if(istype(pawn, /mob/living/simple_animal))
				var/mob/living/simple_animal/animal = pawn
				choices = animal.speak
		if(choices && length(choices))
			pawn.say(pick(choices))

	return AI_BEHAVIOR_DELAY

/// Triggers an /datum/ai_ability when the blackboard target is within range and
/// the ability is ready. On a cooldown or out of range it fails so a selector can
/// fall through to the next branch (usually movement or melee).
/datum/bt_node/ai_behavior/use_ability
	var/target_key = BB_TARGET
	var/ability_type = null
	/// Lazily built instance of ability_type.
	var/datum/ai_ability/ability = null
	/// Ability only fires while the target is at least this many tiles away.
	var/min_distance = 2
	/// ...and at most this many tiles away.
	var/max_distance = 7

/datum/bt_node/ai_behavior/use_ability/Destroy()
	QDEL_NULL(ability)
	return ..()

/datum/bt_node/ai_behavior/use_ability/proc/get_ability()
	if(isnull(ability) || ability.type != ability_type)
		QDEL_NULL(ability)
		if(ispath(ability_type, /datum/ai_ability))
			ability = new ability_type
	return ability

/datum/bt_node/ai_behavior/use_ability/setup(datum/ai_controller/controller)
	var/atom/target = controller.blackboard[target_key]
	var/mob/living/pawn = controller.pawn
	if(!target || QDELETED(target) || !pawn || QDELETED(pawn))
		return FALSE
	if(!ispath(ability_type, /datum/ai_ability))
		return FALSE

	var/distance = get_dist(pawn, target)
	if(distance < min_distance || distance > max_distance)
		return FALSE

	var/datum/ai_ability/ready_ability = get_ability()
	return ready_ability ? ready_ability.can_use(controller) : FALSE

/datum/bt_node/ai_behavior/use_ability/perform(seconds_per_tick, datum/ai_controller/controller)
	var/atom/target = controller.blackboard[target_key]
	if(!target || QDELETED(target) || isnull(ability))
		return AI_BEHAVIOR_FAILED

	var/result = ability.perform(controller, target)
	if(result & AI_BEHAVIOR_SUCCEEDED)
		ability.start_cooldown(controller)
	return result

/// Breaks obstacles in the pawn's way through the legacy DestroySurroundings().
/// Only useful for hostile mobs; other pawns fail the branch.
/datum/bt_node/ai_behavior/smash_surroundings
	/// Cooldown between smashing attempts so a blocked pawn does not spam attacks.
	var/cooldown = 2 SECONDS
	/// world.time before which the leaf reports failure instead of smashing.
	var/next_smash_time = 0

/datum/bt_node/ai_behavior/smash_surroundings/perform(seconds_per_tick, datum/ai_controller/controller)
	var/mob/living/simple_animal/hostile/hostile = controller.pawn
	if(!istype(hostile) || QDELETED(hostile))
		return AI_BEHAVIOR_FAILED
	// Fail (instead of returning DELAY) so the selector keeps re-evaluating the
	// higher-priority branches while the smash is on cooldown.
	if(world.time < next_smash_time)
		return AI_BEHAVIOR_FAILED
	// Legacy MoveToTarget() went straight for the container a target hid in:
	// FindHidden() + `UnarmedAttack(A, Adjacent(A))` once the closet/disposal/
	// sleeper was adjacent (hostile.dm:309-314). DestroySurroundings() only
	// iterates the neighbouring tiles, so attack the container explicitly first.
	var/atom/target = controller.blackboard[BB_TARGET]
	if(target && !isturf(target.loc))
		var/atom/container = hostile.ai_chase_anchor(target)
		if(container && container != target && container.Adjacent(hostile))
			next_smash_time = world.time + cooldown
			hostile.UnarmedAttack(container, hostile.Adjacent(container))
			return AI_BEHAVIOR_SUCCEEDED
	next_smash_time = world.time + cooldown
	hostile.DestroySurroundings()
	return AI_BEHAVIOR_SUCCEEDED

/// Idles for wait_time, then succeeds. Useful as the last branch of a tree so an
/// idle pawn stops re-running target acquisition every controller tick.
/datum/bt_node/ai_behavior/wait
	var/wait_time = 2 SECONDS
	/// world.time when the wait is over; set on setup().
	var/end_time = 0

/datum/bt_node/ai_behavior/wait/setup(datum/ai_controller/controller)
	end_time = world.time + max(0, wait_time)
	return TRUE

/datum/bt_node/ai_behavior/wait/perform(seconds_per_tick, datum/ai_controller/controller)
	if(world.time >= end_time)
		return AI_BEHAVIOR_SUCCEEDED
	return AI_BEHAVIOR_DELAY

/// No-op leaf that succeeds immediately. Used as the non-blocking rest of the
/// hostile idle tree so a selector re-checks combat every tick.
/datum/bt_node/ai_behavior/idle

/datum/bt_node/ai_behavior/idle/perform(seconds_per_tick, datum/ai_controller/controller)
	return AI_BEHAVIOR_SUCCEEDED

/// Succeeds only for a hostile pawn with a non-zero retreat_distance. Gates the
/// melee keep-distance branch so mobs without the var skip it without scanning.
/datum/bt_node/ai_behavior/require_retreat_distance
/datum/bt_node/ai_behavior/require_retreat_distance/perform(seconds_per_tick, datum/ai_controller/controller)
	var/mob/living/simple_animal/hostile/hostile_pawn = controller.pawn
	if(!istype(hostile_pawn) || !hostile_pawn.retreat_distance)
		return AI_BEHAVIOR_FAILED
	return AI_BEHAVIOR_SUCCEEDED

/// Runs to the blackboard target and consumes/interacts with it through the
/// legacy attack_animal hook (food, cables, ...). Begs when the target is held
/// by a human. Override ai_beg_for_food() for a mob-specific line.
/datum/bt_node/ai_behavior/fetch_food
	var/target_key = BB_TARGET
	/// Percent chance to beg when the food is held by a human.
	var/beg_chance = 20

/datum/bt_node/ai_behavior/fetch_food/setup(datum/ai_controller/controller)
	var/atom/target = controller.blackboard[target_key]
	var/mob/living/pawn = controller.pawn
	if(!target || QDELETED(target) || !pawn || QDELETED(pawn))
		return FALSE
	return pawn.stat == CONSCIOUS && !pawn.locked_to && get_dist(pawn, target) <= 1

/datum/bt_node/ai_behavior/fetch_food/perform(seconds_per_tick, datum/ai_controller/controller)
	var/atom/target = controller.blackboard[target_key]
	var/mob/living/pawn = controller.pawn
	if(!target || QDELETED(target) || !pawn || QDELETED(pawn) || get_dist(pawn, target) > 1)
		return AI_BEHAVIOR_FAILED
	if(isturf(target.loc))
		target.attack_animal(pawn)
	else if(ishuman(target.loc) && prob(beg_chance))
		pawn.ai_beg_for_food(target, target.loc)
	controller.clear_blackboard_key(target_key)
	return AI_BEHAVIOR_SUCCEEDED

/// Writes a value to the blackboard. Fails without a key.
/datum/bt_node/ai_behavior/set_blackboard_key
	var/key = null
	var/value = null

/datum/bt_node/ai_behavior/set_blackboard_key/perform(seconds_per_tick, datum/ai_controller/controller)
	if(isnull(key))
		return AI_BEHAVIOR_FAILED
	controller.set_blackboard_key(key, value)
	return AI_BEHAVIOR_SUCCEEDED

/// Removes a blackboard key. Fails without a key.
/datum/bt_node/ai_behavior/clear_blackboard_key
	var/key = null

/datum/bt_node/ai_behavior/clear_blackboard_key/perform(seconds_per_tick, datum/ai_controller/controller)
	if(isnull(key))
		return AI_BEHAVIOR_FAILED
	controller.clear_blackboard_key(key)
	return AI_BEHAVIOR_SUCCEEDED

/// Takes one random step, or fails so an idle sibling branch (wait) can run.
/// A manual cooldown keeps a selector from re-triggering it every tick.
/datum/bt_node/ai_behavior/wander
	/// Percent chance to take a step when off cooldown.
	var/move_chance = 50
	/// Cooldown between step attempts.
	var/cooldown = 5 SECONDS
	/// world.time before which this leaf reports failure.
	var/next_move_time = 0

/datum/bt_node/ai_behavior/wander/perform(seconds_per_tick, datum/ai_controller/controller)
	var/mob/living/pawn = controller.pawn
	if(!pawn || QDELETED(pawn))
		return AI_BEHAVIOR_FAILED
	if(pawn.stat != CONSCIOUS || pawn.locked_to)
		return AI_BEHAVIOR_FAILED
	// Legacy Life() wander required a turf, canmove, no anchor, and an
	// invulnerability-free pawn; a pulled animal stayed put when its
	// stop_automated_movement_when_pulled flag was set.
	if(!pawn.canmove || !isturf(pawn.loc) || pawn.anchored || (pawn.flags & INVULNERABLE))
		return AI_BEHAVIOR_FAILED
	if(istype(pawn, /mob/living/simple_animal))
		var/mob/living/simple_animal/checked_animal = pawn
		if(checked_animal.stop_automated_movement_when_pulled && checked_animal.pulledby)
			return AI_BEHAVIOR_FAILED
	// A mob can pause its idle wander without taking the controller offline
	// (the saint corgi does this while rescuing a victim).
	if(pawn.ai_wander_paused)
		return AI_BEHAVIOR_FAILED
	// Legacy freeze flag: feeding, cocooning and other special movement set
	// stop_automated_movement while they own the pawn's position. Migrated mobs
	// also set it permanently to switch the legacy Life() wander off; when
	// `wander` is already 0 the tree is the only mover, so the flag must not
	// freeze it too.
	if(istype(pawn, /mob/living/simple_animal))
		var/mob/living/simple_animal/paused_animal = pawn
		if(paused_animal.stop_automated_movement && paused_animal.wander)
			return AI_BEHAVIOR_FAILED
		// Migrated hostiles that still have legacy wander enabled keep the base
		// Life() wander: moving from both systems made idle mobs twitch twice.
		if(istype(paused_animal, /mob/living/simple_animal/hostile) && paused_animal.wander)
			return AI_BEHAVIOR_FAILED
	if(world.time < next_move_time)
		return AI_BEHAVIOR_FAILED

	next_move_time = world.time + cooldown
	if(!prob(move_chance))
		return AI_BEHAVIOR_FAILED

	var/turf/destination = get_step(pawn, pick(alldirs))
	if(!destination)
		return AI_BEHAVIOR_FAILED
	// Route through wander_move() so mob overrides (cricket chirps, roach
	// animation, snail trails) keep their flavor.
	if(istype(pawn, /mob/living/simple_animal))
		var/mob/living/simple_animal/animal = pawn
		animal.wander_move(destination)
	else
		pawn.Move(destination)
	return AI_BEHAVIOR_SUCCEEDED

/// Moves to the blackboard target and lets the pawn kill it through
/// ai_hunt_kill(). Unlike attack_target this works for non-hostile pawns and
/// respects a custom kill hook (the cat's splat).
/datum/bt_node/ai_behavior/hunt_target
	var/target_key = BB_TARGET
	var/max_distance = 10

/datum/bt_node/ai_behavior/hunt_target/setup(datum/ai_controller/controller)
	var/atom/target = controller.blackboard[target_key]
	var/mob/living/pawn = controller.pawn
	if(!target || QDELETED(target) || !pawn || QDELETED(pawn) || !controller.ai_movement)
		return FALSE
	// Held, restrained or unconscious pawns do not hunt.
	if(pawn.stat || pawn.locked_to)
		return FALSE
	return get_dist(pawn, target) <= max_distance

/datum/bt_node/ai_behavior/hunt_target/perform(seconds_per_tick, datum/ai_controller/controller)
	var/atom/target = controller.blackboard[target_key]
	var/mob/living/pawn = controller.pawn
	if(!target || QDELETED(target) || !pawn || QDELETED(pawn))
		return AI_BEHAVIOR_FAILED

	if(get_dist(pawn, target) <= 1)
		pawn.ai_hunt_kill(target)
		if(controller.ai_movement)
			controller.ai_movement.stop_moving_towards(controller)
		return AI_BEHAVIOR_SUCCEEDED

	if(!controller.ai_movement)
		return AI_BEHAVIOR_FAILED
	if(controller.ai_movement.take_blocked(controller))
		return AI_BEHAVIOR_FAILED
	if(controller.ai_movement.needs_repath(controller, target) && !controller.ai_movement.start_moving_towards(controller, target, max_distance))
		return AI_BEHAVIOR_FAILED
	// SSai_movement steps the pawn; the hunt leaf only keeps the path fresh.
	return AI_BEHAVIOR_DELAY

/datum/bt_node/ai_behavior/hunt_target/finish_action(datum/ai_controller/controller, succeeded)
	if(controller?.ai_movement)
		controller.ai_movement.stop_moving_towards(controller)
	return ..()

/// Follows the pawn's leader (ai_get_follow_target()) to within follow_distance,
/// then yields so the idle branch can run. Pets use this to trail their master.
/datum/bt_node/ai_behavior/follow_leader
	/// Stop chasing once the leader is this close (tiles).
	var/follow_distance = 2
	/// Give up and idle if the leader is farther than this (tiles).
	var/max_distance = 12

/datum/bt_node/ai_behavior/follow_leader/setup(datum/ai_controller/controller)
	var/mob/living/pawn = controller.pawn
	if(!pawn || QDELETED(pawn) || !controller.ai_movement)
		return FALSE
	var/atom/leader = pawn.ai_get_follow_target()
	if(!leader || QDELETED(leader) || leader.z != pawn.z)
		return FALSE
	var/distance = get_dist(pawn, leader)
	return distance > follow_distance && distance <= max_distance

/datum/bt_node/ai_behavior/follow_leader/perform(seconds_per_tick, datum/ai_controller/controller)
	var/mob/living/pawn = controller.pawn
	if(!pawn || QDELETED(pawn))
		return AI_BEHAVIOR_FAILED
	var/atom/leader = pawn.ai_get_follow_target()
	if(!leader || QDELETED(leader) || leader.z != pawn.z)
		return AI_BEHAVIOR_FAILED

	if(get_dist(pawn, leader) <= follow_distance)
		if(controller.ai_movement)
			controller.ai_movement.stop_moving_towards(controller)
		return AI_BEHAVIOR_SUCCEEDED

	if(!controller.ai_movement)
		return AI_BEHAVIOR_FAILED
	if(controller.ai_movement.take_blocked(controller))
		return AI_BEHAVIOR_FAILED
	if(controller.ai_movement.needs_repath(controller, leader) && !controller.ai_movement.start_moving_towards(controller, leader, max_distance))
		return AI_BEHAVIOR_FAILED
	// SSai_movement steps the pawn; the leaf only keeps the path fresh.
	return AI_BEHAVIOR_DELAY

/datum/bt_node/ai_behavior/follow_leader/finish_action(datum/ai_controller/controller, succeeded)
	if(controller?.ai_movement)
		controller.ai_movement.stop_moving_towards(controller)
	return ..()

/// Runs the pawn's idle work (web spinning, egg laying, ...) in a background
/// action so do_after() cannot stall the controller tick.
/datum/bt_node/ai_behavior/idle_work
	/// Cooldown between idle work attempts.
	var/cooldown = 5 SECONDS
	/// world.time before which the leaf reports failure.
	var/next_work_time = 0

/datum/bt_node/ai_behavior/idle_work/setup(datum/ai_controller/controller)
	var/mob/living/pawn = controller.pawn
	if(!pawn || QDELETED(pawn))
		return FALSE
	return world.time >= next_work_time

/datum/bt_node/ai_behavior/idle_work/perform(seconds_per_tick, datum/ai_controller/controller)
	next_work_time = world.time + cooldown
	return AI_BEHAVIOR_ASYNC

/datum/bt_node/ai_behavior/idle_work/async_perform(seconds_per_tick, datum/ai_controller/controller)
	var/mob/living/pawn = controller.pawn
	if(!pawn || QDELETED(pawn))
		return AI_BEHAVIOR_FAILED
	pawn.ai_idle_work()
	return AI_BEHAVIOR_SUCCEEDED
