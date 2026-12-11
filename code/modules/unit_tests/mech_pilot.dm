/datum/unit_test/mech_pilot/start()

// Mech movement is relayed through the pilot, so the pilot's canmove decides
// whether the exosuit can walk. A pilot with no usable legs is still the one
// driving, because the exosuit does the walking.

/datum/unit_test/mech_pilot/proc/make_human(turf/location, amputate_legs)
	var/mob/living/carbon/human/pilot = new(location)
	if(amputate_legs)
		for(var/limb_name in list(LIMB_LEFT_LEG, LIMB_RIGHT_LEG))
			var/datum/organ/external/leg = pilot.get_organ(limb_name)
			leg.droplimb(TRUE, TRUE, FALSE, FALSE)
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
	var/obj/mecha/working/ripley/mk2/mech = new(centre)
	var/mob/living/carbon/human/pilot = make_human(centre, TRUE)

	assert_eq(pilot.can_stand, FALSE) //The amputation must be real, not just has_limbs = 0
	seat(mech, pilot, TRUE)

	assert_eq(pilot.canmove, TRUE)
	assert_eq(pilot.lying, FALSE)

	qdel(pilot)
	qdel(mech)

/datum/unit_test/mech_pilot/legless_passenger_cannot_drive/start()
	var/turf/centre = locate(100, 100, 1)
	var/obj/mecha/working/ripley/mk2/mech = new(centre)
	var/mob/living/carbon/human/pilot = make_human(centre, FALSE)
	var/mob/living/carbon/human/passenger = make_human(centre, TRUE)

	seat(mech, pilot, TRUE)
	seat(mech, passenger, FALSE)
	assert_eq(passenger.canmove, FALSE)
	assert_eq(pilot.canmove, TRUE)

	qdel(pilot)
	qdel(passenger)
	qdel(mech)

/datum/unit_test/mech_pilot/unconscious_legless_pilot_cannot_drive/start()
	var/turf/centre = locate(100, 100, 1)
	var/obj/mecha/working/ripley/mk2/mech = new(centre)
	var/mob/living/carbon/human/pilot = make_human(centre, TRUE)

	seat(mech, pilot, TRUE)
	pilot.stat = UNCONSCIOUS
	pilot.update_canmove()
	assert_eq(pilot.canmove, FALSE)

	pilot.stat = CONSCIOUS
	pilot.knockdown = 1
	pilot.update_canmove()
	assert_eq(pilot.canmove, FALSE)

	qdel(pilot)
	qdel(mech)

/datum/unit_test/mech_pilot/legged_pilot_unchanged/start()
	var/turf/centre = locate(100, 100, 1)
	var/obj/mecha/working/ripley/mk2/mech = new(centre)
	var/mob/living/carbon/human/pilot = make_human(centre, FALSE)

	seat(mech, pilot, TRUE)
	assert_eq(pilot.canmove, TRUE)

	pilot.forceMove(centre)
	mech.occupant = null
	pilot.update_canmove()
	assert_eq(pilot.canmove, TRUE)

	qdel(pilot)
	qdel(mech)

// Leaving the exosuit must hand the pilot's legless crawl state back.
/datum/unit_test/mech_pilot/legless_pilot_out_of_mech_cannot_walk/start()
	var/turf/centre = locate(100, 100, 1)
	var/obj/mecha/working/ripley/mk2/mech = new(centre)
	var/mob/living/carbon/human/pilot = make_human(centre, TRUE)

	seat(mech, pilot, TRUE)
	assert_eq(pilot.canmove, TRUE)
	mech.go_out(centre)
	assert_eq(pilot.canmove, FALSE)
	assert_eq(pilot.lying, TRUE)

	qdel(pilot)
	qdel(mech)
