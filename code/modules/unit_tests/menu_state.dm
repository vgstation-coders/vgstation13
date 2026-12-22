// A menu's links do what it shows at the time: nothing that takes a login, a card or a hacked machine works without it.

/datum/unit_test/menu_state
	abstract_type = /datum/unit_test/menu_state
	var/mob/living/carbon/human/user

/datum/unit_test/menu_state/proc/press(datum/target, list/href_list)
	if(!user)
		user = allocate(/mob/living/carbon/human)
	usr = user
	target.Topic("", href_list)
	usr = null

/datum/unit_test/menu_state/security_records/start()
	var/obj/machinery/computer/secure_data/console = allocate(/obj/machinery/computer/secure_data)
	console.screen = 1
	press(console, list("choice" = "Record Maintenance"))
	TEST_ASSERT_EQUAL(console.screen, 1, "The console was used without logging in")
	var/datum/data/record/record = allocate(/datum/data/record)
	record.fields = list("rank" = "Clown", "real_rank" = "Clown")
	data_core.general += record
	console.active1 = record
	console.authenticated = "Test"
	console.rank = "Security Officer"
	press(console, list("choice" = "Change Rank", "rank" = "Captain"))
	console.rank = "Captain"
	var/rank_before = record.fields["rank"]
	press(console, list("choice" = "Change Rank", "rank" = "Mime"))
	data_core.general -= record
	TEST_ASSERT_EQUAL(rank_before, "Clown", "A security officer changed a rank")
	TEST_ASSERT_EQUAL(record.fields["rank"], "Mime", "The captain could not change a rank")
	press(console, list("choice" = "Record Maintenance"))
	TEST_ASSERT_EQUAL(console.screen, 2, "The console could not be used after logging in")

/datum/unit_test/menu_state/announcement/start()
	var/obj/machinery/requests_console/console = allocate(/obj/machinery/requests_console)
	console.announcementConsole = TRUE
	console.message = "Test"
	press(console, list("sendAnnouncement" = "1"))
	TEST_ASSERT_EQUAL(console.message, "Test", "An announcement was sent without swiping a card")
	console.announceAuth = TRUE
	press(console, list("sendAnnouncement" = "1"))
	TEST_ASSERT_EQUAL(console.message, "", "An announcement could not be sent after swiping a card")

/datum/unit_test/menu_state/message_monitor/start()
	var/obj/machinery/computer/message_monitor/console = allocate(/obj/machinery/computer/message_monitor)
	console.linkedServer = allocate(/obj/machinery/message_server)
	console.customsender = "Test"
	press(console, list("select" = "Reset"))
	TEST_ASSERT_EQUAL(console.customsender, "Test", "A message was changed without the key")
	console.auth = TRUE
	press(console, list("select" = "Reset"))
	TEST_ASSERT(console.customsender != "Test", "A message could not be changed with the key")

/datum/unit_test/menu_state/vending/start()
	user = allocate(/mob/living/carbon/human)
	var/obj/machinery/vending/cigarette/vendor = allocate(/obj/machinery/vending/cigarette)
	vendor.extended_inventory = FALSE
	var/datum/data/vending_product/contraband = vendor.hidden_records[1]
	TEST_ASSERT_EQUAL(vendor.request_vend(contraband, user), VEND_RESULT_NONE, "Asking for contraband before hacking the machine")
	vendor.extended_inventory = TRUE
	TEST_ASSERT(vendor.request_vend(contraband, user) != VEND_RESULT_NONE, "The machine did not sell contraband after hacking it")

