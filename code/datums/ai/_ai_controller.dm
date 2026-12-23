// Ported from tgstation/tgstation (code/datums/ai/_ai_controller.dm).

/datum/ai_controller
	/// May be null in isolated tree tests.
	var/mob/living/pawn = null
	var/alist/blackboard = alist()
	var/list/behavior_nodes = null
	/// Used for immediate searches and for targets assigned outside the tree.
	var/datum/bt_node/ai_behavior/acquire_target/default_acquire_node = null
	var/list/override_slots = null
	/// Decorators that poll their condition because vg has no DCS signals.
	var/list/polling_observers = null
	var/ai_status = AI_STATUS_OFF
	var/seconds_per_tick = 1
	/// world.time of the previous SelectBehaviors tick; 0 right after a status change.
	var/last_select_behaviors_time = 0
	/// is_pacified() searches for pacifying auras; its answer is cached until
	/// this world.time so a 0.25 s pass does not search four times as often.
	var/next_pacified_check = 0
	/// Cached is_pacified() answer for the hostile pawn.
	var/pawn_pacified = FALSE
	var/datum/ai_movement/ai_movement = null
	/// Set by cancel_current_plan() mid-tick so composites abort the current tick loop.
	var/cancelled_during_tick = FALSE
	var/active_execution_index = 0
	var/ticking_execution_index = 0
	var/ai_indexed_z = null
	/// The search that found the target; the default finder if none claimed it.
	var/datum/bt_node/ai_behavior/acquire_target/target_acquirer = null
	/// TRUE when the tree may be passed on the idle schedule (see
	/// update_idle_schedule()): set by finalize_tree() for trees whose main root
	/// is a finder parallel (bt_with_target_finder()) or the plain idle leaf.
	var/idle_schedule = FALSE
	/// world.time before which SSai_controllers skips this controller. 0 = pass
	/// it on the next pass. Set at the end of an idle pass; wake() clears it.
	var/next_pass_time = 0
	/// is_controller_watched() cache: the answer and until when it holds.
	var/watched = TRUE
	var/watched_until = 0
	/// Longest wait between idle passes: the finder rate in force (set by the
	/// finder parallel each pass), BT_FIND_TARGET_RATE when there is none.
	var/idle_pass_cap = BT_FIND_TARGET_RATE
	/// Earliest deadline a leaf asked for during the current pass (request_wake()).
	var/next_wake = INFINITY
	/// Set during a pass when a root returned RUNNING.
	var/pass_was_running = FALSE
	/// Number of passes that reached the tree (telemetry; the tests count it).
	var/passes_run = 0
	/// Combat and pursuit reuse a successful check for up to one scan interval.
	var/atom/validated_target = null
	var/validated_at = 0

/datum/ai_controller/New(mob/living/new_pawn)
	change_ai_movement_type(/datum/ai_movement/basic)
	if(!isnull(new_pawn))
		PossessPawn(new_pawn)
	return ..()

/datum/ai_controller/Destroy()
	// Stops the controller, drops the pawn's event registrations and detaches
	// from the pawn; a replaced controller must not stay in registered_events.
	UnpossessPawn()
	target_acquirer = null
	QDEL_NULL(ai_movement)
	// behavior_nodes may still contain typepaths or descriptors if initialization
	// never ran; only qdel resolved datum instances.
	for(var/datum/entry in behavior_nodes)
		qdel(entry)
	behavior_nodes = null
	default_acquire_node = null
	override_slots = null
	polling_observers = null
	blackboard = null
	return ..()

/datum/ai_controller/proc/PossessPawn(mob/living/new_pawn)
	if(!new_pawn)
		return FALSE
	if(pawn)
		UnpossessPawn()
	if(new_pawn.ai_controller)
		QDEL_NULL(new_pawn.ai_controller)
	pawn = new_pawn
	pawn.ai_controller = src
	blackboard[BB_MY_PAWN] = pawn
	pawn.register_event(/event/death, src, nameof(src::on_pawn_death()))
	pawn.register_event(/event/living_login, src, nameof(src::on_pawn_login()))
	pawn.register_event(/event/logout, src, nameof(src::on_pawn_logout()))
	// Leave the AI off if a player controls the mob or something else prevents it
	// from acting, such as a capsule or an installed pAI.
	set_ai_status((new_pawn.client || new_pawn.ai_is_parked()) ? AI_STATUS_OFF : AI_STATUS_ON)
	return TRUE

