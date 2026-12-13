/datum/unit_test/supermatter
	abstract_type = /datum/unit_test/supermatter

// Airflow throwing the shard into someone, or someone into the shard, dusts them like touching it does.
/datum/unit_test/supermatter/airflow_hit/start()
	var/mob/living/carbon/human/human = allocate(/mob/living/carbon/human)
	var/obj/machinery/power/supermatter/shard/shard = allocate(/obj/machinery/power/supermatter/shard)
	shard.airflow_hit(human)
	TEST_ASSERT_EQUAL(human.stat, DEAD, "A human hit by a supermatter shard thrown by airflow survived.")
	human = allocate(/mob/living/carbon/human)
	human.airflow_hit(shard)
	TEST_ASSERT_EQUAL(human.stat, DEAD, "A human thrown into a supermatter shard by airflow survived.")
