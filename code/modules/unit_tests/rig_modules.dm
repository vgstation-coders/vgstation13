// Rigsuit module complexity budget, install/uninstall lifecycle and the
// legacy loadout balance guard.

//Test-only cost: above the civilian/departmental budget (30) and below
//30 + expander (55), so both the refusal and expander tests stay meaningful.
//Deliberately not a capacity define.
#define RIG_MODULE_COST_TEST_HEAVY 40

/obj/item/rig_module/rig_test
	complexity = RIG_MODULE_COST_MINOR
	var/installed_calls = 0
	var/uninstalled_calls = 0
	var/on_equip_calls = 0
	var/on_unequip_calls = 0
	var/obj/item/clothing/suit/space/rig/uninstalled_from = null

/obj/item/rig_module/rig_test/installed(var/mob/user)
	installed_calls++

/obj/item/rig_module/rig_test/uninstalled(var/obj/item/clothing/suit/space/rig/former, var/mob/user)
	uninstalled_calls++
	uninstalled_from = former

/obj/item/rig_module/rig_test/on_equip()
	on_equip_calls++

/obj/item/rig_module/rig_test/on_unequip()
	on_unequip_calls++

/obj/item/rig_module/rig_test/incompatible
	incompatible_modules = list(/obj/item/rig_module/rig_test)

/obj/item/rig_module/rig_test/heavy
	complexity = RIG_MODULE_COST_TEST_HEAVY

//Everything a test spawns is allocate()d, so no module, human or hide outlives
//it and no suit is left in processing_objects.
/datum/unit_test/rig_modules
	abstract_type = /datum/unit_test/rig_modules

/datum/unit_test/rig_modules/proc/make_suit(var/suit_type = /obj/item/clothing/suit/space/rig)
	return allocate(suit_type)

/datum/unit_test/rig_modules/proc/make_module(var/module_type = /obj/item/rig_module/rig_test)
	return allocate(module_type)

/datum/unit_test/rig_modules/proc/make_human()
	return allocate(/mob/living/carbon/human)

/datum/unit_test/rig_modules/proc/legacy_module_types(var/rad_type = /obj/item/rig_module/rad_shield/adv)
	return list(
		/obj/item/rig_module/health_readout,
		/obj/item/rig_module/tank_refiller,
		/obj/item/rig_module/speed_boost,
		/obj/item/rig_module/plasma_proof,
		/obj/item/rig_module/emp_shield,
		rad_type
	)

/datum/unit_test/rig_modules/install_runs_the_hooks_and_sets_rig/start()
	var/obj/item/clothing/suit/space/rig/suit = make_suit()
	var/obj/item/rig_module/rig_test/module = make_module()

	TEST_ASSERT_EQUAL(suit.install_module(module, null), TRUE, "An empty rigsuit refused a test module.")
	TEST_ASSERT(module in suit.modules, "An installed module is not in its suit's module list.")
	TEST_ASSERT_EQUAL(module.rig, suit, "An installed module does not point back at its suit.")
	TEST_ASSERT_EQUAL(module.loc, suit, "An installed module was not moved into its suit.")
	TEST_ASSERT_EQUAL(module.installed_calls, 1, "Installing a module did not call its installed() hook exactly once.")
	TEST_ASSERT_EQUAL(suit.get_complexity_used(), module.complexity, "A suit with one module does not report that module's cost as used.")

	TEST_ASSERT_EQUAL(suit.uninstall_module(module, null), TRUE, "An installed module could not be uninstalled.")
	TEST_ASSERT(!(module in suit.modules), "An uninstalled module is still in its former suit's module list.")
	TEST_ASSERT_NULL(module.rig, "An uninstalled module still points at its former suit.")
	TEST_ASSERT_EQUAL(module.uninstalled_calls, 1, "Uninstalling a module did not call its uninstalled() hook exactly once.")
	TEST_ASSERT_EQUAL(module.uninstalled_from, suit, "The uninstalled() hook was not given the suit the module came out of.")
	TEST_ASSERT_EQUAL(suit.get_complexity_used(), 0, "A suit whose only module was removed still reports used complexity.")

/datum/unit_test/rig_modules/over_budget_install_is_refused/start()
	var/obj/item/clothing/suit/space/rig/suit = make_suit()
	var/obj/item/rig_module/rig_test/heavy = make_module(/obj/item/rig_module/rig_test/heavy)

	TEST_ASSERT_EQUAL(suit.get_complexity_used(), 0, "A fresh plain rigsuit already reports used complexity.")
	TEST_ASSERT_EQUAL(suit.can_install_module(heavy, null, FALSE), FALSE, "A plain rigsuit says it can take a module that costs more than its whole capacity.")
	TEST_ASSERT_EQUAL(suit.install_module(heavy, null), FALSE, "A plain rigsuit installed a module that costs more than its whole capacity.")
	TEST_ASSERT(!(heavy in suit.modules), "A refused module ended up in the suit's module list.")
	TEST_ASSERT_NULL(heavy.rig, "A refused module points at the suit that refused it.")
	TEST_ASSERT_EQUAL(suit.get_complexity_used(), 0, "Refusing a module changed the suit's used complexity.")

