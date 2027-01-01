#define BEEKEEPING_ICON_ATTEMPTS 1000

/datum/unit_test/beekeeping_seed_diverge_log/start()
	var/datum/seed/original = SSplant.seeds["tomato"]
	var/original_log_length = length(original.mutation_log)
	var/datum/seed/diverged = original.diverge(1)
	TEST_ASSERT_EQUAL(length(original.mutation_log), original_log_length, "Diverging a seed changed the original's mutation log.")
	TEST_ASSERT_EQUAL(length(diverged.mutation_log), original_log_length + 1, "A diverged seed did not get its own mutation log entry.")
	var/diverged_log_length = length(diverged.mutation_log)
	diverged.apply_gene(SSplant.seeds["watermelon"].get_gene(GENE_PHYTOCHEMISTRY), GENEGUN_MODE_SPLICE)
	TEST_ASSERT_EQUAL(length(original.mutation_log), original_log_length, "Applying a gene to a diverged seed changed the original's mutation log.")
	TEST_ASSERT(length(diverged.mutation_log) > diverged_log_length, "Applying a gene did not log to the diverged seed.")

/datum/unit_test/beekeeping_genome_species/start()
	for(var/species_type in typesof(/datum/bee_species))
		var/datum/bee_species/S = new species_type
		TEST_ASSERT_NOTNULL(S.genome_type, "[species_type] has no insect genome type")
		TEST_ASSERT(ispath(S.genome_type, /datum/seed/insect), "[species_type] genome [S.genome_type] is not an insect seed")
		var/datum/seed/genome = new S.genome_type
		TEST_ASSERT(istype(genome, /datum/seed/insect), "[S.genome_type] is not an insect genome")
		TEST_ASSERT(SSplant.seeds[genome.name], "[S.genome_type] baseline is not registered in SSplant.seeds")
		TEST_ASSERT(!length(genome.products), "[S.genome_type] baseline has products")
		var/expected_min = S.common_name == BEESPECIES_VOX ? INSECT_CHILL_MIN_TEMPERATURE : INSECT_BEE_MIN_TEMPERATURE
		var/expected_max = S.common_name == BEESPECIES_VOX ? INSECT_CHILL_MAX_TEMPERATURE : INSECT_BEE_MAX_TEMPERATURE
		TEST_ASSERT_EQUAL(genome.ideal_heat - genome.heat_tolerance, expected_min, "[S.genome_type] lower temperature limit does not match the old species limit")
		TEST_ASSERT_EQUAL(genome.ideal_heat + genome.heat_tolerance, expected_max, "[S.genome_type] upper temperature limit does not match the old species limit")
	TEST_ASSERT(SSplant.seeds["hornet"].ligneous, "The hornet genome is not ligneous")
	TEST_ASSERT_EQUAL(SSplant.seeds["hornet"].voracious, VORACIOUS_CARNIVOROUS, "The hornet genome is not carnivorous")

/datum/unit_test/beekeeping_genome_packet/start()
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human)
	var/obj/item/queen_bee/packet = allocate(/obj/item/queen_bee)
	TEST_ASSERT(istype(packet, /obj/item/seeds), "A queen packet is not a seed packet")
	TEST_ASSERT_NOTNULL(packet.seed, "A queen packet has no genome")
	TEST_ASSERT(istype(packet.seed, /datum/seed/insect), "A queen packet genome is not an insect genome")
	TEST_ASSERT_EQUAL(packet.seed.potency, INSECT_GENOME_POTENCY, "A queen packet genome does not start at the baseline potency")
	TEST_ASSERT(!packet.can_be_planted(), "A queen packet can be planted")
	TEST_ASSERT(findtext(packet.name, "honeybee"), "A queen packet's name does not mention its genome line")
	TEST_ASSERT_EQUAL(packet.icon_state, "queen_larvae", "A queen packet changed its own sprite")
	var/datum/seed/genome_before = packet.seed
	var/name_before = packet.name
	packet.initialize()
	TEST_ASSERT_EQUAL(packet.seed, genome_before, "Initializing a queen packet twice replaced its genome")
	TEST_ASSERT_EQUAL(packet.name, name_before, "Initializing a queen packet twice changed its name")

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
	TEST_ASSERT(!findtext(analyzer.last_data, "requires an axe to harvest"), "The plant analyzer printed plant-harvest text for a queen packet")
	TEST_ASSERT(!findtext(analyzer.last_data, "It is a ligneous plant"), "The plant analyzer printed plant traits for a queen packet")

