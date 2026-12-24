// Only the finder searches for targets; combat actions read the target it stored.

// The layout comes from tgstation's simple_hostile_combat.bt.json.

/proc/bt_target_finder(target_source_type = /datum/target_source/enemies, search_range = 0, list/target_source_config = null)
	var/list/finder = list(
		BT_DESC_TYPE = /datum/bt_node/ai_behavior/acquire_target,
		target_source_type = target_source_type,
	)
	if(search_range)
		finder["search_range"] = search_range
	if(target_source_config)
		finder["target_source_config"] = target_source_config
	return finder

/proc/bt_target_finders(list/finders, preempt = FALSE)
	var/rank = 0
	for(var/list/finder in finders)
		finder["finder_rank"] = ++rank
		if(preempt)
			finder["preempt_lower"] = TRUE
	return list(
		BT_DESC_TYPE = /datum/bt_node/composite/selector,
		BT_DESC_CHILDREN = finders,
	)

/// Searches are staggered so mobs don't all look for targets at once.
/proc/bt_with_target_finder(list/primary_children, list/finder, rate = BT_FIND_TARGET_RATE)
	// The sources roll their per-search chances over the time since the last
	// search, which is at most one finder interval.
	bt_set_finder_interval(finder, rate)
	return list(
		BT_DESC_TYPE = /datum/bt_node/composite/parallel,
		failure_policy = BT_PARALLEL_FAILURE_CHILD_ONE,
		success_policy = BT_PARALLEL_SUCCESS_CHILD_ONE,
		repeat_secondary = TRUE,
		repeat_secondary_delay = rate,
		stagger_secondary = TRUE,
		object_search_rate = TRUE,
		finish_on_primary = TRUE,
		BT_DESC_CHILDREN = list(
			list(
				BT_DESC_TYPE = /datum/bt_node/composite/selector,
				BT_DESC_CHILDREN = primary_children,
			),
			finder,
		),
	)

/// Writes the finder interval into every acquire_target descriptor under `desc`.
/proc/bt_set_finder_interval(list/desc, rate)
	if(!islist(desc))
		return
	if(ispath(desc[BT_DESC_TYPE], /datum/bt_node/ai_behavior/acquire_target))
		desc["search_interval"] = rate
	var/list/children = desc[BT_DESC_CHILDREN]
	for(var/list/child in children)
		bt_set_finder_interval(child, rate)

/// Runs `child` only while a valid target is stored (see
/// /datum/bt_node/decorator/bb_key_exists/valid_target). `source_type` limits it
/// to targets found by the finder with that target source.
/proc/bt_target_gate(list/child, source_type = null)
	var/list/gate = list(
		BT_DESC_TYPE = /datum/bt_node/decorator/bb_key_exists/valid_target,
		BT_DESC_CHILDREN = list(child),
	)
	if(source_type)
		gate["source_type"] = source_type
	return gate

/proc/bt_melee_combat_selector(attack_leaf_type = /datum/bt_node/ai_behavior/attack_target, move_leaf_type = /datum/bt_node/ai_behavior/move_to_target)
	return list(
		BT_DESC_TYPE = /datum/bt_node/composite/selector,
		BT_DESC_CHILDREN = list(
			list(
				BT_DESC_TYPE = /datum/bt_node/composite/sequence,
				BT_DESC_CHILDREN = list(
					list(BT_DESC_TYPE = /datum/bt_node/ai_behavior/require_retreat_distance),
					list(
						BT_DESC_TYPE = /datum/bt_node/composite/selector,
						BT_DESC_CHILDREN = list(
							list(BT_DESC_TYPE = attack_leaf_type),
							list(BT_DESC_TYPE = /datum/bt_node/ai_behavior/idle),
						),
					),
					// walk_away() stalled when the mob could back off no
					// further; it never fell through to the chase below.
					list(
						BT_DESC_TYPE = /datum/bt_node/composite/selector,
						BT_DESC_CHILDREN = list(
							list(
								BT_DESC_TYPE = /datum/bt_node/ai_behavior/flee_target/retreat,
								use_pawn_retreat_distance = TRUE,
							),
							list(BT_DESC_TYPE = /datum/bt_node/ai_behavior/idle),
						),
					),
				),
			),
			list(BT_DESC_TYPE = attack_leaf_type),
			list(
				BT_DESC_TYPE = /datum/bt_node/composite/sequence,
				BT_DESC_CHILDREN = list(
					list(BT_DESC_TYPE = move_leaf_type),
					list(BT_DESC_TYPE = attack_leaf_type),
				),
			),
			list(BT_DESC_TYPE = /datum/bt_node/ai_behavior/smash_surroundings),
		),
	)

/proc/bt_hostile_combat_branch(attack_leaf_type = /datum/bt_node/ai_behavior/attack_target)
	return bt_target_gate(bt_melee_combat_selector(attack_leaf_type))