//A module that would fit a bigger suit must still be refused when what is
//left on this one (no expander) is smaller than its cost.
/datum/unit_test/rig_modules/over_remaining_capacity_install_is_refused/start()
	var/obj/item/clothing/suit/space/rig/suit = make_suit()
	var/obj/item/rig_module/health_readout/health = make_module(/obj/item/rig_module/health_readout)
	var/obj/item/rig_module/tank_refiller/tank = make_module(/obj/item/rig_module/tank_refiller)
	var/obj/item/rig_module/plasma_proof/plasma = make_module(/obj/item/rig_module/plasma_proof)
	var/obj/item/rig_module/emp_shield/emp = make_module(/obj/item/rig_module/emp_shield)
	var/obj/item/rig_module/speed_boost/overdrive/overdrive = make_module(/obj/item/rig_module/speed_boost/overdrive)

	TEST_ASSERT_EQUAL(suit.install_module(health, null), TRUE, "A plain rigsuit refused the health readout module.")
	TEST_ASSERT_EQUAL(suit.install_module(tank, null), TRUE, "A plain rigsuit refused the tank refiller module.")
	TEST_ASSERT_EQUAL(suit.install_module(plasma, null), TRUE, "A plain rigsuit refused the plasma sealant module.")
	TEST_ASSERT_EQUAL(suit.install_module(emp, null), TRUE, "A plain rigsuit refused the EMP shield module.")

	var/used = suit.get_complexity_used()
	TEST_ASSERT(used < suit.complexity_max, "The four small modules fill the plain rigsuit, so this test no longer checks a partly full suit.") //There is room, just not enough
	TEST_ASSERT(overdrive.complexity > suit.complexity_max - used, "The overdrive fits in what is left of the plain rigsuit, so this test no longer checks a module bigger than the room left.")
	TEST_ASSERT_EQUAL(suit.can_install_module(overdrive, null, FALSE), FALSE, "A suit says it can take a module that costs more than the capacity it has left.")
	TEST_ASSERT_EQUAL(suit.install_module(overdrive, null), FALSE, "A suit installed a module that costs more than the capacity it has left.")
	TEST_ASSERT_EQUAL(suit.get_complexity_used(), used, "Refusing a module changed the suit's used complexity.")
	TEST_ASSERT(!(overdrive in suit.modules), "A refused module ended up in the suit's module list.")
	TEST_ASSERT_NULL(overdrive.rig, "A refused module points at the suit that refused it.")

/datum/unit_test/rig_modules/duplicate_install_is_refused_unless_redundant/start()
	var/obj/item/clothing/suit/space/rig/suit = make_suit()
	var/obj/item/rig_module/rig_test/first = make_module()
	var/obj/item/rig_module/rig_test/second = make_module()

	TEST_ASSERT_EQUAL(suit.install_module(first, null), TRUE, "An empty rigsuit refused a test module.")
	TEST_ASSERT_EQUAL(suit.install_module(second, null), FALSE, "A suit installed a second module of a type it already has.")

	second.redundant = TRUE
	TEST_ASSERT_EQUAL(suit.install_module(second, null), TRUE, "A suit refused a redundant module of a type it already has.")
	TEST_ASSERT_EQUAL(suit.modules.len, 2, "The suit does not hold both test modules.")

/datum/unit_test/rig_modules/incompatible_modules_are_refused_both_ways/start()
	var/obj/item/clothing/suit/space/rig/suit = make_suit()
	var/obj/item/rig_module/rig_test/plain = make_module()
	var/obj/item/rig_module/rig_test/incompatible = make_module(/obj/item/rig_module/rig_test/incompatible)

	TEST_ASSERT_EQUAL(suit.install_module(plain, null), TRUE, "An empty rigsuit refused a test module.")
	TEST_ASSERT_EQUAL(suit.install_module(incompatible, null), FALSE, "A suit installed a module that lists an installed one as incompatible.")
	TEST_ASSERT(findtext(suit.install_refusal(incompatible), "is incompatible with") > 0, "The refusal of an incompatible module does not say it is incompatible.")

	var/obj/item/clothing/suit/space/rig/other_suit = make_suit()
	var/obj/item/rig_module/rig_test/other_plain = make_module()
	var/obj/item/rig_module/rig_test/other_incompatible = make_module(/obj/item/rig_module/rig_test/incompatible)
	TEST_ASSERT_EQUAL(other_suit.install_module(other_incompatible, null), TRUE, "An empty rigsuit refused the incompatible test module.")
	TEST_ASSERT_EQUAL(other_suit.install_module(other_plain, null), FALSE, "A suit installed a module that an installed one lists as incompatible.")
	TEST_ASSERT(findtext(other_suit.install_refusal(other_plain), "is incompatible with"), "The refusal of a module an installed one lists as incompatible does not say it is incompatible.")

/datum/unit_test/rig_modules/radiation_shields_are_incompatible/start()
	var/obj/item/clothing/suit/space/rig/suit = make_suit()
	var/obj/item/rig_module/rad_shield/basic = make_module(/obj/item/rig_module/rad_shield)
	var/obj/item/rig_module/rad_shield/adv/advanced = make_module(/obj/item/rig_module/rad_shield/adv)

	TEST_ASSERT_EQUAL(suit.install_module(basic, null), TRUE, "An empty rigsuit refused the basic radiation shield.")
	TEST_ASSERT_EQUAL(suit.install_module(advanced, null), FALSE, "A suit with the basic radiation shield installed the advanced one too.")
	TEST_ASSERT(findtext(suit.install_refusal(advanced), "is incompatible with") > 0, "The refusal of the advanced radiation shield does not say it is incompatible.")

	var/obj/item/clothing/suit/space/rig/other_suit = make_suit()
	var/obj/item/rig_module/rad_shield/other_basic = make_module(/obj/item/rig_module/rad_shield)
	var/obj/item/rig_module/rad_shield/adv/other_advanced = make_module(/obj/item/rig_module/rad_shield/adv)
	TEST_ASSERT_EQUAL(other_suit.install_module(other_advanced, null), TRUE, "An empty rigsuit refused the advanced radiation shield.")
	TEST_ASSERT_EQUAL(other_suit.install_module(other_basic, null), FALSE, "A suit with the advanced radiation shield installed the basic one too.")
	TEST_ASSERT(findtext(other_suit.install_refusal(other_basic), "is incompatible with"), "The refusal of the basic radiation shield does not say it is incompatible.")

/datum/unit_test/rig_modules/destroying_a_module_uninstalls_it/start()
	var/obj/item/clothing/suit/space/rig/suit = make_suit()
	var/obj/item/rig_module/rig_test/module = make_module()

	TEST_ASSERT_EQUAL(suit.install_module(module, null), TRUE, "An empty rigsuit refused a test module.")
	qdel(module)

	TEST_ASSERT_EQUAL(suit.modules.len, 0, "A destroyed module is still in its suit's module list.")
	TEST_ASSERT_EQUAL(module.uninstalled_calls, 1, "Destroying an installed module did not call its uninstalled() hook exactly once.")
	TEST_ASSERT_NULL(module.rig, "A destroyed module still points at its suit.")