/datum/unit_test/menu_state/supply_packs/start()
	var/obj/machinery/computer/supplycomp/supply = allocate(/obj/machinery/computer/supplycomp)
	var/obj/machinery/computer/ordercomp/order = allocate(/obj/machinery/computer/ordercomp)
	var/datum/supply_packs/pack = allocate(/datum/supply_packs/brewerybeercontraband)
	pack.contraband = FALSE
	TEST_ASSERT(supply.offers_pack(pack) && order.offers_pack(pack), "The consoles do not offer an ordinary crate")
	pack.contraband = TRUE
	TEST_ASSERT(!supply.offers_pack(pack) && !order.offers_pack(pack), "The consoles offer contraband")
	supply.can_order_contraband = TRUE
	TEST_ASSERT(supply.offers_pack(pack), "The supply console does not offer contraband after changing its circuit")

/datum/unit_test/menu_state/logins/start()
	var/obj/item/weapon/paper/paper = allocate(/obj/item/weapon/paper)
	var/obj/machinery/faxmachine/fax = allocate(/obj/machinery/faxmachine)
	fax.dpt = "Test"
	press(fax, list("dept" = "1"))
	TEST_ASSERT_EQUAL(fax.dpt, "Test", "The fax machine was used without logging in")
	var/obj/machinery/computer/forensic_scanning/scanner = allocate(/obj/machinery/computer/forensic_scanning)
	paper.forceMove(scanner)
	scanner.scanning = paper
	press(scanner, list("operation" = "eject"))
	TEST_ASSERT_EQUAL(scanner.scanning, paper, "The forensic scanner was used without logging in")
	scanner.authenticated = TRUE
	press(scanner, list("operation" = "eject"))
	TEST_ASSERT_NULL(scanner.scanning, "The forensic scanner could not be used after logging in")
	var/obj/machinery/account_database/database = allocate(/obj/machinery/account_database)
	database.activated = TRUE
	press(database, list("toggle_activated" = "1"))
	TEST_ASSERT_EQUAL(database.activated, TRUE, "The accounts database was used without an ID")
	database.access_level = 1
	press(database, list("toggle_activated" = "1"))
	TEST_ASSERT_EQUAL(database.activated, FALSE, "The accounts database could not be used with an ID")

/datum/unit_test/menu_state/newscaster/start()
	var/obj/machinery/newscaster/newscaster = allocate(/obj/machinery/newscaster)
	newscaster.securityCaster = FALSE
	var/screen = newscaster.screen
	press(newscaster, list("menu_censor_channel" = "1"))
	TEST_ASSERT_EQUAL(newscaster.screen, screen, "An ordinary newscaster opened the D-Notice menu")
	newscaster.securityCaster = TRUE
	press(newscaster, list("menu_censor_channel" = "1"))
	TEST_ASSERT(newscaster.screen != screen, "A security newscaster could not open the D-Notice menu")

/datum/unit_test/menu_state/talisman/start()
	var/obj/item/weapon/paper/talisman/talisman = allocate(/obj/item/weapon/paper/talisman)
	talisman.imbue = "emp"
	press(talisman, list("rune" = "soulstone"))
	TEST_ASSERT_NULL(locate(/obj/item/soulstone) in user.loc, "An ordinary talisman made a soulstone")
	press(allocate(/obj/item/weapon/paper/talisman/supply), list("rune" = "soulstone"))
	TEST_ASSERT_NOTNULL(locate(/obj/item/soulstone) in user.loc, "A supply talisman could not make a soulstone")

/datum/unit_test/menu_state/sold_out/start()
	var/obj/structure/trade_window/window = allocate(/obj/structure/trade_window)
	user = allocate(/mob/living/carbon/human)
	var/datum/trade_product/product = allocate(/datum/trade_product)
	product.path = /obj/item/weapon/paper
	product.totalsold = product.maxunits
	SStrade.all_trade_merch += product
	window.locate_data(product.name, user)
	var/sold_out = window.product_selected
	product.totalsold = 0
	window.locate_data(product.name, user)
	SStrade.all_trade_merch -= product
	TEST_ASSERT_NULL(sold_out, "The trader sold something that was sold out")
	TEST_ASSERT_EQUAL(window.product_selected, product, "The trader did not offer something that was in stock")
	window.product_selected = null
