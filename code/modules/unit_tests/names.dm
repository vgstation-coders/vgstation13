/datum/unit_test/names/start()
	// name, allow numbers, max length, expected result (null when the name is rejected)
	var/list/cases = list(
		//casing
		list("John Smith", 0, 20, "John Smith"),
		list("john smith", 0, 20, "John Smith"),
		list("JOHN SMITH", 0, 20, "JOHN SMITH"),
		list("JoHn sMiTh", 0, 20, "JoHn SMiTh"),

		//whitespace
		list("John  Smith", 0, 20, "John Smith"),
		list("John   Smith", 0, 20, "John Smith"),
		list("   John   ", 0, 20, "John"),
		list("   John   Smith   ", 0, 20, "John Smith"),

		//common punctuation
		list("john'smith", 0, 20, "John'smith"),
		list("john-smith", 0, 20, "John-smith"),
		list("john.smith", 0, 20, "John.smith"),
		list("Jane A. Doe-D'Smith", 0, 20, "Jane A. Doe-D'Smith"),

		//digits and specials
		list("1john smith1", 0, 20, "John Smith"),
		list("1john smith1", 1, 20, "John Smith1"),
		list("1john#smith1", 0, 20, "Johnsmith"),
		list("1john#smith1", 1, 20, "John#smith1"),
		list(" 1john#smith1", 0, 20, "Johnsmith"),
		list(" 1john#smith1", 1, 20, "John#smith1"),
		list("john#smith", 0, 20, "Johnsmith"),
		list("john#smith", 1, 20, "John#smith"),
		list("#john smith", 0, 20, "John Smith"),
		list("#john smith", 1, 20, "John Smith"),
		list("Robot #69", 0, 20, "Robot"),
		list("Robot #69", 1, 20, "Robot #69"),

		//length
		list("John Smith", 0, 0, null),
		list("n", 0, 3, null),
		list("#", 1, 3, null),
		list("##", 1, 3, null),
		list("John", 0, 3, null),
		list("Joh ", 0, 3, null),
		list("John", 0, 4, "John"),
		list("A...", 0, 20, null),
		list("A###", 1, 20, null),
		list("John John John John John J", 0, 26, "John John John John John J"),
		list("John John John John John Jo", 0, 26, null),

		//grief names
		list("space", 0, 20, null),
		list("  wall  ", 0, 20, null),
		list("Unknown", 0, 20, null),

		//invalid chars
		list("john^smith", 1, 20, null),
		list("john\[\]smith", 0, 20, null),
		list("john()smith", 1, 20, null),
		list("john_smith", 1, 20, null),

		//cat on keyboard
		list("  94vtw8myn0 vt 4ewy98", 0, 26, "Vtwmyn Vt Ewy"),
		list("  94vtw8myn0 vt 4ewy98", 1, 26, "Vtw8myn0 Vt 4ewy98"),
		list("39yc42m8mc-0uy29t3qx", 0, 26, "Ycmmc-uytqx"),
		list("39yc42m8mc-0uy29t3qx", 1, 26, "Yc42m8mc-0uy29t3qx"),
		list("d\]vamf\[-svmMU(V#$m\]3", 0, 26, null),
		list("d\]vamf\[-svmMU(V#$m\]3", 1, 26, null),
	)
	for(var/list/C in cases)
		var/result = reject_bad_name(C[1], C[2], C[3])
		if(result != C[4])
			TEST_FAIL("reject_bad_name(\"[C[1]]\", [C[2]], [C[3]]) returned [isnull(result) ? "null" : "\"[result]\""], expected [isnull(C[4]) ? "null" : "\"[C[4]]\""]")
