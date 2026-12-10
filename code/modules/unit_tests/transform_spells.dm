// Transformations keep the spells that belong to the player rather than to the
// body, but never copy a spell that the player's roles hand back themselves
// after the mind transfer.

/datum/unit_test/transform_spells
	abstract_type = /datum/unit_test/transform_spells

/datum/unit_test/transform_spells/proc/make_player(turf/location)
	var/mob/living/carbon/human/player = allocate(/mob/living/carbon/human, location)
	player.mind = new /datum/mind("transform_spells_unit_test") // Not allocate()d: minds must never be deleted
	player.mind.current = player
	return player

/datum/unit_test/transform_spells/proc/count_spells(mob/living/holder, spell_type)
	var/count = 0
	for(var/spell/S in holder.spell_list)
		if(S.type == spell_type)
			count++
	return count

/datum/unit_test/transform_spells/job_spell_survives_humanize/start()
	var/turf/centre = locate(100, 100, 1)
	var/mob/living/carbon/human/player = make_player(centre)
	player.add_spell(new /spell/aoe_turf/conjure/forcewall/mime)

	var/mob/living/carbon/human/result = player.Humanize("Human")
	allocated += result // Made by the transformation
	TEST_ASSERT_EQUAL(count_spells(result, /spell/aoe_turf/conjure/forcewall/mime), 1, "Wrong number of /spell/aoe_turf/conjure/forcewall/mime spells on the new body.")

/datum/unit_test/transform_spells/lose_in_transfer_spell_is_dropped/start()
	var/turf/centre = locate(100, 100, 1)
	var/mob/living/carbon/human/player = make_player(centre)
	player.add_spell(new /spell/targeted/fist)
	TEST_ASSERT_EQUAL(count_spells(player, /spell/targeted/fist), 1, "Wrong number of /spell/targeted/fist spells on the player before the transformation.")

	var/mob/living/carbon/human/result = player.Humanize("Human")
	allocated += result // Made by the transformation
	TEST_ASSERT_EQUAL(count_spells(result, /spell/targeted/fist), 0, "Wrong number of /spell/targeted/fist spells on the new body.")

/datum/unit_test/transform_spells/wizard_spell_is_not_duplicated/start()
	var/turf/centre = locate(100, 100, 1)
	var/mob/living/carbon/human/player = make_player(centre)
	new /datum/role/wizard(player.mind)
	player.add_spell(new /spell/aoe_turf/conjure/forcewall/mime, iswizard = TRUE)

	var/mob/living/carbon/human/result = player.Humanize("Human")
	allocated += result // Made by the transformation
	TEST_ASSERT_EQUAL(count_spells(result, /spell/aoe_turf/conjure/forcewall/mime), 1, "Wrong number of /spell/aoe_turf/conjure/forcewall/mime spells on the new body.")

/datum/unit_test/transform_spells/vampire_power_spell_is_not_duplicated/start()
	var/turf/centre = locate(100, 100, 1)
	var/mob/living/carbon/human/player = make_player(centre)
	var/datum/role/vampire/vampire = new(player.mind)
	vampire.blood_total = STARTING_BLOOD
	var/datum/power/vampire/rejuvenate/power = new
	power.add_power(vampire)
	TEST_ASSERT_EQUAL(count_spells(player, /spell/rejuvenate), 1, "Wrong number of /spell/rejuvenate spells on the player before the transformation.")

	var/mob/living/carbon/human/result = player.Humanize("Human")
	allocated += result // Made by the transformation
	TEST_ASSERT_EQUAL(count_spells(result, /spell/rejuvenate), 1, "Wrong number of /spell/rejuvenate spells on the new body.")

/datum/unit_test/transform_spells/changeling_power_spell_is_not_duplicated/start()
	var/turf/centre = locate(100, 100, 1)
	var/mob/living/carbon/human/player = make_player(centre)
	var/datum/role/changeling/changeling = new(player.mind)
	changeling.OnPostSetup()
	TEST_ASSERT_EQUAL(count_spells(player, /spell/changeling/absorbdna), 1, "Wrong number of /spell/changeling/absorbdna spells on the player before the transformation.")

	var/mob/living/carbon/human/result = player.Humanize("Human")
	allocated += result // Made by the transformation
	TEST_ASSERT_EQUAL(count_spells(result, /spell/changeling/absorbdna), 1, "Wrong number of /spell/changeling/absorbdna spells on the new body.")
	TEST_ASSERT_EQUAL(count_spells(result, /spell/changeling/evolve), 1, "Wrong number of /spell/changeling/evolve spells on the new body.")

