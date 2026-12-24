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

// Labelled by name only (never the account number: some accounts can be opened at an ATM with
// just the number). Duplicate names are disambiguated by job, or a bare counter if even that matches.
/proc/citation_pick_fine_recipient(var/mob/user)
	var/list/candidates = citation_fine_candidate_accounts()
	if(!candidates.len)
		to_chat(user, "<span class='warning'>No eligible crew accounts found.</span>")
		return null
	var/list/name_counts = list()
	for(var/datum/money_account/M in candidates)
		name_counts[M.owner_name] = (name_counts[M.owner_name] || 0) + 1
	var/list/options = list()
	for(var/datum/money_account/M in candidates)
		var/label = M.owner_name
		if(name_counts[M.owner_name] > 1)
			var/datum/data/record/rec = data_core.find_general_record_by_name(M.owner_name)
			if(rec && rec.fields["rank"])
				label = "[M.owner_name] ([rec.fields["rank"]])"
		var/n = 2
		while(label in options)
			label = "[M.owner_name] (#[n])"
			n++
		options[label] = M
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
	// Counts toward the cumulative FINE_SELF_APPROVE_LIMIT per account.
	var/approved_via_security_only = FALSE
	var/collection_timer_id
	// Where amount_paid actually went; set once a payment actually lands and never switched after that - collection pauses, rather than re-resolving, if this account is later disabled.
	var/datum/money_account/paid_to_account
	// FINE_STATUS_PENDING or FINE_STATUS_UNPAID, whichever applied before an appeal, so denying it can restore that.
	var/pre_appeal_status
	var/appeal_reason
	var/appeal_by_name
	var/appeal_by_assignment
	var/void_reason
	var/void_by_name
	var/void_by_assignment
	var/refund_paid = 0
	var/refund_timer_id
	// Once an appeal is denied, the fine can't be appealed again.
	var/appeal_denied = FALSE

/datum/citation/fine/New(var/mob/issuer, var/obj/item/weapon/card/id/issuer_id, var/datum/money_account/recipient_account, var/reason, var/amount)
	src.recipient_account = recipient_account
	src.amount = max(1, min(FINE_MAX_AMOUNT, round(amount)))
	..(issuer, issuer_id, recipient_account.owner_name, reason)

/datum/citation/fine/Destroy()
	stop_collecting()
	stop_refunding()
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
	if(appeal_by_name)
		. += list(list("APPEALED BY", html_encode(appeal_by_name)))
	if(void_by_name)
		. += list(list("VOIDED BY", html_encode(void_by_name)))

/datum/citation/fine/body_section()
	var/list/rows = list(list("REASON", reason_html()), list("STATUS", fine_status))
	if(fine_status == FINE_STATUS_APPEALED && appeal_reason)
		rows += list(list("APPEAL REASON", html_encode(citation_log_line(appeal_reason))))
	if(void_reason)
		rows += list(list("VOID REASON", html_encode(citation_log_line(void_reason))))
	if(refund_owed() > 0)
		rows += list(list("REFUND PENDING", "$[refund_owed()]"))
	return row_table(rows)

/datum/citation/fine/log_issued(var/mob/issuer)
	log_admin("[key_name(issuer)] issued a [citation_type] (#[id]) to [citation_log_line(recipient_name)] for $[amount]: [citation_log_line(reason)]")

// "full"/"hos" bypass the self-approve limit, "security" is subject to it, null can't approve.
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
		if(F == src || !F.approved_via_security_only || F.fine_status == FINE_STATUS_VOIDED)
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
	if(approver_id)
		approver_name = approver_id.registered_name
		approver_assignment = approver_id.assignment
	else
		approver_name = approver.real_name
		approver_assignment = issilicon(approver) ? (isAI(approver) ? "AI" : "Cyborg") : "Unknown"
	fine_status = FINE_STATUS_UNPAID
	log_admin("[key_name(approver)] approved fine #[id] against [citation_log_line(recipient_name)] for $[amount].")
	notify_recipient_pda("Your fine of $[amount] ([reason]) has been approved and will be deducted from your account.")
	start_collecting()
	if(recipient_name)
		var/datum/data/record/security_record = data_core.find_security_record_by_name(recipient_name)
		if(security_record)
			security_record.add_named_comment(html_encode(approver_name), html_encode(approver_assignment), "Fine #[id] approved: status now [fine_status].")
	return TRUE

