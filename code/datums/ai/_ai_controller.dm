// Behavior tree controller for the behavior tree port.
//
// Owns the blackboard, the resolved tree, target lifecycle, sentience, movement
// and the subsystem status. See code/datums/ai/README.md.
//
// Ported from tgstation/tgstation (code/datums/ai/_ai_controller.dm).

/datum/ai_controller
	/// The mob this controller is controlling. May be null in isolated tree tests.
	var/mob/living/pawn = null
	/// Associative list of data the AI knows and behaviors consume.
	var/alist/blackboard = alist()
	/// Roots of the behavior trees this controller runs.
	var/list/behavior_nodes = null
	/// The tree's target finder (its first acquire_target leaf). Gameplay code
	/// that needs a target immediately (hostile FindTarget(), damage) runs it once
	/// instead of scanning again with the legacy pipeline, and it validates
	/// targets seeded from outside the tree (GiveTarget()).
	var/datum/bt_node/ai_behavior/acquire_target/default_acquire_node = null
	/// Runtime override slots (assoc override_id -> /datum/bt_node/subtree).
	var/list/override_slots = null
	/// Decorators that poll their condition because vg has no DCS signals.
	var/list/polling_observers = null
	/// Current AI status; only controllers not in AI_STATUS_OFF are ticked.
	var/ai_status = AI_STATUS_OFF
	/// Seconds since the previous SelectBehaviors tick. Movement uses it to keep
	/// the legacy step rate when a planning pass is delayed.
	var/seconds_per_tick = 1
	/// world.time of the previous SelectBehaviors tick; 0 right after a status change.
	var/last_bt_tick = 0
	/// is_pacified() searches for pacifying auras; its answer is cached until
	/// this world.time so a 0.25 s pass does not search four times as often.
	var/next_pacified_check = 0
	/// Cached is_pacified() answer for the hostile pawn.
	var/pawn_pacified = FALSE
	/// Movement adapter used by movement behaviors.
	var/datum/ai_movement/ai_movement = null
	/// Set by cancel_current_plan() mid-tick so composites abort the current tick loop.
	var/cancelled_during_tick = FALSE
	/// Execution index of the last leaf that returned BT_RUNNING.
	var/active_execution_index = 0
	/// Execution index of the leaf whose tick() is currently running.
	var/ticking_execution_index = 0
	/// Z bucket this controller is indexed under in its subsystem (null = none).
	var/ai_indexed_z = null
	/// The acquire_target leaf that stored the current BB_TARGET. The combat gate
	/// and chase leaves ask it whether the target is still worth chasing; null
	/// when the target was seeded from outside the tree (then
	/// default_acquire_node answers).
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
	/// The target the stored-target validation last passed for, and when. The
	/// combat gate and the chase leaf re-validate at most once per
	/// AI_SCAN_INTERVAL (the old game validated once per 2 s Life() tick).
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
	override_slots = null
	polling_observers = null
	blackboard = null
	return ..()

/// Attaches this controller to a living mob.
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
	// A pawn that already has a client is player-driven: keep the AI idle until
	// the client leaves. So is one parked before its controller was made (a
	// mining drone with a pAI slotted, a mob caught in a lazarus capsule).
	set_ai_status((new_pawn.client || new_pawn.ai_is_parked()) ? AI_STATUS_OFF : AI_STATUS_ON)
	return TRUE

/// Detaches this controller from its pawn and stops processing it.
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

/// Stops the AI when the pawn dies.
/datum/ai_controller/proc/on_pawn_death(mob/living/user, body_destroyed)
	set_ai_status(AI_STATUS_OFF)

/// Stops the AI while a client is driving the pawn.
/datum/ai_controller/proc/on_pawn_login(mob/user)
	if(!pawn || QDELETED(pawn))
		return
	set_ai_status(AI_STATUS_OFF)

/// Resumes the AI when the client leaves, unless the pawn is dead or parked.
/datum/ai_controller/proc/on_pawn_logout(mob/user)
	resume_ai()

/// Turns the AI back on after whatever switched it off ended. Returns FALSE
/// (and leaves the controller alone) while the pawn is dead or still parked.
/datum/ai_controller/proc/resume_ai()
	if(!pawn || QDELETED(pawn) || pawn.stat == DEAD || pawn.ai_is_parked())
		return FALSE
	set_ai_status(AI_STATUS_ON)
	return TRUE

/// Replaces the movement adapter. Takes a movement datum typepath.
/datum/ai_controller/proc/change_ai_movement_type(datum/ai_movement/new_movement)
	if(ai_movement)
		QDEL_NULL(ai_movement)
	ai_movement = new new_movement

/// Returns the subsystem that ticks controllers in this status, if any.
/datum/ai_controller/proc/get_subsystem_for_status(status)
	if(status == AI_STATUS_ON)
		return SSai_controllers
	return null

