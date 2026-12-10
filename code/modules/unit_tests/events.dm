/event/demo_event

/datum/unit_test/event_does_stuff
	var/did_something = FALSE

/datum/unit_test/event_does_stuff/start()
	var/datum/demo_datum = allocate(/datum)
	demo_datum.register_event(/event/demo_event, src, nameof(src::do_something()))
	INVOKE_EVENT(demo_datum, /event/demo_event)
	TEST_ASSERT(did_something, "invoking an event did not call its handler")

/datum/unit_test/event_does_stuff/proc/do_something()
	did_something = TRUE

// A handler that has been unregistered is no longer called.
/datum/unit_test/event_cleanup
	var/calls = 0

/datum/unit_test/event_cleanup/start()
	var/datum/demo_datum = allocate(/datum)
	TEST_ASSERT(!demo_datum.has_event(/event/demo_event, src, nameof(src::count_call())), "a new datum already has an event handler")
	demo_datum.register_event(/event/demo_event, src, nameof(src::count_call()))
	TEST_ASSERT(demo_datum.has_event(/event/demo_event, src, nameof(src::count_call())), "has_event() does not see a registered handler")
	INVOKE_EVENT(demo_datum, /event/demo_event)
	TEST_ASSERT_EQUAL(calls, 1, "A registered handler was not called exactly once.")

	demo_datum.unregister_event(/event/demo_event, src, nameof(src::count_call()))
	TEST_ASSERT(!demo_datum.has_event(/event/demo_event, src, nameof(src::count_call())), "has_event() still sees an unregistered handler")
	INVOKE_EVENT(demo_datum, /event/demo_event)
	TEST_ASSERT_EQUAL(calls, 1, "An unregistered handler was still called.")

/datum/unit_test/event_cleanup/proc/count_call()
	calls++

/datum/unit_test/event_arguments
	var/list/positional_arguments
	var/list/named_arguments

/datum/unit_test/event_arguments/start()
	var/datum/demo_datum = allocate(/datum)
	demo_datum.register_event(/event/demo_event, src, nameof(src::do_stuff_with_args()))
	INVOKE_EVENT(demo_datum, /event/demo_event, "abc", 123)
	demo_datum.unregister_event(/event/demo_event, src, nameof(src::do_stuff_with_args()))
	TEST_ASSERT_NOTNULL(positional_arguments, "the handler for positional arguments was not called")
	TEST_ASSERT_EQUAL(positional_arguments[1], "abc", "The first positional argument did not reach the handler.")
	TEST_ASSERT_EQUAL(positional_arguments[2], 123, "The second positional argument did not reach the handler.")

	demo_datum.register_event(/event/demo_event, src, nameof(src::do_something_with_named_args()))
	INVOKE_EVENT(demo_datum, /event/demo_event, "second_parameter"=1)
	TEST_ASSERT_NOTNULL(named_arguments, "the handler for named arguments was not called")
	TEST_ASSERT_NULL(named_arguments[1], "a parameter that was not passed by name got a value")
	TEST_ASSERT_EQUAL(named_arguments[2], 1, "A named argument did not reach its parameter.")

/datum/unit_test/event_arguments/proc/do_stuff_with_args(string, number)
	positional_arguments = list(string, number)

/datum/unit_test/event_arguments/proc/do_something_with_named_args(first_parameter, second_parameter)
	named_arguments = list(first_parameter, second_parameter)
