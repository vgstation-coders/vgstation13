// AI movement adapters for the behavior tree port.
// A basic pathfinding walker on top of vg's get_path_to() with a per-controller
// path cache. The full tgstation movement/cell-tracker port is still pending.
//
// Short chases in an open room use a cheap straight-line route (a few
// LinkBlockedWithAccess() checks); anything obstructed falls back to A*.
//
// Movement is stepped by SSai_movement (one tile per world tick, at the legacy
// move_to_delay rate) instead of by the planning pass: moving several steps
// inside one plan pass made pawns visibly teleport.

/datum/ai_movement
	/// controller -> list of turfs to walk through.
	var/list/paths = list()

/// Starts (or replaces) a path towards target. Returns FALSE if no path was found.
/datum/ai_movement/proc/start_moving_towards(datum/ai_controller/controller, atom/target, max_distance = AI_DEFAULT_PATH_RANGE)
	return FALSE

/// Returns TRUE when the caller should replace the stored path for this target.
/datum/ai_movement/proc/needs_repath(datum/ai_controller/controller, atom/target)
	return !has_path(controller)

/// Minimum distance to keep from a live target, in tiles. Legacy Goto()/walk_to()
/// passed the pawn's own minimum_distance, so a ranged mob stopped there instead
/// of walking into its prey. Turf and object goals (flee, escort, loot) are walked
/// to adjacency.
/datum/ai_movement/basic/proc/get_stop_distance(datum/ai_controller/controller, atom/target)
	var/mob/living/pawn = controller.pawn
	if(!isliving(target) || !istype(pawn, /mob/living/simple_animal/hostile))
		return 1
	var/mob/living/simple_animal/hostile/hostile_pawn = pawn
	if(hostile_pawn.ranged_mode() && hostile_pawn.minimum_distance > 1)
		return round(hostile_pawn.minimum_distance)
	return 1

/// Builds a cardinal straight-line route to the target and stops at the pawn's
/// own minimum distance. Returns null when anything blocks the line (wall, closed
/// airlock, window, space) so the caller can fall back to get_path_to().
/datum/ai_movement/basic/proc/try_direct_path(datum/ai_controller/controller, atom/target)
	var/mob/living/pawn = controller.pawn
	var/turf/current = get_turf(pawn)
	var/turf/goal = get_turf(target)
	if(!current || !goal || current.z != goal.z)
		return null
	if(get_dist(current, goal) > AI_DIRECT_PATH_RANGE)
		return null

	var/stop_distance = get_stop_distance(controller, target)

	var/list/path = list()
	var/guard = 0
	while(get_dist(current, goal) > stop_distance && guard++ < AI_DIRECT_PATH_RANGE)
		var/dx = goal.x - current.x
		var/dy = goal.y - current.y
		var/turf/next
		if(abs(dx) >= abs(dy) && dx)
			next = get_step(current, dx > 0 ? EAST : WEST)
		else if(dy)
			next = get_step(current, dy > 0 ? NORTH : SOUTH)
		if(!next || next.density)
			return null
		if(SSpathfinder && SSpathfinder.space_type_cache && (next.type in SSpathfinder.space_type_cache))
			return null
		if(current.LinkBlockedWithAccess(next, pawn))
			return null
		path += next
		current = next
	if(get_dist(current, goal) > stop_distance)
		return null
	return path

/// Advances at most one step if enough world time elapsed. Returns TRUE if the
/// pawn moved. Called by SSai_movement every world tick; leaves never call it.
/datum/ai_movement/proc/process(datum/ai_controller/controller)
	return FALSE

/// Stops moving and drops the stored path.
/datum/ai_movement/proc/stop_moving_towards(datum/ai_controller/controller)
	paths -= controller

/// TRUE when the last step attempt failed. Consuming it clears the flag so the
/// plan tick can retry after the tree tried another branch (smashing, fleeing).
/datum/ai_movement/proc/take_blocked(datum/ai_controller/controller)
	return FALSE

/// Returns TRUE while there are queued steps for this controller.
/datum/ai_movement/proc/has_path(datum/ai_controller/controller)
	var/list/path = paths[controller]
	return !!path && length(path) > 0

/datum/ai_movement/Destroy()
	paths = null
	return ..()

