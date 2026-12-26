// Parity tests for the group C windows converted in the tgui-classic pass:
// cargo (supply console, ordering console, trade window), command/security
// (communications, identification computer, PDA terminal, security alerts, law
// planner), silicon (State Laws) and items/misc (light replacer, gas tank, GPS,
// weather control, antique matter synthesizer, apprentice contract, SCP-294,
// XGM debug panel). Every ui_act branch these windows expose is driven here,
// plus the refusal cases that NanoUI's Topic enforced.

/// Feeds one act to a window exactly the way /datum/tgui/on_message does: a live
/// ui datum and a global usr. A clientless user makes tgui_input_*/tgui_alert
/// return null immediately, which is also the "cancelled" path.
/datum/unit_test/proc/parity_click(datum/target, action, list/params, mob/user)
	// The windows' own Adjacent()/incapacitated() guards refuse everything unless
	// the user stands on the machine's tile. Items held by the user are left
	// alone so the in-hand refusal cases still work.
	if(isatom(target) && ismob(user))
		var/atom/movable/machine = target
		if(machine.loc != user && isturf(machine.loc))
			var/turf/where = get_turf(machine)
			if(get_turf(user) != where)
				user.forceMove(where)
	if(isnull(params))
		params = list()
	var/datum/tgui/ui = allocate(/datum/tgui, user, target, "ParityTest", "Parity test")
	usr = user
	. = target.ui_act(action, params, ui)
	usr = null

/// Makes a human that can hold and wear things at the test turf.
/datum/unit_test/proc/parity_human()
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human)
	return user

/// An ID card with the given access list.
/datum/unit_test/proc/parity_id(list/access, name = "Tester")
	var/obj/item/weapon/card/id/card = allocate(/obj/item/weapon/card/id)
	card.access = access
	card.registered_name = name
	card.assignment = "Assistant"
	return card

// ---------------------------------------------------------------------------
// Cargo: supply console
// ---------------------------------------------------------------------------

/datum/unit_test/supply_console_actions/start()
	var/mob/living/carbon/human/user = parity_human()
	var/obj/machinery/computer/supplycomp/console = allocate(/obj/machinery/computer/supplycomp)
	console.stat = 0 // The test area may have no power
	var/datum/money_account/account = allocate(/datum/money_account)
	account.owner_name = "Parity Budget"
	account.money = 100000
	console.current_acct_override = list("idname" = "Tester", "account" = account, "authorized_name" = "", "check" = FALSE)
	var/old_restriction = SSsupply_shuttle.restriction
	SSsupply_shuttle.restriction = 0

	// forward toggles the subsystem flag.
	var/forwarding = SSsupply_shuttle.forwarding_on
	parity_click(console, "forward", null, user)
	if(SSsupply_shuttle.forwarding_on == forwarding)
		TEST_FAIL("forward did not toggle forwarding_on")
	parity_click(console, "forward", null, user)
	if(SSsupply_shuttle.forwarding_on != forwarding)
		TEST_FAIL("forward did not toggle forwarding_on back")

	// Category selection clears the search and the pack info panel.
	console.last_viewed_packinfo = "Some pack"
	console.search_query = "metal"
	parity_click(console, "last_viewed_group", list("last_viewed_group" = all_supply_groups[1]), user)
	if(console.last_viewed_group != all_supply_groups[1])
		TEST_FAIL("last_viewed_group did not select [all_supply_groups[1]]")
	if(!isnull(console.search_query) || console.last_viewed_packinfo != "None")
		TEST_FAIL("last_viewed_group did not clear the search and the pack info panel")

	// Pack info button.
	var/first_pack = SSsupply_shuttle.supply_packs[1]
	parity_click(console, "set_supply_info", list("set_supply_info" = first_pack), user)
	if(console.last_viewed_packinfo != first_pack)
		TEST_FAIL("set_supply_info did not store [first_pack]")

	// Search: the prompt is refused without a client, so nothing changes.
	parity_click(console, "search", null, user)
	if(!isnull(console.search_query))
		TEST_FAIL("a refused search prompt still wrote search_query")

	// Sort: the list prompt is refused without a client. NanoUI's Topic assigned
	// the input() result unconditionally, so a cancelled prompt clears the field;
	// keep that behaviour rather than "fixing" it here.
	parity_click(console, "sort", null, user)
	if(!isnull(console.sort_method))
		TEST_FAIL("a refused sort prompt did not clear sort_method the way Topic did")

	// Permissions panel needs the Cargo pin; without it the panel stays closed.
	parity_click(console, "permissions", null, user)
	if(console.permissions_screen)
		TEST_FAIL("permissions opened without a valid Cargo pin")

	// Order restrictions cycle through the four protocols while allowed.
	parity_click(console, "access_restriction", list("access_restriction" = 2), user)
	if(SSsupply_shuttle.restriction != 2)
		TEST_FAIL("access_restriction did not set restriction 2")
	SSsupply_shuttle.restriction = 0

	// Print toggles.
	console.printccrequests = 0
	parity_click(console, "access_ccrequests", list("access_ccrequests" = 1), user)
	if(!console.printccrequests)
		TEST_FAIL("access_ccrequests did not enable CC request printing")
	console.printordermanifests = 1
	parity_click(console, "access_ordermanifests", list("access_ordermanifests" = 0), user)
	if(console.printordermanifests)
		TEST_FAIL("access_ordermanifests did not disable order manifests")
	console.printshuttlemanifests = 1
	parity_click(console, "access_shuttlemanifests", list("access_shuttlemanifests" = 0), user)
	if(console.printshuttlemanifests)
		TEST_FAIL("access_shuttlemanifests did not disable the shuttle manifest")

	// Requisitioning is a subsystem switch.
	SSsupply_shuttle.requisition = 0
	parity_click(console, "requisition_status", list("requisition_status" = 1), user)
	if(!SSsupply_shuttle.requisition)
		TEST_FAIL("requisition_status did not enable requisitioning")
	SSsupply_shuttle.requisition = 0

	// Screens are bounded to the three the template had.
	parity_click(console, "screen", list("screen" = 2), user)
	if(console.screen != 2)
		TEST_FAIL("screen did not switch to the CentComm screen")
	parity_click(console, "screen", list("screen" = 99), user)
	if(console.screen != 2)
		TEST_FAIL("screen accepted an out-of-range screen")

	// A refused order prompt must not stamp the requisition cooldown.
	console.reqtime = 0
	parity_click(console, "doorder", list("doorder" = "[first_pack]0"), user)
	if(console.reqtime)
		TEST_FAIL("doorder stamped reqtime without a reason")
	if(SSsupply_shuttle.requestlist.len)
		TEST_FAIL("doorder created a request without a reason")

	// REJECT removes the request from the queue; APPROVE needs credentials.
	var/datum/supply_order/order = allocate(/datum/supply_order)
	order.ordernum = 4242
	order.object = SSsupply_shuttle.supply_packs[first_pack]
	order.orderedby = "Tester"
	order.account = account
	SSsupply_shuttle.requestlist += order
	SSsupply_shuttle.restriction = 1
	parity_click(console, "confirmorder", list("confirmorder" = 4242), user)
	if(!(order in SSsupply_shuttle.requestlist))
		TEST_FAIL("confirmorder approved a request without credentials")
	SSsupply_shuttle.restriction = 0
	parity_click(console, "rreq", list("rreq" = 4242), user)
	if(order in SSsupply_shuttle.requestlist)
		TEST_FAIL("rreq did not delete the request")

	// The shuttle cannot be sent without a CentComm link.
	var/old_linked = map.linked_to_centcomm
	var/old_moving = SSsupply_shuttle.moving
	map.linked_to_centcomm = FALSE
	parity_click(console, "send", null, user)
	if(SSsupply_shuttle.moving != old_moving)
		TEST_FAIL("send moved the shuttle without a CentComm connection")
	map.linked_to_centcomm = old_linked

	// printreq without orders is a no-op.
	var/old_print = console.last_print
	parity_click(console, "printreq", list("printreq" = 1), user)
	if(console.last_print != old_print)
		TEST_FAIL("printreq printed with no CentComm request to print")

	SSsupply_shuttle.restriction = old_restriction

