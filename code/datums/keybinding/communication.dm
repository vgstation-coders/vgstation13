/datum/keybinding/client/communication
	category = CATEGORY_COMMUNICATION

/datum/keybinding/client/communication/say
	hotkey_keys = list("T", "F3")
	name = "say"
	full_name = "IC Say"

/datum/keybinding/client/communication/say/down(client/user)
	user.mob.say_wrapper() // Typing indicator
	run_command(user, "Say")
	return TRUE

/datum/keybinding/client/communication/me
	hotkey_keys = list("M", "F4")
	name = "me"
	full_name = "Custom Emote (/Me)"

/datum/keybinding/client/communication/me/down(client/user)
	user.mob.me_wrapper() // Typing indicator
	run_command(user, "Me")
	return TRUE

/datum/keybinding/client/communication/ooc
	hotkey_keys = list(UNBOUND_KEY)
	name = "ooc"
	full_name = "Out Of Character Say (OOC)"

/datum/keybinding/client/communication/ooc/down(client/user)
	run_command(user, "OOC")
	return TRUE

/datum/keybinding/client/communication/looc
	hotkey_keys = list(UNBOUND_KEY)
	name = "looc"
	full_name = "Local Out Of Character Say (LOOC)"

/datum/keybinding/client/communication/looc/down(client/user)
	run_command(user, "LOOC")
	return TRUE

/datum/keybinding/client/communication/pray
	hotkey_keys = list(UNBOUND_KEY)
	name = "pray"
	full_name = "Pray"
	description = "Send a message to your deity (the admins), in character."

/datum/keybinding/client/communication/pray/down(client/user)
	run_command(user, "Pray")
	return TRUE
