// Rigsuit module complexity budget, install/uninstall lifecycle and the
// legacy loadout balance guard.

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
	complexity = RIG_CAPACITY_ADVANCED

/datum/unit_test/rig_modules/start()

/datum/unit_test/rig_modules/proc/make_suit()
	return new /obj/item/clothing/suit/space/rig(run_loc_bottom_left)

/datum/unit_test/rig_modules/proc/make_module(var/module_type = /obj/item/rig_module/rig_test)
	return new module_type(run_loc_bottom_left)

/datum/unit_test/rig_modules/proc/make_human()
	return new /mob/living/carbon/human(run_loc_bottom_left)

/datum/unit_test/rig_modules/proc/legacy_module_types()
	return list(
		/obj/item/rig_module/health_readout,
		/obj/item/rig_module/tank_refiller,
		/obj/item/rig_module/speed_boost,
		/obj/item/rig_module/plasma_proof,
		/obj/item/rig_module/emp_shield,
		/obj/item/rig_module/rad_shield/adv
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

/datum/unit_test/rig_modules/over_budget_install_is_refused/start()
	var/obj/item/clothing/suit/space/rig/suit = make_suit()
	var/obj/item/rig_module/rig_test/heavy = make_module(/obj/item/rig_module/rig_test/heavy)

	assert_eq(suit.get_complexity_used(), 0)
	assert_eq(suit.can_install_module(heavy, null, FALSE), FALSE)
	assert_eq(suit.install_module(heavy, null), FALSE)
	assert_eq((heavy in suit.modules), FALSE)
	assert_eq(heavy.rig, null)
	assert_eq(suit.get_complexity_used(), 0)

/datum/unit_test/rig_modules/duplicate_install_is_refused_unless_redundant/start()
	var/obj/item/clothing/suit/space/rig/suit = make_suit()
	var/obj/item/rig_module/rig_test/first = make_module()
	var/obj/item/rig_module/rig_test/second = make_module()

	assert_eq(suit.install_module(first, null), TRUE)
	assert_eq(suit.install_module(second, null), FALSE)

	second.redundant = TRUE
	assert_eq(suit.install_module(second, null), TRUE)
	assert_eq(suit.modules.len, 2)

/datum/unit_test/rig_modules/incompatible_modules_are_refused_both_ways/start()
	var/obj/item/clothing/suit/space/rig/suit = make_suit()
	var/obj/item/rig_module/rig_test/plain = make_module()
	var/obj/item/rig_module/rig_test/incompatible = make_module(/obj/item/rig_module/rig_test/incompatible)

	assert_eq(suit.install_module(plain, null), TRUE)
	assert_eq(suit.install_module(incompatible, null), FALSE)

	var/obj/item/clothing/suit/space/rig/other_suit = make_suit()
	incompatible.loc = other_suit
	assert_eq(other_suit.install_module(incompatible, null), TRUE)
	assert_eq(other_suit.install_module(plain, null), FALSE)

/datum/unit_test/rig_modules/radiation_shields_are_incompatible/start()
	var/obj/item/clothing/suit/space/rig/suit = make_suit()
	var/obj/item/rig_module/rad_shield/basic = make_module(/obj/item/rig_module/rad_shield)
	var/obj/item/rig_module/rad_shield/adv/advanced = make_module(/obj/item/rig_module/rad_shield/adv)

	assert_eq(suit.install_module(basic, null), TRUE)
	assert_eq(suit.install_module(advanced, null), FALSE)

	var/obj/item/clothing/suit/space/rig/other_suit = make_suit()
	assert_eq(other_suit.install_module(advanced, null), TRUE)
	assert_eq(other_suit.install_module(basic, null), FALSE)

/datum/unit_test/rig_modules/destroying_a_module_uninstalls_it/start()
	var/obj/item/clothing/suit/space/rig/suit = make_suit()
	var/obj/item/rig_module/rig_test/module = make_module()

	assert_eq(suit.install_module(module, null), TRUE)
	qdel(module)

	assert_eq(suit.modules.len, 0)
	assert_eq(module.uninstalled_calls, 1)
	assert_eq(module.rig, null)

/datum/unit_test/rig_modules/destroying_the_suit_uninstalls_its_modules/start()
	var/obj/item/clothing/suit/space/rig/suit = make_suit()
	var/obj/item/rig_module/rig_test/module = make_module()

	assert_eq(suit.install_module(module, null), TRUE)
	//Call Destroy directly: QDEL_LIST_NULL() would null the list before we can
	//inspect it, and this is the exact hook the real destruction path runs.
	suit.Destroy()

	assert_eq(suit.modules.len, 0)
	assert_eq(module.uninstalled_calls, 1)
	assert_eq(module.rig, null)
	//The suit deletes the modules it uninstalled instead of leaking them.
	assert_eq(module.gcDestroyed != null, TRUE)

/datum/unit_test/rig_modules/complexity_used_ignores_deleted_modules/start()
	var/obj/item/clothing/suit/space/rig/suit = make_suit()
	var/obj/item/rig_module/rig_test/installed_module = make_module()
	assert_eq(suit.install_module(installed_module, null), TRUE)

	var/obj/item/rig_module/rig_test/orphan = make_module()
	suit.modules.Add(orphan)
	qdel(orphan)

	assert_eq(suit.get_complexity_used(), installed_module.complexity)

/datum/unit_test/rig_modules/preset_loadouts_fit_their_budget/start()
	for(var/suit_type in subtypesof(/obj/item/clothing/suit/space/rig))
		var/obj/item/clothing/suit/space/rig/suit = new suit_type(run_loc_bottom_left)
		assert_eq(suit.get_complexity_used() <= suit.complexity_max, TRUE)
		qdel(suit)

/datum/unit_test/rig_modules/full_legacy_buildable_set_fits_every_suit/start()
	var/total = 0
	for(var/module_type in legacy_module_types())
		var/obj/item/rig_module/module = new module_type(run_loc_bottom_left)
		total += module.complexity
		qdel(module)

	assert_eq(total, RIG_MODULE_COST_LEGACY_SET)

	for(var/suit_type in subtypesof(/obj/item/clothing/suit/space/rig))
		var/obj/item/clothing/suit/space/rig/suit = new suit_type(run_loc_bottom_left)
		assert_eq(total <= suit.complexity_max, TRUE)
		qdel(suit)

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

/datum/unit_test/rig_modules/overdrive_draws_its_power/start()
	var/obj/item/clothing/suit/space/rig/suit = make_suit()
	var/mob/living/carbon/human/wearer = new(run_loc_bottom_left)
	var/obj/item/rig_module/speed_boost/overdrive/overdrive = make_module(/obj/item/rig_module/speed_boost/overdrive)
	suit.wearer = wearer
	suit.cell.charge = 1000

	assert_eq(suit.install_module(overdrive, null), TRUE)
	overdrive.activate()
	assert_eq(overdrive.get_power_usage(), RIG_OVERDRIVE_POWER_USAGE)

	suit.process_rig_modules()
	assert_eq(suit.cell.charge, 1000 - RIG_OVERDRIVE_POWER_USAGE)

/datum/unit_test/rig_modules/overdrive_and_the_mild_speed_module_are_incompatible/start()
	var/obj/item/clothing/suit/space/rig/suit = make_suit()
	var/obj/item/rig_module/speed_boost/speed = make_module(/obj/item/rig_module/speed_boost)
	var/obj/item/rig_module/speed_boost/overdrive/overdrive = make_module(/obj/item/rig_module/speed_boost/overdrive)

	assert_eq(suit.install_module(speed, null), TRUE)
	assert_eq(suit.install_module(overdrive, null), FALSE)

	var/obj/item/clothing/suit/space/rig/other_suit = make_suit()
	assert_eq(other_suit.install_module(overdrive, null), TRUE)
	assert_eq(other_suit.install_module(speed, null), FALSE)

/datum/unit_test/rig_modules/expansion_raises_the_capacity/start()
	var/obj/item/clothing/suit/space/rig/suit = make_suit()
	var/obj/item/rig_module/expansion/expander = make_module(/obj/item/rig_module/expansion)
	var/base_max = suit.complexity_max

	assert_eq(suit.install_module(expander, null), TRUE)
	assert_eq(suit.complexity_max, base_max + RIG_EXPANSION_CAPACITY)
	assert_eq(suit.get_complexity_used(), 0)

	assert_eq(suit.uninstall_module(expander, null), TRUE)
	assert_eq(suit.complexity_max, base_max)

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
	assert_eq(suit.can_install_module(expander, null, FALSE), FALSE)
	assert_eq(suit.uninstall_module(expander, null), FALSE)
	assert_eq(suit.complexity_max, boosted_max)
	assert_eq((expander in suit.modules), TRUE)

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

/datum/unit_test/rig_modules/expansion_cannot_be_installed_twice/start()
	var/obj/item/clothing/suit/space/rig/suit = make_suit()
	var/obj/item/rig_module/expansion/first = make_module(/obj/item/rig_module/expansion)
	var/obj/item/rig_module/expansion/second = make_module(/obj/item/rig_module/expansion)
	var/base_max = suit.complexity_max

	assert_eq(suit.install_module(first, null), TRUE)
	assert_eq(suit.install_module(second, null), FALSE)
	assert_eq(suit.complexity_max, base_max + RIG_EXPANSION_CAPACITY)

/datum/unit_test/rig_modules/expansion_makes_room_for_a_heavy_module/start()
	var/obj/item/clothing/suit/space/rig/suit = make_suit()
	var/obj/item/rig_module/expansion/expander = make_module(/obj/item/rig_module/expansion)
	var/obj/item/rig_module/rig_test/heavy = make_module(/obj/item/rig_module/rig_test/heavy)

	assert_eq(suit.install_module(heavy, null), FALSE)
	assert_eq(suit.install_module(expander, null), TRUE)
	assert_eq(suit.install_module(heavy, null), TRUE)

/datum/unit_test/rig_modules/radial_menu_still_lists_modules/start()
	var/obj/item/clothing/suit/space/rig/suit = make_suit()
	var/obj/item/rig_module/speed_boost/overdrive/overdrive = make_module(/obj/item/rig_module/speed_boost/overdrive)
	var/obj/item/rig_module/expansion/expander = make_module(/obj/item/rig_module/expansion)

	assert_eq(suit.install_module(overdrive, null), TRUE)
	assert_eq(suit.install_module(expander, null), TRUE)

	var/list/choices = suit.get_module_radial_choices()
	assert_eq(choices.len, 2)
	assert_eq(choices[1][1], overdrive)
	assert_eq(choices[2][1], expander)
	assert_eq(choices[2][5], TRUE) //Passive modules are still shown, but locked.
	assert_eq(findtext(choices[2][3], "passive") > 0, TRUE)

/datum/unit_test/rig_modules/equip_hooks_are_called/start()
	var/obj/item/clothing/suit/space/rig/suit = make_suit()
	var/mob/living/carbon/human/wearer = new(run_loc_bottom_left)
	var/obj/item/rig_module/rig_test/module = make_module()

	assert_eq(suit.install_module(module, null), TRUE)
	suit.equipped(wearer, slot_wear_suit)
	assert_eq(module.on_equip_calls, 1)

	suit.unequipped(wearer, slot_wear_suit)
	assert_eq(module.on_unequip_calls, 1)

// Field installation: crowbar panel, hands, worn refusals.

/datum/unit_test/rig_modules/crowbar_toggles_the_panel_and_worn_suits_refuse/start()
	var/obj/item/clothing/suit/space/rig/suit = make_suit()
	var/mob/living/carbon/human/user = make_human()
	var/obj/item/tool/crowbar/crowbar = new(run_loc_bottom_left)

	assert_eq(suit.panel_open, FALSE)
	assert_eq(suit.attackby(crowbar, user), TRUE)
	assert_eq(suit.panel_open, TRUE)
	assert_eq(suit.attackby(crowbar, user), TRUE)
	assert_eq(suit.panel_open, FALSE)

	suit.wearer = user
	assert_eq(suit.attackby(crowbar, user), TRUE)
	assert_eq(suit.panel_open, FALSE)

/datum/unit_test/rig_modules/field_install_takes_the_module_out_of_the_hand/start()
	var/obj/item/clothing/suit/space/rig/suit = make_suit()
	var/mob/living/carbon/human/user = make_human()
	var/obj/item/rig_module/rig_test/module = make_module()
	suit.panel_open = TRUE

	assert_eq(user.put_in_hands(module), TRUE)
	assert_eq(user.get_active_hand(), module)
	assert_eq(suit.attackby(module, user), TRUE)

	assert_eq((module in suit.modules), TRUE)
	assert_eq(module.rig, suit)
	assert_eq(module.loc, suit)
	assert_eq(user.get_active_hand(), null)
	assert_eq((module in user.held_items), FALSE)

	//With a clean hand there is nothing to install into a second suit.
	var/obj/item/clothing/suit/space/rig/second_suit = make_suit()
	second_suit.panel_open = TRUE
	assert_eq(user.get_active_hand(), null)
	assert_eq(second_suit.modules.len, 0)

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

/datum/unit_test/rig_modules/field_install_is_refused_on_a_worn_suit/start()
	var/obj/item/clothing/suit/space/rig/suit = make_suit()
	var/mob/living/carbon/human/user = make_human()
	var/obj/item/rig_module/rig_test/module = make_module()
	suit.panel_open = TRUE
	suit.wearer = user

	assert_eq(user.put_in_hands(module), TRUE)
	assert_eq(suit.attackby(module, user), TRUE)
	assert_eq((module in suit.modules), FALSE)
	assert_eq(module.rig, null)
	assert_eq(user.get_active_hand(), module)
	assert_eq((module in user.held_items), TRUE)

/datum/unit_test/rig_modules/field_install_refusal_keeps_the_module_in_hand/start()
	var/obj/item/clothing/suit/space/rig/suit = make_suit()
	var/mob/living/carbon/human/user = make_human()
	var/obj/item/rig_module/rig_test/heavy = make_module(/obj/item/rig_module/rig_test/heavy)
	suit.panel_open = TRUE

	assert_eq(user.put_in_hands(heavy), TRUE)
	assert_eq(suit.attackby(heavy, user), TRUE)
	assert_eq((heavy in suit.modules), FALSE)
	assert_eq(user.get_active_hand(), heavy)
	assert_eq(heavy.loc, user)

/datum/unit_test/rig_modules/screwdriver_removal_puts_the_module_in_the_hand/start()
	var/obj/item/clothing/suit/space/rig/suit = make_suit()
	var/mob/living/carbon/human/user = make_human()
	var/obj/item/rig_module/rig_test/module = make_module()
	var/obj/item/tool/screwdriver/screwdriver = new(run_loc_bottom_left)
	suit.panel_open = TRUE

	assert_eq(suit.install_module(module, null), TRUE)
	//This is exactly the call the screwdriver branch makes after its prompt.
	assert_eq(suit.uninstall_module(module, user), TRUE)
	assert_eq(module.loc, user)
	assert_eq(user.get_active_hand(), module)
	assert_eq((module in user.held_items), TRUE)

	//Worn suits refuse the screwdriver branch outright.
	assert_eq(suit.install_module(module, null), TRUE)
	suit.wearer = user
	assert_eq(suit.attackby(screwdriver, user), TRUE)
	assert_eq((module in suit.modules), TRUE)

// Monster-hide reinforcement parity: attackby must fall through for hides and
// module work must never touch the reinforced appearance or armor.

/datum/unit_test/rig_modules/attackby_falls_through_for_goliath_hides/start()
	var/obj/item/clothing/suit/space/rig/mining/suit = new(run_loc_bottom_left)
	var/mob/living/carbon/human/user = new(run_loc_bottom_left)
	var/obj/item/asteroid/goliath_hide/hide = new(run_loc_bottom_left)

	assert_eq(!suit.attackby(hide, user), TRUE)
	hide.afterattack(suit, user, 1)
	assert_eq(suit.hidecount, 1)
	assert_eq(suit.armor["melee"], 50)
	assert_eq(suit.name, "reinforced mining hardsuit")
	assert_eq(suit.icon_state, "rig-mining_goliath1")
	assert_eq(suit._color, "mining_goliath1")

/datum/unit_test/rig_modules/attackby_falls_through_for_hides_with_the_panel_open/start()
	var/obj/item/clothing/suit/space/rig/mining/suit = new(run_loc_bottom_left)
	var/mob/living/carbon/human/user = new(run_loc_bottom_left)
	var/obj/item/asteroid/goliath_hide/hide = new(run_loc_bottom_left)
	suit.panel_open = TRUE

	assert_eq(!suit.attackby(hide, user), TRUE)
	hide.afterattack(suit, user, 1)
	assert_eq(suit.hidecount, 1)
	assert_eq(suit.armor["melee"], 50)
	assert_eq(suit.name, "reinforced mining hardsuit")
	assert_eq(suit.icon_state, "rig-mining_goliath1")

/datum/unit_test/rig_modules/attackby_falls_through_for_hivelord_and_basilisk_hides/start()
	var/obj/item/clothing/suit/space/rig/mining/suit = new(run_loc_bottom_left)
	var/mob/living/carbon/human/user = new(run_loc_bottom_left)
	var/obj/item/asteroid/hivelord_core/hivelord = new(run_loc_bottom_left)

	assert_eq(!suit.attackby(hivelord, user), TRUE)
	hivelord.afterattack(suit, user, 1)
	assert_eq(suit.hidecount, 1)
	assert_eq(suit.armor["rad"], 20)
	assert_eq(suit.name, "reinforced mining hardsuit")
	assert_eq(suit.icon_state, "rig-mining_hivelord1")

	var/obj/item/clothing/suit/space/rig/mining/other_suit = new(run_loc_bottom_left)
	var/obj/item/asteroid/basilisk_hide/basilisk = new(run_loc_bottom_left)

	assert_eq(!other_suit.attackby(basilisk, user), TRUE)
	basilisk.afterattack(other_suit, user, 1)
	assert_eq(other_suit.hidecount, 1)
	assert_eq(other_suit.armor["laser"], 25)
	assert_eq(other_suit.name, "reinforced mining hardsuit")
	assert_eq(other_suit.icon_state, "rig-mining_basilisk1")

/datum/unit_test/rig_modules/module_work_does_not_reset_hide_reinforcement/start()
	var/obj/item/clothing/suit/space/rig/mining/suit = new(run_loc_bottom_left)
	var/mob/living/carbon/human/user = new(run_loc_bottom_left)
	var/obj/item/asteroid/goliath_hide/hide = new(run_loc_bottom_left)
	hide.afterattack(suit, user, 1)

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
