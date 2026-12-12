/datum/unit_test/timers
	var/due_fired = 0
	var/stopped_fired = 0
	var/late_fired = 0
	var/loops = 0
	var/self_stop_id
	var/self_stops = 0

/datum/unit_test/timers/start()
	// Without TIMER_STOPPABLE there is no id to hand out.
	if(addtimer(new /callback(src, nameof(src::due())), world.tick_lag) != TIMER_ID_NULL)
		TEST_FAIL("A timer without TIMER_STOPPABLE returned an id.")

	var/late_id = addtimer(new /callback(src, nameof(src::late())), 10 MINUTES, TIMER_STOPPABLE)
	if(!istext(late_id))
		TEST_FAIL("A TIMER_STOPPABLE timer didn't return an id.")
	if(abs(timeleft(late_id) - 10 MINUTES) > world.tick_lag)
		TEST_FAIL("timeleft() of a fresh 10 minute timer is [timeleft(late_id)].")
	// Further away than the buckets reach, so it has to wait in the secondary queue.
	if(!(SStimer.timer_id_dict[late_id] in SStimer.second_queue))
		TEST_FAIL("A 10 minute timer wasn't put in the secondary queue.")

	var/stopped_id = addtimer(new /callback(src, nameof(src::stopped())), world.tick_lag, TIMER_STOPPABLE)
	if(!deltimer(stopped_id))
		TEST_FAIL("deltimer() couldn't delete a pending timer.")
	if(deltimer(stopped_id))
		TEST_FAIL("deltimer() deleted the same timer twice.")

	var/unique_id = addtimer(new /callback(src, nameof(src::late()), "unique"), 5 MINUTES, TIMER_UNIQUE | TIMER_STOPPABLE)
	if(addtimer(new /callback(src, nameof(src::late()), "unique"), 5 MINUTES, TIMER_UNIQUE | TIMER_STOPPABLE) != unique_id)
		TEST_FAIL("A duplicate TIMER_UNIQUE timer didn't return the id of the existing one.")
	var/override_id = addtimer(new /callback(src, nameof(src::late()), "unique"), 5 MINUTES, TIMER_UNIQUE | TIMER_OVERRIDE | TIMER_STOPPABLE)
	if(override_id == unique_id || !isnull(timeleft(unique_id)) || isnull(timeleft(override_id)))
		TEST_FAIL("A TIMER_OVERRIDE timer didn't replace the existing one.")

	var/loop_id = addtimer(new /callback(src, nameof(src::loop())), world.tick_lag, TIMER_LOOP | TIMER_STOPPABLE)

	// Timers die with the datum they call.
	var/datum/unit_test/timers/dummy = new
	var/dummy_id = addtimer(new /callback(dummy, nameof(src::due())), world.tick_lag, TIMER_STOPPABLE)
	qdel(dummy)
	if(!isnull(timeleft(dummy_id)))
		TEST_FAIL("A timer outlived the datum it was going to call.")

	// A looping timer can be stopped from inside its own callback, by deltimer() or by deleting the datum it calls.
	self_stop_id = addtimer(new /callback(src, nameof(src::self_stop())), world.tick_lag, TIMER_LOOP | TIMER_STOPPABLE)
	var/datum/unit_test/timers/self_deleter = new
	addtimer(new /callback(self_deleter, nameof(src::self_delete())), world.tick_lag, TIMER_LOOP)

	var/give_up = world.time + 10 SECONDS
	while((!due_fired || loops < 3) && world.time < give_up)
		sleep(world.tick_lag)

	if(due_fired != 1)
		TEST_FAIL("A one tick timer fired [due_fired] times.")
	if(loops < 3)
		TEST_FAIL("A one tick TIMER_LOOP timer only fired [loops] times.")
	if(stopped_fired)
		TEST_FAIL("A deleted timer fired.")
	if(dummy.due_fired)
		TEST_FAIL("The timer of a deleted datum fired.")
	if(late_fired)
		TEST_FAIL("A timer fired long before it was due.")

	deltimer(loop_id)
	var/loops_when_stopped = loops
	sleep(world.tick_lag * 3)
	if(loops != loops_when_stopped)
		TEST_FAIL("A TIMER_LOOP timer kept firing after being deleted.")
	if(self_stops != 1)
		TEST_FAIL("A TIMER_LOOP timer that called deltimer() on itself fired [self_stops] times.")
	if(self_deleter.due_fired != 1)
		TEST_FAIL("A TIMER_LOOP timer whose callback deleted its datum fired [self_deleter.due_fired] times.")

	deltimer(late_id)
	deltimer(override_id)
	if(SStimer.bucket_count < 0)
		TEST_FAIL("SStimer has a negative bucket count ([SStimer.bucket_count]).")

/datum/unit_test/timers/proc/due()
	due_fired++

/datum/unit_test/timers/proc/stopped()
	stopped_fired++

/datum/unit_test/timers/proc/late()
	late_fired++

/datum/unit_test/timers/proc/loop()
	loops++

/datum/unit_test/timers/proc/self_stop()
	self_stops++
	deltimer(self_stop_id)

/datum/unit_test/timers/proc/self_delete()
	due_fired++
	qdel(src)
