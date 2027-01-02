/mob/living/silicon/robot/mommi/sammi/sammi_safety_test
	var/emag_calls = 0

/mob/living/silicon/robot/mommi/sammi/sammi_safety_test/emag_act(mob/user, var/eorc = 1)
	emag_calls++
	return TRUE

/datum/unit_test/sammi_safety_access/start()
	var/turf/T = locate(run_loc_bottom_left.x + 2, run_loc_bottom_left.y + 2, run_loc_bottom_left.z)
	var/mob/living/carbon/human/U = allocate(/mob/living/carbon/human, get_step(T, SOUTH))
	var/mob/living/silicon/robot/mommi/sammi/sammi_safety_test/S = allocate(/mob/living/silicon/robot/mommi/sammi/sammi_safety_test, T)
	S.opened = TRUE
	var/obj/item/weapon/card/id/no_rd = allocate(/obj/item/weapon/card/id, U)
	no_rd.access = list(access_medical)
	U.put_in_active_hand(no_rd)
	S.attackby(no_rd, U)
	TEST_ASSERT_EQUAL(S.emag_calls, 0, "An ID without RD access reached the safety protocol prompt.")
	U.drop_item(no_rd)
	// Clientless alert() returns the first button on BYOND but null on OpenDream.
	#ifndef OPENDREAM
	var/obj/item/weapon/card/id/rd = allocate(/obj/item/weapon/card/id, U)
	rd.access = list(access_rd)
	U.put_in_active_hand(rd)
	S.attackby(rd, U)
	TEST_ASSERT_EQUAL(S.emag_calls, 1, "An ID with RD access did not reach the safety protocol prompt.")
	U.drop_item(rd)
	var/obj/item/weapon/card/id/captain = allocate(/obj/item/weapon/card/id, U)
	captain.access = get_all_accesses()
	U.put_in_active_hand(captain)
	S.attackby(captain, U)
	TEST_ASSERT_EQUAL(S.emag_calls, 2, "An ID with every access did not reach the safety protocol prompt.")
	#endif
