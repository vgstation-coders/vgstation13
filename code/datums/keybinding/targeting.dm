/datum/keybinding/target
	category = CATEGORY_TARGETING
	weight = WEIGHT_MOB
	var/zone

/datum/keybinding/target/down(client/user)
	user.mob.a_zone_change(zone)
	return TRUE

/datum/keybinding/target/cycle_up
	default_keys = list("U", "CtrlU")
	name = "target_up"
	full_name = "Target: Cycle Up"
	zone = "up"

/datum/keybinding/target/cycle_down
	default_keys = list("J", "CtrlJ")
	name = "target_down"
	full_name = "Target: Cycle Down"
	zone = "down"

/datum/keybinding/target/cycle_left
	default_keys = list("H", "CtrlH")
	name = "target_left"
	full_name = "Target: Cycle Left"
	zone = "left"

/datum/keybinding/target/cycle_right
	default_keys = list("K", "CtrlK")
	name = "target_right"
	full_name = "Target: Cycle Right"
	zone = "right"

/datum/keybinding/target/head
	default_keys = list("CtrlNumpad8")
	name = "target_head"
	full_name = "Target: Head"
	zone = LIMB_HEAD

/datum/keybinding/target/eyes
	default_keys = list("CtrlNumpad7")
	name = "target_eyes"
	full_name = "Target: Eyes"
	zone = TARGET_EYES

/datum/keybinding/target/mouth
	default_keys = list("CtrlNumpad9")
	name = "target_mouth"
	full_name = "Target: Mouth"
	zone = TARGET_MOUTH

/datum/keybinding/target/chest
	default_keys = list("CtrlNumpad5")
	name = "target_chest"
	full_name = "Target: Chest"
	zone = LIMB_CHEST

/datum/keybinding/target/groin
	default_keys = list("CtrlNumpad2")
	name = "target_groin"
	full_name = "Target: Groin"
	zone = LIMB_GROIN

/datum/keybinding/target/left_arm
	default_keys = list("CtrlNumpad4")
	name = "target_l_arm"
	full_name = "Target: Left Arm"
	zone = LIMB_LEFT_ARM

/datum/keybinding/target/right_arm
	default_keys = list("CtrlNumpad6")
	name = "target_r_arm"
	full_name = "Target: Right Arm"
	zone = LIMB_RIGHT_ARM

/datum/keybinding/target/left_leg
	default_keys = list("CtrlNumpad1")
	name = "target_l_leg"
	full_name = "Target: Left Leg"
	zone = LIMB_LEFT_LEG

/datum/keybinding/target/right_leg
	default_keys = list("CtrlNumpad3")
	name = "target_r_leg"
	full_name = "Target: Right Leg"
	zone = LIMB_RIGHT_LEG

/datum/keybinding/target/left_hand
	default_keys = list("AltNumpad4")
	name = "target_l_hand"
	full_name = "Target: Left Hand"
	zone = LIMB_LEFT_HAND

/datum/keybinding/target/right_hand
	default_keys = list("AltNumpad6")
	name = "target_r_hand"
	full_name = "Target: Right Hand"
	zone = LIMB_RIGHT_HAND

/datum/keybinding/target/left_foot
	default_keys = list("AltNumpad1")
	name = "target_l_foot"
	full_name = "Target: Left Foot"
	zone = LIMB_LEFT_FOOT

/datum/keybinding/target/right_foot
	default_keys = list("AltNumpad3")
	name = "target_r_foot"
	full_name = "Target: Right Foot"
	zone = LIMB_RIGHT_FOOT
