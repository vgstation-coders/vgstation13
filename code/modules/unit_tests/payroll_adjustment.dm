#define TEST_WAGE 100
#define TEST_CUT_WAGE 40
#define TEST_BONUS 50
#define TEST_OVER_THE_WAGE (TEST_WAGE + TEST_BONUS)
// Not a whole number of credits, and what is left of it once rounded
#define TEST_UNEVEN_AMOUNT 12.5
#define TEST_UNEVEN_AMOUNT_ROUNDED 12
#define TEST_UNDER_A_CREDIT 0.5

/datum/unit_test/payroll_adjustment
	abstract_type = /datum/unit_test/payroll_adjustment

/datum/unit_test/payroll_adjustment/amounts/start()
	var/datum/money_account/account = allocate(/datum/money_account)
	account.wage_gain = TEST_WAGE
	TEST_ASSERT_EQUAL(account.set_payroll_adjustment(TEST_UNEVEN_AMOUNT, "Test"), TEST_UNEVEN_AMOUNT_ROUNDED, "A bonus wasn't rounded down.")
	TEST_ASSERT_EQUAL(account.set_payroll_adjustment(-TEST_UNEVEN_AMOUNT, "Test"), -TEST_UNEVEN_AMOUNT_ROUNDED, "A dock wasn't rounded like a bonus of the same amount.")
	TEST_ASSERT_EQUAL(account.set_payroll_adjustment(-TEST_UNDER_A_CREDIT, "Test"), 0, "A dock of less than a credit docked something.")
	TEST_ASSERT_EQUAL(account.set_payroll_adjustment(TEST_OVER_THE_WAGE, "Test"), TEST_WAGE, "A bonus was bigger than the wage.")
	TEST_ASSERT_EQUAL(account.get_next_paycheck(), TEST_WAGE * 2, "A bonus of the whole wage didn't double the paycheck.")
	TEST_ASSERT_EQUAL(account.set_payroll_adjustment(-TEST_OVER_THE_WAGE, "Test"), -TEST_WAGE, "A dock was bigger than the wage.")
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

// wagePayout() pays every account from the station's, so this gives it a payroll of its own and puts the real one back.
/datum/unit_test/payroll_adjustment/payout
	var/payroll_replaced = FALSE
	var/datum/money_account/real_station_account
	var/list/real_money_accounts
	var/list/real_station_accounts
	var/real_latejoiner_allowance
	var/real_station_bonus
	var/real_payroll_modifier
	var/real_requested_payroll_amount

/datum/unit_test/payroll_adjustment/payout/Destroy()
	if(payroll_replaced)
		station_account = real_station_account
		all_money_accounts = real_money_accounts
		all_station_accounts = real_station_accounts
		latejoiner_allowance = real_latejoiner_allowance
		station_bonus = real_station_bonus
		payroll_modifier = real_payroll_modifier
		requested_payroll_amount = real_requested_payroll_amount
	..()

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

	real_station_account = station_account
	real_money_accounts = all_money_accounts
	real_station_accounts = all_station_accounts
	real_latejoiner_allowance = latejoiner_allowance
	real_station_bonus = station_bonus
	real_payroll_modifier = payroll_modifier
	real_requested_payroll_amount = requested_payroll_amount
	payroll_replaced = TRUE
	station_account = allocate(/datum/money_account)
	all_station_accounts = employees
	all_money_accounts = list(station_account) + employees
	latejoiner_allowance = 0
	// Exactly what is owed, so that nobody's pay is scaled
	for(var/datum/money_account/account in employees)
		station_account.money += account.get_next_paycheck()
	wagePayout()

	TEST_ASSERT_EQUAL(payroll_modifier, 1, "The payroll wasn't paid in full.")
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
/datum/unit_test/payroll_adjustment/own_payroll
	var/list/datum/money_account/test_accounts = list()

/datum/unit_test/payroll_adjustment/own_payroll/Destroy()
	all_money_accounts -= test_accounts
	all_station_accounts -= test_accounts
	..()

// Someone holding an ID tied to a station account with a wage, as the wage HUD needs to read them.
/datum/unit_test/payroll_adjustment/own_payroll/proc/make_employee(var/turf/where)
	var/mob/living/carbon/human/employee = allocate(/mob/living/carbon/human, where)
	var/datum/money_account/account = create_account(wage_payout = TEST_WAGE)
	test_accounts += account
	var/obj/item/weapon/card/id/card = allocate(/obj/item/weapon/card/id)
	card.associated_account_number = account.account_number
	employee.put_in_hands(card)
	return employee

/datum/unit_test/payroll_adjustment/own_payroll/start()
	var/mob/living/carbon/human/head = make_employee(run_loc_bottom_left)
	var/mob/living/carbon/human/employee = make_employee(get_step(run_loc_bottom_left, EAST))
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
#undef TEST_OVER_THE_WAGE
#undef TEST_UNEVEN_AMOUNT
#undef TEST_UNEVEN_AMOUNT_ROUNDED
#undef TEST_UNDER_A_CREDIT
