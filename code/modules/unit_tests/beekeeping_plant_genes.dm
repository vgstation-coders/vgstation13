/datum/unit_test/beekeeping_plant_gene_extractor/start()
	var/mob/living/carbon/human/user = parity_user(run_loc_bottom_left)
	var/obj/machinery/botany/extractor/machine = allocate(/obj/machinery/botany/extractor, run_loc_bottom_left)
	var/datum/tgui/ui = parity_ui(user, machine, "Botany")
	var/obj/item/queen_bee/packet = allocate(/obj/item/queen_bee, machine)
	var/datum/seed/genome = packet.seed
	machine.loaded_seed = packet
	TEST_ASSERT(parity_act(machine, "scan_genome", list(), ui), "botany isolator scan_genome action was refused")
	TEST_ASSERT_EQUAL(machine.genetics, genome, "botany isolator did not buffer a queen packet genome")
	TEST_ASSERT_NULL(machine.loaded_seed, "botany isolator did not consume the queen packet")
	TEST_ASSERT(QDELETED(packet), "botany isolator did not delete the consumed queen packet")

	var/obj/item/weapon/disk/botany/morph_disk = allocate(/obj/item/weapon/disk/botany, machine)
	machine.loaded_disk = morph_disk
	TEST_ASSERT(parity_act(machine, "get_gene", list("get_gene" = GENE_MORPHOLOGY), ui), "botany isolator get_gene refused the insect morphology gene")
	TEST_ASSERT_EQUAL(morph_disk.genes.len, 1, "botany isolator did not write the insect morphology gene to the disk")
	var/datum/plantgene/morphology = morph_disk.genes[1]
	TEST_ASSERT(morphology.values[3], "the insect morphology gene did not carry stinging")
	TEST_ASSERT(morphology.values[6], "the insect morphology gene did not carry chitinous")
	TEST_ASSERT(isnull(morphology.values[1]), "the insect morphology gene carried products")

	var/obj/item/weapon/disk/botany/xeno_disk = allocate(/obj/item/weapon/disk/botany, machine)
	machine.loaded_disk = xeno_disk
	TEST_ASSERT(parity_act(machine, "get_gene", list("get_gene" = GENE_XENOPHYSIOLOGY), ui), "botany isolator get_gene refused the insect xenophysiology gene")
	TEST_ASSERT_EQUAL(xeno_disk.genes.len, 1, "botany isolator did not write the insect xenophysiology gene to the disk")
	var/datum/plantgene/xenophysiology = xeno_disk.genes[1]
	TEST_ASSERT(xenophysiology.values[7], "the insect xenophysiology gene did not carry eusocial")
	TEST_ASSERT(isnull(xenophysiology.values[1]), "the insect xenophysiology gene carried teleporting")

	var/obj/item/weapon/disk/botany/refused_disk = allocate(/obj/item/weapon/disk/botany, machine)
	machine.loaded_disk = refused_disk
	TEST_ASSERT(parity_act(machine, "get_gene", list("get_gene" = GENE_PHYTOCHEMISTRY), ui), "botany isolator get_gene was refused")
	TEST_ASSERT_EQUAL(refused_disk.genes.len, 0, "botany isolator wrote an unsupported insect gene to the disk")

/datum/unit_test/beekeeping_isolator_gene_tags/start()
	var/mob/living/carbon/human/user = parity_user(run_loc_bottom_left)
	var/obj/machinery/botany/extractor/machine = allocate(/obj/machinery/botany/extractor, run_loc_bottom_left)
	var/datum/tgui/ui = parity_ui(user, machine, "Botany")
	machine.loaded_seed = allocate(/obj/item/queen_bee, machine)
	TEST_ASSERT(parity_act(machine, "scan_genome", list(), ui), "botany isolator scan_genome action was refused")
	var/list/insect_data = machine.ui_data(user)
	var/list/insect_tags = list()
	for(var/list/gene_tag in insect_data["geneTags"])
		insect_tags += gene_tag["tag"]
	var/list/expected_tags = list(GENE_MORPHOLOGY, GENE_XENOPHYSIOLOGY)
	TEST_ASSERT_EQUAL(insect_tags.len, expected_tags.len, "botany isolator listed the wrong number of insect gene types")
	for(var/expected_tag in expected_tags)
		TEST_ASSERT(expected_tag in insect_tags, "botany isolator did not list insect [expected_tag]")

	machine.genetics = null
	machine.loaded_seed = allocate(/obj/item/seeds/tomatoseed, machine)
	TEST_ASSERT(parity_act(machine, "scan_genome", list(), ui), "botany isolator scan_genome refused the plant packet")
	var/list/plant_data = machine.ui_data(user)
	TEST_ASSERT_EQUAL(length(plant_data["geneTags"]), length(machine.gene_tag_list), "botany isolator hid plant gene types")

