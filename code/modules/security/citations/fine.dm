// Crew accounts eligible to be fined: no hidden, department, station, or disabled accounts.
/proc/citation_fine_candidate_accounts()
	var/list/excluded = list()
	for(var/dept in department_accounts)
		excluded[department_accounts[dept]] = TRUE
	var/list/candidates = list()
	for(var/datum/money_account/M in all_money_accounts)
		if(M.hidden || M.disabled || M == station_account || excluded[M])
			continue
		candidates += M
	return candidates

// Lets the user pick one of the above by name, then resolves straight to the account object:
// nothing re-looks the choice up by name afterwards.
/proc/citation_pick_fine_recipient(var/mob/user)
	var/list/candidates = citation_fine_candidate_accounts()
	if(!candidates.len)
		to_chat(user, "<span class='warning'>No eligible crew accounts found.</span>")
		return null
	var/list/options = list()
	for(var/datum/money_account/M in candidates)
		options["[M.owner_name] (#[M.account_number])"] = M
	var/choice = input(user, "Recipient account:", "Citations", null) as null|anything in options
	if(!choice)
		return null
	return options[choice]

/datum/citation/fine
	citation_type = CITATION_FINE
	var/datum/money_account/recipient_account
	var/amount = 0
	var/amount_paid = 0
	var/fine_status = FINE_STATUS_PENDING
	var/approver_name
	var/approver_assignment
	// TRUE only if this fine was approved using plain access_security (not full access, not access_hos).
	// Cumulative fines approved this way against the same account count toward FINE_SELF_APPROVE_LIMIT.
	var/approved_via_security_only = FALSE
	var/collection_timer_id

/datum/citation/fine/New(var/mob/issuer, var/obj/item/weapon/card/id/issuer_id, var/datum/money_account/recipient_account, var/reason, var/amount, var/authority_override)
	src.recipient_account = recipient_account
	src.amount = max(1, min(FINE_MAX_AMOUNT, round(amount)))
	..(issuer, issuer_id, recipient_account.owner_name, reason, authority_override)

/datum/citation/fine/Destroy()
	stop_collecting()
	return ..()

/datum/citation/fine/type_label()
	return "Fine"

/datum/citation/fine/record_comment_text()
	return "[..()] Amount: $[amount]."

/datum/citation/fine/status_label()
	return fine_status

/datum/citation/fine/paper_name()
	return "paper - 'Official Fine Notification - [recipient_name]'"

/datum/citation/fine/header_rows()
	. = ..()
	. += list(list("AMOUNT", "$[amount]"))
	if(approver_name && approver_name != issuer_name)
		. += list(list("APPROVED BY", html_encode(approver_name)))
		. += list(list("ASSIGNMENT", html_encode(approver_assignment)))

/datum/citation/fine/body_section()
	return row_table(list(list("REASON", reason_html()), list("STATUS", fine_status)))

/datum/citation/fine/log_issued(var/mob/issuer)
	log_admin("[key_name(issuer)] issued a [citation_type] (#[id]) to [citation_log_line(recipient_name)] for $[amount]: [citation_log_line(reason)]")

// Classifies what level of access approver/approver_id bring to THIS fine:
// "full" (hasFullAccess(), e.g. captain/admin ghost - bypasses the limit, doesn't count toward it),
// "hos" (access_hos - also bypasses the limit), "security" (access_security - subject to the
// cumulative limit), or null (no access at all, including any silicon, which can never approve).
/datum/citation/fine/proc/approval_tier(var/obj/item/weapon/card/id/approver_id, var/mob/approver)
	if(issilicon(approver))
		return null
	if(approver && approver.hasFullAccess())
		return "full"
	if(!approver_id)
		return null
	if(access_hos in approver_id.GetAccess())
		return "hos"
	if(access_security in approver_id.GetAccess())
		return "security"
	return null

/datum/citation/fine/proc/cumulative_security_approved_total()
	var/total = 0
	for(var/datum/citation/fine/F in all_citations)
		if(F == src || !F.approved_via_security_only)
			continue
		if(F.recipient_account == recipient_account)
			total += F.amount
	return total

