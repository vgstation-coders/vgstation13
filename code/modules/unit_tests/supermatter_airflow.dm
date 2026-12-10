/datum/unit_test/supermatter
	abstract_type = /datum/unit_test/supermatter

// Airflow throwing the shard into someone, or someone into the shard, dusts them like touching it does.
/datum/unit_test/supermatter/airflow_hit/start()
	var/turf/pos = locate(101, 100, 1) // Nice place with a good atmosphere
	var/mob/living/carbon/human/human = allocate(/mob/living/carbon/human, pos)
	var/obj/machinery/power/supermatter/shard/shard = allocate(/obj/machinery/power/supermatter/shard, pos)
	shard.airflow_hit(human)
	sweep_remains(pos)
	TEST_ASSERT_EQUAL(human.stat, DEAD, "A human hit by a supermatter shard thrown by airflow survived.")
	human = allocate(/mob/living/carbon/human, pos)
	human.airflow_hit(shard)
	sweep_remains(pos)
	TEST_ASSERT_EQUAL(human.stat, DEAD, "A human thrown into a supermatter shard by airflow survived.")

// Dusting leaves remains behind, outside the test area that is cleared after each test.
/datum/unit_test/supermatter/airflow_hit/proc/sweep_remains(turf/pos)
	for(var/obj/effect/decal/remains/remains in pos)
		qdel(remains)
