// The Central Atmospherics Computer shows "Logged in as: <name>" in its NanoUI
// header whenever data["logged_in"] is true. The login name has to be in the
// data for both an ID login and a full-access user without an ID.

/datum/nanoui/atmos_control_login_test
	var/list/captured_data

/datum/nanoui/atmos_control_login_test/push_data(data, force_push = 0)
	captured_data = data

/datum/unit_test/atmos_control_login
	abstract_type = /datum/unit_test/atmos_control_login

/datum/unit_test/atmos_control_login/proc/get_ui_data(obj/machinery/computer/atmoscontrol/computer, mob/user)
	var/datum/nanoui/atmos_control_login_test/ui = allocate(/datum/nanoui/atmos_control_login_test, user, computer, "main", "atmos_control.tmpl")
	computer.ui_interact(user, "main", ui, 0)
	return ui.captured_data

/datum/unit_test/atmos_control_login/id_card/start()
	var/obj/machinery/computer/atmoscontrol/computer = allocate(/obj/machinery/computer/atmoscontrol)
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human)
	var/obj/item/weapon/card/id/id = allocate(/obj/item/weapon/card/id)
	id.registered_name = "Test Engineer"
	id.assignment = "Atmospheric Technician"

	TEST_ASSERT(user.put_in_active_hand(id), "The test human could not hold the ID card.")
	TEST_ASSERT_EQUAL(user.get_active_hand(), id, "The ID card is not in the test human's active hand.")

	usr = user
	computer.Topic("", list("login" = "1"))
	usr = null

	TEST_ASSERT_EQUAL(computer.log_in_id, id, "Logging in with an ID card did not store the card.")
	var/list/ui_data = get_ui_data(computer, user)
	TEST_ASSERT_EQUAL(ui_data["logged_in"], TRUE, "An ID login is not shown as logged in.")
	TEST_ASSERT_EQUAL(ui_data["login_name"], "Test Engineer, Atmospheric Technician", "The UI shows the wrong login name for an ID login.")

/datum/unit_test/atmos_control_login/full_access_no_id/start()
	var/obj/machinery/computer/atmoscontrol/computer = allocate(/obj/machinery/computer/atmoscontrol)
	var/mob/living/silicon/ai/user = allocate(/mob/living/silicon/ai, run_loc_bottom_left, null, null, TRUE)

	TEST_ASSERT_EQUAL(user.hasFullAccess(), TRUE, "The AI does not have full access, so this test proves nothing.")
	TEST_ASSERT_NULL(computer.log_in_id, "The computer already has a logged-in ID.")

	var/list/ui_data = get_ui_data(computer, user)
	TEST_ASSERT_EQUAL(ui_data["logged_in"], TRUE, "A full-access user is not shown as logged in.")
	TEST_ASSERT_NOTNULL(ui_data["login_name"], "A full-access user with no ID has no login_name in the UI data.")
	TEST_ASSERT_EQUAL(ui_data["login_name"], user.name, "The UI shows the wrong login name for a full-access user with no ID.")
