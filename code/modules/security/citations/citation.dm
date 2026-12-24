/*
 * Security citations: Official Cautions and Fines.
 * One /datum/citation per issued ticket, kept in the round-wide list below for the records console/PDA app log.
 */

var/global/list/datum/citation/all_citations = list()

// Shared by the TicketWriter, the records console and the security PDA app.
/proc/has_citation_access(var/mob/user, var/obj/item/weapon/card/id/user_id)
	if(user && user.hasFullAccess())
		return TRUE
	return (user_id && (access_security in user_id.GetAccess()))

/datum/citation
	var/id
	var/issue_time
	var/authority = "Nanotrasen Corporate Security"
	var/citation_type = CITATION_CAUTION
	var/recipient_name
	var/issuer_name
	var/issuer_assignment
	var/reason
	var/flavour_text

/datum/citation/New(var/mob/issuer, var/recipient_name, var/reason, var/authority_override)
	..()
	id = num2hex(rand(1, 16777215), 6)
	issue_time = "[current_date_string] [worldtime2text()]"
	if(authority_override)
		authority = authority_override
	src.recipient_name = recipient_name
	src.reason = reason
	if(issuer)
		issuer_name = issuer.real_name
		var/obj/item/weapon/card/id/issuer_id = issuer.get_id_card()
		issuer_assignment = issuer_id ? issuer_id.assignment : "Unknown"
	flavour_text = pick(
		"Filed under the authority of [authority].",
		"Retain this slip for your personnel file.",
		"Have a productive remainder of your shift.",
		"Compliance is appreciated, not optional.",
		"This has been noted on your record.",
	)
	all_citations += src
	log_issued(issuer)

/datum/citation/proc/log_issued(var/mob/issuer)
	log_admin("[key_name(issuer)] issued a [citation_type] (#[id]) to [recipient_name]: [reason]")

/datum/citation/proc/type_label()
	return "Caution"

/datum/citation/proc/status_label()
	return "-"

/datum/citation/proc/paper_name()
	return "paper - 'Official [type_label()] - [recipient_name]'"

/datum/citation/proc/header_rows()
	. = list()
	. += list(list("RECIPIENT", recipient_name))
	. += list(list("ISSUED BY", issuer_name))
	. += list(list("ASSIGNMENT", issuer_assignment))

/datum/citation/proc/body_section()
	return "REASON<br>[reason]"

/datum/citation/proc/flavour_line()
	return flavour_text

/datum/citation/proc/render_barcode()
	var/dat = ""
	for(var/i = 1, i <= length(id), i++)
		dat += (text2ascii(id, i) % 2) ? "||" : "|"
	return "<span style='font-family:\"Courier New\",monospace;letter-spacing:1px;'>[dat]</span>"

/datum/citation/proc/row_table(var/list/rows)
	var/dat = "<table style='width:100%;border-collapse:collapse;'>"
	for(var/list/row in rows)
		dat += "<tr><td style='width:45%;'>[row[1]]</td><td>[row[2]]</td></tr>"
	dat += "</table>"
	return dat

/datum/citation/proc/rule()
	return "<div style='border-top:1px dashed #453425;margin:3px 0;'></div>"

/datum/citation/proc/render_info()
	var/dat = "<div style='font-family:\"Courier New\",monospace;color:#453425;background-color:#f6e4ab;padding:6px;'>"
	dat += "<center><b>[authority]</b><br>[station_name()]</center><br>"
	dat += row_table(list(list("DATE OF ISSUE", issue_time)))
	dat += rule()
	dat += row_table(header_rows())
	dat += rule()
	dat += body_section()
	dat += rule()
	dat += "<center>[flavour_line()]<br>[render_barcode()]</center>"
	dat += "</div>"
	return dat

/datum/citation/proc/print_copy(var/turf/drop_loc, var/paper_type = /obj/item/weapon/paper/citation)
	var/obj/item/weapon/paper/citation/P = new paper_type(drop_loc)
	P.name = paper_name()
	P.info = render_info()
	P.update_icon()
	return P
