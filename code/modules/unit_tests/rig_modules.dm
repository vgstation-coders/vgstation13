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

/datum/unit_test/rig_modules
	//Everything a test spawns, so no module, human or hide outlives it and no
	//suit is left in processing_objects.
	var/list/created_atoms = list()

/datum/unit_test/rig_modules/proc/track(var/atom/A)
	created_atoms += A
	return A

/datum/unit_test/rig_modules/proc/cleanup()
	for(var/atom/A in created_atoms)
		if(!QDELETED(A))
			qdel(A)
	created_atoms = list()

/datum/unit_test/rig_modules/start()

/datum/unit_test/rig_modules/proc/make_suit(var/suit_type = /obj/item/clothing/suit/space/rig)
	return track(new suit_type(run_loc_bottom_left))

/datum/unit_test/rig_modules/proc/make_module(var/module_type = /obj/item/rig_module/rig_test)
	return track(new module_type(run_loc_bottom_left))

/datum/unit_test/rig_modules/proc/make_human()
	return track(new /mob/living/carbon/human(run_loc_bottom_left))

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

	assert_eq(suit.install_module(module, null), TRUE)
	assert_eq((module in suit.modules), TRUE)
	assert_eq(module.rig, suit)
	assert_eq(module.loc, suit)
	assert_eq(module.installed_calls, 1)
	assert_eq(suit.get_complexity_used(), module.complexity)

	assert_eq(suit.uninstall_module(module, null), TRUE)
	assert_eq((module in suit.modules), FALSE)
	assert_eq(module.rig, null)
	assert_eq(module.uninstalled_calls, 1)
	assert_eq(module.uninstalled_from, suit)
	assert_eq(suit.get_complexity_used(), 0)
	cleanup()

/datum/unit_test/rig_modules/over_budget_install_is_refused/start()
	var/obj/item/clothing/suit/space/rig/suit = make_suit()
	var/obj/item/rig_module/rig_test/heavy = make_module(/obj/item/rig_module/rig_test/heavy)

	assert_eq(suit.get_complexity_used(), 0)
	assert_eq(suit.can_install_module(heavy, null, FALSE), FALSE)
	assert_eq(suit.install_module(heavy, null), FALSE)
	assert_eq((heavy in suit.modules), FALSE)
	assert_eq(heavy.rig, null)
	assert_eq(suit.get_complexity_used(), 0)
	cleanup()

//A module that would fit a bigger suit must still be refused when what is
//left on this one (no expander) is smaller than its cost.
/datum/unit_test/rig_modules/over_remaining_capacity_install_is_refused/start()
	var/obj/item/clothing/suit/space/rig/suit = make_suit()
	var/obj/item/rig_module/health_readout/health = make_module(/obj/item/rig_module/health_readout)
	var/obj/item/rig_module/tank_refiller/tank = make_module(/obj/item/rig_module/tank_refiller)
	var/obj/item/rig_module/plasma_proof/plasma = make_module(/obj/item/rig_module/plasma_proof)
	var/obj/item/rig_module/emp_shield/emp = make_module(/obj/item/rig_module/emp_shield)
	var/obj/item/rig_module/speed_boost/overdrive/overdrive = make_module(/obj/item/rig_module/speed_boost/overdrive)

	assert_eq(suit.install_module(health, null), TRUE)
	assert_eq(suit.install_module(tank, null), TRUE)
	assert_eq(suit.install_module(plasma, null), TRUE)
	assert_eq(suit.install_module(emp, null), TRUE)

	var/used = suit.get_complexity_used()
	assert_eq(used < suit.complexity_max, TRUE) //There is room, just not enough
	assert_eq(overdrive.complexity > suit.complexity_max - used, TRUE)
	assert_eq(suit.can_install_module(overdrive, null, FALSE), FALSE)
	assert_eq(suit.install_module(overdrive, null), FALSE)
	assert_eq(suit.get_complexity_used(), used)
	assert_eq((overdrive in suit.modules), FALSE)
	assert_eq(overdrive.rig, null)
	cleanup()

/datum/unit_test/rig_modules/duplicate_install_is_refused_unless_redundant/start()
	var/obj/item/clothing/suit/space/rig/suit = make_suit()
	var/obj/item/rig_module/rig_test/first = make_module()
	var/obj/item/rig_module/rig_test/second = make_module()

	assert_eq(suit.install_module(first, null), TRUE)
	assert_eq(suit.install_module(second, null), FALSE)

	second.redundant = TRUE
	assert_eq(suit.install_module(second, null), TRUE)
	assert_eq(suit.modules.len, 2)
	cleanup()

