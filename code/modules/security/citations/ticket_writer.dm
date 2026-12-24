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
	// Overrides the printed label (e.g. "Warning"); null uses the citation's own default.
	var/citation_label_override
	// Null skips the access check entirely, unless requires_admin below also applies.
	var/required_access = access_security
	// TRUE requires the user's client to hold admin rights, regardless of required_access.
	var/requires_admin = FALSE
	// Replaces the citation's neutral flavour-line pool for this subtype.
	var/list/flavour_pool_override
	var/station_record = TRUE
	// Plays when the paper actually prints, not when the prompts open.
	var/print_sound = 'sound/effects/dotmatrixprinter.ogg'
	// Shown alongside print_sound; "\The [src] " is prepended automatically.
	var/print_message
	// How long the paper takes to actually print. Lowered in tests to avoid real sleeps.
	var/print_delay = 1 SECONDS

/obj/item/device/ticket_writer/proc/still_usable(var/mob/living/user)
	return (user && !user.incapacitated() && user.is_holding_item(src))

/obj/item/device/ticket_writer/proc/has_access(var/mob/living/user)
	if(requires_admin)
		return user.check_rights(R_ADMIN)
	if(!required_access)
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
		to_chat(user, "<span class='warning'>\The [src] flashes a denial light. You lack the required access.</span>")
		return

	//Prevents a second attack_self() from stacking dialogs while these are still open.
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

// Lets the Adminism Fowl Play file under its follower's current (possibly renamed) deity.
/obj/item/device/ticket_writer/proc/effective_authority(var/mob/living/user)
	return authority

// No input() calls, so tests can drive this directly.
/obj/item/device/ticket_writer/proc/write_citation(var/mob/living/user, var/recipient, var/reason)
	printing = TRUE
	var/datum/citation/C = new(user, user.get_id_card(), recipient, reason, effective_authority(user), citation_label_override, flavour_pool_override, station_record)
	spawn(print_delay)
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
	required_access = access_lawyer

/obj/item/device/ticket_writer/centcom
	name = "CentCom TicketWriter"
	desc = "A TicketWriter stamped with Central Command's seal, issued to its representatives aboard the station."
	icon_state = "ticketwriter_centcom"
	authority = "Nanotrasen Central Command"
	required_access = access_cent_general
	station_record = FALSE

// Admin-spawn only; also checks the holder's client for admin rights at use, since an emagged
// material synthesizer can produce any /obj/item/device and hand this to a non-admin otherwise.
/obj/item/device/ticket_writer/badmin
	name = "Fowl Play"
	desc = "A chicken-shaped TicketWriter of dubious provenance. It works for whoever is holding it."
	icon_state = "ticketwriter_badmin"
	authority = "Office of Station Administration"
	citation_label_override = "Warning"
	required_access = null
	requires_admin = TRUE
	station_record = FALSE
	print_sound = 'sound/machines/ya_dun_clucked.ogg'
	print_message = "clucks as it lays a warning slip."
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

// The Adminism chaplain's own Fowl Play. Works for its holder's own faith (the chaplain, and
// anyone they convert; see /datum/religion/admins/equip_chaplain()) as well as real admins.
/obj/item/device/ticket_writer/badmin/adminism
	desc = "A chicken-shaped TicketWriter, blessed in the name of The Adminbus. It works for its followers, or for real admins."

/obj/item/device/ticket_writer/badmin/adminism/has_access(var/mob/living/user)
	if(istype(user?.mind?.faith, /datum/religion/admins))
		return TRUE
	return ..()

/obj/item/device/ticket_writer/badmin/adminism/effective_authority(var/mob/living/user)
	var/datum/religion/admins/faith = user?.mind?.faith
	if(istype(faith))
		return faith.deity_name
	return ..()
