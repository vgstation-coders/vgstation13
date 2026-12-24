/*
 * TicketWriter: a handheld unit security staff use to issue Official Cautions on the spot.
 * Fines are issued from the PDA app and records console instead, since they need approval and payment handling.
 */
/obj/item/device/ticket_writer
	name = "TicketWriter"
	desc = "A handheld terminal for issuing Official Cautions to crew. Requires security access to operate."
	icon = 'icons/obj/device.dmi'
	icon_state = "ticketwriter"
	item_state = "electronic"
	w_class = W_CLASS_SMALL
	flags = FPRINT
	slot_flags = SLOT_BELT
	origin_tech = Tc_PROGRAMMING + "=2"
	starting_materials = list(MAT_IRON = 100, MAT_GLASS = 50)
	w_type = RECYK_ELECTRONIC
	var/authority = "Nanotrasen Corporate Security"
	var/citation_paper_type = /obj/item/weapon/paper/citation
	var/printing = FALSE
	// Overrides the printed "Official Caution" label to something else (e.g. "Warning") without
	// needing a whole new citation subtype; null means use the citation's own default.
	var/citation_label_override
	// FALSE lets anyone holding this TicketWriter use it with no ID/access check at all - for the
	// admin-only badmin variant, not for anything a player can otherwise obtain.
	var/requires_access = TRUE
	// Which numeric access required_access checks for on the user's ID: access_security for the
	// standard security TicketWriter, access_cent_general for the Centcom one. A var rather than a
	// hardcoded check, so a subtype can require a different access without overriding has_access().
	var/required_access = access_security
	// Replaces the printed slip's whole neutral (non-record-claiming) flavour line pool for this
	// subtype, instead of the shared default one - null means use the citation's own default.
	var/list/flavour_pool_override
	// FALSE for the Centcom and badmin TicketWriters: see /datum/citation's own station_record var.
	var/station_record = TRUE
	// Played when the paper actually comes out (see write_citation()'s spawn), not when the
	// recipient/reason prompts open.
	var/print_sound = 'sound/effects/dotmatrixprinter.ogg'
	// An optional visible_message shown alongside print_sound, e.g. the badmin writer's cluck.
	// Null means no extra message. "\The [src]" is prepended at print time, so this should just be
	// the verb phrase that follows it (e.g. "clucks as it lays a warning slip.").
	var/print_message

/obj/item/device/ticket_writer/proc/still_usable(var/mob/living/user)
	return (user && !user.incapacitated() && user.is_holding_item(src))

/obj/item/device/ticket_writer/proc/has_access(var/mob/living/user)
	if(!requires_access)
		return TRUE
	if(user && user.hasFullAccess())
		return TRUE
	var/obj/item/weapon/card/id/id = user.get_id_card()
	return id && (required_access in id.GetAccess())

/obj/item/device/ticket_writer/attack_self(mob/living/user)
	if(printing)
		to_chat(user, "<span class='warning'>\The [src] is still printing.</span>")
		return
	if(!has_access(user))
		to_chat(user, "<span class='warning'>\The [src] flashes a denial light. You need security access to use this.</span>")
		return

	//Set before the first input() prompt, and cleared on every early return below, so a second
	//attack_self() can't open a stacked set of dialogs while these are still open.
	printing = TRUE

	var/recipient = copytext(citation_clean_text(input(user, "Recipient name:", "TicketWriter", "") as text), 1, MAX_NAME_LEN)
	if(!still_usable(user))
		printing = FALSE
		return
	if(!length(recipient))
		to_chat(user, "<span class='warning'>You need to specify a recipient.</span>")
		printing = FALSE
		return

	var/reason = copytext(citation_clean_text(input(user, "Reason for the caution:", "TicketWriter", "") as message, allow_newlines = TRUE), 1, MAX_MESSAGE_LEN)
	if(!still_usable(user) || !has_access(user))
		to_chat(user, "<span class='warning'>You can no longer issue this citation.</span>")
		printing = FALSE
		return
	if(!length(trim(reason)))
		to_chat(user, "<span class='warning'>You need to give a reason.</span>")
		printing = FALSE
		return

	write_citation(user, recipient, reason)