/datum/unit_test/rig_modules/incompatible_modules_are_refused_both_ways/start()
	var/obj/item/clothing/suit/space/rig/suit = make_suit()
	var/obj/item/rig_module/rig_test/plain = make_module()
	var/obj/item/rig_module/rig_test/incompatible = make_module(/obj/item/rig_module/rig_test/incompatible)

	assert_eq(suit.install_module(plain, null), TRUE)
	assert_eq(suit.install_module(incompatible, null), FALSE)
	assert_eq(findtext(suit.install_refusal(incompatible), "is incompatible with") > 0, TRUE)

	var/obj/item/clothing/suit/space/rig/other_suit = make_suit()
	incompatible.loc = other_suit
	assert_eq(other_suit.install_module(incompatible, null), TRUE)
	assert_eq(other_suit.install_module(plain, null), FALSE)
	assert_eq(findtext(other_suit.install_refusal(plain), "is incompatible with") > 0, TRUE)
	cleanup()

/datum/unit_test/rig_modules/radiation_shields_are_incompatible/start()
	var/obj/item/clothing/suit/space/rig/suit = make_suit()
	var/obj/item/rig_module/rad_shield/basic = make_module(/obj/item/rig_module/rad_shield)
	var/obj/item/rig_module/rad_shield/adv/advanced = make_module(/obj/item/rig_module/rad_shield/adv)

	assert_eq(suit.install_module(basic, null), TRUE)
	assert_eq(suit.install_module(advanced, null), FALSE)
	assert_eq(findtext(suit.install_refusal(advanced), "is incompatible with") > 0, TRUE)

	var/obj/item/clothing/suit/space/rig/other_suit = make_suit()
	assert_eq(other_suit.install_module(advanced, null), TRUE)
	assert_eq(other_suit.install_module(basic, null), FALSE)
	assert_eq(findtext(other_suit.install_refusal(basic), "is incompatible with") > 0, TRUE)
	cleanup()

/datum/unit_test/rig_modules/destroying_a_module_uninstalls_it/start()
	var/obj/item/clothing/suit/space/rig/suit = make_suit()
	var/obj/item/rig_module/rig_test/module = make_module()

	assert_eq(suit.install_module(module, null), TRUE)
	qdel(module)

	assert_eq(suit.modules.len, 0)
	assert_eq(module.uninstalled_calls, 1)
	assert_eq(module.rig, null)
	cleanup()

/datum/unit_test/rig_modules/destroying_the_suit_uninstalls_its_modules/start()
	var/obj/item/clothing/suit/space/rig/suit = make_suit()
	var/mob/living/carbon/human/wearer = make_human()
	var/obj/item/rig_module/rig_test/module = make_module()

	assert_eq(suit.install_module(module, null), TRUE)
	suit.wearer = wearer
	//Call Destroy directly: QDEL_LIST_NULL() would null the list before we can
	//inspect it, and this is the exact hook the real destruction path runs.
	suit.Destroy()

	assert_eq(suit.modules.len, 0)
	assert_eq((suit in processing_objects), FALSE)
	assert_eq(module.uninstalled_calls, 1)
	assert_eq(module.on_unequip_calls, 1) //A worn suit tells the module it is going away
	assert_eq(module.rig, null)
	//The suit deletes the modules it uninstalled instead of leaking them.
	assert_eq(module.gcDestroyed != null, TRUE)
	cleanup()

/datum/unit_test/rig_modules/complexity_used_ignores_deleted_modules/start()
	var/obj/item/clothing/suit/space/rig/suit = make_suit()
	var/obj/item/rig_module/rig_test/installed_module = make_module()
	assert_eq(suit.install_module(installed_module, null), TRUE)

	var/obj/item/rig_module/rig_test/orphan = make_module()
	suit.modules.Add(orphan)
	qdel(orphan)

	assert_eq(suit.get_complexity_used(), installed_module.complexity)
	cleanup()

/datum/unit_test/rig_modules/preset_loadouts_fit_their_budget/start()
	for(var/suit_type in subtypesof(/obj/item/clothing/suit/space/rig))
		var/obj/item/clothing/suit/space/rig/suit = make_suit(suit_type)
		assert_eq(suit.get_complexity_used() <= suit.complexity_max, TRUE)
		qdel(suit)
	cleanup()