/// Moves the controller between the AI status lists/subsystems.
/datum/ai_controller/proc/set_ai_status(new_status)
	if(ai_status == new_status)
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
		// An idle controller keeps no target: a stale reference would pin the
		// target in memory and be chased on revive before anything revalidated
		// it. The legacy hostile `target` var is left alone (the base kept it).
		blackboard?.Remove(BB_TARGET)
		target_acquirer = null
		// Also resets the chase leaf's own target through reset_tick_state().
		cancel_current_plan()
	return TRUE


/// Builds the behavior tree roots from behavior_nodes (typepaths or descriptors).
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

/// Walks the resolved tree to set owning_controller on all nodes, populates
/// override_slots, and assigns pre-order execution indices.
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

/// Ticks the roots until one is still running.
/datum/ai_controller/proc/SelectBehaviors(seconds_per_tick)
	// Leaves call legacy procs whose rare overrides can sleep; the async action
	// path is where sleeping actions belong.
	// Safety net for death overrides that skip ..() and never fire /event/death.
	src.seconds_per_tick = (isnull(seconds_per_tick) || seconds_per_tick <= 0) ? 1 : seconds_per_tick
	if(pawn && pawn.stat == DEAD)
		set_ai_status(AI_STATUS_OFF)
		return
	// Legacy hostile Life() returned while pacified (hostile.dm:166); the
	// subsystem ticks the tree independently of Life(), so the same gate has to
	// hold here. Drop the walker too: a pawn pacified mid-chase must stop
	// instead of coasting on a path seeded before the aura appeared. is_pacified()
	// also owns the UNPACIFIABLE and NO_PACIFICATION exceptions, so they still
	// apply. Its registry keeps the no-aura case free.
	if(istype(pawn, /mob/living/simple_animal/hostile))
		if(world.time + AI_PASS_SLACK >= next_pacified_check)
			next_pacified_check = world.time + AI_SCAN_INTERVAL
			pawn_pacified = pawn.is_pacified()
		if(pawn_pacified)
			if(ai_movement)
				ai_movement.stop_moving_towards(src)
			// Legacy hostile Life() checked is_pacified() after simple_animal
			// Life() had already wandered, so a pacified mob still wandered.
			// A pacify-aura mob (the pillow) sees itself, so it is always
			// pacified and would otherwise never move.
			for(var/datum/bt_node/ai_behavior/wander/wander_root in behavior_nodes)
				wander_root.tick(src, seconds_per_tick)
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
	return ai_status == AI_STATUS_ON && world.time - last_bt_tick > AI_STALLED_AFTER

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

/// Cancels the current plan and resets every running leaf in the tree.
/datum/ai_controller/proc/cancel_current_plan()
	active_execution_index = 0
	cancelled_during_tick = TRUE
	reset_bt_tick_states()

/// Resets tick state across every root subtree.
/datum/ai_controller/proc/reset_bt_tick_states()
	if(!behavior_nodes)
		return
	for(var/datum/bt_node/root in behavior_nodes)
		root.reset_subtree_tick_states()

/// Resolves the children/child of a composite, decorator or subtree node.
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
				sub.root = build_node_from_descriptor(raw_desc)

/// Always creates a fresh instance regardless of whether config is provided.
/datum/ai_controller/proc/resolve_child_node(child_type, list/config)
	if(!ispath(child_type, /datum/bt_node))
		return null
	var/datum/bt_node/child = new child_type
	if(config)
		child.configure(config)
	resolve_node_children(child)
	return child

/// Builds a node from a typepath or a descriptor list.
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

/// Builds a node and its children from a descriptor list.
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

/// Loads and decodes a compiled behavior tree JSON file into a node tree.
/datum/ai_controller/proc/load_tree_from_json(path)
	var/list/desc = json_decode(file2text(file(path)))
	if(!desc)
		return null
	return build_node_from_descriptor(json_to_descriptor(desc))

/// Recursively converts a decoded JSON descriptor into a runtime descriptor.
/// The compiler writes DM typepaths as strings, so "type" (and any config value
/// that looks like a typepath) is resolved with text2path().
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
	wake()
	if(!default_acquire_node)
		return blackboard[BB_TARGET]
	default_acquire_node.acquire(src, TRUE)
	return blackboard[BB_TARGET]

/// TRUE when the stored target was found by a finder that the tree's default
/// finder outranks (bt_target_finders(preempt = TRUE)): the pawn is busy with
/// something like foraging, not fighting, so damage should look for the
/// attacker as it does for an idle pawn.
/datum/ai_controller/proc/stored_target_outranked(key = BB_TARGET)
	if(!blackboard[key] || !default_acquire_node)
		return FALSE
	return default_acquire_node.outranks(get_target_validator(key))

/// Returns the acquire leaf that owns the validity rules of the target under
/// `key`: the leaf that stored it, or the tree's first acquire leaf for targets
/// seeded from outside the tree. Null when no leaf is responsible for that key.
/datum/ai_controller/proc/get_target_validator(key = BB_TARGET)
	var/datum/bt_node/ai_behavior/acquire_target/validator = target_acquirer
	if(!validator || QDELETED(validator))
		validator = default_acquire_node
	if(!validator || QDELETED(validator) || validator.target_key != key)
		return null
	return validator