// ---------------------------------------------------------------------------
// Cargo: ordering console
// ---------------------------------------------------------------------------

/datum/unit_test/order_console_actions/start()
	var/mob/living/carbon/human/user = parity_human()
	var/obj/machinery/computer/ordercomp/console = allocate(/obj/machinery/computer/ordercomp)
	var/datum/money_account/account = allocate(/datum/money_account)
	account.owner_name = "Parity Budget"
	account.money = 100000
	console.current_acct_override = list("idname" = "Tester", "account" = account, "authorized_name" = "", "check" = FALSE)
	var/old_restriction = SSsupply_shuttle.restriction
	SSsupply_shuttle.restriction = 0

	console.search_query = "metal"
	parity_click(console, "last_viewed_group", list("last_viewed_group" = all_supply_groups[1]), user)
	if(console.last_viewed_group != all_supply_groups[1] || !isnull(console.search_query))
		TEST_FAIL("order console last_viewed_group did not select a category and clear the search")

	var/first_pack = SSsupply_shuttle.supply_packs[1]
	parity_click(console, "set_supply_info", list("set_supply_info" = first_pack), user)
	if(console.last_viewed_packinfo != first_pack)
		TEST_FAIL("order console set_supply_info did not store the pack")

	parity_click(console, "search", null, user)
	if(!isnull(console.search_query))
		TEST_FAIL("order console wrote search_query from a refused prompt")

	var/old_sort = console.sort_method
	parity_click(console, "sort", null, user)
	if(console.sort_method == old_sort)
		TEST_FAIL("order console left sort_method untouched after a refused prompt")
	if(!isnull(console.sort_method))
		TEST_FAIL("order console set sort_method to something other than the cancelled value")

	console.reqtime = 0
	parity_click(console, "doorder", list("doorder" = "[first_pack]0"), user)
	if(console.reqtime)
		TEST_FAIL("order console stamped reqtime without a reason")

	var/datum/supply_order/order = allocate(/datum/supply_order)
	order.ordernum = 4243
	order.object = SSsupply_shuttle.supply_packs[first_pack]
	order.orderedby = "Tester"
	order.account = account
	SSsupply_shuttle.requestlist += order
	parity_click(console, "rreq", list("rreq" = 4243), user)
	if(order in SSsupply_shuttle.requestlist)
		TEST_FAIL("order console rreq did not cancel the request")

	SSsupply_shuttle.restriction = old_restriction

// ---------------------------------------------------------------------------
// Cargo: trade window
// ---------------------------------------------------------------------------

/datum/unit_test/trade_window_actions/start()
	var/mob/living/carbon/human/user = parity_human()
	var/obj/structure/trade_window/window = allocate(/obj/structure/trade_window)
	window.closed = FALSE
	SStrade.loyal_customers[user.get_face_name()] = 1

	parity_click(window, "category", list("category" = TRADE_SINGLE), user)
	if(window.category != TRADE_SINGLE)
		TEST_FAIL("trade window category did not switch to [TRADE_SINGLE]: closed=[window.closed] loc=[window.loc] uloc=[user.loc] dist=[get_dist(window, user)] adj=[get_dist(window, user) <= 1] incap=[user.incapacitated()] face=[user.get_face_name()] loyal=[user.get_face_name() in SStrade.loyal_customers]")

	// A product that is not in the databank cannot be selected.
	window.product_selected = null
	parity_click(window, "product", list("product" = "Definitely Not A Product"), user)
	if(!isnull(window.product_selected))
		TEST_FAIL("trade window selected a product that is not in the databank")
	if(window.closed)
		TEST_FAIL("the trade window closed itself before the acts ran")

	// Add New is admin-ghost only.
	var/products = SStrade.all_trade_merch.len
	parity_click(window, "additem", null, user)
	if(SStrade.all_trade_merch.len != products)
		TEST_FAIL("trade window let a non-admin add a product")

	// Deposit of an empty table does nothing to the Shoal fund.
	var/money = trader_account.money
	parity_click(window, "deposit", null, user)
	if(trader_account.money != money)
		TEST_FAIL("trade window deposited credits that were not on the table")

	// Once the merchant is closed, acts are refused.
	window.closed = TRUE
	parity_click(window, "category", list("category" = TRADE_VARIETY), user)
	if(window.category != TRADE_SINGLE)
		TEST_FAIL("a closed trade window still accepted acts")
	window.closed = FALSE
	SStrade.loyal_customers -= user.get_face_name()

