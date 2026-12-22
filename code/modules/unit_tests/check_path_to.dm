// check_path_to() is an exact reach check for something that cannot open doors, such as a ranged changeling sting:
// at most `range` steps, diagonal steps included, and never through or around what blocks it.

// The mover stands in the middle of the test area, which is open floor with nothing on it. The checks reach at most
// two tiles from it in any direction, and the area leaves four, so every route they consider is inside it.
/datum/unit_test/check_path_to
	abstract_type = /datum/unit_test/check_path_to
	var/turf/centre
	var/mob/living/carbon/human/mover

// Called first by each test: the test area is only checked and emptied after New().
/datum/unit_test/check_path_to/proc/set_up()
	centre = get_test_centre()
	mover = place(/mob/living/carbon/human, 0, 0)

/datum/unit_test/check_path_to/proc/offset(dx, dy)
	return locate(centre.x + dx, centre.y + dy, centre.z)

/datum/unit_test/check_path_to/proc/place(type, dx, dy)
	return allocate(type, offset(dx, dy))

/datum/unit_test/check_path_to/open_floor/start()
	set_up()
	TEST_ASSERT_EQUAL(check_path_to(mover, mover, 2), TRUE, "The mover cannot reach its own turf.")
	TEST_ASSERT_EQUAL(check_path_to(mover, offset(1, 1), 1), TRUE, "One diagonal step over open floor is out of a reach of 1.")
	TEST_ASSERT_EQUAL(check_path_to(mover, offset(2, 1), 2), TRUE, "A turf two steps away over open floor is out of a reach of 2.")
	TEST_ASSERT_EQUAL(check_path_to(mover, offset(2, 2), 2), TRUE, "Two diagonal steps over open floor are out of a reach of 2.")
	TEST_ASSERT_EQUAL(check_path_to(mover, offset(2, 0), 1), FALSE, "A turf two steps away is within a reach of 1.")

// A diagonal step needs a clear cardinal detour, and the step count is exact: there is no longer way around.
/datum/unit_test/check_path_to/corners/start()
	set_up()
	place(/obj/structure/closet, 1, 0)
	TEST_ASSERT_EQUAL(check_path_to(mover, offset(1, 0), 1), FALSE, "A turf with a closet on it is in reach.")
	TEST_ASSERT_EQUAL(check_path_to(mover, offset(1, 1), 1), TRUE, "A diagonal step is blocked by a closet on only one of its two detours.")
	place(/obj/structure/closet, 0, 1)
	TEST_ASSERT_EQUAL(check_path_to(mover, offset(1, 1), 1), FALSE, "A diagonal step cut the corner between two closets.")
	TEST_ASSERT_EQUAL(check_path_to(mover, offset(1, 1), 2), FALSE, "A diagonal step between two closets is in a reach of 2, which no route around them fits in.")
	TEST_ASSERT_EQUAL(check_path_to(mover, offset(2, 2), 2), FALSE, "A turf two diagonal steps away, past the corner between two closets, is in a reach of 2.")

// A closed door blocks even when it needs no access. A mob walking a path would open it, so the pathfinder lets it through.
/datum/unit_test/check_path_to/doors/start()
	set_up()
	var/obj/machinery/door/airlock/airlock = place(/obj/machinery/door/airlock, 0, 1)
	TEST_ASSERT_EQUAL(airlock.CanPathPass(null), TRUE, "The pathfinder does not let a mob through a closed airlock that needs no access.")
	TEST_ASSERT_EQUAL(check_path_to(mover, airlock, 1), FALSE, "A closed airlock that needs no access is in reach.")
	airlock.setDensity(FALSE)
	TEST_ASSERT_EQUAL(check_path_to(mover, airlock, 1), TRUE, "An open airlock is out of reach.")

	var/obj/machinery/door/window/windoor = place(/obj/machinery/door/window, 0, 0)
	windoor.dir = EAST
	TEST_ASSERT_EQUAL(check_path_to(mover, offset(1, 0), 1), FALSE, "The turf behind a closed windoor on the mover's turf is in reach.")
	TEST_ASSERT_EQUAL(check_path_to(mover, offset(-1, 0), 1), TRUE, "A closed windoor on the mover's turf blocks the side it does not face.")
