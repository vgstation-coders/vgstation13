var/global/wages_enabled = 0
var/global/roundstart_enable_wages = 0

var/global/requested_payroll_amount = 0
var/payroll_modifier = 1
var/adjusted_wage_gain = 0

/proc/wageSetup()
	if(roundstart_enable_wages)
		wages_enabled = 1
		stationAllowance()
	WageLoop()

/*

Things that increase wages:

* shipping plasma to centcom increases all wages.
* reducing the salary of one account will increase the other accounts'


Things that decrease wages:

* creating a new station account with some starting funds, and a salary, will decease
* increasing the salary of one account will decrease the other accounts'


All wages are increased by 10% by default thanks to the overhead Nanotrasen gives for every job.
If all wages are increased further, for example by shipping plasma, the wage increase announcement will be used.
If all wages are decreased bellow 100%, for example due to the AI spending all the station funds on monkey cube crates, the wage reduction announcement will be used

*/

/datum/command_alert/wages
	name = "wage payout"
	alert_title = "Quarter-Hourly Salary"
	message = "Payroll has been processed. All eligible accounts have received their paycheck as a direct deposit."
	noalert = 1
	small = 1

/datum/command_alert/wage/announce()
	message = "Payroll has been processed. All eligible accounts have received their paycheck as a direct deposit."
	..()

/datum/command_alert/wage_increase
	name = "wage raise"
	alert_title = "Quarter-Hourly Salary"
	message = "Payroll has been processed. Thanks to the high productivity of the station staff, all wages have been increased by ERROR."
	noalert = 1
	small = 1

/datum/command_alert/wage_increase/announce()
	message = "Payroll has been processed. Thanks to the high productivity of the station staff, all wages have been increased by [round(100*payroll_modifier - 100)]%."
	..()

/datum/command_alert/wage_reduction
	name = "wage reduction"
	alert_title = "Quarter-Hourly Salary"
	message = "Payroll has been processed. Financial mismanagement has resulted in all wages being reduced by ERROR."
	noalert = 1
	small = 1

/datum/command_alert/wage_reduction/announce()
	message = "Payroll has been processed. Financial mismanagement has resulted in all wages being reduced by [round(100*payroll_modifier - 100)]%."
	..()

// The wage can change after the adjustment is set, so it is limited to the wage again whenever it is read.
/datum/money_account/proc/get_payroll_adjustment()
	return clamp(payroll_adjustment, -wage_gain, wage_gain)

/datum/money_account/proc/get_next_paycheck()
	return wage_gain + get_payroll_adjustment()

/datum/money_account/proc/is_payroll_adjustable()
	return wage_gain > 0 && (src in all_station_accounts)

/datum/money_account/proc/set_payroll_adjustment(amount, reason)
	// round() rounds down, which would make a dock one credit bigger than a bonus of the same amount.
	var/whole_amount = round(abs(amount))
	payroll_adjustment = clamp(amount < 0 ? -whole_amount : whole_amount, -wage_gain, wage_gain)
	payroll_adjustment_reason = reason
	return payroll_adjustment

/datum/money_account/proc/clear_payroll_adjustment()
	payroll_adjustment = 0
	payroll_adjustment_reason = ""

/datum/money_account/proc/get_payroll_adjustment_text()
	var/adjustment = get_payroll_adjustment()
	return "[adjustment > 0 ? "bonus" : "docked"] $[abs(adjustment)]: [payroll_adjustment_reason]"

/proc/stationAllowance()//grants the station the allowance it'll need to pay the next salary
	if(!station_account)
		message_admins("Station allowance skipped, no station account found.")
		return

	for(var/obj/machinery/computer/accounting/A in machines)
		A.new_cycle()

	var/total_allowance = station_allowance + WageBonuses() + station_funding + station_bonus
	station_account.money += total_allowance
	station_bonus = 0

	new /datum/transaction(station_account, "Nanotrasen station allowance", "[total_allowance]", "Nanotrasen Payroll Server", send2PDAs=FALSE)


