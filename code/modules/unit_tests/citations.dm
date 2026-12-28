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

/datum/unit_test/citations/proc/make_account(var/owner_name, var/starting_money = 0)
	var/datum/money_account/M = allocate(/datum/money_account)
	M.owner_name = owner_name
	M.account_number = rand(100000, 999999)
	M.money = starting_money
	all_money_accounts += M
	registered_accounts += M
	return M

/datum/unit_test/citations/proc/override_security_dept(var/datum/money_account/M)
	if(!had_security_dept_override)
		had_security_dept_override = TRUE
		had_security_dept_key = ("Security" in department_accounts)
		old_security_dept = department_accounts["Security"]
	if(isnull(M))
		department_accounts -= "Security"
	else
		department_accounts["Security"] = M

/datum/unit_test/citations/proc/override_station_account(var/datum/money_account/M)
	if(!had_station_account_override)
		had_station_account_override = TRUE
		old_station_account = station_account
	station_account = M

/datum/unit_test/citations/proc/make_officer(var/list/access = list(access_security), var/assignment = "Security Officer", var/name = "Officer Test")
	var/mob/living/carbon/human/officer = parity_human()
	officer.real_name = name
	var/obj/item/weapon/card/id/card = parity_id(access, name)
	card.assignment = assignment
	officer.put_in_hands(card)
	return officer

/datum/unit_test/citations/proc/make_ai()
	return allocate(/mob/living/silicon/ai)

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

/datum/unit_test/citations/proc/admin_log_contains(var/needle)
	for(var/line in admin_log)
		if(findtext(line, needle))
			return TRUE
	return FALSE

/datum/unit_test/citations/proc/make_console(var/mob/user)
	var/obj/machinery/computer/secure_data/console = allocate(/obj/machinery/computer/secure_data)
	console.stat = 0
	console.forceMove(get_turf(user))
	return console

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

	TEST_ASSERT(admin_log_contains("issued a caution (#[C.id]) to Perp McGee"), "the log line for this specific citation names the type, id, and recipient")

	var/obj/item/weapon/paper/citation/P = C.print_copy(run_loc_bottom_left)
	allocated += P
	TEST_ASSERT(findtext(P.name, "Official Caution - Perp McGee"), "the printed paper's name includes the label and recipient")
	TEST_ASSERT_EQUAL(P.window_title, "Official Caution - Perp McGee", "the browse window gets a clean title, not the paper's own quoted name")
	TEST_ASSERT(findtext(P.info, "Perp McGee"), "the printed paper shows the recipient")
	TEST_ASSERT(findtext(P.info, "Loitering in the hallway"), "the printed paper shows the reason")
	TEST_ASSERT_EQUAL(P.icon_state, initial(P.icon_state), "a citation paper never gets the base paper's _words overlay state")

/datum/unit_test/citations/citation_paper_name_keeps_apostrophe/start()
	var/mob/living/carbon/human/officer = make_officer()
	var/obj/item/weapon/card/id/officer_id = officer.get_id_card()

	var/datum/citation/C = allocate(/datum/citation, officer, officer_id, "O'Malley", "Reason")
	var/obj/item/weapon/paper/citation/P = C.print_copy(run_loc_bottom_left)
	allocated += P
	TEST_ASSERT(findtext(P.name, "O'Malley"), "the paper's name keeps a literal apostrophe in the recipient's name, not &#39;")
	TEST_ASSERT(!findtext(P.name, "&#39;"), "the paper's name is not html_encode()d: that would double-encode the item name's own quote marks")
	TEST_ASSERT_EQUAL(P.window_title, "Official Caution - O&#39;Malley", "the browse window title is still html_encode()d, unlike the item name")

/datum/unit_test/citations/clean_text_keeps_semicolon_and_equals/start()
	var/mob/living/carbon/human/officer = make_officer()
	var/obj/item/weapon/card/id/officer_id = officer.get_id_card()

	var/recipient = citation_clean_text("Perp; size=1x1")
	var/reason = citation_clean_text("Said 2+2=5; refused to recount", allow_newlines = TRUE)
	TEST_ASSERT_EQUAL(recipient, "Perp; size=1x1", "a recipient name keeps ; and =")
	TEST_ASSERT_EQUAL(reason, "Said 2+2=5; refused to recount", "a reason keeps ; and =")

	var/datum/citation/C = allocate(/datum/citation, officer, officer_id, recipient, reason)
	var/obj/item/weapon/paper/citation/P = C.print_copy(run_loc_bottom_left)
	allocated += P
	TEST_ASSERT(findtext(P.name, "Perp; size=1x1"), "the printed paper's name keeps ; and =")
	TEST_ASSERT(findtext(P.info, "Said 2+2=5; refused to recount"), "the printed paper shows the reason with ; and =")

/datum/unit_test/citations/worn_slip_opens_on_a_faded_page/start()
	var/mob/living/carbon/human/officer = make_officer()
	var/datum/citation/C = allocate(/datum/citation, officer, officer.get_id_card(), "Perp", "Reason")
	var/obj/item/weapon/paper/citation/worn/worn = C.print_copy(run_loc_bottom_left, /obj/item/weapon/paper/citation/worn)
	allocated += worn
	var/worn_color = initial(worn.color)
	TEST_ASSERT(findtext(worn.extra_head, worn_color), "an opened worn slip has the faded page behind it")
	TEST_ASSERT(findtext(worn.info, worn_color), "the worn slip's own text block is faded too")

	var/obj/item/weapon/paper/citation/fresh = C.print_copy(run_loc_bottom_left)
	allocated += fresh
	TEST_ASSERT(!findtext(fresh.extra_head, worn_color), "a normal slip keeps the normal page")
	TEST_ASSERT(!findtext(fresh.info, worn_color), "a normal slip's text block isn't faded")

