// pAI side of the exosuit pilot and co-pilot link. The chassis side lives in
// code/modules/mecha/mecha_pai.dm.
//
// The pAI never leaves its card: the card sits in the chassis slot and the mob
// is only pointed at by occupant when it pilots. get_mecha() is therefore the
// one place that knows whether the card is slotted, and every access and UI
// decision below goes through it.

/mob/living/silicon/pai/proc/get_mecha()
	if(!card)
		return null
	if(istype(card.loc, /obj/mecha))
		var/obj/mecha/M = card.loc
		if(M.integratedpai == card)
			return M
	return null

// A real pAI has a client; the unit tests use a card-bound, client-less pAI and
// override this hook instead of weakening the production check.
/mob/living/silicon/pai/proc/pai_has_client()
	return !!client

// A pAI inside a chassis must not hand out the silicon's all access: doors stay
// shut unless the exosuit's own operation keycodes open them.
/mob/living/silicon/pai/GetAccess()
	if(get_mecha())
		return list()
	return ..()

/mob/living/silicon/pai/hasFullAccess()
	if(get_mecha())
		return FALSE
	return ..()

// The future-proof data seam: one proc for the HTML screen today and any TGUI
// or diegetic cockpit later.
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
		// get_charge() already honoured any equipment override (e.g. a relay).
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
