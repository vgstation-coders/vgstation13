#define TEST_WAGE 100
#define TEST_CUT_WAGE 40
#define TEST_BONUS 50

/datum/unit_test/payroll_adjustment
	abstract_type = /datum/unit_test/payroll_adjustment
	var/list/datum/money_account/test_accounts = list()

/datum/unit_test/payroll_adjustment/Destroy()
	all_money_accounts -= test_accounts
	all_station_accounts -= test_accounts
	..()

// Someone holding an ID tied to a station account with a wage, as the wage HUD needs to read them.
/datum/unit_test/payroll_adjustment/proc/make_employee(var/turf/where)
	var/mob/living/carbon/human/employee = allocate(/mob/living/carbon/human, where)
	var/datum/money_account/account = allocate(/datum/money_account)
	account.wage_gain = TEST_WAGE
	// create_account() numbers accounts from 11111 up
	account.account_number = test_accounts.len + 1
	test_accounts += account
	all_money_accounts += account
	all_station_accounts += account
	var/obj/item/weapon/card/id/card = allocate(/obj/item/weapon/card/id)
	card.associated_account_number = account.account_number
	employee.put_in_hands(card)
	return employee

/datum/unit_test/payroll_adjustment/amounts/start()
	var/datum/money_account/account = allocate(/datum/money_account)
	account.wage_gain = TEST_WAGE
	TEST_ASSERT_EQUAL(account.set_payroll_adjustment(12.5, "Test"), 12, "A bonus of 12.5 wasn't rounded down.")
	TEST_ASSERT_EQUAL(account.set_payroll_adjustment(-12.5, "Test"), -12, "A dock of 12.5 wasn't rounded like a bonus of 12.5.")
	TEST_ASSERT_EQUAL(account.set_payroll_adjustment(-0.5, "Test"), 0, "A dock of less than a credit docked something.")
	TEST_ASSERT_EQUAL(account.set_payroll_adjustment(TEST_WAGE * 1.5, "Test"), TEST_WAGE, "A bonus was bigger than the wage.")
	TEST_ASSERT_EQUAL(account.get_next_paycheck(), TEST_WAGE * 2, "A bonus of the whole wage didn't double the paycheck.")
	TEST_ASSERT_EQUAL(account.set_payroll_adjustment(-TEST_WAGE * 1.5, "Test"), -TEST_WAGE, "A dock was bigger than the wage.")
	TEST_ASSERT_EQUAL(account.get_next_paycheck(), 0, "A dock of the whole wage left something to pay.")

/datum/unit_test/payroll_adjustment/wage_cut/start()
	var/datum/money_account/account = allocate(/datum/money_account)
	account.wage_gain = TEST_WAGE
	account.set_payroll_adjustment(TEST_WAGE, "Good work")
	account.wage_gain = TEST_CUT_WAGE
	TEST_ASSERT_EQUAL(account.get_payroll_adjustment(), TEST_CUT_WAGE, "A bonus stayed bigger than a wage that was cut.")
	TEST_ASSERT_EQUAL(account.get_payroll_adjustment_text(), "bonus $[TEST_CUT_WAGE]: Good work", "A bonus is shown as more than what will be paid.")
	TEST_ASSERT_EQUAL(account.get_next_paycheck(), TEST_CUT_WAGE * 2, "A bonus paid more than a wage that was cut.")

	account.wage_gain = TEST_WAGE
	account.set_payroll_adjustment(-TEST_WAGE, "Late")
	account.wage_gain = TEST_CUT_WAGE
	TEST_ASSERT_EQUAL(account.get_payroll_adjustment_text(), "docked $[TEST_CUT_WAGE]: Late", "A dock is shown as more than what will be taken.")
	TEST_ASSERT_EQUAL(account.get_next_paycheck(), 0, "A dock took more than a wage that was cut.")

	account.wage_gain = 0
	TEST_ASSERT_EQUAL(account.get_payroll_adjustment(), 0, "An account without a wage still has an adjustment.")