/datum/unit_test/citations/access_denial/start()
	var/mob/living/carbon/human/bystander = parity_human()
	TEST_ASSERT(!has_citation_access(bystander, null), "no ID and no admin access is refused")

	var/obj/item/weapon/card/id/plain_card = parity_id(list())
	TEST_ASSERT(!has_citation_access(bystander, plain_card), "an ID without access_security is refused")

	var/obj/item/weapon/card/id/sec_card = parity_id(list(access_security))
	TEST_ASSERT(has_citation_access(bystander, sec_card), "an ID with access_security is allowed")

	var/mob/living/silicon/ai/AI = make_ai()
	TEST_ASSERT(has_citation_access(AI, null), "the AI has full access and needs no ID")

	// robot_module/New() takes the owning robot, not a loc, so it's constructed directly, not via allocate().
	var/mob/living/silicon/robot/borg = allocate(/mob/living/silicon/robot)
	borg.module = new /obj/item/weapon/robot_module/security(borg)
	TEST_ASSERT(has_citation_access(borg, null), "a security-module cyborg is recognised by its module, with no ID card")

	// Deleted immediately: robot_module/Destroy() would runtime on a second, already-orphaned module at test end.
	qdel(borg.module)
	borg.module = new /obj/item/weapon/robot_module/combat(borg)
	allocated += borg.module
	TEST_ASSERT(!has_citation_access(borg, null), "a non-security cyborg module is refused")

	var/obj/item/device/paicard/pai_card = allocate(/obj/item/device/paicard)
	var/mob/living/silicon/pai/pAI = allocate(/mob/living/silicon/pai, pai_card)
	TEST_ASSERT(!has_citation_access(pAI, null), "a pAI is refused even though it inherits silicon hasFullAccess()")

/datum/unit_test/citations/fine_self_approve/start()
	var/mob/living/carbon/human/officer = make_officer(list(access_security))
	var/obj/item/weapon/card/id/officer_id = officer.get_id_card()
	var/datum/money_account/recipient = make_account("Perp", 0) //No money: approve() must not race ahead to a payment outcome.

	var/datum/citation/fine/F = allocate(/datum/citation/fine, officer, officer_id, recipient, "Littering", FINE_SELF_APPROVE_LIMIT)
	TEST_ASSERT(F.can_approve(officer_id, officer), "security access can self-approve a fine at the self-approve limit")
	TEST_ASSERT(admin_log_contains("issued a fine (#[F.id]) to Perp for $[FINE_SELF_APPROVE_LIMIT]"), "this fine's issue log line is a fine (not a caution), naming its id and amount")

	TEST_ASSERT(F.approve(officer, officer_id), "approve() succeeds")
	TEST_ASSERT_EQUAL(F.fine_status, FINE_STATUS_UNPAID, "an approved fine is unpaid until collected")
	TEST_ASSERT_EQUAL(F.approver_name, officer.real_name, "approver_name is recorded")
	TEST_ASSERT(admin_log_contains("approved fine #[F.id]"), "the approval of this specific fine is logged")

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
	var/mob/living/silicon/ai/AI = make_ai()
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

	recipient.money += 60
	F.collect_payment()

	TEST_ASSERT_EQUAL(F.fine_status, FINE_STATUS_PAID, "collecting the remainder marks the fine paid")
	TEST_ASSERT_EQUAL(recipient.money, 0, "the remainder is taken from the recipient")
	TEST_ASSERT_EQUAL(security_dept.money, 100, "the destination account now holds the full fine")
	TEST_ASSERT_NULL(F.collection_timer_id, "the retry timer is stopped once the fine is paid")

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

// Captures notify_recipient_pda() calls instead of requiring a real PDA, so void()'s refund-wording can be asserted on directly.
/datum/citation/fine/test_capture_notify
	var/list/captured_messages

/datum/citation/fine/test_capture_notify/notify_recipient_pda(var/message)
	if(!captured_messages)
		captured_messages = list()
	captured_messages += message

/datum/unit_test/citations/fine_void_pending_moves_no_money/start()
	var/mob/living/carbon/human/officer = make_officer()
	var/obj/item/weapon/card/id/officer_id = officer.get_id_card()
	var/mob/living/carbon/human/hos = make_officer(list(access_hos), "Head of Security", "HoS Test")
	var/obj/item/weapon/card/id/hos_id = hos.get_id_card()
	var/datum/money_account/recipient = make_account("Perp", 500)

	var/datum/citation/fine/F = allocate(/datum/citation/fine, officer, officer_id, recipient, "Reason", 100)
	TEST_ASSERT(F.void(hos, hos_id, "Mistaken identity"), "head of security can void a pending fine")
	TEST_ASSERT_EQUAL(F.fine_status, FINE_STATUS_VOIDED, "the fine is now voided")
	TEST_ASSERT_EQUAL(recipient.money, 500, "no money moves voiding a fine that was never approved")
	TEST_ASSERT_EQUAL(F.refund_owed(), 0, "there's nothing to refund on an unpaid fine")
	TEST_ASSERT(admin_log_contains("voided fine #[F.id]"), "the void is admin-logged")