/datum/ai_controller/proc/UnpossessPawn()
	set_ai_status(AI_STATUS_OFF)
	if(pawn)
		pawn.unregister_event(/event/death, src, nameof(src::on_pawn_death()))
		pawn.unregister_event(/event/living_login, src, nameof(src::on_pawn_login()))
		pawn.unregister_event(/event/logout, src, nameof(src::on_pawn_logout()))
		if(pawn.ai_controller == src)
			pawn.ai_controller = null
		pawn = null
	blackboard.Remove(BB_MY_PAWN)

/datum/ai_controller/proc/on_pawn_death(mob/living/user, body_destroyed)
	set_ai_status(AI_STATUS_OFF)

/datum/ai_controller/proc/on_pawn_login(mob/user)
	if(!pawn || QDELETED(pawn))
		return
	set_ai_status(AI_STATUS_OFF)

/datum/ai_controller/proc/on_pawn_logout(mob/user)
	resume_ai()

/// Logging out or leaving a capsule must not restart an AI that is otherwise inactive.
/datum/ai_controller/proc/resume_ai()
	if(!pawn || QDELETED(pawn) || pawn.stat == DEAD || pawn.client || pawn.ai_is_parked())
		return FALSE
	set_ai_status(AI_STATUS_ON)
	return TRUE

/datum/ai_controller/proc/change_ai_movement_type(datum/ai_movement/new_movement)
	if(ai_movement)
		QDEL_NULL(ai_movement)
	ai_movement = new new_movement

/datum/ai_controller/proc/get_subsystem_for_status(status)
	if(status == AI_STATUS_ON)
		return SSai_controllers
	return null

/datum/ai_controller/proc/set_ai_status(new_status)
	if(ai_status == new_status)
		if(new_status == AI_STATUS_OFF)
			blackboard?.Remove(BB_TARGET)
			validated_target = null
		return FALSE
	wake()

	var/datum/subsystem/ai_controllers/old_subsystem = get_subsystem_for_status(ai_status)
	if(old_subsystem)
		old_subsystem.unindex_controller(src)
	else if(ai_status != AI_STATUS_OFF)
		ai_controllers_pending -= src

	var/datum/subsystem/ai_controllers/new_subsystem = get_subsystem_for_status(new_status)
	if(new_subsystem)
		new_subsystem.index_controller(src)
	else if(new_status != AI_STATUS_OFF)
		// The map loads before the subsystems start, so mapped mobs create their
		// controllers first. Wait here until the owner subsystem adopts us.
		if(!(src in ai_controllers_pending))
			ai_controllers_pending.Add(src)

	ai_status = new_status
	if(ai_status == AI_STATUS_OFF)
		// A dead/unpossessed pawn must not keep walking: the movement ticker is
		// independent of the plan tick, so stop it explicitly as well.
		if(ai_movement)
			ai_movement.stop_moving_towards(src)
		// Clear the controller's target so it won't resume a stale chase on revival.
		// Leave the mob's own target field intact.
		blackboard?.Remove(BB_TARGET)
		validated_target = null
		target_acquirer = null
		// Also resets the chase leaf's own target through reset_tick_state().
		cancel_current_plan()
	return TRUE


/datum/ai_controller/proc/initialize_behavior_tree()
	if(!behavior_nodes || !length(behavior_nodes))
		return

	var/list/temp_subtree_list = list()
	if(!isnull(behavior_nodes[BT_DESC_TYPE]))
		var/datum/bt_node/node_instance = get_or_build_node(behavior_nodes)
		if(isnull(node_instance))
			stack_trace("[type]'s behavior_nodes BT descriptor could not be built")
		else
			temp_subtree_list += node_instance
	else
		for(var/entry in behavior_nodes)
			var/datum/bt_node/node_instance = get_or_build_node(entry)
			if(isnull(node_instance))
				stack_trace("[type]'s behavior_nodes contains unknown entry: [entry]")
				continue
			temp_subtree_list += node_instance
	behavior_nodes = temp_subtree_list
	finalize_tree()

