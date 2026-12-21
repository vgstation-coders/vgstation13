// Ported from tgstation/tgstation (code/datums/ai/_ai_bt_node.dm).

/datum/bt_node
	/// Pre-order depth-first index of this node in the tree. Assigned by assign_execution_indices().
	var/execution_index = 0
	/// Index of the last descendant node in this subtree. Equal to execution_index for leaves.
	var/last_execution_index = 0
	var/datum/ai_controller/owning_controller = null

/// Use async_perform() for actions that need to sleep.
/datum/bt_node/proc/tick(datum/ai_controller/controller, seconds_per_tick)
	return BT_FAILURE

/datum/bt_node/proc/reset_tick_state()
	return

/datum/bt_node/proc/reset_subtree_tick_states()
	var/list/to_visit = list(src)
	var/index = 1
	while(index <= length(to_visit))
		var/datum/bt_node/node = to_visit[index++]
		node.reset_tick_state()
		node.collect_reset_children(to_visit)

/datum/bt_node/proc/assign_execution_indices(counter)
	execution_index = counter
	last_execution_index = counter
	return counter + 1

/datum/bt_node/proc/configure(list/config)
	for(var/var_name in config)
		vars[var_name] = config[var_name]

/datum/bt_node/proc/get_children()
	return null

/datum/bt_node/proc/find_by_index(target_index)
	if(execution_index == target_index)
		return src
	var/list/ch = get_children()
	if(!ch)
		return null
	for(var/datum/bt_node/child in ch)
		var/found = child.find_by_index(target_index)
		if(found)
			return found
	return null

/datum/bt_node/proc/finalize_node(datum/ai_controller/controller, list/to_visit)
	owning_controller = controller

/datum/bt_node/proc/set_descriptor_children(list/children_descs, datum/ai_controller/controller)
	return

/datum/bt_node/proc/get_status_marker()
	return "o"

/datum/bt_node/proc/collect_reset_children(list/to_visit)
	return

/datum/bt_node/Destroy()
	owning_controller = null
	return ..()