/datum/unit_test/rig_modules/destroying_the_suit_uninstalls_its_modules/start()
	var/obj/item/clothing/suit/space/rig/suit = make_suit()
	var/mob/living/carbon/human/wearer = make_human()
	var/obj/item/rig_module/rig_test/module = make_module()

	TEST_ASSERT_EQUAL(suit.install_module(module, null), TRUE, "An empty rigsuit refused a test module.")
	suit.wearer = wearer
	qdel(suit)

	TEST_ASSERT_EQUAL(suit.modules.len, 0, "A destroyed suit still lists its modules.")
	TEST_ASSERT(!(suit in processing_objects), "A destroyed suit is still in processing_objects.")
	TEST_ASSERT_EQUAL(module.uninstalled_calls, 1, "Destroying a suit did not call its module's uninstalled() hook exactly once.")
	TEST_ASSERT_EQUAL(module.on_unequip_calls, 1, "Destroying a worn suit did not call its module's on_unequip() hook exactly once.") //A worn suit tells the module it is going away
	TEST_ASSERT_NULL(module.rig, "A module of a destroyed suit still points at it.")
	//The suit deletes the modules it uninstalled instead of leaking them.
	TEST_ASSERT_NOTNULL(module.gcDestroyed, "A destroyed suit left its module undeleted.")

/datum/unit_test/rig_modules/complexity_used_ignores_deleted_modules/start()
	var/obj/item/clothing/suit/space/rig/suit = make_suit()
	var/obj/item/rig_module/rig_test/installed_module = make_module()
	TEST_ASSERT_EQUAL(suit.install_module(installed_module, null), TRUE, "An empty rigsuit refused a test module.")

	var/obj/item/rig_module/rig_test/orphan = make_module()
	suit.modules.Add(orphan)
	qdel(orphan)

	TEST_ASSERT_EQUAL(suit.get_complexity_used(), installed_module.complexity, "A deleted module still counted towards the suit's used complexity.")

/datum/unit_test/rig_modules/preset_loadouts_fit_their_budget/start()
	for(var/suit_type in subtypesof(/obj/item/clothing/suit/space/rig))
		var/obj/item/clothing/suit/space/rig/suit = make_suit(suit_type)
		if(suit.get_complexity_used() > suit.complexity_max)
			TEST_FAIL("[suit_type] spawns with modules costing [suit.get_complexity_used()], over its capacity of [suit.complexity_max].")
		qdel(suit)

/datum/unit_test/rig_modules/full_legacy_buildable_set_fits_every_suit/start()
	var/total = 0
	for(var/module_type in legacy_module_types())
		var/obj/item/rig_module/module = make_module(module_type)
		total += module.complexity
		qdel(module)

	TEST_ASSERT_EQUAL(total, RIG_MODULE_COST_LEGACY_SET, "The legacy buildable modules no longer add up to RIG_MODULE_COST_LEGACY_SET.")

	for(var/suit_type in subtypesof(/obj/item/clothing/suit/space/rig))
		var/obj/item/clothing/suit/space/rig/suit = make_suit(suit_type)
		if(total > suit.complexity_max)
			TEST_FAIL("[suit_type] has a capacity of [suit.complexity_max], too small for the legacy buildable set of [total].")
		qdel(suit)

//The same guard, but installed for real: every subtype must take the whole
//legacy buildable set through install_module(), with either radiation module.
/datum/unit_test/rig_modules/full_legacy_set_installs_on_every_suit/start()
	for(var/suit_type in subtypesof(/obj/item/clothing/suit/space/rig))
		for(var/rad_type in list(/obj/item/rig_module/rad_shield, /obj/item/rig_module/rad_shield/adv))
			var/obj/item/clothing/suit/space/rig/suit = make_suit(suit_type)
			//Start from the bare frame: preset modules would collide with the
			//set, and the set is what has to fit.
			for(var/obj/item/rig_module/preset in suit.modules.Copy())
				if(suit.uninstall_module(preset, null, TRUE) != TRUE)
					TEST_FAIL("[suit_type] could not have its preset [preset.type] removed.")

			for(var/module_type in legacy_module_types(rad_type))
				//A suit that spawns plasma sealed already has what the sealant
				//grants, so the module is legitimately refused there.
				if(module_type == /obj/item/rig_module/plasma_proof && (suit.clothing_flags & PLASMAGUARD))
					continue
				var/obj/item/rig_module/module = make_module(module_type)
				if(suit.install_module(module, null) != TRUE)
					TEST_FAIL("[suit_type] refused [module_type] of the legacy buildable set with [rad_type]: [suit.install_refusal(module)]")
			qdel(suit)

/datum/unit_test/rig_modules/overdrive_sets_no_slowdown_and_restores_it/start()
	var/obj/item/clothing/suit/space/rig/suit = make_suit()
	var/obj/item/rig_module/speed_boost/overdrive/overdrive = make_module(/obj/item/rig_module/speed_boost/overdrive)
	var/base_slowdown = suit.slowdown

	TEST_ASSERT_EQUAL(suit.install_module(overdrive, null), TRUE, "An empty rigsuit refused the overdrive.")
	overdrive.activate()
	TEST_ASSERT_EQUAL(overdrive.activated, TRUE, "The overdrive did not activate.")
	TEST_ASSERT_EQUAL(suit.slowdown, NO_SLOWDOWN, "The active overdrive did not remove the suit's slowdown.")

	overdrive.deactivate()
	TEST_ASSERT_EQUAL(overdrive.activated, FALSE, "The overdrive did not deactivate.")
	TEST_ASSERT_EQUAL(suit.slowdown, base_slowdown, "Deactivating the overdrive did not restore the suit's base slowdown.")

	overdrive.activate()
	TEST_ASSERT_EQUAL(suit.slowdown, NO_SLOWDOWN, "The overdrive did not remove the suit's slowdown when activated a second time.")
	TEST_ASSERT_EQUAL(suit.uninstall_module(overdrive, null), TRUE, "The active overdrive could not be uninstalled.")
	TEST_ASSERT_EQUAL(suit.slowdown, base_slowdown, "Uninstalling the active overdrive did not restore the suit's base slowdown.")