/datum/unit_test/rig_modules/full_legacy_buildable_set_fits_every_suit/start()
	var/total = 0
	for(var/module_type in legacy_module_types())
		var/obj/item/rig_module/module = make_module(module_type)
		total += module.complexity
		qdel(module)

	assert_eq(total, RIG_MODULE_COST_LEGACY_SET)

	for(var/suit_type in subtypesof(/obj/item/clothing/suit/space/rig))
		var/obj/item/clothing/suit/space/rig/suit = make_suit(suit_type)
		assert_eq(total <= suit.complexity_max, TRUE)
		qdel(suit)
	cleanup()

//The same guard, but installed for real: every subtype must take the whole
//legacy buildable set through install_module(), with either radiation module.
/datum/unit_test/rig_modules/full_legacy_set_installs_on_every_suit/start()
	for(var/suit_type in subtypesof(/obj/item/clothing/suit/space/rig))
		for(var/rad_type in list(/obj/item/rig_module/rad_shield, /obj/item/rig_module/rad_shield/adv))
			var/obj/item/clothing/suit/space/rig/suit = make_suit(suit_type)
			//Start from the bare frame: preset modules would collide with the
			//set, and the set is what has to fit.
			for(var/obj/item/rig_module/preset in suit.modules.Copy())
				assert_eq(suit.uninstall_module(preset, null, TRUE), TRUE)

			for(var/module_type in legacy_module_types(rad_type))
				//A suit that spawns plasma sealed already has what the sealant
				//grants, so the module is legitimately refused there.
				if(module_type == /obj/item/rig_module/plasma_proof && (suit.clothing_flags & PLASMAGUARD))
					continue
				var/obj/item/rig_module/module = make_module(module_type)
				assert_eq(suit.install_module(module, null), TRUE)
			qdel(suit)
	cleanup()

/datum/unit_test/rig_modules/overdrive_sets_no_slowdown_and_restores_it/start()
	var/obj/item/clothing/suit/space/rig/suit = make_suit()
	var/obj/item/rig_module/speed_boost/overdrive/overdrive = make_module(/obj/item/rig_module/speed_boost/overdrive)
	var/base_slowdown = suit.slowdown

	assert_eq(suit.install_module(overdrive, null), TRUE)
	overdrive.activate()
	assert_eq(overdrive.activated, TRUE)
	assert_eq(suit.slowdown, NO_SLOWDOWN)

	overdrive.deactivate()
	assert_eq(overdrive.activated, FALSE)
	assert_eq(suit.slowdown, base_slowdown)

	overdrive.activate()
	assert_eq(suit.slowdown, NO_SLOWDOWN)
	assert_eq(suit.uninstall_module(overdrive, null), TRUE)
	assert_eq(suit.slowdown, base_slowdown)
	cleanup()

/datum/unit_test/rig_modules/overdrive_draws_its_power/start()
	var/obj/item/clothing/suit/space/rig/suit = make_suit()
	var/mob/living/carbon/human/wearer = make_human()
	var/obj/item/rig_module/speed_boost/overdrive/overdrive = make_module(/obj/item/rig_module/speed_boost/overdrive)
	suit.wearer = wearer
	suit.cell.charge = 1000

	assert_eq(suit.install_module(overdrive, null), TRUE)
	overdrive.activate()
	assert_eq(overdrive.get_power_usage(), RIG_OVERDRIVE_POWER_USAGE)

	suit.process_rig_modules()
	assert_eq(suit.cell.charge, 1000 - RIG_OVERDRIVE_POWER_USAGE)
	cleanup()

/datum/unit_test/rig_modules/overdrive_and_the_mild_speed_module_are_incompatible/start()
	var/obj/item/clothing/suit/space/rig/suit = make_suit()
	var/obj/item/rig_module/speed_boost/speed = make_module(/obj/item/rig_module/speed_boost)
	var/obj/item/rig_module/speed_boost/overdrive/overdrive = make_module(/obj/item/rig_module/speed_boost/overdrive)

	assert_eq(suit.install_module(speed, null), TRUE)
	assert_eq(suit.install_module(overdrive, null), FALSE)
	assert_eq(findtext(suit.install_refusal(overdrive), "is incompatible with") > 0, TRUE)

	var/obj/item/clothing/suit/space/rig/other_suit = make_suit()
	assert_eq(other_suit.install_module(overdrive, null), TRUE)
	assert_eq(other_suit.install_module(speed, null), FALSE)
	assert_eq(findtext(other_suit.install_refusal(speed), "is incompatible with") > 0, TRUE)
	cleanup()

