var/datum/subsystem/npc_units/SSnpc_units

/datum/subsystem/npc_units
	name = "NPC Units"
	wait = NPC_THINK_WAIT
	flags = SS_NO_INIT | SS_KEEP_TIMING
	priority = SS_PRIORITY_NPC_UNITS
	display_order = SS_DISPLAY_NPC_UNITS

	var/list/units = list()
	var/list/currentrun = list()
	var/last_fire_ms = 0
	var/top_unit_ms = 0
	var/top_unit_name = "-"

/datum/subsystem/npc_units/New()
	NEW_SS_GLOBAL(SSnpc_units)

/datum/subsystem/npc_units/stat_entry()
	..("U:[units.len] T:[last_fire_ms]ms Top:[top_unit_name] [top_unit_ms]ms")

/datum/subsystem/npc_units/fire(resumed = FALSE)
	if(!length(units))
		currentrun.len = 0
		can_fire = FALSE
		last_fire_ms = 0
		return
	if(ticker && ticker.current_state != GAME_STATE_PLAYING)
		return
	var/t0 = REALTIMEOFDAY
	var/now = world.time
	if(!resumed)
		currentrun = units.Copy()
		top_unit_ms = 0
		top_unit_name = "-"
	while(currentrun.len)
		var/datum/npc_controller/B = currentrun[currentrun.len]
		currentrun.len--
		if(!B || !B.is_schedulable())
			units -= B
			continue
		if(B.next_run_time && now <= B.next_run_time)
			continue
		B.tick()
		if(B.last_think_ms > top_unit_ms)
			top_unit_ms = B.last_think_ms
			top_unit_name = B.body ? B.body.name : "?"
		if(MC_TICK_CHECK)
			break
	last_fire_ms = (REALTIMEOFDAY - t0) * NPC_TICK_TO_MS
	refresh_scheduling()

/datum/subsystem/npc_units/proc/sync_unit(var/datum/npc_controller/B)
	if(!B)
		return
	if(B.is_schedulable())
		if(!(B in units))
			units.Add(B)
	else
		units -= B
	refresh_scheduling()

/datum/subsystem/npc_units/proc/refresh_scheduling()
	var/was_idle = !can_fire
	can_fire = length(units) ? TRUE : FALSE
	// SS_KEEP_TIMING would otherwise fire back-to-back to catch up on the time spent idle.
	if(can_fire && was_idle)
		next_fire = world.time + wait
