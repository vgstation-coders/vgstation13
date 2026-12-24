// Security citations: TicketWriter cautions, console/PDA fines, approval and payment collection.

/datum/unit_test/citations
	abstract_type = /datum/unit_test/citations
	var/list/datum/money_account/registered_accounts
	var/had_security_dept_override = FALSE
	var/had_security_dept_key = FALSE
	var/datum/money_account/old_security_dept
	var/had_station_account_override = FALSE
	var/datum/money_account/old_station_account
	var/list/datum/data/record/registered_records

/datum/unit_test/citations/New()
	..()
	registered_accounts = list()
	registered_records = list()

/datum/unit_test/citations/Destroy()
	if(registered_accounts)
		all_money_accounts -= registered_accounts
		registered_accounts = null
	if(registered_records)
		data_core.general -= registered_records
		data_core.security -= registered_records
		registered_records = null
	if(had_security_dept_override)
		if(had_security_dept_key)
			department_accounts["Security"] = old_security_dept
		else
			department_accounts -= "Security"
	if(had_station_account_override)
		station_account = old_station_account
	..()

/// A money account registered in all_money_accounts (so citation_fine_candidate_accounts() and
/// data_core lookups can find it) and unregistered again when the test ends, pass or fail.
/datum/unit_test/citations/proc/make_account(var/owner_name, var/starting_money = 0)
	var/datum/money_account/M = allocate(/datum/money_account)
	M.owner_name = owner_name
	M.account_number = rand(100000, 999999)
	M.money = starting_money
	all_money_accounts += M
	registered_accounts += M
	return M

/// Points the Security department account at M for the test, restoring whatever was there before
/// (including absence of the key entirely) on cleanup. M == null means "ensure there is no
/// Security department account for the duration of this test".
/datum/unit_test/citations/proc/override_security_dept(var/datum/money_account/M)
	if(!had_security_dept_override)
		had_security_dept_override = TRUE
		had_security_dept_key = ("Security" in department_accounts)
		old_security_dept = department_accounts["Security"]
	if(isnull(M))
		department_accounts -= "Security"
	else
		department_accounts["Security"] = M

/// Points the station_account global at M for the test, restoring the original on cleanup.
/datum/unit_test/citations/proc/override_station_account(var/datum/money_account/M)
	if(!had_station_account_override)
		had_station_account_override = TRUE
		old_station_account = station_account
	station_account = M

/// A human with an ID card (held, not worn, so get_id_card() still finds it) carrying the given access.
/datum/unit_test/citations/proc/make_officer(var/list/access = list(access_security), var/assignment = "Security Officer", var/name = "Officer Test")
	var/mob/living/carbon/human/officer = parity_human()
	officer.real_name = name
	var/obj/item/weapon/card/id/card = parity_id(access, name)
	card.assignment = assignment
	officer.put_in_hands(card)
	return officer

/// A matching data_core.general + data_core.security record pair for rec_name, cleaned up on
/// test end. Returns the security record, since that's what gets the citation comment appended.
/datum/unit_test/citations/proc/make_security_record(var/rec_name, var/rec_id)
	var/datum/data/record/G = new()
	G.fields["name"] = rec_name
	G.fields["id"] = rec_id
	data_core.general += G
	registered_records += G

	var/datum/data/record/S = new()
	S.fields["name"] = rec_name
	S.fields["id"] = rec_id
	data_core.security += S
	registered_records += S
	return S

/// TRUE if any admin_log line contains needle. Used instead of exact admin_log.len deltas/indexes,
/// since admin logging is shared, round-wide state other tests/subsystems can also write to.
/datum/unit_test/citations/proc/admin_log_contains(var/needle)
	for(var/line in admin_log)
		if(findtext(line, needle))
			return TRUE
	return FALSE

/// A powered security records console placed at user's turf, so in_range()/Adjacent() checks in
/// its legacy Topic() pass.
/datum/unit_test/citations/proc/make_console(var/mob/user)
	var/obj/machinery/computer/secure_data/console = allocate(/obj/machinery/computer/secure_data)
	console.stat = 0
	console.forceMove(get_turf(user))
	return console