/// is_target_still_valid() for the per-pass callers (the combat gate, the chase
/// leaf, the walker): a target that passed is not checked again for
/// AI_SCAN_INTERVAL, as the old game validated once per 2 s Life() tick. A
/// deleted target always fails at once. The attack itself validates in full.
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

/// TRUE while the stored target is still worth chasing, by the rules of the
/// finder responsible for it (range, container exception, CanAttack()). The
/// combat gate runs it whenever the tree reaches it and chase leaves every plan
/// tick, because a blocking chase does not pass the gate again. Without a
/// responsible leaf only existence is checked.
/datum/ai_controller/proc/is_target_still_valid(atom/existing, key = BB_TARGET)
	if(!existing || QDELETED(existing))
		return FALSE
	var/datum/bt_node/ai_behavior/acquire_target/validator = get_target_validator(key)
	if(!validator)
		return TRUE
	return validator.is_still_valid(src, existing)

/// TRUE unless `goal` is the stored target (or the container it hides in) and
/// that target is no longer valid. Movement uses it to stop a chase that
/// outlived its target.
/datum/ai_controller/proc/is_chase_goal_valid(atom/goal)
	var/atom/tracked = blackboard[BB_TARGET]
	if(!tracked || (goal != tracked && goal != tracked.loc))
		return TRUE
	return is_target_still_valid_paced(tracked, BB_TARGET)

/// Returns TRUE if we have a blackboard key and it is not qdeleting.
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
	blackboard.Remove(key)
	wake()

// Attached controllers. Defined here so the AI port does not need to edit living.dm.
/mob/living
	var/datum/ai_controller/ai_controller = null

/// Creates a controller and installs a single tree on it. `tree_type` may be a
/// typepath or a descriptor list. Callers keep their own policy (pending targets,
/// tree selection); this only removes the repeated
/// new/behavior_nodes/initialize_behavior_tree block.
/// Simple animals also get the wander leaf as a second root, the tree's
/// replacement for the random step of the old Life(): it runs on every pass the
/// main tree is not RUNNING and steps only while the mob has no target and its
/// legacy `wander`/`stop_automated_movement` flags allow it. Mobs that take that
/// step themselves (ai_action_due()) pass wander_root = FALSE.
/mob/living/proc/set_ai_tree(var/tree_type, wander_root = TRUE)
	var/datum/ai_controller/controller = new(src)
	controller.behavior_nodes = list(tree_type)
	if(wander_root && istype(src, /mob/living/simple_animal))
		controller.behavior_nodes += /datum/bt_node/ai_behavior/wander
	controller.initialize_behavior_tree()
	return controller

// Hooks called by the target acquisition leaf when the controller gains or drops
// a target. Mobs override these for emotes/sounds; the leaves stay generic.
/mob/living/proc/ai_target_acquired(atom/target)
	return

/mob/living/proc/ai_target_lost(atom/target)
	return

/// The legacy Found(): a candidate the enemies source takes at once, before
/// target_rules scoring (vox raiders grab cash before fighting). Null for none.
/mob/living/simple_animal/hostile/proc/ai_preferred_target(list/candidates)
	return null

/// TRUE while something other than death or a player keeps this pawn out of
/// the AI's hands (a lazarus capsule). Mobs with their own parking states
/// (the snail's shell) extend it; resume_ai() refuses while it is TRUE.
/mob/living/proc/ai_is_parked()
	return istype(loc, /obj/item/device/mobcapsule)

/// Called by the hunt leaf when the pawn reaches its prey. Defaults to a normal
/// attack; mobs with a special kill (the cat's splat) override it.
/mob/living/proc/ai_hunt_kill(atom/target)
	if(target)
		UnarmedAttack(target)
	return TRUE

/// Deciseconds between two steps of the controller's walker. Defaults to the
/// legacy delay the mob walked with before the port; see overrides.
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

/// Returns the mob this pawn follows (pets and chickens with a master).
/mob/living/proc/ai_get_follow_target()
	return null

/// Runs one unit of idle work (nurse spiders spin webs and lay eggs). Called
/// from the idle_work leaf in a background context, so it may sleep.
/mob/living/proc/ai_idle_work()
	return

/// TRUE when the pawn is hungry enough for the food target source to look for
/// snacks. Defaults to never; pets override it.
/mob/living/proc/ai_wants_food()
	return FALSE

/// Seconds the move_to_target leaf should chase one target before giving up.
/// Zero means never. Mobs with unreachable targets override this.
/mob/living/proc/ai_get_chase_timeout()
	return 0

/// Called by fetch_food when the snack is held by a human and the pawn would beg
/// instead of eating it. Mobs override this for their own line/emote.
/mob/living/proc/ai_beg_for_food(atom/target, mob/living/holder)
	return

/// TRUE when this controller currently has a blackboard target. Mobs use it to
/// drive visual state that the legacy AI keyed off `stance` (nazi gun overlays).
/mob/living/proc/ai_has_target()
	return ai_controller && ai_controller.blackboard && ai_controller.blackboard[BB_TARGET]
