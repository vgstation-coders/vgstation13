// Behavior tree composites (sequence, selector, subplan, parallel).
// Ported from tgstation/tgstation (code/datums/ai/_ai_bt_composites.dm).

/// Base composite node. Holds an ordered list of child bt_node instances.
/datum/bt_node/composite
	/// Typepaths of child nodes declared on the type. Resolved to instances at tree construction.
	var/list/children_typepaths = null
	/// Resolved child instances. Populated at tree construction. Do not set directly.
	var/list/children = null

/datum/bt_node/composite/Destroy()
	QDEL_LIST(children)
	return ..()

/datum/bt_node/composite/get_children()
	return children

/datum/bt_node/composite/finalize_node(datum/ai_controller/controller, list/to_visit)
	..()
	if(!children)
		return
	to_visit += children

/datum/bt_node/composite/set_descriptor_children(list/children_descs, datum/ai_controller/controller)
	var/list/resolved = list()
	for(var/child_entry in children_descs)
		var/datum/bt_node/child_node = controller.get_or_build_node(child_entry)
		if(!isnull(child_node))
			resolved += child_node
	children = resolved

/datum/bt_node/composite/collect_reset_children(list/to_visit)
	if(children)
		to_visit += children

/datum/bt_node/composite/assign_execution_indices(counter)
	execution_index = counter
	counter++
	for(var/datum/bt_node/child in children)
		counter = child.assign_execution_indices(counter)
	last_execution_index = counter - 1
	return counter

/**
 * Sequence node: ticks children in order.
 * Returns BT_FAILURE on the first child failure.
 * Returns BT_RUNNING on the first child returning BT_RUNNING (stops further evaluation).
 * Returns BT_SUCCESS only if all children succeed.
 *
 * Resumes from the last RUNNING child index rather than restarting from child 1.
 */
/datum/bt_node/composite/sequence
	/// Index of the child that last returned BT_RUNNING.
	var/running_child_index = 0

/datum/bt_node/composite/sequence/tick(datum/ai_controller/controller, seconds_per_tick)
	var/result = BT_SUCCESS
	var/start = running_child_index || 1
	for(var/i in start to length(children))
		var/datum/bt_node/child = children[i]
		var/child_result = child.tick(controller, seconds_per_tick)
		if(controller.cancelled_during_tick)
			return BT_FAILURE
		if(child_result != BT_SUCCESS)
			result = child_result
			if(child_result == BT_RUNNING)
				running_child_index = i
			else
				running_child_index = 0
			return result

	running_child_index = 0
	return result

/datum/bt_node/composite/sequence/reset_tick_state()
	. = ..()
	running_child_index = 0

/**
 * Selector node: ticks children in order.
 * Returns the first non-BT_FAILURE result (BT_SUCCESS or BT_RUNNING), stopping further evaluation.
 * Returns BT_FAILURE only if all children fail.
 *
 * Resumes from the last RUNNING child index rather than restarting from child 1.
 */
/datum/bt_node/composite/selector
	/// Index of the child that last returned BT_RUNNING.
	var/running_child_index = 0

/datum/bt_node/composite/selector/tick(datum/ai_controller/controller, seconds_per_tick)
	var/result = BT_FAILURE
	var/start = running_child_index || 1
	for(var/i in start to length(children))
		var/datum/bt_node/child = children[i]
		var/child_result = child.tick(controller, seconds_per_tick)
		if(controller.cancelled_during_tick)
			return BT_FAILURE
		if(child_result != BT_FAILURE)
			result = child_result
			if(child_result == BT_RUNNING)
				running_child_index = i
			else
				running_child_index = 0
			return result

	running_child_index = 0
	return result

/datum/bt_node/composite/selector/reset_tick_state()
	. = ..()
	running_child_index = 0

/**
 * Subplan node: runs a child and applies configurable restart policies when it completes
 * instead of propagating completion directly.
 */
/datum/bt_node/composite/subplan
	/// BT_SUBPLAN_SUCCEED_ON_SUCCESS: propagate success (default). BT_SUBPLAN_LOOP_ON_SUCCESS: restart.
	var/success_policy = BT_SUBPLAN_SUCCEED_ON_SUCCESS
	/// BT_SUBPLAN_FAIL_ON_FAILURE: propagate failure (default). BT_SUBPLAN_LOOP_ON_FAILURE: restart.
	var/failure_policy = BT_SUBPLAN_FAIL_ON_FAILURE
	/// Minimum delay before ticking again after a loop policy restarts the child. 0 = immediate.
	var/loop_delay = 0
	/// world.time when this subplan is next allowed to tick after a loop restart.
	var/next_loop_time = 0

