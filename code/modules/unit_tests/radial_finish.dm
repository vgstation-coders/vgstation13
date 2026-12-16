// The client can disappear while a radial menu is open (its /client datum is
// deleted on disconnect, so current_user silently becomes null). wait() then
// returns because current_user is null, and show_radial_menu() calls finish()
// on the still-alive menu. finish() and the Destroy() it triggers must both
// tolerate a null current_user. A unit test cannot create a /client, so this
// subtype skips New()'s client bookkeeping to leave a menu in the state it is
// in after the client is gone.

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
