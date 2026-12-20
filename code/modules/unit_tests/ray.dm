// Rays starting from different points, so that equals() and overlaps() have to work out whether
// one origin lies on the other ray instead of taking the shortcut for identical origins.
// The direction (2,1) normalises to (1,0.5), which keeps the arithmetic exact.
/datum/unit_test/ray_equals/start()
	var/ray/R1 = new /ray(new /_vector(0,3), new /_vector(2,1))
	var/ray/further_along = new /ray(new /_vector(4,5), new /_vector(2,1))
	var/ray/parallel = new /ray(new /_vector(4,6), new /_vector(2,1))
	var/ray/other_direction = new /ray(new /_vector(0,3), new /_vector(1,2))
	TEST_ASSERT(R1.equals(further_along), "A ray starting further along another ray, in the same direction, is not equal to it.")
	TEST_ASSERT(!R1.equals(parallel), "A parallel ray that starts off the line is equal to it.")
	TEST_ASSERT(!R1.equals(other_direction), "Rays from the same origin in different directions are equal.")

/datum/unit_test/ray_overlaps/start()
	var/ray/R1 = new /ray(new /_vector(0,3), new /_vector(2,1))
	var/ray/same_line = new /ray(new /_vector(4,5), new /_vector(2,1))
	TEST_ASSERT(R1.overlaps(same_line), "Rays on the same line in the same direction do not overlap.")

	var/ray/reversed = new /ray(new /_vector(4,5), new /_vector(-2,-1))
	TEST_ASSERT(R1.overlaps(reversed), "Rays on the same line in opposite directions do not overlap.")
	TEST_ASSERT(!R1.equals(reversed), "Rays in opposite directions are equal.")

	var/ray/parallel = new /ray(new /_vector(4,6), new /_vector(-2,-1))
	TEST_ASSERT(!R1.overlaps(parallel), "Parallel rays on different lines overlap.")

/datum/unit_test/ray_hitsPoint/start()
	var/_vector/origin = new /_vector(0,3)
	var/_vector/direction = new /_vector(2,10)
	var/ray/R = new /ray(origin, direction)
	TEST_ASSERT(R.hitsPoint(new /_vector(1,8)), "A ray does not hit a point on its path.")
	TEST_ASSERT(!R.hitsPoint(new /_vector(1,9)), "A ray hits a point off its path.")

	// Rays along an axis take their own branches in hitsPoint().
	var/ray/horizontal = new /ray(new /_vector(0,3), new /_vector(1,0))
	TEST_ASSERT(horizontal.hitsPoint(new /_vector(5,3)), "A horizontal ray does not hit a point on its path.")
	TEST_ASSERT(!horizontal.hitsPoint(new /_vector(5,4)), "A horizontal ray hits a point above its path.")

	var/ray/vertical = new /ray(new /_vector(0,3), new /_vector(0,1))
	TEST_ASSERT(vertical.hitsPoint(new /_vector(0,8)), "A vertical ray does not hit a point on its path.")
	TEST_ASSERT(!vertical.hitsPoint(new /_vector(1,8)), "A vertical ray hits a point beside its path.")

/datum/unit_test/ray_getPoint/start()
	var/_vector/origin = new /_vector(0,3)
	var/_vector/direction = new /_vector(4,10)
	var/distance = 0.5
	var/_vector/P = new /_vector(0.2,3.5)
	var/ray/R = new /ray(origin, direction)
	var/_vector/result = R.getPoint(distance)
	TEST_ASSERT(result.equals(P), "Ray returned invalid point [result.toString()], expected [P.toString()]")
