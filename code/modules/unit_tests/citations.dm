// Security citations: TicketWriter cautions, console/PDA fines, approval and payment collection.

/datum/unit_test/citations
	abstract_type = /datum/unit_test/citations
	var/list/datum/money_account/registered_accounts
	var/had_security_dept_override = FALSE
	var/datum/money_account/old_security_dept

/datum/unit_test/citations/New()
	..()
	registered_accounts = list()

/datum/unit_test/citations/Destroy()
	if(registered_accounts)
		all_money_accounts -= registered_accounts
		registered_accounts = null
	if(had_security_dept_override)
		department_accounts["Security"] = old_security_dept
	..()

/// A money account registered in all_money_accounts (so get_money_account_by_name() can find it) and
/// unregistered again when the test ends, whether it passed or not.
/datum/unit_test/citations/proc/make_account(var/owner_name, var/starting_money = 0)
	var/datum/money_account/M = allocate(/datum/money_account)
	M.owner_name = owner_name
	M.account_number = rand(100000, 999999)
	M.money = starting_money
	all_money_accounts += M
	registered_accounts += M
	return M

/// Points the Security department account at M for the test, restoring whatever was there before on cleanup.
/datum/unit_test/citations/proc/override_security_dept(var/datum/money_account/M)
	if(!had_security_dept_override)
		had_security_dept_override = TRUE
		old_security_dept = department_accounts["Security"]
	department_accounts["Security"] = M

/// A human with an ID card (held, not worn, so get_id_card() still finds it) carrying the given access.
/datum/unit_test/citations/proc/make_officer(var/list/access = list(access_security), var/assignment = "Security Officer", var/name = "Officer Test")
	var/mob/living/carbon/human/officer = parity_human()
	officer.real_name = name
	var/obj/item/weapon/card/id/card = parity_id(access, name)
	card.assignment = assignment
	officer.put_in_hands(card)
	return officer

/datum/unit_test/citations/caution_creation/start()
	var/mob/living/carbon/human/officer = make_officer()
	var/admin_log_before = admin_log.len

	var/datum/citation/C = allocate(/datum/citation, officer, "Perp McGee", "Loitering in the hallway")
	TEST_ASSERT(C.id && length(C.id) == 6, "a caution gets a 6-character id")
	TEST_ASSERT_EQUAL(C.citation_type, CITATION_CAUTION, "a plain citation is a caution")
	TEST_ASSERT_EQUAL(C.recipient_name, "Perp McGee", "recipient_name is stored")
	TEST_ASSERT_EQUAL(C.reason, "Loitering in the hallway", "reason is stored")
	TEST_ASSERT_EQUAL(C.issuer_name, officer.real_name, "issuer_name comes from the issuing mob")
	TEST_ASSERT_EQUAL(C.issuer_assignment, "Security Officer", "issuer_assignment comes from the issuer's ID")
	TEST_ASSERT(C in all_citations, "the citation is kept in the round-wide log")

	TEST_ASSERT_EQUAL(admin_log.len, admin_log_before + 1, "issuing a citation adds exactly one admin log line")
	var/last_log = admin_log[admin_log.len]
	TEST_ASSERT(findtext(last_log, "issued a caution"), "the log line names the citation type")
	TEST_ASSERT(findtext(last_log, "Perp McGee"), "the log line names the recipient")
	TEST_ASSERT(findtext(last_log, C.id), "the log line names the citation id")

	var/obj/item/weapon/paper/citation/P = C.print_copy(run_loc_bottom_left)
	allocated += P
	TEST_ASSERT(findtext(P.name, "Official Caution"), "the printed paper's name says Official Caution")
	TEST_ASSERT(findtext(P.info, "Perp McGee"), "the printed paper shows the recipient")
	TEST_ASSERT(findtext(P.info, "Loitering in the hallway"), "the printed paper shows the reason")
	TEST_ASSERT_EQUAL(P.icon_state, initial(P.icon_state), "a citation paper never gets the base paper's _words overlay state")