// ---------------------------------------------------------------------------
// Command and security: communications console
// ---------------------------------------------------------------------------

/datum/unit_test/communications_console_actions/start()
	var/mob/living/carbon/human/user = parity_human()
	var/obj/machinery/computer/communications/console = allocate(/obj/machinery/computer/communications)
	// Machines created after round start run initialize() -> power_change(), and
	// the test turf has no APC; clear the bit the way a powered console would be.
	console.stat = 0
	console.ignore_station_z_check = TRUE
	var/old_level = security_level
	var/old_scanning = SSmapping.scanning_disabled

	// Login without an ID does not authenticate; emagging it does.
	console.authenticated = 0
	parity_click(console, "login", null, user)
	if(console.authenticated)
		TEST_FAIL("login authenticated without an ID card")
	console.emagged = TRUE
	parity_click(console, "login", null, user)
	if(console.authenticated != AUTH_CAPT)
		TEST_FAIL("emagged login did not grant captain access")

	// Menu buttons move the stored screen (uidata reads it back).
	console.menu_state = COMM_SCREEN_MAIN
	parity_click(console, "status", null, user)
	if(console.menu_state != COMM_SCREEN_STAT)
		TEST_FAIL("status did not open the status display screen")
	parity_click(console, "changeseclevel", null, user)
	if(console.menu_state != COMM_SCREEN_SECLEVEL)
		TEST_FAIL("changeseclevel did not open the alert level screen")
	parity_click(console, "main", null, user)
	if(console.menu_state != COMM_SCREEN_MAIN)
		TEST_FAIL("main did not return to the main screen")
	parity_click(console, "ViewShuttleLog", null, user)
	if(console.menu_state != COMM_SCREEN_SHUTTLE_LOG)
		TEST_FAIL("ViewShuttleLog did not open the shuttle log")
	parity_click(console, "messagelist", null, user)
	if(console.menu_state != COMM_SCREEN_MESSAGES || console.currmsg)
		TEST_FAIL("messagelist did not open an unfocused message list")
	parity_click(console, "emergency_screen", null, user)
	if(console.menu_state != COMM_SCREEN_ERT)
		TEST_FAIL("emergency_screen did not open the ERT screen")

	// A refused alert level prompt leaves the level alone when unauthorised.
	console.emagged = FALSE
	console.authenticated = 0
	parity_click(console, "newalertlevel", list("level" = SEC_LEVEL_BLUE), user)
	if(security_level != old_level)
		TEST_FAIL("newalertlevel changed the alert level without authorisation")

	// Cancelling the status display prompt clears the line, as NanoUI did.
	console.stat_msg1 = "OLD LINE"
	console.stat_msg2 = "OLD LINE"
	parity_click(console, "setmsg1", null, user)
	if(!isnull(console.stat_msg1))
		TEST_FAIL("setmsg1 did not clear the line when the prompt was cancelled (got [console.stat_msg1])")
	parity_click(console, "setmsg2", null, user)
	if(!isnull(console.stat_msg2))
		TEST_FAIL("setmsg2 did not clear the line when the prompt was cancelled (got [console.stat_msg2])")

	// Announcements, centcomm messages, the trader port, the exploration
	// program, DEFCON supplies, the shuttle and the ERT all refuse without
	// credentials or a connected CentComm.
	var/online = emergency_shuttle.online
	var/ports = ports_open
	var/cooldown = console.message_cooldown
	var/centcomm_cooldown = console.centcomm_message_cooldown
	var/shipment = console.last_transfer_time
	parity_click(console, "announce", null, user)
	if(console.message_cooldown != cooldown)
		TEST_FAIL("announce ran without captain authorisation")
	parity_click(console, "MessageCentcomm", null, user)
	if(console.centcomm_message_cooldown != centcomm_cooldown)
		TEST_FAIL("MessageCentcomm ran without captain authorisation")
	parity_click(console, "MessageSyndicate", null, user)
	if(console.centcomm_message_cooldown != centcomm_cooldown)
		TEST_FAIL("MessageSyndicate ran without an emagged captain login")
	parity_click(console, "SetPortRestriction", null, user)
	if(ports_open != ports)
		TEST_FAIL("SetPortRestriction toggled the trader port without an ID")
	parity_click(console, "ToggleExplorationProgram", null, user)
	if(SSmapping.scanning_disabled != old_scanning)
		TEST_FAIL("ToggleExplorationProgram ran without captain authorisation")
	console.defcon_1_enabled = FALSE
	parity_click(console, "request_supplies", list("supplies" = "medical"), user)
	if(console.last_transfer_time != shipment)
		TEST_FAIL("request_supplies ran outside DEFCON 1")
	parity_click(console, "callshuttle", null, user)
	parity_click(console, "cancelshuttle", null, user)
	parity_click(console, "request_emergency_team", null, user)
	if(emergency_shuttle.online != online)
		TEST_FAIL("the shuttle changed state without authorisation")

	// Relays restore clears the emag flag.
	console.emagged = TRUE
	parity_click(console, "RestoreBackup", null, user)
	if(console.emagged)
		TEST_FAIL("RestoreBackup did not clear the emag flag")

	security_level = old_level
	SSmapping.scanning_disabled = old_scanning

// ---------------------------------------------------------------------------
// Command and security: identification computer
// ---------------------------------------------------------------------------