/// Default actions must not return BT_RUNNING, or the selector never checks for a shot.
/proc/bt_ranged_combat_selector(ability_type = /datum/ai_ability/ranged_attack, min_distance = 2, max_distance = 0, retreat_distance = 0, attack_leaf_type = /datum/bt_node/ai_behavior/attack_target)
	return list(
		BT_DESC_TYPE = /datum/bt_node/composite/selector,
		BT_DESC_CHILDREN = list(
			list(
				BT_DESC_TYPE = /datum/bt_node/composite/sequence,
				BT_DESC_CHILDREN = list(
					list(BT_DESC_TYPE = attack_leaf_type),
					list(
						BT_DESC_TYPE = /datum/bt_node/composite/selector,
						BT_DESC_CHILDREN = list(
							list(
								BT_DESC_TYPE = /datum/bt_node/ai_behavior/flee_target/retreat,
								flee_distance = retreat_distance,
								use_pawn_retreat_distance = TRUE,
							),
							list(BT_DESC_TYPE = /datum/bt_node/ai_behavior/always_succeed),
						),
					),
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
			// Without a retreat distance (a goliath), the mob must keep closing in while the weapon recharges.
			list(
				BT_DESC_TYPE = /datum/bt_node/ai_behavior/move_to_target,
				non_blocking = TRUE,
			),
			// The walk failed (a blocked step, no route): smash, on its own 2 s
			// cooldown; the walk is retried on the next pass.
			list(BT_DESC_TYPE = /datum/bt_node/ai_behavior/smash_surroundings),
		),
	)

/// Succeeds and does nothing: lets a sequence carry on past an optional step.
/datum/bt_node/ai_behavior/always_succeed
/datum/bt_node/ai_behavior/always_succeed/perform(seconds_per_tick, datum/ai_controller/controller)
	return AI_BEHAVIOR_SUCCEEDED

/proc/bt_ranged_combat_branch(ability_type = /datum/ai_ability/ranged_attack, min_distance = 2, max_distance = 0, retreat_distance = 0, attack_leaf_type = /datum/bt_node/ai_behavior/attack_target)
	return bt_target_gate(bt_ranged_combat_selector(ability_type, min_distance, max_distance, retreat_distance, attack_leaf_type))

/// Fails while there is no target, so a pawn without one wanders (wander root).
/proc/bt_hostile_combat_tree(target_source_type = /datum/target_source/enemies, attack_leaf_type = /datum/bt_node/ai_behavior/attack_target)
	return bt_with_target_finder(
		list(bt_hostile_combat_branch(attack_leaf_type)),
		bt_target_finder(target_source_type),
	)

/// Idle layer: rest without holding the tree. The random wandering of an idle
/// pawn is the wander leaf set_ai_tree() installs as the controller's second
/// root, which runs whenever this tree is not RUNNING; nothing here may block
/// it, or a pet would stop wandering (or change its rhythm) while it rests.
/proc/bt_idle_tree()
	return list(BT_DESC_TYPE = /datum/bt_node/ai_behavior/idle)

/// Hostile tree with an idle layer: fight when there is a target, otherwise
/// rest (and wander through the controller's wander root). The rest leaf does
/// not hold the selector, so a provoked mob reacts on the next pass.
/proc/bt_idle_hostile_tree(target_source_type = /datum/target_source/enemies)
	return bt_with_target_finder(
		list(bt_hostile_combat_branch(), bt_idle_tree()),
		bt_target_finder(target_source_type),
	)

/proc/bt_hunting_idle_tree(prey_type, rate = BT_FIND_TARGET_RATE, search_range = BT_HUNT_SEARCH_RANGE)
	return bt_with_target_finder(
		list(
			bt_target_gate(list(BT_DESC_TYPE = /datum/bt_node/ai_behavior/hunt_target)),
			bt_idle_tree(),
		),
		bt_target_finder(/datum/target_source/prey, search_range, list("prey_type" = prey_type)),
		rate,
	)

/// Hostile tree with an idle-work branch: fight first, then run the pawn's
/// ai_idle_work() (evolving, burrowing, nest dragging, egg laying), then
/// wander/rest. The work leaf is async and has its own cooldown. Ranged pawns
/// keep their keep-distance combat branch.
/proc/bt_idle_hostile_work_tree(target_source_type = /datum/target_source/enemies, work_cooldown = 2 SECONDS, ranged = FALSE, retreat_distance = 0)
	var/list/combat_branch
	if(ranged)
		combat_branch = bt_ranged_combat_branch(retreat_distance = retreat_distance)
	else
		combat_branch = bt_hostile_combat_branch()
	return bt_with_target_finder(
		list(
			combat_branch,
			list(
				BT_DESC_TYPE = /datum/bt_node/ai_behavior/idle_work,
				cooldown = work_cooldown,
			),
			bt_idle_tree(),
		),
		bt_target_finder(target_source_type),
	)

/// Follows the pawn's leader when it wanders off, otherwise rests (and wanders
/// through the controller's wander root).
/proc/bt_following_idle_tree()
	return list(
		BT_DESC_TYPE = /datum/bt_node/composite/selector,
		BT_DESC_CHILDREN = list(
			list(BT_DESC_TYPE = /datum/bt_node/ai_behavior/follow_leader),
			bt_idle_tree(),
		),
	)

/// Kept as a named entry point so call sites do not depend on the composition details.
/proc/bt_basic_hostile_tree()
	return bt_hostile_combat_tree()

/proc/bt_companion_hostile_tree(target_source_type = /datum/target_source/enemies)
	return bt_with_target_finder(
		list(
			bt_target_gate(list(BT_DESC_TYPE = /datum/bt_node/ai_behavior/attack_target)),
			list(BT_DESC_TYPE = /datum/bt_node/ai_behavior/follow_leader, follow_distance = 2, max_distance = 40),
		),
		bt_target_finder(target_source_type),
	)

/// The decorator self-aborts (polling observer) once health recovers, so combat resumes.
/proc/bt_fleeing_hostile_tree(flee_below_health = 0.3, flee_distance = 5)
	return bt_with_target_finder(
		list(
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
			bt_hostile_combat_branch(),
		),
		bt_target_finder(),
	)

/proc/bt_ranged_hostile_tree(target_source_type = /datum/target_source/enemies, ability_type = /datum/ai_ability/ranged_attack, min_distance = 2, max_distance = 0, retreat_distance = 0)
	return bt_with_target_finder(
		list(bt_ranged_combat_branch(ability_type, min_distance, max_distance, retreat_distance)),
		bt_target_finder(target_source_type),
	)

/// The tree's target finder: searches for a target and stores it in the
/// blackboard. The pawn's ai_target_acquired()/ai_target_lost() hooks are called
/// on changes so mobs can react (emotes, sounds) without replacing this leaf.
/// The candidate list and priority come from target_source_type.
///
/// The tree schedules searches. Combat and pursuit check whether to keep the
/// target and can reuse a recent result.
/datum/bt_node/ai_behavior/acquire_target
	var/target_key = BB_TARGET
	/// Zero uses the pawn's vision range for hostiles, else the default search radius.
	var/search_range = 0
	var/target_source_type = /datum/target_source/enemies
	var/list/target_source_config = null
	var/datum/target_source/target_source = null
	/// How often this finder runs (deciseconds), set by bt_with_target_finder().
	/// Caps the elapsed time a source rolls its chances over (poll_elapsed()).
	var/search_interval = BT_FIND_TARGET_RATE
	/// Position in a bt_target_finders() slot (1 = tried first); 0 outside one.
	var/finder_rank = 0
	var/preempt_lower = FALSE

/datum/bt_node/ai_behavior/acquire_target/Destroy()
	QDEL_NULL(target_source)
	return ..()

/datum/bt_node/ai_behavior/acquire_target/proc/get_target_source()
	if(isnull(target_source) || target_source.type != target_source_type)
		QDEL_NULL(target_source)
		if(ispath(target_source_type, /datum/target_source))
			target_source = new target_source_type
			target_source.poll_cap = search_interval
			if(target_source_config)
				target_source.configure(target_source_config)
	return target_source

/// Read at search time because vision_range changes when combat starts or ends.
/datum/bt_node/ai_behavior/acquire_target/proc/get_search_range(mob/living/pawn)
	if(search_range > 0)
		return search_range
	if(istype(pawn, /mob/living/simple_animal/hostile))
		var/mob/living/simple_animal/hostile/hostile_pawn = pawn
		return hostile_pawn.vision_range
	return BT_DEFAULT_SEARCH_RANGE

/datum/bt_node/ai_behavior/acquire_target/proc/is_still_valid(datum/ai_controller/controller, atom/existing)
	if(!existing || QDELETED(existing))
		return FALSE
	// Let the target source decide whether a corpse qualifies. A hungry wolf can
	// keep eating after its prey dies.
	var/datum/target_source/source = get_target_source()
	if(!source)
		return TRUE
	var/range = get_search_range(controller.pawn)
	// Check reach separately so a breakable hiding place need not end a chase.
	if(!source.is_reachable_target(controller, controller.pawn, existing, range))
		return FALSE
	return source.is_valid_target(controller, controller.pawn, existing)

/datum/bt_node/ai_behavior/acquire_target/proc/drop_target(datum/ai_controller/controller, atom/existing)
	var/mob/living/pawn = controller.pawn
	controller.blackboard.Remove(target_key)
	controller.target_acquirer = null
	controller.validated_target = null
	if(!pawn || QDELETED(pawn))
		return
	pawn.ai_target_lost(existing)
	if(controller.ai_movement)
		controller.ai_movement.stop_moving_towards(controller)
	if(istype(pawn, /mob/living/simple_animal/hostile))
		var/mob/living/simple_animal/hostile/hostile_pawn = pawn
		hostile_pawn.target = null
		hostile_pawn.LoseAggro()
		hostile_pawn.ai_search_objects_suspended = FALSE

/datum/bt_node/ai_behavior/acquire_target/perform(seconds_per_tick, datum/ai_controller/controller)
	return acquire(controller, FALSE)

/datum/bt_node/ai_behavior/acquire_target/proc/acquire(datum/ai_controller/controller, revalidate = FALSE)
	var/mob/living/pawn = controller.pawn
	if(!pawn || QDELETED(pawn) || controller.ai_status == AI_STATUS_OFF)
		return AI_BEHAVIOR_FAILED

	var/datum/target_source/source = get_target_source()
	if(!source)
		return AI_BEHAVIOR_FAILED

	var/atom/existing = controller.blackboard[target_key]
	if(existing)
		var/datum/bt_node/ai_behavior/acquire_target/validator = controller.get_target_validator(target_key)
		if(!QDELETED(existing) && (!revalidate || controller.is_target_still_valid(existing, target_key)))
			if(!outranks(validator))
				return AI_BEHAVIOR_SUCCEEDED
			// A lower-priority finder of this slot holds the target (the hog's
			// food): keep looking for our own kind, and take over if we find one.
			var/atom/better = source.pick_target(controller, pawn, source.find_targets(controller, pawn, get_search_range(pawn)))
			if(!better || better == existing)
				return AI_BEHAVIOR_FAILED
			validator.drop_target(controller, existing)
			return store_target(controller, pawn, better)
		if(!validator)
			validator = src
		validator.drop_target(controller, existing)

	var/atom/picked = source.pick_target(controller, pawn, source.find_targets(controller, pawn, get_search_range(pawn)))
	var/mob/living/simple_animal/hostile/spent = pawn
	if(picked && istype(spent) && spent.ai_interest_spent(picked))
		picked = null
	if(!picked)
		controller.blackboard.Remove(target_key)
		controller.target_acquirer = null
		// Stop movement only if this search dropped a target, or it could interrupt an escort
		// following its master.
		if(existing && controller.ai_movement)
			controller.ai_movement.stop_moving_towards(controller)
		if(istype(pawn, /mob/living/simple_animal/hostile))
			var/mob/living/simple_animal/hostile/hostile_pawn = pawn
			hostile_pawn.target = null
			if(hostile_pawn.ai_search_objects_suspended)
				hostile_pawn.search_objects = initial(hostile_pawn.search_objects)
				hostile_pawn.ai_search_objects_suspended = FALSE
		return AI_BEHAVIOR_FAILED

	return store_target(controller, pawn, picked)

/// TRUE when this finder takes precedence over `other`, the finder that stored
/// the current target: both share a bt_target_finders() slot built with
/// preempt = TRUE and this one comes first.
/datum/bt_node/ai_behavior/acquire_target/proc/outranks(datum/bt_node/ai_behavior/acquire_target/other)
	if(!preempt_lower || !other || other == src || QDELETED(other))
		return FALSE
	return other.target_key == target_key && other.finder_rank > finder_rank

/// Stores a newly found target and runs the acquisition hooks.
/datum/bt_node/ai_behavior/acquire_target/proc/store_target(datum/ai_controller/controller, mob/living/pawn, atom/picked)
	controller.blackboard[target_key] = picked
	controller.target_acquirer = src
	// The source has just checked it (CanAttack() and friends): validated.
	controller.validated_target = picked
	controller.validated_at = world.time
	pawn.ai_target_acquired(picked)
	if(istype(pawn, /mob/living/simple_animal/hostile))
		var/mob/living/simple_animal/hostile/hostile_pawn = pawn
		hostile_pawn.target = picked
		hostile_pawn.Aggro()
	return AI_BEHAVIOR_SUCCEEDED

/datum/bt_node/ai_behavior/move_to_target
	var/target_key = BB_TARGET
	var/max_distance = 30
	/// 0 reads ai_get_chase_timeout().
	var/max_chase_seconds = 0
	/// Reports success once the route is ready so higher priority actions can run.
	var/non_blocking = FALSE
	var/atom/chase_target = null
	var/chase_started = 0
	/// Reuses the check for two seconds because each space check can make the mob slip.
	var/space_ok = TRUE
	var/next_space_check = 0

/datum/bt_node/ai_behavior/move_to_target/setup(datum/ai_controller/controller)
	var/atom/target = controller.blackboard[target_key]
	var/mob/living/pawn = controller.pawn
	if(!target || QDELETED(target) || !pawn || QDELETED(pawn) || !controller.ai_movement)
		return FALSE
	if(pawn.stat != CONSCIOUS || pawn.locked_to)
		return FALSE
	if(!pawn.canmove || !isturf(pawn.loc))
		return FALSE
	if(istype(pawn, /mob/living/simple_animal))
		var/mob/living/simple_animal/animal = pawn
		if(world.time + AI_PASS_SLACK >= next_space_check)
			next_space_check = world.time + AI_ACTION_INTERVAL
			space_ok = animal.space_check()
		if(!space_ok)
			return FALSE
	if(target != chase_target)
		chase_target = target
		chase_started = world.time
	var/timeout = max_chase_seconds || pawn.ai_get_chase_timeout()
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

	// A continuing chase skips the initial combat check, so check here whether the
	// target is still worth pursuing.
	if(!controller.is_target_still_valid_paced(target, target_key))
		var/datum/bt_node/ai_behavior/acquire_target/validator = controller.get_target_validator(target_key)
		if(validator)
			validator.drop_target(controller, target)
		else
			controller.clear_blackboard_key(target_key)
		chase_target = null
		return AI_BEHAVIOR_FAILED

	var/timeout = max_chase_seconds || pawn.ai_get_chase_timeout()
	if(timeout && target == chase_target && world.time - chase_started >= timeout)
		controller.clear_blackboard_key(target_key)
		chase_target = null
		return AI_BEHAVIOR_FAILED

	var/stop_distance = 1
	var/atom/anchor = target
	if(istype(pawn, /mob/living/simple_animal/hostile))
		var/mob/living/simple_animal/hostile/hostile_pawn = pawn
		anchor = hostile_pawn.ai_chase_anchor(target)
		if(hostile_pawn.ranged_mode() && hostile_pawn.minimum_distance > stop_distance)
			stop_distance = hostile_pawn.minimum_distance
	// A snack in someone's hand is reached through its holder: an item that is
	// not on a turf is never Adjacent() to anything but what holds it, so the
	// walk could not arrive and fetch_food (the begging) never ran.
	if(isitem(anchor) && isliving(anchor.loc))
		anchor = anchor.loc
	// A melee chase arrives when the target is really Adjacent(): at distance 1
	// behind a thin window or a wall corner it keeps walking round, or fails.
	if(get_dist(pawn, anchor) <= stop_distance && (stop_distance > 1 || anchor.Adjacent(pawn)))
		if(controller.ai_movement)
			controller.ai_movement.stop_moving_towards(controller)
		// Legacy lost interest in a target it only stood and watched from its chosen distance.
		var/mob/living/simple_animal/hostile/holder = pawn
		if(stop_distance > 1 && !anchor.Adjacent(pawn) && holder.ai_lose_interest(anchor, TRUE))
			chase_target = null
			return AI_BEHAVIOR_FAILED
		return AI_BEHAVIOR_SUCCEEDED

	if(!controller.ai_movement)
		return AI_BEHAVIOR_FAILED

	if(istype(pawn, /mob/living/simple_animal/hostile))
		var/mob/living/simple_animal/hostile/stuck_check = pawn
		if(stuck_check.ai_lose_interest(anchor))
			chase_target = null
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
		// Report success so the selector re-evaluates from its first child next tick;
		// SSai_movement does the stepping and finish_action() leaves it running.
		return AI_BEHAVIOR_SUCCEEDED

	return AI_BEHAVIOR_DELAY

/datum/bt_node/ai_behavior/move_to_target/reset_tick_state()
	chase_target = null
	return ..()

/datum/bt_node/ai_behavior/move_to_target/finish_action(datum/ai_controller/controller, succeeded)
	if(controller?.ai_movement)
		// A non-blocking success only means the path is seeded: keep stepping until the target
		// is in range or the chase is cancelled.
		if(!non_blocking || !succeeded || !controller.ai_movement.has_path(controller))
			controller.ai_movement.stop_moving_towards(controller)
			chase_target = null
	return ..()

/datum/bt_node/ai_behavior/attack_target
	var/target_key = BB_TARGET
	/// All melee actions share the same attack deadline on the blackboard.
	var/attack_cooldown = 2 SECONDS

/datum/bt_node/ai_behavior/attack_target/setup(datum/ai_controller/controller)
	// Only the cheap part: perform() runs the adjacency test on the same pass,
	// once.
	var/atom/target = controller.blackboard[target_key]
	return target && !QDELETED(target) && controller.pawn

/datum/bt_node/ai_behavior/attack_target/proc/can_attack(datum/ai_controller/controller, atom/target)
	var/mob/living/pawn = controller.pawn
	if(!target || QDELETED(target) || !pawn || QDELETED(pawn))
		return FALSE
	// A window or corner can block a bite from one tile away. Check from the
	// target's side so a container also protects its contents.
	if(!isturf(pawn.loc) || get_dist(pawn, target) > 1)
		return FALSE
	return target.Adjacent(pawn)

/datum/bt_node/ai_behavior/attack_target/proc/do_attack(datum/ai_controller/controller, atom/target)
	var/mob/living/pawn = controller.pawn
	// The pass nearest the deadline attacks (AI_PASS_SLACK): against an exact
	// deadline every attack would slip to the pass after it.
	if(world.time + AI_PASS_SLACK < controller.blackboard[BB_NEXT_ATTACK_TIME])
		return AI_BEHAVIOR_SUCCEEDED
	// A recent check may predate a change in the target's condition. Only trust a
	// check from this tick before landing a hit.
	if((target != controller.validated_target || controller.validated_at != world.time) && !controller.is_target_still_valid(target, target_key))
		var/datum/bt_node/ai_behavior/acquire_target/validator = controller.get_target_validator(target_key)
		if(validator)
			validator.drop_target(controller, target)
		else
			controller.clear_blackboard_key(target_key)
		return AI_BEHAVIOR_FAILED
	controller.blackboard[BB_NEXT_ATTACK_TIME] = world.time + attack_cooldown
	// Some mobs read their own target field in AttackingTarget(). Keep it in sync
	// with the blackboard before calling their attack.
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

/// Hands attacks that sleep (the nurse's cocoon) to async_perform().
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

/// hold_while_target_alive and gate_on_distance change when the leaf finishes.
/datum/bt_node/ai_behavior/flee_target
	var/target_key = BB_TARGET
	var/flee_distance = 5
	var/max_distance = 30
	var/hold_while_target_alive = FALSE
	var/gate_on_distance = FALSE
	var/use_pawn_retreat_distance = FALSE
	/// Let the tree check for another shot while the mob backs away.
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
	if(gate_on_distance && !controller.backing_off(threat, flee_distance))
		return FALSE
	return TRUE

/// walk_away() stopped one tile beyond its distance.
/datum/bt_node/ai_behavior/flee_target/proc/safe_distance()
	return gate_on_distance ? flee_distance + 1 : flee_distance

/datum/bt_node/ai_behavior/flee_target/perform(seconds_per_tick, datum/ai_controller/controller)
	var/atom/threat = controller.blackboard[target_key]
	var/mob/living/pawn = controller.pawn
	if(!threat || QDELETED(threat) || !pawn || QDELETED(pawn))
		return AI_BEHAVIOR_FAILED

	if(get_dist(pawn, threat) >= safe_distance())
		if(controller.ai_movement)
			controller.ai_movement.stop_moving_towards(controller)
		if(hold_while_target_alive)
			return AI_BEHAVIOR_DELAY
		return AI_BEHAVIOR_SUCCEEDED

	if(!controller.ai_movement)
		return AI_BEHAVIOR_FAILED

	// A cornered hog can panic if its escape route is blocked.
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
	var/blocked = controller.ai_movement.take_blocked(controller)
	var/turf/flee_turf
	var/slide
	if(gate_on_distance)
		flee_turf = pick_retreat_turf(pawn, threat, away_dir, max(1, round(safe_distance() - get_dist(pawn, threat))), safe_distance())
		slide = blocked || !flee_turf
	else
		flee_turf = get_edge_target_turf(pawn, away_dir)
		var/turf/ahead = get_step(pawn, away_dir)
		slide = blocked || !ahead || is_blocked_turf(ahead, pawn)
	if(slide)
		// walk_away() slid along a wall and shuffled in a corner: take the open side step farthest from the threat.
		// A full flee takes none that is closer to it; a retreat took any, as step_away() did.
		blocked = FALSE
		flee_turf = null
		var/turf/here = get_turf(pawn)
		var/best_dist = 0
		var/open_sides = 0
		for(var/dir in shuffle(cardinal))
			var/turf/side = get_step(pawn, dir)
			if(!side || is_blocked_turf(side, pawn) || here.LinkBlockedWithAccess(side, pawn) || (!gate_on_distance && get_dist(side, threat) < get_dist(pawn, threat)))
				continue
			open_sides++
			var/dist = get_dist_euclidian(side, threat)
			if(dist > best_dist)
				best_dist = dist
				flee_turf = side
		// Legacy's interest ran out while it stepped out and back between two tiles: its only step, gaining no distance, is standing its ground.
		// With two steps open, as in a room corner, step_away() took either and legacy kept its target.
		var/mob/living/simple_animal/hostile/shuffler = pawn
		if(gate_on_distance && open_sides == 1 && istype(shuffler) && best_dist <= get_dist_euclidian(here, threat) && shuffler.ai_lose_interest(threat, TRUE))
			return AI_BEHAVIOR_FAILED
	if(!flee_turf || blocked)
		return AI_BEHAVIOR_FAILED
	if(controller.ai_movement.needs_repath(controller, flee_turf) && !controller.ai_movement.start_moving_towards(controller, flee_turf, max_distance))
		return AI_BEHAVIOR_FAILED

	if(non_blocking)
		// Report success so the selector re-evaluates from its first child next tick
		// (a ranged mob's use_ability); finish_action() keeps the walker alive.
		return AI_BEHAVIOR_SUCCEEDED

	return AI_BEHAVIOR_DELAY

/// The first open turf within `steps` that reaches safe_distance, trying straight away and then bends of up to 135 degrees; failing that the farthest one, or null if none is farther than the pawn.
/proc/pick_retreat_turf(mob/living/pawn, atom/threat, away_dir, steps, safe_distance)
	var/turf/start = get_turf(pawn)
	if(!start)
		return null
	var/best_dist = get_dist_euclidian(start, threat)
	var/turf/best = null
	for(var/dir in list(away_dir, turn(away_dir, 45), turn(away_dir, -45), turn(away_dir, 90), turn(away_dir, -90), turn(away_dir, 135), turn(away_dir, -135)))
		var/turf/last = start
		for(var/i in 1 to steps)
			var/turf/next = get_step(last, dir)
			if(!next || is_blocked_turf(next, pawn))
				break
			last = next
		if(last != start && get_dist(last, threat) >= safe_distance)
			return last
		var/dist = get_dist_euclidian(last, threat)
		if(dist > best_dist)
			best_dist = dist
			best = last
	return best

/datum/bt_node/ai_behavior/flee_target/finish_action(datum/ai_controller/controller, succeeded)
	if(controller?.ai_movement)
		// A non-blocking success only means the flee path is seeded: keep stepping away until
		// the safe distance is reached or the branch is cancelled.
		if(!non_blocking || !succeeded || !controller.ai_movement.has_path(controller))
			controller.ai_movement.stop_moving_towards(controller)
	return ..()

/datum/bt_node/ai_behavior/flee_target/retreat
	gate_on_distance = TRUE
	non_blocking = TRUE

/datum/bt_node/ai_behavior/flee_hazard
	var/hazard_type = null
	var/flee_distance = 5
	/// Use twice the light range so an unlit campfire won't scare the mob.
	var/flee_light_range = FALSE
	var/max_distance = 10
	var/search_range = 7
	/// Last hazard found and when to look again: the view() search runs at most
	/// once per AI_SCAN_INTERVAL.
	var/atom/cached_hazard = null
	var/next_scan_time = 0

/datum/bt_node/ai_behavior/flee_hazard/proc/find_nearest_hazard(datum/ai_controller/controller)
	var/mob/living/pawn = controller.pawn
	if(!pawn || QDELETED(pawn) || !hazard_type)
		return null
	if(world.time + AI_PASS_SLACK < next_scan_time)
		if(cached_hazard && QDELETED(cached_hazard))
			cached_hazard = null
		return cached_hazard
	next_scan_time = world.time + AI_SCAN_INTERVAL
	var/atom/best = null
	for(var/atom/hazard in view(search_range, pawn))
		if(!istype(hazard, hazard_type))
			continue
		if(get_flee_distance(hazard) <= 0)
			continue
		if(!best || get_dist(pawn, hazard) < get_dist(pawn, best))
			best = hazard
	cached_hazard = best
	return best

/datum/bt_node/ai_behavior/flee_hazard/proc/get_flee_distance(atom/hazard)
	if(flee_light_range)
		return hazard.light_range * 2
	return flee_distance

/datum/bt_node/ai_behavior/flee_hazard/setup(datum/ai_controller/controller)
	var/atom/hazard = find_nearest_hazard(controller)
	if(!hazard)
		return FALSE
	return get_dist(controller.pawn, hazard) < get_flee_distance(hazard)

/datum/bt_node/ai_behavior/flee_hazard/perform(seconds_per_tick, datum/ai_controller/controller)
	var/mob/living/pawn = controller.pawn
	var/atom/hazard = find_nearest_hazard(controller)
	if(!pawn || QDELETED(pawn) || !hazard)
		return AI_BEHAVIOR_FAILED
	if(get_dist(pawn, hazard) >= get_flee_distance(hazard))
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
	return AI_BEHAVIOR_DELAY

/datum/bt_node/ai_behavior/flee_hazard/finish_action(datum/ai_controller/controller, succeeded)
	if(controller?.ai_movement)
		controller.ai_movement.stop_moving_towards(controller)
	return ..()

/// Basic hostile tree with a hazard-avoidance branch in front of combat. The
/// hazard leaf looks for its hazard itself (at most once per AI_SCAN_INTERVAL);
/// targets are still found by the one finder on the side.
/proc/bt_hazard_hostile_tree(hazard_type)
	return bt_with_target_finder(
		list(
			list(
				BT_DESC_TYPE = /datum/bt_node/ai_behavior/flee_hazard,
				hazard_type = hazard_type,
				flee_light_range = TRUE,
			),
			bt_hostile_combat_branch(),
		),
		bt_target_finder(),
	)

/// Give distinct speech_lines when the mob also speaks from its own list, or it may speak twice.
/datum/bt_node/ai_behavior/speak_line
	var/list/speech_lines = null
	var/speak_chance = 100
	var/cooldown = 5 SECONDS

/datum/bt_node/ai_behavior/speak_line/get_cooldown(datum/ai_controller/controller)
	return cooldown

/datum/bt_node/ai_behavior/speak_line/perform(seconds_per_tick, datum/ai_controller/controller)
	var/mob/living/pawn = controller.pawn
	if(!pawn || QDELETED(pawn))
		return AI_BEHAVIOR_FAILED

	if(prob(speak_chance))
		var/list/choices = speech_lines
		if(!choices || !length(choices))
			if(istype(pawn, /mob/living/simple_animal))
				var/mob/living/simple_animal/animal = pawn
				choices = animal.speak
		if(choices && length(choices))
			pawn.say(pick(choices))

	return AI_BEHAVIOR_DELAY

/datum/bt_node/ai_behavior/use_ability
	var/target_key = BB_TARGET
	var/ability_type = null
	var/datum/ai_ability/ability = null
	var/min_distance = 2
	/// Zero means no range limit.
	var/max_distance = 0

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
	if(distance < min_distance || (max_distance && distance > max_distance))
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

/datum/bt_node/ai_behavior/smash_surroundings
	var/cooldown = 2 SECONDS
	var/next_smash_time = 0

/datum/bt_node/ai_behavior/smash_surroundings/perform(seconds_per_tick, datum/ai_controller/controller)
	var/mob/living/simple_animal/hostile/hostile = controller.pawn
	if(!istype(hostile) || QDELETED(hostile))
		return AI_BEHAVIOR_FAILED
	// Fail (instead of returning DELAY) so the selector keeps re-evaluating the
	// higher-priority branches while the smash is on cooldown.
	if(world.time + AI_PASS_SLACK < next_smash_time)
		return AI_BEHAVIOR_FAILED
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

/// Used as the last branch so an idle pawn stops re-running target acquisition every controller tick.
/datum/bt_node/ai_behavior/wait
	var/wait_time = 2 SECONDS
	var/end_time = 0

/datum/bt_node/ai_behavior/wait/setup(datum/ai_controller/controller)
	end_time = world.time + max(0, wait_time)
	return TRUE

/datum/bt_node/ai_behavior/wait/perform(seconds_per_tick, datum/ai_controller/controller)
	if(world.time >= end_time)
		return AI_BEHAVIOR_SUCCEEDED
	return AI_BEHAVIOR_DELAY

/// Non-blocking rest for the hostile idle tree, so a selector re-checks combat every tick.
/datum/bt_node/ai_behavior/idle

/datum/bt_node/ai_behavior/idle/perform(seconds_per_tick, datum/ai_controller/controller)
	return AI_BEHAVIOR_SUCCEEDED

/datum/bt_node/ai_behavior/require_retreat_distance
/datum/bt_node/ai_behavior/require_retreat_distance/perform(seconds_per_tick, datum/ai_controller/controller)
	var/mob/living/simple_animal/hostile/hostile_pawn = controller.pawn
	if(!istype(hostile_pawn) || !hostile_pawn.retreat_distance)
		return AI_BEHAVIOR_FAILED
	var/atom/target = controller.blackboard[BB_TARGET]
	if(!target || !controller.backing_off(target, hostile_pawn.retreat_distance))
		return AI_BEHAVIOR_FAILED
	return AI_BEHAVIOR_SUCCEEDED

/datum/bt_node/ai_behavior/fetch_food
	var/target_key = BB_TARGET
	var/beg_chance = 20
	var/allow_locked = FALSE

/datum/bt_node/ai_behavior/fetch_food/setup(datum/ai_controller/controller)
	var/atom/target = controller.blackboard[target_key]
	var/mob/living/pawn = controller.pawn
	if(!target || QDELETED(target) || !pawn || QDELETED(pawn))
		return FALSE
	if(pawn.stat != CONSCIOUS || (pawn.locked_to && !allow_locked) || get_dist(pawn, target) > 1)
		return FALSE
	return !isturf(target.loc) || pawn.Adjacent(target)

/datum/bt_node/ai_behavior/fetch_food/perform(seconds_per_tick, datum/ai_controller/controller)
	var/atom/target = controller.blackboard[target_key]
	var/mob/living/pawn = controller.pawn
	if(!target || QDELETED(target) || !pawn || QDELETED(pawn) || get_dist(pawn, target) > 1)
		return AI_BEHAVIOR_FAILED
	if(isturf(target.loc))
		if(pawn.locked_to)
			pawn.dir = target.loc == pawn.loc ? SOUTH : get_dir(pawn, target)
		target.attack_animal(pawn)
	else if(ishuman(target.loc) && prob(beg_chance))
		pawn.ai_beg_for_food(target, target.loc)
	controller.clear_blackboard_key(target_key)
	return AI_BEHAVIOR_SUCCEEDED

/datum/bt_node/ai_behavior/set_blackboard_key
	var/key = null
	var/value = null

/datum/bt_node/ai_behavior/set_blackboard_key/perform(seconds_per_tick, datum/ai_controller/controller)
	if(isnull(key))
		return AI_BEHAVIOR_FAILED
	controller.set_blackboard_key(key, value)
	return AI_BEHAVIOR_SUCCEEDED

/datum/bt_node/ai_behavior/clear_blackboard_key
	var/key = null

/datum/bt_node/ai_behavior/clear_blackboard_key/perform(seconds_per_tick, datum/ai_controller/controller)
	if(isnull(key))
		return AI_BEHAVIOR_FAILED
	controller.clear_blackboard_key(key)
	return AI_BEHAVIOR_SUCCEEDED

/datum/bt_node/ai_behavior/wander
	/// Deciseconds between steps. 0 reads the pawn: turns_per_move x 2 s.
	var/interval = 0
	/// world.time this leaf last ran.
	var/last_pass = 0

/// A fighting pawn reaches this root on every pass its tree is not RUNNING; the
/// answer is always "no step" then, so skip the leaf bookkeeping. last_pass is
/// still stamped, exactly as perform() does before it refuses.
/datum/bt_node/ai_behavior/wander/tick(datum/ai_controller/controller, seconds_per_tick)
	if(controller.blackboard[BB_TARGET])
		last_pass = world.time
		return BT_FAILURE
	return ..()

/datum/bt_node/ai_behavior/wander/perform(seconds_per_tick, datum/ai_controller/controller)
	// A running action such as spinning a web can skip several chances to wander.
	// Count all the time since the last attempt.
	var/elapsed = seconds_per_tick
	if(last_pass && world.time - last_pass <= AI_STALLED_AFTER)
		elapsed = max(elapsed, (world.time - last_pass) / 10)
	last_pass = world.time
	// Cheapest refusals first; none of them banks time, so the order does not
	// change the cadence.
	if(controller.blackboard[BB_TARGET])
		return AI_BEHAVIOR_FAILED
	var/mob/living/simple_animal/animal = controller.pawn
	if(!istype(animal) || QDELETED(animal) || animal.stat != CONSCIOUS || animal.locked_to)
		return AI_BEHAVIOR_FAILED
	if(!animal.can_wander())
		return AI_BEHAVIOR_FAILED
	var/datum/ai_interval/wander_interval = animal.ai_wander_interval
	if(!wander_interval)
		wander_interval = new
		animal.ai_wander_interval = wander_interval
	var/step_interval = interval || animal.turns_per_move * 2 SECONDS
	if(!wander_interval.due(elapsed, step_interval))
		// On the idle schedule, be passed on the first pass at or after the step
		// is due (the pass condition already allows AI_PASS_SLACK early).
		controller.request_wake(world.time + step_interval - wander_interval.banked + AI_PASS_SLACK)
		return AI_BEHAVIOR_FAILED
	if(animal.stop_automated_movement_when_pulled && animal.pulledby) //Some animals don't move when pulled
		return AI_BEHAVIOR_FAILED
	animal.take_wander_step()
	return AI_BEHAVIOR_SUCCEEDED

/// Respects a custom kill hook such as the cat's splat.
/datum/bt_node/ai_behavior/hunt_target
	var/target_key = BB_TARGET
	var/max_distance = 10

/datum/bt_node/ai_behavior/hunt_target/setup(datum/ai_controller/controller)
	var/atom/target = controller.blackboard[target_key]
	var/mob/living/pawn = controller.pawn
	if(!target || QDELETED(target) || !pawn || QDELETED(pawn) || !controller.ai_movement)
		return FALSE
	if(pawn.stat || pawn.resting || pawn.locked_to)
		return FALSE
	return get_dist(pawn, target) <= max_distance

/datum/bt_node/ai_behavior/hunt_target/perform(seconds_per_tick, datum/ai_controller/controller)
	var/atom/target = controller.blackboard[target_key]
	var/mob/living/pawn = controller.pawn
	if(!target || QDELETED(target) || !pawn || QDELETED(pawn) || pawn.stat || pawn.resting || pawn.locked_to)
		return AI_BEHAVIOR_FAILED

	// A cat can't catch a mouse through a window. Try walking around it and give up
	// if there's no route.
	if(isturf(pawn.loc) && target.Adjacent(pawn))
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
	return AI_BEHAVIOR_DELAY

/datum/bt_node/ai_behavior/hunt_target/finish_action(datum/ai_controller/controller, succeeded)
	if(controller?.ai_movement)
		controller.ai_movement.stop_moving_towards(controller)
	return ..()

/datum/bt_node/ai_behavior/follow_leader
	var/follow_distance = 2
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
	return AI_BEHAVIOR_DELAY

/datum/bt_node/ai_behavior/follow_leader/finish_action(datum/ai_controller/controller, succeeded)
	if(controller?.ai_movement)
		controller.ai_movement.stop_moving_towards(controller)
	return ..()

/// Runs in a background action so do_after() cannot stall the controller tick.
/datum/bt_node/ai_behavior/idle_work
	var/cooldown = 2 SECONDS
	var/next_work_time = 0

/datum/bt_node/ai_behavior/idle_work/setup(datum/ai_controller/controller)
	var/mob/living/pawn = controller.pawn
	if(!pawn || QDELETED(pawn))
		return FALSE
	if(world.time + AI_PASS_SLACK >= next_work_time)
		return TRUE
	// On the idle schedule, be passed when the work is due again.
	controller.request_wake(next_work_time)
	return FALSE

/datum/bt_node/ai_behavior/idle_work/perform(seconds_per_tick, datum/ai_controller/controller)
	next_work_time = world.time + cooldown
	return AI_BEHAVIOR_ASYNC

/datum/bt_node/ai_behavior/idle_work/async_perform(seconds_per_tick, datum/ai_controller/controller)
	var/mob/living/pawn = controller.pawn
	if(!pawn || QDELETED(pawn))
		return AI_BEHAVIOR_FAILED
	pawn.ai_idle_work()
	return AI_BEHAVIOR_SUCCEEDED
