/datum/unit_test/mech_pilot
	abstract_type = /datum/unit_test/mech_pilot

// Mech movement is relayed through the pilot, so the pilot's canmove decides
// whether the exosuit can walk. A pilot with no usable legs is still the one
// driving, because the exosuit does the walking.

/datum/unit_test/mech_pilot/proc/make_human(turf/location, amputate_legs)
	var/mob/living/carbon/human/pilot = allocate(/mob/living/carbon/human, location)
	if(amputate_legs)
		for(var/limb_name in list(LIMB_LEFT_LEG, LIMB_RIGHT_LEG))
			var/datum/organ/external/leg = pilot.get_organ(limb_name)
			var/obj/item/severed_leg = leg.droplimb(TRUE, TRUE, FALSE, FALSE)
			if(istype(severed_leg))
				allocated += severed_leg // Dropped on the floor, outside the test area
		pilot.handle_organs(TRUE)
		pilot.knockdown = 0 //Losing a limb knocks the victim down; the pilot has since recovered
	return pilot

/datum/unit_test/mech_pilot/proc/seat(obj/mecha/mech, mob/living/carbon/human/pilot, is_occupant)
	pilot.forceMove(mech)
	if(is_occupant)
		mech.occupant = pilot
	pilot.update_canmove()

/datum/unit_test/mech_pilot/legless_pilot_can_drive/start()
	var/turf/centre = locate(100, 100, 1)
	var/obj/mecha/working/ripley/mk2/mech = allocate(/obj/mecha/working/ripley/mk2, centre)
	var/mob/living/carbon/human/pilot = make_human(centre, TRUE)

	TEST_ASSERT_EQUAL(pilot.can_stand, FALSE, "The amputated pilot can still stand, so this test proves nothing.") //The amputation must be real, not just has_limbs = 0
	seat(mech, pilot, TRUE)

	TEST_ASSERT_EQUAL(pilot.canmove, TRUE, "A legless pilot cannot drive their exosuit.")
	TEST_ASSERT_EQUAL(pilot.lying, FALSE, "A legless pilot is lying down in their exosuit.")

/datum/unit_test/mech_pilot/legless_passenger_cannot_drive/start()
	var/turf/centre = locate(100, 100, 1)
	var/obj/mecha/working/ripley/mk2/mech = allocate(/obj/mecha/working/ripley/mk2, centre)
	var/mob/living/carbon/human/pilot = make_human(centre, FALSE)
	var/mob/living/carbon/human/passenger = make_human(centre, TRUE)

	seat(mech, pilot, TRUE)
	seat(mech, passenger, FALSE)
	TEST_ASSERT_EQUAL(passenger.canmove, FALSE, "A legless passenger can move the exosuit.")
	TEST_ASSERT_EQUAL(pilot.canmove, TRUE, "The pilot cannot drive with a passenger aboard.")

/datum/unit_test/mech_pilot/unconscious_legless_pilot_cannot_drive/start()
	var/turf/centre = locate(100, 100, 1)
	var/obj/mecha/working/ripley/mk2/mech = allocate(/obj/mecha/working/ripley/mk2, centre)
	var/mob/living/carbon/human/pilot = make_human(centre, TRUE)

	seat(mech, pilot, TRUE)
	pilot.stat = UNCONSCIOUS
	pilot.update_canmove()
	TEST_ASSERT_EQUAL(pilot.canmove, FALSE, "An unconscious legless pilot can drive their exosuit.")

	pilot.stat = CONSCIOUS
	pilot.knockdown = 1
	pilot.update_canmove()
	TEST_ASSERT_EQUAL(pilot.canmove, FALSE, "A knocked down legless pilot can drive their exosuit.")

/datum/unit_test/mech_pilot/legged_pilot_unchanged/start()
	var/turf/centre = locate(100, 100, 1)
	var/obj/mecha/working/ripley/mk2/mech = allocate(/obj/mecha/working/ripley/mk2, centre)
	var/mob/living/carbon/human/pilot = make_human(centre, FALSE)

	seat(mech, pilot, TRUE)
	TEST_ASSERT_EQUAL(pilot.canmove, TRUE, "A pilot with legs cannot drive their exosuit.")

	pilot.forceMove(centre)
	mech.occupant = null
	pilot.update_canmove()
	TEST_ASSERT_EQUAL(pilot.canmove, TRUE, "A pilot with legs cannot move after leaving the exosuit.")

// Leaving the exosuit must hand the pilot's legless crawl state back.
/datum/unit_test/mech_pilot/legless_pilot_out_of_mech_cannot_walk/start()
	var/turf/centre = locate(100, 100, 1)
	var/obj/mecha/working/ripley/mk2/mech = allocate(/obj/mecha/working/ripley/mk2, centre)
	var/mob/living/carbon/human/pilot = make_human(centre, TRUE)

	seat(mech, pilot, TRUE)
	TEST_ASSERT_EQUAL(pilot.canmove, TRUE, "A legless pilot cannot drive their exosuit.")
	mech.go_out(centre)
	TEST_ASSERT_EQUAL(pilot.canmove, FALSE, "A legless pilot can walk after leaving the exosuit.")
	TEST_ASSERT_EQUAL(pilot.lying, TRUE, "A legless pilot is standing after leaving the exosuit.")
