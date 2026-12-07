// Monster hide reinforcement parity.
//
// A hide is used on a piece of clothing exactly like a player does it: the
// clothing gets first refusal through attackby(), and only an unresolved click
// falls through to the item's afterattack(). That is the order in
// /mob/ClickOn() (code/_onclick/click.dm), so these tests keep passing whether
// the armour work lives in the hide's afterattack() or in the clothing's
// attackby().

/datum/unit_test/hide_plating/start()

// Spy for the generic /atom/movable/attackby hit (attack animation plus the
// bystander "has been hit by" message).
/mob/living/carbon/human/hide_plating_test_user
	var/attack_animation_played = FALSE

/mob/living/carbon/human/hide_plating_test_user/do_attack_animation(atom/target, atom/tool, var/icon/I)
	attack_animation_played = TRUE

/datum/unit_test/hide_plating/proc/new_user()
	return new /mob/living/carbon/human(run_loc_bottom_left)

/datum/unit_test/hide_plating/proc/new_clothing(var/object_type)
	return new object_type(run_loc_bottom_left)

/datum/unit_test/hide_plating/proc/new_hide(var/object_type)
	return new object_type(run_loc_bottom_left)

// Same control flow as /mob/ClickOn(): attackby() first, afterattack() only if
// nothing claimed the click and neither atom was deleted.
/datum/unit_test/hide_plating/proc/use_hide_on(var/atom/target, var/obj/item/asteroid/hide, var/mob/user)
	if(!target || !hide)
		return
	var/resolved = target.attackby(hide, user)
	if(!resolved && !QDELETED(hide) && !QDELETED(target))
		hide.afterattack(target, user, TRUE)

/datum/unit_test/hide_plating/proc/check(var/actual, var/expected, var/context)
	if(actual != expected)
		fail("[context]: expected [expected], got [actual]")

/datum/unit_test/hide_plating/proc/hide_suffix(var/hide_type)
	switch(hide_type)
		if(/obj/item/asteroid/goliath_hide)
			return "goliath"
		if(/obj/item/asteroid/hivelord_core)
			return "hivelord"
		if(/obj/item/asteroid/basilisk_hide)
			return "basilisk"

/datum/unit_test/hide_plating/proc/cleared_flags(var/hide_type)
	switch(hide_type)
		if(/obj/item/asteroid/goliath_hide)
			return HIVELORD_REINFORCEABLE|BASILISK_REINFORCEABLE
		if(/obj/item/asteroid/hivelord_core)
			return GOLIATH_REINFORCEABLE|BASILISK_REINFORCEABLE
		if(/obj/item/asteroid/basilisk_hide)
			return HIVELORD_REINFORCEABLE|GOLIATH_REINFORCEABLE

/datum/unit_test/hide_plating/proc/expected_armor(var/hide_type, var/armor_key, var/before)
	switch(hide_type)
		if(/obj/item/asteroid/goliath_hide)
			return armor_key == "melee" ? min(before + 10, 90) : before
		if(/obj/item/asteroid/basilisk_hide)
			return armor_key == "laser" ? min(before + 5, 30) : before
		if(/obj/item/asteroid/hivelord_core)
			if(armor_key == "bio")
				return min(before + 10, 100)
			if(armor_key == "rad")
				return min(before + 10, 50)
			return before

/datum/unit_test/hide_plating/proc/would_improve_armor(var/hide_type, var/list/armor)
	switch(hide_type)
		if(/obj/item/asteroid/goliath_hide)
			return armor["melee"] < 90
		if(/obj/item/asteroid/basilisk_hide)
			return armor["laser"] < 30
		if(/obj/item/asteroid/hivelord_core)
			return armor["bio"] < 100 || armor["rad"] < 50

/datum/unit_test/hide_plating/proc/expects_sprite_change(var/obj/item/clothing/clothing, var/hide_type)
	return has_icon(clothing.icon, "[initial(clothing.item_state)]_[hide_suffix(hide_type)]1")

// The sprite family a plated item's _color is named after: rigs keep their own
// variant, everything else uses the mining sprites.
/datum/unit_test/hide_plating/proc/expected_color_family(var/obj/item/clothing/clothing)
	if(istype(clothing, /obj/item/clothing/suit/space/rig))
		return copytext(initial(clothing.icon_state), length("rig-") + 1)
	if(istype(clothing, /obj/item/clothing/head/helmet/space/rig))
		return initial(clothing._color)
	return "mining"

