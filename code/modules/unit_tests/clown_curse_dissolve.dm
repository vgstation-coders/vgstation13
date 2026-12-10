// Clown curse gear is acid-proof only while its wearer is clumsy. Acid can also
// hit it on a turf or in a bag, where there is no wearer to ask.

/datum/unit_test/clown_curse_dissolve
	abstract_type = /datum/unit_test/clown_curse_dissolve

/datum/unit_test/clown_curse_dissolve/proc/check_gear(obj/item/curse_gear, obj/item/plain_gear, mob/living/carbon/human/wearer, slot)
	var/normal_result = plain_gear.dissolvable()
	TEST_ASSERT(normal_result, "the plain version of [curse_gear] does not melt, so this test proves nothing")

	//On the floor: no wearer, the normal result
	TEST_ASSERT_EQUAL(curse_gear.dissolvable(), normal_result, "Cursed gear on the floor did not melt like the plain version.")

	//In a bag: still no wearer
	var/obj/item/weapon/storage/backpack/bag = allocate(/obj/item/weapon/storage/backpack, curse_gear.loc)
	curse_gear.forceMove(bag)
	TEST_ASSERT_EQUAL(curse_gear.dissolvable(), normal_result, "Cursed gear in a bag did not melt like the plain version.")
	curse_gear.forceMove(wearer.loc)

	//Held in the hand of someone who is clumsy: held is not worn
	wearer.mutations.Add(M_CLUMSY)
	wearer.put_in_hands(curse_gear)
	TEST_ASSERT_EQUAL(curse_gear.loc, wearer, "The wearer could not pick up the cursed gear.")
	TEST_ASSERT_EQUAL(curse_gear.dissolvable(), normal_result, "Cursed gear held by a clumsy person did not melt like the plain version.")
	wearer.drop_item(curse_gear, wearer.loc, force_drop = TRUE)
	wearer.mutations.Remove(M_CLUMSY)

	//Worn by someone who is not clumsy: the curse is cured
	wearer.equip_to_slot_if_possible(curse_gear, slot, TRUE)
	TEST_ASSERT_EQUAL(curse_gear.loc, wearer, "The wearer could not put on the cursed gear.")
	TEST_ASSERT_EQUAL(curse_gear.dissolvable(), normal_result, "Cursed gear worn by someone who is not clumsy did not melt like the plain version.")

	//Worn by someone who is clumsy: still cursed
	wearer.mutations.Add(M_CLUMSY)
	TEST_ASSERT_EQUAL(curse_gear.dissolvable(), FALSE, "Cursed gear worn by a clumsy person melted.")

/datum/unit_test/clown_curse_dissolve/shoes/start()
	var/turf/centre = locate(100, 100, 1)
	var/mob/living/carbon/human/wearer = allocate(/mob/living/carbon/human, centre)
	var/obj/item/clothing/shoes/clown_shoes/stickymagic/curse_gear = allocate(/obj/item/clothing/shoes/clown_shoes/stickymagic, centre)
	var/obj/item/clothing/shoes/clown_shoes/plain_gear = allocate(/obj/item/clothing/shoes/clown_shoes, centre)
	check_gear(curse_gear, plain_gear, wearer, slot_shoes)

/datum/unit_test/clown_curse_dissolve/mask/start()
	var/turf/centre = locate(100, 100, 1)
	var/mob/living/carbon/human/wearer = allocate(/mob/living/carbon/human, centre)
	var/obj/item/clothing/mask/gas/clown_hat/stickymagic/curse_gear = allocate(/obj/item/clothing/mask/gas/clown_hat/stickymagic, centre)
	var/obj/item/clothing/mask/gas/clown_hat/plain_gear = allocate(/obj/item/clothing/mask/gas/clown_hat, centre)
	check_gear(curse_gear, plain_gear, wearer, slot_wear_mask)
