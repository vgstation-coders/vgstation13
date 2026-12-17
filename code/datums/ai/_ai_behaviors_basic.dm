// Starter behavior leaves for the behavior tree port.
// These are intentionally small and use simple_animal primitives; the full
// basic mob behavior set is still to be ported.

// Shared hostile trees, in tgstation's layout (simple_hostile_combat.bt.json):
//
//   parallel (finish_on_primary, repeat_secondary every BT_FIND_TARGET_RATE)
//     primary:   selector
//                  combat gate (target stored and still valid) -> combat branch
//                  ...fallback branches (idle work, follow, idle)
//     secondary: the tree's single target finder (acquire_target)
//
// The finder is the only node that searches. It runs on the side once a second,
// at a phase spread across the controller passes, and only searches while no
// target is stored. The combat leaves read the stored target; the gate re-checks
// it with the finder's rules every time the tree reaches it. Random wandering is
// the wander leaf set_ai_tree() installs as the controller's second root, which
// runs whenever this tree is not RUNNING.
//
// The builders below are the pieces: bt_target_finder() (the search leaf),
// bt_with_target_finder() (the parallel), bt_target_gate() (the gate) and the
// combat branches. A mob that adds branches builds its own primary selector
// around those pieces so its tree still has one finder per kind of target.

/// The search leaf for one kind of target. Goes in the secondary slot of
/// bt_with_target_finder(), never under the combat gate.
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

/// Several finders for different kinds of target sharing one secondary slot:
/// tried in order, once per BT_FIND_TARGET_RATE, as tgstation's
/// simple_hostile_combat_with_retaliate tries its two target leaves. With
/// `preempt` an earlier finder also searches while a later one's target is
/// stored, and takes over when it finds something (the hog drops its food for
/// an enemy); without it a stored target is kept until it is done or invalid
/// (the old corgi's food/point states, the gourmonger's sniff only while it had
/// no target).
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

/// Wraps a tree's branches (tried in order, as a selector) in tgstation's finder
/// parallel: the branches are the primary child and tick every pass; `finder` is
/// the secondary, re-run once per `rate` (BT_FIND_TARGET_RATE for hostiles; pets
/// pass their old Life() search rate) at a staggered phase.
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

/// The vg melee stance, in the legacy MoveToTarget()/AttackTarget() order: keep
/// the retreat distance, attack when adjacent, chase then attack, and break what
/// is in the way as the last resort. Reads the stored target; never searches.
/// Use it under bt_target_gate() (bt_hostile_combat_branch()). `move_leaf_type`
/// replaces the chase leaf for a mob that does something of its own while it
/// chases (the gourmonger's charge).
/proc/bt_melee_combat_selector(attack_leaf_type = /datum/bt_node/ai_behavior/attack_target, move_leaf_type = /datum/bt_node/ai_behavior/move_to_target)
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
			// Last resort when the chase branch could not move: break what is in
			// the way instead of standing still forever.
			list(BT_DESC_TYPE = /datum/bt_node/ai_behavior/smash_surroundings),
		),
	)

/// The guarded melee combat branch.
/proc/bt_hostile_combat_branch(attack_leaf_type = /datum/bt_node/ai_behavior/attack_target)
	return bt_target_gate(bt_melee_combat_selector(attack_leaf_type))