/datum/unit_test/citations/access_denial/start()
	var/mob/living/carbon/human/bystander = parity_human()
	TEST_ASSERT(!has_citation_access(bystander, null), "no ID and no admin access is refused")

	var/obj/item/weapon/card/id/plain_card = parity_id(list())
	TEST_ASSERT(!has_citation_access(bystander, plain_card), "an ID without access_security is refused")

	var/obj/item/weapon/card/id/sec_card = parity_id(list(access_security))
	TEST_ASSERT(has_citation_access(bystander, sec_card), "an ID with access_security is allowed")

/datum/unit_test/citations/fine_self_approve/start()
	var/mob/living/carbon/human/officer = make_officer(list(access_security))
	var/obj/item/weapon/card/id/officer_id = officer.get_id_card()

	var/admin_log_before = admin_log.len
	var/datum/citation/fine/F = allocate(/datum/citation/fine, officer, "Perp", "Littering", FINE_SELF_APPROVE_LIMIT)
	TEST_ASSERT(F.can_approve(officer_id, officer), "security access can self-approve a fine at the self-approve limit")
	TEST_ASSERT(findtext(admin_log[admin_log_before + 1], "issued a fine"), "issuing a fine is logged as a fine, not a caution")
	TEST_ASSERT(findtext(admin_log[admin_log_before + 1], "$[FINE_SELF_APPROVE_LIMIT]"), "the fine's issue log line includes the amount")

	TEST_ASSERT(F.approve(officer, officer_id), "approve() succeeds")
	TEST_ASSERT_EQUAL(F.fine_status, FINE_STATUS_UNPAID, "an approved fine is unpaid until collected")
	TEST_ASSERT_EQUAL(F.approver_name, officer.real_name, "approver_name is recorded")
	TEST_ASSERT_EQUAL(admin_log.len, admin_log_before + 2, "issuing then approving adds two admin log lines")
	TEST_ASSERT(findtext(admin_log[admin_log.len], "approved fine"), "the approval is logged")

/datum/unit_test/citations/fine_pending_over_limit/start()
	var/mob/living/carbon/human/officer = make_officer(list(access_security))
	var/obj/item/weapon/card/id/officer_id = officer.get_id_card()

	var/datum/citation/fine/F = allocate(/datum/citation/fine, officer, "Perp", "Vandalism", FINE_SELF_APPROVE_LIMIT + 50)
	TEST_ASSERT(!F.can_approve(officer_id, officer), "security access alone can't approve a fine over the self-approve limit")
	TEST_ASSERT_EQUAL(F.fine_status, FINE_STATUS_PENDING, "an unapproved fine stays pending")

/datum/unit_test/citations/fine_hos_approval/start()
	var/mob/living/carbon/human/officer = make_officer(list(access_security))
	var/mob/living/carbon/human/hos = make_officer(list(access_hos), "Head of Security", "HoS Test")
	var/obj/item/weapon/card/id/hos_id = hos.get_id_card()

	var/datum/citation/fine/F = allocate(/datum/citation/fine, officer, "Perp", "Vandalism", FINE_SELF_APPROVE_LIMIT + 50)
	TEST_ASSERT(F.can_approve(hos_id, hos), "head of security access can approve a fine over the self-approve limit")
	TEST_ASSERT(F.approve(hos, hos_id), "approve() succeeds")
	TEST_ASSERT_EQUAL(F.fine_status, FINE_STATUS_UNPAID, "the fine is approved and awaiting payment")
	TEST_ASSERT_EQUAL(F.approver_name, hos.real_name, "approver_name is the HoS, not the issuer")