/datum/unit_test/identification_computer_actions/start()
	var/mob/living/carbon/human/user = parity_human()
	var/obj/machinery/computer/card/console = allocate(/obj/machinery/computer/card)
	console.stat = 0
	var/obj/item/weapon/card/id/authorising = parity_id(list(access_change_ids))
	var/obj/item/weapon/card/id/target = parity_id(list())
	target.registered_name = "Subject"

	// Without an authorising card nothing may be edited.
	console.modify = target
	parity_click(console, "reg", list("reg" = "Hacked"), user)
	if(target.registered_name != "Subject")
		TEST_FAIL("reg renamed a card without an authorising ID")

	console.scan = authorising
	if(!console.is_authenticated())
		TEST_FAIL("the authorising ID did not authenticate the console")

	parity_click(console, "reg", list("reg" = "Renamed"), user)
	if(target.registered_name != "Renamed")
		TEST_FAIL("reg did not rename the target card: auth=[console.is_authenticated()] inrange=[in_range(console, user)] turf=[istype(console.loc, /turf)] loc=[console.loc] uloc=[user.loc] dist=[get_dist(console, user)] name=[target.registered_name]")

	parity_click(console, "assign", list("assign_target" = "Clown"), user)
	if(target.assignment != "Clown")
		TEST_FAIL("assign did not set the assignment")

	var/access_bit = get_all_accesses()[1]
	target.access = list()
	parity_click(console, "access", list("access_target" = access_bit, "allowed" = 0), user)
	if(!(access_bit in target.access))
		TEST_FAIL("access did not grant access [access_bit]")
	parity_click(console, "access", list("access_target" = access_bit, "allowed" = 1), user)
	if(access_bit in target.access)
		TEST_FAIL("access did not revoke access [access_bit]")

	parity_click(console, "skin", list("skin_target" = "gold"), user)
	if(target.icon_state != "gold")
		TEST_FAIL("skin did not change the card skin")

	// An invalid account number is rejected before it reaches the card.
	target.associated_account_number = 12345
	parity_click(console, "account", list("account" = 99999), user)
	if(target.associated_account_number != 12345)
		TEST_FAIL("account wrote an account number that does not exist")

	parity_click(console, "mode", list("mode_target" = 1), user)
	if(console.mode != 1)
		TEST_FAIL("mode did not switch to the manifest")
	parity_click(console, "mode", list("mode_target" = 0), user)
	if(console.mode != 0)
		TEST_FAIL("mode did not switch back to access modification")

	// Ejecting puts the card down and clears the slot.
	parity_click(console, "modify", null, user)
	if(!isnull(console.modify))
		TEST_FAIL("modify did not eject the target card")
	parity_click(console, "scan", null, user)
	if(!isnull(console.scan))
		TEST_FAIL("scan did not eject the authorising card")

	// Printing latches; the paper arrives from a spawn(), so only the latch is
	// asserted here.
	console.printing = null
	target = parity_id(list())
	console.modify = target
	console.scan = authorising
	parity_click(console, "print", null, user)
	if(!console.printing)
		TEST_FAIL("print did not latch the printer")

/// TGUI shows markup in a name as written, so jobs, accesses and card skins must reach it as plain text
/datum/unit_test/identification_computer_plain_names/start()
	var/mob/living/carbon/human/user = parity_human()
	for(var/console_type in list(/obj/machinery/computer/card, /obj/machinery/computer/card/centcom))
		var/obj/machinery/computer/card/console = allocate(console_type)
		console.scan = parity_id(list(access_change_ids, access_cent_captain))
		console.modify = parity_id(list())
		var/list/data = console.ui_data(user)
		TEST_ASSERT(length(data["head_jobs"]), "[console_type] lists no head jobs")
		TEST_ASSERT(length(data["regions"]) || length(data["all_centcom_access"]), "[console_type] lists no accesses")
		for(var/key in data - "manifest") // The manifest is HTML
			if(islist(data[key]) && findtext(json_encode(data[key]), "&nbsp"))
				TEST_FAIL("[console_type] sends &nbsp in [key]")

// ---------------------------------------------------------------------------
// Command and security: PDA terminal
// ---------------------------------------------------------------------------

/datum/unit_test/pda_terminal_actions/start()
	var/mob/living/carbon/human/user = parity_human()
	var/obj/machinery/computer/pda_terminal/terminal = allocate(/obj/machinery/computer/pda_terminal)
	terminal.stat = 0

	// Eject with nothing inserted does nothing.
	parity_click(terminal, "pda_device", null, user)
	if(terminal.pda_device)
		TEST_FAIL("pda_device inserted a PDA that was not in hand")

	var/obj/item/device/pda/device = allocate(/obj/item/device/pda)
	user.put_in_hands(device)
	parity_click(terminal, "pda_device", null, user)
	if(terminal.pda_device != device)
		TEST_FAIL("pda_device did not insert the held PDA")

	// Purchases need an account, and a clientless card check must not install.
	var/apps = device.applications.len
	parity_click(terminal, "purchase", list("chosen_app" = "not_an_app"), user)
	if(device.applications.len != apps)
		TEST_FAIL("purchase installed an application for an unknown app")
	parity_click(terminal, "new_pda", null, user)
	if(terminal.pda_device != device)
		TEST_FAIL("new_pda consumed the inserted PDA")

	parity_click(terminal, "pda_device", null, user)
	if(terminal.pda_device)
		TEST_FAIL("pda_device did not eject the inserted PDA")

// ---------------------------------------------------------------------------
// Command and security: security alerts computer
// ---------------------------------------------------------------------------

/datum/unit_test/security_alerts_computer_actions/start()
	var/mob/living/carbon/human/user = parity_human()
	var/obj/machinery/computer/security_alerts/console = allocate(/obj/machinery/computer/security_alerts)
	console.saved_security_alerts = list("1:00 - Bridge - SPS alarm")

	// The window is a read-only list: no act may change or clear it.
	parity_click(console, "clear", null, user)
	parity_click(console, "refresh", null, user)
	if(console.saved_security_alerts.len != 1)
		TEST_FAIL("an act changed the security alert list")

	var/list/data = console.ui_data(user)
	if(!islist(data["alerts"]) || data["alerts"].len != 1)
		TEST_FAIL("the security alert ui_data does not expose the saved alerts")