/datum/unit_test/payroll_adjustment/payout/start()
	var/datum/money_account/with_bonus = allocate(/datum/money_account)
	var/datum/money_account/docked = allocate(/datum/money_account)
	var/datum/money_account/wage_cut = allocate(/datum/money_account)
	var/list/datum/money_account/employees = list(with_bonus, docked, wage_cut)
	for(var/datum/money_account/account in employees)
		account.wage_gain = TEST_WAGE
	with_bonus.set_payroll_adjustment(TEST_BONUS, "Good work")
	docked.set_payroll_adjustment(-TEST_WAGE, "Late")
	wage_cut.set_payroll_adjustment(TEST_WAGE, "Overtime")
	wage_cut.wage_gain = TEST_CUT_WAGE

	// wagePayout() pays every account from the station's, so it is given a payroll of its own
	var/datum/money_account/real_station_account = station_account
	var/list/real_money_accounts = all_money_accounts
	var/list/real_station_accounts = all_station_accounts
	var/real_latejoiner_allowance = latejoiner_allowance
	var/real_station_bonus = station_bonus
	var/real_payroll_modifier = payroll_modifier
	var/real_requested_payroll_amount = requested_payroll_amount
	station_account = allocate(/datum/money_account)
	all_station_accounts = employees
	all_money_accounts = list(station_account) + employees
	latejoiner_allowance = 0
	// Exactly what is owed, so that nobody's pay is scaled
	for(var/datum/money_account/account in employees)
		station_account.money += account.get_next_paycheck()
	wagePayout()
	var/paid_modifier = payroll_modifier
	station_account = real_station_account
	all_money_accounts = real_money_accounts
	all_station_accounts = real_station_accounts
	latejoiner_allowance = real_latejoiner_allowance
	station_bonus = real_station_bonus
	payroll_modifier = real_payroll_modifier
	requested_payroll_amount = real_requested_payroll_amount

	TEST_ASSERT_EQUAL(paid_modifier, 1, "The payroll wasn't paid in full.")
	TEST_ASSERT_EQUAL(with_bonus.money, TEST_WAGE + TEST_BONUS, "A bonus wasn't paid on top of the wage.")
	var/datum/transaction/payment = with_bonus.transaction_log[with_bonus.transaction_log.len]
	TEST_ASSERT_EQUAL(payment.purpose, "Nanotrasen employee payroll (bonus $[TEST_BONUS]: Good work)", "A bonus wasn't named on the payment.")
	TEST_ASSERT_EQUAL(payment.amount, "[TEST_WAGE + TEST_BONUS]", "The payment of a bonus has the wrong amount.")

	TEST_ASSERT_EQUAL(docked.money, 0, "A fully docked account was paid.")
	TEST_ASSERT(docked.transaction_log.len, "A fully docked account has no record of its payroll.")
	payment = docked.transaction_log[docked.transaction_log.len]
	TEST_ASSERT_EQUAL(payment.purpose, "Nanotrasen employee payroll (docked $[TEST_WAGE]: Late)", "A dock wasn't named on the payment.")
	TEST_ASSERT_EQUAL(payment.amount, "0", "The payment of a fully docked account has the wrong amount.")

	TEST_ASSERT_EQUAL(wage_cut.money, TEST_CUT_WAGE * 2, "A bonus paid more than a wage that was cut.")
	payment = wage_cut.transaction_log[wage_cut.transaction_log.len]
	TEST_ASSERT_EQUAL(payment.purpose, "Nanotrasen employee payroll (bonus $[TEST_CUT_WAGE]: Overtime)", "The payment names a bigger bonus than was paid.")

	for(var/datum/money_account/account in employees)
		TEST_ASSERT_EQUAL(account.payroll_adjustment, 0, "An adjustment was still pending after the payroll.")

// Needs the powered accounts database of the map, on the main station's z-level.
/datum/unit_test/payroll_adjustment/own_payroll/start()
	var/mob/living/carbon/human/head = make_employee(get_test_turf(0, 0))
	var/mob/living/carbon/human/employee = make_employee(get_test_turf(1, 0))
	var/obj/item/weapon/card/id/head_card = head.get_id_card()
	head_card.access = list(access_hop)
	head.apply_hud(allocate(/datum/visioneffect/accountdb/wage))

	var/datum/money_account/employee_account = employee.get_wage_hud_account(head)
	TEST_ASSERT_NOTNULL(employee_account, "The wage HUD didn't find the account of an employee.")
	TEST_ASSERT(employee.can_adjust_payroll_of(head, employee_account), "A head of personnel couldn't adjust the payroll of an employee.")
	var/datum/money_account/head_account = head.get_wage_hud_account(head)
	TEST_ASSERT_NOTNULL(head_account, "The wage HUD didn't find the account of its wearer.")
	TEST_ASSERT(!head.can_adjust_payroll_of(head, head_account), "A head of personnel could adjust their own payroll.")

#undef TEST_WAGE
#undef TEST_CUT_WAGE
#undef TEST_BONUS
