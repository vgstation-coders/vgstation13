//Costs more than an empty civilian or departmental suit holds (30), but fits with an expander (55).
#define RIG_MODULE_COST_TEST_HEAVY 40

/obj/item/rig_module/rig_test
	capacity_cost = RIG_MODULE_COST_MINOR
	var/uninstalled_calls = 0
	var/on_unequip_calls = 0

/obj/item/rig_module/rig_test/uninstalled(var/obj/item/clothing/suit/space/rig/former, var/mob/user)
	uninstalled_calls++

/obj/item/rig_module/rig_test/on_unequip()
	on_unequip_calls++

/obj/item/rig_module/rig_test/incompatible
	incompatible_modules = list(/obj/item/rig_module/rig_test)

/obj/item/rig_module/rig_test/heavy
	capacity_cost = RIG_MODULE_COST_TEST_HEAVY

/datum/unit_test/rig_modules
	abstract_type = /datum/unit_test/rig_modules

/datum/unit_test/rig_modules/proc/small_module_types()
	return list(/obj/item/rig_module/health_readout, /obj/item/rig_module/tank_refiller, /obj/item/rig_module/plasma_proof, /obj/item/rig_module/emp_shield)

/datum/unit_test/rig_modules/proc/legacy_module_types(var/rad_type = /obj/item/rig_module/rad_shield/adv)
	return small_module_types() + list(/obj/item/rig_module/speed_boost, rad_type)

/datum/unit_test/rig_modules/proc/install_all(var/obj/item/clothing/suit/space/rig/suit, var/list/module_types)
	for(var/module_type in module_types)
		var/obj/item/rig_module/module = allocate(module_type)
		if(!suit.install_module(module, null))
			TEST_FAIL("[suit.type] refused [module_type]: [suit.install_refusal(module)]")
			return FALSE
	return TRUE

/datum/unit_test/rig_modules/over_capacity_installs_are_refused/start()
	var/obj/item/clothing/suit/space/rig/suit = allocate(/obj/item/clothing/suit/space/rig)
	var/obj/item/rig_module/heavy = allocate(/obj/item/rig_module/rig_test/heavy)
	TEST_ASSERT_EQUAL(suit.install_module(heavy, null), FALSE, "A plain suit installed a module that costs more than its whole capacity.")
	TEST_ASSERT_NULL(heavy.rig, "A refused module points at the suit that refused it.")

	TEST_ASSERT(install_all(suit, small_module_types()), "The small modules do not fit a plain suit.")
	var/used = suit.get_capacity_used()
	var/obj/item/rig_module/overdrive = allocate(/obj/item/rig_module/speed_boost/overdrive)
	TEST_ASSERT(overdrive.capacity_cost > suit.capacity_max - used, "The overdrive fits in the room left, so this no longer tests a partly full suit.")
	TEST_ASSERT(findtext(suit.install_refusal(overdrive), "no room left"), "The refusal does not say there is no room left.")
	TEST_ASSERT_EQUAL(suit.install_module(overdrive, null), FALSE, "A suit installed a module that costs more than the room it has left.")
	TEST_ASSERT_EQUAL(suit.get_capacity_used(), used, "A refused install changed the suit's used capacity.")

/datum/unit_test/rig_modules/duplicate_and_foreign_installs_are_refused/start()
	var/obj/item/clothing/suit/space/rig/suit = allocate(/obj/item/clothing/suit/space/rig)
	var/obj/item/clothing/suit/space/rig/other_suit = allocate(/obj/item/clothing/suit/space/rig)
	var/obj/item/rig_module/rig_test/first = allocate(/obj/item/rig_module/rig_test)
	var/obj/item/rig_module/rig_test/second = allocate(/obj/item/rig_module/rig_test)

	TEST_ASSERT_EQUAL(suit.install_module(first, null), TRUE, "An empty suit refused a test module.")
	TEST_ASSERT_EQUAL(suit.install_module(second, null), FALSE, "A suit installed a second module of a type it already has.")
	second.allows_duplicate_install = TRUE
	TEST_ASSERT_EQUAL(suit.install_module(second, null), TRUE, "A suit refused a duplicate-allowing module of a type it already has.")
	TEST_ASSERT_EQUAL(other_suit.install_module(first, null, TRUE), FALSE, "A module installed in one suit was installed in another.")
	TEST_ASSERT_EQUAL(first.rig, suit, "A failed install in another suit changed the module's suit.")

