// Clown curse gear is acid-proof only while its wearer is clumsy. Acid can also
// hit it on a turf or in a bag, where there is no wearer to ask.

/datum/unit_test/clown_curse_dissolve/start()

/datum/unit_test/clown_curse_dissolve/proc/check_gear(obj/item/curse_gear, obj/item/plain_gear, mob/living/carbon/human/wearer, slot)
	var/normal_result = plain_gear.dissolvable()
	assert_eq(normal_result ? TRUE : FALSE, TRUE) //The plain version melts, or this test proves nothing

	//On the floor: no wearer, the normal result
	assert_eq(curse_gear.dissolvable(), normal_result)

	//In a bag: still no wearer
	var/obj/item/weapon/storage/backpack/bag = new(curse_gear.loc)
	curse_gear.forceMove(bag)
	assert_eq(curse_gear.dissolvable(), normal_result)
	curse_gear.forceMove(wearer.loc)
	qdel(bag)

	//Held in the hand of someone who is clumsy: held is not worn
	wearer.mutations.Add(M_CLUMSY)
	wearer.put_in_hands(curse_gear)
	assert_eq(curse_gear.loc, wearer)
	assert_eq(curse_gear.dissolvable(), normal_result)
	wearer.drop_item(curse_gear, wearer.loc, force_drop = TRUE)
	wearer.mutations.Remove(M_CLUMSY)

	//Worn by someone who is not clumsy: the curse is cured
	wearer.equip_to_slot_if_possible(curse_gear, slot, TRUE)
	assert_eq(curse_gear.loc, wearer)
	assert_eq(curse_gear.dissolvable(), normal_result)

	//Worn by someone who is clumsy: still cursed
	wearer.mutations.Add(M_CLUMSY)
	assert_eq(curse_gear.dissolvable(), FALSE)
	wearer.mutations.Remove(M_CLUMSY)

/datum/unit_test/clown_curse_dissolve/shoes/start()
	var/turf/centre = locate(100, 100, 1)
	var/mob/living/carbon/human/wearer = new(centre)
	var/obj/item/clothing/shoes/clown_shoes/stickymagic/curse_gear = new(centre)
	var/obj/item/clothing/shoes/clown_shoes/plain_gear = new(centre)
	check_gear(curse_gear, plain_gear, wearer, slot_shoes)
	qdel(wearer)

/datum/unit_test/clown_curse_dissolve/mask/start()
	var/turf/centre = locate(100, 100, 1)
	var/mob/living/carbon/human/wearer = new(centre)
	var/obj/item/clothing/mask/gas/clown_hat/stickymagic/curse_gear = new(centre)
	var/obj/item/clothing/mask/gas/clown_hat/plain_gear = new(centre)
	check_gear(curse_gear, plain_gear, wearer, slot_wear_mask)
	qdel(wearer)