/datum/unit_test/beekeeping_genome_splice/start()
	var/mob/living/carbon/human/user = parity_user(run_loc_bottom_left)
	var/obj/machinery/botany/extractor/isolator = allocate(/obj/machinery/botany/extractor, get_turf(user))
	var/datum/tgui/isolator_ui = parity_ui(user, isolator, "Botany")
	var/obj/item/seeds/tomatoseed/plant_packet = allocate(/obj/item/seeds/tomatoseed, isolator)
	isolator.loaded_seed = plant_packet
	var/obj/item/weapon/disk/botany/phyto_disk = allocate(/obj/item/weapon/disk/botany, isolator)
	isolator.loaded_disk = phyto_disk
	TEST_ASSERT(parity_act(isolator, "scan_genome", list(), isolator_ui), "botany isolator scan_genome refused the plant packet")
	TEST_ASSERT(parity_act(isolator, "get_gene", list("get_gene" = GENE_PHYTOCHEMISTRY), isolator_ui), "botany isolator get_gene refused the phytochemistry gene")
	TEST_ASSERT_EQUAL(phyto_disk.genes.len, 1, "botany isolator did not write the phytochemistry gene to the disk")

	var/obj/machinery/botany/editor/editor = allocate(/obj/machinery/botany/editor, get_turf(user))
	var/datum/tgui/editor_ui = parity_ui(user, editor, "Botany")
	var/obj/item/queen_bee/packet = allocate(/obj/item/queen_bee, editor)
	editor.loaded_seed = packet
	phyto_disk.forceMove(editor)
	editor.loaded_disk = phyto_disk
	TEST_ASSERT(parity_act(editor, "apply_gene", list(), editor_ui), "botany editor apply_gene refused the phytochemistry gene")
	TEST_ASSERT(istype(packet.seed, /datum/seed/insect), "The spliced queen packet genome is not an insect seed")
	TEST_ASSERT_EQUAL(packet.seed.name, "new line", "botany editor did not diverge the queen packet genome")
	TEST_ASSERT(length(packet.seed.chems), "The phytochemistry gene did not give the queen packet any chemicals")
	TEST_ASSERT(parity_act(editor, "eject_packet", list(), editor_ui), "botany editor eject_packet refused the queen packet")
	TEST_ASSERT_NULL(editor.loaded_seed, "botany editor did not release the queen packet")
	TEST_ASSERT_NOTNULL(packet.seed.uid, "The ejected queen packet genome was not named")
	TEST_ASSERT_EQUAL(SSplant.seeds[packet.seed.name], packet.seed, "The ejected queen packet genome was not registered")
	TEST_ASSERT(packet.seed.name != SSplant.seeds["honeybee"].name, "The ejected spliced genome kept the baseline line name")
	TEST_ASSERT(findtext(packet.name, "modified honeybee"), "The ejected queen packet name does not show its genome line")
	var/first_name = packet.seed.name
	var/obj/item/queen_bee/plain_packet = allocate(/obj/item/queen_bee, editor)
	editor.loaded_seed = plain_packet
	TEST_ASSERT(parity_act(editor, "eject_packet", list(), editor_ui), "botany editor eject_packet refused a plain queen packet")
	TEST_ASSERT_EQUAL(plain_packet.seed.name, SSplant.seeds["honeybee"].name, "Ejecting an unspliced packet changed its genome line name")

	var/obj/item/seeds/watermelonseed/melon_packet = allocate(/obj/item/seeds/watermelonseed, isolator)
	isolator.loaded_seed = melon_packet
	TEST_ASSERT(parity_act(isolator, "scan_genome", list(), isolator_ui), "botany isolator scan_genome refused the watermelon packet")
	var/obj/item/weapon/disk/botany/morph_disk = allocate(/obj/item/weapon/disk/botany, isolator)
	isolator.loaded_disk = morph_disk
	TEST_ASSERT(parity_act(isolator, "get_gene", list("get_gene" = GENE_MORPHOLOGY), isolator_ui), "botany isolator get_gene refused the morphology gene")
	TEST_ASSERT_EQUAL(morph_disk.genes.len, 1, "botany isolator did not write the morphology gene to the disk")
	packet.forceMove(editor)
	editor.loaded_seed = packet
	morph_disk.forceMove(editor)
	editor.loaded_disk = morph_disk
	TEST_ASSERT(parity_act(editor, "apply_gene", list(), editor_ui), "botany editor apply_gene refused the morphology gene")
	TEST_ASSERT(!length(packet.seed.products), "Splicing a morphology gene gave the queen packet products")
	SSplant.seeds -= first_name

