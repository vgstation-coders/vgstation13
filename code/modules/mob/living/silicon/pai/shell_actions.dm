// Action buttons for a pAI driving a slotted shell. The pAI keeps its own UI,
// so the shell controls sit on the client's action bar instead of in a verb tab.
/datum/action/pai_shell
	name = "pAI shell action"
	desc = "Control the shell your card is slotted into."
	check_flags = AB_CHECK_CONSCIOUS
	var/atom/movable/shell

/datum/action/pai_shell/New(Target, atom/movable/shell)
	..(Target)
	src.shell = shell

/datum/action/pai_shell/Destroy()
	shell = null
	return ..()

/datum/action/pai_shell/IsAvailable()
	if(!..())
		return FALSE
	return !isnull(shell)

/datum/action/pai_shell/toggle_mode
	name = "Toggle minebot mode"
	desc = "Switch the minebot between ore collection and combat."
	icon_icon = 'icons/obj/aibots.dmi'
	button_icon_state = "mining_drone"

/datum/action/pai_shell/toggle_mode/Trigger()
	if(!..())
		return FALSE
	var/mob/living/simple_animal/hostile/mining_drone/D = shell
	if(!istype(D))
		return FALSE
	D.ToggleModes(owner)
	return TRUE

/datum/action/pai_shell/unload
	name = "Unload minebot ore"
	desc = "Drop the ore the minebot has collected."
	icon_icon = 'icons/obj/mining.dmi'
	button_icon_state = "ore2"

/datum/action/pai_shell/unload/Trigger()
	if(!..())
		return FALSE
	var/mob/living/simple_animal/hostile/mining_drone/D = shell
	if(!istype(D))
		return FALSE
	var/has_ore = FALSE
	for (var/obj/item/stack/ore/O in D.contents)
		has_ore = TRUE
		break
	if(!has_ore)
		to_chat(owner, "<span class='notice'>\The [D] has no ore to unload.</span>")
		return FALSE
	D.DropOre()
	return TRUE

/datum/action/pai_shell/disconnect
	name = "Disconnect from minebot"
	desc = "Leave the minebot and return to your card."
	icon_icon = 'icons/obj/pda.dmi'
	button_icon_state = "pai"

/datum/action/pai_shell/disconnect/Trigger()
	if(!..())
		return FALSE
	var/mob/living/simple_animal/hostile/mining_drone/D = shell
	if(!istype(D))
		return FALSE
	to_chat(owner, "<span class='notice'>You disconnect from \the [D] and return to your card.</span>")
	D.eject_integratedpai_if_present()
	return TRUE