/datum/ai_movement/basic
	/// controller -> world.time of the next allowed step.
	var/list/next_step_time = list()
	/// controller -> TRUE when the last step could not be taken.
	var/list/step_blocked = list()
	/// controller -> target of an in-flight async path request.
	var/list/pending_paths = list()
	/// controller -> target the cached path was built for.
	var/list/path_targets = list()
	/// controller -> turf the cached path ends on. A path stays valid while the
	/// target is still there; re-pathing on a step count alone made a crowd
	/// recompute A* every second even against a target that had not moved.
	var/list/path_goal = list()
	/// controller -> stop distance for the cached route (tiles). Kept so the
	/// ticker can stop at the target's minimum distance even when the tree was
	/// preempted into another branch and no longer refreshes the chase.
	var/list/path_stop = list()
	/// controller -> max_distance the greedy fallback was started with, so the
	/// ticker applies the same bound when it re-issues steps.
	var/list/greedy_max_distance = list()
	/// controller -> TRUE while the cached route is the blind greedy fallback.
	/// The ticker re-issues the next greedy step itself (no plan-tick wait, which
	/// crawled at one tile per second in space), and the plan tick keeps trying
	/// for a real path because this flag forces needs_repath().
	var/list/greedy_paths = list()
	/// TRUE to slide around a crowd near the target (crowd_step()). A mob whose
	/// chase must stay on its planned route can turn it off.
	var/crowd_steps = TRUE
	/// controller -> world.time the current route was built. A live route to the
	/// same goal is rebuilt (a moving target, the greedy stand-in) at most once per
	/// AI_SCAN_INTERVAL, not on every 0.25 s pass.
	var/list/path_built_at = list()

/datum/ai_movement/basic/Destroy()
	path_targets = null
	path_goal = null
	path_stop = null
	greedy_paths = null
	path_built_at = null
	greedy_max_distance = null
	next_step_time = null
	step_blocked = null
	pending_paths = null
	return ..()

/// Delay between steps in deciseconds: the pawn's ai_step_delay(), which is the
/// delay the old game walked with (hostile Goto()/walk_away() move_to_delay,
/// complex walk_to() movespeed, ...). Those loops stepped once per `delay`
/// DECISECONDS (sleep(delay) in the hostile chase loop, BYOND walk Lag), not
/// world ticks. The floor is one world tick: a faster step than the ticker can
/// deliver would just bunch up again.
/datum/ai_movement/basic/proc/get_step_interval(datum/ai_controller/controller)
	var/mob/living/pawn = controller.pawn
	var/delay = pawn ? pawn.ai_step_delay() : AI_DEFAULT_MOVE_DELAY
	if(!(delay > 0))
		delay = AI_DEFAULT_MOVE_DELAY
	return max(world.tick_lag, delay)

/datum/ai_movement/basic/stop_moving_towards(datum/ai_controller/controller)
	path_built_at -= controller
	path_targets -= controller
	path_goal -= controller
	path_stop -= controller
	greedy_paths -= controller
	greedy_max_distance -= controller
	next_step_time -= controller
	step_blocked -= controller
	pending_paths -= controller
	ai_movement_active -= controller
	return ..()

/// True when the last step could not be taken; consuming it lets the tree fall
/// through to a branch that can clear the way instead of retrying forever.
/datum/ai_movement/basic/take_blocked(datum/ai_controller/controller)
	var/blocked = step_blocked[controller]
	step_blocked -= controller
	return !!blocked

/// Queues a real path on the pathfinder subsystem while it is saturated. The
/// greedy fallback keeps the pawn moving; on_async_path() swaps in the real path
/// if the pawn is still close enough to its start.
/datum/ai_movement/basic/proc/queue_async_path(datum/ai_controller/controller, atom/target, max_distance)
	if(pending_paths[controller] == target)
		return
	pending_paths[controller] = target
	var/datum/path_request/request = new
	request.caller = controller.pawn
	request.target = target
	request.max_distance = max_distance
	request.diagonally = FALSE
	request.cardinalize = TRUE
	request.on_finish = new /callback(src, nameof(src::on_async_path()), controller, target)
	SSpathfinder.queue_path(request)

/// Callback for a finished async path request: adopt the path when the pawn is
/// still chasing the same target and can reach its first step.
/datum/ai_movement/basic/proc/on_async_path(datum/ai_controller/controller, atom/target, list/path)
	pending_paths -= controller
	if(!controller || QDELETED(controller) || !controller.pawn)
		return
	if(!path || !length(path))
		return
	if(path_targets[controller] != target)
		return
	var/turf/first_step = path[1]
	if(!first_step || get_dist(controller.pawn, first_step) > 1)
		return // the greedy fallback moved us past the request's start
	paths[controller] = path
	path_targets[controller] = target
	path_goal[controller] = get_turf(target)
	path_stop[controller] = get_stop_distance(controller, target)
	greedy_paths -= controller
	if(!(controller in ai_movement_active))
		ai_movement_active.Add(controller)

