#define TEST_STORM_BURST 20

// Every dosimeter must read the storm exactly once per burst: an unworn one from
// the ambient pulse, a worn one from its wearer's dose, and one worn by somebody
// the storm does not irradiate (a corpse) from the ambient pulse.
/datum/unit_test/radiation_storm_dosimeters/start()
	var/turf/T = run_loc_bottom_left
	if (T.z != map.zMainStation)
		fail("the test turf is not on the main station z-level")
		return
	var/datum/event/radiation_storm/storm = new /datum/event/radiation_storm(FALSE)
	if (storm.is_safe_zone(T.loc, T))
		fail("the test turf is a radstorm safe zone")
		qdel(storm)
		return

	var/obj/item/clothing/accessory/rad_patch/floor_patch = new(T)
	var/obj/item/clothing/accessory/rad_patch/living_patch = new(T)
	var/obj/item/clothing/accessory/rad_patch/dead_patch = new(T)
	var/mob/living/carbon/human/living_wearer = new(T)
	var/mob/living/carbon/human/dead_wearer = new(T)
	living_patch.register_wearer(living_wearer)
	dead_patch.register_wearer(dead_wearer)
	dead_wearer.stat = DEAD

	// What the storm itself does each burst: it irradiates the living, then pulses the patches.
	for (var/mob/living/carbon/human/H in list(living_wearer, dead_wearer))
		if (H.stat != DEAD)
			H.apply_radiation(TEST_STORM_BURST, RAD_EXTERNAL)
	storm.irradiate_patches(TEST_STORM_BURST)

	assert_eq(floor_patch.rad_absorbed, TEST_STORM_BURST)
	assert_eq(living_patch.rad_absorbed, TEST_STORM_BURST)
	assert_eq(dead_patch.rad_absorbed, TEST_STORM_BURST)

	qdel(floor_patch)
	qdel(living_patch)
	qdel(dead_patch)
	qdel(living_wearer)
	qdel(dead_wearer)
	qdel(storm)

// Destroying a worn patch must drop its handler on the wearer, not rely on the
// accessory being removed from its clothing first.
/datum/unit_test/rad_patch_destroy_unregisters_wearer/start()
	var/mob/living/carbon/human/wearer = new(run_loc_bottom_left)
	var/obj/item/clothing/accessory/rad_patch/patch = new(run_loc_bottom_left)
	patch.register_wearer(wearer)
	assert_eq(patch.registered_on, wearer)

	qdel(patch)
	assert_eq(wearer.registered_events?[/event/irradiate], null)

	qdel(wearer)

// A dosimeter must be registered only while the clothing it is clipped to is
// worn: equipping the jumpsuit registers it on the wearer, taking the jumpsuit
// off drops the handler.
/datum/unit_test/rad_patch_clothing_hooks/start()
	var/mob/living/carbon/human/wearer = new(run_loc_bottom_left)
	var/obj/item/clothing/under/color/grey/jumpsuit = new(run_loc_bottom_left)
	var/obj/item/clothing/accessory/rad_patch/patch = new(run_loc_bottom_left)
	jumpsuit.attach_accessory(patch)
	assert_eq(patch.registered_on, null)

	wearer.equip_to_slot_if_possible(jumpsuit, slot_w_uniform)
	assert_eq(wearer.w_uniform, jumpsuit)
	assert_eq(patch.registered_on, wearer)
	assert_eq(wearer.registered_events?[/event/irradiate]?.len, 1)

	wearer.u_equip(jumpsuit)
	assert_eq(wearer.w_uniform, null)
	assert_eq(patch.registered_on, null)
	assert_eq(wearer.registered_events?[/event/irradiate], null)

	qdel(patch)
	qdel(jumpsuit)
	qdel(wearer)

// Destroying a patch leaves it in its clothing's accessory list, so wearing that
// clothing must not register the deleted patch on the wearer again.
/datum/unit_test/rad_patch_deleted_patch_stays_unregistered/start()
	var/mob/living/carbon/human/wearer = new(run_loc_bottom_left)
	var/obj/item/clothing/under/color/grey/jumpsuit = new(run_loc_bottom_left)
	var/obj/item/clothing/accessory/rad_patch/patch = new(run_loc_bottom_left)
	jumpsuit.attach_accessory(patch)

	wearer.equip_to_slot_if_possible(jumpsuit, slot_w_uniform)
	assert_eq(patch.registered_on, wearer)

	qdel(patch)
	assert_eq(wearer.registered_events?[/event/irradiate], null)

	wearer.u_equip(jumpsuit)
	wearer.equip_to_slot_if_possible(jumpsuit, slot_w_uniform)
	assert_eq(wearer.registered_events?[/event/irradiate], null)

	qdel(jumpsuit)
	qdel(wearer)

#undef TEST_STORM_BURST