/datum/ai_controller/proc/finalize_tree()
	if(!behavior_nodes || !length(behavior_nodes))
		return
	override_slots = null
	polling_observers = null
	var/list/to_visit = behavior_nodes.Copy()
	var/index = 1
	var/datum/bt_node/ai_behavior/acquire_target/found_acquire = null
	while(index <= length(to_visit))
		var/datum/bt_node/node = to_visit[index++]
		node.finalize_node(src, to_visit)
		if(isnull(found_acquire) && istype(node, /datum/bt_node/ai_behavior/acquire_target))
			found_acquire = node
	default_acquire_node = found_acquire
	var/datum/bt_node/main_root = behavior_nodes[1]
	idle_schedule = pawn?.ai_allow_idle_schedule() && (pawn.ai_custom_idle_schedule() || istype(main_root, /datum/bt_node/ai_behavior/idle) || (istype(main_root, /datum/bt_node/composite/parallel) && main_root:stagger_secondary))
	wake()
	var/counter = 1
	for(var/datum/bt_node/root in behavior_nodes)
		counter = root.assign_execution_indices(counter)

/datum/ai_controller/proc/SelectBehaviors(seconds_per_tick)
	// Some death procs skip the parent call and never send a death event.
	src.seconds_per_tick = (isnull(seconds_per_tick) || seconds_per_tick <= 0) ? 1 : seconds_per_tick
	if(pawn && pawn.stat == DEAD)
		set_ai_status(AI_STATUS_OFF)
		return
	// Legacy ran no AI for an unconscious pawn. The status stays on because
	// nothing would switch it back when the pawn wakes.
	if(pawn?.stat)
		if(ai_movement)
			ai_movement.stop_moving_towards(src)
		return
	// The tree runs independently of Life(), so it must also stop a chase when the
	// mob becomes pacified.
	if(istype(pawn, /mob/living/simple_animal/hostile))
		var/scan_due = world.time + AI_PASS_SLACK >= next_pacified_check
		if(scan_due)
			next_pacified_check = world.time + AI_SCAN_INTERVAL
			pawn_pacified = pawn.is_pacified()
		if(pawn_pacified)
			if(ai_movement)
				ai_movement.stop_moving_towards(src)
			// Pacified mobs can wander. Otherwise a mob affected by its own aura, such as
			// the pillow, would never move.
			for(var/datum/bt_node/ai_behavior/wander/wander_root in behavior_nodes)
				wander_root.tick(src, seconds_per_tick)
			return
		// Legacy still looked for a target while INVULNERABLE, but did not move,
		// attack or smash, and never rechecked the target it had.
		if(pawn.flags & INVULNERABLE)
			if(ai_movement)
				ai_movement.stop_moving_towards(src)
			if(scan_due && default_acquire_node)
				default_acquire_node.acquire(src)
			return
	cancelled_during_tick = FALSE
	passes_run++
	next_pass_time = 0
	next_wake = INFINITY
	pass_was_running = FALSE
	if(polling_observers)
		// Polling never adds or removes observers, so no copy of the list.
		for(var/datum/bt_node/decorator/observer in polling_observers)
			observer.poll_condition(src)
	// An observer abort already cancelled the plan; do not run a half tick.
	if(cancelled_during_tick)
		cancelled_during_tick = FALSE
		return
	if(!behavior_nodes)
		return
	for(var/datum/bt_node/node in behavior_nodes)
		if(node.tick(src, seconds_per_tick) == BT_RUNNING)
			pass_was_running = TRUE
			break
		// A node can delete the pawn, and with it this controller: a decoy
		// replaces itself the moment it sees a target. Run no more roots then.
		if(!blackboard)
			return
	update_idle_schedule()

/// The idle schedule. A controller with nothing to decide between its target
/// search and its next timed action (no target, nothing RUNNING, no path being
/// walked) is not passed again until the earliest deadline a leaf asked for
/// (request_wake(): the finder's next slot, the wander step, idle work), and at
/// the latest after BT_FIND_TARGET_RATE. The subsystem hands the next pass the
/// real time since this one, so every timer, interval and chance keeps its
/// rate. Anything outside the tree that changes what the controller should do
/// calls wake().
/datum/ai_controller/proc/update_idle_schedule()
	if(!idle_schedule || pass_was_running || cancelled_during_tick || blackboard[BB_TARGET])
		return
	if(pawn?.ai_custom_idle_schedule())
		var/custom = pawn.ai_idle_next_pass(src)
		if(custom)
			next_pass_time = custom
		return
	if(ai_movement && (ai_movement.has_path(src) || (src in ai_movement_active)))
		return
	next_pass_time = min(next_wake, world.time + idle_pass_cap)