/datum/unit_test/beekeeping_genome_extractor/start()
	var/mob/living/carbon/human/user = parity_user(run_loc_bottom_left)
	var/obj/machinery/botany/extractor/machine = allocate(/obj/machinery/botany/extractor, get_turf(user))
	var/datum/tgui/ui = parity_ui(user, machine, "Botany")
	var/obj/item/queen_bee/packet = allocate(/obj/item/queen_bee, machine)
	var/datum/seed/genome = packet.seed
	machine.loaded_seed = packet
	TEST_ASSERT(parity_act(machine, "scan_genome", list(), ui), "botany isolator scan_genome action was refused")
	TEST_ASSERT_EQUAL(machine.genetics, genome, "botany isolator did not buffer a queen packet genome")
	TEST_ASSERT_NULL(machine.loaded_seed, "botany isolator did not consume the queen packet")
	TEST_ASSERT(QDELETED(packet), "botany isolator did not delete the consumed queen packet")
	var/obj/item/weapon/disk/botany/disk = allocate(/obj/item/weapon/disk/botany, machine)
	machine.loaded_disk = disk
	TEST_ASSERT(parity_act(machine, "get_gene", list("get_gene" = GENE_PHYTOCHEMISTRY), ui), "botany isolator get_gene was refused")
	TEST_ASSERT(!length(disk.genes), "botany isolator wrote an unsupported insect gene to the disk")
	TEST_ASSERT_EQUAL(disk.genesource, "unknown", "botany isolator changed the disk source")
	TEST_ASSERT_EQUAL(machine.eject_disk, 0, "botany isolator marked an untouched disk for ejection")
	TEST_ASSERT(parity_act(machine, "get_gene", list("get_gene" = GENE_MORPHOLOGY), ui), "botany isolator get_gene refused the insect morphology gene")
	TEST_ASSERT_EQUAL(disk.genes.len, 1, "botany isolator did not write the insect morphology gene to the disk")

/datum/unit_test/beekeeping_genome_setup_packets
	var/saved_ticker_state = null

/datum/unit_test/beekeeping_genome_setup_packets/start()
	saved_ticker_state = ticker.current_state
	ticker.current_state = GAME_STATE_SETTING_UP
	var/obj/item/queen_bee/bee_packet = allocate(/obj/item/queen_bee)
	var/obj/item/queen_bee/chill/chill_packet = allocate(/obj/item/queen_bee/chill)
	var/obj/item/queen_bee/hornet/hornet_packet = allocate(/obj/item/queen_bee/hornet)
	ticker.current_state = saved_ticker_state
	saved_ticker_state = null

	TEST_ASSERT_EQUAL(bee_packet.species, bees_species[BEESPECIES_NORMAL], "A normal queen packet made in setup has the wrong species")
	TEST_ASSERT_NOTNULL(bee_packet.seed, "A normal queen packet made in setup has no genome")
	TEST_ASSERT(istype(bee_packet.seed, /datum/seed/insect/bee), "A normal queen packet made in setup has the wrong genome")
	TEST_ASSERT_EQUAL(chill_packet.species, bees_species[BEESPECIES_VOX], "A chill queen packet made in setup has the wrong species")
	TEST_ASSERT_NOTNULL(chill_packet.seed, "A chill queen packet made in setup has no genome")
	TEST_ASSERT(istype(chill_packet.seed, /datum/seed/insect/chill), "A chill queen packet made in setup has the wrong genome")
	TEST_ASSERT_EQUAL(hornet_packet.species, bees_species[BEESPECIES_HORNET], "A hornet queen packet made in setup has the wrong species")
	TEST_ASSERT_NOTNULL(hornet_packet.seed, "A hornet queen packet made in setup has no genome")
	TEST_ASSERT(istype(hornet_packet.seed, /datum/seed/insect/hornet), "A hornet queen packet made in setup has the wrong genome")

/datum/unit_test/beekeeping_genome_setup_packets/Destroy()
	if(saved_ticker_state != null && ticker)
		ticker.current_state = saved_ticker_state
		saved_ticker_state = null
	return ..()