/datum/unit_test/citations/fine_full_payment/start()
	var/mob/living/carbon/human/officer = make_officer()
	var/obj/item/weapon/card/id/officer_id = officer.get_id_card()
	var/datum/money_account/recipient = make_account("Perp", 500)
	var/datum/money_account/security_dept = make_account("Security Department", 0)
	override_security_dept(security_dept)

	var/datum/citation/fine/F = allocate(/datum/citation/fine, officer, "Perp", "Reason", 100)
	F.approve(officer, officer_id)

	TEST_ASSERT_EQUAL(F.fine_status, FINE_STATUS_PAID, "a fully-funded fine is paid as soon as it's approved")
	TEST_ASSERT_EQUAL(recipient.money, 400, "the fine is deducted from the recipient")
	TEST_ASSERT_EQUAL(security_dept.money, 100, "the fine is credited to the Security department account")
	TEST_ASSERT(recipient.transaction_log.len > 0, "the recipient's account gets a transaction log entry")
	TEST_ASSERT(security_dept.transaction_log.len > 0, "the destination account gets a transaction log entry")
	TEST_ASSERT_NULL(F.collection_timer_id, "no retry timer is left running once a fine is fully paid")

/datum/unit_test/citations/fine_partial_payment_then_remainder/start()
	var/mob/living/carbon/human/officer = make_officer()
	var/obj/item/weapon/card/id/officer_id = officer.get_id_card()
	var/datum/money_account/recipient = make_account("Perp", 40)
	var/datum/money_account/security_dept = make_account("Security Department", 0)
	override_security_dept(security_dept)

	var/datum/citation/fine/F = allocate(/datum/citation/fine, officer, "Perp", "Reason", 100)
	F.approve(officer, officer_id)

	TEST_ASSERT_EQUAL(F.fine_status, FINE_STATUS_UNPAID, "an underfunded fine stays unpaid after the first collection attempt")
	TEST_ASSERT_EQUAL(recipient.money, 0, "the recipient's account is drained by the partial payment")
	TEST_ASSERT_EQUAL(security_dept.money, 40, "the partial payment reaches the destination account")
	TEST_ASSERT_EQUAL(F.amount_paid, 40, "amount_paid tracks the partial payment")
	TEST_ASSERT_NOTNULL(F.collection_timer_id, "a retry timer is running while the fine is still unpaid")

	// Funds arrive; collect_payment() is called directly rather than waiting for the retry timer.
	recipient.money += 60
	F.collect_payment()

	TEST_ASSERT_EQUAL(F.fine_status, FINE_STATUS_PAID, "collecting the remainder marks the fine paid")
	TEST_ASSERT_EQUAL(recipient.money, 0, "the remainder is taken from the recipient")
	TEST_ASSERT_EQUAL(security_dept.money, 100, "the destination account now holds the full fine")
	TEST_ASSERT_NULL(F.collection_timer_id, "the retry timer is stopped once the fine is paid")

	// Collection has stopped: a further call does nothing, even though the recipient has money again.
	recipient.money += 1000
	F.collect_payment()
	TEST_ASSERT_EQUAL(security_dept.money, 100, "a paid fine is never collected again")

/datum/unit_test/citations/pda_print_cooldown/start()
	// A plain human with two free hands: print_active() doesn't check access, and the test needs room for two papers.
	var/mob/living/carbon/human/officer = parity_human()
	var/datum/pda_app/cart/citations/app = allocate(/datum/pda_app/cart/citations)
	app.active_citation = allocate(/datum/citation, officer, "Perp", "Reason")

	app.print_active(officer)
	var/paper_count_after_first_print = 0
	for(var/obj/item/weapon/paper/citation/P in officer.held_items)
		paper_count_after_first_print++
		allocated += P
	TEST_ASSERT_EQUAL(paper_count_after_first_print, 1, "the first Print Copy prints one paper")

	for(var/i in 1 to 3)
		app.print_active(officer)
	var/paper_count_after_spam = 0
	for(var/obj/item/weapon/paper/citation/P in officer.held_items)
		paper_count_after_spam++
	TEST_ASSERT_EQUAL(paper_count_after_spam, 1, "spam-clicking Print Copy within the cooldown prints nothing more")

	app.next_print_allowed = world.time
	app.print_active(officer)
	var/paper_count_after_cooldown = 0
	for(var/obj/item/weapon/paper/citation/P in officer.held_items)
		paper_count_after_cooldown++
		allocated += P
	TEST_ASSERT_EQUAL(paper_count_after_cooldown, 2, "Print Copy works again once the cooldown has passed")