/datum/unit_test/citations/fine_void_paid_full_refund/start()
	var/mob/living/carbon/human/officer = make_officer()
	var/obj/item/weapon/card/id/officer_id = officer.get_id_card()
	var/mob/living/carbon/human/captain = make_officer(list(access_captain), "Captain", "Captain Test")
	var/obj/item/weapon/card/id/captain_id = captain.get_id_card()
	var/datum/money_account/recipient = make_account("Perp", 500)
	var/datum/money_account/security_dept = make_account("Security Department", 0)
	override_security_dept(security_dept)

	var/datum/citation/fine/F = allocate(/datum/citation/fine, officer, officer_id, recipient, "Reason", 100)
	F.approve(officer, officer_id)
	TEST_ASSERT_EQUAL(F.fine_status, FINE_STATUS_PAID, "the fine is fully paid before voiding")

	TEST_ASSERT(F.void(captain, captain_id, "Charged in error"), "the captain can void a paid fine")
	TEST_ASSERT_EQUAL(F.fine_status, FINE_STATUS_VOIDED, "the fine is now voided")
	TEST_ASSERT_EQUAL(F.refund_owed(), 0, "the full $100 refunds immediately: the department account can cover it")
	TEST_ASSERT_EQUAL(recipient.money, 500, "the recipient gets their $100 back")
	TEST_ASSERT_EQUAL(security_dept.money, 0, "the refund comes back out of the department account that received it")
	TEST_ASSERT(recipient.transaction_log.len >= 2, "the recipient's account logs both the fine and the refund")
	var/datum/transaction/last_recipient_txn = recipient.transaction_log[recipient.transaction_log.len]
	TEST_ASSERT(findtext(last_recipient_txn.purpose, "Refund: Fine #[F.id] voided"), "the recipient's transaction log names the refund")
	var/datum/transaction/last_dept_txn = security_dept.transaction_log[security_dept.transaction_log.len]
	TEST_ASSERT(findtext(last_dept_txn.purpose, "Refund: Fine #[F.id] voided"), "the department account's transaction log also names the refund")

/datum/unit_test/citations/fine_void_insufficient_destination_partial_then_full_refund/start()
	var/mob/living/carbon/human/officer = make_officer()
	var/obj/item/weapon/card/id/officer_id = officer.get_id_card()
	var/mob/living/carbon/human/hos = make_officer(list(access_hos), "Head of Security", "HoS Test")
	var/obj/item/weapon/card/id/hos_id = hos.get_id_card()
	var/datum/money_account/recipient = make_account("Perp", 500)
	var/datum/money_account/security_dept = make_account("Security Department", 0)
	override_security_dept(security_dept)

	var/datum/citation/fine/F = allocate(/datum/citation/fine, officer, officer_id, recipient, "Reason", 100)
	F.approve(officer, officer_id)
	TEST_ASSERT_EQUAL(F.fine_status, FINE_STATUS_PAID, "the fine is fully paid before voiding")

	security_dept.money = 40 //Spent most of it already: only $40 is left to refund from.
	F.void(hos, hos_id, "Reason")
	TEST_ASSERT_EQUAL(F.refund_owed(), 60, "only $40 of the $100 refunds immediately")
	TEST_ASSERT_EQUAL(recipient.money, 440, "the recipient gets the partial refund right away (400 after the fine, plus the $40 refund)")
	TEST_ASSERT_NOTNULL(F.refund_timer_id, "a retry timer keeps trying to refund the rest")

	security_dept.money += 100
	F.process_refund()
	TEST_ASSERT_EQUAL(F.refund_owed(), 0, "the rest refunds once the department account is funded again")
	TEST_ASSERT_EQUAL(recipient.money, 500, "the recipient ends up with the full $100 refunded, back to their starting balance")
	TEST_ASSERT_NULL(F.refund_timer_id, "the retry timer stops once the refund completes")

/datum/unit_test/citations/fine_refund_pending_row_only_while_a_void_refund_is_owed/start()
	var/mob/living/carbon/human/officer = make_officer()
	var/obj/item/weapon/card/id/officer_id = officer.get_id_card()
	var/mob/living/carbon/human/hos = make_officer(list(access_hos), "Head of Security", "HoS Test")
	var/obj/item/weapon/card/id/hos_id = hos.get_id_card()
	var/datum/money_account/recipient = make_account("Perp", 500)
	var/datum/money_account/security_dept = make_account("Security Department", 0)
	override_security_dept(security_dept)

	var/datum/citation/fine/F = allocate(/datum/citation/fine, officer, officer_id, recipient, "Reason", 100)
	F.approve(officer, officer_id)
	TEST_ASSERT_EQUAL(F.fine_status, FINE_STATUS_PAID, "the fine is fully paid")
	TEST_ASSERT(!findtext(F.render_info(), "REFUND PENDING"), "a paid fine that nobody voided shows no pending refund")

	security_dept.money = 40
	F.void(hos, hos_id, "Reason")
	TEST_ASSERT(findtext(F.render_info(), "REFUND PENDING"), "a voided fine still owed part of its refund says so")

	security_dept.money += 100
	F.process_refund()
	TEST_ASSERT(!findtext(F.render_info(), "REFUND PENDING"), "the row goes away once the refund is complete")

