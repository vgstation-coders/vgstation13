// Transformations keep the spells that belong to the player rather than to the
// body, but never copy a spell that the player's roles hand back themselves
// after the mind transfer.

/datum/unit_test/transform_spells/start()

/datum/unit_test/transform_spells/proc/make_player(turf/location)
	var/mob/living/carbon/human/player = new(location)
	player.mind = new /datum/mind("transform_spells_unit_test")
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
	assert_eq(count_spells(result, /spell/aoe_turf/conjure/forcewall/mime), 1)
	qdel(result)

/datum/unit_test/transform_spells/lose_in_transfer_spell_is_dropped/start()
	var/turf/centre = locate(100, 100, 1)
	var/mob/living/carbon/human/player = make_player(centre)
	player.add_spell(new /spell/targeted/fist)
	assert_eq(count_spells(player, /spell/targeted/fist), 1)

	var/mob/living/carbon/human/result = player.Humanize("Human")
	assert_eq(count_spells(result, /spell/targeted/fist), 0)
	qdel(result)

/datum/unit_test/transform_spells/wizard_spell_is_not_duplicated/start()
	var/turf/centre = locate(100, 100, 1)
	var/mob/living/carbon/human/player = make_player(centre)
	new /datum/role/wizard(player.mind)
	player.add_spell(new /spell/aoe_turf/conjure/forcewall/mime, iswizard = TRUE)

	var/mob/living/carbon/human/result = player.Humanize("Human")
	assert_eq(count_spells(result, /spell/aoe_turf/conjure/forcewall/mime), 1)
	qdel(result)

/datum/unit_test/transform_spells/vampire_power_spell_is_not_duplicated/start()
	var/turf/centre = locate(100, 100, 1)
	var/mob/living/carbon/human/player = make_player(centre)
	var/datum/role/vampire/vampire = new(player.mind)
	vampire.blood_total = STARTING_BLOOD
	var/datum/power/vampire/rejuvenate/power = new
	power.add_power(vampire)
	assert_eq(count_spells(player, /spell/rejuvenate), 1)

	var/mob/living/carbon/human/result = player.Humanize("Human")
	assert_eq(count_spells(result, /spell/rejuvenate), 1)
	qdel(result)

/datum/unit_test/transform_spells/changeling_power_spell_is_not_duplicated/start()
	var/turf/centre = locate(100, 100, 1)
	var/mob/living/carbon/human/player = make_player(centre)
	var/datum/role/changeling/changeling = new(player.mind)
	changeling.OnPostSetup()
	assert_eq(count_spells(player, /spell/changeling/absorbdna), 1)

	var/mob/living/carbon/human/result = player.Humanize("Human")
	assert_eq(count_spells(result, /spell/changeling/absorbdna), 1)
	assert_eq(count_spells(result, /spell/changeling/evolve), 1)
	qdel(result)

/datum/unit_test/transform_spells/job_spell_survives_monkeyize/start()
	var/turf/centre = locate(100, 100, 1)
	var/mob/living/carbon/human/player = make_player(centre)
	player.add_spell(new /spell/aoe_turf/conjure/forcewall/mime)

	var/mob/living/carbon/monkey/result = player.monkeyize()
	assert_eq(count_spells(result, /spell/aoe_turf/conjure/forcewall/mime), 1)
	qdel(result)

/datum/unit_test/transform_spells/vampire_power_spell_is_not_duplicated_by_monkeyize/start()
	var/turf/centre = locate(100, 100, 1)
	var/mob/living/carbon/human/player = make_player(centre)
	var/datum/role/vampire/vampire = new(player.mind)
	vampire.blood_total = STARTING_BLOOD
	var/datum/power/vampire/rejuvenate/power = new
	power.add_power(vampire)

	var/mob/living/carbon/monkey/result = player.monkeyize()
	assert_eq(count_spells(result, /spell/rejuvenate), 1)
	qdel(result)
