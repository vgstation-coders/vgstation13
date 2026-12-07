

/datum/unit_test/borer/start()

/datum/unit_test/borer/detach_from_slime/start()
    var/turf/some_place = locate(100, 92, 1)
    var/mob/living/carbon/human/slime/test_slime = new(some_place)
    var/mob/living/simple_animal/borer/test_borer = new(some_place)

    test_borer.perform_infestation(test_slime)
    test_slime.death()
    var/obj/item/weapon/gun/hookshot/flesh/test_fleshshot = locate(/obj/item/weapon/gun/hookshot/flesh) in some_place

    assert_eq(test_fleshshot, null)

/// A host limb can be destroyed while a borer is implanted. Detach must still
/// clear the host references instead of runtimeing on the missing organ.
/datum/unit_test/borer/detach_without_host_organ/start()
	var/turf/some_place = locate(100, 92, 1)
	var/mob/living/carbon/human/host = new(some_place)
	var/mob/living/simple_animal/borer/test_borer = new(some_place)

	test_borer.perform_infestation(host)
	var/limb = test_borer.hostlimb
	if(!limb)
		qdel(test_borer)
		qdel(host)
		return fail("the borer did not record a host limb")

	// Simulate the limb organ datum being destroyed while the borer is inside.
	var/datum/organ/external/limb_organ = host.get_organ(limb)
	host.organs_by_name[limb] = null
	test_borer.detach()

	var/failure = null
	if(test_borer.host)
		failure = "detach left the borer attached to the host"
	else if(test_borer.hostlimb)
		failure = "detach left the host limb set"
	// detach() could not reach the organ, so the borer is still registered in
	// it. Unregister it, or deleting the host deletes the borer a second time.
	limb_organ.implants -= test_borer
	// Restore the organ so deleting the host does not hit the unrelated
	// internal-organ teardown path for a missing parent limb.
	host.organs_by_name[limb] = limb_organ
	qdel(test_borer)
	qdel(host)
	if(failure)
		fail(failure)

/// perform_infestation() must look the organ up before touching the host state.
/// A host whose limb organ is gone has to refuse the infestation instead of
/// half-attaching the borer to it.
/datum/unit_test/borer/infestation_without_organ/start()
	var/turf/some_place = locate(100, 92, 1)
	var/mob/living/carbon/human/host = new(some_place)
	var/mob/living/simple_animal/borer/test_borer = new(some_place)

	var/datum/organ/external/head/head_organ = host.get_organ(LIMB_HEAD)
	host.organs_by_name[LIMB_HEAD] = null

	var/attached = test_borer.perform_infestation(host, LIMB_HEAD)

	var/failure = null
	if(attached)
		failure = "perform_infestation() accepted a host with no head organ"
	else if(test_borer.host)
		failure = "a refused infestation left the borer with a host"
	else if(test_borer.hostlimb)
		failure = "a refused infestation left the host limb set"
	else if(test_borer.loc == host)
		failure = "the borer was moved into the host anyway"

	// Restore the organ so deleting the host does not hit the missing-parent path.
	host.organs_by_name[LIMB_HEAD] = head_organ
	qdel(test_borer)
	qdel(host)
	if(failure)
		fail(failure)

