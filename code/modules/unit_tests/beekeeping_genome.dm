/datum/unit_test/beekeeping_genome_species/start()
	for(var/species_type in typesof(/datum/bee_species))
		var/datum/bee_species/S = new species_type
		TEST_ASSERT_NOTNULL(S.genome_type, "[species_type] has no insect genome type")
		TEST_ASSERT(ispath(S.genome_type, /datum/seed/insect), "[species_type] genome [S.genome_type] is not an insect seed")
		var/datum/seed/genome = new S.genome_type
		TEST_ASSERT(genome.insect, "[S.genome_type] is not flagged as an insect genome")
		TEST_ASSERT(SSplant.seeds[genome.name], "[S.genome_type] baseline is not registered in SSplant.seeds")
		TEST_ASSERT(!length(genome.products), "[S.genome_type] baseline has products")
		TEST_ASSERT_EQUAL(genome.ideal_heat - genome.heat_tolerance, S.minbodytemp, "[S.genome_type] lower temperature limit does not match [species_type] minbodytemp")
		TEST_ASSERT_EQUAL(genome.ideal_heat + genome.heat_tolerance, S.maxbodytemp, "[S.genome_type] upper temperature limit does not match [species_type] maxbodytemp")
	TEST_ASSERT(SSplant.seeds["hornet"].ligneous, "The hornet genome is not ligneous")
	TEST_ASSERT_EQUAL(SSplant.seeds["hornet"].voracious, VORACIOUS_CARNIVOROUS, "The hornet genome is not carnivorous")

/datum/unit_test/beekeeping_genome_packet/start()
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human)
	var/obj/item/queen_bee/packet = allocate(/obj/item/queen_bee)
	TEST_ASSERT(istype(packet, /obj/item/seeds), "A queen packet is not a seed packet")
	TEST_ASSERT_NOTNULL(packet.seed, "A queen packet has no genome")
	TEST_ASSERT(packet.seed.insect, "A queen packet genome is not an insect line")
	TEST_ASSERT_EQUAL(packet.seed.potency, INSECT_GENOME_POTENCY, "A queen packet genome does not start at the baseline potency")
	TEST_ASSERT(!packet.can_be_planted(), "A queen packet can be planted")
	TEST_ASSERT(findtext(packet.name, "honeybee"), "A queen packet's name does not mention its genome line")
	TEST_ASSERT_EQUAL(packet.icon_state, "queen_larvae", "A queen packet changed its own sprite")

	var/obj/machinery/portable_atmospherics/hydroponics/tray = allocate(/obj/machinery/portable_atmospherics/hydroponics)
	tray.attackby(packet, user)
	TEST_ASSERT_NULL(tray.seed, "A queen packet was planted in a hydroponics tray")

	var/obj/machinery/seed_extractor/extractor = allocate(/obj/machinery/seed_extractor)
	TEST_ASSERT(!extractor.moveToStorage(packet), "A queen packet was stored in a seed extractor")
	extractor.attackby(packet, user)
	TEST_ASSERT(!length(extractor.contents), "A queen packet was added to a seed extractor by hand")

	var/obj/item/device/analyzer/plant_analyzer/analyzer = allocate(/obj/item/device/analyzer/plant_analyzer)
	analyzer.afterattack(packet, user, TRUE)
	TEST_ASSERT_NOTNULL(analyzer.form_title, "The plant analyzer could not scan a queen packet")

/datum/unit_test/beekeeping_genome_splice/start()
	var/obj/item/queen_bee/packet = allocate(/obj/item/queen_bee)
	var/datum/seed/tomato = SSplant.seeds["tomato"]
	packet.seed.apply_gene(tomato.get_gene(GENE_PHYTOCHEMISTRY), GENEGUN_MODE_SPLICE)
	TEST_ASSERT(length(packet.seed.chems), "Splicing a phytochemistry gene did not give a queen packet any chemicals")

	var/datum/seed/diverged = packet.seed.diverge(1)
	TEST_ASSERT_NOTNULL(diverged, "A queen packet genome could not diverge")
	TEST_ASSERT(istype(diverged, /datum/seed/insect), "A diverged insect genome is not an insect seed")
	var/datum/plantgene/morphology = SSplant.seeds["watermelon"].get_gene(GENE_MORPHOLOGY)
	morphology.values[2] = TRUE
	diverged.apply_gene(morphology, GENEGUN_MODE_SPLICE)
	TEST_ASSERT(!length(diverged.products), "Splicing a morphology gene gave an insect genome products")
	TEST_ASSERT(diverged.thorny, "Splicing a morphology gene no longer applies thorny to an insect genome")

/datum/unit_test/beekeeping_genome_apiary/start()
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human)
	var/obj/machinery/apiary/hive = allocate(/obj/machinery/apiary)
	var/obj/item/queen_bee/packet = allocate(/obj/item/queen_bee)
	var/datum/seed/packet_genome = packet.seed
	hive.attackby(packet, user)
	TEST_ASSERT_EQUAL(hive.genome, packet_genome, "Inserting a queen packet did not set the hive genome")
	TEST_ASSERT_EQUAL(hive.queen_bees_inside, 1, "Inserting a queen packet did not put a queen in the hive")

	var/datum/bee/produced = allocate(/datum/bee, hive)
	TEST_ASSERT_EQUAL(produced.genome, hive.genome, "A bee produced by the hive does not share its genome")

	hive.empty_beehive()
	var/mob/living/simple_animal/bee/swarm = locate() in get_turf(hive)
	TEST_ASSERT_NOTNULL(swarm, "Emptying the hive did not release a swarm")
	TEST_ASSERT_EQUAL(swarm.bees[1].genome, hive.genome, "A bee emptied from the hive does not share its genome")

/datum/unit_test/beekeeping_genome_guards/start()
	var/datum/seed/plant = SSplant.seeds["cherry"].diverge(1)
	var/insect_count = 0
	for(var/key in SSplant.seeds)
		var/datum/seed/candidate = SSplant.seeds[key]
		if(!candidate || !candidate.insect)
			continue
		insect_count++
		plant.mutants = list(key)
		TEST_ASSERT_EQUAL(plant.get_mutant_variant(), 0, "get_mutant_variant returned the insect seed '[key]'")
	TEST_ASSERT(insect_count >= 3, "The insect genomes are missing from SSplant.seeds")
	var/datum/seed/random_seed = SSplant.create_random_seed()
	TEST_ASSERT(!random_seed.insect, "create_random_seed made an insect seed")
	SSplant.seeds -= random_seed.name