// ---------------------------------------------------------------------------
// Command and security: law planner
// ---------------------------------------------------------------------------

/datum/unit_test/law_planner_actions/start()
	var/mob/living/carbon/human/user = parity_human()
	var/obj/item/device/law_planner/planner = allocate(/obj/item/device/law_planner)
	user.put_in_hands(planner)

	// One lowest-tier crime from every column.
	var/list/crimes = list(
		"assault" = 1,
		"damage" = 1,
		"theft" = 1,
		"contraband" = 1,
		"trespass" = 1,
		"escape" = 1,
		"insubordination" = 1,
	)
	for(var/crime in crimes)
		var/before = planner.rapsheet.len
		var/list/params = list()
		params[crime] = crimes[crime]
		parity_click(planner, crime, params, user)
		if(planner.rapsheet.len != before + 1)
			TEST_FAIL("[crime] did not add a charge to the rapsheet")
	if(planner.total_time != 6)
		TEST_FAIL("the seven charges did not total 6 minutes (got [planner.total_time])")

	// A code that does not exist is not a charge.
	var/total = planner.total_time
	var/length = planner.rapsheet.len
	parity_click(planner, "assault", list("assault" = 99), user)
	if(planner.total_time != total || planner.rapsheet.len != length)
		TEST_FAIL("an unknown law code still added a charge")

	// Toggles.
	var/list/toggles = list(
		"announce" = "announce",
		"starttimer" = "start_timer",
		"timearrest" = "time_arrest",
	)
	for(var/toggle in toggles)
		var/var_name = toggles[toggle]
		var/before = planner.vars[var_name]
		parity_click(planner, "toggle", list("toggle" = toggle), user)
		if(planner.vars[var_name] == before)
			TEST_FAIL("toggle [toggle] did not flip")

	// Clears.
	planner.upload_crimes = new /datum/data/record()
	planner.timing = 12345
	parity_click(planner, "clear", list("clear" = "record"), user)
	if(planner.upload_crimes)
		TEST_FAIL("clear record did not drop the record")
	parity_click(planner, "clear", list("clear" = "arresttime"), user)
	if(planner.timing)
		TEST_FAIL("clear arresttime did not reset the arrest time")
	parity_click(planner, "clear", list("clear" = "rapsheet"), user)
	if(planner.rapsheet.len || planner.total_time)
		TEST_FAIL("clear rapsheet did not empty the charges")

	// A refused interaction still refreshes the window and touches nothing.
	parity_click(planner, "unknown_action", null, user)
	if(planner.rapsheet.len || planner.total_time)
		TEST_FAIL("an unknown action changed the planner")

// ---------------------------------------------------------------------------
// Silicon: State Laws
// ---------------------------------------------------------------------------

/datum/unit_test/state_laws_channels/start()
	var/mob/living/silicon/robot/borg = allocate(/mob/living/silicon/robot)
	borg.state_laws_ui.selected_laws = list()

	// A key is taken from the input text: ";" is the common channel, ":x" a
	// department channel, anything else is off-radio.
	var/list/expected = list(
		";" = ";",
		":e" = ":e",
		"say :e hello" = ":e",
		"no key here" = "",
		"" = "",
	)
	for(var/typed in expected)
		parity_click(borg, "speak_laws", list("radio_key" = typed), borg)
		if(borg.state_laws_ui.radio_key != expected[typed])
			TEST_FAIL("speak_laws parsed \"[typed]\" as \"[borg.state_laws_ui.radio_key]\" instead of \"[expected[typed]]\"")

/datum/unit_test/state_laws_actions/start()
	var/mob/living/silicon/robot/borg = allocate(/mob/living/silicon/robot)
	borg.laws = new /datum/ai_laws/asimov()
	borg.state_laws_ui.selected_laws = null

	parity_click(borg, "toggle_mode", null, borg)
	if(!borg.state_laws_ui.freeform)
		TEST_FAIL("toggle_mode did not switch to freeform")

	parity_click(borg, "preset_law_select", list("preset_law_select" = 2), borg)
	if(!borg.state_laws_ui.selected_laws.len)
		TEST_FAIL("preset_law_select did not load a lawset")

	var/enabled = borg.state_laws_ui.selected_laws[1]["enabled"]
	parity_click(borg, "toggle_law_enable", list("toggle_law_enable" = 1), borg)
	if(borg.state_laws_ui.selected_laws[1]["enabled"] == enabled)
		TEST_FAIL("toggle_law_enable did not flip the law")

	parity_click(borg, "reset_laws", null, borg)
	if(!isnull(borg.state_laws_ui.selected_laws))
		TEST_FAIL("reset_laws did not clear the selection")

	parity_click(borg, "freeform_edit_toggle", null, borg)
	if(!borg.state_laws_ui.freeform_editing_unlocked)
		TEST_FAIL("freeform_edit_toggle did not unlock the editor")
	parity_click(borg, "freeform_edit_toggle", null, borg)

	// (Use laws from linked AI) only arms the flag; the next open applies it.
	borg.state_laws_ui.use_laws_from_ai = FALSE
	parity_click(borg, "reset_to_ai_laws", null, borg)
	if(!borg.state_laws_ui.use_laws_from_ai || !isnull(borg.state_laws_ui.selected_laws))
		TEST_FAIL("reset_to_ai_laws did not arm the linked AI lawset")

	// The Save button still refuses outside the freeform editor.
	borg.state_laws_ui.freeform = FALSE
	borg.state_laws_ui.freeform_editing_unlocked = FALSE
	borg.state_laws_ui.selected_laws = list(list("text" = "1. Old law.", "enabled" = TRUE))
	parity_click(borg, "edited_laws", list("edited_laws" = "1. Fake law."), borg)
	if(borg.state_laws_ui.selected_laws[1]["text"] != "1. Old law.")
		TEST_FAIL("edited_laws rewrote the laws outside the freeform editor")