/datum/ai_movement/basic/needs_repath(datum/ai_controller/controller, atom/target)
	if(!has_path(controller))
		return TRUE
	// A different target always invalidates the cached path.
	if(!target || path_targets[controller] != target)
		return TRUE
	// A route to this goal was built recently: keep walking it instead of
	// searching again on every pass.
	if(world.time + AI_PASS_SLACK < path_built_at[controller] + AI_SCAN_INTERVAL)
		return FALSE
	// The greedy fallback is blind and cannot route around obstacles: keep asking
	// the plan tick for a real path while it stands in, exactly like the old
	// one-step cache did. A real path accepted here clears the flag.
	if(greedy_paths[controller])
		return TRUE
	// The cached path still ends where the target is standing. Step-count based
	// repathing used to recompute A* twice a second in a crowd even when the
	// target had not moved a tile; a failed step still reports through
	// take_blocked() and rebuilds the route when the world changed.
	return get_turf(target) != path_goal[controller]

/datum/ai_movement/basic/start_moving_towards(datum/ai_controller/controller, atom/target, max_distance = 30)
	var/mob/living/pawn = controller.pawn
	if(!pawn || !target || QDELETED(target) || QDELETED(pawn))
		return FALSE
	if(!get_turf(pawn) || !get_turf(target))
		return FALSE
	// Legacy MoveToTarget() gated the chase on canmove && space_check(): a
	// stunned or stranded pawn did not start walking. Keep the same entry gate
	// so external MoveToTarget() callers cannot bypass it either.
	if(!pawn.canmove || !isturf(pawn.loc))
		return FALSE
	if(istype(pawn, /mob/living/simple_animal))
		var/mob/living/simple_animal/animal = pawn
		if(!animal.space_check())
			return FALSE
	// One movement system per mob: a legacy Goto() chase loop must not walk the
	// pawn at the same time as the ticker (wave rallies, goliath lures).
	if(istype(pawn, /mob/living/simple_animal/hostile))
		var/mob/living/simple_animal/hostile/hostile_pawn = pawn
		hostile_pawn.stop_chase()

	// Pathfinding can be unavailable while the pathfinder subsystem is still
	// starting; fall back to one greedy step instead of runtiming.
	var/list/path = try_direct_path(controller, target)
	var/datum/flowcache/slots = SSpathfinder ? SSpathfinder.mobs : null
	// get_path_to() stoplag()s until a pathfinder slot frees up, and a planning
	// tick must never sleep. If the cache is full, queue the real path on the
	// pathfinder subsystem and take the greedy fallback below meanwhile.
	if(!path || !length(path))
		if(slots && slots.run < slots.lcount)
			path = get_path_to(
				pawn,
				target,
				max_distance = max_distance,
				mintargetdist = 0,
				simulated_only = TRUE,
				skip_first = TRUE,
				diagonally = FALSE,
				cardinalize = TRUE,
			)
		else if(SSpathfinder)
			queue_async_path(controller, target, max_distance)

	if(!path || !length(path))
		// The blind fallback must not outrun the path budget either: a mob or
		// object goal beyond max_distance is out of reach, not a reason to walk
		// towards it forever (no route in space, a target on the far side of
		// the station).
		var/turf/fallback_step = exceeds_greedy_bound(pawn, target, max_distance) ? null : get_step_towards(pawn, target)
		if(!fallback_step)
			paths -= controller
			ai_movement_active -= controller
			greedy_paths -= controller
			greedy_max_distance -= controller
			return FALSE
		// No route exists (space, or the pathfinder budget is saturated): queue a
		// greedy step and let the movement ticker re-issue the next one itself.
		// Waiting for the plan tick between steps is what made an unpathable
		// chase crawl at one tile per second.
		paths[controller] = list(fallback_step)
		path_built_at[controller] = world.time
		path_targets[controller] = target
		path_goal[controller] = get_turf(target)
		path_stop[controller] = get_stop_distance(controller, target)
		greedy_paths[controller] = TRUE
		greedy_max_distance[controller] = max_distance
		if(!(controller in ai_movement_active))
			ai_movement_active.Add(controller)
		return TRUE

	paths[controller] = path
	path_built_at[controller] = world.time
	path_targets[controller] = target
	path_goal[controller] = get_turf(target)
	path_stop[controller] = get_stop_distance(controller, target)
	greedy_paths -= controller
	if(!(controller in ai_movement_active))
		ai_movement_active.Add(controller)
	return TRUE