/datum/unit_test/rig_modules/overdrive_draws_its_power/start()
	var/obj/item/clothing/suit/space/rig/suit = make_suit()
	var/mob/living/carbon/human/wearer = make_human()
	var/obj/item/rig_module/speed_boost/overdrive/overdrive = make_module(/obj/item/rig_module/speed_boost/overdrive)
	suit.wearer = wearer
	suit.cell.charge = 1000

	TEST_ASSERT_EQUAL(suit.install_module(overdrive, null), TRUE, "An empty rigsuit refused the overdrive.")
	overdrive.activate()
	TEST_ASSERT_EQUAL(overdrive.get_power_usage(), RIG_OVERDRIVE_POWER_USAGE, "The active overdrive does not report RIG_OVERDRIVE_POWER_USAGE as its power usage.")

	suit.process_rig_modules()
	TEST_ASSERT_EQUAL(suit.cell.charge, 1000 - RIG_OVERDRIVE_POWER_USAGE, "One tick of the active overdrive did not draw RIG_OVERDRIVE_POWER_USAGE from the suit's cell.")

/datum/unit_test/rig_modules/overdrive_and_the_mild_speed_module_are_incompatible/start()
	var/obj/item/clothing/suit/space/rig/suit = make_suit()
	var/obj/item/rig_module/speed_boost/speed = make_module(/obj/item/rig_module/speed_boost)
	var/obj/item/rig_module/speed_boost/overdrive/overdrive = make_module(/obj/item/rig_module/speed_boost/overdrive)

	TEST_ASSERT_EQUAL(suit.install_module(speed, null), TRUE, "An empty rigsuit refused the speed module.")
	TEST_ASSERT_EQUAL(suit.install_module(overdrive, null), FALSE, "A suit with the speed module installed the overdrive too.")
	TEST_ASSERT(findtext(suit.install_refusal(overdrive), "is incompatible with") > 0, "The refusal of the overdrive does not say it is incompatible with the speed module.")

	var/obj/item/clothing/suit/space/rig/other_suit = make_suit()
	var/obj/item/rig_module/speed_boost/other_speed = make_module(/obj/item/rig_module/speed_boost)
	var/obj/item/rig_module/speed_boost/overdrive/other_overdrive = make_module(/obj/item/rig_module/speed_boost/overdrive)
	TEST_ASSERT_EQUAL(other_suit.install_module(other_overdrive, null), TRUE, "An empty rigsuit refused the overdrive.")
	TEST_ASSERT_EQUAL(other_suit.install_module(other_speed, null), FALSE, "A suit with the overdrive installed the speed module too.")
	TEST_ASSERT(findtext(other_suit.install_refusal(other_speed), "is incompatible with"), "The refusal of the speed module does not say it is incompatible with the overdrive.")

/datum/unit_test/rig_modules/expansion_raises_the_capacity/start()
	var/obj/item/clothing/suit/space/rig/suit = make_suit()
	var/obj/item/rig_module/expansion/expander = make_module(/obj/item/rig_module/expansion)
	var/base_max = suit.complexity_max

	TEST_ASSERT_EQUAL(suit.install_module(expander, null), TRUE, "An empty rigsuit refused the expansion module.")
	TEST_ASSERT_EQUAL(suit.complexity_max, base_max + RIG_EXPANSION_CAPACITY, "The expansion module did not raise the suit's capacity by RIG_EXPANSION_CAPACITY.")
	TEST_ASSERT_EQUAL(suit.get_complexity_used(), 0, "The expansion module uses up capacity itself.")

	TEST_ASSERT_EQUAL(suit.uninstall_module(expander, null), TRUE, "The expansion module could not be uninstalled from an otherwise empty suit.")
	TEST_ASSERT_EQUAL(suit.complexity_max, base_max, "Uninstalling the expansion module did not restore the suit's base capacity.")

/datum/unit_test/rig_modules/expansion_removal_is_refused_when_it_would_overflow/start()
	var/obj/item/clothing/suit/space/rig/suit = make_suit()
	var/obj/item/rig_module/expansion/expander = make_module(/obj/item/rig_module/expansion)
	var/obj/item/rig_module/health_readout/health = make_module(/obj/item/rig_module/health_readout)
	var/obj/item/rig_module/tank_refiller/tank = make_module(/obj/item/rig_module/tank_refiller)
	var/obj/item/rig_module/plasma_proof/plasma = make_module(/obj/item/rig_module/plasma_proof)
	var/obj/item/rig_module/emp_shield/emp = make_module(/obj/item/rig_module/emp_shield)
	var/obj/item/rig_module/rad_shield/adv/rad = make_module(/obj/item/rig_module/rad_shield/adv)
	var/obj/item/rig_module/speed_boost/overdrive/overdrive = make_module(/obj/item/rig_module/speed_boost/overdrive)

	TEST_ASSERT_EQUAL(suit.install_module(expander, null), TRUE, "An empty rigsuit refused the expansion module.")
	TEST_ASSERT_EQUAL(suit.install_module(health, null), TRUE, "An expanded rigsuit refused the health readout module.")
	TEST_ASSERT_EQUAL(suit.install_module(tank, null), TRUE, "An expanded rigsuit refused the tank refiller module.")
	TEST_ASSERT_EQUAL(suit.install_module(plasma, null), TRUE, "An expanded rigsuit refused the plasma sealant module.")
	TEST_ASSERT_EQUAL(suit.install_module(emp, null), TRUE, "An expanded rigsuit refused the EMP shield module.")
	TEST_ASSERT_EQUAL(suit.install_module(rad, null), TRUE, "An expanded rigsuit refused the advanced radiation shield.")
	TEST_ASSERT_EQUAL(suit.install_module(overdrive, null), TRUE, "An expanded rigsuit refused the overdrive.")

	var/boosted_max = suit.complexity_max
	TEST_ASSERT(suit.get_complexity_used() > boosted_max - RIG_EXPANSION_CAPACITY, "The modules would still fit without the expansion module, so this test no longer checks an overflowing removal.") //Removing the expander would overflow
	TEST_ASSERT_EQUAL(suit.uninstall_module(expander, null), FALSE, "The expansion module was uninstalled although the other modules would no longer fit.")
	TEST_ASSERT_EQUAL(suit.complexity_max, boosted_max, "A refused removal of the expansion module changed the suit's capacity.")
	TEST_ASSERT(expander in suit.modules, "A refused removal of the expansion module took it out of the suit's module list.")