/// Feeds one href choice to the console's legacy Topic(), the way clicking a link in its browse
/// window does: a global usr and an href_list built from choice plus any extra entries.
/datum/unit_test/citations/proc/call_console_topic(var/obj/machinery/computer/secure_data/console, var/mob/user, var/choice, var/list/extra_href_list)
	var/list/href_list = list("choice" = choice)
	if(extra_href_list)
		for(var/k in extra_href_list)
			href_list[k] = extra_href_list[k]
	usr = user
	console.Topic("", href_list)
	usr = null

/datum/unit_test/citations/caution_creation/start()
	var/mob/living/carbon/human/officer = make_officer(list(access_security), "Security Officer", "Mob Real Name")
	var/obj/item/weapon/card/id/officer_id = officer.get_id_card()
	officer_id.registered_name = "Card Registered Name" // deliberately different from the mob's real_name

	var/datum/citation/C = allocate(/datum/citation, officer, officer_id, "Perp McGee", "Loitering in the hallway")
	TEST_ASSERT(C.id && length(C.id) == 6, "a caution gets a 6-character id")
	TEST_ASSERT_EQUAL(C.citation_type, CITATION_CAUTION, "a plain citation is a caution")
	TEST_ASSERT_EQUAL(C.recipient_name, "Perp McGee", "recipient_name is stored")
	TEST_ASSERT_EQUAL(C.reason, "Loitering in the hallway", "reason is stored")
	TEST_ASSERT_EQUAL(C.issuer_name, "Card Registered Name", "issuer_name comes from the issuer's ID card, not the mob")
	TEST_ASSERT_EQUAL(C.issuer_assignment, "Security Officer", "issuer_assignment comes from the issuer's ID")
	TEST_ASSERT(C in all_citations, "the citation is kept in the round-wide log")

	TEST_ASSERT(admin_log_contains("issued a caution"), "the log line names the citation type")
	TEST_ASSERT(admin_log_contains("Perp McGee"), "the log line names the recipient")
	TEST_ASSERT(admin_log_contains(C.id), "the log line names the citation id")

	var/obj/item/weapon/paper/citation/P = C.print_copy(run_loc_bottom_left)
	allocated += P
	TEST_ASSERT(findtext(P.name, "Official Caution"), "the printed paper's name says Official Caution")
	TEST_ASSERT(findtext(P.window_title, "Official Caution - Perp McGee"), "the browse window gets a clean title separate from the item's own quoted name")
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

	var/mob/living/silicon/ai/AI = allocate(/mob/living/silicon/ai)
	TEST_ASSERT(has_citation_access(AI, null), "the AI has full access and needs no ID")

	var/mob/living/silicon/robot/sec_borg = allocate(/mob/living/silicon/robot)
	sec_borg.modtype = SECURITY_MODULE
	TEST_ASSERT(has_citation_access(sec_borg, null), "a security-module cyborg is recognised by its module, with no ID card")

	var/mob/living/silicon/robot/combat_borg = allocate(/mob/living/silicon/robot)
	combat_borg.modtype = COMBAT_MODULE
	TEST_ASSERT(!has_citation_access(combat_borg, null), "a non-security cyborg module is refused")

/datum/unit_test/citations/fine_self_approve/start()
	var/mob/living/carbon/human/officer = make_officer(list(access_security))
	var/obj/item/weapon/card/id/officer_id = officer.get_id_card()
	var/datum/money_account/recipient = make_account("Perp", 0) //No money: approve() must not race ahead to a payment outcome.

	var/datum/citation/fine/F = allocate(/datum/citation/fine, officer, officer_id, recipient, "Littering", FINE_SELF_APPROVE_LIMIT)
	TEST_ASSERT(F.can_approve(officer_id, officer), "security access can self-approve a fine at the self-approve limit")
	TEST_ASSERT(admin_log_contains("issued a fine"), "issuing a fine is logged as a fine, not a caution")
	TEST_ASSERT(admin_log_contains("$[FINE_SELF_APPROVE_LIMIT]"), "the fine's issue log line includes the amount")

	TEST_ASSERT(F.approve(officer, officer_id), "approve() succeeds")
	TEST_ASSERT_EQUAL(F.fine_status, FINE_STATUS_UNPAID, "an approved fine is unpaid until collected")
	TEST_ASSERT_EQUAL(F.approver_name, officer.real_name, "approver_name is recorded")
	TEST_ASSERT(admin_log_contains("approved fine"), "the approval is logged")