/// The vg ranged stance, legacy MoveToTarget() for a ranged mob: melee when
/// adjacent, fire when ready, keep the retreat distance, close to
/// minimum_distance, and break what is in the way when the walk is blocked.
/// The melee branch comes first so a cornered ranged mob fights instead of
/// failing to back off. use_ability comes before the retreat so a backing-off
/// mob still fires: legacy MoveToTarget() called OpenFire() and then
/// walk_away() in the same Life() tick.
///
/// Nothing here may hold RUNNING: both walks are non-blocking (they seed the
/// path, report success and let SSai_movement step), the attacks and the smash
/// are instant, so the selector re-checks the gun on every pass whether the mob
/// chases, backs off or is blocked. A blocking chase anywhere in this selector
/// (the melee stance's, which used to be the fallback) pins it and starves
/// use_ability for the whole chase. Reads the stored target; never searches.
/proc/bt_ranged_combat_selector(ability_type = /datum/ai_ability/ranged_attack, min_distance = 2, max_distance = 0, retreat_distance = 0, attack_leaf_type = /datum/bt_node/ai_behavior/attack_target)
	return list(
		BT_DESC_TYPE = /datum/bt_node/composite/selector,
		BT_DESC_CHILDREN = list(
			// Legacy MoveToTarget() hit an adjacent target and then, in the same
			// tick, walked away while within retreat_distance: kiters (retreat 2,
			// minimum 1, such as vox prisoners) hit and back off instead of
			// standing in melee.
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
			// Legacy MoveToTarget() kept closing to the pawn's own minimum
			// distance while the attack was on cooldown. Holding position here
			// left goliaths (no retreat distance, minimum 1) standing at range
			// and never punching, so the chase reads minimum_distance at runtime
			// (1, adjacency, once ranged_mode() is off: a nazi out of ammo).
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

/// The guarded ranged combat branch.
/proc/bt_ranged_combat_branch(ability_type = /datum/ai_ability/ranged_attack, min_distance = 2, max_distance = 0, retreat_distance = 0, attack_leaf_type = /datum/bt_node/ai_behavior/attack_target)
	return bt_target_gate(bt_ranged_combat_selector(ability_type, min_distance, max_distance, retreat_distance, attack_leaf_type))

/// Melee hostile tree: the guarded melee branch with one finder on the side.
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

/// Hunts a specific prey type with the hunt leaf; otherwise wanders/rests.
/proc/bt_hunting_idle_tree(prey_type, rate = BT_FIND_TARGET_RATE)
	return bt_with_target_finder(
		list(
			bt_target_gate(list(BT_DESC_TYPE = /datum/bt_node/ai_behavior/hunt_target)),
			bt_idle_tree(),
		),
		bt_target_finder(/datum/target_source/prey, BT_HUNT_SEARCH_RANGE, list("prey_type" = prey_type)),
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

/// Default combat tree used by migrated mobs. Kept as a named entry point so
/// call sites do not depend on the composition details.
/proc/bt_basic_hostile_tree()
	return bt_hostile_combat_tree()

/// Companion tree for mobs that follow their owner instead of chasing: attack
/// only when a target is already adjacent, otherwise trail the follow target
/// (ai_get_follow_target). The arcane golem uses this.
/proc/bt_companion_hostile_tree(target_source_type = /datum/target_source/enemies)
	return bt_with_target_finder(
		list(
			bt_target_gate(list(BT_DESC_TYPE = /datum/bt_node/ai_behavior/attack_target)),
			list(BT_DESC_TYPE = /datum/bt_node/ai_behavior/follow_leader, follow_distance = 2, max_distance = 40),
		),
		bt_target_finder(target_source_type),
	)

/// Combat tree that prefers to flee while badly hurt. The decorator self-aborts
/// (through the polling observer) once health recovers, so combat resumes.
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

/// Ranged tree: the guarded ranged branch (bt_ranged_combat_selector()) with one
/// finder on the side.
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
/// It sits in the secondary slot of the finder parallel, which runs it once per
/// BT_FIND_TARGET_RATE; it has no pacing of its own. With a target stored it
/// keeps it and does not search: the combat gate and the chase leaf re-check the
/// stored target with is_still_valid() whenever they run.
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
	/// How often this finder runs (deciseconds), set by bt_with_target_finder().
	/// Caps the elapsed time a source rolls its chances over (poll_elapsed()).
	var/search_interval = BT_FIND_TARGET_RATE
	/// Position in a bt_target_finders() slot (1 = tried first); 0 outside one.
	var/finder_rank = 0
	/// Set by bt_target_finders(preempt = TRUE): while a later finder of the slot
	/// holds the target, this one keeps searching and replaces it when it finds
	/// its own kind (the old hostile FindTarget() ran every Life() tick, foraging
	/// or not).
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
/// clear it, tell the pawn and stop the walker. The combat gate and the chase
/// leaf call it on the leaf responsible for the target.
/datum/bt_node/ai_behavior/acquire_target/proc/drop_target(datum/ai_controller/controller, atom/existing)
	var/mob/living/pawn = controller.pawn
	controller.blackboard.Remove(target_key)
	controller.target_acquirer = null
	controller.validated_target = null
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
	return acquire(controller, FALSE)

/// Keeps the stored target or searches for one. With `revalidate` a stored
/// target is first re-checked (and dropped when invalid) before it is kept;
/// controller.find_target_now() asks for that, the tree's own runs do not (the
/// gate has already checked it on this pass, and a branch that holds a target
/// without a gate, a flee, must keep it as before).
/datum/bt_node/ai_behavior/acquire_target/proc/acquire(datum/ai_controller/controller, revalidate = FALSE)
	var/mob/living/pawn = controller.pawn
	if(!pawn || QDELETED(pawn))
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
		// Drop dead or otherwise invalid targets instead of chasing them forever.
		if(!validator)
			validator = src
		validator.drop_target(controller, existing)

	var/atom/picked = source.pick_target(controller, pawn, source.find_targets(controller, pawn, get_search_range(pawn)))
	if(!picked)
		controller.blackboard.Remove(target_key)
		controller.target_acquirer = null
		// Legacy LoseAggro(): once there is nothing to fight, resume looking for
		// objects (nurse spiders go back to cocooning, mining drones to mining).
		// Also stop the walker: the legacy LoseTarget() did walk(src, 0) and a
		// non-blocking chase leaves the ticker running past this decision.
		// Only when this scan dropped a target: with none, the walker belongs
		// to a non-combat leaf (a hex escort trailing its master), which every
		// empty scan used to cancel.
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
	/// Last space_check() answer and when to ask again. Each call rolls the 5%
	/// "You slipped!" step, on solid ground too, so it runs at the legacy
	/// MoveToTarget() cadence (once per 2 s Life() tick), not on every pass.
	var/space_ok = TRUE
	var/next_space_check = 0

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
		if(world.time + AI_PASS_SLACK >= next_space_check)
			next_space_check = world.time + AI_ACTION_INTERVAL
			space_ok = animal.space_check()
		if(!space_ok)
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

	// A blocking chase resumes here every tick without passing the combat gate
	// again, so the target is revalidated with the finder's own rules (legacy
	// MoveToTarget(): CanAttack() every tick, LostTarget() once the target left
	// view or range; a target hiding in a smashable container still counts).
	if(!controller.is_target_still_valid_paced(target, target_key))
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
	/// Legacy hostile Life() attacked once per 2 s tick, so a melee attack every
	/// 2 s keeps the legacy damage rate. The deadline lives in the blackboard
	/// (BB_NEXT_ATTACK_TIME), shared by every attack leaf of the tree.
	var/attack_cooldown = 2 SECONDS

/datum/bt_node/ai_behavior/attack_target/setup(datum/ai_controller/controller)
	// Only the cheap part: perform() runs the adjacency test on the same pass,
	// once.
	var/atom/target = controller.blackboard[target_key]
	return target && !QDELETED(target) && controller.pawn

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
	// is not a turf). Farther than one tile is never adjacent: skip the test.
	if(!isturf(pawn.loc) || get_dist(pawn, target) > 1)
		return FALSE
	return target.Adjacent(pawn)

/// Runs the attack (or the mob's legacy AttackingTarget override) once.
/datum/bt_node/ai_behavior/attack_target/proc/do_attack(datum/ai_controller/controller, atom/target)
	var/mob/living/pawn = controller.pawn
	// The pass nearest the deadline attacks (AI_PASS_SLACK): against an exact
	// deadline every attack would slip to the pass after it.
	if(world.time + AI_PASS_SLACK < controller.blackboard[BB_NEXT_ATTACK_TIME])
		return AI_BEHAVIOR_SUCCEEDED
	// The combat gate re-validates the stored target only once a second; the
	// blow itself must never land on something the legacy CanAttack()/
	// isValidTarget() would refuse, so check in full here, once per attack
	// (unless that full check already ran on this very tick).
	if((target != controller.validated_target || controller.validated_at != world.time) && !controller.is_target_still_valid(target, target_key))
		var/datum/bt_node/ai_behavior/acquire_target/validator = controller.get_target_validator(target_key)
		if(validator)
			validator.drop_target(controller, target)
		else
			controller.clear_blackboard_key(target_key)
		return AI_BEHAVIOR_FAILED
	controller.blackboard[BB_NEXT_ATTACK_TIME] = world.time + attack_cooldown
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
		flee_turf = pick_retreat_turf(pawn, threat, away_dir, max(1, round(flee_distance)))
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

/// The open turf, at most `steps` tiles away along the away direction or one
/// that bends up to 135 degrees from it, that is farthest from the threat in a
/// straight line (tile distance does not grow along a wall facing it). A
/// cornered mob slides along the wall this way instead of pathing into it.
/// Null when no candidate gets farther than the pawn already is: the caller
/// then holds its ground.
/proc/pick_retreat_turf(mob/living/pawn, atom/threat, away_dir, steps)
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
		var/dist = get_dist_euclidian(last, threat)
		if(dist > best_dist)
			best_dist = dist
			best = last
	return best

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
	/// Read the distance from the hazard's light instead: twice its light_range,
	/// as the legacy campfire checks did, so an unlit campfire scares nobody.
	var/flee_light_range = FALSE
	/// Pathing budget while fleeing.
	var/max_distance = 10
	/// How far to look for a hazard.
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
	// SSai_movement advances the flee; the leaf just keeps the path fresh.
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
	/// ...and at most this many tiles away. 0 means no limit of its own: legacy
	/// MoveToTarget() fired at any target it still had, so the range is the
	/// pawn's vision range, which the combat gate already enforces. A fixed
	/// limit below a mob's keep distance (the grey leader and the hoverdisc
	/// hold 8 tiles) would stop it firing altogether.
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
	if(world.time + AI_PASS_SLACK < next_smash_time)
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

/// Succeeds only for a hostile pawn with a non-zero retreat_distance whose
/// target is within it, as legacy MoveToTarget() checked before walk_away().
/// Gates the melee keep-distance branch so mobs without the var skip it.
/datum/bt_node/ai_behavior/require_retreat_distance
/datum/bt_node/ai_behavior/require_retreat_distance/perform(seconds_per_tick, datum/ai_controller/controller)
	var/mob/living/simple_animal/hostile/hostile_pawn = controller.pawn
	if(!istype(hostile_pawn) || !hostile_pawn.retreat_distance)
		return AI_BEHAVIOR_FAILED
	var/atom/target = controller.blackboard[BB_TARGET]
	if(!target || get_dist(hostile_pawn, target) > hostile_pawn.retreat_distance)
		return AI_BEHAVIOR_FAILED
	return AI_BEHAVIOR_SUCCEEDED

/// Runs to the blackboard target and consumes/interacts with it through the
/// legacy attack_animal hook (food, cables, ...). Begs when the target is held
/// by a human. Override ai_beg_for_food() for a mob-specific line.
/datum/bt_node/ai_behavior/fetch_food
	var/target_key = BB_TARGET
	/// Percent chance to beg when the food is held by a human.
	var/beg_chance = 20
	/// TRUE for a pawn that still eats what is within reach while it is locked to
	/// something: the old mouse ate food on or next to its cage's tile.
	var/allow_locked = FALSE

/datum/bt_node/ai_behavior/fetch_food/setup(datum/ai_controller/controller)
	var/atom/target = controller.blackboard[target_key]
	var/mob/living/pawn = controller.pawn
	if(!target || QDELETED(target) || !pawn || QDELETED(pawn))
		return FALSE
	if(pawn.stat != CONSCIOUS || (pawn.locked_to && !allow_locked) || get_dist(pawn, target) > 1)
		return FALSE
	// Food on the ground is eaten through Adjacent(), as before the port: not
	// round a wall corner or through a thin window. Held food is begged for.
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

/// The random wander of an idle simple animal, the tree's replacement for the
/// step the old Life() took. set_ai_tree() installs it as the controller's
/// second root. It steps once per interval, by default the pawn's legacy rate of
/// one step every turns_per_move Life() ticks (turns_per_move x 2 s), and only
/// when the legacy Life() wander would have: `wander` set,
/// `stop_automated_movement` clear, on a turf, able to move, not player-driven.
/// Like the old hostile wander it also waits while the controller has a target.
/// Fails when it does not step, so an idle sibling can run.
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
	// A pass on which the main tree is RUNNING never reaches this root (idle
	// work such as web spinning or evolving runs in the background and holds
	// the tree for a pass or more every 2 s). The old Life() wander kept counting
	// through that, so bank the time since this leaf last ran, not just this pass.
	var/elapsed = seconds_per_tick
	if(last_pass)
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

	// The old cat only splatted a mouse it was Adjacent() to (cat.dm:91-92):
	// never through a thin window or a wall corner. At distance 1 without
	// adjacency it keeps walking round; a route that cannot be found fails the
	// leaf, so the tree gives up instead of freezing.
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
	/// Cooldown between idle work attempts. The idle work of every ported mob ran
	/// once per 2 s Life() tick before the port.
	var/cooldown = 2 SECONDS
	/// world.time before which the leaf reports failure.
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
