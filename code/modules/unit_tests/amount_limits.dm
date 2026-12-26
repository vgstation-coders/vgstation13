// Amounts in links stay within what the menu offers.

/datum/unit_test/amount_limits
	abstract_type = /datum/unit_test/amount_limits

/datum/unit_test/amount_limits/proc/press(datum/target, list/href_list, mob/user)
	usr = user || allocate(/mob/living/carbon/human)
	target.Topic("", href_list)
	usr = null

/datum/unit_test/amount_limits/reagents/start()
	var/obj/machinery/cooking/icemachine/vat = allocate(/obj/machinery/cooking/icemachine)
	var/cream = vat.reagents.get_reagent_amount(CREAM)
	vat.to_add.add_reagent(CREAM, 5)
	press(vat, list("remove" = CREAM, "amount" = "-5"))
	TEST_ASSERT_EQUAL(vat.to_add.get_reagent_amount(CREAM), 5, "Cream in the ice cream after removing -5u")
	press(vat, list("remove" = CREAM, "amount" = "5"))
	TEST_ASSERT_EQUAL(vat.to_add.get_reagent_amount(CREAM), 0, "Cream in the ice cream after removing 5u")
	TEST_ASSERT_EQUAL(vat.reagents.get_reagent_amount(CREAM), cream + 5, "Cream in the vat after removing 5u from the ice cream")

/datum/unit_test/amount_limits/fission_fuel/start()
	var/obj/machinery/atmospherics/unary/fissionfuelmaker/maker = allocate(/obj/machinery/atmospherics/unary/fissionfuelmaker)
	maker.heldrod = allocate(/obj/item/weapon/fuelrod, maker)
	maker.container = allocate(/obj/item/weapon/reagent_containers/glass/beaker, maker)
	maker.container.reagents.add_reagent(URANIUM, 20)
	press(maker, list("reagent" = URANIUM, "dir" = "to_fuel", "amount" = "10"))
	TEST_ASSERT_EQUAL(maker.heldrod.fueldata.fuel.total_volume, 10, "Fuel in the rod after adding 10u")
	press(maker, list("reagent" = URANIUM, "dir" = "from_fuel", "amount" = "-10"))
	TEST_ASSERT_EQUAL(maker.heldrod.fueldata.fuel.total_volume, 10, "Fuel in the rod after taking -10u")

/datum/unit_test/amount_limits/storage/start()
	var/obj/machinery/smartfridge/fridge = allocate(/obj/machinery/smartfridge)
	fridge.req_access = list()
	for(var/i in 1 to 3)
		fridge.insert_item(allocate(/obj/item/weapon/reagent_containers/food/snacks/grown/apple, fridge))
	var/name = fridge.piles[1]
	var/datum/fridge_pile/pile = fridge.piles[name]
	press(fridge, list("pile" = name, "amount" = "-5"))
	TEST_ASSERT_EQUAL(pile.amount, count_by_type(fridge.contents, /obj/item/weapon/reagent_containers/food/snacks/grown/apple), "Apples the fridge lists after vending -5")
	var/obj/machinery/seed_extractor/extractor = allocate(/obj/machinery/seed_extractor)
	for(var/i in 1 to 3)
		extractor.moveToStorage(allocate(/obj/item/seeds/appleseed))
	var/datum/seed_pile/seeds = extractor.piles[1]
	press(extractor, list("amt" = "-5", "seed" = seeds.seed.name))
	TEST_ASSERT_EQUAL(seeds.amount, count_by_type(extractor.contents, /obj/item/seeds/appleseed), "Seeds the extractor lists after vending -5")

/datum/unit_test/amount_limits/sale/start()
	var/obj/machinery/pos/pos = allocate(/obj/machinery/pos)
	var/mob/living/carbon/human/cashier = allocate(/mob/living/carbon/human)
	pos.logged_in = cashier
	press(pos, list("act" = "Add Product", "name" = "Test", "price" = "10"), cashier)
	press(pos, list("act" = "Add to Order", "preset" = "1", "units" = "-5"), cashier)
	press(pos, list("act" = "Finalize Sale"), cashier)
	TEST_ASSERT(pos.credits_needed >= 0, "A sale came to [pos.credits_needed] credits")
	press(pos, list("act" = "Add to Order", "preset" = "1", "units" = "15"), cashier)
	press(pos, list("act" = "Finalize Sale"), cashier)
	TEST_ASSERT(pos.credits_needed >= 100, "A sale with a discount came to [pos.credits_needed] credits")

/datum/unit_test/amount_limits/production/start()
	var/obj/machinery/mineral/mint/mint = allocate(/obj/machinery/mineral/mint)
	var/turf/output = get_step(mint, mint.out_dir)
	press(mint, list("eject" = MAT_GOLD))
	TEST_ASSERT_NULL(locate(/obj/item/stack/sheet) in output, "The coin press ejected a sheet it didn't have")
	mint.materials.addAmount(MAT_GOLD, 3)
	press(mint, list("eject" = MAT_GOLD))
	var/obj/item/stack/sheet/sheets = locate(/obj/item/stack/sheet) in output
	TEST_ASSERT_EQUAL(sheets?.amount, 3, "Sheets the coin press ejected")
	var/obj/machinery/rust_fuel_compressor/compressor = allocate(/obj/machinery/rust_fuel_compressor)
	var/reagents = length(compressor.new_assembly_quantities)
	press(compressor, list("change_reagent" = "Test"))
	TEST_ASSERT_EQUAL(length(compressor.new_assembly_quantities), reagents, "Kinds of rod the fuel compressor knows")

/datum/unit_test/amount_limits/settings/start()
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human)
	var/obj/item/device/pda/pda = allocate(/obj/item/device/pda)
	user.put_in_hands(pda)
	var/datum/pda_app/snake/snake = allocate(/datum/pda_app/snake)
	snake.onInstall(pda)
	press(snake, list("snakeLevel" = "50"), user)
	TEST_ASSERT_EQUAL(snake.snake_game.level, 9, "The speed of Snake")
	press(snake, list("snakeLevel" = "-1"), user)
	TEST_ASSERT_EQUAL(snake.snake_game.level, 1, "The speed of Snake")
	var/obj/machinery/media/receiver/boombox/boombox = allocate(/obj/machinery/media/receiver/boombox)
	press(boombox, list("set_volume" = "5000"), user)
	TEST_ASSERT_EQUAL(boombox.volume, 1, "The volume of a boombox")
	press(boombox, list("set_volume" = "50"), user)
	TEST_ASSERT_EQUAL(boombox.volume, 0.5, "The volume of a boombox")
