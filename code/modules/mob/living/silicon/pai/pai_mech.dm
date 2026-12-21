// pAI side of the exosuit pilot and co-pilot link. The chassis side lives in
// code/modules/mecha/mecha_pai.dm.
//
// The pAI always stays inside its card. The card is installed in the mech, and
// the pAI is only the mech's occupant while it is piloting. get_mecha() checks
// that the mech really has this card installed, so the access and screen code
// below asks it.

/mob/living/silicon/pai/proc/get_mecha()
	if(!card)
		return null
	if(istype(card.loc, /obj/mecha))
		var/obj/mecha/M = card.loc
		if(M.integratedpai == card)
			return M
	return null

// Tests override this to simulate a connected player, so the real check used
// in game is left unchanged.
/mob/living/silicon/pai/proc/pai_has_client()
	return !!client

// While installed in a mech, the pAI brings no door access of its own, so it
// cannot give the mech its unrestricted silicon access.
/mob/living/silicon/pai/GetAccess()
	if(get_mecha())
		return list()
	return ..()

/mob/living/silicon/pai/hasFullAccess()
	if(get_mecha())
		return FALSE
	return ..()

// Collects what the Exosuit Control screen shows: the pAI's role, the mech's
// charge and integrity, and whether the pAI can take control.
/mob/living/silicon/pai/proc/mech_ui_data()
	var/obj/mecha/M = get_mecha()
	var/list/data = list(
		"role" = NONE,
		"mech" = null,
		"charge" = null,
		"integrity" = null,
		"can_take_control" = FALSE,
	)
	if(!M)
		return data
	data["role"] = M.pai_role(src)
	data["mech"] = M
	data["charge"] = M.get_charge()
	data["integrity"] = M.get_health()
	data["can_take_control"] = M.pai_can_take_control(src)
	return data

/mob/living/silicon/pai/proc/open_mech_control()
	screen = SOFT_MECH
	paiInterface()

/mob/living/silicon/pai/proc/mechControl()
	var/dat = "<h3>Exosuit Control</h3>"
	var/list/data = mech_ui_data()
	var/obj/mecha/M = data["mech"]
	if(!M)
		dat += "<p>Status: <font color=#FFFF55>Not connected</font><br>Insert your card into an exosuit to link with it.</p>"
		return dat
	var/role = data["role"]
	dat += "<p>Status: <font color=#55FF55>[role == MECH_PAI_PILOT ? "Pilot" : "Co-pilot"] of \the [M]</font><br>"
	dat += "Integrity: [data["integrity"]]%<br>"
	var/charge = data["charge"]
	var/charge_text = "No powercell installed"
	if(!isnull(charge) && M.cell && M.cell.maxcharge)
		// get_charge() already returns the equipment's charge when some equipment (for example a relay) provides it.
		charge_text = "[round(charge / M.cell.maxcharge * 100)]%"
	dat += "Powercell charge: [charge_text]<br>"
	dat += "Pilot: [M.occupant ? M.occupant.name : "None"]</p>"
	dat += "<p>"
	if(role == MECH_PAI_COPILOT && data["can_take_control"])
		dat += "<a href='byond://?src=\ref[src];software=[SOFT_MECH];mech_take_control=1'>Take control</a><br>"
	if(role == MECH_PAI_PILOT)
		dat += "<a href='byond://?src=\ref[src];software=[SOFT_MECH];mech_relinquish=1'>Relinquish controls</a><br>"
	dat += "<a href='byond://?src=\ref[src];software=[SOFT_MECH];mech_lights=1'>Toggle lights</a><br>"
	if(M.has_internal_airtank())
		dat += "<a href='byond://?src=\ref[src];software=[SOFT_MECH];mech_airtank=1'>Toggle air tank</a><br>"
	dat += "<a href='byond://?src=\ref[src];software=[SOFT_MECH];mech_lockdir=1'>Lock direction</a><br>"
	if(M.has_internal_airtank())
		dat += "<a href='byond://?src=\ref[src];software=[SOFT_MECH];mech_port=1'>[M.connected_port ? "Disconnect port" : "Connect port"]</a><br>"
	dat += {"<a href='byond://?src=\ref[src];software=[SOFT_MECH];mech_stats=1'>View Stats</a><br>
		<a href='byond://?src=\ref[src];software=[SOFT_MECH];mech_disconnect=1'>Disconnect</a><br>"}
	dat += "</p>"
	return dat