/datum/unit_test/rig_modules/expansion_removal_is_allowed_when_the_rest_fits/start()
	var/obj/item/clothing/suit/space/rig/suit = make_suit()
	var/obj/item/rig_module/expansion/expander = make_module(/obj/item/rig_module/expansion)
	var/obj/item/rig_module/health_readout/health = make_module(/obj/item/rig_module/health_readout)
	var/base_max = suit.complexity_max

	TEST_ASSERT_EQUAL(suit.install_module(expander, null), TRUE, "An empty rigsuit refused the expansion module.")
	TEST_ASSERT_EQUAL(suit.install_module(health, null), TRUE, "An expanded rigsuit refused the health readout module.")
	TEST_ASSERT_EQUAL(suit.uninstall_module(expander, null), TRUE, "The expansion module could not be uninstalled although the other modules fit without it.")
	TEST_ASSERT_EQUAL(suit.complexity_max, base_max, "Uninstalling the expansion module did not restore the suit's base capacity.")
	TEST_ASSERT(health in suit.modules, "Uninstalling the expansion module also took out the health readout module.")
	TEST_ASSERT_EQUAL(suit.get_complexity_used(), health.complexity, "The suit's used complexity is not the cost of the health readout module left in it.")

/datum/unit_test/rig_modules/expansion_cannot_be_installed_twice/start()
	var/obj/item/clothing/suit/space/rig/suit = make_suit()
	var/obj/item/rig_module/expansion/first = make_module(/obj/item/rig_module/expansion)
	var/obj/item/rig_module/expansion/second = make_module(/obj/item/rig_module/expansion)
	var/base_max = suit.complexity_max

	TEST_ASSERT_EQUAL(suit.install_module(first, null), TRUE, "An empty rigsuit refused the expansion module.")
	TEST_ASSERT_EQUAL(suit.install_module(second, null), FALSE, "A suit installed a second expansion module.")
	TEST_ASSERT_EQUAL(suit.complexity_max, base_max + RIG_EXPANSION_CAPACITY, "The suit's capacity is not raised by exactly one expansion module.")

/datum/unit_test/rig_modules/expansion_makes_room_for_a_heavy_module/start()
	var/obj/item/clothing/suit/space/rig/suit = make_suit()
	var/obj/item/rig_module/expansion/expander = make_module(/obj/item/rig_module/expansion)
	var/obj/item/rig_module/rig_test/heavy = make_module(/obj/item/rig_module/rig_test/heavy)

	TEST_ASSERT_EQUAL(suit.install_module(heavy, null), FALSE, "A plain rigsuit installed a module that costs more than its whole capacity.")
	TEST_ASSERT_EQUAL(suit.install_module(expander, null), TRUE, "An empty rigsuit refused the expansion module.")
	TEST_ASSERT_EQUAL(suit.install_module(heavy, null), TRUE, "An expanded rigsuit refused a module that fits its raised capacity.")

/datum/unit_test/rig_modules/equip_hooks_are_called/start()
	var/obj/item/clothing/suit/space/rig/suit = make_suit()
	var/mob/living/carbon/human/wearer = make_human()
	var/obj/item/rig_module/rig_test/module = make_module()

	TEST_ASSERT_EQUAL(suit.install_module(module, null), TRUE, "An empty rigsuit refused a test module.")
	suit.equipped(wearer, slot_wear_suit)
	TEST_ASSERT_EQUAL(module.on_equip_calls, 1, "Equipping the suit did not call its module's on_equip() hook exactly once.")

	suit.unequipped(wearer, slot_wear_suit)
	TEST_ASSERT_EQUAL(module.on_unequip_calls, 1, "Unequipping the suit did not call its module's on_unequip() hook exactly once.")

	//Removing a module from a worn suit is an unequip for the module too.
	suit.equipped(wearer, slot_wear_suit)
	TEST_ASSERT_EQUAL(module.on_equip_calls, 2, "Equipping the suit again did not call its module's on_equip() hook a second time.")
	TEST_ASSERT_EQUAL(suit.uninstall_module(module, null), TRUE, "A module could not be uninstalled from a worn suit.")
	TEST_ASSERT_EQUAL(module.on_unequip_calls, 2, "Uninstalling a module from a worn suit did not call its on_unequip() hook.")

// Modules are only installed by spawn loadouts and the modification station;
// using one on a rig by hand must fall through to normal clothing handling.

/datum/unit_test/rig_modules/module_used_on_an_unworn_rig_does_not_install/start()
	var/obj/item/clothing/suit/space/rig/suit = make_suit()
	var/mob/living/carbon/human/user = make_human()
	var/obj/item/rig_module/rig_test/module = make_module()

	TEST_ASSERT_EQUAL(user.put_in_hands(module), TRUE, "A human could not pick up a test module.")
	TEST_ASSERT_EQUAL(user.get_active_hand(), module, "The module a human picked up is not in their active hand.")
	suit.attackby(module, user)

	TEST_ASSERT(!(module in suit.modules), "Using a module on an unworn rigsuit by hand installed it.")
	TEST_ASSERT_NULL(module.rig, "Using a module on an unworn rigsuit by hand made it point at the suit.")
	TEST_ASSERT_EQUAL(user.get_active_hand(), module, "Using a module on an unworn rigsuit by hand took it out of the user's active hand.")
	TEST_ASSERT(module in user.held_items, "Using a module on an unworn rigsuit by hand took it out of the user's held items.")