/datum/unit_test/hide_plating/proc/all_flagged_families()
	return list(
		"mining rig suit" = /obj/item/clothing/suit/space/rig/mining,
		"mining rig helmet" = /obj/item/clothing/head/helmet/space/rig/mining,
		"knight rig suit" = /obj/item/clothing/suit/space/rig/knight,
		"knight rig helmet" = /obj/item/clothing/head/helmet/space/rig/knight,
		"black knight rig suit" = /obj/item/clothing/suit/space/rig/knight/black,
		"black knight rig helmet" = /obj/item/clothing/head/helmet/space/rig/knight/black,
		"survivor rig suit" = /obj/item/clothing/suit/space/rig/ror,
		"survivor rig helmet" = /obj/item/clothing/head/helmet/space/rig/ror,
		"plate armour" = /obj/item/clothing/suit/armor/knight,
		"plasmaman miner suit" = /obj/item/clothing/suit/space/plasmaman/miner,
		"plasmaman miner helmet" = /obj/item/clothing/head/helmet/space/plasmaman/miner,
		"vox mining suit" = /obj/item/clothing/suit/space/vox/civ/mining,
		"vox mining helmet" = /obj/item/clothing/head/helmet/space/vox/civ/mining,
		"vox trader suit" = /obj/item/clothing/suit/space/vox/civ/trader,
		"vox trader helmet" = /obj/item/clothing/head/helmet/space/vox/civ/trader,
	)

/datum/unit_test/hide_plating/proc/all_hides()
	return list(
		/obj/item/asteroid/goliath_hide,
		/obj/item/asteroid/hivelord_core,
		/obj/item/asteroid/basilisk_hide,
	)

// Every hide on a representative of every flagged family: armour, flags,
// hidecount, consumption and the has_icon()-gated sprite rename.
/datum/unit_test/hide_plating/every_hide_on_every_flagged_family/start()
	var/mob/user = new_user()
	var/list/families = all_flagged_families()
	for(var/family_name in families)
		var/family_type = families[family_name]
		for(var/hide_type in all_hides())
			var/obj/item/clothing/clothing = new_clothing(family_type)
			var/obj/item/asteroid/hide = new_hide(hide_type)
			var/context = "[family_name] + [hide_suffix(hide_type)]"

			var/list/armor_before = clothing.armor.Copy()
			var/flags_before = clothing.clothing_flags
			var/name_before = clothing.name
			var/item_state_before = clothing.item_state
			var/icon_state_before = clothing.icon_state
			var/color_before = clothing._color
			var/sprite_changes = expects_sprite_change(clothing, hide_type)
			var/armor_improved = would_improve_armor(hide_type, armor_before)

			use_hide_on(clothing, hide, user)

			check(clothing.hidecount, 1, "[context] hidecount")
			check(!!QDELETED(hide), armor_improved, "[context] hide consumed")
			check(clothing.clothing_flags, flags_before & ~cleared_flags(hide_type), "[context] clothing_flags")
			for(var/armor_key in armor_before)
				var/expected_value = armor_improved ? expected_armor(hide_type, armor_key, armor_before[armor_key]) : armor_before[armor_key]
				check(clothing.armor[armor_key], expected_value, "[context] [armor_key] armour")

			if(sprite_changes)
				check(clothing.name, "reinforced [name_before]", "[context] name")
				check(clothing.item_state, "[item_state_before]_[hide_suffix(hide_type)]1", "[context] item_state")
				check(clothing.icon_state, "[icon_state_before]_[hide_suffix(hide_type)]1", "[context] icon_state")
				check(clothing._color, "[expected_color_family(clothing)]_[hide_suffix(hide_type)]1", "[context] _color")
			else
				check(clothing.name, name_before, "[context] name unchanged")
				check(clothing.item_state, item_state_before, "[context] item_state unchanged")
				check(clothing.icon_state, icon_state_before, "[context] icon_state unchanged")
				check(clothing._color, color_before, "[context] _color unchanged")

			qdel(clothing)

