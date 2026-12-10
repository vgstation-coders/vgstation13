# What is this?
These are tests.
Tests are just procs that run any number of checks and might fail.
If that happens, it is said the test failed, and a test failing means your changes cannot be merged.

# How do I write a test?
Define a new `/datum/unit_test` subtype.
The only requirement for a unit test datum is that you override the `start()` proc.
Your test might look something like this:
```
/datum/unit_test/my_feature/start()
    var/obj/item/my_feature/object = allocate(/obj/item/my_feature)
    TEST_ASSERT_EQUAL(object.this_proc_should_return_one_when_passed_zero(0), 1, "[object.type] did not return 1 when passed 0")
```
Put that into a new file in this directory, then add that file to `__unit_test_includes.dm`:
```
...
#include "my_feature.dm"
...
```
That's mostly it. Additional documentation is available in `_unit_test.dm`.

# What can I use in a test?
These live in `__DEFINES/unit_tests.dm`. Every failure is reported with the file and line it came from.
- `TEST_ASSERT(assertion, reason)`: fails if `assertion` is false.
- `TEST_ASSERT_EQUAL(a, b, message)` and `TEST_ASSERT_NOTEQUAL(a, b, message)`: fail if `a` and `b` are (not) equal. `message` is optional.
- `TEST_ASSERT_NULL(a, reason)` and `TEST_ASSERT_NOTNULL(a, reason)`: fail if `a` is (not) null.
- `TEST_FAIL(reason)`: fails, but the test carries on, so it can report more than one problem.

The `TEST_ASSERT` macros stop the test where they fail. `TEST_FAIL` and the older `fail(reason)` carry on.

`allocate(type, ...)` creates an instance, passing it the other arguments, and deletes it when the test ends, even if the test failed or runtimed. An atom with no location given is put at `run_loc_bottom_left`. `var/obj/item/my_feature/object = EASY_ALLOCATE()` does the same with the type of the variable.

If a parent type only groups other tests, set `abstract_type` to the parent's own type and it won't be run:
```
/datum/unit_test/my_feature
    abstract_type = /datum/unit_test/my_feature
```

# Debugging a test
- `TEST_FOCUS(/datum/unit_test/my_feature)` on its own line runs only that test, and any other focused ones. Focusing a parent focuses its subtypes too.
- `TEST_REPEAT(/datum/unit_test/my_feature, 100)` runs a test 100 times, to catch one that only fails sometimes.

CI fails while a test is focused, so remove `TEST_FOCUS` before you commit.

# Anything else I need to know?
- Runtime errors that happen while your test is running will automatically fail it with a detailed error message.
- Unit tests are not compiled by default, they have to be enabled in `__DEFINES/__compile_options.dm`.
- Random numbers come from a fixed seed when unit tests are compiled, so a run can be repeated.
- You can easily check the result of unit tests using the "Unit test report" verb, under the Debug category.
- Results are also written to `data/unit_tests.json`. CI passes only if the world writes `data/clean_run.lk`, which it does when every test ran and passed and no test was focused.

# Why would I want to do this?
The guarantees that the DM compiler can grant you are not many: code that compiles doesn't necessarily mean it will do what you intended it to, at run-time.
Unit testing helps you gain some confidence that your code works.
Not only that: if `your_feature` gets changed in the future, or if changes are done to some system `your_feature` depended on, a test will let you know before the damage is done.
