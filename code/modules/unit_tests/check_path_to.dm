// check_path_to() is an exact reach check for something that cannot open doors, such as a ranged changeling sting:
// at most `range` steps, diagonal steps included, and never through or around what blocks it.

/datum/unit_test/check_path_to
	var/turf/centre
	var/mob/living/carbon/human/mover
	var/list/placed = list()

/datum/unit_test/check_path_to/New()
	..()
	centre = locate(3, 3, 1)
	mover = place(/mob/living/carbon/human, 0, 0)

/datum/unit_test/check_path_to/Destroy()
	QDEL_LIST(placed)
	..()

/datum/unit_test/check_path_to/proc/offset(dx, dy)
	return locate(centre.x + dx, centre.y + dy, centre.z)

/datum/unit_test/check_path_to/proc/place(type, dx, dy)
	var/atom/movable/thing = new type(offset(dx, dy))
	placed += thing
	return thing

/datum/unit_test/check_path_to/start()

/datum/unit_test/check_path_to/open_floor/start()
	assert_eq(check_path_to(mover, mover, 2), TRUE)
	assert_eq(check_path_to(mover, offset(1, 1), 1), TRUE)
	assert_eq(check_path_to(mover, offset(2, 1), 2), TRUE)
	assert_eq(check_path_to(mover, offset(2, 2), 2), TRUE)
	assert_eq(check_path_to(mover, offset(2, 0), 1), FALSE)

// A diagonal step needs a clear cardinal detour, and the step count is exact: there is no longer way around.
/datum/unit_test/check_path_to/corners/start()
	place(/obj/structure/closet, 1, 0)
	assert_eq(check_path_to(mover, offset(1, 0), 1), FALSE)
	assert_eq(check_path_to(mover, offset(1, 1), 1), TRUE)
	place(/obj/structure/closet, 0, 1)
	assert_eq(check_path_to(mover, offset(1, 1), 1), FALSE)
	assert_eq(check_path_to(mover, offset(1, 1), 2), FALSE)
	assert_eq(check_path_to(mover, offset(2, 2), 2), FALSE)

// A closed door blocks even when it needs no access. A mob walking a path would open it, so the pathfinder lets it through.
/datum/unit_test/check_path_to/doors/start()
	var/obj/machinery/door/airlock/airlock = place(/obj/machinery/door/airlock, 0, 1)
	assert_eq(airlock.CanPathPass(null), TRUE)
	assert_eq(check_path_to(mover, airlock, 1), FALSE)
	airlock.setDensity(FALSE)
	assert_eq(check_path_to(mover, airlock, 1), TRUE)

	var/obj/machinery/door/window/windoor = place(/obj/machinery/door/window, 0, 0)
	windoor.dir = EAST
	assert_eq(check_path_to(mover, offset(1, 0), 1), FALSE)
	assert_eq(check_path_to(mover, offset(-1, 0), 1), TRUE)
