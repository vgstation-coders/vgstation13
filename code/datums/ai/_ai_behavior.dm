// Ported from tgstation/tgstation (code/datums/ai/_ai_behavior.dm).

/datum/bt_node/ai_behavior
	var/time_between_perform = 0
	var/running = FALSE
	var/next_perform_time = 0
	/// TRUE when the last perform() failed and we are waiting out next_perform_time to say we failed.
	var/failed_last_perform = FALSE
	var/async_running = FALSE
	var/async_result = null
	/// Bumped on start/cancel so a stale background action is ignored.
	var/async_token = 0

/datum/bt_node/ai_behavior/get_status_marker()
	if(running)
		return "*"
	return ..()

/// During a delay, return BT_RUNNING until the delay expires, or BT_FAILURE if the
/// last call failed. Return BT_RUNNING while a background action is in progress
/// rather than starting it again.
/datum/bt_node/ai_behavior/tick(datum/ai_controller/controller, seconds_per_tick)
	var/previous_execution_index = controller.ticking_execution_index
	controller.ticking_execution_index = execution_index

	if(next_perform_time > world.time)
		if(!running && failed_last_perform)
			controller.ticking_execution_index = previous_execution_index
			return BT_FAILURE
		controller.active_execution_index = execution_index
		controller.ticking_execution_index = previous_execution_index
		return BT_RUNNING

	if(!running)
		if(!setup(controller))
			controller.ticking_execution_index = previous_execution_index
			return BT_FAILURE
		running = TRUE

	if(!isnull(async_result))
		var/final_result = async_result
		async_result = null
		finish_action(controller, final_result == BT_SUCCESS)
		controller.ticking_execution_index = previous_execution_index
		return final_result
	if(async_running)
		if(!controller.cancelled_during_tick)
			controller.active_execution_index = execution_index
		controller.ticking_execution_index = previous_execution_index
		return BT_RUNNING

	var/process_flags = perform(seconds_per_tick, controller)

	if(process_flags & AI_BEHAVIOR_ASYNC)
		start_async(controller, seconds_per_tick)
		if(!controller.cancelled_during_tick)
			controller.active_execution_index = execution_index
		controller.ticking_execution_index = previous_execution_index
		return BT_RUNNING
	if(process_flags & AI_BEHAVIOR_DELAY)
		next_perform_time = world.time + get_cooldown(controller)
	if(process_flags & AI_BEHAVIOR_SUCCEEDED)
		failed_last_perform = FALSE
		finish_action(controller, TRUE)
		controller.ticking_execution_index = previous_execution_index
		return BT_SUCCESS
	if(process_flags & AI_BEHAVIOR_FAILED)
		failed_last_perform = TRUE
		finish_action(controller, FALSE)
		controller.ticking_execution_index = previous_execution_index
		return BT_FAILURE

	if(!controller.cancelled_during_tick)
		controller.active_execution_index = execution_index
	controller.ticking_execution_index = previous_execution_index
	return BT_RUNNING

/datum/bt_node/ai_behavior/proc/get_cooldown(datum/ai_controller/controller)
	return time_between_perform

/// Return FALSE to abort (the node returns BT_FAILURE).
/datum/bt_node/ai_behavior/proc/setup(datum/ai_controller/controller)
	return TRUE

/// Return AI_BEHAVIOR_* flags. Use async_perform() for work that must sleep.
/datum/bt_node/ai_behavior/proc/perform(seconds_per_tick, datum/ai_controller/controller)
	return AI_BEHAVIOR_INSTANT

/// Called when the behavior finishes (succeeded or failed). Subtypes should call ..().
/datum/bt_node/ai_behavior/proc/finish_action(datum/ai_controller/controller, succeeded)
	SHOULD_CALL_PARENT(TRUE)
	running = FALSE
	// Invalidate any in-flight background action; its result must not leak into
	// the next activation of this leaf.
	async_token++
	async_running = FALSE
	async_result = null

/// Override for actions that may sleep (do_after and friends). Runs in its own
/// background context; return AI_BEHAVIOR_SUCCEEDED/FAILED at the end.
/datum/bt_node/ai_behavior/proc/async_perform(seconds_per_tick, datum/ai_controller/controller)
	return AI_BEHAVIOR_SUCCEEDED

/datum/bt_node/ai_behavior/proc/start_async(datum/ai_controller/controller, seconds_per_tick)
	async_running = TRUE
	async_result = null
	async_token++
	var/token = async_token
	spawn(0)
		run_async(controller, seconds_per_tick, token)

/datum/bt_node/ai_behavior/proc/run_async(datum/ai_controller/controller, seconds_per_tick, token)
	var/result = async_perform(seconds_per_tick, controller)
	if(QDELETED(src) || token != async_token)
		return
	async_running = FALSE
	async_result = (result & AI_BEHAVIOR_SUCCEEDED) ? BT_SUCCESS : BT_FAILURE

/datum/bt_node/ai_behavior/reset_tick_state()
	if(running)
		finish_action(owning_controller, FALSE)
	..()