/datum/unit_test/citations/fine_pending_over_limit/start()
	var/mob/living/carbon/human/officer = make_officer(list(access_security))
	var/obj/item/weapon/card/id/officer_id = officer.get_id_card()
	var/datum/money_account/recipient = make_account("Perp", 0)

	var/datum/citation/fine/F = allocate(/datum/citation/fine, officer, officer_id, recipient, "Vandalism", FINE_SELF_APPROVE_LIMIT + 50)
	TEST_ASSERT(!F.can_approve(officer_id, officer), "security access alone can't approve a fine over the self-approve limit")
	TEST_ASSERT_EQUAL(F.fine_status, FINE_STATUS_PENDING, "an unapproved fine stays pending")

/datum/unit_test/citations/fine_hos_approval/start()
	var/mob/living/carbon/human/officer = make_officer(list(access_security))
	var/mob/living/carbon/human/hos = make_officer(list(access_hos), "Head of Security", "HoS Test")
	var/obj/item/weapon/card/id/hos_id = hos.get_id_card()
	var/datum/money_account/recipient = make_account("Perp", 0)

	var/datum/citation/fine/F = allocate(/datum/citation/fine, officer, officer.get_id_card(), recipient, "Vandalism", FINE_SELF_APPROVE_LIMIT + 50)
	TEST_ASSERT(F.can_approve(hos_id, hos), "head of security access can approve a fine over the self-approve limit")
	TEST_ASSERT(F.approve(hos, hos_id), "approve() succeeds")
	TEST_ASSERT_EQUAL(F.fine_status, FINE_STATUS_UNPAID, "the fine is approved and awaiting payment")
	TEST_ASSERT_EQUAL(F.approver_name, hos.real_name, "approver_name is the HoS, not the issuer")

/datum/unit_test/citations/fine_cumulative_limit/start()
	var/mob/living/carbon/human/officer = make_officer(list(access_security))
	var/obj/item/weapon/card/id/officer_id = officer.get_id_card()
	var/datum/money_account/recipient = make_account("Perp", 0)
	override_security_dept(make_account("Security Department", 0))

	var/datum/citation/fine/F1 = allocate(/datum/citation/fine, officer, officer_id, recipient, "Reason1", 60)
	TEST_ASSERT(F1.can_approve(officer_id, officer), "a first $60 fine is within the self-approve limit")
	TEST_ASSERT(F1.approve(officer, officer_id), "the first fine approves")

	var/datum/citation/fine/F2 = allocate(/datum/citation/fine, officer, officer_id, recipient, "Reason2", 60)
	TEST_ASSERT(!F2.can_approve(officer_id, officer), "a second $60 fine against the same account needs HoS: the cumulative total would exceed the limit")

	var/mob/living/carbon/human/hos = make_officer(list(access_hos), "Head of Security", "HoS Test")
	var/obj/item/weapon/card/id/hos_id = hos.get_id_card()
	TEST_ASSERT(F2.can_approve(hos_id, hos), "head of security access can still approve it")

/datum/unit_test/citations/fine_silicon_cannot_approve/start()
	var/mob/living/silicon/ai/AI = allocate(/mob/living/silicon/ai)
	var/datum/money_account/recipient = make_account("Perp", 0)

	var/datum/citation/fine/F = allocate(/datum/citation/fine, AI, null, recipient, "Reason", 50)
	TEST_ASSERT_EQUAL(F.fine_status, FINE_STATUS_PENDING, "an AI-issued fine stays pending: the AI can issue but never approve")
	TEST_ASSERT(!F.can_approve(null, AI), "an AI can never approve a fine, even one it issued itself")