/datum/unit_test/citations/fine_void_notification_wording_matches_refund_outcome/start()
	var/mob/living/carbon/human/officer = make_officer()
	var/obj/item/weapon/card/id/officer_id = officer.get_id_card()
	var/mob/living/carbon/human/hos = make_officer(list(access_hos), "Head of Security", "HoS Test")
	var/obj/item/weapon/card/id/hos_id = hos.get_id_card()

	// Nothing ever paid: no refund amount should be mentioned.
	var/datum/money_account/recipient1 = make_account("Perp1", 500)
	var/datum/citation/fine/test_capture_notify/F1 = allocate(/datum/citation/fine/test_capture_notify, officer, officer_id, recipient1, "Reason", 100)
	F1.void(hos, hos_id, "Mistaken identity")
	TEST_ASSERT_EQUAL(F1.captured_messages[F1.captured_messages.len], "Your fine #[F1.id] has been voided.", "no refund wording when nothing was ever collected")

	// Paid in full, and the refund completes immediately: a single, final-looking refund message.
	var/datum/money_account/recipient2 = make_account("Perp2", 500)
	var/datum/money_account/security_dept2 = make_account("Security Department 2", 0)
	override_security_dept(security_dept2)
	var/datum/citation/fine/test_capture_notify/F2 = allocate(/datum/citation/fine/test_capture_notify, officer, officer_id, recipient2, "Reason", 100)
	F2.approve(officer, officer_id)
	F2.void(hos, hos_id, "Charged in error")
	TEST_ASSERT_EQUAL(F2.captured_messages[F2.captured_messages.len], "Your fine #[F2.id] has been voided; $100 refunded.", "a fully-immediate refund is reported as done, with no 'more to follow'")

	// Partial immediate refund: wording says more is coming, then a follow-up message on the retry.
	var/datum/money_account/recipient3 = make_account("Perp3", 500)
	var/datum/money_account/security_dept3 = make_account("Security Department 3", 0)
	override_security_dept(security_dept3)
	var/datum/citation/fine/test_capture_notify/F3 = allocate(/datum/citation/fine/test_capture_notify, officer, officer_id, recipient3, "Reason", 100)
	F3.approve(officer, officer_id)
	security_dept3.money = 40
	F3.void(hos, hos_id, "Reason")
	TEST_ASSERT_EQUAL(F3.captured_messages[F3.captured_messages.len], "Your fine #[F3.id] has been voided; $40 refunded, $60 more to follow.", "a partial immediate refund says how much is still owed")

	security_dept3.money += 100
	F3.process_refund()
	TEST_ASSERT_EQUAL(F3.captured_messages[F3.captured_messages.len], "The rest of your fine #[F3.id]'s refund has come through; $100 refunded in total.", "finishing the refund later sends a follow-up message")
	TEST_ASSERT_EQUAL(F3.captured_messages.len, 3, "approval, the partial void, and the retry completing each sent exactly one message: no duplicate for the initial refund attempt")

/datum/unit_test/citations/fine_appeal_stops_collection_and_deny_resumes_it/start()
	var/mob/living/carbon/human/officer = make_officer()
	var/obj/item/weapon/card/id/officer_id = officer.get_id_card()
	var/mob/living/carbon/human/iaa = make_officer(list(access_lawyer), "Internal Affairs Agent", "IAA Test")
	var/obj/item/weapon/card/id/iaa_id = iaa.get_id_card()
	var/mob/living/carbon/human/hos = make_officer(list(access_hos), "Head of Security", "HoS Test")
	var/obj/item/weapon/card/id/hos_id = hos.get_id_card()
	var/datum/money_account/recipient = make_account("Perp", 0) //No money yet: approving leaves the fine Unpaid, not immediately Paid.
	var/datum/money_account/security_dept = make_account("Security Department", 0)
	override_security_dept(security_dept)

	var/datum/citation/fine/F = allocate(/datum/citation/fine, officer, officer_id, recipient, "Reason", 100)
	F.approve(officer, officer_id)
	TEST_ASSERT_EQUAL(F.fine_status, FINE_STATUS_UNPAID, "the fine is approved and awaiting collection")

	TEST_ASSERT(F.file_appeal(iaa, iaa_id, "Disputed"), "an IAA can appeal a fine")
	TEST_ASSERT_EQUAL(F.fine_status, FINE_STATUS_APPEALED, "the fine is now under appeal")
	TEST_ASSERT_NULL(F.collection_timer_id, "the collection timer stops while a fine is under appeal")

	recipient.money = 500 //The recipient gains money while the appeal is pending.
	F.collect_payment() //Simulates the retry timer firing; collection must still be a no-op.
	TEST_ASSERT_EQUAL(recipient.money, 500, "nothing is taken from the recipient while the fine is under appeal")
	TEST_ASSERT_EQUAL(security_dept.money, 0, "nothing reaches the department account while the fine is under appeal")

	TEST_ASSERT(F.deny_appeal(hos, hos_id), "head of security can deny the appeal")
	TEST_ASSERT_EQUAL(F.fine_status, FINE_STATUS_PAID, "denying the appeal resumed collection, and the recipient can now afford the fine in full")
	TEST_ASSERT_NULL(F.collection_timer_id, "collection finished immediately, so no retry timer is left running")
	TEST_ASSERT_EQUAL(recipient.money, 400, "collection resumed and took the $100")
	TEST_ASSERT_EQUAL(security_dept.money, 100, "the department account received the resumed payment")

/datum/unit_test/citations/fine_void_from_appeal_refunds/start()
	var/mob/living/carbon/human/officer = make_officer()
	var/obj/item/weapon/card/id/officer_id = officer.get_id_card()
	var/mob/living/carbon/human/iaa = make_officer(list(access_lawyer), "Internal Affairs Agent", "IAA Test")
	var/obj/item/weapon/card/id/iaa_id = iaa.get_id_card()
	var/mob/living/carbon/human/captain = make_officer(list(access_captain), "Captain", "Captain Test")
	var/obj/item/weapon/card/id/captain_id = captain.get_id_card()
	var/datum/money_account/recipient = make_account("Perp", 0)
	var/datum/money_account/security_dept = make_account("Security Department", 0)
	override_security_dept(security_dept)

	var/datum/citation/fine/F = allocate(/datum/citation/fine, officer, officer_id, recipient, "Reason", 100)
	F.approve(officer, officer_id)
	recipient.money = 30 //Only enough for a partial payment: the fine stays Unpaid.
	F.collect_payment()
	TEST_ASSERT_EQUAL(F.fine_status, FINE_STATUS_UNPAID, "only part of the fine is collected so far")
	TEST_ASSERT_EQUAL(F.amount_paid, 30, "$30 of the $100 was collected before the appeal")

	TEST_ASSERT(F.file_appeal(iaa, iaa_id, "Disputed after a partial payment"), "an IAA can appeal an unpaid fine with a partial payment on it")
	TEST_ASSERT_EQUAL(F.fine_status, FINE_STATUS_APPEALED, "the fine is now under appeal")

	TEST_ASSERT(F.can_void(captain_id, captain), "a captain can resolve an appealed fine by voiding it")
	TEST_ASSERT(F.void(captain, captain_id, "Appeal granted"), "voiding an appealed fine works")
	TEST_ASSERT_EQUAL(F.fine_status, FINE_STATUS_VOIDED, "the fine is now voided")
	TEST_ASSERT_EQUAL(recipient.money, 30, "the $30 already paid is refunded, back to the recipient's balance before the refund")