/// TRUE when the pawn is close enough to stop walking: within `stop_distance`,
/// and for a melee stop (1) really Adjacent(), as the old code required before
/// it attacked or killed. Across a thin window or a wall corner the pawn keeps
/// walking (or the route fails) instead of standing at distance 1 forever.
/datum/ai_movement/basic/proc/goal_reached(mob/living/pawn, atom/goal, stop_distance)
	if(get_dist(pawn, goal) > stop_distance)
		return FALSE
	return stop_distance > 1 || goal.Adjacent(pawn)

/// TRUE when the blind greedy fallback should refuse this goal: it is a mob or
/// object farther away than max_distance. Turf goals are exempt because a flee
/// goal is the map edge on purpose, far beyond any path budget.
/datum/ai_movement/basic/proc/exceeds_greedy_bound(mob/living/pawn, atom/goal, max_distance)
	return !isturf(goal) && get_dist(pawn, goal) > max_distance

/// Queues the next blind greedy step toward the current goal, or returns FALSE
/// when the goal is already within the route's stop distance. Called by the
/// movement ticker so the greedy fallback keeps the legacy walking cadence
/// instead of waiting for the next planning pass.
/datum/ai_movement/basic/proc/refill_greedy_path(datum/ai_controller/controller)
	var/mob/living/pawn = controller.pawn
	var/atom/goal = path_targets[controller]
	if(!pawn || QDELETED(pawn) || !goal || QDELETED(goal))
		return FALSE
	// The ticker keeps stepping on its own, so it has to notice what the plan
	// tick would: a parked controller, a target that is no longer valid, or a
	// goal that drifted past the budget the chase started with.
	if(controller.ai_status == AI_STATUS_OFF || !controller.is_chase_goal_valid(goal))
		return FALSE
	if(exceeds_greedy_bound(pawn, goal, greedy_max_distance[controller] || AI_DEFAULT_PATH_RANGE))
		return FALSE
	if(goal_reached(pawn, goal, path_stop[controller] || 1))
		return FALSE
	var/turf/next_step = get_step_towards(pawn, goal)
	if(!next_step)
		return FALSE
	paths[controller] = list(next_step)
	return TRUE

/// Routes are planned through other mobs, so near the target a crowd blocks the
/// planned step. The old chase stepped with step_to() and fell back to a short
/// diagonal path burst whenever it stopped gaining ground (hostile/chase.dm), so
/// a mob slid around the others until it reached a free side of its target.
/// Do the same: when the step towards a live goal within AI_CROWD_STEP_RANGE is
/// blocked, take one step (diagonals allowed) towards the nearest free tile next
/// to the goal. Returns TRUE when the pawn moved.
/datum/ai_movement/basic/proc/crowd_step(datum/ai_controller/controller, mob/living/pawn, atom/goal)
	if(!crowd_steps || !isliving(goal) || QDELETED(goal))
		return FALSE
	var/turf/here = get_turf(pawn)
	var/turf/goal_turf = get_turf(goal)
	if(!here || !goal_turf || here.z != goal_turf.z || !isturf(goal.loc))
		return FALSE
	if(get_dist(here, goal_turf) > AI_CROWD_STEP_RANGE)
		return FALSE
	// Ranged pawns keep their distance; the crowd only matters for melee.
	if((path_stop[controller] || 1) > 1)
		return FALSE
	var/turf/slot = null
	var/slot_dist = INFINITY
	for(var/direction in alldirs)
		var/turf/T = get_step(goal_turf, direction)
		if(!T)
			continue
		if(T == here)
			return FALSE // already on a side of the goal
		if(is_blocked_turf(T, pawn) || goal_turf.LinkBlockedWithAccess(T, pawn))
			continue
		var/distance = get_dist(here, T)
		if(distance < slot_dist)
			slot = T
			slot_dist = distance
	if(!slot)
		return FALSE
	var/turf/best = null
	var/best_dist = slot_dist
	var/best_goal_dist = INFINITY
	for(var/direction in alldirs)
		var/turf/T = get_step(here, direction)
		if(!T || is_blocked_turf(T, pawn) || here.LinkBlockedWithAccess(T, pawn))
			continue
		var/distance = get_dist(T, slot)
		var/goal_distance = get_dist(T, goal_turf)
		if(distance < best_dist || (distance == best_dist && best && goal_distance < best_goal_dist))
			best = T
			best_dist = distance
			best_goal_dist = goal_distance
	if(!best)
		return FALSE
	pawn.Move(best, get_dir(here, best))
	return get_turf(pawn) != here

