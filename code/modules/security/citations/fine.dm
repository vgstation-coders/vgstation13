/datum/citation/fine
	citation_type = CITATION_FINE
	var/amount = 0
	var/amount_paid = 0
	var/fine_status = FINE_STATUS_PENDING
	var/approver_name
	var/approver_assignment
	var/collection_timer_id

/datum/citation/fine/New(var/mob/issuer, var/recipient_name, var/reason, var/amount, var/authority_override)
	src.amount = max(1, round(amount))
	..(issuer, recipient_name, reason, authority_override)

/datum/citation/fine/type_label()
	return "Fine"

/datum/citation/fine/status_label()
	return fine_status

/datum/citation/fine/paper_name()
	return "paper - 'Official Fine Notification - [recipient_name]'"

/datum/citation/fine/header_rows()
	. = ..()
	. += list(list("AMOUNT", "$[amount]"))
	if(approver_name && approver_name != issuer_name)
		. += list(list("APPROVED BY", approver_name))
		. += list(list("ASSIGNMENT", approver_assignment))

/datum/citation/fine/body_section()
	return "REASON<br>[reason]<br><br>STATUS<br>[fine_status]"

/datum/citation/fine/log_issued(var/mob/issuer)
	log_admin("[key_name(issuer)] issued a [citation_type] (#[id]) to [recipient_name] for $[amount]: [reason]")

/datum/citation/fine/proc/can_approve(var/obj/item/weapon/card/id/approver_id, var/mob/approver)
	if(approver && approver.hasFullAccess())
		return TRUE
	if(!approver_id)
		return FALSE
	if(amount <= FINE_SELF_APPROVE_LIMIT)
		return (access_security in approver_id.GetAccess())
	return (access_hos in approver_id.GetAccess())

/datum/citation/fine/proc/approve(var/mob/approver, var/obj/item/weapon/card/id/approver_id)
	if(fine_status != FINE_STATUS_PENDING)
		return FALSE
	approver_name = approver.real_name
	approver_assignment = approver_id ? approver_id.assignment : "Unknown"
	fine_status = FINE_STATUS_UNPAID
	log_admin("[key_name(approver)] approved fine #[id] against [recipient_name] for $[amount].")
	notify_recipient_pda("Your fine of $[amount] ([reason]) has been approved and will be deducted from your account.")
	start_collecting()
	return TRUE

/datum/citation/fine/proc/destination_account()
	var/datum/money_account/dept = department_accounts["Security"]
	return dept || station_account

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
	var/datum/money_account/recipient_account = get_money_account_by_name(recipient_name)
	var/datum/money_account/dest = destination_account()
	if(!recipient_account || !dest)
		stop_collecting()
		return
	var/owed = amount - amount_paid
	if(owed <= 0)
		fine_status = FINE_STATUS_PAID
		stop_collecting()
		return
	var/payment = min(owed, recipient_account.money)
	if(payment <= 0)
		return //Nothing to collect yet, keep retrying.
	if(recipient_account.charge(payment, dest, "Fine #[id]: [reason]", "[authority]"))
		amount_paid += payment
		if(amount_paid >= amount)
			fine_status = FINE_STATUS_PAID
			stop_collecting()

/datum/citation/fine/proc/notify_recipient_pda(var/message)
	for(var/obj/item/device/pda/P in PDAs)
		if(P.owner != recipient_name)
			continue
		var/datum/pda_app/messenger/app = locate(/datum/pda_app/messenger) in P.applications
		if(!app)
			return
		app.tnote["[msg_id]"] = "<i><b>&larr; From Nanotrasen Corporate Security:</b></i><br>[message]<br>"
		msg_id++
		if(!app.silent)
			playsound(P.loc, 'sound/machines/twobeep.ogg', 50, 1)
		var/mob/living/L = isliving(P.loc) ? P.loc : get_holder_of_type(P, /mob/living/silicon)
		if(L)
			L.show_message("[bicon(P)] <b>Message from Nanotrasen Corporate Security,</b> \"[message]\"")
		return

/proc/get_money_account_by_name(var/owner_name)
	for(var/datum/money_account/M in all_money_accounts)
		if(M.owner_name == owner_name)
			return M