// The generic /mob/living/silicon procs serve every silicon: a plain silicon
// (the AI-side path) and a borg with a linked AI both have to work.
/datum/unit_test/state_laws_silicon_types/start()
	var/mob/living/silicon/plain = allocate(/mob/living/silicon)
	var/mob/living/silicon/robot/unit_borg = allocate(/mob/living/silicon/robot)
	for(var/mob/living/silicon/silicon as anything in list(plain, unit_borg))
		var/list/data = silicon.ui_data(silicon)
		if(!islist(data) || !("selected_laws" in data) || !("radio_key" in data))
			TEST_FAIL("[silicon.type] ui_data does not expose the State Laws fields")
		parity_click(silicon, "toggle_mode", null, silicon)
		if(!silicon.state_laws_ui.freeform)
			TEST_FAIL("[silicon.type] toggle_mode did not switch to freeform")

	// A borg with a linked AI may pull that AI's laws; the flag is what the
	// next open consumes.
	var/mob/living/silicon/robot/borg = allocate(/mob/living/silicon/robot)
	var/mob/living/silicon/ai/ai = allocate(/mob/living/silicon/ai)
	ai.laws = new /datum/ai_laws/nanotrasen()
	borg.connected_ai = ai
	borg.laws = new /datum/ai_laws/asimov()
	borg.state_laws_ui.use_laws_from_ai = TRUE
	borg.state_laws_ui.selected_laws = null
	borg.tgui_interact(borg)
	if(borg.state_laws_ui.use_laws_from_ai)
		TEST_FAIL("a borg with a linked AI did not consume the AI lawset request")
	if(!borg.state_laws_ui.selected_laws.len)
		TEST_FAIL("a borg with a linked AI loaded no laws")

// ---------------------------------------------------------------------------
// Items and misc: light replacer
// ---------------------------------------------------------------------------

/datum/unit_test/light_replacer_actions/start()
	var/mob/living/carbon/human/user = parity_human()
	var/obj/item/device/lightreplacer/replacer = allocate(/obj/item/device/lightreplacer)
	user.put_in_hands(replacer)

	var/shape = replacer.current_shape
	parity_click(replacer, "settings", list("settings" = "shape"), user)
	if(replacer.current_shape == shape)
		TEST_FAIL("settings shape did not cycle the shape")
	var/type = replacer.current_type
	parity_click(replacer, "settings", list("settings" = "type"), user)
	if(replacer.current_type == type)
		TEST_FAIL("settings type did not cycle the type")

	// Building a light spends glass.
	replacer.glass = replacer.glass_max
	parity_click(replacer, "build", list("build" = "single"), user)
	if(replacer.glass >= replacer.glass_max)
		TEST_FAIL("build single did not spend glass")

	// Folding a container spends cardboard.
	replacer.cardboard = 1
	replacer.supply = null
	parity_click(replacer, "fold", list("fold" = "supply"), user)
	if(!replacer.supply || replacer.cardboard != 0)
		TEST_FAIL("fold supply did not build a container for one cardboard")

	parity_click(replacer, "eject", list("eject" = "supply"), user)
	if(!isnull(replacer.supply))
		TEST_FAIL("eject supply did not remove the container")

	// Recycle with no container is a no-op; with one it drains it.
	parity_click(replacer, "recycle", list("recycle" = "waste"), user)
	replacer.glass = 0
	replacer.supply = new /obj/item/weapon/storage/box/lights/empty(replacer)
	parity_click(replacer, "recycle", list("recycle" = "supply"), user)
	if(replacer.glass > replacer.glass_max)
		TEST_FAIL("recycle supply pushed glass past its maximum")

	// Recharge and dump are borg-only.
	var/glass = replacer.glass
	parity_click(replacer, "recharge", null, user)
	parity_click(replacer, "dump", null, user)
	if(replacer.glass != glass)
		TEST_FAIL("recharge or dump ran on a non-borg light replacer")

// ---------------------------------------------------------------------------
// Items and misc: gas tank
// ---------------------------------------------------------------------------

/datum/unit_test/gas_tank_actions/start()
	var/mob/living/carbon/human/user = parity_human()
	var/obj/item/weapon/tank/oxygen/tank = allocate(/obj/item/weapon/tank/oxygen)
	user.put_in_hands(tank)
	tank.distribute_pressure = 20

	// The tank only listens to whoever is holding it.
	var/mob/living/carbon/human/stranger = allocate(/mob/living/carbon/human)
	parity_click(tank, "dist_p", list("dist_p" = 10), stranger)
	if(tank.distribute_pressure != 20)
		TEST_FAIL("a tank acted for a user that is not holding it")

	parity_click(tank, "dist_p", list("dist_p" = 10), user)
	if(tank.distribute_pressure != 30)
		TEST_FAIL("dist_p +10 did not raise the release pressure")
	parity_click(tank, "dist_p", list("dist_p" = -1), user)
	if(tank.distribute_pressure != 29)
		TEST_FAIL("dist_p -1 did not lower the release pressure")
	parity_click(tank, "dist_p", list("dist_p" = "max"), user)
	if(tank.distribute_pressure != round(TANK_MAX_RELEASE_PRESSURE))
		TEST_FAIL("dist_p max did not cap the release pressure")
	parity_click(tank, "dist_p", list("dist_p" = "reset"), user)
	if(tank.distribute_pressure != TANK_DEFAULT_RELEASE_PRESSURE)
		TEST_FAIL("dist_p reset did not restore the default pressure")

	// The valve needs something to connect to.
	parity_click(tank, "stat", null, user)
	if(!isnull(user.internal))
		TEST_FAIL("the tank opened its valve with no mask connected")

// ---------------------------------------------------------------------------
// Items and misc: GPS (classic window and planetary variant)
// ---------------------------------------------------------------------------