// HoS, Captain or full access (admin ghosts included); silicons never qualify. Any status but Voided is eligible, since this also backs granting an appeal by voiding it.
/datum/citation/fine/proc/can_void(var/obj/item/weapon/card/id/approver_id, var/mob/approver)
	if(fine_status == FINE_STATUS_VOIDED)
		return FALSE
	if(issilicon(approver))
		return FALSE
	if(approver && approver.hasFullAccess())
		return TRUE
	return (approver_id && ((access_hos in approver_id.GetAccess()) || (access_captain in approver_id.GetAccess())))

/datum/citation/fine/proc/void(var/mob/approver, var/obj/item/weapon/card/id/approver_id, var/reason)
	if(!can_void(approver_id, approver))
		return FALSE
	fine_status = FINE_STATUS_VOIDED
	pre_appeal_status = null
	void_reason = reason
	stop_collecting()
	if(approver_id)
		void_by_name = approver_id.registered_name
		void_by_assignment = approver_id.assignment
	else
		void_by_name = approver.real_name
		void_by_assignment = "Unknown"
	log_admin("[key_name(approver)] voided fine #[id] against [citation_log_line(recipient_name)] for $[amount]: [citation_log_line(reason)]")
	if(recipient_name)
		var/datum/data/record/security_record = data_core.find_security_record_by_name(recipient_name)
		if(security_record)
			security_record.add_named_comment(html_encode(void_by_name), html_encode(void_by_assignment), "Fine #[id] voided: [html_encode(citation_log_line(reason))]")
	start_refunding()
	if(amount_paid <= 0)
		notify_recipient_pda("Your fine #[id] has been voided.")
	else if(refund_owed() <= 0)
		notify_recipient_pda("Your fine #[id] has been voided; $[refund_paid] refunded.")
	else
		notify_recipient_pda("Your fine #[id] has been voided; $[refund_paid] refunded, $[refund_owed()] more to follow.")
	return TRUE

// Internal Affairs access (access_lawyer, same as the IAA TicketWriter); silicons never qualify. A Pending or Unpaid fine can be appealed, but only once ever (appeal_denied).
/datum/citation/fine/proc/can_file_appeal(var/obj/item/weapon/card/id/filer_id, var/mob/filer)
	if(fine_status != FINE_STATUS_PENDING && fine_status != FINE_STATUS_UNPAID)
		return FALSE
	if(appeal_denied)
		return FALSE
	if(issilicon(filer))
		return FALSE
	return (filer_id && (access_lawyer in filer_id.GetAccess()))

/datum/citation/fine/proc/file_appeal(var/mob/filer, var/obj/item/weapon/card/id/filer_id, var/reason)
	if(!can_file_appeal(filer_id, filer))
		return FALSE
	pre_appeal_status = fine_status
	fine_status = FINE_STATUS_APPEALED
	appeal_reason = reason
	stop_collecting()
	if(filer_id)
		appeal_by_name = filer_id.registered_name
		appeal_by_assignment = filer_id.assignment
	else
		appeal_by_name = filer.real_name
		appeal_by_assignment = "Unknown"
	log_admin("[key_name(filer)] filed an appeal on fine #[id] against [citation_log_line(recipient_name)]: [citation_log_line(reason)]")
	if(recipient_name)
		var/datum/data/record/security_record = data_core.find_security_record_by_name(recipient_name)
		if(security_record)
			security_record.add_named_comment(html_encode(appeal_by_name), html_encode(appeal_by_assignment), "Fine #[id] appealed: [html_encode(citation_log_line(reason))]")
	notify_recipient_pda("An appeal has been filed on your fine #[id].")
	return TRUE