/datum/unit_test/citations/fine_paid_appeal_denied_stays_paid/start()
	var/mob/living/carbon/human/hos = make_officer(list(access_security, access_hos), "Head of Security", "HoS Test")
	var/obj/item/weapon/card/id/hos_id = hos.get_id_card()
	var/mob/living/carbon/human/iaa = make_officer(list(access_lawyer), "Internal Affairs Agent", "IAA Test")
	var/obj/item/weapon/card/id/iaa_id = iaa.get_id_card()
	var/datum/money_account/recipient = make_account("Perp", 500)
	var/datum/money_account/security_dept = make_account("Security Department", 0)
	override_security_dept(security_dept)

	var/datum/citation/fine/F = allocate(/datum/citation/fine, hos, hos_id, recipient, "Reason", 300)
	F.approve(hos, hos_id)
	TEST_ASSERT_EQUAL(F.fine_status, FINE_STATUS_PAID, "a fine the recipient can afford is paid as soon as it's approved")

	TEST_ASSERT(F.file_appeal(iaa, iaa_id, "Excessive"), "an IAA can appeal a fine that was already paid")
	TEST_ASSERT_EQUAL(F.fine_status, FINE_STATUS_APPEALED, "the paid fine is now under appeal")
	TEST_ASSERT_EQUAL(security_dept.money, 300, "the department keeps the money while command decides")

	TEST_ASSERT(F.deny_appeal(hos, hos_id), "head of security can deny the appeal")
	TEST_ASSERT_EQUAL(F.fine_status, FINE_STATUS_PAID, "a denied appeal puts the fine back to Paid")
	TEST_ASSERT_NULL(F.collection_timer_id, "nothing is left to collect, so no retry timer starts")
	TEST_ASSERT_EQUAL(recipient.money, 200, "the recipient isn't charged a second time")
	TEST_ASSERT(!F.can_file_appeal(iaa_id, iaa), "a paid fine can't be appealed again after a denial either")

/datum/unit_test/citations/fine_paid_appeal_granted_refunds/start()
	var/mob/living/carbon/human/hos = make_officer(list(access_security, access_hos), "Head of Security", "HoS Test")
	var/obj/item/weapon/card/id/hos_id = hos.get_id_card()
	var/mob/living/carbon/human/iaa = make_officer(list(access_lawyer), "Internal Affairs Agent", "IAA Test")
	var/obj/item/weapon/card/id/iaa_id = iaa.get_id_card()
	var/mob/living/carbon/human/captain = make_officer(list(access_captain), "Captain", "Captain Test")
	var/obj/item/weapon/card/id/captain_id = captain.get_id_card()
	var/datum/money_account/recipient = make_account("Perp", 500)
	var/datum/money_account/security_dept = make_account("Security Department", 0)
	override_security_dept(security_dept)

	var/datum/citation/fine/F = allocate(/datum/citation/fine, hos, hos_id, recipient, "Reason", 300)
	F.approve(hos, hos_id)
	TEST_ASSERT(F.file_appeal(iaa, iaa_id, "Excessive"), "an IAA can appeal a fine that was already paid")
	TEST_ASSERT(F.void(captain, captain_id, "Appeal granted"), "the captain grants the appeal by voiding the fine")
	TEST_ASSERT_EQUAL(F.fine_status, FINE_STATUS_VOIDED, "the fine is now voided")
	TEST_ASSERT_EQUAL(recipient.money, 500, "the recipient gets the whole fine back")
	TEST_ASSERT_EQUAL(security_dept.money, 0, "the refund comes out of the department account")

/datum/unit_test/citations/fine_void_appeal_access_restrictions/start()
	var/mob/living/carbon/human/officer = make_officer()
	var/obj/item/weapon/card/id/officer_id = officer.get_id_card()
	var/mob/living/carbon/human/iaa = make_officer(list(access_lawyer), "Internal Affairs Agent", "IAA Test")
	var/obj/item/weapon/card/id/iaa_id = iaa.get_id_card()
	var/mob/living/silicon/ai/AI = make_ai()
	var/datum/money_account/recipient = make_account("Perp", 500)

	var/datum/citation/fine/F = allocate(/datum/citation/fine, officer, officer_id, recipient, "Littering", FINE_SELF_APPROVE_LIMIT)
	TEST_ASSERT(!F.can_void(iaa_id, iaa), "an IAA cannot void a fine")
	TEST_ASSERT(!F.can_void(officer_id, officer), "a plain officer cannot void a fine")
	TEST_ASSERT(!F.can_void(null, AI), "a silicon cannot void a fine")
	TEST_ASSERT(!F.can_file_appeal(officer_id, officer), "a plain officer cannot file an appeal")
	TEST_ASSERT(!F.can_file_appeal(null, AI), "a silicon cannot file an appeal")

	F.fine_status = FINE_STATUS_APPEALED
	TEST_ASSERT(!F.deny_appeal(iaa, iaa_id), "an IAA cannot deny an appeal")
	TEST_ASSERT(!F.deny_appeal(officer, officer_id), "a plain officer cannot deny an appeal")
	TEST_ASSERT(!F.deny_appeal(AI, null), "a silicon cannot deny an appeal")
	TEST_ASSERT_EQUAL(F.fine_status, FINE_STATUS_APPEALED, "none of the above actually resolved the appeal")