/datum/unit_test/citations/fine_candidate_accounts_exclude_non_crew/start()
	var/datum/money_account/hidden_acct = make_account("Hidden Guy", 10)
	hidden_acct.hidden = TRUE
	var/datum/money_account/disabled_acct = make_account("Disabled Guy", 10)
	disabled_acct.disabled = TRUE
	var/datum/money_account/dept_acct = make_account("Some Department", 10)
	override_security_dept(dept_acct)
	var/datum/money_account/crew_acct = make_account("Normal Crew", 10)

	var/list/candidates = citation_fine_candidate_accounts()
	TEST_ASSERT(!(hidden_acct in candidates), "hidden accounts are excluded from fine recipients")
	TEST_ASSERT(!(disabled_acct in candidates), "disabled accounts are excluded from fine recipients")
	TEST_ASSERT(!(dept_acct in candidates), "department accounts are excluded from fine recipients")
	TEST_ASSERT(!(station_account in candidates), "the station account is excluded from fine recipients")
	TEST_ASSERT(crew_acct in candidates, "a plain crew account is a valid fine recipient")

/datum/unit_test/citations/fine_full_payment/start()
	var/mob/living/carbon/human/officer = make_officer()
	var/obj/item/weapon/card/id/officer_id = officer.get_id_card()
	var/datum/money_account/recipient = make_account("Perp", 500)
	var/datum/money_account/security_dept = make_account("Security Department", 0)
	override_security_dept(security_dept)

	var/datum/citation/fine/F = allocate(/datum/citation/fine, officer, officer_id, recipient, "Reason", 100)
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

	var/datum/citation/fine/F = allocate(/datum/citation/fine, officer, officer_id, recipient, "Reason", 100)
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

/datum/unit_test/citations/fine_disabled_recipient_not_charged/start()
	var/mob/living/carbon/human/officer = make_officer()
	var/obj/item/weapon/card/id/officer_id = officer.get_id_card()
	var/datum/money_account/recipient = make_account("Perp", 500)
	var/datum/money_account/security_dept = make_account("Security Department", 0)
	override_security_dept(security_dept)

	var/datum/citation/fine/F = allocate(/datum/citation/fine, officer, officer_id, recipient, "Reason", 100)
	recipient.disabled = TRUE
	F.approve(officer, officer_id)

	TEST_ASSERT_EQUAL(F.fine_status, FINE_STATUS_UNPAID, "a disabled recipient account is never charged: the fine stays unpaid")
	TEST_ASSERT_EQUAL(security_dept.money, 0, "nothing is collected while the recipient account is disabled")
	TEST_ASSERT_NOTNULL(F.collection_timer_id, "the retry timer keeps running for a disabled account")

	recipient.disabled = FALSE
	F.collect_payment()
	TEST_ASSERT_EQUAL(F.fine_status, FINE_STATUS_PAID, "collection resumes once the account is re-enabled")

/datum/unit_test/citations/fine_station_account_fallback/start()
	var/mob/living/carbon/human/officer = make_officer()
	var/obj/item/weapon/card/id/officer_id = officer.get_id_card()
	var/datum/money_account/recipient = make_account("Perp", 500)
	var/datum/money_account/fallback_station = make_account("Fallback Station", 0)
	override_security_dept(null) //Ensure there's no Security department account for this test.
	override_station_account(fallback_station)

	var/datum/citation/fine/F = allocate(/datum/citation/fine, officer, officer_id, recipient, "Reason", 100)
	F.approve(officer, officer_id)

	TEST_ASSERT_EQUAL(F.fine_status, FINE_STATUS_PAID, "with no Security department account, the fine still collects via the station account fallback")
	TEST_ASSERT_EQUAL(fallback_station.money, 100, "the station account receives the fine")

