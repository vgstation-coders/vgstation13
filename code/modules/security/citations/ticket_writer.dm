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

/obj/item/device/ticket_writer/proc/still_usable(var/mob/living/user)
	return (user && !user.incapacitated() && user.is_holding_item(src))

/obj/item/device/ticket_writer/attack_self(mob/living/user)
	if(printing)
		to_chat(user, "<span class='warning'>\The [src] is still printing.</span>")
		return
	if(!has_citation_access(user, user.get_id_card()))
		to_chat(user, "<span class='warning'>\The [src] flashes a denial light. You need security access to use this.</span>")
		return

	var/recipient = copytext(sanitize(input(user, "Recipient name:", "TicketWriter", "") as text), 1, MAX_NAME_LEN)
	if(!still_usable(user))
		return
	if(!length(trim(recipient)))
		to_chat(user, "<span class='warning'>You need to specify a recipient.</span>")
		return

	var/reason = copytext(sanitize(input(user, "Reason for the caution:", "TicketWriter", "") as message), 1, MAX_MESSAGE_LEN)
	if(!still_usable(user) || !has_citation_access(user, user.get_id_card()))
		to_chat(user, "<span class='warning'>You can no longer issue this citation.</span>")
		return
	if(!length(trim(reason)))
		to_chat(user, "<span class='warning'>You need to give a reason.</span>")
		return

	printing = TRUE
	playsound(user, 'sound/effects/dotmatrixprinter.ogg', 40, 1)
	var/datum/citation/C = new(user, recipient, reason, authority)
	spawn(1 SECONDS)
		printing = FALSE
		var/obj/item/weapon/paper/citation/P = C.print_copy(get_turf(src), citation_paper_type)
		if(still_usable(user))
			user.put_in_hands(P)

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
