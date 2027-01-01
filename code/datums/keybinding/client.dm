/datum/keybinding/client
	category = CATEGORY_CLIENT
	weight = WEIGHT_HIGHEST

/datum/keybinding/client/admin_help
	default_keys = list("F1")
	name = "admin_help"
	full_name = "Admin Help"
	description = "Ask an admin for help."

/datum/keybinding/client/admin_help/down(client/user)
	run_command(user, "Adminhelp")
	return TRUE

// F2 and Shift+F2 stay as macros in interface/skin.dmf: .screenshot only works when the client runs it from a macro.
/datum/keybinding/client/screenshot
	default_keys = list("F2")
	name = "quick_screenshot"
	full_name = "Quick Screenshot"
	description = "Take a screenshot, which will be stored in BYOND's screenshots folder."
	can_edit = FALSE

/datum/keybinding/client/screenshot/down(client/user)
	return TRUE

/datum/keybinding/client/screenshot_as
	default_keys = list("ShiftF2")
	name = "screenshot_as"
	full_name = "Save Screenshot As"
	description = "Take a screenshot and choose where to save it."
	can_edit = FALSE

/datum/keybinding/client/screenshot_as/down(client/user)
	return TRUE

/datum/keybinding/client/toggle_hud
	default_keys = list("F12")
	name = "toggle_hud"
	full_name = "Toggle HUD"
	description = "Hide or show most of the HUD."

/datum/keybinding/client/toggle_hud/down(client/user)
	user.mob.button_pressed_F12()
	return TRUE

// Escape stays a macro in interface/skin.dmf, as on /tg/station. The client only runs it when Escape is really
// pressed alone, so a modifier the server wrongly thinks is held, the very thing it fixes, can't block it.
/datum/keybinding/client/reset_held_keys
	default_keys = list("Escape")
	name = "reset_held_keys"
	full_name = "Reset Held Keys"
	description = "Release every key the server thinks you are holding, in case one got stuck."
	can_edit = FALSE

/datum/keybinding/client/reset_held_keys/down(client/user)
	return TRUE