/datum/unit_test/beekeeping_plant_gene_scope/start()
	var/datum/seed/bee = SSplant.seeds["honeybee"]
	var/datum/seed/hornet = SSplant.seeds["hornet"]
	var/datum/seed/chill = SSplant.seeds["chill bug"]
	TEST_ASSERT(bee.eusocial && bee.chitinous && bee.stinging, "the baseline honeybee genome is missing insect traits")
	TEST_ASSERT(!bee.tranquil && !bee.hyperaggressive && !bee.larval_dependent && !bee.waxy, "the baseline honeybee genome has unexpected insect traits")
	TEST_ASSERT(hornet.eusocial && hornet.hyperaggressive && hornet.chitinous && hornet.stinging && hornet.larval_dependent, "the baseline hornet genome is missing insect traits")
	TEST_ASSERT(hornet.ligneous, "the baseline hornet genome is not ligneous")
	TEST_ASSERT(chill.tranquil && chill.chitinous && chill.waxy, "the baseline chill bug genome is missing insect traits")
	TEST_ASSERT(!chill.stinging, "the baseline chill bug genome is stinging")
	for(var/category in list(GENE_PHYTOCHEMISTRY, GENE_BIOLUMINESCENCE, GENE_ECOLOGY, GENE_ECOPHYSIOLOGY, GENE_METABOLISM, GENE_DEVELOPMENT))
		TEST_ASSERT_NULL(bee.get_gene(category), "an insect genome returned the [category] gene")
	TEST_ASSERT_NOTNULL(bee.get_gene(GENE_MORPHOLOGY), "an insect genome did not return the morphology gene")
	TEST_ASSERT_NOTNULL(bee.get_gene(GENE_XENOPHYSIOLOGY), "an insect genome did not return the xenophysiology gene")
	var/datum/seed/copy_source = SSplant.seeds["tomato"].diverge(1)
	copy_source.eusocial = TRUE
	copy_source.tranquil = TRUE
	copy_source.hyperaggressive = TRUE
	copy_source.chitinous = TRUE
	copy_source.larval_dependent = TRUE
	copy_source.waxy = TRUE
	var/datum/seed/copy = copy_source.diverge(1)
	TEST_ASSERT(copy.eusocial && copy.tranquil && copy.hyperaggressive && copy.chitinous && copy.larval_dependent && copy.waxy, "diverge() did not copy the new plant traits")

