#ifndef OPENDREAM

/// The codes OpenDream-Link-Code gives are what the OpenDream server takes. Its test, opendream_accounts, reads the same ones
/datum/unit_test/opendream_link_codes/start()
	TEST_ASSERT_EQUAL(byond_link_code("West3436", 14186473, "unit-test-secret-0123"), "West3436.14186473.9903ee9473ed", "A link code isn't what the OpenDream server takes")
	TEST_ASSERT_EQUAL(byond_link_code("Dr. Byond Bob", 14186473, "unit-test-secret-0123"), "Dr%2E+Byond+Bob.14186473.148a08098801", "A link code for a key with a period isn't what the OpenDream server takes")

#endif
