// Tests masks/hardsuits not properly hiding gender

// To hide the gender the carbon has to be covering his body AND his face

/datum/unit_test/examine
	abstract_type = /datum/unit_test/examine

/datum/unit_test/examine/hidden_identity/start()
	var/mob/living/carbon/human/test_subject = allocate(/mob/living/carbon/human)
	var/name = "Barack Obama"
	test_subject.real_name = name
	test_subject.name = name
	test_subject.gender = MALE

	test_subject.equip_to_appropriate_slot(allocate(/obj/item/clothing/mask/balaclava), TRUE)
	TEST_ASSERT_EQUAL(test_subject.name, "Unknown", "A balaclava did not hide the wearer's name.")
	// naked body or simple jumpsuit is not enough to hide your gender
	if(!check_pronoun(test_subject.get_examine_text(test_subject), "He"))
		return

	test_subject.equip_to_appropriate_slot(allocate(/obj/item/clothing/suit/space/rig/medical), TRUE)
	TEST_ASSERT_EQUAL(test_subject.name, "Unknown", "A hardsuit over a balaclava revealed the wearer's name.")
	if(!check_pronoun(test_subject.get_examine_text(test_subject), "They"))
		return

	test_subject.drop_from_inventory(test_subject.wear_mask)
	TEST_ASSERT_EQUAL(test_subject.name, "Barack Obama", "Taking off the balaclava did not reveal the wearer's name.")
	if(!check_pronoun(test_subject.get_examine_text(test_subject), "He"))
		return

	test_subject.equip_to_slot(allocate(/obj/item/clothing/mask/cigarette), slot_wear_mask)
	TEST_ASSERT_EQUAL(test_subject.name, "Barack Obama", "A cigarette hid the wearer's name.")
	check_pronoun(test_subject.get_examine_text(test_subject), "He")

// Every line describing the mob, between the name line and the closing line, must start with the expected pronoun.
// Returns FALSE (after failing the test) if one does not.
/datum/unit_test/examine/hidden_identity/proc/check_pronoun(examine_text, expected_pronoun)
	var/list/lines = splittext(examine_text, "\n")
	// Skips the markup the line starts with, and captures the first word
	var/regex/first_word = regex(@"^(?:<[^>]*>)*(\w+)")
	var/checked = 0
	for(var/i in 3 to length(lines) - 1)
		if(!first_word.Find(lines[i]))
			continue
		checked++
		var/pronoun = first_word.group[1]
		if(pronoun != expected_pronoun)
			TEST_FAIL("Expected the examine text to call the mob \"[expected_pronoun]\", but line [i] starts with \"[pronoun]\": [lines[i]]")
			return FALSE
	if(!checked)
		TEST_FAIL("The examine text had no line describing the mob to check the pronoun of: [examine_text]")
		return FALSE
	return TRUE
