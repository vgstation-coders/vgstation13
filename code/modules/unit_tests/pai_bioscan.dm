// The pAI Host Bioscan must walk up to the living host without crashing.

/datum/unit_test/pai_bioscan/start()

/datum/unit_test/pai_bioscan/proc/make_pai(atom/where)
	var/obj/item/device/paicard/card = new(where)
	var/mob/living/silicon/pai/pai = new(card)
	card.setPersonality(pai)
	pai.subscreen = 2
	return pai

// Deleting the card kills the pAI it holds (paicard/Destroy calls pai.death, which deletes it).
/datum/unit_test/pai_bioscan/proc/delete_pai(mob/living/silicon/pai/pai)
	qdel(pai.card)
	if(!QDELETED(pai))
		fail("Deleting the pAI card did not delete the pAI.")
		qdel(pai)

/datum/unit_test/pai_bioscan/proc/count_text(haystack, needle)
	var/count = 0
	var/position = findtext(haystack, needle)
	while(position)
		count++
		position = findtext(haystack, needle, position + length(needle))
	return count

/datum/unit_test/pai_bioscan/host_found_once/start()
	var/turf/centre = locate(100, 100, 1)
	var/mob/living/carbon/human/host = new(centre)
	var/mob/living/silicon/pai/pai = make_pai(host)
	var/html = pai.softwareMedicalRecord()
	assert_eq(count_text(html, "Update Scan"), 1)
	delete_pai(pai)
	qdel(host)

// The card sits in a container the host carries: the scan must be offered once, for the host only.
/datum/unit_test/pai_bioscan/host_found_through_container/start()
	var/turf/centre = locate(100, 100, 1)
	var/mob/living/carbon/human/host = new(centre)
	var/obj/item/weapon/storage/backpack/pack = new(host)
	var/mob/living/silicon/pai/pai = make_pai(pack)
	var/html = pai.softwareMedicalRecord()
	assert_eq(count_text(html, "Update Scan"), 1)
	delete_pai(pai)
	qdel(pack)
	qdel(host)

/datum/unit_test/pai_bioscan/no_host_on_floor/start()
	var/turf/centre = locate(100, 100, 1)
	var/mob/living/silicon/pai/pai = make_pai(centre)
	var/html = pai.softwareMedicalRecord()
	assert_eq(count_text(html, "Update Scan"), 0)
	assert_eq(pai.subscreen, 0)
	delete_pai(pai)

// A pAI that is in nullspace has no holder to walk up from: report no host instead of runtiming.
/datum/unit_test/pai_bioscan/no_host_in_nullspace/start()
	var/mob/living/silicon/pai/pai = make_pai(null)
	pai.loc = null
	var/html = pai.softwareMedicalRecord()
	assert_eq(count_text(html, "Update Scan"), 0)
	assert_eq(pai.subscreen, 0)
	delete_pai(pai)
