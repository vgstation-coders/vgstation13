/*
 * Security citations: Official Cautions and Fines.
 */

var/global/list/datum/citation/all_citations = list()

// A security-module cyborg has no ID card, so it's recognised by module instead. pAIs are
// explicitly excluded: they inherit hasFullAccess() from /mob/living/silicon but shouldn't issue.
/proc/has_citation_access(var/mob/user, var/obj/item/weapon/card/id/user_id)
	if(user && !ispAI(user) && user.hasFullAccess())
		return TRUE
	if(user_id && (access_security in user_id.GetAccess()))
		return TRUE
	if(isrobot(user))
		var/mob/living/silicon/robot/R = user
		return istype(R.module, /obj/item/weapon/robot_module/security)
	return FALSE

// Kept raw, html_encode()d only at render time; allow_newlines preserves the reason's line breaks.
// ';' and '=' are stripped too: a recipient name ends up in a paper's browse() window id, where
// either character could inject extra browse options.
/proc/citation_clean_text(var/t, var/allow_newlines = FALSE)
	t = trim(strip_html_simple(t))
	if(!allow_newlines)
		t = replacetext(t, "\n", " ")
	t = replacetext(t, ";", "")
	t = replacetext(t, "=", "")
	return t

/proc/citation_log_line(var/t)
	return replacetext(t, "\n", " ")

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
	// Only TRUE once a matching security record is actually found and commented.
	var/record_commented = FALSE
	// Overrides the printed label (e.g. "Warning") without a new citation subtype.
	var/type_label_override
	// FALSE keeps Centcom/badmin citations off crew records and all_citations; still admin-logged.
	var/station_record = TRUE

/datum/citation/New(var/mob/issuer, var/obj/item/weapon/card/id/issuer_id, var/recipient_name, var/reason, var/authority_override, var/type_label_override, var/list/flavour_pool_override, var/station_record = TRUE)
	..()
	if(type_label_override)
		src.type_label_override = type_label_override
	src.station_record = station_record
	id = num2hex(rand(1, 16777215), 6)
	issue_time = "[current_date_string] [worldtime2text()]"
	if(authority_override)
		authority = authority_override
	src.recipient_name = recipient_name
	src.reason = reason
	if(issuer_id)
		issuer_name = issuer_id.registered_name
		issuer_assignment = issuer_id.assignment
	else if(issuer)
		issuer_name = issuer.real_name
		issuer_assignment = issilicon(issuer) ? (isAI(issuer) ? "AI" : "Cyborg") : "Unknown"

	if(station_record && recipient_name)
		var/datum/data/record/security_record = data_core.find_security_record_by_name(recipient_name)
		if(security_record)
			security_record.add_named_comment(html_encode(issuer_name), html_encode(issuer_assignment), record_comment_text())
			record_commented = TRUE

	if(record_commented)
		flavour_text = pick(record_claim_flavour_pool())
	else
		var/list/neutral_flavour = flavour_pool_override ? flavour_pool_override : list(
			"Filed under the authority of [authority].",
			"Retain this slip for your personnel file.",
			"Have a productive remainder of your shift.",
			"Compliance is appreciated, not optional.",
		)
		flavour_text = pick(neutral_flavour)
	if(station_record)
		all_citations += src
	log_issued(issuer)

/datum/citation/Destroy()
	all_citations -= src
	return ..()

/datum/citation/proc/log_issued(var/mob/issuer)
	log_admin("[key_name(issuer)] issued a [citation_type] (#[id]) to [citation_log_line(recipient_name)]: [citation_log_line(reason)]")

/datum/citation/proc/type_label()
	return type_label_override || "Caution"

// Exposed separately (not inlined into New()) so tests can assert membership deterministically
// instead of sampling pick() over many iterations.
/datum/citation/proc/record_claim_flavour_pool()
	return list(
		"This has been noted on your record.",
		"Filed under the authority of [authority].",
	)

// Fines override this to add the amount. The attribution ("Made by X (Y)") already comes from
// add_named_comment(), so this doesn't repeat it.
/datum/citation/proc/record_comment_text()
	return "[type_label()] #[id]: [html_encode(citation_log_line(reason))]"

/datum/citation/proc/status_label()
	return "-"

/datum/citation/proc/paper_name()
	return "paper - 'Official [type_label()] - [recipient_name]'"

/datum/citation/proc/header_rows()
	. = list()
	. += list(list("RECIPIENT", html_encode(recipient_name)))
	. += list(list("ISSUED BY", html_encode(issuer_name)))
	. += list(list("ASSIGNMENT", html_encode(issuer_assignment)))

/datum/citation/proc/reason_html()
	return replacetext(html_encode(reason), "\n", "<br>")

/datum/citation/proc/body_section()
	return row_table(list(list("REASON", reason_html())))

// Solid bars, sized deterministically from id. Table cells rather than inline-block divs, so
// BYOND's old IE rendering engine lays them out in a row instead of stacking them.
/datum/citation/proc/render_barcode()
	var/seed = hex2num(id) || 1
	var/dat = "<table style='margin:6px auto 0 auto;width:60%;height:30px;border-collapse:collapse;' cellspacing='0' cellpadding='0'><tr>"
	for(var/i = 0, i < 40, i++)
		var/bar_width = 2 + ((seed >> ((i * 5) % 24)) & 3)
		dat += "<td style='width:[bar_width]px;background:#453425;'></td><td style='width:1px;'></td>"
	dat += "</tr></table>"
	return dat

// value_nowrap keeps one row (e.g. the date) from wrapping; other rows wrap normally.
/datum/citation/proc/row_table(var/list/rows, var/value_nowrap = FALSE)
	var/value_style = value_nowrap ? "white-space:nowrap;" : "word-wrap:break-word;overflow-wrap:break-word;"
	var/dat = "<table style='width:100%;border-collapse:collapse;table-layout:fixed;'>"
	for(var/list/row in rows)
		dat += "<tr><td style='width:36%;white-space:nowrap;'>[row[1]]</td><td style='[value_style]'>[row[2]]</td></tr>"
	dat += "</table>"
	return dat

/datum/citation/proc/rule()
	return "<div style='border-top:1px dashed #453425;margin:3px 0;'></div>"

// Scoped to this div (not <body>, which would also restyle the console/PDA window this gets
// embedded into) - see print_copy(), which separately backgrounds the printed paper's own window.
/datum/citation/proc/render_info()
	var/dat = "<div style='font-family:\"Courier New\",monospace;color:#453425;background:#f6e4ab;padding:6px;'>"
	dat += "<center><b>OFFICIAL [uppertext(type_label())]</b><br>[authority]<br>[station_name()]</center><br>"
	dat += row_table(list(list("DATE OF ISSUE", issue_time)), TRUE)
	dat += rule()
	dat += row_table(header_rows())
	dat += rule()
	dat += body_section()
	dat += rule()
	dat += "<center>[flavour_text]<br>[render_barcode()]</center>"
	dat += "</div>"
	return dat

/datum/citation/proc/print_copy(var/turf/drop_loc, var/paper_type = /obj/item/weapon/paper/citation)
	var/obj/item/weapon/paper/citation/P = new paper_type(drop_loc)
	P.name = html_encode(paper_name())
	P.window_title = html_encode("Official [type_label()] - [recipient_name]")
	P.extra_head = "<style>body{margin:0;background:#f6e4ab;}</style>"
	P.info = render_info()
	P.update_icon()
	return P
