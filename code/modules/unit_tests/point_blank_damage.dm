#define UNIT_TEST_POINT_BLANK_DAMAGE 60
#define UNIT_TEST_POINT_BLANK_MULTIPLIER 1.3

/obj/item/projectile/unit_test_point_blank
	damage = UNIT_TEST_POINT_BLANK_DAMAGE

// Records the damage and point_blank flag the gun actually hands to the projectile,
// without letting the spawned projectile fly off and hit anything after the test ends.
/obj/item/projectile/unit_test_point_blank/process()
	return

/obj/item/projectile/unit_test_point_blank/OnFired(var/proj_target = original)
	. = ..()
	var/obj/item/weapon/gun/unit_test_point_blank/G = shot_from
	if(istype(G))
		G.recorded_damage = damage
		G.recorded_point_blank = point_blank
		G.fired = TRUE

/obj/item/weapon/gun/unit_test_point_blank
	name = "point-blank test gun"
	clumsy_check = 0
	honor_check = 0
	advanced_tool_user_check = 0
	MoMMI_check = 0
	nymph_check = 0
	hulk_check = 0
	golem_check = 0
	manifested_check = 0
	fire_delay = 0
	delay_user = 0
	var/recorded_damage
	var/recorded_point_blank = FALSE
	var/fired = FALSE

/obj/item/weapon/gun/unit_test_point_blank/can_discharge()
	return TRUE

/obj/item/weapon/gun/unit_test_point_blank/process_chambered()
	if(in_chamber)
		return TRUE
	in_chamber = new /obj/item/projectile/unit_test_point_blank(src)
	return TRUE

/datum/unit_test/point_blank_damage
	abstract_type = /datum/unit_test/point_blank_damage

// A harm-intent click on an adjacent mob applies the point-blank damage bonus,
// while a shot from several tiles away keeps the base damage.
/datum/unit_test/point_blank_damage/adjacent_gets_multiplier/start()
	var/mob/living/carbon/human/shooter = allocate(/mob/living/carbon/human, get_test_turf(0, 0))
	var/mob/living/carbon/human/victim = allocate(/mob/living/carbon/human, get_test_turf(0, 1))
	var/obj/item/weapon/gun/unit_test_point_blank/gun = allocate(/obj/item/weapon/gun/unit_test_point_blank)
	shooter.put_in_hands(gun)
	shooter.a_intent = I_HURT
	gun.attack(victim, shooter)

	TEST_ASSERT(gun.fired, "The adjacent attack did not fire a shot.")
	TEST_ASSERT(gun.recorded_point_blank, "The adjacent shot did not keep the point_blank flag.")
	var/point_blank_damage = gun.recorded_damage

	var/mob/living/carbon/human/ranged_shooter = allocate(/mob/living/carbon/human, get_test_turf(0, 0))
	var/mob/living/carbon/human/ranged_target = allocate(/mob/living/carbon/human, get_test_turf(3, 0))
	var/obj/item/weapon/gun/unit_test_point_blank/ranged_gun = allocate(/obj/item/weapon/gun/unit_test_point_blank)
	ranged_shooter.put_in_hands(ranged_gun)
	ranged_gun.afterattack(ranged_target, ranged_shooter, FALSE, null)

	TEST_ASSERT(ranged_gun.fired, "The ranged shot did not fire.")
	TEST_ASSERT(!ranged_gun.recorded_point_blank, "The ranged shot was flagged as point_blank.")
	var/ranged_damage = ranged_gun.recorded_damage

	TEST_ASSERT_EQUAL(round(point_blank_damage), round(ranged_damage * UNIT_TEST_POINT_BLANK_MULTIPLIER), "Point-blank damage was [point_blank_damage], expected [ranged_damage * UNIT_TEST_POINT_BLANK_MULTIPLIER] (1.3x the ranged damage of [ranged_damage]).")

// A point-blank attempt that does not fire must not leave the bonus on the chambered projectile.
/datum/unit_test/point_blank_damage/aborted_shot_does_not_leak/start()
	var/mob/living/carbon/human/shooter = allocate(/mob/living/carbon/human, get_test_turf(0, 0))
	var/mob/living/carbon/human/victim = allocate(/mob/living/carbon/human, get_test_turf(0, 1))
	var/obj/item/weapon/gun/unit_test_point_blank/gun = allocate(/obj/item/weapon/gun/unit_test_point_blank)
	shooter.put_in_hands(gun)
	shooter.a_intent = I_HURT
	gun.jammed = TRUE
	gun.attack(victim, shooter)

	TEST_ASSERT(!gun.fired, "The jammed gun fired a shot.")
	TEST_ASSERT_NOTNULL(gun.in_chamber, "The jammed gun lost its chambered shot.")
	TEST_ASSERT(!gun.in_chamber.point_blank, "The aborted point-blank shot left the point_blank flag behind.")
	TEST_ASSERT_EQUAL(round(gun.in_chamber.damage), UNIT_TEST_POINT_BLANK_DAMAGE, "The aborted point-blank shot left its damage bonus behind: [gun.in_chamber.damage].")

#undef UNIT_TEST_POINT_BLANK_DAMAGE
#undef UNIT_TEST_POINT_BLANK_MULTIPLIER