/datum/unit_test/rig_modules/expansion_raises_the_capacity/start()
	var/obj/item/clothing/suit/space/rig/suit = make_suit()
	var/obj/item/rig_module/expansion/expander = make_module(/obj/item/rig_module/expansion)
	var/base_max = suit.complexity_max

	assert_eq(suit.install_module(expander, null), TRUE)
	assert_eq(suit.complexity_max, base_max + RIG_EXPANSION_CAPACITY)
	assert_eq(suit.get_complexity_used(), 0)

	assert_eq(suit.uninstall_module(expander, null), TRUE)
	assert_eq(suit.complexity_max, base_max)
	cleanup()

/datum/unit_test/rig_modules/expansion_removal_is_refused_when_it_would_overflow/start()
	var/obj/item/clothing/suit/space/rig/suit = make_suit()
	var/obj/item/rig_module/expansion/expander = make_module(/obj/item/rig_module/expansion)
	var/obj/item/rig_module/health_readout/health = make_module(/obj/item/rig_module/health_readout)
	var/obj/item/rig_module/tank_refiller/tank = make_module(/obj/item/rig_module/tank_refiller)
	var/obj/item/rig_module/plasma_proof/plasma = make_module(/obj/item/rig_module/plasma_proof)
	var/obj/item/rig_module/emp_shield/emp = make_module(/obj/item/rig_module/emp_shield)
	var/obj/item/rig_module/rad_shield/adv/rad = make_module(/obj/item/rig_module/rad_shield/adv)
	var/obj/item/rig_module/speed_boost/overdrive/overdrive = make_module(/obj/item/rig_module/speed_boost/overdrive)

	assert_eq(suit.install_module(expander, null), TRUE)
	assert_eq(suit.install_module(health, null), TRUE)
	assert_eq(suit.install_module(tank, null), TRUE)
	assert_eq(suit.install_module(plasma, null), TRUE)
	assert_eq(suit.install_module(emp, null), TRUE)
	assert_eq(suit.install_module(rad, null), TRUE)
	assert_eq(suit.install_module(overdrive, null), TRUE)

	var/boosted_max = suit.complexity_max
	assert_eq(suit.get_complexity_used() > boosted_max - RIG_EXPANSION_CAPACITY, TRUE) //Removing the expander would overflow
	assert_eq(suit.uninstall_module(expander, null), FALSE)
	assert_eq(suit.complexity_max, boosted_max)
	assert_eq((expander in suit.modules), TRUE)
	cleanup()

/datum/unit_test/rig_modules/expansion_removal_is_allowed_when_the_rest_fits/start()
	var/obj/item/clothing/suit/space/rig/suit = make_suit()
	var/obj/item/rig_module/expansion/expander = make_module(/obj/item/rig_module/expansion)
	var/obj/item/rig_module/health_readout/health = make_module(/obj/item/rig_module/health_readout)
	var/base_max = suit.complexity_max

	assert_eq(suit.install_module(expander, null), TRUE)
	assert_eq(suit.install_module(health, null), TRUE)
	assert_eq(suit.uninstall_module(expander, null), TRUE)
	assert_eq(suit.complexity_max, base_max)
	assert_eq((health in suit.modules), TRUE)
	assert_eq(suit.get_complexity_used(), health.complexity)
	cleanup()

/datum/unit_test/rig_modules/expansion_cannot_be_installed_twice/start()
	var/obj/item/clothing/suit/space/rig/suit = make_suit()
	var/obj/item/rig_module/expansion/first = make_module(/obj/item/rig_module/expansion)
	var/obj/item/rig_module/expansion/second = make_module(/obj/item/rig_module/expansion)
	var/base_max = suit.complexity_max

	assert_eq(suit.install_module(first, null), TRUE)
	assert_eq(suit.install_module(second, null), FALSE)
	assert_eq(suit.complexity_max, base_max + RIG_EXPANSION_CAPACITY)
	cleanup()

/datum/unit_test/rig_modules/expansion_makes_room_for_a_heavy_module/start()
	var/obj/item/clothing/suit/space/rig/suit = make_suit()
	var/obj/item/rig_module/expansion/expander = make_module(/obj/item/rig_module/expansion)
	var/obj/item/rig_module/rig_test/heavy = make_module(/obj/item/rig_module/rig_test/heavy)

	assert_eq(suit.install_module(heavy, null), FALSE)
	assert_eq(suit.install_module(expander, null), TRUE)
	assert_eq(suit.install_module(heavy, null), TRUE)
	cleanup()