/datum/unit_test/rig_modules/install_module_itself_drops_a_held_module/start()
	var/obj/item/clothing/suit/space/rig/suit = make_suit()
	var/mob/living/carbon/human/user = make_human()
	var/obj/item/rig_module/rig_test/module = make_module()

	TEST_ASSERT_EQUAL(user.put_in_hands(module), TRUE, "A human could not pick up a test module.")
	TEST_ASSERT_EQUAL(suit.install_module(module, null, TRUE), TRUE, "A rigsuit did not install a held module with its checks bypassed.")
	TEST_ASSERT_NULL(user.get_active_hand(), "Installing a held module left it in the holder's active hand.")
	TEST_ASSERT(!(module in user.held_items), "Installing a held module left it in the holder's held items.")
	TEST_ASSERT_EQUAL(module.loc, suit, "A held module that was installed is not inside the suit.")
	TEST_ASSERT_EQUAL(module.rig, suit, "A held module that was installed does not point at the suit.")

// Step-3-specific hide parity. The full hide/clothing matrix lives in
// hide_plating.dm; this only asserts that the module lifecycle does not reset
// plating. Hides apply through clothing attackby, modules through install/uninstall.

/datum/unit_test/rig_modules/module_work_does_not_reset_hide_reinforcement/start()
	var/obj/item/clothing/suit/space/rig/mining/suit = make_suit(/obj/item/clothing/suit/space/rig/mining)
	var/mob/living/carbon/human/user = make_human()
	var/obj/item/asteroid/goliath_hide/hide = allocate(/obj/item/asteroid/goliath_hide)
	TEST_ASSERT_EQUAL(suit.attackby(hide, user), TRUE, "A goliath hide could not be applied to a mining rigsuit.")

	var/reinforced_name = suit.name
	var/reinforced_icon = suit.icon_state
	var/reinforced_color = suit._color
	var/reinforced_melee = suit.armor["melee"]

	var/obj/item/rig_module/health_readout/health = make_module(/obj/item/rig_module/health_readout)
	var/obj/item/rig_module/speed_boost/overdrive/overdrive = make_module(/obj/item/rig_module/speed_boost/overdrive)

	TEST_ASSERT_EQUAL(suit.install_module(health, null), TRUE, "A reinforced mining rigsuit refused the health readout module.")
	TEST_ASSERT_EQUAL(suit.install_module(overdrive, null), TRUE, "A reinforced mining rigsuit refused the overdrive.")
	overdrive.activate()
	overdrive.deactivate()
	TEST_ASSERT_EQUAL(suit.uninstall_module(overdrive, null), TRUE, "The overdrive could not be uninstalled from a reinforced mining rigsuit.")
	TEST_ASSERT_EQUAL(suit.uninstall_module(health, null), TRUE, "The health readout module could not be uninstalled from a reinforced mining rigsuit.")

	TEST_ASSERT_EQUAL(suit.hidecount, 1, "Installing and removing modules changed how many hides the suit is reinforced with.")
	TEST_ASSERT_EQUAL(suit.armor["melee"], reinforced_melee, "Installing and removing modules reset the melee armour the hide gave.")
	TEST_ASSERT_EQUAL(suit.name, reinforced_name, "Installing and removing modules reset the name of the reinforced suit.")
	TEST_ASSERT_EQUAL(suit.icon_state, reinforced_icon, "Installing and removing modules reset the icon state of the reinforced suit.")
	TEST_ASSERT_EQUAL(suit._color, reinforced_color, "Installing and removing modules reset the colour of the reinforced suit.")

//Reasons a suit or module gives for refusing, used by the suit modifier so it
//can say why instead of a generic line.

/datum/unit_test/rig_modules/install_refusal_reports_capacity/start()
	var/obj/item/clothing/suit/space/rig/suit = make_suit()
	var/obj/item/rig_module/speed_boost/overdrive/overdrive = make_module(/obj/item/rig_module/speed_boost/overdrive)
	var/obj/item/rig_module/health_readout/health = make_module(/obj/item/rig_module/health_readout)
	var/obj/item/rig_module/tank_refiller/tank = make_module(/obj/item/rig_module/tank_refiller)
	var/obj/item/rig_module/plasma_proof/plasma = make_module(/obj/item/rig_module/plasma_proof)
	var/obj/item/rig_module/emp_shield/emp = make_module(/obj/item/rig_module/emp_shield)

	TEST_ASSERT_NULL(suit.install_refusal(overdrive), "An empty plain rigsuit gives a reason to refuse the overdrive.") //Still fits an empty suit

	TEST_ASSERT_EQUAL(suit.install_module(health, null), TRUE, "A plain rigsuit refused the health readout module.")
	TEST_ASSERT_EQUAL(suit.install_module(tank, null), TRUE, "A plain rigsuit refused the tank refiller module.")
	TEST_ASSERT_EQUAL(suit.install_module(plasma, null), TRUE, "A plain rigsuit refused the plasma sealant module.")
	TEST_ASSERT_EQUAL(suit.install_module(emp, null), TRUE, "A plain rigsuit refused the EMP shield module.")

	var/refusal = suit.install_refusal(overdrive)
	TEST_ASSERT(istext(refusal), "A suit with too little capacity left gives no reason to refuse the overdrive.")
	TEST_ASSERT(findtext(refusal, "has no room left for") > 0, "The refusal of a module too big for what is left does not say there is no room left: [refusal]")
	TEST_ASSERT(findtext(refusal, "free") > 0, "The refusal of a module too big for what is left does not say how much capacity is free: [refusal]")

	refusal = suit.install_refusal(health) //Duplicate rule still reports itself
	TEST_ASSERT(istext(refusal), "A suit gives no reason to refuse a module that is already installed in it.")
	TEST_ASSERT(findtext(refusal, "already installed") > 0, "The refusal of a module already in the suit does not say it is already installed: [refusal]")