/proc/wagePayout()
	if(!station_account)
		message_admins("Wage payout skipped, no station account found.")
		return
	//adding extra allowance due to latejoiners
	if (latejoiner_allowance > 0)
		station_allowance += latejoiner_allowance
		station_account.money += latejoiner_allowance

		new /datum/transaction(station_account,"Nanotrasen new employee allowance","[latejoiner_allowance]","Nanotrasen Payroll Server",send2PDAs=FALSE)
		latejoiner_allowance = 0

	//checking for wage raises/decreases and emptying station account
	requested_payroll_amount = 0
	for(var/datum/money_account/Acc in all_station_accounts)
		requested_payroll_amount += Acc.get_next_paycheck()
	if(requested_payroll_amount>0)
		payroll_modifier = station_account.money / requested_payroll_amount
	else
		payroll_modifier = 1
	message_admins("Wages: Payroll Modifier is [round(100*payroll_modifier - 100)]%.")

	new /datum/transaction(station_account,"Employee and Department salaries","-[station_account.money]","Account Database",send2PDAs=FALSE)
	station_account.money = 0

	//actually paying the departments and employees
	for(var/datum/money_account/Acc in all_money_accounts)
		if(Acc == station_account || !Acc.wage_gain)
			Acc.clear_payroll_adjustment()
			continue
		if(locate(Acc) in all_station_accounts)
			adjusted_wage_gain = max(round(Acc.get_next_paycheck()*payroll_modifier), 0)
			var/payroll_purpose = "Nanotrasen employee payroll"
			var/adjustment = Acc.get_payroll_adjustment()
			if(adjustment)
				payroll_purpose = "[payroll_purpose] ([Acc.get_payroll_adjustment_text()])"
			var/left_from_virtual_wallet = adjusted_wage_gain
			var/decimal_wage_ratio = 0
			var/list/obj/item/device/pda/matching_PDAs = list()
			for(var/obj/item/device/pda/PDA in PDAs)
				// Only works and does this if ID is in PDA
				if(PDA?.id?.virtual_wallet)
					var/datum/pda_app/balance_check/app = locate(/datum/pda_app/balance_check) in PDA.applications
					if(app && app.linked_db && Acc == app.linked_db.attempt_account_access(PDA.id.associated_account_number, 0, 2, 0))
						matching_PDAs.Add(PDA)
			if(matching_PDAs.len)
				decimal_wage_ratio = Acc.virtual_wallet_wage_ratio/100
			for(var/obj/item/device/pda/PDA in matching_PDAs)
				left_from_virtual_wallet -= round(adjusted_wage_gain*(decimal_wage_ratio/matching_PDAs.len))
				PDA.id.virtual_wallet.money += round(adjusted_wage_gain*(decimal_wage_ratio/matching_PDAs.len))
				if(round(adjusted_wage_gain*(decimal_wage_ratio/matching_PDAs.len)) > 0)
					new /datum/transaction(PDA.id.virtual_wallet,payroll_purpose,"[round(adjusted_wage_gain*(decimal_wage_ratio/matching_PDAs.len))]",station_account.owner_name)
			Acc.money += left_from_virtual_wallet

			if(left_from_virtual_wallet > 0 || adjustment)
				new /datum/transaction(Acc,payroll_purpose,"[left_from_virtual_wallet]",station_account.owner_name,send2PDAs = left_from_virtual_wallet > 0)
			Acc.clear_payroll_adjustment()

		else 	//non-station accounts get their money from magic, not that these accounts have any wages anyway
			Acc.money += Acc.wage_gain
			if(Acc.wage_gain > 0)
				new /datum/transaction(Acc,"mysterious transaction","[Acc.wage_gain]","unknown")

	//telling the crew
	if(payroll_modifier > 1.1)//taking the overhead into account
		command_alert(/datum/command_alert/wage_increase)
	else if(payroll_modifier < 1)
		command_alert(/datum/command_alert/wage_reduction)
	else
		command_alert(/datum/command_alert/wages)

	//refuelling the station account for the next salary
	stationAllowance()

/proc/WageBonuses()		//Add any conditions that increase wages here
	var/bonus = 0

	//1000 bonus per prisoner
	for(var/mob/living/carbon/human/H in current_prisoners)
		if(H.z == map.zMainStation && !isspace(get_area(H)) && !H.isDead())
			bonus += 1000

	return bonus

/proc/WageLoop()
	set waitfor = 0
	usr = null
	while(1) //looping
		sleep(15 MINUTES)
		if(wages_enabled)
			wagePayout()