// Resolves an appeal against the recipient: the fine returns to its pre-appeal status and (if that's Unpaid) collection resumes. The other resolution is void(), which grants the appeal.
/datum/citation/fine/proc/deny_appeal(var/mob/resolver, var/obj/item/weapon/card/id/resolver_id)
	if(fine_status != FINE_STATUS_APPEALED || !can_void(resolver_id, resolver))
		return FALSE
	fine_status = pre_appeal_status
	pre_appeal_status = null
	appeal_denied = TRUE
	var/resolver_name = resolver_id ? resolver_id.registered_name : resolver.real_name
	var/resolver_assignment = resolver_id ? resolver_id.assignment : "Unknown"
	log_admin("[key_name(resolver)] denied the appeal on fine #[id] against [citation_log_line(recipient_name)], restoring it.")
	if(recipient_name)
		var/datum/data/record/security_record = data_core.find_security_record_by_name(recipient_name)
		if(security_record)
			security_record.add_named_comment(html_encode(resolver_name), html_encode(resolver_assignment), "Fine #[id] appeal denied: fine stands.")
	notify_recipient_pda("The appeal on your fine #[id] was denied; it stands.")
	if(fine_status == FINE_STATUS_UNPAID)
		start_collecting()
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
		return //Keep retrying.
	var/datum/money_account/dest = paid_to_account || destination_account()
	if(!dest || dest.disabled)
		return //Keep pending/paused: no usable destination right now. Doesn't re-resolve once paid_to_account is set.
	var/owed = amount - amount_paid
	if(owed <= 0)
		fine_status = FINE_STATUS_PAID
		stop_collecting()
		return
	var/payment = min(owed, recipient_account.money)
	if(payment <= 0)
		return //Keep retrying.
	if(recipient_account.charge(payment, dest, "Fine #[id]: [citation_log_line(reason)]", "[authority]"))
		paid_to_account = dest
		amount_paid += payment
		if(amount_paid >= amount)
			fine_status = FINE_STATUS_PAID
			stop_collecting()

/datum/citation/fine/proc/refund_owed()
	return amount_paid - refund_paid

/datum/citation/fine/proc/start_refunding()
	process_refund()
	if(refund_owed() > 0 && !refund_timer_id)
		refund_timer_id = addtimer(new /callback(src, nameof(src::process_refund())), FINE_COLLECTION_RETRY_DELAY, TIMER_LOOP | TIMER_STOPPABLE)

/datum/citation/fine/proc/stop_refunding()
	if(refund_timer_id)
		deltimer(refund_timer_id)
		refund_timer_id = null

/datum/citation/fine/proc/process_refund()
	var/owed = refund_owed()
	if(owed <= 0)
		stop_refunding()
		return
	if(!paid_to_account || !(paid_to_account in all_money_accounts))
		stop_refunding() //The account the fine was paid into is gone; nothing left to refund from.
		return
	if(!recipient_account || !(recipient_account in all_money_accounts))
		stop_refunding() //The recipient's account is gone; nothing left to refund to.
		return
	if(paid_to_account.disabled || recipient_account.disabled)
		return //Keep retrying: an account is only temporarily disabled, not gone.
	var/refund_amount = min(owed, paid_to_account.money)
	if(refund_amount <= 0)
		return //Keep retrying.
	if(paid_to_account.charge(refund_amount, recipient_account, "Refund: Fine #[id] voided", "[authority]"))
		refund_paid += refund_amount
		if(refund_owed() <= 0)
			if(refund_timer_id) //Only the retry timer gets here; the initial attempt in void() reports its own result.
				notify_recipient_pda("The rest of your fine #[id]'s refund has come through; $[refund_paid] refunded in total.")
			stop_refunding()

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