/datum/unit_test/citations/console_requires_auth/start()
	var/mob/living/carbon/human/officer = make_officer()
	var/obj/machinery/computer/secure_data/console = make_console(officer)
	var/datum/citation/C = allocate(/datum/citation, officer, null, "Perp", "Reason")

	console.authenticated = null
	call_console_topic(console, officer, "View Citation", list("d_cit" = "\ref[C]"))
	TEST_ASSERT_NULL(console.active_citation, "View Citation refuses without authentication")

	console.active_citation = C
	console.printing = null
	call_console_topic(console, officer, "Print Citation")
	TEST_ASSERT_NULL(console.printing, "Print Citation refuses without authentication and never starts printing")

	console.authenticated = officer.real_name
	call_console_topic(console, officer, "View Citation", list("d_cit" = "\ref[C]"))
	TEST_ASSERT_EQUAL(console.active_citation, C, "View Citation works once authenticated")

	call_console_topic(console, officer, "Log Out")
	TEST_ASSERT_NULL(console.authenticated, "Log Out clears authentication")
	TEST_ASSERT_NULL(console.active_citation, "Log Out also clears the active citation")

/datum/unit_test/citations/console_print_survives_navigation/start()
	var/mob/living/carbon/human/officer = make_officer()
	var/obj/machinery/computer/secure_data/console = make_console(officer)
	console.authenticated = officer.real_name
	var/datum/citation/C1 = allocate(/datum/citation, officer, null, "Perp One", "Reason One")
	console.active_citation = C1

	// Simulates navigating away (or logging out) mid-print, while "Print Citation"'s sleep(50) is
	// still running: the originally-selected citation must still be the one that gets printed.
	spawn(10)
		console.active_citation = null

	call_console_topic(console, officer, "Print Citation")

	TEST_ASSERT_NULL(console.printing, "printing resets once the print completes")
	var/found_c1 = FALSE
	for(var/obj/item/weapon/paper/citation/P in get_turf(console))
		if(findtext(P.info, "Perp One"))
			found_c1 = TRUE
		allocated += P
	TEST_ASSERT(found_c1, "the originally-selected citation still prints despite active_citation changing mid-print")

/datum/unit_test/citations/pda_print_cooldown/start()
	// A plain human with two free hands: print_active() doesn't check access, and the test needs room for two papers.
	var/mob/living/carbon/human/officer = parity_human()
	var/datum/pda_app/cart/citations/app = allocate(/datum/pda_app/cart/citations)
	app.active_citation = allocate(/datum/citation, officer, null, "Perp", "Reason")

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

/datum/unit_test/citations/ticket_writer_print_cycle/start()
	// Bare, no ID: write_citation() doesn't check access, and this leaves both hands free so the
	// printed paper has somewhere to land alongside the TicketWriter itself.
	var/mob/living/carbon/human/officer = parity_human()
	var/obj/item/device/ticket_writer/TW = allocate(/obj/item/device/ticket_writer)
	officer.put_in_hands(TW)

	TW.write_citation(officer, "Perp", "Reason")
	TEST_ASSERT(TW.printing, "printing is TRUE while the paper is being printed")

	sleep(1 SECONDS + 5)
	TEST_ASSERT(!TW.printing, "printing resets to FALSE once the paper is done")
	var/found = FALSE
	for(var/obj/item/weapon/paper/citation/P in officer.held_items)
		found = TRUE
		allocated += P
	TEST_ASSERT(found, "the printed caution paper ends up in the user's hands")

/datum/unit_test/citations/ticket_writer_qdeleted_during_print/start()
	var/mob/living/carbon/human/officer = make_officer()
	var/obj/item/device/ticket_writer/TW = allocate(/obj/item/device/ticket_writer)
	officer.put_in_hands(TW)

	TW.write_citation(officer, "Perp", "Reason")
	qdel(TW)
	sleep(1 SECONDS + 5)
	TEST_ASSERT(TRUE, "no runtime occurs when the TicketWriter is deleted mid-print")