/datum/unit_test/beekeeping_plant_gene_insect_neutral/start()
	var/datum/seed/bee = SSplant.seeds["honeybee"]
	for(var/mode in list(GENEGUN_MODE_SPLICE, GENEGUN_MODE_PURGE))
		var/datum/seed/target = SSplant.seeds["tomato"].diverge(1)
		target.products = list(/obj/item/weapon/reagent_containers/food/snacks/grown/tomato)
		target.thorny = TRUE
		target.ligneous = FALSE
		target.juicy = PLANT_JUICY_SLIPPERY
		target.exude_gasses = list(GAS_OXYGEN = 3)
		target.consume_gasses = list(GAS_CARBON = 2)
		target.alter_temp = TRUE
		target.teleporting = TRUE
		target.noreact = TRUE
		target.gas_absorb = TRUE
		target.apply_gene(bee.get_gene(GENE_MORPHOLOGY), mode)
		target.apply_gene(bee.get_gene(GENE_XENOPHYSIOLOGY), mode)
		TEST_ASSERT(target.products.len == 1 && target.products[1] == /obj/item/weapon/reagent_containers/food/snacks/grown/tomato, "an insect gene changed plant products in mode [mode]")
		TEST_ASSERT(target.thorny, "an insect morphology gene cleared plant thorny in mode [mode]")
		TEST_ASSERT_EQUAL(target.juicy, PLANT_JUICY_SLIPPERY, "an insect morphology gene changed plant juicy in mode [mode]")
		TEST_ASSERT_EQUAL(target.exude_gasses[GAS_OXYGEN], 3, "an insect gene changed exude_gasses in mode [mode]")
		TEST_ASSERT_EQUAL(target.consume_gasses[GAS_CARBON], 2, "an insect gene changed consume_gasses in mode [mode]")
		TEST_ASSERT(target.alter_temp, "an insect gene changed plant alter_temp in mode [mode]")
		TEST_ASSERT(target.teleporting, "an insect gene cleared plant teleporting in mode [mode]")
		TEST_ASSERT(target.noreact, "an insect gene cleared plant noreact in mode [mode]")
		TEST_ASSERT(target.gas_absorb, "an insect gene cleared plant gas_absorb in mode [mode]")
		TEST_ASSERT(target.stinging, "an insect gene did not carry stinging in mode [mode]")
		TEST_ASSERT(target.chitinous, "an insect gene did not carry chitinous in mode [mode]")
		TEST_ASSERT(target.eusocial, "an insect gene did not carry eusocial in mode [mode]")
		TEST_ASSERT(!target.tranquil && !target.hyperaggressive, "an insect gene carried unexpected xenophysiology traits in mode [mode]")

/datum/unit_test/beekeeping_plant_gene_trait_incompatibility/start()
	for(var/mode in list(GENEGUN_MODE_SPLICE, GENEGUN_MODE_PURGE))
		var/datum/seed/chitin_target = SSplant.seeds["tomato"].diverge(1)
		chitin_target.ligneous = TRUE
		chitin_target.chitinous = FALSE
		chitin_target.apply_gene(SSplant.seeds["honeybee"].get_gene(GENE_MORPHOLOGY), mode)
		TEST_ASSERT(chitin_target.chitinous, "splicing chitinous did not set chitinous in mode [mode]")
		TEST_ASSERT(!chitin_target.ligneous, "splicing chitinous left ligneous set in mode [mode]")

		var/datum/seed/ligneous_target = SSplant.seeds["tomato"].diverge(1)
		ligneous_target.chitinous = TRUE
		ligneous_target.ligneous = FALSE
		var/datum/seed/ligneous_donor = SSplant.seeds["tomato"].diverge(1)
		ligneous_donor.ligneous = TRUE
		ligneous_donor.chitinous = FALSE
		ligneous_target.apply_gene(ligneous_donor.get_gene(GENE_MORPHOLOGY), mode)
		TEST_ASSERT(ligneous_target.ligneous, "splicing ligneous did not set ligneous in mode [mode]")
		TEST_ASSERT(!ligneous_target.chitinous, "splicing ligneous left chitinous set in mode [mode]")

/datum/unit_test/beekeeping_plant_gene_no_random_traits/start()
	var/datum/seed/random_seed = SSplant.seeds["tomato"].diverge(1)
	for(var/i = 1 to 100)
		random_seed.randomize()
		TEST_ASSERT(!random_seed.eusocial && !random_seed.tranquil && !random_seed.hyperaggressive && !random_seed.chitinous && !random_seed.larval_dependent && !random_seed.waxy, "randomize() created an insect trait on a plant")

	var/obj/machinery/portable_atmospherics/hydroponics/tray = allocate(/obj/machinery/portable_atmospherics/hydroponics)
	tray.seed = SSplant.seeds["tomato"].diverge(1)
	tray.seed.mutants = null
	tray.age = 10
	for(var/i = 1 to 100)
		tray.mutate(GENE_MORPHOLOGY)
		tray.mutate(GENE_XENOPHYSIOLOGY)
		TEST_ASSERT(!tray.seed.eusocial && !tray.seed.tranquil && !tray.seed.hyperaggressive && !tray.seed.chitinous && !tray.seed.larval_dependent && !tray.seed.waxy, "mutate() created an insect trait on a plant")

