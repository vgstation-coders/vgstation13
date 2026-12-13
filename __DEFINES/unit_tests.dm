// _unit_test.dm is compiled even when unit tests are disabled, so these are always defined.

/// Fails the test but carries on running it, so one test can report several failures.
#define TEST_FAIL(reason) (fail((reason) || "No reason", __FILE__, __LINE__))

/// Fails the test and returns from it if the assertion is false.
#define TEST_ASSERT(assertion, reason) if(!(assertion)) { return fail("Assertion failed: [(reason) || "No reason"]", __FILE__, __LINE__) }

/// Fails the test and returns from it if a is null.
#define TEST_ASSERT_NOTNULL(a, reason) if(isnull(a)) { return fail("Expected non-null value: [(reason) || "No reason"]", __FILE__, __LINE__) }

/// Fails the test and returns from it if a is not null.
#define TEST_ASSERT_NULL(a, reason) if(!isnull(a)) { return fail("Expected null value but received [a]: [(reason) || "No reason"]", __FILE__, __LINE__) }

/// Fails the test and returns from it if a and b are not equal. message is optional.
#define TEST_ASSERT_EQUAL(a, b, message) do { \
	var/lhs = ##a; \
	var/rhs = ##b; \
	if(lhs != rhs) { \
		return fail("Expected [isnull(lhs) ? "null" : lhs] to be equal to [isnull(rhs) ? "null" : rhs].[message ? " [message]" : ""]", __FILE__, __LINE__); \
	} \
} while(FALSE)

/// Fails the test and returns from it if a and b are equal. message is optional.
#define TEST_ASSERT_NOTEQUAL(a, b, message) do { \
	var/lhs = ##a; \
	var/rhs = ##b; \
	if(lhs == rhs) { \
		return fail("Expected [isnull(lhs) ? "null" : lhs] to not be equal to [isnull(rhs) ? "null" : rhs].[message ? " [message]" : ""]", __FILE__, __LINE__); \
	} \
} while(FALSE)

/// Runs only the given test, and any others that are focused too. For debugging: CI fails while a focus is present.
/// Use it on its own line: TEST_FOCUS(/datum/unit_test/my_feature)
#define TEST_FOCUS(test_path) ##test_path { focused = TRUE; }

/// Runs the given test run_count times. Useful to catch a test that only fails sometimes.
#define TEST_REPEAT(test_path, run_count) ##test_path { times_to_run = ##run_count; }

/// Allocates an instance of the type of the variable it is assigned to, at the bottom left of the test area.
/// var/obj/item/weapon/pen/pen = EASY_ALLOCATE()
#define EASY_ALLOCATE(arguments...) allocate(__IMPLIED_TYPE__, run_loc_bottom_left, ##arguments)

/// Status values in data/unit_tests.json, the same as /tg/station's.
#define UNIT_TEST_PASSED 0
#define UNIT_TEST_FAILED 1

/// Written only when every test ran and passed, and no test was focused. CI fails without it.
#define UNIT_TEST_CLEAN_RUN_FILE "data/clean_run.lk"
/// Per-test results.
#define UNIT_TEST_RESULTS_FILE "data/unit_tests.json"

/// Seed for the random number generator when unit tests are compiled, so runs can be reproduced.
#define UNIT_TEST_RAND_SEED 29051994