/// TRUE while the controller is on but the subsystem is not passing it: its z
/// level has no client, or it floats in space with nobody near (see
/// SSai_controllers). A mob whose needs only its tree can meet (a complex
/// animal's hunger) holds them still meanwhile.
/datum/ai_controller/proc/is_stalled()
	return ai_status == AI_STATUS_ON && world.time - last_select_behaviors_time > AI_STALLED_AFTER

/// Lets a leaf ask for a pass by `time` (world.time) while the controller is on
/// the idle schedule.
/datum/ai_controller/proc/request_wake(time)
	if(time < next_wake)
		next_wake = time

/// Puts the controller back on every pass, from the next one on: something
/// outside the tree changed what it should do (a target handed over, damage, a
/// mode switch, a status change).
/datum/ai_controller/proc/wake()
	next_pass_time = 0

/datum/ai_controller/proc/cancel_current_plan()
	active_execution_index = 0
	cancelled_during_tick = TRUE
	reset_bt_tick_states()

/datum/ai_controller/proc/reset_bt_tick_states()
	if(!behavior_nodes)
		return
	for(var/datum/bt_node/root in behavior_nodes)
		root.reset_subtree_tick_states()

/datum/ai_controller/proc/resolve_node_children(datum/bt_node/node)
	if(istype(node, /datum/bt_node/composite))
		var/datum/bt_node/composite/comp = node
		if(!comp.children_typepaths || !length(comp.children_typepaths) || (comp.children && length(comp.children)))
			return
		var/list/resolved_children = list()
		for(var/child_type in comp.children_typepaths)
			var/list/config = comp.children_typepaths[child_type]
			var/datum/bt_node/child = resolve_child_node(child_type, config)
			if(isnull(child))
				stack_trace("BT composite [node.type] references unknown child type [child_type]")
				continue
			resolved_children += child
		comp.children = resolved_children
	else if(istype(node, /datum/bt_node/decorator))
		var/datum/bt_node/decorator/dec = node
		if(isnull(dec.child_typepath) || !isnull(dec.child))
			return
		dec.child = resolve_child_node(dec.child_typepath, null)
		if(isnull(dec.child))
			stack_trace("BT decorator [node.type] references unknown child type [dec.child_typepath]")
	else if(istype(node, /datum/bt_node/subtree))
		var/datum/bt_node/subtree/sub = node
		if(!isnull(sub.behavior_nodes) && isnull(sub.root))
			sub.root = build_node_from_descriptor(sub.behavior_nodes)
		else if(!isnull(sub.behavior_tree_json) && isnull(sub.root))
			var/list/raw_desc = json_decode(file2text(file(BT_COMPILED_PATH(sub.behavior_tree_json))))
			if(raw_desc)
				sub.root = build_node_from_descriptor(json_to_descriptor(raw_desc))

/// Always creates a fresh instance regardless of whether config is provided.
/datum/ai_controller/proc/resolve_child_node(child_type, list/config)
	if(!ispath(child_type, /datum/bt_node))
		return null
	var/datum/bt_node/child = new child_type
	if(config)
		child.configure(config)
	resolve_node_children(child)
	return child

/datum/ai_controller/proc/get_or_build_node(entry)
	if(ispath(entry))
		if(!ispath(entry, /datum/bt_node))
			stack_trace("get_or_build_node() received non-BT typepath: [entry]")
			return null
		var/datum/bt_node/node = new entry
		resolve_node_children(node)
		return node
	if(islist(entry))
		return build_node_from_descriptor(entry)
	stack_trace("get_or_build_node() received unexpected entry type: [entry]")
	return null

/datum/ai_controller/proc/build_node_from_descriptor(list/desc)
	var/node_type = desc[BT_DESC_TYPE]
	if(!ispath(node_type, /datum/bt_node))
		stack_trace("BT descriptor has invalid node type: [node_type]")
		return null

	var/datum/bt_node/node = new node_type
	var/list/config = desc.Copy()
	config -= BT_DESC_TYPE
	config -= BT_DESC_CHILDREN
	config -= BT_DESC_OVERRIDE_ID
	node.configure(config)

	if(istype(node, /datum/bt_node/subtree) && !isnull(desc[BT_DESC_OVERRIDE_ID]))
		var/datum/bt_node/subtree/sub = node
		sub.override_id = desc[BT_DESC_OVERRIDE_ID]

	if(!isnull(desc[BT_DESC_CHILDREN]))
		node.set_descriptor_children(desc[BT_DESC_CHILDREN], src)

	resolve_node_children(node)
	return node

