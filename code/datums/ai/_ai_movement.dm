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
/datum/ai_movement/basic/proc/try_direct_path(datum/ai_controller/controller, atom/target, stop_distance = null, smaller_gap_first = FALSE)
	var/mob/living/pawn = controller.pawn
	var/turf/current = get_turf(pawn)
	var/turf/goal = get_turf(target)
	if(!current || !goal || current.z != goal.z)
		return null
	if(get_dist(current, goal) > AI_DIRECT_PATH_RANGE)
		return null

	if(isnull(stop_distance))
		stop_distance = get_stop_distance(controller, target)

	var/list/path = list()
	var/guard = 0
	while(get_dist(current, goal) > stop_distance && guard++ < AI_DIRECT_PATH_RANGE)
		var/dx = goal.x - current.x
		var/dy = goal.y - current.y
		var/turf/next
		var/x_first = smaller_gap_first ? (dx && (abs(dx) <= abs(dy) || !dy)) : (abs(dx) >= abs(dy) && dx)
		if(x_first)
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
	/// controller -> /datum/pathfind of a roam search still in progress (see
	/// start_moving_towards(), roam). SSai_movement advances it a few nodes per
	/// world tick and adopts the path when it is done.
	var/list/roam_searches = list()
	/// controller -> TRUE while the path or search is a straggler's detour
	/// towards a far roam goal (start_roam()).
	var/list/roam_detour = list()
	/// controller -> world.time a detour search found nothing to walk: no new
	/// one for AI_ROAM_DETOUR_COOLDOWN (a goal in a sealed room).
	var/list/roam_detour_failed = list()
	/// controller -> steps of its detour blocked in a row (see process()).
	var/list/roam_detour_blocked = list()

/datum/ai_movement/basic/Destroy()
	for(var/datum/ai_controller/controller in roam_searches)
		cancel_roam_search(controller)
	roam_searches = null
	roam_detour = null
	roam_detour_failed = null
	roam_detour_blocked = null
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
	cancel_roam_search(controller)
	roam_detour -= controller
	roam_detour_failed -= controller
	roam_detour_blocked -= controller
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
	// A roam search towards this goal is still running on the ticker.
	if(roam_searches[controller] && path_targets[controller] == target)
		return FALSE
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

/// TRUE unless the goal turf can never be entered under the path search's own
/// rules (CAN_STEP in code/__HELPERS/path.dm): a dense turf, a space turf, or
/// something on it that LinkBlockedWithAccess() refuses from every cardinal side
/// (a diagonal entry needs a legal cardinal corner too). Conservative: a goal
/// the search could enter is never called blocked.
/datum/ai_movement/basic/proc/goal_enterable(mob/living/pawn, turf/goal)
	if(!goal || goal.density)
		return FALSE
	if(SSpathfinder?.space_type_cache && SSpathfinder.space_type_cache[goal.type])
		return FALSE
	for(var/direction in cardinal)
		var/turf/neighbour = get_step(goal, direction)
		if(neighbour && !neighbour.LinkBlockedWithAccess(goal, pawn))
			return TRUE
	return FALSE

/// `roam` TRUE is a walk to a random roam goal turf: see start_roam().
/// `max_distance` is ignored for roams.
/datum/ai_movement/basic/start_moving_towards(datum/ai_controller/controller, atom/target, max_distance = 30, roam = FALSE)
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
	// Complex animals walked with a bare walk_to() and never ran space_check():
	// besides gating the move, its Process_Spacemove() rolls the 5% "You
	// slipped!" step on every call, on solid ground too.
	if(istype(pawn, /mob/living/simple_animal) && !istype(pawn, /mob/living/simple_animal/complex))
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
	if(roam)
		return start_roam(controller, target)
	var/stop_distance = get_stop_distance(controller, target)
	var/list/path = try_direct_path(controller, target, stop_distance)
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

/// How far a roam plan is worth looking (tiles): the steps the pawn takes before
/// its next 2 s roam goal replaces this one, plus a margin, within bounds.
/datum/ai_movement/basic/proc/roam_range(mob/living/pawn)
	var/steps = round(AI_ACTION_INTERVAL / max(world.tick_lag, pawn.ai_step_delay()))
	return clamp(steps + AI_ROAM_RANGE_MARGIN, AI_ROAM_RANGE_MIN, AI_ROAM_RANGE_MAX)

/// The tile `range` tiles from `here` on the straight line to `goal`.
/datum/ai_movement/basic/proc/roam_aim(turf/here, turf/goal, range)
	var/dx = goal.x - here.x
	var/dy = goal.y - here.y
	var/d = max(abs(dx), abs(dy))
	if(d <= range)
		return goal
	return locate(here.x + round(dx * range / d), here.y + round(dy * range / d), here.z)