/datum/unit_test/citations/fine_voided_excluded_from_cumulative_limit/start()
	var/mob/living/carbon/human/officer = make_officer(list(access_security))
	var/obj/item/weapon/card/id/officer_id = officer.get_id_card()
	var/mob/living/carbon/human/hos = make_officer(list(access_hos), "Head of Security", "HoS Test")
	var/obj/item/weapon/card/id/hos_id = hos.get_id_card()
	var/datum/money_account/recipient = make_account("Perp", 0)
	override_security_dept(make_account("Security Department", 0))

	var/datum/citation/fine/F1 = allocate(/datum/citation/fine, officer, officer_id, recipient, "Reason1", 60)
	F1.approve(officer, officer_id)
	TEST_ASSERT(F1.void(hos, hos_id, "Mistaken identity"), "the first fine is voided")

	var/datum/citation/fine/F2 = allocate(/datum/citation/fine, officer, officer_id, recipient, "Reason2", 60)
	TEST_ASSERT(F2.can_approve(officer_id, officer), "a second $60 fine self-approves: the voided first fine doesn't count toward the cumulative limit")

/datum/unit_test/citations/fine_appeal_only_once_ever/start()
	var/mob/living/carbon/human/officer = make_officer()
	var/obj/item/weapon/card/id/officer_id = officer.get_id_card()
	var/mob/living/carbon/human/iaa = make_officer(list(access_lawyer), "Internal Affairs Agent", "IAA Test")
	var/obj/item/weapon/card/id/iaa_id = iaa.get_id_card()
	var/mob/living/carbon/human/hos = make_officer(list(access_hos), "Head of Security", "HoS Test")
	var/obj/item/weapon/card/id/hos_id = hos.get_id_card()
	var/datum/money_account/recipient = make_account("Perp", 0)

	var/datum/citation/fine/F = allocate(/datum/citation/fine, officer, officer_id, recipient, "Reason", 100)
	TEST_ASSERT(F.file_appeal(iaa, iaa_id, "First appeal"), "the first appeal can be filed")
	TEST_ASSERT(F.deny_appeal(hos, hos_id), "head of security denies it")
	TEST_ASSERT(F.appeal_denied, "the fine is flagged as having had an appeal denied")
	TEST_ASSERT(!F.can_file_appeal(iaa_id, iaa), "a denied appeal can't be filed again, even though the fine is back to Pending")
	TEST_ASSERT(!F.file_appeal(iaa, iaa_id, "Second appeal"), "filing a second appeal fails outright")
	TEST_ASSERT_EQUAL(F.fine_status, FINE_STATUS_PENDING, "the fine is unaffected by the rejected second attempt")

/datum/unit_test/citations/fine_collection_pauses_without_switching_when_destination_disabled/start()
	var/mob/living/carbon/human/officer = make_officer()
	var/obj/item/weapon/card/id/officer_id = officer.get_id_card()
	var/datum/money_account/recipient = make_account("Perp", 30)
	var/datum/money_account/security_dept = make_account("Security Department", 0)
	var/datum/money_account/fallback_station = make_account("Fallback Station", 0)
	override_security_dept(security_dept)
	override_station_account(fallback_station)

	var/datum/citation/fine/F = allocate(/datum/citation/fine, officer, officer_id, recipient, "Reason", 100)
	F.approve(officer, officer_id) //Collects the $30 the recipient can afford right now.
	TEST_ASSERT_EQUAL(F.fine_status, FINE_STATUS_UNPAID, "only part of the fine is collected; it stays unpaid")
	TEST_ASSERT_EQUAL(F.paid_to_account, security_dept, "the department account is cached as paid_to_account")
	TEST_ASSERT_EQUAL(security_dept.money, 30, "the partial payment landed in the department account")

	recipient.money = 100 //The recipient can now afford the rest.
	security_dept.disabled = TRUE
	F.collect_payment() //Simulates the retry timer firing.
	TEST_ASSERT_EQUAL(F.fine_status, FINE_STATUS_UNPAID, "collection pauses rather than switching to the station account fallback once the cached destination is disabled")
	TEST_ASSERT_EQUAL(F.amount_paid, 30, "nothing more was collected while paused")
	TEST_ASSERT_EQUAL(fallback_station.money, 0, "the fallback account never received anything")

	security_dept.disabled = FALSE
	F.collect_payment()
	TEST_ASSERT_EQUAL(F.fine_status, FINE_STATUS_PAID, "collection resumes into the same cached account once it's re-enabled")
	TEST_ASSERT_EQUAL(security_dept.money, 100, "the rest of the fine landed back in the same department account")

/datum/unit_test/citations/fine_refund_skips_while_account_disabled/start()
	var/mob/living/carbon/human/officer = make_officer()
	var/obj/item/weapon/card/id/officer_id = officer.get_id_card()
	var/mob/living/carbon/human/hos = make_officer(list(access_hos), "Head of Security", "HoS Test")
	var/obj/item/weapon/card/id/hos_id = hos.get_id_card()
	var/datum/money_account/recipient = make_account("Perp", 500)
	var/datum/money_account/security_dept = make_account("Security Department", 0)
	override_security_dept(security_dept)

	var/datum/citation/fine/F = allocate(/datum/citation/fine, officer, officer_id, recipient, "Reason", 100)
	F.approve(officer, officer_id)
	TEST_ASSERT_EQUAL(F.fine_status, FINE_STATUS_PAID, "the fine is fully paid before voiding")

	recipient.disabled = TRUE
	F.void(hos, hos_id, "Reason")
	TEST_ASSERT_EQUAL(F.refund_owed(), 100, "nothing refunds while the recipient's account is disabled")
	TEST_ASSERT_NOTNULL(F.refund_timer_id, "the retry timer keeps running rather than giving up")

	recipient.disabled = FALSE
	F.process_refund()
	TEST_ASSERT_EQUAL(F.refund_owed(), 0, "the refund completes once the recipient's account is re-enabled")
	TEST_ASSERT_EQUAL(recipient.money, 500, "the recipient gets their $100 back, to their starting balance")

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

	// Simulates navigating away mid-print.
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

