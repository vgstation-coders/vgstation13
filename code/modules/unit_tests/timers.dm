// SStimer stops at the first queued timer that isn't due yet, so the queue has to be kept soonest first.
/datum/unit_test/timer_order/start()
	var/late_id = add_timer(new /callback(src, nameof(src::noop())), 10 MINUTES)
	var/due_id = add_timer(new /callback(src, nameof(src::noop())), 0)

	var/datum/timer/prev
	for(var/datum/timer/T in timers.L)
		if(prev && (T.when < prev.when || (T.when == prev.when && T.id < prev.id)))
			TEST_FAIL("Timer [T.id] (due [T.when]) is queued after timer [prev.id] (due [prev.when]).")
			break
		prev = T

	SStimer.fire()
	if(timers_by_id[due_id])
		TEST_FAIL("A due timer didn't fire while a later timer was queued.")
	if(!timers_by_id[late_id])
		TEST_FAIL("A timer fired before it was due.")
	del_timer(late_id)

/datum/unit_test/timer_order/proc/noop()
	return