// The cap branch: armour already at the hide's cap is not changed and the hide
// is not consumed, but hidecount still rises and the sprite still follows
// hidecount exactly like today. A headless world has no client to read to_chat
// from, so the branch itself is what is pinned here.
/datum/unit_test/hide_plating/capped_armor_takes_no_hide/start()
	var/mob/user = new_user()
	for(var/hide_type in all_hides())
		var/obj/item/clothing/suit/space/rig/mining/clothing = new_clothing(/obj/item/clothing/suit/space/rig/mining)
		switch(hide_type)
			if(/obj/item/asteroid/goliath_hide)
				clothing.armor["melee"] = 90
			if(/obj/item/asteroid/basilisk_hide)
				clothing.armor["laser"] = 30
			if(/obj/item/asteroid/hivelord_core)
				clothing.armor["bio"] = 100
				clothing.armor["rad"] = 50

		var/context = "[hide_suffix(hide_type)] at cap"
		var/list/armor_before = clothing.armor.Copy()
		var/flags_before = clothing.clothing_flags
		var/obj/item/asteroid/hide = new_hide(hide_type)
		use_hide_on(clothing, hide, user)

		check(clothing.hidecount, 1, "[context] hidecount")
		check(!!QDELETED(hide), FALSE, "[context] hide not consumed")
		check(clothing.clothing_flags, flags_before & ~cleared_flags(hide_type), "[context] other hides still locked out")
		for(var/armor_key in armor_before)
			check(clothing.armor[armor_key], armor_before[armor_key], "[context] [armor_key] armour")
		check(clothing.icon_state, "rig-mining_[hide_suffix(hide_type)]1", "[context] sprite still follows hidecount")
		qdel(clothing)

// A hivelord core keeps the legacy min() behaviour: if either stat is below its
// cap the core is consumed and every hivelord stat is clamped, even one that is
// temporarily above its cap (the rig rad shield sets rad to 100).
/datum/unit_test/hide_plating/hivelord_clamps_above_cap/start()
	var/mob/user = new_user()
	var/obj/item/clothing/suit/space/rig/mining/clothing = new_clothing(/obj/item/clothing/suit/space/rig/mining)
	clothing.armor["bio"] = 50
	clothing.armor["rad"] = 100
	var/obj/item/asteroid/hivelord_core/hide = new_hide(/obj/item/asteroid/hivelord_core)
	use_hide_on(clothing, hide, user)
	check(clothing.armor["bio"], 60, "hivelord bio from 50")
	check(clothing.armor["rad"], 50, "hivelord rad clamped from 100")
	check(!!QDELETED(hide), TRUE, "hivelord above-cap consumed")
	qdel(clothing)

// One point below the goliath cap still improves and consumes the hide, and the
// result lands exactly on 90.
/datum/unit_test/hide_plating/goliath_lands_on_ninety/start()
	var/mob/user = new_user()
	var/obj/item/clothing/suit/space/rig/mining/clothing = new_clothing(/obj/item/clothing/suit/space/rig/mining)
	clothing.armor["melee"] = 85
	var/obj/item/asteroid/goliath_hide/hide = new_hide(/obj/item/asteroid/goliath_hide)
	use_hide_on(clothing, hide, user)
	check(clothing.armor["melee"], 90, "goliath from 85")
	check(!!QDELETED(hide), TRUE, "goliath from 85 consumed")
	qdel(clothing)

// The mining rigs have hide sprites at 1 and 3 but not 2. Missing states leave
// name/sprite alone; present ones rename to the current hidecount. `_color`
// follows the same gate.
/datum/unit_test/hide_plating/mining_rig_sprites_follow_hidecount/start()
	var/mob/user = new_user()
	var/list/families = list(
		"mining rig suit" = /obj/item/clothing/suit/space/rig/mining,
		"mining rig helmet" = /obj/item/clothing/head/helmet/space/rig/mining,
	)
	for(var/family_name in families)
		var/obj/item/clothing/clothing = new_clothing(families[family_name])
		var/prefix = family_name == "mining rig helmet" ? "rig0-mining" : "rig-mining"
		var/base_name = clothing.name

		var/obj/item/asteroid/goliath_hide/hide_one = new_hide(/obj/item/asteroid/goliath_hide)
		use_hide_on(clothing, hide_one, user)
		check(clothing.hidecount, 1, "[family_name] hidecount 1")
		check(clothing.name, "reinforced [base_name]", "[family_name] name 1")
		check(clothing.icon_state, "[prefix]_goliath1", "[family_name] icon_state 1")
		check(clothing.item_state, "[prefix]_goliath1", "[family_name] item_state 1")
		check(clothing._color, "mining_goliath1", "[family_name] _color 1")

		var/obj/item/asteroid/goliath_hide/hide_two = new_hide(/obj/item/asteroid/goliath_hide)
		use_hide_on(clothing, hide_two, user)
		check(clothing.hidecount, 2, "[family_name] hidecount 2")
		check(clothing.icon_state, "[prefix]_goliath1", "[family_name] missing state keeps sprite 2")
		check(clothing.item_state, "[prefix]_goliath1", "[family_name] missing state keeps item_state 2")
		check(clothing._color, "mining_goliath1", "[family_name] missing state keeps _color 2")

		var/obj/item/asteroid/goliath_hide/hide_three = new_hide(/obj/item/asteroid/goliath_hide)
		use_hide_on(clothing, hide_three, user)
		check(clothing.hidecount, 3, "[family_name] hidecount 3")
		check(clothing.icon_state, "[prefix]_goliath3", "[family_name] icon_state 3")
		check(clothing.item_state, "[prefix]_goliath3", "[family_name] item_state 3")
		check(clothing._color, "mining_goliath3", "[family_name] _color 3")
		qdel(clothing)