/datum/unit_test/citations/citation_record_comment/start()
	var/mob/living/carbon/human/officer = make_officer()
	var/obj/item/weapon/card/id/officer_id = officer.get_id_card()
	var/datum/data/record/security_record = make_security_record("Perp McGee", "TEST-ID-1")

	var/datum/citation/C = allocate(/datum/citation, officer, officer_id, "Perp McGee", "Loitering in the hallway")
	TEST_ASSERT(C.record_commented, "a citation against a crew member with a matching record adds a comment")
	TEST_ASSERT(security_record.fields["com_1"], "the comment lands on the matching security record")
	TEST_ASSERT(findtext(security_record.fields["com_1"], "Loitering in the hallway"), "the comment includes the reason")
	TEST_ASSERT(findtext(security_record.fields["com_1"], C.id), "the comment includes the citation id")
	TEST_ASSERT(findtext(security_record.fields["com_1"], officer_id.registered_name), "the comment includes the issuer")

	// flavour_text is picked randomly from a 2-line pool when record_commented; sample several
	// citations against a separate, disposable record (so this doesn't add extra com_N entries
	// to security_record and shift the indices the later assertions below rely on) instead of
	// asserting on one random draw, so this isn't a ~50%-flaky test.
	make_security_record("Sample Target", "TEST-ID-SAMPLE")
	var/saw_record_claim = FALSE
	for(var/i = 1 to 20)
		var/datum/citation/sample = allocate(/datum/citation, officer, officer_id, "Sample Target", "Loitering in the hallway")
		if(findtext(sample.flavour_text, "noted on your record"))
			saw_record_claim = TRUE
			break
	TEST_ASSERT(saw_record_claim, "a commented citation can use the record-claiming flavour line")

	var/datum/citation/C2 = allocate(/datum/citation, officer, officer_id, "Nobody Nowhere", "Loitering in the hallway")
	TEST_ASSERT(!C2.record_commented, "a citation against someone with no matching record adds no comment")
	TEST_ASSERT(!findtext(C2.flavour_text, "noted on your record"), "a citation with no matching record never claims one was noted")

	// A fine includes the amount in its issuance comment, and a short follow-up on approval.
	var/datum/money_account/recipient = make_account("Perp McGee", 0)
	var/datum/citation/fine/F = allocate(/datum/citation/fine, officer, officer_id, recipient, "Vandalism", 75)
	TEST_ASSERT(F.record_commented, "a fine against a crew member with a matching record adds a comment")
	TEST_ASSERT(findtext(security_record.fields["com_2"], "$75"), "the fine's issuance comment includes the amount")

	F.approve(officer, officer_id)
	TEST_ASSERT(security_record.fields["com_3"], "approving the fine adds a short follow-up comment")
	TEST_ASSERT(findtext(security_record.fields["com_3"], FINE_STATUS_UNPAID), "the follow-up comment includes the current status")

/datum/unit_test/citations/badmin_ticket_writer/start()
	var/mob/living/carbon/human/bystander = parity_human() //No ID, no access, on purpose.
	var/obj/item/device/ticket_writer/badmin/TW = allocate(/obj/item/device/ticket_writer/badmin)
	bystander.put_in_hands(TW)
	var/datum/data/record/security_record = make_security_record("Perp", "TEST-ID-BADMIN")
	var/admin_log_before = admin_log.len

	TEST_ASSERT(TW.has_access(bystander), "the badmin TicketWriter works with no ID or access at all")

	var/datum/citation/C = TW.write_citation(bystander, "Perp", "Reason")
	TEST_ASSERT(!C.station_record, "a badmin citation is not station record business")
	TEST_ASSERT(!C.record_commented, "a badmin citation never adds a crew security record comment")
	TEST_ASSERT_NULL(security_record.fields["com_1"], "a badmin citation leaves the matching crew record untouched")
	TEST_ASSERT(!(C in all_citations), "a badmin citation never appears in the station's citation log (console/PDA read straight from this list)")
	TEST_ASSERT(!findtext(C.flavour_text, "noted on your record"), "a badmin citation never claims to be noted on a record")
	TEST_ASSERT(admin_log.len > admin_log_before, "a badmin citation is still admin-logged")
	TEST_ASSERT(admin_log_contains(C.id), "the admin log line names the badmin citation")

	sleep(1 SECONDS + 5)
	var/obj/item/weapon/paper/citation/P
	for(var/obj/item/weapon/paper/citation/held in bystander.held_items)
		P = held
		allocated += held
	TEST_ASSERT(P, "the badmin TicketWriter still prints a paper with no ID or access")
	TEST_ASSERT(findtext(P.info, "Official Warning"), "the badmin TicketWriter's citations are labelled Warning, not Caution")
	TEST_ASSERT(findtext(P.info, "Office of Station Administration"), "the badmin TicketWriter's citations are filed under the Office of Station Administration")
	TEST_ASSERT(findtext(P.window_title, "Official Warning - Perp"), "the browse window title also uses the Warning label")

