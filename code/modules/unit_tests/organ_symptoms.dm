// Damaged lungs make their owner gasp and cough in a spawn(), and the owner can be deleted before it runs
/datum/unit_test/organ_symptoms_deleted_owner/start()
	var/mob/living/carbon/human/H = allocate(/mob/living/carbon/human)
	var/datum/organ/internal/lungs/L = H.get_lungs()
	L.damage = 40 // Half of the breaths have a symptom
	for(var/i in 1 to 20)
		L.process()
	TEST_ASSERT(H.losebreath, "The damaged lungs had no symptoms")
	qdel(H)
	sleep(1) // A runtime in what they spawned fails the test