/datum/unit_test/beekeeping_plant_gene_chitinous_harvest/start()
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human, get_test_turf(1, 0))
	var/obj/machinery/portable_atmospherics/hydroponics/tray = allocate(/obj/machinery/portable_atmospherics/hydroponics, get_test_turf(0, 0))
	var/datum/seed/chitinous = SSplant.seeds["tomato"].diverge(1)
	chitinous.chitinous = TRUE
	chitinous.ligneous = FALSE
	chitinous.yield = 1
	chitinous.products = list(/obj/item/weapon/reagent_containers/food/snacks/grown/tomato)
	chitinous.harvest_repeat = 1
	tray.seed = chitinous
	tray.harvest = 1
	tray.age = chitinous.maturation + 1
	tray.plant_health = chitinous.endurance
	var/obj/item/weapon/kitchen/utensil/knife = allocate(/obj/item/weapon/kitchen/utensil/knife)
	TEST_ASSERT(user.put_in_hands(knife), "the test user could not hold a knife")
	tray.harvest(user)
	TEST_ASSERT_EQUAL(tray.harvest, 1, "a chitinous plant was harvested with a knife")
	TEST_ASSERT_NULL(locate(/obj/item/weapon/reagent_containers/food/snacks/grown/tomato) in get_test_turf(1, 0), "a knife harvested a chitinous plant")
	user.drop_item(knife, user.loc)
	var/obj/item/weapon/hatchet/hatchet = allocate(/obj/item/weapon/hatchet)
	TEST_ASSERT(user.put_in_hands(hatchet), "the test user could not hold a hatchet")
	tray.harvest(user)
	tray.seed = null
	SSplant.seeds -= chitinous.name
	TEST_ASSERT_EQUAL(tray.harvest, 0, "a chitinous plant was not harvested with a hatchet")
	TEST_ASSERT_NOTNULL(locate(/obj/item/weapon/reagent_containers/food/snacks/grown/tomato) in get_test_turf(1, 0), "a hatchet did not harvest a chitinous plant")

/datum/unit_test/beekeeping_plant_gene_chitinous_grinder/start()
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human)
	var/obj/machinery/reagentgrinder/grinder = allocate(/obj/machinery/reagentgrinder)
	var/datum/seed/chitinous = SSplant.seeds["tomato"].diverge(1)
	chitinous.chitinous = TRUE
	chitinous.add_newline_to_controller()
	var/registered_name = chitinous.name
	var/obj/item/weapon/reagent_containers/food/snacks/grown/tomato/product = allocate(/obj/item/weapon/reagent_containers/food/snacks/grown/tomato, null, registered_name)
	SSplant.seeds -= registered_name
	grinder.attackby(product, user)
	TEST_ASSERT(product in grinder.holdingitems, "the grinder did not accept chitinous produce")
	grinder.grind()
	TEST_ASSERT_EQUAL(round(grinder.beaker.reagents.get_reagent_amount(CHITOSAN), 0.1), round(CHITOSAN_PER_ITEM, 0.1), "chitinous produce did not grind into chitosan")

/datum/unit_test/beekeeping_plant_gene_chitinous_mortar/start()
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human)
	var/obj/item/weapon/reagent_containers/glass/mortar/mortar = allocate(/obj/item/weapon/reagent_containers/glass/mortar)
	var/datum/seed/chitinous = SSplant.seeds["tomato"].diverge(1)
	chitinous.chitinous = TRUE
	chitinous.add_newline_to_controller()
	var/registered_name = chitinous.name
	var/obj/item/weapon/reagent_containers/food/snacks/grown/tomato/product = allocate(/obj/item/weapon/reagent_containers/food/snacks/grown/tomato, null, registered_name)
	SSplant.seeds -= registered_name
	mortar.attackby(product, user)
	TEST_ASSERT_EQUAL(mortar.crushable, product, "the mortar did not accept chitinous produce")
	mortar.attack_self(user)
	TEST_ASSERT_EQUAL(round(mortar.reagents.get_reagent_amount(CHITOSAN), 0.1), round(CHITOSAN_PER_ITEM, 0.1), "chitinous produce did not grind into chitosan in the mortar")