/// A roam search: best effort (the path to the closest tile found), its jump
/// scans held to `range` tiles.
/datum/ai_movement/basic/proc/new_roam_search(mob/living/pawn, turf/aim, range, stop_distance, total_nodes)
	var/datum/pathfind/search = new(pawn, aim, null, range, stop_distance, TRUE, null, FALSE, TRUE, TRUE, 0, total_nodes)
	search.bound_subscans = TRUE
	search.soft_cleanup = TRUE
	return search

/// A walk to a random roam goal, the old walk_to(src, goal, 0, lag): onto it,
/// next to it when nothing can stand on it, and as far towards it as the
/// ground allows. Straight lines (either staircase) cost no search. Otherwise a
/// search looks no farther than roam_range() (what the pawn walks before its
/// next goal): towards the goal, or for a goal beyond that range towards the
/// tile on the straight line at that range. A straggler that makes no progress
/// that way gets a detour search towards the goal itself (AI_ROAM_DETOUR_RANGE,
/// spread over the movement ticker), and keeps walking it while its next roam
/// goals stay near that goal.
/datum/ai_movement/basic/proc/start_roam(datum/ai_controller/controller, turf/goal)
	var/mob/living/pawn = controller.pawn
	var/turf/here = get_turf(pawn)
	goal = get_turf(goal)
	if(!here || !goal || here.z != goal.z || here == goal)
		stop_moving_towards(controller)
		return FALSE
	// A detour (pending or being walked) stays while the new goal is near its
	// goal: within AI_ROAM_DETOUR_KEEP, or half the way there for a far one, as
	// the territory goals jitter and drift around.
	if(roam_detour[controller] && path_goal[controller] && (has_path(controller) || roam_searches[controller]))
		if(get_dist(goal, path_goal[controller]) <= max(AI_ROAM_DETOUR_KEEP, round(get_dist(here, goal) / 2)))
			path_targets[controller] = goal
			return TRUE
	roam_detour -= controller
	cancel_roam_search(controller)
	var/stop_distance = goal_enterable(pawn, goal) ? 0 : 1
	var/list/path = try_direct_path(controller, goal, stop_distance) || try_direct_path(controller, goal, stop_distance, TRUE)
	if(!length(path))
		var/range = roam_range(pawn)
		var/turf/aim = roam_aim(here, goal, range)
		var/aim_stop = stop_distance
		if(aim != goal)
			aim_stop = goal_enterable(pawn, aim) ? 0 : 1
			path = try_direct_path(controller, aim, aim_stop) || try_direct_path(controller, aim, aim_stop, TRUE)
		if(!length(path))
			var/datum/pathfind/search = new_roam_search(pawn, aim, range, aim_stop, AI_ROAM_SEARCH_NODES)
			if(!search.begin_search())
				path = without_start(search.path)
			else
				search.step_search(0)
				path = without_start(search.finish_search())
			qdel(search)
		// A straggler that gets no closer to the goal this way (a wall across
		// the line): one detour search towards the goal itself.
		if((!length(path) || get_dist(path[length(path)], goal) >= get_dist(here, goal)) && world.time >= (roam_detour_failed[controller] || -INFINITY) + AI_ROAM_DETOUR_COOLDOWN)
			var/datum/pathfind/detour = new_roam_search(pawn, goal, AI_ROAM_DETOUR_RANGE, stop_distance, AI_ROAM_DETOUR_NODES)
			detour.scan_cap = AI_ROAM_DETOUR_SCAN
			roam_detour[controller] = TRUE
			if(!detour.begin_search())
				path = without_start(detour.path)
				qdel(detour)
			else
				// Entirely on the movement ticker: nothing of it in this pass.
				paths -= controller
				greedy_paths -= controller
				roam_searches[controller] = detour
				path_targets[controller] = goal
				path_goal[controller] = goal
				path_stop[controller] = stop_distance
				path_built_at[controller] = world.time
				ai_roam_searching |= controller
				return TRUE
	if(!length(path))
		// Nowhere closer to go: the greedy stand-in, as before.
		var/turf/fallback_step = get_step_towards(pawn, goal)
		if(!fallback_step)
			stop_moving_towards(controller)
			return FALSE
		path = list(fallback_step)
		greedy_paths[controller] = TRUE
		greedy_max_distance[controller] = AI_DEFAULT_PATH_RANGE
	else
		greedy_paths -= controller
	paths[controller] = path
	path_built_at[controller] = world.time
	path_targets[controller] = goal
	path_goal[controller] = goal
	path_stop[controller] = stop_distance
	ai_movement_active |= controller
	return TRUE

/// A search result without its first tile (the pawn's own), as get_path_to()
/// returns it with skip_first.
/datum/ai_movement/basic/proc/without_start(list/path)
	if(length(path))
		return path.Copy(2)
	return path