/datum/unit_test/rig_modules/equip_hooks_are_called/start()
	var/obj/item/clothing/suit/space/rig/suit = make_suit()
	var/mob/living/carbon/human/wearer = make_human()
	var/obj/item/rig_module/rig_test/module = make_module()

	assert_eq(suit.install_module(module, null), TRUE)
	suit.equipped(wearer, slot_wear_suit)
	assert_eq(module.on_equip_calls, 1)

	suit.unequipped(wearer, slot_wear_suit)
	assert_eq(module.on_unequip_calls, 1)

	//Removing a module from a worn suit is an unequip for the module too.
	suit.equipped(wearer, slot_wear_suit)
	assert_eq(module.on_equip_calls, 2)
	assert_eq(suit.uninstall_module(module, null), TRUE)
	assert_eq(module.on_unequip_calls, 2)
	cleanup()

// Modules are only installed by spawn loadouts and the modification station;
// using one on a rig by hand must fall through to normal clothing handling.

/datum/unit_test/rig_modules/module_used_on_an_unworn_rig_does_not_install/start()
	var/obj/item/clothing/suit/space/rig/suit = make_suit()
	var/mob/living/carbon/human/user = make_human()
	var/obj/item/rig_module/rig_test/module = make_module()

	assert_eq(user.put_in_hands(module), TRUE)
	assert_eq(user.get_active_hand(), module)
	suit.attackby(module, user)

	assert_eq((module in suit.modules), FALSE)
	assert_eq(module.rig, null)
	assert_eq(user.get_active_hand(), module)
	assert_eq((module in user.held_items), TRUE)
	cleanup()

/datum/unit_test/rig_modules/install_module_itself_drops_a_held_module/start()
	var/obj/item/clothing/suit/space/rig/suit = make_suit()
	var/mob/living/carbon/human/user = make_human()
	var/obj/item/rig_module/rig_test/module = make_module()

	assert_eq(user.put_in_hands(module), TRUE)
	assert_eq(suit.install_module(module, null, TRUE), TRUE)
	assert_eq(user.get_active_hand(), null)
	assert_eq((module in user.held_items), FALSE)
	assert_eq(module.loc, suit)
	assert_eq(module.rig, suit)
	cleanup()

// Step-3-specific hide parity. The full hide/clothing matrix lives in
// hide_plating.dm; this only asserts that the module lifecycle does not reset
// plating. Hides apply through clothing attackby, modules through install/uninstall.

/datum/unit_test/rig_modules/module_work_does_not_reset_hide_reinforcement/start()
	var/obj/item/clothing/suit/space/rig/mining/suit = make_suit(/obj/item/clothing/suit/space/rig/mining)
	var/mob/living/carbon/human/user = make_human()
	var/obj/item/asteroid/goliath_hide/hide = track(new /obj/item/asteroid/goliath_hide(run_loc_bottom_left))
	assert_eq(suit.attackby(hide, user), TRUE)

	var/reinforced_name = suit.name
	var/reinforced_icon = suit.icon_state
	var/reinforced_color = suit._color
	var/reinforced_melee = suit.armor["melee"]

	var/obj/item/rig_module/health_readout/health = make_module(/obj/item/rig_module/health_readout)
	var/obj/item/rig_module/speed_boost/overdrive/overdrive = make_module(/obj/item/rig_module/speed_boost/overdrive)

	assert_eq(suit.install_module(health, null), TRUE)
	assert_eq(suit.install_module(overdrive, null), TRUE)
	overdrive.activate()
	overdrive.deactivate()
	assert_eq(suit.uninstall_module(overdrive, null), TRUE)
	assert_eq(suit.uninstall_module(health, null), TRUE)

	assert_eq(suit.hidecount, 1)
	assert_eq(suit.armor["melee"], reinforced_melee)
	assert_eq(suit.name, reinforced_name)
	assert_eq(suit.icon_state, reinforced_icon)
	assert_eq(suit._color, reinforced_color)
	cleanup()

//Reasons a suit or module gives for refusing, used by the suit modifier so it
//can say why instead of a generic line.