/datum/ai_controller/proc/load_tree_from_json(path)
	var/list/desc = json_decode(file2text(file(path)))
	if(!desc)
		return null
	return build_node_from_descriptor(json_to_descriptor(desc))

/// Typepaths arrive as strings from the compiler and are resolved with text2path().
/datum/ai_controller/proc/json_to_descriptor(list/desc)
	if(!islist(desc))
		return desc
	var/list/converted = list()
	for(var/key in desc)
		var/value = desc[key]
		if(key == BT_DESC_TYPE && istext(value))
			converted[key] = text2path(value)
		else if(key == BT_DESC_CHILDREN && islist(value))
			var/list/children = list()
			for(var/child in value)
				// `+=` would flatten the child descriptor list; append it whole.
				children.len++
				children[children.len] = json_to_descriptor(child)
			converted[key] = children
		else if(istext(value) && copytext(value, 1, 2) == "/")
			converted[key] = text2path(value)
		else
			converted[key] = value
	return converted

/// Runs the tree's target finder once and returns the stored target: a stored
/// target is re-checked (and dropped when invalid), then a search runs if none
/// is left, or if the default finder outranks the one that stored the target
/// (then a find replaces it). Gameplay code (hostile FindTarget(), damage) uses this when it needs
/// an answer immediately; it does not wait for the finder's once-a-second slot
/// and does not move that slot.
/datum/ai_controller/proc/find_target_now()
	if(ai_status == AI_STATUS_OFF || pawn?.stat)
		return null
	wake()
	if(!default_acquire_node)
		return blackboard[BB_TARGET]
	default_acquire_node.acquire(src, TRUE)
	return blackboard[BB_TARGET]

/// Legacy Life() chose between backing off and closing in once per action interval.
/datum/ai_controller/proc/backing_off(atom/threat, retreat_distance)
	var/datum/weakref/threat_ref = makeweakref(threat)
	if(blackboard[BB_RETREAT_THREAT] != threat_ref || world.time + AI_PASS_SLACK >= blackboard[BB_RETREAT_RECHECK])
		blackboard[BB_RETREAT_THREAT] = threat_ref
		blackboard[BB_RETREAT_RECHECK] = world.time + AI_ACTION_INTERVAL
		blackboard[BB_RETREATING] = get_dist(pawn, threat) <= retreat_distance
	return blackboard[BB_RETREATING]

/// TRUE when the stored target was found by a finder that the tree's default
/// finder outranks (bt_target_finders(preempt = TRUE)): the pawn is busy with
/// something like foraging, not fighting, so damage should look for the
/// attacker as it does for an idle pawn.
/datum/ai_controller/proc/stored_target_outranked(key = BB_TARGET)
	if(!blackboard[key] || !default_acquire_node)
		return FALSE
	return default_acquire_node.outranks(get_target_validator(key))

/// Returns the acquire leaf that owns the validity rules of the target under `key`, or null.
/datum/ai_controller/proc/get_target_validator(key = BB_TARGET)
	var/datum/bt_node/ai_behavior/acquire_target/validator = target_acquirer
	if(!validator || QDELETED(validator))
		validator = default_acquire_node
	if(!validator || QDELETED(validator) || validator.target_key != key)
		return null
	return validator

/// Reuses a recent check, but a deleted target is rejected at once.
/datum/ai_controller/proc/is_target_still_valid_paced(atom/existing, key = BB_TARGET)
	if(!existing || QDELETED(existing))
		return FALSE
	if(existing == validated_target && world.time + AI_PASS_SLACK < validated_at + AI_SCAN_INTERVAL)
		return TRUE
	if(!is_target_still_valid(existing, key))
		validated_target = null
		return FALSE
	validated_target = existing
	validated_at = world.time
	return TRUE

/datum/ai_controller/proc/is_target_still_valid(atom/existing, key = BB_TARGET)
	if(!existing || QDELETED(existing))
		return FALSE
	var/datum/bt_node/ai_behavior/acquire_target/validator = get_target_validator(key)
	if(!validator)
		return TRUE
	return validator.is_still_valid(src, existing)

