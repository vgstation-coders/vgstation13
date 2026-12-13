/datum/unit_test/num2hex/start()
	// number, digits, expected result
	var/list/cases = list(
		list(0, 1, "0"),
		list(1, 1, "1"),
		list(15, 1, "F"),
		list(16, 1, "0"),
		list(0xABCDE, 1, "E"),
		list(SHORT_REAL_LIMIT-1, 1, "F"),

		list(0, 2, "00"),
		list(1, 2, "01"),
		list(15, 2, "0F"),
		list(16, 2, "10"),
		list(0xABCDE, 2, "DE"),
		list(SHORT_REAL_LIMIT-1, 2, "FF"),

		list(0, 8, "00000000"),
		list(1, 8, "00000001"),
		list(15, 8, "0000000F"),
		list(16, 8, "00000010"),
		list(0xABCDE, 8, "000ABCDE"),
		list(SHORT_REAL_LIMIT-1, 8, "00FFFFFF"),
	)
	for(var/list/C in cases)
		var/result = num2hex(C[1], C[2])
		if(result != C[3])
			TEST_FAIL("num2hex([C[1]], [C[2]]) returned \"[result]\", expected \"[C[3]]\"")
