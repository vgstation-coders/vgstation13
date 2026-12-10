/datum/unit_test/vector_duplicate/start()
	for(var/i in 0 to 99)
		var/_vector/V = new /_vector(i, i*2)
		var/_vector/D = V.duplicate()
		TEST_ASSERT(D != V, "duplicate() returned the same vector instead of a copy")
		TEST_ASSERT(D.x == V.x && D.y == V.y, "duplicate() of [V.toString()] gave [D.toString()]")

/datum/unit_test/vector_isnull/start()
	var/_vector/V = new /_vector(0,0.0)
	TEST_ASSERT(V.is_null(), "(0,0) is not a null vector")

/datum/unit_test/vector_isint/start()
	var/_vector/V = new /_vector(5416,115)
	TEST_ASSERT(V.is_integer(), "(5416,115) is not an integer vector")

	V = new /_vector(5416.044,115)
	TEST_ASSERT(!V.is_integer(), "(5416.044,115) is an integer vector")

/datum/unit_test/vector_toangle/start()
	var/_vector/V = new /_vector(1,1)
	TEST_ASSERT_EQUAL(V.toAngle(), 45, "Wrong angle for (1,1).")

	V = new /_vector(-1,1)
	TEST_ASSERT_EQUAL(V.toAngle(), 315, "Wrong angle for (-1,1).")

/datum/unit_test/vector_mirror/start()
	var/_vector/V = new /_vector(1,-1)
	var/_vector/N = new /_vector(0,1)
	var/_vector/M = new /_vector(1,1)
	var/_vector/R = V.mirrorWithNormal(N)
	TEST_ASSERT(R.equals(M), "Mirroring (1,-1) on the normal (0,1) gave [R.toString()], expected (1,1)")

/datum/unit_test/vector_dot/start()
	var/_vector/V1 = new /_vector(4,-1)
	var/_vector/V2 = new /_vector(1,1)
	TEST_ASSERT_EQUAL(V1.dot(V2), 3, "Wrong dot product of (4,-1) and (1,1).")

	V1 = new /_vector(0,2)
	V2 = new /_vector(1,1)
	TEST_ASSERT_EQUAL(V1.dot(V2), 2, "Wrong dot product of (0,2) and (1,1).")