/datum/unit_test/rig_modules/uninstall_refusal_reports_the_expander_reason/start()
	var/obj/item/clothing/suit/space/rig/suit = make_suit()
	var/obj/item/rig_module/expansion/expander = make_module(/obj/item/rig_module/expansion)
	var/obj/item/rig_module/health_readout/health = make_module(/obj/item/rig_module/health_readout)
	var/obj/item/rig_module/tank_refiller/tank = make_module(/obj/item/rig_module/tank_refiller)
	var/obj/item/rig_module/plasma_proof/plasma = make_module(/obj/item/rig_module/plasma_proof)
	var/obj/item/rig_module/emp_shield/emp = make_module(/obj/item/rig_module/emp_shield)
	var/obj/item/rig_module/rad_shield/adv/rad = make_module(/obj/item/rig_module/rad_shield/adv)
	var/obj/item/rig_module/speed_boost/overdrive/overdrive = make_module(/obj/item/rig_module/speed_boost/overdrive)

	TEST_ASSERT_EQUAL(suit.install_module(expander, null), TRUE, "An empty rigsuit refused the expansion module.")
	TEST_ASSERT_NULL(expander.uninstall_refusal(suit), "The expansion module of an otherwise empty suit gives a reason to refuse its removal.") //Nothing to overflow yet

	TEST_ASSERT_EQUAL(suit.install_module(health, null), TRUE, "An expanded rigsuit refused the health readout module.")
	TEST_ASSERT_EQUAL(suit.install_module(tank, null), TRUE, "An expanded rigsuit refused the tank refiller module.")
	TEST_ASSERT_EQUAL(suit.install_module(plasma, null), TRUE, "An expanded rigsuit refused the plasma sealant module.")
	TEST_ASSERT_EQUAL(suit.install_module(emp, null), TRUE, "An expanded rigsuit refused the EMP shield module.")
	TEST_ASSERT_EQUAL(suit.install_module(rad, null), TRUE, "An expanded rigsuit refused the advanced radiation shield.")
	TEST_ASSERT_EQUAL(suit.install_module(overdrive, null), TRUE, "An expanded rigsuit refused the overdrive.")

	var/refusal = expander.uninstall_refusal(suit)
	TEST_ASSERT(istext(refusal), "The expansion module gives no reason to refuse a removal that would overflow the suit.")
	TEST_ASSERT(findtext(refusal, "cannot lose") > 0, "The expansion module's refusal does not say the suit cannot lose it: [refusal]")
	TEST_ASSERT(findtext(refusal, "capacity, and it would only have") > 0, "The expansion module's refusal does not compare the capacity needed with what would be left: [refusal]")

//The machine screens the queue before the sequence starts, so a modifier with
//nothing installable and no cell to offer bails out without the show.
/datum/unit_test/rig_modules/suit_modifier_precheck_aborts_when_nothing_fits/start()
	var/obj/item/clothing/suit/space/rig/suit = make_suit()
	var/mob/living/carbon/human/user = make_human()
	var/obj/item/rig_module/speed_boost/overdrive/overdrive = make_module(/obj/item/rig_module/speed_boost/overdrive)
	var/obj/item/rig_module/health_readout/health = make_module(/obj/item/rig_module/health_readout)
	var/obj/item/rig_module/tank_refiller/tank = make_module(/obj/item/rig_module/tank_refiller)
	var/obj/item/rig_module/plasma_proof/plasma = make_module(/obj/item/rig_module/plasma_proof)
	var/obj/item/rig_module/emp_shield/emp = make_module(/obj/item/rig_module/emp_shield)

	TEST_ASSERT_EQUAL(suit.install_module(health, null), TRUE, "A plain rigsuit refused the health readout module.")
	TEST_ASSERT_EQUAL(suit.install_module(tank, null), TRUE, "A plain rigsuit refused the tank refiller module.")
	TEST_ASSERT_EQUAL(suit.install_module(plasma, null), TRUE, "A plain rigsuit refused the plasma sealant module.")
	TEST_ASSERT_EQUAL(suit.install_module(emp, null), TRUE, "A plain rigsuit refused the EMP shield module.")
	TEST_ASSERT(istext(suit.install_refusal(overdrive)), "The overdrive still fits the nearly full suit, so this test no longer checks a queue where nothing fits.") //Nothing fits any more

	user.equip_to_slot_or_del(suit, slot_wear_suit)
	TEST_ASSERT(user.is_wearing_item(suit, slot_wear_suit), "A human could not put on the rigsuit.")
	var/obj/machinery/suit_modifier/machine = allocate(/obj/machinery/suit_modifier)
	machine.modules_to_install.Add(overdrive)
	machine.activated = TRUE
	machine.lock_atom(user)
	TEST_ASSERT_EQUAL(user.locked_to, machine, "The suit modifier did not lock the human in.")

	var/list/installing = machine.prepare_module_installation(suit, user)
	TEST_ASSERT_EQUAL(installing.len, 0, "The suit modifier queued a module that does not fit the suit.")
	TEST_ASSERT_EQUAL(machine.activated, FALSE, "The suit modifier stayed active with nothing to install and no cell to offer.")
	TEST_ASSERT_NULL(user.locked_to, "The suit modifier kept the human locked in with nothing to install and no cell to offer.")
	TEST_ASSERT(!(overdrive in suit.modules), "The suit modifier installed a module that does not fit the suit.")
	TEST_ASSERT_EQUAL(suit.modules.len, 4, "The suit modifier changed the suit's modules with nothing to install.")

/datum/unit_test/rig_modules/lead_lined_rig_keeps_slowdown_across_reseal_and_speed_toggle/start()
	var/obj/item/clothing/suit/space/rig/mining/suit = make_suit(/obj/item/clothing/suit/space/rig/mining)
	var/mob/living/carbon/human/user = make_human()
	var/obj/item/device/modkit/suitradshielding/kit = allocate(/obj/item/device/modkit/suitradshielding)
	var/original_slowdown = suit.slowdown

	TEST_ASSERT_EQUAL(user.put_in_hands(kit), TRUE, "A human could not pick up the lead shielding modkit.")
	kit.on_modify(suit, user)

	var/lead_slowdown = suit.slowdown
	TEST_ASSERT(lead_slowdown > original_slowdown, "Applying lead radiation shielding did not raise the rigsuit's slowdown.")
	TEST_ASSERT_EQUAL(suit.base_slowdown, lead_slowdown, "Applying lead radiation shielding did not raise the rigsuit's base_slowdown.")

	suit.recalculate_slowdown()
	TEST_ASSERT_EQUAL(suit.slowdown, lead_slowdown, "recalculate_slowdown() wiped the lead radiation shielding slowdown penalty.")

	var/obj/item/rig_module/speed_boost/overdrive/overdrive = make_module(/obj/item/rig_module/speed_boost/overdrive)
	TEST_ASSERT_EQUAL(suit.install_module(overdrive, null), TRUE, "A lead-lined mining rigsuit refused the overdrive.")
	overdrive.activate()
	TEST_ASSERT_EQUAL(suit.slowdown, NO_SLOWDOWN, "Active overdrive did not remove slowdown on a lead-lined rigsuit.")
	overdrive.deactivate()
	TEST_ASSERT_EQUAL(suit.slowdown, lead_slowdown, "Deactivating overdrive did not restore the lead-lined slowdown penalty.")

