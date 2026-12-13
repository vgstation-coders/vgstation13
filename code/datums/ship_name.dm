// A ship map can be a different ship every round: "NTEV" and a name picked from ship_names. The map keeps nameLong as
// its own name (the vote, vault filters, stats and hub), which then names the ship's class. The acting captain can
// rename the ship once, until it first leaves its home port (lock_ship_name()).

#define SHIP_NAME_MAX_LEN 30 // Not counting the prefix

/datum/map
	var/list/ship_names // For a ship map that's a new ship every round, the names it picks from. Null: the ship is always nameLong.
	var/ship_name_prefix = "NTEV" // Goes before the picked or chosen name
	var/ship_name // The ship's name this round. Read it with get_ship_name().
	var/ship_name_locked = FALSE // Set once the ship first leaves its home port
	var/datum/command_prompt/ship_name/ship_name_prompt

// The ship's name this round. A map with ship_names picks one the first time it's asked; the rest are nameLong.
/datum/map/proc/get_ship_name()
	if(!ship_name)
		ship_name = length(ship_names) ? "[ship_name_prefix] [pick(ship_names)]" : nameLong
	return ship_name

/datum/map/proc/can_rename_ship()
	return length(ship_names) && !ship_name_locked

// Turns what a player typed into a full ship name, or null if it won't do. Typing the prefix is optional. Letters,
// numbers, spaces and ' - . only, starting with a letter: a name is refused rather than quietly changed.
/datum/map/proc/sanitize_ship_name(raw_name)
	var/wanted = strip_ship_prefix(trim(raw_name))
	var/static/regex/symbols = regex(@"[~|@:#$%&*+]")
	if(symbols.Find(wanted)) // reject_bad_name() lets these through along with numbers
		return
	var/clean_name = reject_bad_name(wanted, TRUE, SHIP_NAME_MAX_LEN)
	// Besides fixing case and spacing, reject_bad_name() drops anything before the first letter ("2nd" -> "Nd")
	if(!clean_name || length(replacetext(clean_name, " ", "")) != length(replacetext(wanted, " ", "")))
		return
	return "[ship_name_prefix] [clean_name]"

/datum/map/proc/strip_ship_prefix(full_name)
	var/prefix = "[ship_name_prefix] "
	if(findtext(full_name, prefix) == 1)
		return copytext(full_name, length(prefix) + 1)
	return full_name

// Renames the ship and everything named after it, and tells the crew and the admins. The name must already be
// sanitized. Returns the old name.
/datum/map/proc/rename_ship(new_name, mob/user)
	var/old_name = get_ship_name()
	ship_name = new_name
	update_ship_name_followers()
	log_admin("[key_name(user)] renamed the ship from [old_name] to [new_name].")
	message_admins("[key_name_admin(user)] renamed the ship from [old_name] to [new_name].")
	captain_announce("The [old_name] is now the [new_name].")
	return old_name

// Round start begins the voyage: the acting captain gets the naming prompt.
/datum/map/proc/start_ship_naming()
	if(!can_rename_ship() || ship_name_prompt)
		return
	ship_name_prompt = new
	ship_name_prompt.start()

// The ship has left its home port for the first time this voyage: its name stays for the rest of it. Departures
// before the voyage begins don't count (unit tests fly the ship around before round start).
/datum/map/proc/lock_ship_name()
	if(ship_name_locked || !ship_name_prompt)
		return
	ship_name_locked = TRUE
	if(ship_name_prompt.holder)
		to_chat(ship_name_prompt.holder, "<span class='notice'>The ship has left port as the [get_ship_name()].</span>")
	ship_name_prompt.close()
	log_game("The ship left port as the [get_ship_name()]. Its name is locked.")

// Things named after the ship (its engines, consoles, docks...) call follow_ship_name() when they're made. It
// names them now, with name_after_ship(), and again whenever the ship is renamed.
var/global/list/datum/weakref/ship_name_followers = list()

/datum/proc/follow_ship_name()
	ship_name_followers |= makeweakref(src)
	name_after_ship()

/datum/map/proc/update_ship_name_followers()
	for(var/datum/weakref/W in ship_name_followers.Copy())
		var/datum/D = W.get()
		if(D)
			D.name_after_ship()
		else
			ship_name_followers -= W

// Sets whatever mentions the ship from map.get_ship_name().
/datum/proc/name_after_ship()
	return

/datum/command_prompt/ship_name
	name = "Name the ship"
	desc = "Click to rename the ship. Locks when it leaves port."

/datum/command_prompt/ship_name/handed_message()
	return "You command the [map.get_ship_name()]. Click the alert to rename it before it leaves port."

/datum/command_prompt/ship_name/ask(mob/user)
	var/current_name = map.get_ship_name()
	var/raw_name = input(user, "New name, after \"[map.ship_name_prefix]\". Locks when the ship leaves port.", name, map.strip_ship_prefix(current_name)) as null|text
	if(isnull(raw_name))
		return FALSE
	if(!still_holding(user) || !map.can_rename_ship())
		to_chat(user, "<span class='warning'>Too late: the ship's name is no longer yours to choose.</span>")
		return FALSE
	var/new_name = map.sanitize_ship_name(raw_name)
	if(!new_name)
		to_chat(user, "<span class='warning'>That name won't do: letters, numbers, spaces and ' - . only, starting with a letter, up to [SHIP_NAME_MAX_LEN].</span>")
		return FALSE
	if(new_name == map.get_ship_name())
		to_chat(user, "<span class='notice'>The ship stays the [new_name].</span>")
		log_game("[key_name(user)] kept the ship's name, [new_name].")
		return TRUE
	map.rename_ship(new_name, user)
	return TRUE

/client/proc/ship_name_panel()
	set name = "Ship Name"
	set category = "Admin"
	set desc = "See the ship's name, or set it."
	if(!check_rights(R_ADMIN))
		return
	var/current_name = map.get_ship_name()
	if(!length(map.ship_names))
		to_chat(usr, "The [current_name] has a fixed name on this map.")
		return
	var/datum/command_prompt/ship_name/prompt = map.ship_name_prompt
	var/status
	if(map.ship_name_locked)
		status = "Locked: the ship has left port."
	else if(!prompt)
		status = "No naming prompt."
	else if(prompt.closed)
		status = "Named: the prompt is closed."
	else
		status = "Prompt with: [prompt.holder ? key_name(prompt.holder) : "nobody yet"]"
	if(alert(usr, "[current_name]\n[status]", "Ship Name", "Rename", "Close") != "Rename")
		return
	var/raw_name = input(usr, "New name, after \"[map.ship_name_prefix]\". This closes the captain's prompt, and works after the ship has left port.", "Ship Name", map.strip_ship_prefix(map.get_ship_name())) as null|text
	if(isnull(raw_name))
		return
	var/new_name = map.sanitize_ship_name(raw_name)
	if(!new_name)
		to_chat(usr, "<span class='warning'>That name won't do: letters, numbers, spaces and ' - . only, starting with a letter, up to [SHIP_NAME_MAX_LEN].</span>")
		return
	if(!map.ship_name_prompt)
		map.ship_name_prompt = new // Closed below, so round start doesn't open one
	if(map.ship_name_prompt.holder)
		to_chat(map.ship_name_prompt.holder, "<span class='notice'>Central Command has named the ship.</span>")
	map.ship_name_prompt.close()
	map.rename_ship(new_name, usr)
	feedback_add_details("admin_verb", "SHN")

#undef SHIP_NAME_MAX_LEN