/datum/unit_test/citations/citations_pda_app_fines_only/start()
	var/obj/item/weapon/cartridge/hos/hos_cart = allocate(/obj/item/weapon/cartridge/hos)
	TEST_ASSERT(/datum/pda_app/cart/citations in hos_cart.starting_apps, "the HoS cartridge carries the Citations PDA app")

	var/obj/item/weapon/cartridge/captain/captain_cart = allocate(/obj/item/weapon/cartridge/captain)
	TEST_ASSERT(/datum/pda_app/cart/citations in captain_cart.starting_apps, "the captain cartridge carries the Citations PDA app")

	var/mob/living/carbon/human/officer = parity_human()
	var/datum/pda_app/cart/citations/app = allocate(/datum/pda_app/cart/citations)
	TEST_ASSERT(!findtext(app.get_dat(officer), "action=caution"), "the Citations PDA app no longer offers Issue Caution: that stays on the TicketWriter and console")

/datum/unit_test/citations/ticket_writer_print_cycle/start()
	var/mob/living/carbon/human/officer = parity_human() //Bare, no ID: leaves both hands free.
	var/obj/item/device/ticket_writer/TW = allocate(/obj/item/device/ticket_writer)
	TW.print_delay = 1
	officer.put_in_hands(TW)

	allocated += TW.write_citation(officer, "Perp", "Reason")
	TEST_ASSERT(TW.printing, "printing is TRUE while the paper is being printed")

	sleep(2)
	TEST_ASSERT(!TW.printing, "printing resets to FALSE once the paper is done")
	var/found = FALSE
	for(var/obj/item/weapon/paper/citation/P in officer.held_items)
		found = TRUE
		allocated += P
	TEST_ASSERT(found, "the printed caution paper ends up in the user's hands")

/datum/unit_test/citations/ticket_writer_new_holder_takes_over_prompts/start()
	var/mob/living/carbon/human/first = make_officer()
	var/mob/living/carbon/human/second = make_officer()
	var/obj/item/device/ticket_writer/TW = allocate(/obj/item/device/ticket_writer)

	first.put_in_hands(TW)
	TW.prompting_user = makeweakref(first) //As if the first officer's prompts were still open.
	TW.attack_self(first)
	TEST_ASSERT_EQUAL(TW.prompting_user?.get(), first, "the same officer can't stack a second set of prompts")

	first.drop_item(TW, force_drop = TRUE)
	second.put_in_hands(TW)
	TW.attack_self(second) //No client, so the prompts come back empty at once.
	TEST_ASSERT_NULL(TW.prompting_user, "a new holder isn't locked out by the first officer's open prompts")
	TEST_ASSERT(!TW.printing, "nothing is left printing after an abandoned prompt")

/datum/unit_test/citations/ticket_writer_qdeleted_during_print/start()
	var/mob/living/carbon/human/officer = make_officer()
	var/obj/item/device/ticket_writer/TW = allocate(/obj/item/device/ticket_writer)
	TW.print_delay = 1
	officer.put_in_hands(TW)

	allocated += TW.write_citation(officer, "Perp", "Reason")
	qdel(TW)
	sleep(2)
	TEST_ASSERT_EQUAL(TW.printing, FALSE, "the spawned callback still resets printing before bailing out")
	var/obj/item/weapon/paper/citation/P = locate() in officer.held_items
	TEST_ASSERT_NULL(P, "no paper is printed once the TicketWriter is deleted mid-print")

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

	// Against a separate record so it doesn't shift security_record's com_N indices.
	make_security_record("Sample Target", "TEST-ID-SAMPLE")
	var/datum/citation/sample = allocate(/datum/citation, officer, officer_id, "Sample Target", "Loitering in the hallway")
	TEST_ASSERT(sample.flavour_text in sample.record_claim_flavour_pool(), "a commented citation's flavour line is always one of the record-claiming pool")

	var/datum/citation/C2 = allocate(/datum/citation, officer, officer_id, "Nobody Nowhere", "Loitering in the hallway")
	TEST_ASSERT(!C2.record_commented, "a citation against someone with no matching record adds no comment")
	TEST_ASSERT(!findtext(C2.flavour_text, "noted on your record"), "a citation with no matching record never claims one was noted")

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
	TW.print_delay = 1
	bystander.put_in_hands(TW)
	var/datum/data/record/security_record = make_security_record("Perp", "TEST-ID-BADMIN")

	TEST_ASSERT(!TW.has_access(bystander), "the badmin TicketWriter refuses a holder with no admin rights")

	var/datum/citation/C = TW.write_citation(bystander, "Perp", "Reason")
	allocated += C
	TEST_ASSERT(!C.station_record, "a badmin citation is not station record business")
	TEST_ASSERT(!C.record_commented, "a badmin citation never adds a crew security record comment")
	TEST_ASSERT_NULL(security_record.fields["com_1"], "a badmin citation leaves the matching crew record untouched")
	TEST_ASSERT(!(C in all_citations), "a badmin citation never appears in the station's citation log (console/PDA read straight from this list)")
	TEST_ASSERT(!findtext(C.flavour_text, "noted on your record"), "a badmin citation never claims to be noted on a record")
	TEST_ASSERT(admin_log_contains("issued a caution (#[C.id]) to Perp"), "the admin log line for this badmin citation names it")

	sleep(2)
	var/obj/item/weapon/paper/citation/P
	for(var/obj/item/weapon/paper/citation/held in bystander.held_items)
		P = held
		allocated += held
	TEST_ASSERT(P, "write_citation() prints a paper regardless of has_access(), which the attack_self() gate checks separately")
	TEST_ASSERT(findtext(P.info, "Official Warning"), "the badmin TicketWriter's citations are labelled Warning, not Caution")
	TEST_ASSERT(findtext(P.info, "Office of Station Administration"), "the badmin TicketWriter's citations are filed under the Office of Station Administration")
	TEST_ASSERT(findtext(P.name, "Official Warning - Perp"), "the paper's name also uses the Warning label")
	TEST_ASSERT_EQUAL(P.window_title, "Official Warning - Perp", "the browse window title also uses the Warning label")