/datum/unit_test/rig_modules/incompatible_modules_are_refused_both_ways/start()
	var/list/pairs = list(
		list(/obj/item/rig_module/rig_test, /obj/item/rig_module/rig_test/incompatible),
		list(/obj/item/rig_module/rad_shield, /obj/item/rig_module/rad_shield/adv),
		list(/obj/item/rig_module/speed_boost, /obj/item/rig_module/speed_boost/overdrive)
	)
	for(var/list/pair in pairs)
		for(var/reversed in 0 to 1)
			var/first_type = pair[reversed ? 2 : 1]
			var/second_type = pair[reversed ? 1 : 2]
			var/obj/item/clothing/suit/space/rig/suit = allocate(/obj/item/clothing/suit/space/rig)
			TEST_ASSERT(install_all(suit, list(first_type)), "An empty suit refused [first_type].")
			TEST_ASSERT_EQUAL(suit.install_module(allocate(second_type), null), FALSE, "A suit with [first_type] installed [second_type] too.")

/datum/unit_test/rig_modules/uninstalling_and_destroying_clean_up_the_module/start()
	var/obj/item/clothing/suit/space/rig/suit = allocate(/obj/item/clothing/suit/space/rig)
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human)
	var/obj/item/rig_module/rig_test/held = allocate(/obj/item/rig_module/rig_test)
	var/obj/item/rig_module/rig_test/doomed = allocate(/obj/item/rig_module/rig_test)
	doomed.allows_duplicate_install = TRUE

	TEST_ASSERT(user.put_in_hands(held), "A human could not pick up a test module.")
	TEST_ASSERT_EQUAL(suit.install_module(held, null, TRUE), TRUE, "A suit did not install a held module.")
	TEST_ASSERT(!(held in user.held_items), "Installing a held module left it in the holder's held items.")
	TEST_ASSERT_EQUAL(suit.uninstall_module(held, null), TRUE, "An installed module could not be uninstalled.")
	TEST_ASSERT_NULL(held.rig, "An uninstalled module still points at its former suit.")
	TEST_ASSERT_EQUAL(held.uninstalled_calls, 1, "Uninstalling a module did not call uninstalled() once.")
	TEST_ASSERT_EQUAL(suit.get_capacity_used(), 0, "A suit with no modules still reports used capacity.")

	TEST_ASSERT_EQUAL(suit.install_module(doomed, null), TRUE, "A suit refused a test module.")
	qdel(doomed)
	TEST_ASSERT_EQUAL(suit.modules.len, 0, "A destroyed module is still in its suit's module list.")
	TEST_ASSERT_EQUAL(doomed.uninstalled_calls, 1, "Destroying an installed module did not call uninstalled() once.")

/datum/unit_test/rig_modules/destroying_a_worn_suit_uninstalls_its_modules/start()
	var/obj/item/clothing/suit/space/rig/suit = allocate(/obj/item/clothing/suit/space/rig)
	var/obj/item/rig_module/rig_test/module = allocate(/obj/item/rig_module/rig_test)
	TEST_ASSERT_EQUAL(suit.install_module(module, null), TRUE, "An empty suit refused a test module.")
	suit.wearer = allocate(/mob/living/carbon/human)
	qdel(suit)

	TEST_ASSERT(!(suit in processing_objects), "A destroyed suit is still in processing_objects.")
	TEST_ASSERT_EQUAL(module.uninstalled_calls, 1, "Destroying a suit did not uninstall its module.")
	TEST_ASSERT_EQUAL(module.on_unequip_calls, 1, "Destroying a worn suit did not call on_unequip() on its module.")
	TEST_ASSERT_NOTNULL(module.gcDestroyed, "A destroyed suit left its module undeleted.")