/// Drops a roam search in progress.
/datum/ai_movement/basic/proc/cancel_roam_search(datum/ai_controller/controller)
	var/datum/pathfind/search = roam_searches[controller]
	if(!search)
		return
	roam_searches -= controller
	ai_roam_searching -= controller
	qdel(search)

/// Called by SSai_movement: advances the roam search by `budget` nodes. Returns
/// the nodes spent. The pawn may take wander steps meanwhile: when the search is
/// over its path is joined from wherever the pawn stands (join_detour()).
/datum/ai_movement/basic/proc/step_roam_search(datum/ai_controller/controller, budget)
	var/datum/pathfind/search = roam_searches[controller]
	var/mob/living/pawn = controller.pawn
	var/turf/here = pawn && get_turf(pawn)
	if(!search || QDELETED(pawn) || controller.ai_status == AI_STATUS_OFF || !here || !search.start || here.z != search.start.z)
		cancel_roam_search(controller)
		return 0
	var/before = search.nodes_expanded
	if(!search.step_search(budget))
		return search.nodes_expanded - before
	var/spent = search.nodes_expanded - before
	roam_searches -= controller
	ai_roam_searching -= controller
	var/list/path = join_detour(controller, search.finish_search())
	qdel(search)
	if(length(path))
		paths[controller] = path
		greedy_paths -= controller
		ai_movement_active |= controller
	else
		// Nothing to walk: the next roam goal plans afresh, without a detour
		// for a while.
		roam_detour -= controller
		roam_detour_failed[controller] = world.time
	return spent

/// The rest of a finished detour `path` (its first tile is where the search
/// started) from where the pawn stands now: from its own tile if it is on the
/// path, else by a straight line to one of the first AI_ROAM_DETOUR_JOIN tiles
/// at most AI_ROAM_DETOUR_JOIN_GAP away, the farthest such tile first. Null when
/// neither works.
/datum/ai_movement/basic/proc/join_detour(datum/ai_controller/controller, list/path)
	var/turf/here = get_turf(controller.pawn)
	if(!here)
		return null
	for(var/i = min(length(path), AI_ROAM_DETOUR_JOIN) to 1 step -1)
		var/turf/joint = path[i]
		if(joint == here)
			return path.Copy(i + 1)
		if(get_dist(here, joint) > AI_ROAM_DETOUR_JOIN_GAP)
			continue
		var/list/link = try_direct_path(controller, joint, 0) || try_direct_path(controller, joint, 0, TRUE)
		if(link)
			return link + path.Copy(i + 1)
	return null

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

/// TRUE when T holds another AI mob already fighting goal: it is holding its
/// own spot near the target, so stepping into it would only swap the two.
/datum/ai_movement/basic/proc/ally_holds_turf(mob/living/pawn, turf/T, atom/goal)
	for(var/mob/living/other in T)
		if(other == pawn || other == goal || !other.ai_controller)
			continue
		if(other.ai_controller.blackboard[BB_TARGET] == goal)
			return TRUE
	return FALSE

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
	// A wander step took the pawn off its detour: back onto it, as walk_to()
	// carried on from wherever the step left it.
	if(next_step && roam_detour[controller] && get_dist(pawn, next_step) > 1)
		var/list/rejoined = join_detour(controller, path)
		if(length(rejoined))
			path = rejoined
			paths[controller] = path
			next_step = path[1]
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
	if((path_stop[controller] || 1) > 1 && goal && isliving(goal) && ally_holds_turf(pawn, next_step, goal))
		// Stepping into a mob swaps places with it when both are on help
		// intent. Ranged mobs that keep the same distance from their target
		// then trade places forever (saucer drones), as the swapped one wants
		// its spot back; walk_to() never stepped into them. Wait instead: the
		// pawn can already shoot from here. Melee mobs still swap, so one
		// behind the pack works its way round to a free side.
		path.Insert(1, next_step)
		return FALSE
	pawn.Move(next_step, get_dir(pawn, next_step))
	if(get_turf(pawn) == from_turf && goal && crowd_step(controller, pawn, goal))
		// Slid around the mob in the way towards a free side of the target: the
		// route is stale, but the pawn is not stuck. The plan tick rebuilds it.
		paths -= controller
		ai_movement_active -= controller
		greedy_paths -= controller
		return TRUE
	if(get_turf(pawn) == from_turf && roam_detour[controller] && roam_detour_blocked[controller] < AI_ROAM_DETOUR_BLOCKED_STEPS)
		// Another animal in the way on a detour (a pack squeezing round the end
		// of a wall): try the step again next time, as walk_to() did, instead
		// of dropping the detour and searching it again.
		roam_detour_blocked[controller]++
		path.Insert(1, next_step)
		return FALSE
	roam_detour_blocked -= controller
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