/datum/bt_node/composite/subplan/tick(datum/ai_controller/controller, seconds_per_tick)
	if(loop_delay > 0 && next_loop_time > world.time)
		return BT_RUNNING

	var/datum/bt_node/child = children && children[1]
	if(isnull(child))
		next_loop_time = 0
		return BT_FAILURE

	var/child_result = child.tick(controller, seconds_per_tick)
	if(controller.cancelled_during_tick)
		return BT_FAILURE

	if(child_result == BT_RUNNING)
		return BT_RUNNING

	if(child_result == BT_FAILURE)
		if(failure_policy == BT_SUBPLAN_LOOP_ON_FAILURE)
			child.reset_tick_state()
			if(loop_delay > 0)
				next_loop_time = world.time + loop_delay
			return BT_RUNNING
		next_loop_time = 0
		return BT_FAILURE

	if(success_policy == BT_SUBPLAN_LOOP_ON_SUCCESS)
		child.reset_tick_state()
		if(loop_delay > 0)
			next_loop_time = world.time + loop_delay
		return BT_RUNNING
	next_loop_time = 0
	return BT_SUCCESS

/datum/bt_node/composite/subplan/reset_tick_state()
	. = ..()
	next_loop_time = 0

/datum/bt_node/composite/subplan/set_descriptor_children(list/children_descs, datum/ai_controller/controller)
	..()
	if(length(children) > 1)
		var/datum/bt_node/composite/sequence/legacy_subplan_sequence = new
		legacy_subplan_sequence.children = children
		children = list(legacy_subplan_sequence)

/**
 * Parallel node: ticks ALL children every planning cycle, regardless of intermediate results.
 * Success and failure are determined by the configurable success_policy and failure_policy.
 */
/datum/bt_node/composite/parallel
	/// BT_PARALLEL_SUCCESS_CHILD_ONE: succeed when child 1 succeeds (default).
	/// BT_PARALLEL_SUCCESS_ALL: succeed only when all children succeed.
	var/success_policy = BT_PARALLEL_SUCCESS_CHILD_ONE
	/// BT_PARALLEL_FAILURE_CHILD_ONE: fail when child 1 fails (default).
	/// BT_PARALLEL_FAILURE_ANY: fail when any child fails.
	var/failure_policy = BT_PARALLEL_FAILURE_CHILD_ONE
	/// If TRUE, children 2+ that complete are reset and reticked.
	var/repeat_secondary = FALSE
	/// Minimum delay before a repeat_secondary child can be re-ticked after completing.
	var/repeat_secondary_delay = 0
	/// world.time values for when each secondary child is next allowed to tick.
	var/list/secondary_ready_at = null
	/// If TRUE, when child 1 finishes (non-RUNNING), all children 2+ are cancelled and the parallel returns child 1's result.
	var/finish_on_primary = FALSE
	/// vg: if TRUE, the delayed secondaries start at a spread phase instead of on
	/// the first tick, and pick a new one after the parallel was not ticked for a
	/// whole delay (its z level had no client, the pawn was pacified). Mobs woken
	/// together then run their once-a-second target search on different passes.
	var/stagger_secondary = FALSE
	/// TRUE once the first phase was picked. A plan cancel clears
	/// secondary_ready_at; the secondaries then run on the next tick, as before.
	var/secondary_phase_seeded = FALSE
	/// Children 2+ that returned RUNNING on their last tick (index -> TRUE).
	/// finish_on_primary only has something to cancel in those: a child that
	/// finished was reset when it finished, and one that was not ticked holds no
	/// running state, so the other subtrees are not walked on every pass.
	var/list/secondary_running = null
	/// vg: if TRUE, a hostile pawn whose search_objects is on repeats the
	/// secondaries every AI_ACTION_INTERVAL instead (its old Life() search rate);
	/// with search_objects off the delay is repeat_secondary_delay again.
	var/object_search_rate = FALSE

/// The repeat delay in force for the controller's pawn.
/datum/bt_node/composite/parallel/proc/current_secondary_delay(datum/ai_controller/controller)
	if(object_search_rate)
		var/mob/living/simple_animal/hostile/hostile_pawn = controller.pawn
		if(istype(hostile_pawn) && hostile_pawn.search_objects)
			return max(repeat_secondary_delay, AI_ACTION_INTERVAL)
	return repeat_secondary_delay