/datum/unit_test/rig_modules/over_capacity_suit_clamps_free_and_allows_expander/start()
	var/obj/item/clothing/suit/space/rig/suit = make_suit()
	var/obj/item/rig_module/expansion/expander = make_module(/obj/item/rig_module/expansion)
	var/obj/item/rig_module/rig_test/heavy = make_module(/obj/item/rig_module/rig_test/heavy)

	TEST_ASSERT_EQUAL(suit.install_module(expander, null), TRUE, "An empty rigsuit refused the expansion module.")
	TEST_ASSERT_EQUAL(suit.install_module(heavy, null), TRUE, "An expanded rigsuit refused the heavy test module.")
	qdel(expander)

	TEST_ASSERT(suit.get_complexity_used() > suit.complexity_max, "Deleting the expander did not leave the suit over capacity.")
	var/obj/item/rig_module/health_readout/health = make_module(/obj/item/rig_module/health_readout)
	var/refusal = suit.install_refusal(health)
	TEST_ASSERT(istext(refusal), "An over-capacity suit did not refuse a non-zero-cost module.")
	TEST_ASSERT(findtext(refusal, "0 free"), "An over-capacity suit reported negative free capacity: [refusal]")

	var/obj/item/rig_module/expansion/replacement = make_module(/obj/item/rig_module/expansion)
	TEST_ASSERT_NULL(suit.install_refusal(replacement), "An over-capacity suit refused a zero-cost replacement expander.")
	TEST_ASSERT_EQUAL(suit.install_module(replacement, null), TRUE, "An over-capacity suit could not install a replacement expander.")

/datum/unit_test/rig_modules/install_guards_reject_qdeleted_and_other_rig_modules/start()
	var/obj/item/clothing/suit/space/rig/suit_a = make_suit()
	var/obj/item/clothing/suit/space/rig/suit_b = make_suit()
	var/obj/item/rig_module/rig_test/module = make_module()
	var/obj/item/rig_module/rig_test/deleted = make_module()
	qdel(deleted)

	TEST_ASSERT(istext(suit_a.install_refusal(deleted)), "install_refusal() allowed a qdeleted module.")
	TEST_ASSERT_EQUAL(suit_a.install_module(deleted, null, TRUE), FALSE, "install_module() installed a qdeleted module.")

	TEST_ASSERT_EQUAL(suit_a.install_module(module, null), TRUE, "Suit A refused a fresh test module.")
	TEST_ASSERT(istext(suit_b.install_refusal(module)), "install_refusal() allowed a module already installed in another suit.")
	TEST_ASSERT_EQUAL(suit_b.install_module(module, null, TRUE), FALSE, "install_module() stole a module already installed in another suit.")
	TEST_ASSERT_EQUAL(module.rig, suit_a, "Failed cross-suit install corrupted the module's rig reference.")

/datum/unit_test/rig_modules/suit_modifier_precheck_projects_expander_and_conflicts/start()
	var/obj/item/clothing/suit/space/rig/suit = make_suit()
	var/mob/living/carbon/human/user = make_human()
	var/obj/item/rig_module/health_readout/health = make_module(/obj/item/rig_module/health_readout)
	var/obj/item/rig_module/tank_refiller/tank = make_module(/obj/item/rig_module/tank_refiller)
	var/obj/item/rig_module/plasma_proof/plasma = make_module(/obj/item/rig_module/plasma_proof)
	var/obj/item/rig_module/emp_shield/emp = make_module(/obj/item/rig_module/emp_shield)

	TEST_ASSERT_EQUAL(suit.install_module(health, null), TRUE, "A plain rigsuit refused the health readout module.")
	TEST_ASSERT_EQUAL(suit.install_module(tank, null), TRUE, "A plain rigsuit refused the tank refiller module.")
	TEST_ASSERT_EQUAL(suit.install_module(plasma, null), TRUE, "A plain rigsuit refused the plasma sealant module.")
	TEST_ASSERT_EQUAL(suit.install_module(emp, null), TRUE, "A plain rigsuit refused the EMP shield module.")

	user.equip_to_slot_or_del(suit, slot_wear_suit)
	var/obj/machinery/suit_modifier/machine = allocate(/obj/machinery/suit_modifier)
	var/obj/item/rig_module/speed_boost/overdrive/overdrive = make_module(/obj/item/rig_module/speed_boost/overdrive)
	var/obj/item/rig_module/speed_boost/speed = make_module(/obj/item/rig_module/speed_boost)
	var/obj/item/rig_module/expansion/expander = make_module(/obj/item/rig_module/expansion)
	var/obj/item/rig_module/expansion/expander_dup = make_module(/obj/item/rig_module/expansion)

	//Queue overdrive BEFORE expander plus a conflicting speed module and a
	//duplicate expander: expander must be ordered first, overdrive accepted,
	//and both the conflicting speed module and duplicate expander rejected.
	machine.modules_to_install.Add(overdrive, speed, expander, expander_dup)
	machine.activated = TRUE
	machine.lock_atom(user)

	var/list/installing = machine.prepare_module_installation(suit, user)
	TEST_ASSERT_EQUAL(installing.len, 2, "Projected precheck did not accept exactly the expander and overdrive.")
	TEST_ASSERT_EQUAL(installing[1], expander, "Projected precheck did not order the capacity expander first.")
	TEST_ASSERT_EQUAL(installing[2], overdrive, "Projected precheck did not accept overdrive after the projected expander.")
	TEST_ASSERT(!(speed in installing), "Projected precheck accepted a speed module incompatible with queued overdrive.")
	TEST_ASSERT(!(expander_dup in installing), "Projected precheck accepted a duplicate expander in the same queue.")

#undef RIG_MODULE_COST_TEST_HEAVY
