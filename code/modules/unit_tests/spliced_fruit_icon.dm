/datum/unit_test/spliced_fruit_icon/start()
	var/datum/seed/receiver = SSplant.seeds["cherry"].diverge(1)
	for(var/donor_name in list("watermelon", "clover"))
		receiver.apply_gene(SSplant.seeds[donor_name].get_gene(GENE_MORPHOLOGY), GENEGUN_MODE_SPLICE)
	var/datum/seed/dandelions = SSplant.seeds["dandelions"]
	var/datum/plantgene/dandelion_gene = dandelions.get_gene(GENE_MORPHOLOGY)
	dandelions.update_product(2)
	receiver.apply_gene(dandelion_gene, GENEGUN_MODE_SPLICE)
	dandelions.update_product(1)
	receiver.add_newline_to_controller()
	var/obj/item/weapon/reagent_containers/food/snacks/grown/melon = allocate(/obj/item/weapon/reagent_containers/food/snacks/grown/watermelon, run_loc_bottom_left, receiver.name)
	SSplant.seeds -= receiver.name
	TEST_ASSERT_EQUAL(melon.icon, SSplant.seeds["watermelon"].plant_dmi, "A watermelon spliced into a cherry plant did not keep the watermelon icon.")
	TEST_ASSERT_EQUAL(receiver.spliced_product_looks[/obj/item/weapon/reagent_containers/food/snacks/grown/clover][2], SSplant.seeds["clover"].plant_icon_state, "A spliced clover did not keep the clover plant's icon_state.")
	TEST_ASSERT_EQUAL(receiver.spliced_product_looks[/obj/item/weapon/reagent_containers/food/snacks/grown/dandelion][2], initial(dandelions.plant_icon_state), "A spliced dandelion took the icon_state of the last dandelion harvest.")

/datum/unit_test/spliced_fruit_icon_own_fruit/start()
	var/datum/seed/donor = SSplant.seeds["watermelon"].diverge(1)
	donor.apply_gene(SSplant.seeds["tomato"].get_gene(GENE_MORPHOLOGY), GENEGUN_MODE_SPLICE)
	var/datum/seed/receiver = SSplant.seeds["tomato"].diverge(1)
	receiver.apply_gene(donor.get_gene(GENE_MORPHOLOGY), GENEGUN_MODE_SPLICE)
	TEST_ASSERT(receiver.spliced_product_looks[/obj/item/weapon/reagent_containers/food/snacks/grown/watermelon], "A watermelon spliced into a tomato plant did not get the watermelon icon.")
	TEST_ASSERT(!receiver.spliced_product_looks[/obj/item/weapon/reagent_containers/food/snacks/grown/tomato], "Splicing a strain that also grows tomatoes changed the look of the tomato plant's own fruit.")

/datum/unit_test/mutated_fruit_icon/start()
	var/obj/machinery/portable_atmospherics/hydroponics/tray = allocate(/obj/machinery/portable_atmospherics/hydroponics)
	tray.seed = SSplant.seeds["cherry"].diverge(1)
	for(var/i in 1 to 5)
		tray.mutate(GENE_MORPHOLOGY, PLANT_PRODUCTS)
		var/obj/item/weapon/reagent_containers/food/snacks/grown/fruit = tray.seed.products[length(tray.seed.products)]
		TEST_ASSERT((fruit in SSplant.seeds["cherry"].products) || !initial(fruit.plantname) || tray.seed.spliced_product_looks[fruit], "A product added by mutation did not get the icon of its own plant.")

/datum/unit_test/grown_plantnames/start()
	for(var/fruit_type in subtypesof(/obj/item/weapon/reagent_containers/food/snacks/grown))
		var/obj/item/weapon/reagent_containers/food/snacks/grown/fruit = fruit_type
		TEST_ASSERT(!initial(fruit.plantname) || SSplant.seeds[initial(fruit.plantname)], "[fruit_type] names a plant that does not exist: [initial(fruit.plantname)].")