/// Phase counter shared by every staggered parallel: consecutive picks land on
/// consecutive controller passes, so a group of mobs spreads evenly.
var/bt_parallel_phase_counter = 0

/// Returns the delay (deciseconds) before a staggered secondary first runs: a
/// whole number of controller passes inside one repeat_secondary_delay.
/datum/bt_node/composite/parallel/proc/next_secondary_phase()
	var/slots = max(1, round(repeat_secondary_delay / (SS_WAIT_AI_CONTROLLERS)))
	bt_parallel_phase_counter = (bt_parallel_phase_counter + 1) % slots
	return bt_parallel_phase_counter * (SS_WAIT_AI_CONTROLLERS)

/datum/bt_node/composite/parallel/tick(datum/ai_controller/controller, seconds_per_tick)
	var/succeeded = 0
	var/failed = 0
	var/primary_result
	if(stagger_secondary)
		// The idle schedule waits at most this long between passes.
		controller.idle_pass_cap = current_secondary_delay(controller)
	var/seed_phase = stagger_secondary && !secondary_phase_seeded
	if(seed_phase)
		secondary_phase_seeded = TRUE

	for(var/i in 1 to length(children))
		var/datum/bt_node/child = children[i]

		if(i > 1 && repeat_secondary && repeat_secondary_delay > 0)
			if(!secondary_ready_at)
				// One slot per child, indexed by child number.
				secondary_ready_at = new /list(length(children))
			var/ready_at = secondary_ready_at[i]
			// A pawn that stopped searching for objects (it was hit) is back on
			// the short delay from now on, not after the long one runs out.
			if(object_search_rate && ready_at)
				var/delay_now = current_secondary_delay(controller)
				if(ready_at > world.time + delay_now)
					ready_at = world.time + delay_now
					secondary_ready_at[i] = ready_at
			if(stagger_secondary && (isnull(ready_at) ? seed_phase : ready_at + repeat_secondary_delay < world.time))
				ready_at = world.time + next_secondary_phase()
				secondary_ready_at[i] = ready_at
			// The pass nearest the deadline runs it (AI_PASS_SLACK): against an
			// exact deadline a 1 s repeat would slip to every 1.25 s.
			if(ready_at && ready_at > world.time + AI_PASS_SLACK)
				// An idle controller must still be passed when this slot is due.
				controller.request_wake(ready_at)
				continue

		var/child_result = child.tick(controller, seconds_per_tick)
		if(controller.cancelled_during_tick)
			return BT_FAILURE

		if(i == 1)
			primary_result = child_result
			if(child_result == BT_SUCCESS)
				succeeded++
			else if(child_result == BT_FAILURE)
				failed++
		else if(repeat_secondary && child_result != BT_RUNNING)
			child.reset_tick_state()
			if(repeat_secondary_delay > 0)
				if(!secondary_ready_at)
					secondary_ready_at = new /list(length(children))
				secondary_ready_at[i] = world.time + current_secondary_delay(controller)
				controller.request_wake(secondary_ready_at[i])
		else
			if(child_result == BT_SUCCESS)
				succeeded++
			else if(child_result == BT_FAILURE)
				failed++
		if(i > 1)
			if(child_result == BT_RUNNING)
				if(!secondary_running)
					secondary_running = list()
				secondary_running["[i]"] = TRUE
			else if(secondary_running)
				secondary_running -= "[i]"

	if(finish_on_primary && primary_result != BT_RUNNING)
		if(repeat_secondary)
			// Only a secondary still RUNNING holds state to cancel.
			if(length(secondary_running))
				for(var/key in secondary_running.Copy())
					var/datum/bt_node/child = children[text2num(key)]
					child.reset_subtree_tick_states()
				secondary_running = null
		else
			for(var/i in 2 to length(children))
				var/datum/bt_node/child = children[i]
				child.reset_subtree_tick_states()
		return primary_result

	if((failure_policy == BT_PARALLEL_FAILURE_CHILD_ONE && primary_result == BT_FAILURE) || \
			(failure_policy == BT_PARALLEL_FAILURE_ANY && failed > 0))
		return BT_FAILURE
	if((success_policy == BT_PARALLEL_SUCCESS_CHILD_ONE && primary_result == BT_SUCCESS) || \
			(success_policy == BT_PARALLEL_SUCCESS_ALL && succeeded == length(children)))
		return BT_SUCCESS
	return BT_RUNNING

/datum/bt_node/composite/parallel/reset_tick_state()
	. = ..()
	secondary_ready_at = null
	secondary_running = null
