/datum/unit_test/spliced_fruit_icon/start()
	var/datum/seed/receiver = SSplant.seeds["cherry"].diverge(1)
	for(var/donor_name in list("watermelon", "clover"))
		receiver.apply_gene(SSplant.seeds[donor_name].get_gene(GENE_MORPHOLOGY), GENEGUN_MODE_SPLICE)
	receiver.add_newline_to_controller()
	var/obj/item/weapon/reagent_containers/food/snacks/grown/melon = allocate(/obj/item/weapon/reagent_containers/food/snacks/grown/watermelon, run_loc_bottom_left, receiver.name)
	SSplant.seeds -= receiver.name
	TEST_ASSERT_EQUAL(melon.icon, SSplant.seeds["watermelon"].plant_dmi, "A watermelon spliced into a cherry plant did not keep the watermelon icon.")
	TEST_ASSERT_EQUAL(receiver.spliced_product_looks[/obj/item/weapon/reagent_containers/food/snacks/grown/clover][2], SSplant.seeds["clover"].plant_icon_state, "A spliced clover did not keep the clover plant's icon_state.")

/datum/unit_test/mutated_fruit_icon/start()
	var/obj/machinery/portable_atmospherics/hydroponics/tray = allocate(/obj/machinery/portable_atmospherics/hydroponics)
	tray.seed = SSplant.seeds["cherry"].diverge(1)
	tray.age = 3
	for(var/i in 1 to 20)
		tray.mutate(GENE_MORPHOLOGY, PLANT_PRODUCTS)
	TEST_ASSERT(length(tray.seed.spliced_product_looks), "Products added by mutation did not get the icon of their own plant.")