// An unflagged piece of clothing ignores hides completely.
/datum/unit_test/hide_plating/unflagged_clothing_ignores_hides/start()
	var/mob/user = new_user()
	for(var/hide_type in all_hides())
		var/obj/item/clothing/suit/space/rig/medical/clothing = new_clothing(/obj/item/clothing/suit/space/rig/medical)
		var/obj/item/asteroid/hide = new_hide(hide_type)
		var/list/armor_before = clothing.armor.Copy()
		var/flags_before = clothing.clothing_flags
		var/name_before = clothing.name
		var/icon_state_before = clothing.icon_state
		var/item_state_before = clothing.item_state
		var/color_before = clothing._color

		use_hide_on(clothing, hide, user)

		var/context = "unflagged + [hide_suffix(hide_type)]"
		check(!!QDELETED(hide), FALSE, "[context] hide not consumed")
		check(clothing.hidecount, 0, "[context] hidecount")
		check(clothing.clothing_flags, flags_before, "[context] clothing_flags")
		for(var/armor_key in armor_before)
			check(clothing.armor[armor_key], armor_before[armor_key], "[context] [armor_key] armour")
		check(clothing.name, name_before, "[context] name")
		check(clothing.icon_state, icon_state_before, "[context] icon_state")
		check(clothing.item_state, item_state_before, "[context] item_state")
		check(clothing._color, color_before, "[context] _color")
		qdel(clothing)

// A hide used on something that is not clothing still does nothing.
/datum/unit_test/hide_plating/hide_on_non_clothing_does_nothing/start()
	var/mob/user = new_user()
	var/obj/target = new(run_loc_bottom_left)
	for(var/hide_type in all_hides())
		var/obj/item/asteroid/hide = new_hide(hide_type)
		use_hide_on(target, hide, user)
		check(!!QDELETED(hide), FALSE, "[hide_suffix(hide_type)] on non-clothing not consumed")
		qdel(hide)
	qdel(target)

// The wearer's icons are regenerated after a worn suit is plated, so the worn
// overlay picks the new icon_state.
/datum/unit_test/hide_plating/worn_rig_updates_wearer_icons/start()
	var/mob/living/carbon/human/user = new_user()
	var/obj/item/clothing/suit/space/rig/mining/clothing = new_clothing(/obj/item/clothing/suit/space/rig/mining)
	user.equip_to_appropriate_slot(clothing, TRUE)
	check(user.wear_suit, clothing, "mining rig worn")
	var/obj/item/asteroid/goliath_hide/hide = new_hide(/obj/item/asteroid/goliath_hide)
	use_hide_on(clothing, hide, user)
	check(clothing.icon_state, "rig-mining_goliath1", "worn rig icon_state")
	var/mutable_appearance/worn_overlay = user.overlays_standing[SUIT_LAYER]
	check(worn_overlay && worn_overlay.icon_state, "rig-mining_goliath1", "worn overlay sprite")

// The hide resolves the click, so /atom/movable/attackby's generic hit (attack
// animation plus "has been hit by" to bystanders) does not run while plating.
/datum/unit_test/hide_plating/plating_does_not_run_the_generic_hit/start()
	var/mob/living/carbon/human/hide_plating_test_user/user = new(run_loc_bottom_left)
	var/obj/item/clothing/suit/space/rig/mining/clothing = new_clothing(/obj/item/clothing/suit/space/rig/mining)
	var/obj/item/asteroid/goliath_hide/hide = new_hide(/obj/item/asteroid/goliath_hide)
	check(clothing.attackby(hide, user), 1, "suit plating resolves the click")
	check(user.attack_animation_played, FALSE, "suit plating runs no generic hit")

	var/obj/item/clothing/head/helmet/space/rig/mining/helmet = new_clothing(/obj/item/clothing/head/helmet/space/rig/mining)
	var/obj/item/asteroid/goliath_hide/helmet_hide = new_hide(/obj/item/asteroid/goliath_hide)
	helmet.attackby(helmet_hide, user)
	check(!!QDELETED(helmet_hide), TRUE, "helmet still plated")
	check(user.attack_animation_played, FALSE, "helmet plating runs no generic hit")

	// Control: the spy does see a real generic hit.
	var/atom/movable/dummy = new(run_loc_bottom_left)
	var/obj/item/asteroid/goliath_hide/control_hide = new_hide(/obj/item/asteroid/goliath_hide)
	dummy.attackby(control_hide, user)
	check(user.attack_animation_played, TRUE, "spy observes a generic hit")

	qdel(clothing)
	qdel(helmet)
	qdel(dummy)
	qdel(control_hide)