/datum/unit_test/citations/centcom_ticket_writer_requires_centcom_access/start()
	var/mob/living/carbon/human/officer = make_officer(list(access_security)) //Plain security access, no CentCom access.
	var/obj/item/device/ticket_writer/centcom/TW = allocate(/obj/item/device/ticket_writer/centcom)
	TEST_ASSERT(!TW.has_access(officer), "security access alone is not enough to use the CentCom TicketWriter")

	var/mob/living/carbon/human/ert_leader = make_officer(list(access_cent_general), "Emergency Responder Leader", "ERT Leader Test")
	TEST_ASSERT(TW.has_access(ert_leader), "CentCom access lets the CentCom TicketWriter be used")

	var/datum/data/record/security_record = make_security_record("Perp", "TEST-ID-CENTCOM")
	var/admin_log_before = admin_log.len

	// Worn instead of held (get_id_card() checks both): leaves both hands free for the TicketWriter
	// and the paper it's about to print. Wearing an ID needs a jumpsuit underneath it, or
	// equip_to_slot_if_possible() silently fails and leaves the ID stuck in the hand.
	var/obj/item/clothing/under/color/grey/jumpsuit = allocate(/obj/item/clothing/under/color/grey)
	ert_leader.equip_to_slot_if_possible(jumpsuit, slot_w_uniform)
	ert_leader.equip_to_slot_if_possible(ert_leader.get_id_card(), slot_wear_id)
	ert_leader.put_in_hands(TW)
	var/datum/citation/C = TW.write_citation(ert_leader, "Perp", "Reason")
	TEST_ASSERT(!C.station_record, "a CentCom citation is not station record business")
	TEST_ASSERT(!C.record_commented, "a CentCom citation never adds a crew security record comment")
	TEST_ASSERT_NULL(security_record.fields["com_1"], "a CentCom citation leaves the matching crew record untouched")
	TEST_ASSERT(!(C in all_citations), "a CentCom citation never appears in the station's citation log (console/PDA read straight from this list)")
	TEST_ASSERT(!findtext(C.flavour_text, "noted on your record"), "a CentCom citation never claims to be noted on a record")
	TEST_ASSERT(admin_log.len > admin_log_before, "a CentCom citation is still admin-logged")
	TEST_ASSERT(admin_log_contains(C.id), "the admin log line names the CentCom citation")

	sleep(1 SECONDS + 5)
	var/obj/item/weapon/paper/citation/P
	for(var/obj/item/weapon/paper/citation/held in ert_leader.held_items)
		P = held
		allocated += held
	TEST_ASSERT(P, "the CentCom TicketWriter prints a paper once its holder has CentCom access")
	TEST_ASSERT(findtext(P.info, "Official Caution"), "the CentCom TicketWriter's citations keep the normal Caution label")
	TEST_ASSERT(findtext(P.info, "Nanotrasen Central Command"), "the CentCom TicketWriter's citations are filed under Nanotrasen Central Command")