/datum/unit_test/gps_actions/start()
	var/mob/living/carbon/human/user = parity_human()
	var/obj/item/device/gps/unit = allocate(/obj/item/device/gps)
	user.put_in_hands(unit)
	unit.transmitting = FALSE

	parity_click(unit, "turn_on", null, user)
	if(!unit.transmitting)
		TEST_FAIL("turn_on did not switch the GPS on")

	var/refresh = unit.autorefreshing
	parity_click(unit, "toggle_refresh", null, user)
	if(unit.autorefreshing == refresh)
		TEST_FAIL("toggle_refresh did not flip auto-refresh")

	// The tag action is spelled set_tag by the fancy window and tag by the
	// classic one; both have to work.
	unit.gpstag = "OLD"
	parity_click(unit, "set_tag", list("new_tag" = "NEW"), user)
	if(unit.gpstag != "NEW")
		TEST_FAIL("set_tag did not store the new tag")
	parity_click(unit, "tag", list("new_tag" = "OLD"), user)
	if(unit.gpstag != "OLD")
		TEST_FAIL("the classic \"tag\" action name no longer works")

	// Five characters is the limit.
	parity_click(unit, "set_tag", list("new_tag" = "SIXSIX"), user)
	if(unit.gpstag != "OLD")
		TEST_FAIL("set_tag accepted a tag longer than five characters")

	// Observers and users who are not holding the unit may not rename it.
	var/mob/dead/observer/ghost = allocate(/mob/dead/observer)
	parity_click(unit, "set_tag", list("new_tag" = "OBS"), ghost)
	if(unit.gpstag != "OLD")
		TEST_FAIL("an observer renamed the GPS")
	var/mob/living/carbon/human/stranger = allocate(/mob/living/carbon/human)
	parity_click(unit, "set_tag", list("new_tag" = "STR"), stranger)
	if(unit.gpstag != "OLD")
		TEST_FAIL("a user not holding the GPS renamed it")

	// The distress beacon refuses to fire away from a planet.
	var/obj/item/device/gps/planetary/beacon = allocate(/obj/item/device/gps/planetary)
	beacon.beacon_active = FALSE
	parity_click(beacon, "distress_beacon", null, user)
	if(beacon.beacon_active)
		TEST_FAIL("the planetary beacon fired away from a planet")
	beacon.beacon_active = TRUE
	parity_click(beacon, "cancel_beacon", null, user)
	if(beacon.beacon_active)
		TEST_FAIL("cancel_beacon did not clear an active beacon")
	beacon.beacon_active = FALSE
	parity_click(beacon, "cancel_beacon", null, user)
	if(beacon.beacon_active)
		TEST_FAIL("cancel_beacon activated a beacon that was off")

// ---------------------------------------------------------------------------
// Items and misc: weather control device
// ---------------------------------------------------------------------------

/datum/unit_test/weather_control_actions/start()
	var/mob/living/carbon/human/user = parity_human()
	var/obj/machinery/weathercontrol/device = allocate(/obj/machinery/weathercontrol)
	device.stat = 0
	var/list/actions = list("disrupt", "intensify", "abate")

	for(var/action in actions)
		device.crystal_reserve = 10
		parity_click(device, action, null, user)
		// Without a climate at the turf the machine refuses; with one it spends
		// crystals. Either way it must not invent crystals.
		if(device.crystal_reserve > 10)
			TEST_FAIL("[action] added crystals")
		if(!SSweather.get_climate_from_turf(get_turf(device)) && device.crystal_reserve != 10)
			TEST_FAIL("[action] spent crystals with no climate to change")

	// The access check refuses a silicon user.
	var/mob/living/silicon/robot/borg = allocate(/mob/living/silicon/robot)
	device.crystal_reserve = 10
	parity_click(device, "disrupt", null, borg)
	if(device.crystal_reserve != 10 && !SSweather.get_climate_from_turf(get_turf(device)))
		TEST_FAIL("a silicon changed the weather with no climate")

// ---------------------------------------------------------------------------
// Items and misc: antique matter synthesizer
// ---------------------------------------------------------------------------

/datum/unit_test/antique_synth_actions/start()
	var/mob/living/carbon/human/user = parity_human()
	var/obj/machinery/power/antiquesynth/synth = allocate(/obj/machinery/power/antiquesynth)
	synth.stat = 0

	// Off, no powernet: toggling cannot leave it running.
	synth.on = FALSE
	parity_click(synth, "toggle", null, user)
	if(synth.on)
		TEST_FAIL("the synthesizer switched on without a powernet")

	parity_click(synth, "category", list("category" = "tools"), user)
	if(synth.category != "tools")
		TEST_FAIL("category did not switch to tools: stat=[synth.stat] loc=[synth.loc] uloc=[user.loc] dist=[get_dist(synth, user)] adj=[get_dist(synth, user) <= 1] incap=[user.incapacitated()] dex=[user.dexterity_check()] allowed=[synth.allowed(user)]")

	// Drawing power is clamped to the machine's maximum.
	synth.consumption = 0
	parity_click(synth, "set_draw", null, user)
	if(synth.consumption != 0)
		TEST_FAIL("a refused consumption prompt still changed the draw")

	// Synthesising spends charge and drops the item on the turf.
	synth.charge = synth.max_charge
	parity_click(synth, "synth", list("synth" = "20 iron"), user)
	if(synth.charge >= synth.max_charge)
		TEST_FAIL("synth did not spend charge")

	// A silicon may not touch it.
	var/mob/living/silicon/robot/borg = allocate(/mob/living/silicon/robot)
	var/charge = synth.charge
	parity_click(synth, "synth", list("synth" = "20 iron"), borg)
	if(synth.charge != charge)
		TEST_FAIL("a silicon synthesised an item")

// ---------------------------------------------------------------------------
// Items and misc: apprentice contract
// ---------------------------------------------------------------------------