/// Used by movement to stop a chase that outlived its target.
/datum/ai_controller/proc/is_chase_goal_valid(atom/goal)
	var/atom/tracked = blackboard[BB_TARGET]
	if(!tracked || (goal != tracked && goal != tracked.loc))
		return TRUE
	return is_target_still_valid_paced(tracked, BB_TARGET)

/datum/ai_controller/proc/blackboard_key_exists(key)
	var/datum/key_value = blackboard[key]
	if(isdatum(key_value))
		return !QDELETED(key_value)
	if(islist(key_value))
		return length(key_value) > 0
	return !!key_value

/datum/ai_controller/proc/set_blackboard_key(key, value)
	blackboard[key] = value
	wake()

/datum/ai_controller/proc/clear_blackboard_key(key)
	if(key == BB_TARGET)
		validated_target = null
	blackboard.Remove(key)
	wake()

/mob/living
	var/datum/ai_controller/ai_controller = null

/// Mobs that already wander in ai_action_due() should set wander_root to FALSE.
/mob/living/proc/set_ai_tree(var/tree_type, wander_root = TRUE)
	var/datum/ai_controller/controller = new(src)
	controller.behavior_nodes = list(tree_type)
	if(wander_root && istype(src, /mob/living/simple_animal))
		controller.behavior_nodes += /datum/bt_node/ai_behavior/wander
	controller.initialize_behavior_tree()
	return controller

/mob/living/proc/ai_target_acquired(atom/target)
	return

/mob/living/proc/ai_target_lost(atom/target)
	return

/// Lets a mob pick its target before scoring, as vox raiders do for cash.
/mob/living/simple_animal/hostile/proc/ai_preferred_target(list/candidates)
	return null

/mob/living/proc/ai_is_parked()
	return istype(loc, /obj/item/device/mobcapsule)

/// Defaults to a normal attack; mobs with a special kill (the cat's splat) override it.
/mob/living/proc/ai_hunt_kill(atom/target)
	if(target)
		UnarmedAttack(target)
	return TRUE

/// Whether the AI may walk the pawn towards `target` now; Goto() overrides become this.
/mob/living/proc/ai_may_move(atom/target)
	return TRUE

/// Delay between steps in deciseconds.
/mob/living/proc/ai_step_delay()
	return AI_DEFAULT_MOVE_DELAY

/// Hostiles chased with Goto(target, move_to_delay) and retreated with
/// walk_away(src, target, retreat_distance, move_to_delay): one step per
/// move_to_delay deciseconds.
/mob/living/simple_animal/hostile/ai_step_delay()
	return move_to_delay > 0 ? move_to_delay : ..()

/// Complex animals walked with walk_to(src, target, 0, movespeed).
/mob/living/simple_animal/complex/ai_step_delay()
	return movespeed > 0 ? movespeed : ..()

/// TRUE for mobs that decide their own idle schedule (ai_idle_next_pass()):
/// complex animals, whose tree is not a finder parallel.
/mob/living/proc/ai_custom_idle_schedule()
	return FALSE

/// For ai_custom_idle_schedule() mobs: world.time of the next pass after an idle
/// pass, or 0 to stay on every pass.
/mob/living/proc/ai_idle_next_pass(datum/ai_controller/controller)
	return 0

/// FALSE for mobs whose tree must be passed every 0.25 s even while idle (see
/// /datum/ai_controller/proc/update_idle_schedule()).
/mob/living/proc/ai_allow_idle_schedule()
	return TRUE

/mob/living/proc/ai_get_follow_target()
	return null

/// Called from the idle_work leaf in a background context, so it may sleep.
/mob/living/proc/ai_idle_work()
	return

/mob/living/proc/ai_wants_food()
	return FALSE

/// The one snack a pawn that wants no food still goes for.
/mob/living/proc/ai_craved_food()
	return null

/// Zero means never. Mobs with unreachable targets override this.
/mob/living/proc/ai_get_chase_timeout()
	return 0

/mob/living/proc/ai_beg_for_food(atom/target, mob/living/holder)
	return

/mob/living/proc/ai_has_target()
	return ai_controller && ai_controller.blackboard && ai_controller.blackboard[BB_TARGET]