/datum/unit_test/transform_spells/job_spell_survives_monkeyize/start()
	var/turf/centre = locate(100, 100, 1)
	var/mob/living/carbon/human/player = make_player(centre)
	player.add_spell(new /spell/aoe_turf/conjure/forcewall/mime)

	var/mob/living/carbon/monkey/result = player.monkeyize()
	allocated += result // Made by the transformation
	TEST_ASSERT_EQUAL(count_spells(result, /spell/aoe_turf/conjure/forcewall/mime), 1, "Wrong number of /spell/aoe_turf/conjure/forcewall/mime spells on the new body.")

/datum/unit_test/transform_spells/vampire_power_spell_is_not_duplicated_by_monkeyize/start()
	var/turf/centre = locate(100, 100, 1)
	var/mob/living/carbon/human/player = make_player(centre)
	var/datum/role/vampire/vampire = new(player.mind)
	vampire.blood_total = STARTING_BLOOD
	var/datum/power/vampire/rejuvenate/power = new
	power.add_power(vampire)

	var/mob/living/carbon/monkey/result = player.monkeyize()
	allocated += result // Made by the transformation
	TEST_ASSERT_EQUAL(count_spells(result, /spell/rejuvenate), 1, "Wrong number of /spell/rejuvenate spells on the new body.")

// The way back from a monkey is the Monkey gene's own deactivate(), which builds a
// brand new human and copies neither languages nor spells (west3436 review of #39718,
// point 1; #27582 all over again).
/datum/unit_test/transform_spells/languages_and_spells_survive_monkey_gene_deactivate/start()
	var/turf/centre = locate(100, 100, 1)
	var/mob/living/carbon/human/player = make_player(centre)
	player.add_language(LANGUAGE_GUTTER)
	player.add_language(LANGUAGE_TRADEBAND)
	player.add_spell(new /spell/aoe_turf/conjure/forcewall/mime)

	var/mob/living/carbon/monkey/monkey = player.monkeyize()
	allocated += monkey // Made by the transformation
	var/datum/mind/player_mind = monkey.mind
	var/obj/machinery/dna_scannernew/scanner = allocate(/obj/machinery/dna_scannernew, centre)
	var/datum/dna/gene/monkey/gene = allocate(/datum/dna/gene/monkey)
	gene.deactivate(monkey, scanner)

	var/mob/living/carbon/human/result = player_mind.current
	allocated += result // Made by the gene
	TEST_ASSERT(istype(result, /mob/living/carbon/human), "the Monkey gene did not turn the monkey back into a human")
	TEST_ASSERT(all_languages[LANGUAGE_GUTTER] in result.languages, "the player lost Gutter on the way back from being a monkey")
	TEST_ASSERT(all_languages[LANGUAGE_TRADEBAND] in result.languages, "the player lost Tradeband on the way back from being a monkey")
	TEST_ASSERT_EQUAL(count_spells(result, /spell/aoe_turf/conjure/forcewall/mime), 1, "Wrong number of /spell/aoe_turf/conjure/forcewall/mime spells on the new body.")

// Spells from a grant_spell gene belong to the body's DNA, not to the player. Copying
// them with transfer_player_spells() duplicates them once the cloned DNA activates the
// gene on the new body (west3436 review of #39718, point 2).
/datum/unit_test/transform_spells/gene_spell_is_not_copied_by_monkeyize/start()
	var/turf/centre = locate(100, 100, 1)
	var/mob/living/carbon/human/player = make_player(centre)
	player.dna.SetSEState(IMMOLATEBLOCK, TRUE)
	domutcheck(player, null, MUTCHK_FORCED)
	TEST_ASSERT_EQUAL(count_spells(player, /spell/targeted/immolate), 1, "Wrong number of /spell/targeted/immolate spells on the player before the transformation.")

	var/mob/living/carbon/monkey/result = player.monkeyize()
	allocated += result // Made by the transformation
	// monkey/life.dm:15 runs this domutcheck on the first Life() tick.
	domutcheck(result, null, MUTCHK_FORCED)
	TEST_ASSERT_EQUAL(count_spells(result, /spell/targeted/immolate), 1, "Wrong number of /spell/targeted/immolate spells on the new body.")