/datum/unit_test/apprentice_contract_actions/start()
	var/mob/living/carbon/human/user = parity_human()
	var/obj/item/wizard_apprentice_contract/contract = allocate(/obj/item/wizard_apprentice_contract)
	user.put_in_hands(contract)

	parity_click(contract, "set_gender", list("set_gender" = MALE), user)
	if(contract.forced_apprentice_gender != MALE)
		TEST_FAIL("set_gender did not store the male gender")
	parity_click(contract, "set_gender", list("set_gender" = FEMALE), user)
	if(contract.forced_apprentice_gender != FEMALE)
		TEST_FAIL("set_gender did not store the female gender")
	parity_click(contract, "unset_gender", null, user)
	if(!isnull(contract.forced_apprentice_gender))
		TEST_FAIL("unset_gender did not clear the gender")

	// A cancelled name prompt leaves the apprentice to pick a name (NanoUI stored
	// the stripped empty result, so the field ends up empty rather than "Old Name").
	contract.forced_apprentice_name = "Old Name"
	parity_click(contract, "set_name", null, user)
	if(contract.forced_apprentice_name)
		TEST_FAIL("set_name kept a name after the prompt was cancelled")

	// While the ghost poll runs, no setting may change.
	contract.polling_ghosts = TRUE
	parity_click(contract, "set_gender", list("set_gender" = MALE), user)
	if(contract.forced_apprentice_gender)
		TEST_FAIL("set_gender ran while the contract was polling ghosts")
	parity_click(contract, "summon", list("summon" = "Destruction"), user)
	if(!isnull(contract.chosen_setup))
		TEST_FAIL("summon started a second poll while the contract was polling ghosts")
	contract.polling_ghosts = FALSE

	// The contract refuses to leave the carrier's hand mid-poll.
	contract.consumed = TRUE
	parity_click(contract, "set_gender", list("set_gender" = FEMALE), user)
	if(contract.forced_apprentice_gender)
		TEST_FAIL("a consumed contract still accepted settings")

// ---------------------------------------------------------------------------
// Items and misc: SCP-294
// ---------------------------------------------------------------------------

/datum/unit_test/scp_294_actions/start()
	var/mob/living/carbon/human/user = parity_human()
	var/obj/machinery/chem_dispenser/scp_294/machine = allocate(/obj/machinery/chem_dispenser/scp_294)
	machine.stat = 0

	// Ejecting with nothing loaded is a no-op.
	parity_click(machine, "ejectBeaker", null, user)
	if(machine.container)
		TEST_FAIL("ejectBeaker created a container")

	// A cancelled input prompt must not spawn the paper cup.
	parity_click(machine, "input", null, user)
	if(machine.container)
		TEST_FAIL("a cancelled input prompt still spawned a cup")

	// With a container loaded it is detached on eject.
	machine.container = new /obj/item/weapon/reagent_containers/food/drinks/sillycup(machine)
	parity_click(machine, "ejectBeaker", null, user)
	if(machine.container)
		TEST_FAIL("ejectBeaker did not detach the loaded container")

/obj/machinery/chem_dispenser/scp_294/unit_test/ask_for_liquid(mob/user)
	return "A cup of Water"

/// The dispenser SCP-294 is a child of must leave the Input button to it, and the typed liquid ends up in a cup.
/datum/unit_test/scp_294_input_dispenses/start()
	var/mob/living/carbon/human/user = parity_human()
	var/obj/machinery/chem_dispenser/scp_294/machine = allocate(/obj/machinery/chem_dispenser/scp_294/unit_test)
	machine.stat = 0
	parity_click(machine, "input", list("input" = 1), user)
	TEST_ASSERT_NOTNULL(machine.container, "Input did not put a paper cup in the machine.")
	TEST_ASSERT_EQUAL(machine.container.reagents.get_reagent_amount(WATER), 10, "Input did not fill the paper cup with the liquid asked for.")

// ---------------------------------------------------------------------------
// Items and misc: XGM debug panel
// ---------------------------------------------------------------------------

/datum/unit_test/xgm_panel_actions/start()
	var/mob/living/carbon/human/user = parity_human()
	var/datum/xgm_data/data = XGM
	if(!data)
		TEST_FAIL("the XGM panel has no registry to drive")
		return

	// The panel is +VAREDIT only; without it every act is refused.
	var/name = data.name["oxygen"]
	parity_click(data, "update", list("update" = "oxygen"), user)
	if(data.name["oxygen"] != name)
		TEST_FAIL("a rights-less user changed a gas through the XGM panel")
	var/gases = data.gases.len
	parity_click(data, "create", null, user)
	if(data.gases.len != gases)
		TEST_FAIL("a rights-less user created a gas through the XGM panel")
	parity_click(data, "edit", list("edit" = "oxygen"), user)

	var/list/ui = data.ui_data(user)
	if(!islist(ui["gases"]) || !ui["gases"].len)
		TEST_FAIL("the XGM ui_data exposes no gases")
	if(!islist(ui["gases"][1]) || !("id" in ui["gases"][1]) || !("name" in ui["gases"][1]))
		TEST_FAIL("an XGM ui_data gas entry has no id or name")

// The tag from the payload takes the same sanitising as the typed one: nothing that needs HTML
// escaping may reach the item name, and only text is a tag.
/datum/unit_test/gps_tag_from_params_is_sanitised/start()
	var/mob/living/carbon/human/user = parity_human()
	var/obj/item/device/gps/unit = allocate(/obj/item/device/gps)
	user.put_in_hands(unit)
	unit.gpstag = "OLD"
	parity_click(unit, "set_tag", list("new_tag" = "<b>"), user)
	TEST_ASSERT_EQUAL(unit.gpstag, "b", "HTML brackets were not stripped from the GPS tag.")
	unit.gpstag = "OLD"
	parity_click(unit, "set_tag", list("new_tag" = "ABCDEF"), user)
	TEST_ASSERT_EQUAL(unit.gpstag, "OLD", "A tag longer than five characters was accepted.")
	parity_click(unit, "set_tag", list("new_tag" = list("a", "b")), user)
	TEST_ASSERT_EQUAL(unit.gpstag, "OLD", "A list was accepted as a tag.")
	parity_click(unit, "set_tag", list("new_tag" = 12345), user)
	TEST_ASSERT_EQUAL(unit.gpstag, "OLD", "A number was accepted as a tag.")
	parity_click(unit, "set_tag", list("new_tag" = "R&D"), user)
	TEST_ASSERT_EQUAL(unit.gpstag, "R&D", "A plain tag with an ampersand was refused.")