/datum/ai_movement/basic/process(datum/ai_controller/controller)
	var/mob/living/pawn = controller.pawn
	var/list/path = paths[controller]
	if(!pawn || QDELETED(pawn) || !path || !length(path))
		paths -= controller
		ai_movement_active -= controller
		return FALSE

	// One step per due interval: the ticker fires every world tick, so this keeps
	// the legacy walk rate without moving a second of steps in a single tick.
	if(world.time < (next_step_time[controller] || 0))
		return FALSE
	// Legacy Goto() refused to step while the pawn could not move (stun,
	// paralysis, buckle) or was no longer on a turf. The ticker must obey the
	// same gate, otherwise a stunned chase keeps sliding forward.
	if(!pawn.canmove || !isturf(pawn.loc))
		paths -= controller
		ai_movement_active -= controller
		return FALSE
	// The ticker only fires on world ticks: let a step through up to half a tick
	// early, so a 2 ds delay steps every 6 ticks (1.98 ds at tick_lag 0.33), as
	// the old sleep(2) did, instead of always slipping to the 7th.
	var/step_interval = get_step_interval(controller)
	next_step_time[controller] = world.time + step_interval - world.tick_lag / 2

	// Legacy Goto()/walk_to() stopped at minimum_distance from a live target. The
	// cached route can outlive the decision that built it (a higher-priority
	// branch preempted the chase), so stop here instead of stepping into a mob
	// that has already closed in.
	var/atom/goal = path_targets[controller]
	if(goal && !QDELETED(goal) && isliving(goal) && goal_reached(pawn, goal, path_stop[controller] || 1))
		paths -= controller
		ai_movement_active -= controller
		greedy_paths -= controller
		return FALSE

	var/turf/next_step = path[1]
	path.Cut(1, 2)
	// Do not trust Move()'s return value: on a living mob vg's Move() can return
	// null while still moving it, which used to make the adapter drop the path
	// after every single step (one tile per planning tick, a slow-motion crawl).
	var/turf/from_turf = get_turf(pawn)
	if(!next_step)
		paths -= controller
		ai_movement_active -= controller
		step_blocked[controller] = TRUE
		return FALSE
	// BYOND Move() accepts any turf, so a stale cached step would teleport the
	// pawn across the map. Only step onto an adjacent turf, in that turf's
	// direction; a pawn that is no longer beside the cached step drops the route
	// and repaths on the next plan pass (stale, not obstructed, so no blocker).
	if(get_dist(pawn, next_step) > 1)
		paths -= controller
		ai_movement_active -= controller
		greedy_paths -= controller
		return FALSE
	// The old chase loop and walk_to() set the glide from the walk delay so the
	// sprite slides one tile per step instead of jumping (DELAY2GLIDESIZE).
	pawn.set_glide_size(DELAY2GLIDESIZE(step_interval))
	pawn.Move(next_step, get_dir(pawn, next_step))
	if(get_turf(pawn) == from_turf && goal && crowd_step(controller, pawn, goal))
		// Slid around the mob in the way towards a free side of the target: the
		// route is stale, but the pawn is not stuck. The plan tick rebuilds it.
		paths -= controller
		ai_movement_active -= controller
		greedy_paths -= controller
		return TRUE
	if(get_turf(pawn) == from_turf)
		// The route is stale or blocked: drop it. The plan tick rebuilds it, and
		// take_blocked() lets the tree try a branch that can clear the way.
		paths -= controller
		ai_movement_active -= controller
		greedy_paths -= controller
		step_blocked[controller] = TRUE
		return FALSE

	if(!length(path))
		// Greedy routes are re-issued by the ticker itself; a real path that runs
		// out means the pawn arrived, so the plan tick starts the next one.
		if(!greedy_paths[controller] || !refill_greedy_path(controller))
			ai_movement_active -= controller
	return TRUE
