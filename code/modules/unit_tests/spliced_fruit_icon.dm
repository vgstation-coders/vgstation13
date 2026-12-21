/datum/unit_test/spliced_fruit_icon/start()
	var/datum/seed/receiver = SSplant.seeds["cherry"].diverge(1)
	var/datum/seed/donor = SSplant.seeds["watermelon"]
	receiver.apply_gene(donor.get_gene(GENE_MORPHOLOGY), GENEGUN_MODE_SPLICE)
	receiver.add_newline_to_controller()
	var/obj/item/weapon/reagent_containers/food/snacks/grown/melon = allocate(/obj/item/weapon/reagent_containers/food/snacks/grown/watermelon, run_loc_bottom_left, receiver.name)
	SSplant.seeds -= receiver.name
	TEST_ASSERT_EQUAL(melon.icon, donor.plant_dmi, "A watermelon spliced into a cherry plant did not keep the watermelon icon.")
