// A menu whose client disappeared must tolerate a null current_user in finish() and Destroy(); this subtype skips New()'s client bookkeeping to reach that state.

/datum/radial_menu/no_current_user

/datum/radial_menu/no_current_user/New()
	return

/datum/unit_test/radial_finish_null_current_user/start()
	var/datum/radial_menu/no_current_user/menu = allocate(/datum/radial_menu/no_current_user)
	TEST_ASSERT_NULL(menu.current_user, "The menu has a current_user, so it does not exercise the disconnect path.")
	menu.finish()
	TEST_ASSERT(QDELETED(menu), "finish() did not delete the radial menu.")

/datum/unit_test/radial_destroy_null_current_user/start()
	var/datum/radial_menu/no_current_user/menu = allocate(/datum/radial_menu/no_current_user)
	TEST_ASSERT_NULL(menu.current_user, "The menu has a current_user, so it does not exercise the disconnect path.")
	qdel(menu)
	TEST_ASSERT(QDELETED(menu), "Destroy() did not delete the radial menu.")