/datum/unit_test/beekeeping_plant_gene_larval_consumption/start()
	var/turf/T = get_test_turf(0, 0)
	var/obj/machinery/portable_atmospherics/hydroponics/mature = allocate(/obj/machinery/portable_atmospherics/hydroponics, T)
	var/datum/seed/mature_seed = SSplant.seeds["tomato"].diverge(1)
	mature_seed.larval_dependent = TRUE
	mature_seed.maturation = 3
	mature_seed.potency = 200
	mature_seed.nutrient_consumption = 10
	mature_seed.fluid_consumption = 3
	mature_seed.lifespan = 1000
	mature_seed.production = 1000
	mature_seed.ideal_heat = T.return_air().temperature
	mature_seed.heat_tolerance = 1000
	mature_seed.lowkpa_tolerance = 0
	mature_seed.highkpa_tolerance = 1000
	mature_seed.biolum = TRUE
	mature_seed.toxin_affinity = 4
	mature.seed = mature_seed
	mature.age = mature_seed.maturation + 1
	mature.plant_health = mature_seed.endurance
	mature.nutrientlevel = 50
	mature.waterlevel = 50

	var/obj/machinery/portable_atmospherics/hydroponics/larva = allocate(/obj/machinery/portable_atmospherics/hydroponics, get_test_turf(2, 0))
	var/datum/seed/larva_seed = SSplant.seeds["tomato"].diverge(1)
	larva_seed.larval_dependent = TRUE
	larva_seed.maturation = 3
	larva_seed.potency = 200
	larva.seed = larva_seed
	larva.age = 0
	larva.plant_health = larva_seed.endurance

	for(var/i = 1 to 50)
		mature.force_update = TRUE
		mature.process()
	TEST_ASSERT_EQUAL(mature.get_nutrientlevel(), 50, "a mature larval-dependent plant consumed nutrients while an immature plant was nearby")
	TEST_ASSERT_EQUAL(mature.get_waterlevel(), 50, "a mature larval-dependent plant consumed water while an immature plant was nearby")

/datum/unit_test/beekeeping_plant_gene_larval_starvation/start()
	var/turf/T = get_test_turf(0, 0)
	var/obj/machinery/portable_atmospherics/hydroponics/mature = allocate(/obj/machinery/portable_atmospherics/hydroponics, T)
	var/datum/seed/mature_seed = SSplant.seeds["tomato"].diverge(1)
	mature_seed.larval_dependent = TRUE
	mature_seed.maturation = 3
	mature_seed.potency = 200
	mature_seed.nutrient_consumption = 0
	mature_seed.fluid_consumption = 0
	mature_seed.lifespan = 1000
	mature_seed.production = 1000
	mature_seed.ideal_heat = T.return_air().temperature
	mature_seed.heat_tolerance = 1000
	mature_seed.lowkpa_tolerance = 0
	mature_seed.highkpa_tolerance = 1000
	mature_seed.biolum = TRUE
	mature_seed.toxin_affinity = 4
	mature.seed = mature_seed
	mature.age = mature_seed.maturation + 1
	mature.plant_health = 50
	mature.nutrientlevel = 0
	mature.waterlevel = 0
	mature.force_update = TRUE
	mature.process()
	TEST_ASSERT_EQUAL(mature.get_planthealth(), 50 - LARVAL_STARVE_DAMAGE, "a mature larval-dependent plant without a larva did not lose LARVAL_STARVE_DAMAGE health")