/datum/citation/fine/proc/can_approve(var/obj/item/weapon/card/id/approver_id, var/mob/approver)
	var/tier = approval_tier(approver_id, approver)
	if(!tier)
		return FALSE
	if(tier == "security" && (amount + cumulative_security_approved_total()) > FINE_SELF_APPROVE_LIMIT)
		return FALSE
	return TRUE

/datum/citation/fine/proc/approve(var/mob/approver, var/obj/item/weapon/card/id/approver_id)
	if(fine_status != FINE_STATUS_PENDING)
		return FALSE
	approved_via_security_only = (approval_tier(approver_id, approver) == "security")
	approver_name = approver.real_name
	approver_assignment = approver_id ? approver_id.assignment : "Unknown"
	fine_status = FINE_STATUS_UNPAID
	log_admin("[key_name(approver)] approved fine #[id] against [citation_log_line(recipient_name)] for $[amount].")
	notify_recipient_pda("Your fine of $[amount] ([reason]) has been approved and will be deducted from your account.")
	start_collecting()
	// A short follow-up, not a repeat of the full issuance comment: just enough to keep the record
	// current with the approval and whether start_collecting() already paid it off.
	var/datum/data/record/security_record = citation_find_security_record(recipient_name)
	if(security_record)
		security_record.add_named_comment(approver_name, approver_assignment, "Fine #[id] approved: status now [fine_status].")
	return TRUE

/datum/citation/fine/proc/destination_account()
	var/datum/money_account/dept = department_accounts["Security"]
	if(dept && !dept.disabled && !dept.hidden)
		return dept
	if(station_account && !station_account.disabled)
		return station_account
	return null

/datum/citation/fine/proc/start_collecting()
	collect_payment()
	if(fine_status != FINE_STATUS_PAID && !collection_timer_id)
		collection_timer_id = addtimer(new /callback(src, nameof(src::collect_payment())), FINE_COLLECTION_RETRY_DELAY, TIMER_LOOP | TIMER_STOPPABLE)

/datum/citation/fine/proc/stop_collecting()
	if(collection_timer_id)
		deltimer(collection_timer_id)
		collection_timer_id = null

/datum/citation/fine/proc/collect_payment()
	if(fine_status != FINE_STATUS_UNPAID)
		stop_collecting()
		return
	if(!recipient_account || recipient_account.disabled)
		return //The account's out of action for now; keep retrying instead of charging it.
	var/datum/money_account/dest = destination_account()
	if(!dest)
		return //No valid destination to collect into yet; keep the collection pending.
	var/owed = amount - amount_paid
	if(owed <= 0)
		fine_status = FINE_STATUS_PAID
		stop_collecting()
		return
	var/payment = min(owed, recipient_account.money)
	if(payment <= 0)
		return //Nothing to collect yet, keep retrying.
	if(recipient_account.charge(payment, dest, "Fine #[id]: [citation_log_line(reason)]", "[authority]"))
		amount_paid += payment
		if(amount_paid >= amount)
			fine_status = FINE_STATUS_PAID
			stop_collecting()

/datum/citation/fine/proc/notify_recipient_pda(var/message)
	var/obj/machinery/message_server/server
	if(message_servers)
		for(var/obj/machinery/message_server/MS in message_servers)
			if(MS.is_functioning())
				server = MS
				break
	for(var/obj/item/device/pda/P in PDAs)
		if(P.owner != recipient_name)
			continue
		var/datum/pda_app/messenger/app = locate(/datum/pda_app/messenger) in P.applications
		if(!app)
			continue
		if(server)
			server.send_pda_message(P.owner, authority, message)
		app.tnote["[msg_id]"] = "<i><b>&larr; From [authority]:</b></i><br>[html_encode(message)]<br>"
		msg_id++
		if(!app.silent)
			playsound(P.loc, 'sound/machines/twobeep.ogg', 50, 1)
		for(var/mob/O in hearers(3, get_turf(P)))
			if(!app.silent)
				O.show_message("[bicon(P)] *[app.ttone]*")
		var/mob/living/L = isliving(P.loc) ? P.loc : get_holder_of_type(P, /mob/living/silicon)
		if(L)
			L.show_message("[bicon(P)] <b>Message from [authority],</b> \"[html_encode(message)]\"")
