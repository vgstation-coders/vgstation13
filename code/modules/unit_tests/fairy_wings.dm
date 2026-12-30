// The flying fairy wings only let you fly while they are worn, however they are taken off
/datum/unit_test/fairy_wings
	abstract_type = /datum/unit_test/fairy_wings
	var/mob/living/carbon/human/wearer
	var/obj/item/clothing/suit/clownpiece/flying/wings

/datum/unit_test/fairy_wings/Destroy()
	wearer = null
	wings = null
	return ..()

/datum/unit_test/fairy_wings/proc/wear_wings()
	wearer = allocate(/mob/living/carbon/human)
	wings = allocate(/obj/item/clothing/suit/clownpiece/flying)
	wearer.put_in_active_hand(wings)
	wearer.equip_to_slot_if_possible(wings, slot_wear_suit)
	TEST_ASSERT_EQUAL(wearer.wear_suit, wings, "The wings aren't worn.")
	TEST_ASSERT(wearer.flying, "Wearing the wings doesn't make you fly.")

// Putting on another suit swaps the wings into your hand
/datum/unit_test/fairy_wings/swapped/start()
	wear_wings()
	var/obj/item/clothing/suit/maidapron/apron = allocate(/obj/item/clothing/suit/maidapron)
	wearer.put_in_active_hand(apron)
	wearer.equip_to_slot_if_possible(apron, slot_wear_suit)
	TEST_ASSERT_EQUAL(wearer.wear_suit, apron, "The other suit isn't worn.")
	TEST_ASSERT(wearer.is_holding_item(wings), "The wings weren't swapped into a hand.")
	TEST_ASSERT(!wearer.flying, "You keep flying after swapping the wings for another suit.")

// Another flying pair is put on before the old one comes off, so taking the old one off mustn't stop you
/datum/unit_test/fairy_wings/swapped_for_wings/start()
	wear_wings()
	var/obj/item/clothing/suit/clownpiece/flying/new_wings = allocate(/obj/item/clothing/suit/clownpiece/flying)
	wearer.put_in_active_hand(new_wings)
	wearer.equip_to_slot_if_possible(new_wings, slot_wear_suit)
	TEST_ASSERT_EQUAL(wearer.wear_suit, new_wings, "The new wings aren't worn.")
	TEST_ASSERT(wearer.is_holding_item(wings), "The old wings weren't swapped into a hand.")
	TEST_ASSERT(wearer.flying, "You stop flying after swapping the wings for another pair.")
	new_wings.attack_hand(wearer)
	TEST_ASSERT(!wearer.flying, "You keep flying after taking the new wings off.")

/datum/unit_test/fairy_wings/taken_off/start()
	wear_wings()
	wings.attack_hand(wearer)
	TEST_ASSERT(wearer.is_holding_item(wings), "The wings weren't taken off.")
	TEST_ASSERT(!wearer.flying, "You keep flying after taking the wings off.")

/datum/unit_test/fairy_wings/dropped/start()
	wear_wings()
	wearer.drop_item(wings)
	TEST_ASSERT_EQUAL(wings.loc, wearer.loc, "The wings weren't dropped.")
	TEST_ASSERT(!wearer.flying, "You keep flying after dropping the wings.")

// Flying by other means, like a levitation potion, doesn't depend on wings that are only held
/datum/unit_test/fairy_wings/held/start()
	wearer = allocate(/mob/living/carbon/human)
	wings = allocate(/obj/item/clothing/suit/clownpiece/flying)
	wearer.flying = 1
	wearer.put_in_active_hand(wings)
	wearer.drop_item(wings)
	TEST_ASSERT(wearer.flying, "Dropping held wings stops you from flying by other means.")