/datum/unit_test/rig_modules/every_suit_fits_its_loadout_and_the_buildable_set/start()
	var/total = 0
	for(var/module_type in legacy_module_types())
		var/obj/item/rig_module/module = module_type
		total += initial(module.capacity_cost)
	TEST_ASSERT_EQUAL(total, RIG_MODULE_COST_BUILDABLE_SET, "The buildable modules no longer add up to RIG_MODULE_COST_BUILDABLE_SET.")

	for(var/suit_type in subtypesof(/obj/item/clothing/suit/space/rig))
		var/obj/item/clothing/suit/space/rig/suit = allocate(suit_type)
		if(suit.get_capacity_used() > suit.capacity_max)
			TEST_FAIL("[suit_type] spawns with modules costing [suit.get_capacity_used()], over its capacity of [suit.capacity_max].")
		qdel(suit)
		for(var/rad_type in list(/obj/item/rig_module/rad_shield, /obj/item/rig_module/rad_shield/adv))
			suit = allocate(suit_type)
			//Preset modules would collide with the set.
			for(var/obj/item/rig_module/preset in suit.modules.Copy())
				suit.uninstall_module(preset, null, TRUE)
			for(var/module_type in legacy_module_types(rad_type))
				//The sealant is legitimately refused on a suit that spawns plasma sealed.
				if(module_type == /obj/item/rig_module/plasma_proof && (suit.clothing_flags & PLASMAGUARD))
					continue
				var/obj/item/rig_module/module = allocate(module_type)
				if(!suit.install_module(module, null))
					TEST_FAIL("[suit_type] refused [module_type] of the buildable set with [rad_type]: [suit.install_refusal(module)]")
			qdel(suit)

/datum/unit_test/rig_modules/overdrive_removes_slowdown_draws_power_and_cleans_up/start()
	var/obj/item/clothing/suit/space/rig/suit = allocate(/obj/item/clothing/suit/space/rig)
	var/obj/item/rig_module/speed_boost/overdrive/overdrive = allocate(/obj/item/rig_module/speed_boost/overdrive)
	var/base_slowdown = suit.slowdown
	suit.wearer = allocate(/mob/living/carbon/human)
	suit.cell.charge = 1000
	TEST_ASSERT_EQUAL(suit.install_module(overdrive, null), TRUE, "An empty suit refused the overdrive.")

	overdrive.activate()
	TEST_ASSERT_EQUAL(suit.slowdown, NO_SLOWDOWN, "The active overdrive did not remove the suit's slowdown.")
	suit.process_rig_modules()
	TEST_ASSERT_EQUAL(suit.cell.charge, 1000 - RIG_OVERDRIVE_POWER_USAGE, "One tick of the overdrive did not draw RIG_OVERDRIVE_POWER_USAGE from the cell.")
	overdrive.deactivate()
	TEST_ASSERT_EQUAL(suit.slowdown, base_slowdown, "Deactivating the overdrive did not restore the base slowdown.")

	overdrive.activate()
	TEST_ASSERT_EQUAL(suit.uninstall_module(overdrive, null), TRUE, "The active overdrive could not be uninstalled.")
	TEST_ASSERT_EQUAL(suit.slowdown, base_slowdown, "Uninstalling the active overdrive did not restore the base slowdown.")

/datum/unit_test/rig_modules/lead_shielding_slowdown_survives_the_overdrive/start()
	var/obj/item/clothing/suit/space/rig/mining/suit = allocate(/obj/item/clothing/suit/space/rig/mining)
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human)
	var/obj/item/device/modkit/suitradshielding/kit = allocate(/obj/item/device/modkit/suitradshielding)
	var/obj/item/rig_module/speed_boost/overdrive/overdrive = allocate(/obj/item/rig_module/speed_boost/overdrive)
	var/original_slowdown = suit.slowdown
	TEST_ASSERT(user.put_in_hands(kit), "A human could not pick up the lead shielding modkit.")
	kit.on_modify(suit, user)
	var/lead_slowdown = suit.slowdown
	TEST_ASSERT(lead_slowdown > original_slowdown, "Lead radiation shielding did not raise the suit's slowdown.")

	TEST_ASSERT_EQUAL(suit.install_module(overdrive, null), TRUE, "A lead-lined suit refused the overdrive.")
	overdrive.activate()
	overdrive.deactivate()
	TEST_ASSERT_EQUAL(suit.slowdown, lead_slowdown, "The overdrive overwrote the lead shielding slowdown.")

