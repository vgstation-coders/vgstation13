// The wizard's free December spell: snow follows the caster, melts once they're gone or the spell is over, and can be upgraded.

/datum/unit_test/winter_spell
	abstract_type = /datum/unit_test/winter_spell

/datum/unit_test/winter_spell/sold_in_december/start()
	var/obj/item/weapon/spellbook/book = allocate(/obj/item/weapon/spellbook)
	TEST_ASSERT_EQUAL((/spell/aoe_turf/winter in book.utility_spells), is_smissmas_season(), "The spellbook should list the winter spell in December only.")
	TEST_ASSERT_EQUAL(book.get_spell_price(/spell/aoe_turf/winter), 0, "The winter spell isn't free.")

/datum/unit_test/winter_spell/proc/cast_at(var/spell/aoe_turf/winter/spell, var/turf/T)
	var/mob/living/carbon/human/caster = allocate(/mob/living/carbon/human, T)
	spell.range = 1
	spell.cast(list(T), caster)
	return caster

/datum/unit_test/winter_spell/follows_caster/start()
	var/turf/start_turf = get_test_turf(1, 1)
	var/turf/far_turf = get_test_turf(4, 1)
	var/mob/living/carbon/human/wizard = cast_at(new /spell/aoe_turf/winter, start_turf)
	var/datum/winter_aura/aura = get_winter_aura(wizard)

	var/obj/structure/snow/snow = locate() in start_turf
	TEST_ASSERT_NOTNULL(snow, "Casting the spell didn't cover the caster's floor in snow.")
	TEST_ASSERT_NULL(locate(/obj/structure/snow) in far_turf, "The snow reached further than the spell's range.")
	TEST_ASSERT(aura.is_covered(snow), "The snow would melt with the caster next to it.")

	wizard.forceMove(far_turf)
	TEST_ASSERT_NOTNULL(locate(/obj/structure/snow) in far_turf, "The snow didn't follow the caster.")
	TEST_ASSERT(!aura.is_covered(snow), "The snow would stay after the caster left.")

	aura.end()
	TEST_ASSERT(!aura.is_covered(locate(/obj/structure/snow) in far_turf), "The snow would stay after the spell ended.")
	wizard.forceMove(get_test_turf(4, 4))
	TEST_ASSERT_NULL(locate(/obj/structure/snow) in get_turf(wizard), "The snow still followed the caster after the spell ended.")

// Arcane golems cast with their master's own spell.
/datum/unit_test/winter_spell/casters_share_a_spell/start()
	var/spell/aoe_turf/winter/spell = new
	var/mob/living/carbon/human/wizard = cast_at(spell, get_test_turf(1, 1))
	var/obj/structure/snow/snow = locate() in get_test_turf(2, 1)
	var/mob/living/carbon/human/golem = cast_at(spell, get_test_turf(3, 1))
	var/datum/winter_aura/aura = get_winter_aura(wizard)
	TEST_ASSERT_NOTNULL(aura, "The second caster took the winter away from the first.")
	TEST_ASSERT_NOTNULL(get_winter_aura(golem), "The second caster got no winter of their own.")

	aura.end()
	TEST_ASSERT(aura.is_covered(snow), "Snow that another caster is next to would melt.")
	aura.melt(snow)
	TEST_ASSERT(!QDELETED(snow), "Snow melted although a caster came by while it was fading.")

	spell.on_removed(golem)
	TEST_ASSERT_NULL(get_winter_aura(golem), "The winter stayed with someone who lost the spell.")
	aura.melt(snow)
	TEST_ASSERT(QDELETED(snow), "The snow didn't melt after both casters' winters ended.")

/datum/unit_test/winter_spell/hidden_while_jaunting/start()
	var/mob/living/carbon/human/wizard = cast_at(new /spell/aoe_turf/winter, get_test_turf(1, 1))
	var/datum/winter_aura/aura = get_winter_aura(wizard)
	wizard.incorporeal_move = INCORPOREAL_ETHEREAL
	wizard.forceMove(get_test_turf(4, 1))
	TEST_ASSERT_NULL(locate(/obj/structure/snow) in get_turf(wizard), "The snow followed a jaunting caster.")
	wizard.forceMove(get_test_turf(1, 1))
	TEST_ASSERT(!aura.is_covered(locate(/obj/structure/snow) in get_turf(wizard)), "The snow would stay around a jaunting caster.")
	wizard.incorporeal_move = INCORPOREAL_DEACTIVATE
	wizard.forceMove(get_test_turf(4, 1))
	TEST_ASSERT_NOTNULL(locate(/obj/structure/snow) in get_turf(wizard), "The snow didn't come back after the jaunt.")

/datum/unit_test/winter_spell/upgrades/start()
	var/spell/aoe_turf/winter/spell = new
	for(var/upgrade_type in list(SP_SPEED, SP_RANGE))
		TEST_ASSERT(spell.get_upgrade_price(upgrade_type) > 0, "The [upgrade_type] upgrade is free.")
		while(spell.can_improve(upgrade_type))
			spell.apply_upgrade(upgrade_type)
	TEST_ASSERT_EQUAL(spell.range, 7, "Wrong range with every upgrade.")
	TEST_ASSERT_EQUAL(spell.duration, 60 SECONDS, "Wrong duration with every upgrade.")
	TEST_ASSERT_EQUAL(spell.charge_cooldown_max, 30 SECONDS, "Wrong cooldown with every upgrade.")