/datum/unit_test/beekeeping_genome_examine/start()
	var/datum/log/user = new
	var/obj/item/queen_bee/packet = allocate(/obj/item/queen_bee)
	packet.examine_genome(user)
	TEST_ASSERT(findtext(user.log, "queen inside looks"), "A queen packet examine does not describe the queen")
	TEST_ASSERT(!findtext(user.log, "Plant Yield"), "A queen packet examine shows plant yield")
	TEST_ASSERT(!findtext(user.log, "Potency"), "A queen packet examine shows plant potency")

	var/datum/log/plant_log = new
	var/obj/item/seeds/tomatoseed/plant_packet = allocate(/obj/item/seeds/tomatoseed)
	plant_packet.examine_genome(plant_log)
	TEST_ASSERT(findtext(plant_log.log, "Plant Yield"), "A plant seed examine no longer shows plant yield")

/datum/unit_test/beekeeping_genome_grinder/start()
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human)
	var/obj/machinery/reagentgrinder/grinder = allocate(/obj/machinery/reagentgrinder)
	var/obj/item/queen_bee/packet = allocate(/obj/item/queen_bee)
	grinder.attackby(packet, user)
	TEST_ASSERT(packet in grinder.holdingitems, "The grinder did not accept the queen packet")
	grinder.grind()
	TEST_ASSERT_EQUAL(grinder.beaker.reagents.get_reagent_amount(ROYALJELLY), QUEEN_PACKET_ROYALJELLY, "The grinder did not turn the queen packet into royal jelly")
	TEST_ASSERT_EQUAL(grinder.beaker.reagents.get_reagent_amount(BLACKPEPPER), 0, "The grinder turned the queen packet into black pepper")

	var/obj/item/weapon/reagent_containers/glass/mortar/mortar = allocate(/obj/item/weapon/reagent_containers/glass/mortar)
	var/obj/item/queen_bee/mortar_packet = allocate(/obj/item/queen_bee)
	mortar.attackby(mortar_packet, user)
	TEST_ASSERT_EQUAL(mortar.crushable, mortar_packet, "The mortar did not accept the queen packet")
	mortar.attack_self(user)
	TEST_ASSERT_EQUAL(mortar.reagents.get_reagent_amount(ROYALJELLY), QUEEN_PACKET_ROYALJELLY, "The mortar did not grind the queen packet into royal jelly")
	TEST_ASSERT_EQUAL(mortar.reagents.get_reagent_amount(BLACKPEPPER), 0, "The mortar ground the queen packet into black pepper")

/datum/unit_test/beekeeping_genome_claypot/start()
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human)
	var/obj/structure/flora/pottedplant/claypot/pot = allocate(/obj/structure/flora/pottedplant/claypot)
	var/obj/item/queen_bee/packet = allocate(/obj/item/queen_bee)
	pot.attackby(packet, user)
	TEST_ASSERT(!(packet in pot.contents), "A queen packet was planted in a clay pot")

/datum/unit_test/beekeeping_genome_randomize_icon/start()
	for(var/type in subtypesof(/datum/seed))
		var/datum/seed/S = new type
		if(istype(S, /datum/seed/insect))
			TEST_ASSERT_NULL(S.plant_dmi, "[type] has a plant sprite")
		else
			TEST_ASSERT_NOTNULL(S.plant_dmi, "[type] has no plant sprite")
	var/datum/seed/probe = new /datum/seed
	for(var/i = 1 to BEEKEEPING_ICON_ATTEMPTS)
		probe.randomize_icon()
		TEST_ASSERT_NOTNULL(probe.plant_dmi, "randomize_icon picked a seed with no plant sprite")

/datum/unit_test/beekeeping_genome_presets/start()
	var/datum/bee/first = allocate(/datum/bee)
	var/datum/bee/second = allocate(/datum/bee)
	TEST_ASSERT(istype(first.genome, /datum/seed/insect), "A spawner-less bee has no insect genome")
	TEST_ASSERT_EQUAL(first.genome, second.genome, "Spawner-less bees do not share a genome")
	var/mob/living/simple_animal/bee/swarm = allocate(/mob/living/simple_animal/bee/swarm)
	for(var/datum/bee/B in swarm.bees)
		TEST_ASSERT_EQUAL(B.genome, first.genome, "A preset swarm bee does not share the species baseline genome")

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

#undef BEEKEEPING_ICON_ATTEMPTS