/datum/unit_test/beekeeping_plant_gene_waxy_spray/start()
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human)
	var/turf/T = get_test_turf(0, 0)
	var/obj/machinery/portable_atmospherics/hydroponics/waxy_tray = allocate(/obj/machinery/portable_atmospherics/hydroponics, T)
	var/datum/seed/waxy_seed = SSplant.seeds["tomato"].diverge(1)
	waxy_seed.waxy = TRUE
	waxy_tray.seed = waxy_seed
	waxy_tray.plant_health = 50

	var/turf/C = get_test_turf(2, 0)
	var/obj/machinery/portable_atmospherics/hydroponics/control_tray = allocate(/obj/machinery/portable_atmospherics/hydroponics, C)
	control_tray.seed = SSplant.seeds["tomato"].diverge(1)
	control_tray.plant_health = 50

	var/obj/effect/decal/chemical_puff/waxy_poison_puff = allocate(/obj/effect/decal/chemical_puff, T, null, 10)
	waxy_poison_puff.reagents.add_reagent(PLANTBGONE, 10)
	waxy_poison_puff.react(0)
	TEST_ASSERT(!waxy_tray.dead, "a waxy tray plant was harmed by a plant-b-gone chem puff")
	TEST_ASSERT_EQUAL(waxy_tray.reagents.get_reagent_amount(PLANTBGONE), 0, "a waxy tray absorbed a plant-b-gone chem puff")

	var/obj/effect/decal/chemical_puff/control_poison_puff = allocate(/obj/effect/decal/chemical_puff, C, null, 10)
	control_poison_puff.reagents.add_reagent(PLANTBGONE, 10)
	control_poison_puff.react(0)
	TEST_ASSERT(control_tray.dead, "a non-waxy control tray plant survived a plant-b-gone chem puff")

	var/list/acids = list(PACID, PHENOL)
	for(var/acid_index = 1 to acids.len)
		var/acid = acids[acid_index]
		var/turf/W = get_test_turf(4, (acid_index - 1) * 2)
		var/turf/N = get_test_turf(6, (acid_index - 1) * 2)
		var/obj/machinery/portable_atmospherics/hydroponics/waxy_acid_tray = allocate(/obj/machinery/portable_atmospherics/hydroponics, W)
		waxy_acid_tray.seed = SSplant.seeds["tomato"].diverge(1)
		waxy_acid_tray.seed.waxy = TRUE
		waxy_acid_tray.plant_health = 50
		var/obj/machinery/portable_atmospherics/hydroponics/acid_control = allocate(/obj/machinery/portable_atmospherics/hydroponics, N)
		acid_control.seed = SSplant.seeds["tomato"].diverge(1)
		acid_control.plant_health = 50

		var/obj/effect/decal/chemical_puff/waxy_acid_puff = allocate(/obj/effect/decal/chemical_puff, W, null, 10)
		waxy_acid_puff.reagents.add_reagent(acid, 10)
		waxy_acid_puff.react(0)
		var/obj/effect/decal/chemical_puff/control_acid_puff = allocate(/obj/effect/decal/chemical_puff, N, null, 10)
		control_acid_puff.reagents.add_reagent(acid, 10)
		control_acid_puff.react(0)
		TEST_ASSERT_EQUAL(waxy_acid_tray.reagents.get_reagent_amount(acid), acid_control.reagents.get_reagent_amount(acid), "[acid] treated a waxy tray differently from a non-waxy tray when sprayed")
		TEST_ASSERT_EQUAL(waxy_acid_tray.dead, acid_control.dead, "[acid] harmed a waxy tray differently from a non-waxy tray when sprayed")

		var/obj/item/weapon/reagent_containers/glass/beaker/waxy_beaker = allocate(/obj/item/weapon/reagent_containers/glass/beaker, W)
		waxy_beaker.reagents.add_reagent(acid, 10)
		waxy_beaker.afterattack(waxy_acid_tray, user, TRUE)
		var/obj/item/weapon/reagent_containers/glass/beaker/control_beaker = allocate(/obj/item/weapon/reagent_containers/glass/beaker, N)
		control_beaker.reagents.add_reagent(acid, 10)
		control_beaker.afterattack(acid_control, user, TRUE)
		waxy_acid_tray.process_reagents()
		acid_control.process_reagents()
		TEST_ASSERT_EQUAL(waxy_acid_tray.get_planthealth(), acid_control.get_planthealth(), "[acid] affected a waxy tray plant differently from a non-waxy tray plant")
		TEST_ASSERT(waxy_acid_tray.get_planthealth() < 50, "[acid] did not affect the waxy tray plant at all")
