// These run the admin verbs as typed commands, so BYOND only lets them through for clients that have the verb.
/datum/keybinding/admin
	category = CATEGORY_ADMIN
	weight = WEIGHT_ADMIN
	var/command

/datum/keybinding/admin/can_use(client/user)
	return user.holder ? TRUE : FALSE

/datum/keybinding/admin/down(client/user)
	run_command(user, command)
	return TRUE

/datum/keybinding/admin/player_panel_new
	default_keys = list("F6")
	name = "player_panel_new"
	full_name = "Player Panel New"
	command = "Player-Panel-New"

/datum/keybinding/admin/admin_pm
	default_keys = list("F7")
	name = "admin_pm"
	full_name = "Admin PM"
	command = "Admin-PM"

/datum/keybinding/admin/invisimin
	default_keys = list("F8")
	name = "invisimin"
	full_name = "Admin Invisibility"
	command = "Invisimin"
