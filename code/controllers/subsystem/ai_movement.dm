// Steps AI movement paths on the world tick.
//
// Decisions run every 0.25 s (SSai_controllers) but a legacy walk() moved one
// tile every move_to_delay world ticks. Spending a whole pass worth of steps inside
// the planning tick made pawns jump several tiles at once, so movement lives in
// this ticker subsystem instead: at most one step per controller per world tick,
// at the adapter's get_step_interval() rate.

var/datum/subsystem/ai_movement/SSai_movement
/// Controllers with a live path in their movement adapter. Registered by
/// ai_movement.start_moving_towards() and cleared when the path ends.
var/list/ai_movement_active = list()
/// Controllers with a roam search in progress (/datum/ai_movement/basic,
/// roam_searches), oldest first. See advance_roam_searches().
var/list/ai_roam_searching = list()

/datum/subsystem/ai_movement
	name = "AI Movement"
	wait = 1
	flags = SS_TICKER | SS_NO_INIT
	priority = SS_PRIORITY_BOTS
	/// Controllers being stepped this fire; kept across a paused fire.
	var/list/currentrun

/datum/subsystem/ai_movement/New()
	NEW_SS_GLOBAL(SSai_movement)

/datum/subsystem/ai_movement/stat_entry(msg)
	if(msg)
		return ..()
	..("Moving:[length(ai_movement_active)]")

/datum/subsystem/ai_movement/fire(resumed = FALSE)
	if(!resumed)
		// First, so a fire that runs out of time on its walkers still advances them.
		advance_roam_searches()
		currentrun = ai_movement_active.Copy()
	while(length(currentrun))
		var/datum/ai_controller/controller = currentrun[currentrun.len]
		currentrun.len--

		if(!controller || QDELETED(controller) || QDELETED(controller.pawn))
			ai_movement_active -= controller
			continue
		// Frozen pawns keep their path but do not step until time resumes.
		if(controller.pawn.timestopped)
			continue
		var/datum/ai_movement/movement = controller.ai_movement
		if(!movement)
			ai_movement_active -= controller
			continue

		movement.process(controller)
		if(MC_TICK_CHECK)
			return

/// Spends this tick's budget on the roam searches in progress, oldest first:
/// the oldest always gets AI_ROAM_SEARCH_TICK_NODES nodes, then nodes go one at
/// a time, oldest first, until AI_ROAM_SEARCH_TICK_MS is spent. A node's cost
/// depends on how far its jump scans run, so the rest of the budget is time.
/datum/subsystem/ai_movement/proc/advance_roam_searches()
	if(!length(ai_roam_searching))
		return
	var/start = world.tick_usage
	var/budget = AI_ROAM_SEARCH_TICK_MS * 100 / (world.tick_lag * 100)
	var/floor = AI_ROAM_SEARCH_TICK_NODES
	for(var/datum/ai_controller/controller in ai_roam_searching.Copy())
		var/datum/ai_movement/basic/movement = controller?.ai_movement
		if(!istype(movement) || QDELETED(controller))
			ai_roam_searching -= controller
			continue
		if(floor > 0)
			floor -= movement.step_roam_search(controller, floor)
		while(movement.roam_searches[controller] && world.tick_usage - start < budget)
			if(!movement.step_roam_search(controller, 1))
				break
		if(world.tick_usage - start >= budget)
			return
