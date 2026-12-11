/// Banks elapsed time for an action that happens once per interval (a random
/// step every few seconds, one sting every 2 s). due() is TRUE on the controller
/// pass where a whole interval has been banked; the remainder carries over, so
/// the action keeps its rate whatever the pass length and however early or late
/// the passes land. The bank holds at most 1.25 intervals and pays out at most
/// once per pass, so a long gap cannot cause a burst. Several leaves of one mob
/// may ask in the same pass: only the first call in a world tick banks, the
/// others get its answer.
/datum/ai_interval
	/// Banked deciseconds not spent yet.
	var/banked = 0
	/// world.time of the last call that banked time.
	var/banked_at = null
	/// What due() answered at banked_at.
	var/due_now = FALSE

/// Banks seconds_per_tick and returns TRUE when `interval` deciseconds are due.
/datum/ai_interval/proc/due(seconds_per_tick, interval)
	if(banked_at == world.time)
		return due_now
	banked_at = world.time
	if(interval <= 0)
		due_now = TRUE
		return TRUE
	banked = min(banked + seconds_per_tick SECONDS, interval * 1.25)
	due_now = banked >= interval
	if(due_now)
		banked -= interval
	return due_now
