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

# Where do tests run?
In the test area: a rectangle of plain station floor that is powered, normally lit, full of breathable air and otherwise empty. The map marks its corners with `/obj/effect/landmark/unit_test_bottom_left` and `/obj/effect/landmark/unit_test_top_right`. Only `test_tiny`, the map CI runs the tests on, has one: 9x9 tiles in its bar.

- `run_loc_bottom_left` and `run_loc_top_right` are its corner turfs.
- `get_test_turf(dx, dy)` is the turf `dx` tiles east and `dy` tiles north of `run_loc_bottom_left`. It fails the test if that is outside the area.
- `get_test_centre()` is the turf in its middle.

Don't hard-code coordinates: use the area, usually by giving `allocate()` no location. A test that really needs something else, like a particular area of the map, must say in a comment what it needs from the place it uses.

Before each test, the runner checks that the area is still usable: both landmarks on one z-level, every turf a simulated floor, and breathable air. If not, the test fails with the reason and doesn't run. On a map without the landmarks, every test that uses the area fails this way. It also deletes anything that turned up in the area after the previous test was cleaned up, such as an effect a timer of that test made, and says so in the log.

After each test, the runner puts the area back as it found it, so a test can leave a mess there:
- everything the test left in it is deleted, allocated or not;
- turfs it changed are changed back, broken or burnt floors are rebuilt, and turfs it moved to another area are moved back;
- its air is reset to what its turfs start with. The area shares its air with the rest of its room, so that is reset too.

Only the area is cleaned up. Anything a test puts elsewhere must be allocated or deleted by the test.

A test that doesn't use the area at all, like one that flies the map's real shuttles, sets `uses_test_area = FALSE`: the runner then neither checks nor restores the area for it, so it runs on maps without one too. It has no `run_loc_bottom_left`, so it must give `allocate()` a location for every atom, and put back whatever it changes on the map.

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

# Nightly tests
A test too slow to run on every PR sets `nightly = TRUE`. It only runs when `UNIT_TESTS_ONLY` picks it, or when it is focused with `TEST_FOCUS`. The nightly workflow (`.github/workflows/nightly.yml`) does that every night, and on PRs that change those tests. You can also start it from the Actions tab, on your fork too. To run one locally, `#define UNIT_TESTS_ONLY /datum/unit_test/create_and_destroy` along with the other unit test defines.

`forged_links.dm` is run by its own workflow, `.github/workflows/security.yml`, and needs a list of links first. See "Forged links" below.

# Hard deletions
`create_and_destroy.dm` is a nightly test. It makes and `qdel()`s every `/atom/movable` type, then looks for anything still alive 30 seconds later, which the garbage collector would hard delete. The nightly workflow uploads its log. It logs one line per problem:
- `HARDDEL: <type> | <what it left>: <references>; <var holding it>; ...` is a hard deletion, with the vars still holding the object. "itself" means the type's own instance.
- `HARDDEL-LATE: after <type> | ...` is a hard deletion queued by a `spawn()`, a timer or a subsystem, which may come from any type tested before, so it is only logged. So is what a type whose `New()` or `Destroy()` sleeps leaves on the vLevel, since the server ran in the middle of its test.
- `HARDDEL-LEAK` is something whose `Destroy()` never reached `/datum/Destroy()`, usually a runtime. The test takes it out of the world with `del()`.
- `HARDDEL-RUNTIME` lists runtimes from that type's `New()` and `Destroy()`, or with "after <type>", from what ran between types. Error silencing is off while the test runs, so a runtime is listed under every type that has it. A runtime in the test's own code fails the test.
- `HARDDEL-FIXED` is a type on the known list that left nothing behind, and that no other type left alive either. A few random-loot types show up here in some runs without being fixed.

Types in `create_and_destroy_known.dm` are the backlog and don't fail the test. To fix one, clear the reference named in its `HARDDEL` line in `Destroy()`, run the test, and delete the types you fixed that it reports as `HARDDEL-FIXED`.

# Forged links
A player can send any link to any object at any time, so `Topic()` has to check that they could have the window open. `forged_links.dm` is a nightly test of that. It sends the links of every `/obj` type as someone out of reach, dead, unconscious or a ghost, and reports each type that a link changed.

To run it locally, run `python tools/ci/list_links.py`, then the test as above. Its `NOT COVERED` line lists the types where the links did nothing even for a healthy person beside the object, usually because the object needs something in it first. Test those by hand.

# Why would I want to do this?
The guarantees that the DM compiler can grant you are not many: code that compiles doesn't necessarily mean it will do what you intended it to, at run-time.
Unit testing helps you gain some confidence that your code works.
Not only that: if `your_feature` gets changed in the future, or if changes are done to some system `your_feature` depended on, a test will let you know before the damage is done.
It also keeps your feature fast. The Performance job counts the proc calls of each test with and without a PR, so it shows when a later change makes your feature slower. On the PR that adds the test, it lists how often the test called each proc that the PR changes.