/datum/unit_test/citations/centcom_ticket_writer_requires_centcom_access/start()
	var/mob/living/carbon/human/officer = make_officer(list(access_security)) //Plain security access, no CentCom access.
	var/obj/item/device/ticket_writer/centcom/TW = allocate(/obj/item/device/ticket_writer/centcom)
	TW.print_delay = 1
	TEST_ASSERT(!TW.has_access(officer), "security access alone is not enough to use the CentCom TicketWriter")

	var/mob/living/carbon/human/ert_leader = make_officer(list(access_cent_general), "Emergency Responder Leader", "ERT Leader Test")
	TEST_ASSERT(TW.has_access(ert_leader), "CentCom access lets the CentCom TicketWriter be used")

	var/datum/data/record/security_record = make_security_record("Perp", "TEST-ID-CENTCOM")

	// Needs a jumpsuit first, or wearing the ID silently fails and leaves it stuck in the hand.
	var/obj/item/clothing/under/color/grey/jumpsuit = allocate(/obj/item/clothing/under/color/grey)
	ert_leader.equip_to_slot_if_possible(jumpsuit, slot_w_uniform)
	ert_leader.equip_to_slot_if_possible(ert_leader.get_id_card(), slot_wear_id)
	ert_leader.put_in_hands(TW)
	var/datum/citation/C = TW.write_citation(ert_leader, "Perp", "Reason")
	allocated += C
	TEST_ASSERT(!C.station_record, "a CentCom citation is not station record business")
	TEST_ASSERT(!C.record_commented, "a CentCom citation never adds a crew security record comment")
	TEST_ASSERT_NULL(security_record.fields["com_1"], "a CentCom citation leaves the matching crew record untouched")
	TEST_ASSERT(!(C in all_citations), "a CentCom citation never appears in the station's citation log (console/PDA read straight from this list)")
	TEST_ASSERT(!findtext(C.flavour_text, "noted on your record"), "a CentCom citation never claims to be noted on a record")
	TEST_ASSERT(admin_log_contains("issued a caution (#[C.id]) to Perp"), "the admin log line for this CentCom citation names it")

	sleep(2)
	var/obj/item/weapon/paper/citation/P
	for(var/obj/item/weapon/paper/citation/held in ert_leader.held_items)
		P = held
		allocated += held
	TEST_ASSERT(P, "the CentCom TicketWriter prints a paper once its holder has CentCom access")
	TEST_ASSERT(findtext(P.info, "Official Caution"), "the CentCom TicketWriter's citations keep the normal Caution label")
	TEST_ASSERT(findtext(P.info, "Nanotrasen Central Command"), "the CentCom TicketWriter's citations are filed under Nanotrasen Central Command")

/datum/unit_test/citations/inspector_ticket_writer_requires_iaa_access/start()
	var/mob/living/carbon/human/officer = make_officer(list(access_security)) //Plain security access, no IAA (access_lawyer) access.
	var/obj/item/device/ticket_writer/inspector/TW = allocate(/obj/item/device/ticket_writer/inspector)
	TEST_ASSERT(!TW.has_access(officer), "plain station security access is not enough to use the IAA TicketWriter")

	var/mob/living/carbon/human/iaa = make_officer(list(access_lawyer), "Internal Affairs Agent", "IAA Test")
	TEST_ASSERT(TW.has_access(iaa), "IAA access (access_lawyer) lets the IAA TicketWriter be used")

/datum/unit_test/citations/adminism_ticket_writer/start()
	var/obj/item/device/ticket_writer/badmin/adminism/TW = allocate(/obj/item/device/ticket_writer/badmin/adminism)

	var/mob/living/carbon/human/bystander = parity_human() //No faith, no admin rights.
	TEST_ASSERT(!TW.has_access(bystander), "a non-follower with no admin rights is refused")

	var/mob/living/carbon/human/follower = parity_human()
	follower.mind = new /datum/mind("adminism_unit_test") // Not allocate()d: minds must never be deleted.
	follower.mind.current = follower
	follower.mind.faith = allocate(/datum/religion/admins)
	TEST_ASSERT(TW.has_access(follower), "an Adminism follower can use the Adminism Fowl Play")

	var/datum/citation/C = TW.write_citation(follower, "Perp", "Reason")
	allocated += C
	TEST_ASSERT_EQUAL(C.authority, follower.mind.faith.deity_name, "the citation is filed under the follower's current deity name")

	// Detach the deliberately-leaked mind from the mob and faith allocate() is about to tear down.
	follower.mind.faith = null
	follower.mind.current = null

/datum/unit_test/citations/adminism_equip_chaplain_gives_fowl_play/start()
	var/mob/living/carbon/human/chaplain = parity_human()
	// Needs a jumpsuit first, or the belt-slot equip silently fails and it falls back to a backpack.
	var/obj/item/clothing/under/color/grey/jumpsuit = allocate(/obj/item/clothing/under/color/grey)
	chaplain.equip_to_slot_if_possible(jumpsuit, slot_w_uniform)

	var/datum/religion/admins/faith = allocate(/datum/religion/admins)
	faith.equip_chaplain(chaplain)

	var/obj/item/device/ticket_writer/badmin/adminism/TW = locate() in chaplain
	allocated += TW
	TEST_ASSERT(TW, "equip_chaplain() gives the chaplain an Adminism Fowl Play")