// The actual caution creation/printing, with no input() calls, so it can be driven directly by tests
// and by attack_self() once it has its recipient and reason in hand. Returns the new citation,
// mainly so tests can inspect it directly.
/obj/item/device/ticket_writer/proc/write_citation(var/mob/living/user, var/recipient, var/reason)
	printing = TRUE
	var/datum/citation/C = new(user, user.get_id_card(), recipient, reason, authority, citation_label_override, flavour_pool_override, station_record)
	spawn(1 SECONDS)
		printing = FALSE
		if(QDELETED(src))
			return
		playsound(src, print_sound, 40, 1)
		if(print_message)
			visible_message("\The [src] [print_message]")
		var/obj/item/weapon/paper/citation/P = C.print_copy(get_turf(src), citation_paper_type)
		if(still_usable(user))
			user.put_in_hands(P)
	return C

/obj/item/device/ticket_writer/old
	name = "worn TicketWriter"
	desc = "A battered, decade-old TicketWriter. The casing is scratched and the printer head leaves faint, uneven ink."
	icon_state = "ticketwriter_old"
	citation_paper_type = /obj/item/weapon/paper/citation/worn

/obj/item/device/ticket_writer/inspector
	name = "Internal Affairs TicketWriter"
	desc = "A TicketWriter issued to Nanotrasen Internal Affairs inspectors."
	icon_state = "ticketwriter_nt"
	authority = "Nanotrasen Internal Affairs"

// A genuine Centcom-issued TicketWriter: still needs CentCom access (not station security access)
// to use, so a plain security officer's ID isn't enough. Distributed to the ERT leader, the one
// CentCom-affiliated role that routinely visits the station (see striketeams/ert.dm post_equip()).
// Not station security business: doesn't touch crew security records or the station citation log
// (see /datum/citation's station_record), though it's still admin-logged like any other citation.
/obj/item/device/ticket_writer/centcom
	name = "CentCom TicketWriter"
	desc = "A TicketWriter stamped with Central Command's seal, issued to its representatives aboard the station."
	icon_state = "ticketwriter_centcom"
	authority = "Nanotrasen Central Command"
	required_access = access_cent_general
	station_record = FALSE

// Cosmetic admin-only variant: works for anyone holding it, no ID or access needed at all. Doesn't
// touch ckey/admin notes/warnings - it just lets badmins issue in-character Official Warnings, off
// the station's own citation log and crew security records (see /datum/citation's station_record),
// though still admin-logged. Admin-spawn only: not placed in any locker, vendor or loot table.
// "Create Object" lists every /obj subtype automatically (see code/modules/admin/create_object.dm),
// so no extra spawn-list registration is needed for it to show up there.
/obj/item/device/ticket_writer/badmin
	name = "Fowl Play"
	desc = "A chicken-shaped TicketWriter of dubious provenance. It works for whoever is holding it."
	icon_state = "ticketwriter_badmin"
	authority = "Office of Station Administration"
	citation_label_override = "Warning"
	requires_access = FALSE
	station_record = FALSE
	print_sound = 'sound/machines/ya_dun_clucked.ogg'
	print_message = "clucks as it lays a warning slip."
	// In the terse, in-joke tone of vg's own public ban list, minus anything from the list itself.
	flavour_pool_override = list(
		"Appeal on the forums.",
		"Come explain yourself on the forums.",
		"You know what you did.",
		"This is not a warning. This is your FINAL warning.",
		"Rule 0.",
		"Explain yourself in adminhelps. Under 50 words.",
		"Logging out before questioning will not help you.",
		"Probably a griffon. Appeal if this is a mistake.",
		"Give us your top 10 animes and we may reconsider.",
		"Stop lagging the serb.",
		"Bwoink.",
		"Do not remove.",
		"Pomf has been notified.",
	)