/datum/unit_test/rig_modules/expander_adds_capacity_and_is_kept_while_needed/start()
	var/obj/item/clothing/suit/space/rig/suit = allocate(/obj/item/clothing/suit/space/rig)
	var/obj/item/rig_module/expansion/expander = allocate(/obj/item/rig_module/expansion)
	var/obj/item/rig_module/expansion/second_expander = allocate(/obj/item/rig_module/expansion)
	var/obj/item/rig_module/rig_test/heavy/heavy = allocate(/obj/item/rig_module/rig_test/heavy)
	var/base_max = suit.capacity_max

	TEST_ASSERT_EQUAL(suit.install_module(heavy, null), FALSE, "A plain suit installed a module bigger than its capacity.")
	TEST_ASSERT_EQUAL(suit.install_module(expander, null), TRUE, "An empty suit refused the expander.")
	TEST_ASSERT_EQUAL(suit.capacity_max, base_max + RIG_EXPANSION_CAPACITY, "The expander did not raise the capacity by RIG_EXPANSION_CAPACITY.")
	TEST_ASSERT_EQUAL(suit.install_module(heavy, null), TRUE, "An expanded suit refused a module that fits its raised capacity.")
	TEST_ASSERT_EQUAL(suit.install_module(second_expander, null), FALSE, "A suit installed a second expander.")

	TEST_ASSERT_EQUAL(suit.uninstall_module(expander, null), FALSE, "The expander was removed although the other modules would no longer fit.")
	TEST_ASSERT_EQUAL(suit.capacity_max, base_max + RIG_EXPANSION_CAPACITY, "A refused expander removal changed the capacity.")
	TEST_ASSERT(expander in suit.modules, "A refused expander removal took it out of the suit.")

	TEST_ASSERT_EQUAL(suit.uninstall_module(heavy, null), TRUE, "The heavy module could not be uninstalled.")
	TEST_ASSERT_EQUAL(suit.uninstall_module(expander, null), TRUE, "The expander could not be removed once the rest fit without it.")
	TEST_ASSERT_EQUAL(suit.capacity_max, base_max, "Removing the expander did not restore the base capacity.")

/datum/unit_test/rig_modules/proc/queue_for_suit_modifier(var/mob/living/carbon/human/user, var/list/queued)
	var/obj/item/clothing/suit/space/rig/suit = allocate(/obj/item/clothing/suit/space/rig)
	var/obj/machinery/suit_modifier/machine = allocate(/obj/machinery/suit_modifier)
	if(!install_all(suit, small_module_types()))
		return null
	user.equip_to_slot_or_del(suit, slot_wear_suit)
	for(var/module_type in queued)
		machine.modules_to_install.Add(allocate(module_type))
	machine.activated = TRUE
	machine.lock_atom(user)
	return machine

/datum/unit_test/rig_modules/suit_modifier_counts_expanders_first/start()
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human)
	var/obj/machinery/suit_modifier/machine = queue_for_suit_modifier(user, list(/obj/item/rig_module/speed_boost/overdrive, /obj/item/rig_module/speed_boost, /obj/item/rig_module/expansion, /obj/item/rig_module/expansion))
	TEST_ASSERT_NOTNULL(machine, "The suit modifier test could not be set up.")
	var/list/installing = machine.prepare_module_installation(user.wear_suit, user)

	//The overdrive is queued before the expander on purpose: the expander must still be counted first.
	TEST_ASSERT_EQUAL(installing.len, 2, "The suit modifier did not accept exactly one expander and the overdrive.")
	TEST_ASSERT(istype(installing[1], /obj/item/rig_module/expansion), "The suit modifier did not put the expander first.")
	TEST_ASSERT(istype(installing[2], /obj/item/rig_module/speed_boost/overdrive), "The suit modifier did not accept the overdrive after the expander.")

/datum/unit_test/rig_modules/suit_modifier_stops_when_nothing_fits/start()
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human)
	var/obj/machinery/suit_modifier/machine = queue_for_suit_modifier(user, list(/obj/item/rig_module/speed_boost/overdrive))
	TEST_ASSERT_NOTNULL(machine, "The suit modifier test could not be set up.")

	TEST_ASSERT_EQUAL(machine.prepare_module_installation(user.wear_suit, user).len, 0, "The suit modifier queued a module that does not fit.")
	TEST_ASSERT_EQUAL(machine.activated, FALSE, "The suit modifier stayed active with nothing to install.")
	TEST_ASSERT_NULL(user.locked_to, "The suit modifier kept the wearer locked in with nothing to install.")

#undef RIG_MODULE_COST_TEST_HEAVY