/datum/unit_test/rig_modules/install_refusal_reports_capacity/start()
	var/obj/item/clothing/suit/space/rig/suit = make_suit()
	var/obj/item/rig_module/speed_boost/overdrive/overdrive = make_module(/obj/item/rig_module/speed_boost/overdrive)
	var/obj/item/rig_module/health_readout/health = make_module(/obj/item/rig_module/health_readout)
	var/obj/item/rig_module/tank_refiller/tank = make_module(/obj/item/rig_module/tank_refiller)
	var/obj/item/rig_module/plasma_proof/plasma = make_module(/obj/item/rig_module/plasma_proof)
	var/obj/item/rig_module/emp_shield/emp = make_module(/obj/item/rig_module/emp_shield)

	assert_eq(suit.install_refusal(overdrive), null) //Still fits an empty suit

	assert_eq(suit.install_module(health, null), TRUE)
	assert_eq(suit.install_module(tank, null), TRUE)
	assert_eq(suit.install_module(plasma, null), TRUE)
	assert_eq(suit.install_module(emp, null), TRUE)

	var/reason = suit.install_refusal(overdrive)
	assert_eq(istext(reason), TRUE)
	assert_eq(findtext(reason, "has no room left for") > 0, TRUE)
	assert_eq(findtext(reason, "free") > 0, TRUE)

	reason = suit.install_refusal(health) //Duplicate rule still reports itself
	assert_eq(istext(reason), TRUE)
	assert_eq(findtext(reason, "already installed") > 0, TRUE)
	cleanup()

/datum/unit_test/rig_modules/uninstall_refusal_reports_the_expander_reason/start()
	var/obj/item/clothing/suit/space/rig/suit = make_suit()
	var/obj/item/rig_module/expansion/expander = make_module(/obj/item/rig_module/expansion)
	var/obj/item/rig_module/health_readout/health = make_module(/obj/item/rig_module/health_readout)
	var/obj/item/rig_module/tank_refiller/tank = make_module(/obj/item/rig_module/tank_refiller)
	var/obj/item/rig_module/plasma_proof/plasma = make_module(/obj/item/rig_module/plasma_proof)
	var/obj/item/rig_module/emp_shield/emp = make_module(/obj/item/rig_module/emp_shield)
	var/obj/item/rig_module/rad_shield/adv/rad = make_module(/obj/item/rig_module/rad_shield/adv)
	var/obj/item/rig_module/speed_boost/overdrive/overdrive = make_module(/obj/item/rig_module/speed_boost/overdrive)

	assert_eq(suit.install_module(expander, null), TRUE)
	assert_eq(expander.uninstall_refusal(suit), null) //Nothing to overflow yet

	assert_eq(suit.install_module(health, null), TRUE)
	assert_eq(suit.install_module(tank, null), TRUE)
	assert_eq(suit.install_module(plasma, null), TRUE)
	assert_eq(suit.install_module(emp, null), TRUE)
	assert_eq(suit.install_module(rad, null), TRUE)
	assert_eq(suit.install_module(overdrive, null), TRUE)

	var/reason = expander.uninstall_refusal(suit)
	assert_eq(istext(reason), TRUE)
	assert_eq(findtext(reason, "cannot lose") > 0, TRUE)
	assert_eq(findtext(reason, "capacity, and it would only have") > 0, TRUE)
	cleanup()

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

	assert_eq(suit.install_module(health, null), TRUE)
	assert_eq(suit.install_module(tank, null), TRUE)
	assert_eq(suit.install_module(plasma, null), TRUE)
	assert_eq(suit.install_module(emp, null), TRUE)
	assert_eq(istext(suit.install_refusal(overdrive)), TRUE) //Nothing fits any more

	user.equip_to_slot_or_del(suit, slot_wear_suit)
	assert_eq(user.is_wearing_item(suit, slot_wear_suit), TRUE)
	var/obj/machinery/suit_modifier/machine = track(new /obj/machinery/suit_modifier(run_loc_bottom_left))
	machine.modules_to_install.Add(overdrive)
	machine.activated = TRUE
	machine.lock_atom(user)
	assert_eq(user.locked_to, machine)

	var/list/installing = machine.prepare_module_installation(suit, user)
	assert_eq(installing.len, 0)
	assert_eq(machine.activated, FALSE)
	assert_eq(user.locked_to, null)
	assert_eq((overdrive in suit.modules), FALSE)
	assert_eq(suit.modules.len, 4)
	cleanup()

#undef RIG_MODULE_COST_TEST_HEAVY
