#define TEST_STORM_BURST 20

// Every dosimeter must read the storm exactly once per burst: an unworn one from
// the ambient pulse, a worn one from its wearer's dose, and one worn by somebody
// the storm does not irradiate (a corpse) from the ambient pulse.
/datum/unit_test/radiation_storm_dosimeters/start()
	var/turf/T = run_loc_bottom_left
	TEST_ASSERT_EQUAL(T.z, map.zMainStation, "The test turf is not on the main station z-level.")
	var/datum/event/radiation_storm/storm = allocate(/datum/event/radiation_storm, FALSE)
	TEST_ASSERT(!storm.is_safe_zone(T.loc, T), "The test turf is a radstorm safe zone.")

	var/obj/item/clothing/accessory/rad_patch/floor_patch = allocate(/obj/item/clothing/accessory/rad_patch, T)
	var/obj/item/clothing/accessory/rad_patch/living_patch = allocate(/obj/item/clothing/accessory/rad_patch, T)
	var/obj/item/clothing/accessory/rad_patch/dead_patch = allocate(/obj/item/clothing/accessory/rad_patch, T)
	var/mob/living/carbon/human/living_wearer = allocate(/mob/living/carbon/human, T)
	var/mob/living/carbon/human/dead_wearer = allocate(/mob/living/carbon/human, T)
	living_patch.register_wearer(living_wearer)
	dead_patch.register_wearer(dead_wearer)
	dead_wearer.stat = DEAD

	// What the storm itself does each burst: it irradiates the living, then pulses the patches.
	for (var/mob/living/carbon/human/H in list(living_wearer, dead_wearer))
		if (H.stat != DEAD)
			H.apply_radiation(TEST_STORM_BURST, RAD_EXTERNAL)
	storm.irradiate_patches(TEST_STORM_BURST)

	TEST_ASSERT_EQUAL(floor_patch.rad_absorbed, TEST_STORM_BURST, "An unworn dosimeter did not read the burst exactly once.")
	TEST_ASSERT_EQUAL(living_patch.rad_absorbed, TEST_STORM_BURST, "A dosimeter worn by a living mob did not read the burst exactly once.")
	TEST_ASSERT_EQUAL(dead_patch.rad_absorbed, TEST_STORM_BURST, "A dosimeter worn by a corpse did not read the burst exactly once.")

// Destroying a worn patch must drop its handler on the wearer, not rely on the
// accessory being removed from its clothing first.
/datum/unit_test/rad_patch_destroy_unregisters_wearer/start()
	var/mob/living/carbon/human/wearer = EASY_ALLOCATE()
	var/obj/item/clothing/accessory/rad_patch/patch = EASY_ALLOCATE()
	patch.register_wearer(wearer)
	TEST_ASSERT_EQUAL(patch.registered_on, wearer, "register_wearer() did not register the dosimeter on the wearer.")

	qdel(patch)
	TEST_ASSERT_EQUAL(wearer.registered_events?[/event/irradiate], null, "Destroying a worn dosimeter left its irradiate handler on the wearer.")

// A dosimeter must be registered only while the clothing it is clipped to is
// worn: equipping the jumpsuit registers it on the wearer, taking the jumpsuit
// off drops the handler.
/datum/unit_test/rad_patch_clothing_hooks/start()
	var/mob/living/carbon/human/wearer = EASY_ALLOCATE()
	var/obj/item/clothing/under/color/grey/jumpsuit = EASY_ALLOCATE()
	var/obj/item/clothing/accessory/rad_patch/patch = EASY_ALLOCATE()
	jumpsuit.attach_accessory(patch)
	TEST_ASSERT_EQUAL(patch.registered_on, null, "A dosimeter clipped to unworn clothing is registered on somebody.")

	wearer.equip_to_slot_if_possible(jumpsuit, slot_w_uniform)
	TEST_ASSERT_EQUAL(wearer.w_uniform, jumpsuit, "The jumpsuit could not be equipped.")
	TEST_ASSERT_EQUAL(patch.registered_on, wearer, "Equipping the jumpsuit did not register its dosimeter on the wearer.")
	TEST_ASSERT_EQUAL(wearer.registered_events?[/event/irradiate]?.len, 1, "Equipping the jumpsuit did not give the wearer exactly one irradiate handler.")

	wearer.u_equip(jumpsuit)
	TEST_ASSERT_EQUAL(wearer.w_uniform, null, "The jumpsuit could not be taken off.")
	TEST_ASSERT_EQUAL(patch.registered_on, null, "Taking the jumpsuit off left its dosimeter registered.")
	TEST_ASSERT_EQUAL(wearer.registered_events?[/event/irradiate], null, "Taking the jumpsuit off left the dosimeter's irradiate handler on the wearer.")

// Destroying a patch leaves it in its clothing's accessory list, so wearing that
// clothing must not register the deleted patch on the wearer again.
/datum/unit_test/rad_patch_deleted_patch_stays_unregistered/start()
	var/mob/living/carbon/human/wearer = EASY_ALLOCATE()
	var/obj/item/clothing/under/color/grey/jumpsuit = EASY_ALLOCATE()
	var/obj/item/clothing/accessory/rad_patch/patch = EASY_ALLOCATE()
	jumpsuit.attach_accessory(patch)

	wearer.equip_to_slot_if_possible(jumpsuit, slot_w_uniform)
	TEST_ASSERT_EQUAL(patch.registered_on, wearer, "Equipping the jumpsuit did not register its dosimeter on the wearer.")

	qdel(patch)
	TEST_ASSERT_EQUAL(wearer.registered_events?[/event/irradiate], null, "Destroying a worn dosimeter left its irradiate handler on the wearer.")

	wearer.u_equip(jumpsuit)
	wearer.equip_to_slot_if_possible(jumpsuit, slot_w_uniform)
	TEST_ASSERT_EQUAL(wearer.registered_events?[/event/irradiate], null, "Wearing the clothing again registered the deleted dosimeter on the wearer.")

#undef TEST_STORM_BURST
