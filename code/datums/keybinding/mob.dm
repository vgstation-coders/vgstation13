/datum/keybinding/mob
	category = CATEGORY_MOB
	weight = WEIGHT_MOB

/datum/keybinding/mob/stop_pulling
	hotkey_keys = list("Delete")
	name = "stop_pulling"
	full_name = "Stop Pulling"

/datum/keybinding/mob/stop_pulling/down(client/user)
	user.delete_key_pressed()
	return TRUE

/datum/keybinding/mob/swap_hands
	hotkey_keys = list("X", "CtrlX", "Northeast")
	name = "swap_hands"
	full_name = "Swap Hands"

/datum/keybinding/mob/swap_hands/down(client/user)
	user.hotkey_swap_hand()
	return TRUE

/datum/keybinding/mob/activate_inhand
	hotkey_keys = list("Z", "Y", "CtrlZ", "CtrlY", "Southeast")
	name = "activate_inhand"
	full_name = "Activate In-hand"
	description = "Use whatever you are holding in your active hand."

/datum/keybinding/mob/activate_inhand/down(client/user)
	user.mob.mode()
	return TRUE

/datum/keybinding/mob/drop_item
	hotkey_keys = list("Q", "CtrlQ", "Northwest")
	name = "drop_item"
	full_name = "Drop Item"

/datum/keybinding/mob/drop_item/down(client/user)
	user.hotkey_drop()
	return TRUE

/datum/keybinding/mob/toggle_throw_mode
	hotkey_keys = list("R", "CtrlR", "Southwest")
	name = "toggle_throw_mode"
	full_name = "Toggle Throw Mode"

/datum/keybinding/mob/toggle_throw_mode/down(client/user)
	user.hotkey_throw()
	return TRUE

/datum/keybinding/mob/quick_equip
	hotkey_keys = list("E", "CtrlE")
	name = "quick_equip"
	full_name = "Quick Equip"
	description = "Put what you are holding in the first slot it fits."

/datum/keybinding/mob/quick_equip/down(client/user)
	// Carbons, MoMMIs and pAIs each define their own quick-equip verb.
	run_command(user, "quick-equip")
	return TRUE

/datum/keybinding/mob/ghost
	hotkey_keys = list("F5")
	name = "ghost"
	full_name = "Ghost"
	description = "Leave your body and become a ghost, or go back to it."

/datum/keybinding/mob/ghost/down(client/user)
	run_command(user, "Ghost")
	return TRUE

/datum/keybinding/mob/resist
	hotkey_keys = list("B")
	name = "resist"
	full_name = "Resist"

/datum/keybinding/mob/resist/down(client/user)
	run_command(user, "Resist")
	return TRUE

/datum/keybinding/mob/prevent_movement
	hotkey_keys = list("Ctrl")
	name = "block_movement"
	full_name = "Block Movement"
	description = "While held, movement keys turn you to face that way instead of moving you."

/datum/keybinding/mob/prevent_movement/down(client/user)
	user.movement_locked = TRUE

/datum/keybinding/mob/prevent_movement/up(client/user)
	user.movement_locked = FALSE

// Intents

/datum/keybinding/mob/intent
	var/intent

/datum/keybinding/mob/intent/down(client/user)
	user.mob.a_intent_change(intent)
	return TRUE

/datum/keybinding/mob/intent/help
	hotkey_keys = list("1")
	classic_keys = list("1", "Ctrl1")
	name = "intent_help"
	full_name = "Help Intent"
	intent = I_HELP

/datum/keybinding/mob/intent/disarm
	hotkey_keys = list("2")
	classic_keys = list("2", "Ctrl2")
	name = "intent_disarm"
	full_name = "Disarm Intent"
	intent = I_DISARM

/datum/keybinding/mob/intent/grab
	hotkey_keys = list("3")
	classic_keys = list("3", "Ctrl3")
	name = "intent_grab"
	full_name = "Grab Intent"
	intent = I_GRAB

/datum/keybinding/mob/intent/harm
	hotkey_keys = list("4")
	classic_keys = list("4", "Ctrl4")
	name = "intent_harm"
	full_name = "Harm Intent"
	intent = I_HURT

/datum/keybinding/mob/intent/cycle_left
	hotkey_keys = list("F", "CtrlF")
	name = "intent_left"
	full_name = "Cycle Intent Left"
	intent = "left"

/datum/keybinding/mob/intent/cycle_right
	hotkey_keys = list("G", "CtrlG", "Insert")
	name = "intent_right"
	full_name = "Cycle Intent Right"
	intent = "right"

/datum/keybinding/mob/kick
	hotkey_keys = list("5")
	classic_keys = list("5", "Ctrl5")
	name = "kick"
	full_name = "Kick"
	description = "Your next unarmed attack is a kick."

/datum/keybinding/mob/kick/down(client/user)
	user.mob.a_kick()
	return TRUE

/datum/keybinding/mob/bite
	hotkey_keys = list("6")
	classic_keys = list("6", "Ctrl6")
	name = "bite"
	full_name = "Bite"
	description = "Your next unarmed attack is a bite."

/datum/keybinding/mob/bite/down(client/user)
	user.mob.a_bite()
	return TRUE