// Plating a lit helmet resolves the same unlit rig0- hide key as an unlit one,
// and the helmet keeps its lit sprite.
/datum/unit_test/hide_plating/lit_rig_helmet_uses_unlit_hide_key/start()
	var/mob/user = new_user()
	var/obj/item/clothing/head/helmet/space/rig/mining/helmet = new_clothing(/obj/item/clothing/head/helmet/space/rig/mining)
	helmet.on = TRUE
	var/obj/item/asteroid/goliath_hide/hide = new_hide(/obj/item/asteroid/goliath_hide)
	use_hide_on(helmet, hide, user)
	check(helmet.hidecount, 1, "lit helmet hidecount")
	check(helmet.get_hide_reinforcement_color("goliath"), "mining_goliath1", "lit helmet hide color")
	check(helmet.get_hide_reinforcement_state("goliath", helmet.get_hide_reinforcement_color("goliath")), "rig0-mining_goliath1", "lit helmet hide key")
	check(helmet.icon_state, "rig1-mining_goliath1", "lit helmet sprite")
	check(helmet.item_state, "rig0-mining_goliath1", "lit helmet item_state")
	check(helmet._color, "mining_goliath1", "lit helmet _color")
	qdel(helmet)

// The survivor rig follows the standard rig naming: its old states were renamed
// to rig-ror / rig0-ror and the generic rig hide keys resolve.
/datum/unit_test/hide_plating/ror_rig_uses_generic_rig_keys/start()
	var/obj/item/clothing/suit/space/rig/ror/suit = new_clothing(/obj/item/clothing/suit/space/rig/ror)
	var/obj/item/clothing/head/helmet/space/rig/ror/helmet = new_clothing(/obj/item/clothing/head/helmet/space/rig/ror)
	suit.hidecount = 1
	helmet.hidecount = 1

	var/suit_color = suit.get_hide_reinforcement_color("goliath")
	var/helmet_color = helmet.get_hide_reinforcement_color("goliath")
	check(suit_color, "ror_goliath1", "ror suit hide color")
	check(helmet_color, "ror_goliath1", "ror helmet hide color")
	check(suit.get_hide_reinforcement_state("goliath", suit_color), "rig-ror_goliath1", "ror suit hide key")
	check(helmet.get_hide_reinforcement_state("goliath", helmet_color), "rig0-ror_goliath1", "ror helmet hide key")

	// Every DMI that had the old names has the renamed states and no old ones.
	var/list/renamed = list(
		'icons/obj/clothing/suits.dmi' = list("rig-ror"),
		'icons/obj/clothing/hats.dmi' = list("rig0-ror"),
		'icons/mob/suit.dmi' = list("rig-ror", "rig-ror_platesonly"),
		'icons/mob/head.dmi' = list("rig0-ror"),
		'icons/mob/species/insectoid/suit.dmi' = list("rig-ror", "rig-ror_platesonly"),
		'icons/mob/species/insectoid/head.dmi' = list("rig0-ror"),
	)
	for(var/dmi in renamed)
		for(var/state in renamed[dmi])
			check(has_icon(dmi, state), TRUE, "[dmi] has [state]")

	check(has_icon('icons/obj/clothing/suits.dmi', "rorsuit"), FALSE, "suits.dmi old rorsuit gone")
	check(has_icon('icons/obj/clothing/hats.dmi', "rorhelm"), FALSE, "hats.dmi old rorhelm gone")
	check(has_icon('icons/mob/suit.dmi', "rorsuit"), FALSE, "mob/suit.dmi old rorsuit gone")
	check(has_icon('icons/mob/suit.dmi', "rorsuit_platesonly"), FALSE, "mob/suit.dmi old platesonly gone")
	check(has_icon('icons/mob/head.dmi', "rorhelm"), FALSE, "mob/head.dmi old rorhelm gone")
	check(has_icon('icons/mob/species/insectoid/suit.dmi', "rorsuit"), FALSE, "insectoid suit old rorsuit gone")
	check(has_icon('icons/mob/species/insectoid/suit.dmi', "rorsuit_platesonly"), FALSE, "insectoid suit old platesonly gone")
	check(has_icon('icons/mob/species/insectoid/head.dmi', "rorhelm"), FALSE, "insectoid head old rorhelm gone")
	qdel(suit)
	qdel(helmet)