// A gene's spell must exist only while that gene is on. Humanize() gives the new body
// an unprepared DNA, so no gene is active and the new body must have no gene spells.
/datum/unit_test/transform_spells/gene_spell_does_not_outlive_its_gene_after_humanize/start()
	var/turf/centre = locate(100, 100, 1)
	var/mob/living/carbon/human/player = make_player(centre)
	player.dna.SetSEState(IMMOLATEBLOCK, TRUE)
	domutcheck(player, null, MUTCHK_FORCED)
	TEST_ASSERT_EQUAL(count_spells(player, /spell/targeted/immolate), 1, "Wrong number of /spell/targeted/immolate spells on the player before the transformation.")

	var/mob/living/carbon/human/result = player.Humanize("Human")
	allocated += result // Made by the transformation
	domutcheck(result, null, MUTCHK_FORCED)
	TEST_ASSERT(!result.dna.GetSEState(IMMOLATEBLOCK), "the new body inherited an active immolate gene")
	TEST_ASSERT_EQUAL(count_spells(result, /spell/targeted/immolate), 0, "Wrong number of /spell/targeted/immolate spells on the new body.")

// A bolt of change on a non-human body must not hand its innate spells to the new human.
// Only humans and monkeys carry player spells; a drone's resin, acid and evolve stay behind.
/datum/unit_test/transform_spells/nonhuman_innate_spells_stay_behind/start()
	var/turf/centre = locate(100, 100, 1)
	var/mob/living/carbon/alien/humanoid/drone/drone = allocate(/mob/living/carbon/alien/humanoid/drone, centre)
	TEST_ASSERT(drone.spell_list.len, "the drone has no innate spells, so this test proves nothing") // the drone adds resin, acid and evolve in New()
	var/list/drone_spells = list()
	for(var/spell/S in drone.spell_list)
		drone_spells += S.type

	var/mob/living/carbon/human/result = drone.Humanize("Human")
	allocated += result // Made by the transformation
	for(var/spell_type in drone_spells)
		if(count_spells(result, spell_type))
			TEST_FAIL("The drone's innate [spell_type] followed the player into the new human body.")

// The monkey body grants itself the Monkey language in New(); that one belongs to the
// body and must not follow the player back out through the gene (west3436 final review).
/datum/unit_test/transform_spells/monkey_language_does_not_follow_back/start()
	var/turf/centre = locate(100, 100, 1)
	var/mob/living/carbon/human/player = make_player(centre)
	player.add_language(LANGUAGE_GUTTER)
	TEST_ASSERT(!(all_languages[LANGUAGE_MONKEY] in player.languages), "the player already speaks Monkey, so this test proves nothing")

	var/mob/living/carbon/monkey/monkey = player.monkeyize()
	allocated += monkey // Made by the transformation
	TEST_ASSERT(all_languages[LANGUAGE_MONKEY] in monkey.languages, "the monkey body does not speak Monkey, so this test proves nothing")
	var/datum/mind/player_mind = monkey.mind

	var/obj/machinery/dna_scannernew/scanner = allocate(/obj/machinery/dna_scannernew, centre)
	var/datum/dna/gene/monkey/gene = allocate(/datum/dna/gene/monkey)
	gene.deactivate(monkey, scanner)

	var/mob/living/carbon/human/result = player_mind.current
	allocated += result // Made by the gene
	TEST_ASSERT(!(all_languages[LANGUAGE_MONKEY] in result.languages), "the monkey body's Monkey language followed the player back into a human body")
	TEST_ASSERT(all_languages[LANGUAGE_GUTTER] in result.languages, "the player lost Gutter on the way back from being a monkey")

