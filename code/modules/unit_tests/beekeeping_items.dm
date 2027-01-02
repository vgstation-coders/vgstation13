/datum/unit_test/beekeeping_items
	abstract_type = /datum/unit_test/beekeeping_items

/datum/unit_test/beekeeping_items/Destroy()
	usr = null
	return ..()

/datum/unit_test/beekeeping_items/smoker_refuel/start()
	var/turf/T = get_test_turf(0, 0)
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human, T)
	var/obj/item/weapon/bee_smoker/smoker = allocate(/obj/item/weapon/bee_smoker, T)
	var/obj/item/stack/sheet/wood/planks = allocate(/obj/item/stack/sheet/wood, T, 2)
	smoker.attackby(planks, user)
	TEST_ASSERT_EQUAL(smoker.fuel, min(BEE_SMOKER_FUEL_PER_PLANK, BEE_SMOKER_MAX_FUEL), "Planks did not refuel the bee smoker.")
	TEST_ASSERT_EQUAL(planks.amount, 1, "Refuelling with a plank did not consume one plank.")
	var/obj/item/weapon/paper/paper = allocate(/obj/item/weapon/paper, T)
	smoker.fuel = 0
	smoker.attackby(paper, user)
	TEST_ASSERT(QDELETED(paper), "Paper was not consumed when refuelling the bee smoker.")
	TEST_ASSERT_EQUAL(smoker.fuel, min(BEE_SMOKER_FUEL_PER_PAPER, BEE_SMOKER_MAX_FUEL), "Paper did not refuel the bee smoker.")
	smoker.fuel = BEE_SMOKER_MAX_FUEL
	smoker.attackby(planks, user)
	TEST_ASSERT_EQUAL(planks.amount, 1, "A full bee smoker consumed a plank.")
	TEST_ASSERT_EQUAL(smoker.fuel, BEE_SMOKER_MAX_FUEL, "A full bee smoker gained fuel.")

/datum/unit_test/beekeeping_items/smoker_puff/start()
	var/turf/T = get_test_turf(4, 4)
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human, T)
	var/obj/item/weapon/bee_smoker/smoker = allocate(/obj/item/weapon/bee_smoker, T)
	smoker.fuel = BEE_SMOKER_FUEL_PER_PUFF * 3
	var/mob/living/simple_animal/bee/adminSpawnedSwarm/swarm = allocate(/mob/living/simple_animal/bee/adminSpawnedSwarm, T)
	swarm.wander = FALSE
	swarm.mood_change(BEE_OUT_FOR_ENEMIES, user)
	smoker.attack_self(user)
	TEST_ASSERT_EQUAL(smoker.fuel, BEE_SMOKER_FUEL_PER_PUFF * 2, "A puff did not spend BEE_SMOKER_FUEL_PER_PUFF.")
	sleep(world.tick_lag)
	TEST_ASSERT_NOTNULL(locate(/obj/effect/smoke) in T, "A smoker puff did not create smoke on the user's tile.")
	swarm.Life()
	TEST_ASSERT(swarm.calmed > 0, "Bee smoker smoke did not calm an angry swarm.")
	var/turf/far_turf = get_test_turf(8, 4)
	smoker.fuel = BEE_SMOKER_FUEL_PER_PUFF * 2
	smoker.afterattack(far_turf, user, FALSE)
	TEST_ASSERT_EQUAL(smoker.fuel, BEE_SMOKER_FUEL_PER_PUFF * 2, "A puff beyond BEE_SMOKER_RANGE spent fuel.")
	var/turf/range_turf = get_test_turf(6, 4)
	smoker.afterattack(range_turf, user, FALSE)
	TEST_ASSERT_EQUAL(smoker.fuel, BEE_SMOKER_FUEL_PER_PUFF, "An afterattack puff within BEE_SMOKER_RANGE did not spend fuel.")
	sleep(1)
	TEST_ASSERT_NOTNULL(locate(/obj/effect/smoke) in range_turf, "An afterattack puff did not create smoke on the target tile.")
	var/turf/blocked_turf = get_test_turf(4, 7)
	var/turf/wall_turf = get_test_turf(4, 5)
	wall_turf.ChangeTurf(/turf/simulated/wall)
	smoker.fuel = BEE_SMOKER_FUEL_PER_PUFF
	smoker.afterattack(blocked_turf, user, FALSE)
	TEST_ASSERT_EQUAL(smoker.fuel, BEE_SMOKER_FUEL_PER_PUFF, "A puff target out of view spent fuel.")
	sleep(1)
	TEST_ASSERT_NULL(locate(/obj/effect/smoke) in blocked_turf, "A puff target out of view created smoke.")
	sleep(34)

/datum/unit_test/beekeeping_items/smoker_empty/start()
	var/turf/T = get_test_turf(0, 4)
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human, T)
	var/obj/item/weapon/bee_smoker/smoker = allocate(/obj/item/weapon/bee_smoker, T)
	smoker.attack_self(user)
	smoker.afterattack(T, user, TRUE)
	TEST_ASSERT_EQUAL(smoker.fuel, 0, "An empty bee smoker gained fuel.")
	sleep(1)
	TEST_ASSERT_NULL(locate(/obj/effect/smoke) in T, "An empty bee smoker produced smoke.")

/datum/unit_test/beekeeping_items/biogen_bee_net/start()
	var/turf/T = get_test_turf(0, 0)
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human, T)
	var/obj/machinery/biogenerator/biogen = allocate(/obj/machinery/biogenerator, T)
	var/obj/item/weapon/bee_net/net = allocate(/obj/item/weapon/bee_net, T)
	net.caught_bees = list(allocate(/datum/bee), allocate(/datum/bee), allocate(/datum/bee/queen_bee))
	net.current_species = bees_species[BEESPECIES_NORMAL]
	var/resolved = biogen.attackby(net, user)
	TEST_ASSERT(resolved, "The biogenerator did not resolve a bee net attackby.")
	TEST_ASSERT_EQUAL(biogen.cpoints, CBIOMASS_PER_BEE * 2 + CBIOMASS_PER_QUEEN, "The bee net did not give the expected chitinous biomass.")
	TEST_ASSERT_EQUAL(net.caught_bees.len, 0, "The bee net was not emptied into the biogenerator.")
	TEST_ASSERT_NULL(net.current_species, "The emptied bee net kept its species.")

/datum/unit_test/beekeeping_items/biogen_chitinous_produce/start()
	var/turf/T = get_test_turf(0, 0)
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human, T)
	var/obj/machinery/biogenerator/biogen = allocate(/obj/machinery/biogenerator, T)
	biogen.stat = 0
	var/datum/seed/chitinous = SSplant.seeds["tomato"].diverge(1)
	chitinous.chitinous = TRUE
	var/obj/item/weapon/reagent_containers/food/snacks/grown/tomato/chitin_produce = allocate(/obj/item/weapon/reagent_containers/food/snacks/grown/tomato, biogen)
	chitin_produce.seed = chitinous
	chitin_produce.reagents.clear_reagents()
	chitin_produce.reagents.add_reagent(NUTRIMENT, 5)
	var/obj/item/weapon/reagent_containers/food/snacks/grown/tomato/normal_produce = allocate(/obj/item/weapon/reagent_containers/food/snacks/grown/tomato, biogen)
	normal_produce.seed = SSplant.seeds["tomato"]
	normal_produce.reagents.clear_reagents()
	normal_produce.reagents.add_reagent(NUTRIMENT, 5)
	usr = user
	biogen.activate()
	usr = null
	var/expected = 5 * biogen.biomass_coefficient
	TEST_ASSERT_EQUAL(round(biogen.cpoints, 0.01), round(expected, 0.01), "Chitinous produce did not give chitinous biomass.")
	TEST_ASSERT_EQUAL(round(biogen.points, 0.01), round(expected, 0.01), "Normal produce did not give biomass.")

/datum/unit_test/beekeeping_items/biogen_exchange/start()
	var/obj/machinery/biogenerator/biogen = allocate(/obj/machinery/biogenerator, get_test_turf(0, 0))
	biogen.points = CBIOMASS_EXCHANGE_CHUNK * CBIOMASS_EXCHANGE_RATIO
	var/starting_points = biogen.points
	TEST_ASSERT(biogen.exchange_biomass(TRUE), "Converting biomass into chitinous biomass failed.")
	TEST_ASSERT_EQUAL(biogen.cpoints, CBIOMASS_EXCHANGE_CHUNK, "Biomass to chitinous biomass gave the wrong amount.")
	TEST_ASSERT_EQUAL(biogen.points, starting_points - CBIOMASS_EXCHANGE_CHUNK * CBIOMASS_EXCHANGE_RATIO, "Biomass to chitinous biomass lost or gained biomass.")
	TEST_ASSERT(biogen.exchange_biomass(FALSE), "Converting chitinous biomass into biomass failed.")
	TEST_ASSERT_EQUAL(biogen.cpoints, 0, "Chitinous biomass to biomass left chitinous biomass.")
	TEST_ASSERT_EQUAL(biogen.points, starting_points, "The two conversions were not lossless.")
	biogen.points = CBIOMASS_EXCHANGE_CHUNK * CBIOMASS_EXCHANGE_RATIO
	biogen.cpoints = 0
	biogen.processing = 1
	TEST_ASSERT(!biogen.exchange_biomass(TRUE), "Biomass conversion succeeded while the biogenerator was processing.")
	TEST_ASSERT_EQUAL(biogen.points, CBIOMASS_EXCHANGE_CHUNK * CBIOMASS_EXCHANGE_RATIO, "A processing conversion changed biomass.")
	TEST_ASSERT_EQUAL(biogen.cpoints, 0, "A processing conversion changed chitinous biomass.")
	biogen.processing = 0

/datum/unit_test/beekeeping_items/biogen_cbiomass_recipe/start()
	var/turf/T = get_test_turf(0, 0)
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human, T)
	var/obj/machinery/biogenerator/biogen = allocate(/obj/machinery/biogenerator, T)
	biogen.stat = 0
	var/list/recipe_ids = list("apitoxin", "chitosan", "bee_net_cbiomass", "bee_smoker")
	for(var/id in recipe_ids)
		var/datum/biogen_recipe/recipe = biogen.recipes[id]
		TEST_ASSERT_NOTNULL(recipe, "The biogenerator is missing the chitinous recipe [id].")
		TEST_ASSERT(recipe.uses_cbiomass, "The chitinous recipe [id] does not use chitinous biomass.")
		TEST_ASSERT_EQUAL(recipe.category, "Chitinous", "The chitinous recipe [id] is in the wrong category.")
	var/datum/biogen_recipe/apitoxin = biogen.recipes["apitoxin"]
	biogen.cpoints = apitoxin.cost + 10
	var/starting_cpoints = biogen.cpoints
	biogen.points = 100
	usr = user
	var/created = biogen.create_product("apitoxin", 1)
	usr = null
	TEST_ASSERT(created, "The biogenerator did not create the chitinous apitoxin recipe.")
	TEST_ASSERT_EQUAL(biogen.cpoints, starting_cpoints - apitoxin.cost, "The chitinous recipe did not spend chitinous biomass.")
	TEST_ASSERT_EQUAL(biogen.points, 100, "The chitinous recipe spent ordinary biomass.")
	TEST_ASSERT_EQUAL(round(biogen.beaker.reagents.get_reagent_amount(APITOXIN), 0.1), round(apitoxin.amount_per_unit, 0.1), "The chitinous apitoxin recipe produced the wrong amount.")

/datum/unit_test/beekeeping_items/langstroth_recipe/start()
	var/datum/stack_recipe/langstroth_recipe = null
	for(var/entry in wood_recipes)
		if(istype(entry, /datum/stack_recipe))
			var/datum/stack_recipe/R = entry
			if(R.result_type == /obj/item/apiary/langstroth)
				langstroth_recipe = R
				break
	TEST_ASSERT_NOTNULL(langstroth_recipe, "No wood stack recipe produces a Langstroth hive.")
	TEST_ASSERT_EQUAL(langstroth_recipe.req_amount, LANGSTROTH_WOOD_COST, "The Langstroth recipe does not consume LANGSTROTH_WOOD_COST wood.")
	TEST_ASSERT_EQUAL(langstroth_recipe.other_reqs[/obj/item/stack/sheet/plasteel], LANGSTROTH_PLASTEEL_COST, "The Langstroth recipe does not require LANGSTROTH_PLASTEEL_COST plasteel.")

/datum/unit_test/beekeeping_items/langstroth_harvest_eggs/start()
	var/turf/T = get_test_turf(0, 0)
	var/obj/machinery/apiary/langstroth/hive = allocate(/obj/machinery/apiary/langstroth, T)
	hive.species = bees_species[BEESPECIES_NORMAL]
	var/datum/seed/genome = beekeeping_test_genome()
	hive.set_genome(genome)
	hive.reagents.add_reagent(HONEY, 50)
	for(var/i = 1 to LANGSTROTH_EGGS_PER_HARVEST + 3)
		hive.brood.Add(new /datum/bee_brood(BEE_BROOD_STAGES * genome.maturation, TRUE))
	hive.harvest_honeycombs()
	TEST_ASSERT_EQUAL(hive.brood.len, 3, "Harvesting a Langstroth hive did not remove LANGSTROTH_EGGS_PER_HARVEST brood entries.")
	var/obj/item/stack/bee_eggs/eggs = locate(/obj/item/stack/bee_eggs) in T
	TEST_ASSERT_NOTNULL(eggs, "A Langstroth harvest did not yield bee eggs.")
	TEST_ASSERT_EQUAL(eggs.amount, LANGSTROTH_EGGS_PER_HARVEST, "A Langstroth harvest yielded the wrong number of bee eggs.")
	TEST_ASSERT_EQUAL(eggs.genome, genome, "Harvested bee eggs do not remember the hive genome.")

/datum/unit_test/beekeeping_items/langstroth_eggs_into_apiary/start()
	var/turf/T = get_test_turf(0, 0)
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human, T)
	var/datum/seed/genome_a = beekeeping_test_genome()
	genome_a.name = "line a"
	var/datum/seed/genome_b = beekeeping_test_genome()
	genome_b.name = "line b"
	var/obj/machinery/apiary/hive = allocate(/obj/machinery/apiary, T)
	hive.species = bees_species[BEESPECIES_NORMAL]
	hive.set_genome(genome_a)
	hive.queen_bees_inside = 1
	var/obj/item/stack/bee_eggs/matching = allocate(/obj/item/stack/bee_eggs, T, 3, genome_a)
	hive.attackby(matching, user)
	TEST_ASSERT_EQUAL(hive.brood.len, 3, "Matching bee eggs were not added to the brood.")
	for(var/datum/bee_brood/stage in hive.brood)
		TEST_ASSERT_EQUAL(stage.time, BEE_BROOD_STAGES * genome_a.maturation, "Added bee eggs have the wrong brood maturation.")
	TEST_ASSERT_EQUAL(matching.amount, 0, "Inserting matching bee eggs did not consume them.")
	var/obj/item/stack/bee_eggs/different = allocate(/obj/item/stack/bee_eggs, T, 2, genome_b)
	hive.attackby(different, user)
	TEST_ASSERT_EQUAL(hive.brood.len, 3, "Bee eggs from a different colony line were accepted.")
	TEST_ASSERT_EQUAL(different.amount, 2, "Refused bee eggs were consumed.")

	var/obj/machinery/apiary/queenless = allocate(/obj/machinery/apiary, get_test_turf(2, 0))
	queenless.species = bees_species[BEESPECIES_NORMAL]
	queenless.set_genome(genome_a)
	var/obj/item/stack/bee_eggs/queenless_eggs = allocate(/obj/item/stack/bee_eggs, get_test_turf(2, 0), 2, genome_a)
	queenless.attackby(queenless_eggs, user)
	TEST_ASSERT_EQUAL(queenless.brood.len, 0, "A queenless hive accepted bee eggs.")
	TEST_ASSERT_EQUAL(queenless_eggs.amount, 2, "A queenless hive consumed bee eggs.")

	var/obj/machinery/apiary/crowded = allocate(/obj/machinery/apiary, get_test_turf(4, 0))
	crowded.species = bees_species[BEESPECIES_NORMAL]
	crowded.set_genome(genome_a)
	crowded.queen_bees_inside = 1
	crowded.worker_bees_inside = MAX_BEES_PER_HIVE/2 - 1
	var/obj/item/stack/bee_eggs/crowded_eggs = allocate(/obj/item/stack/bee_eggs, get_test_turf(4, 0), 5, genome_a)
	crowded.attackby(crowded_eggs, user)
	TEST_ASSERT_EQUAL(crowded.brood.len, 1, "A hive accepted eggs beyond its brood cap.")
	TEST_ASSERT_EQUAL(crowded_eggs.amount, 4, "The hive consumed eggs it had no room for.")

/datum/unit_test/beekeeping_items/bee_eggs_merge/start()
	var/turf/T = get_test_turf(0, 0)
	var/datum/seed/genome_a = beekeeping_test_genome()
	genome_a.name = "line a"
	var/datum/seed/genome_b = beekeeping_test_genome()
	genome_b.name = "line b"
	var/obj/item/stack/bee_eggs/first = allocate(/obj/item/stack/bee_eggs, T, 5, genome_a)
	var/obj/item/stack/bee_eggs/second = allocate(/obj/item/stack/bee_eggs, T, 3, genome_a)
	var/obj/item/stack/bee_eggs/other = allocate(/obj/item/stack/bee_eggs, T, 4, genome_b)
	first.merge(second)
	TEST_ASSERT_EQUAL(second.amount, 8, "Stacks of bee eggs from the same genome did not merge.")
	TEST_ASSERT_EQUAL(first.amount, 0, "The emptied bee egg stack kept its eggs after merging.")
	first = allocate(/obj/item/stack/bee_eggs, T, 5, genome_a)
	first.merge(other)
	TEST_ASSERT_EQUAL(first.amount, 5, "Bee eggs from a different genome merged.")
	TEST_ASSERT_EQUAL(other.amount, 4, "Bee eggs from a different genome were consumed by merging.")
	var/obj/item/stack/bee_eggs/new_line_a = allocate(/obj/item/stack/bee_eggs, T, 2, beekeeping_test_genome())
	var/obj/item/stack/bee_eggs/new_line_b = allocate(/obj/item/stack/bee_eggs, T, 2, beekeeping_test_genome())
	new_line_a.merge(new_line_b)
	TEST_ASSERT_EQUAL(new_line_b.amount, 2, "Bee eggs from different unregistered genome lines merged.")

/datum/unit_test/beekeeping_items/bee_eggs_grind/start()
	var/turf/T = get_test_turf(0, 0)
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human, T)
	var/obj/machinery/reagentgrinder/grinder = allocate(/obj/machinery/reagentgrinder, T)
	var/datum/seed/genome = beekeeping_test_genome()
	var/obj/item/stack/bee_eggs/eggs = allocate(/obj/item/stack/bee_eggs, T, 2, genome)
	grinder.attackby(eggs, user)
	TEST_ASSERT(eggs in grinder.holdingitems, "The grinder did not accept bee eggs.")
	grinder.grind()
	TEST_ASSERT_EQUAL(round(grinder.beaker.reagents.get_reagent_amount(NUTRIMENT), 0.1), round(BEE_EGG_NUTRIMENT * 2, 0.1), "Bee eggs did not grind into the expected nutriment.")
	TEST_ASSERT(QDELETED(eggs), "Grinding bee eggs did not consume the stack.")

	var/obj/item/weapon/reagent_containers/glass/mortar/mortar = allocate(/obj/item/weapon/reagent_containers/glass/mortar, get_test_turf(2, 0))
	var/obj/item/stack/bee_eggs/mortar_eggs = allocate(/obj/item/stack/bee_eggs, get_test_turf(2, 0), 2, genome)
	mortar.attackby(mortar_eggs, user)
	TEST_ASSERT_EQUAL(mortar.crushable.type, /obj/item/stack/bee_eggs, "The mortar did not accept a bee egg.")
	TEST_ASSERT_EQUAL(mortar_eggs.amount, 1, "The mortar took more than one egg from the stack.")
	var/datum/log/egg_log = new
	mortar.attack_self(egg_log)
	TEST_ASSERT_EQUAL(round(mortar.reagents.get_reagent_amount(NUTRIMENT), 0.1), round(BEE_EGG_NUTRIMENT, 0.1), "The mortar did not grind a bee egg into the expected nutriment.")
	TEST_ASSERT(findtext(egg_log.log, "crush an egg into the mortar"), "The mortar gave no in-character message when grinding one egg, saw \"[egg_log.log]\".")
	mortar.attackby(mortar_eggs, user)
	mortar.attack_self(egg_log)
	TEST_ASSERT_EQUAL(round(mortar.reagents.get_reagent_amount(NUTRIMENT), 0.1), round(BEE_EGG_NUTRIMENT * 2, 0.1), "The mortar did not grind the second egg one use at a time.")

/datum/unit_test/beekeeping_items/bluespace_net/start()
	var/turf/T = get_test_turf(0, 0)
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human, T)
	var/obj/item/weapon/bee_net/bluespace/net = allocate(/obj/item/weapon/bee_net/bluespace, T)
	TEST_ASSERT_NULL(net.capacity, "The bluespace bug net still has a capacity limit.")
	net.current_species = bees_species[BEESPECIES_NORMAL]
	var/preloaded = MAX_BEES_PER_NET + 5
	for(var/i = 1 to preloaded)
		net.caught_bees += allocate(/datum/bee)
	var/mob/living/simple_animal/bee/adminSpawnedSwarm/swarm = allocate(/mob/living/simple_animal/bee/adminSpawnedSwarm, T)
	var/swarm_count = swarm.bees.len
	swarm.get_wet()
	net.afterattack(swarm, user, TRUE)
	TEST_ASSERT(net.caught_bees.len > MAX_BEES_PER_NET, "The bluespace bug net did not hold more than MAX_BEES_PER_NET bees.")
	TEST_ASSERT(QDELETED(swarm), "A wet swarm was not caught by the bluespace bug net.")
	var/expected_total = preloaded + swarm_count
	usr = user
	net.empty_bees()
	usr = null
	var/released_once = min(expected_total, BEE_NET_MAX_RELEASE_SWARMS * MAX_BEES_PER_SWARM)
	TEST_ASSERT_EQUAL(net.caught_bees.len, expected_total - released_once, "One release action did not leave the excess bees in the net.")
	TEST_ASSERT_NOTNULL(net.current_species, "The net forgot its species while bees remained inside.")
	var/total_released = 0
	var/largest_swarm = 0
	var/swarm_mobs = 0
	for(var/mob/living/simple_animal/bee/B in T)
		swarm_mobs++
		total_released += B.bees.len
		largest_swarm = max(largest_swarm, B.bees.len)
	TEST_ASSERT_EQUAL(swarm_mobs, BEE_NET_MAX_RELEASE_SWARMS, "One release action spawned the wrong number of swarms.")
	TEST_ASSERT_EQUAL(total_released, released_once, "One release action released the wrong number of bees.")
	TEST_ASSERT(largest_swarm <= MAX_BEES_PER_SWARM, "Releasing the bluespace bug net made a swarm larger than MAX_BEES_PER_SWARM.")
	var/release_actions = 1
	while(net.caught_bees.len > 0 && release_actions < 10)
		usr = user
		net.empty_bees()
		usr = null
		release_actions++
	TEST_ASSERT_EQUAL(net.caught_bees.len, 0, "Repeated releases did not empty the bluespace bug net.")
	TEST_ASSERT_NULL(net.current_species, "The emptied bluespace bug net kept its species.")
	total_released = 0
	largest_swarm = 0
	for(var/mob/living/simple_animal/bee/B in T)
		total_released += B.bees.len
		largest_swarm = max(largest_swarm, B.bees.len)
	TEST_ASSERT_EQUAL(total_released, expected_total, "Releasing the bluespace bug net did not release all its bees.")
	TEST_ASSERT(largest_swarm <= MAX_BEES_PER_SWARM, "Releasing the bluespace bug net made a swarm larger than MAX_BEES_PER_SWARM.")

	var/turf/base_turf = get_test_turf(0, 4)
	var/mob/living/carbon/human/base_user = allocate(/mob/living/carbon/human, base_turf)
	var/obj/item/weapon/bee_net/base_net = allocate(/obj/item/weapon/bee_net, base_turf)
	base_net.current_species = bees_species[BEESPECIES_NORMAL]
	for(var/i = 1 to BEE_NET_MAX_RELEASE_SWARMS * MAX_BEES_PER_SWARM + 5)
		base_net.caught_bees += allocate(/datum/bee)
	usr = base_user
	base_net.empty_bees()
	usr = null
	TEST_ASSERT_EQUAL(base_net.caught_bees.len, 5, "The regular bug net did not stop releasing after BEE_NET_MAX_RELEASE_SWARMS swarms.")
	TEST_ASSERT_EQUAL(base_net.current_species, bees_species[BEESPECIES_NORMAL], "The regular bug net forgot its species while bees remained.")

	var/datum/design/bluespace_bee_net/design = allocate(/datum/design/bluespace_bee_net)
	TEST_ASSERT_EQUAL(design.req_tech[Tc_BLUESPACE], 3, "The bluespace bug net design does not require bluespace 3.")
	TEST_ASSERT_EQUAL(design.build_path, /obj/item/weapon/bee_net/bluespace, "The bluespace bug net design builds the wrong path.")
	TEST_ASSERT(design.build_type & PROTOLATHE, "The bluespace bug net design is not a protolathe design.")
	TEST_ASSERT(design.materials[MAT_PLASMA] && design.materials[MAT_DIAMOND], "The bluespace bug net design does not use bluespace materials.")

/datum/unit_test/beekeeping_items/beekeeping_icon_states_exist/start()
	var/obj/item/stack/bee_eggs/eggs = allocate(/obj/item/stack/bee_eggs)
	var/obj/item/weapon/reagent_containers/food/snacks/wasp_larva/larva = allocate(/obj/item/weapon/reagent_containers/food/snacks/wasp_larva)
	var/obj/item/weapon/bee_smoker/smoker = allocate(/obj/item/weapon/bee_smoker)
	var/obj/item/apiary/langstroth/kit = allocate(/obj/item/apiary/langstroth)
	var/obj/machinery/apiary/langstroth/hive = allocate(/obj/machinery/apiary/langstroth)
	for(var/obj/O in list(eggs, larva, smoker, kit, hive))
		TEST_ASSERT(O.icon_state in icon_states(O.icon), "[O.type] uses icon state \"[O.icon_state]\", which is missing from [O.icon].")
	TEST_ASSERT_NULL(eggs.color, "Bee eggs are tinted instead of using their own art.")
	TEST_ASSERT_NULL(larva.color, "Wasp larva are tinted instead of using their own art.")
	var/list/held_icons = list(smoker.inhand_states["left_hand"], smoker.inhand_states["right_hand"])
	for(var/held_icon in held_icons)
		TEST_ASSERT(smoker.item_state in icon_states(held_icon), "The bee smoker item state \"[smoker.item_state]\" is missing from [held_icon].")
	var/list/hive_states = list("[hive.apiary_icon]-anchored", "[hive.apiary_icon]_honey_1", "[hive.apiary_icon]_honey_2", "[hive.apiary_icon]_honey_3")
	for(var/hive_state in hive_states)
		TEST_ASSERT(hive_state in icon_states(hive.icon), "The Langstroth hive is missing the icon state \"[hive_state]\".")

/datum/unit_test/beekeeping_items/mapped_queen_packet
	var/saved_ticker_state = null
	var/saved_obj_initialized = null

/datum/unit_test/beekeeping_items/mapped_queen_packet/start()
	saved_ticker_state = ticker.current_state
	saved_obj_initialized = SSobj.initialized
	ticker.current_state = GAME_STATE_PREGAME
	SSobj.initialized = FALSE
	var/obj/item/queen_bee/chill/mapped = allocate(/obj/item/queen_bee/chill)
	ticker.current_state = saved_ticker_state
	SSobj.initialized = saved_obj_initialized
	saved_ticker_state = null
	saved_obj_initialized = null
	TEST_ASSERT(~mapped.flags & ATOM_INITIALIZED, "A queen packet made at map load initialized itself, so object setup skips it.")
	mapped.initialize()
	TEST_ASSERT_EQUAL(mapped.species, bees_species[BEESPECIES_VOX], "A mapped chill bug queen packet did not get its species from object setup.")
	TEST_ASSERT_NOTNULL(mapped.seed, "A mapped queen packet did not get a genome from object setup.")

/datum/unit_test/beekeeping_items/mapped_queen_packet/Destroy()
	if(!isnull(saved_ticker_state) && ticker)
		ticker.current_state = saved_ticker_state
	if(!isnull(saved_obj_initialized) && SSobj)
		SSobj.initialized = saved_obj_initialized
	return ..()

/datum/unit_test/beekeeping_items/ligneous_comb_and_nest/start()
	var/turf/T = get_test_turf(0, 0)
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human, T)
	var/obj/machinery/apiary/hive = allocate(/obj/machinery/apiary, T)
	hive.species = bees_species[BEESPECIES_HORNET]
	var/datum/seed/hornet_genome = SSplant.seeds["hornet"]
	hive.set_genome(hornet_genome)
	hive.reagents.add_reagent(HONEY, 50)
	hive.harvest_honeycombs()
	var/obj/item/weapon/reagent_containers/food/snacks/honeycomb/comb = locate(/obj/item/weapon/reagent_containers/food/snacks/honeycomb) in T
	TEST_ASSERT_NOTNULL(comb, "A ligneous hornet hive did not produce a honeycomb.")
	TEST_ASSERT_EQUAL(comb.genome, hornet_genome, "A harvested ligneous honeycomb has no genome reference.")
	var/obj/item/tool/wrench/wrench = allocate(/obj/item/tool/wrench, T)
	comb.attackby(wrench, user)
	TEST_ASSERT(!QDELETED(comb), "A wrench cut a ligneous honeycomb.")
	TEST_ASSERT_NULL(locate(/obj/item/stack/sheet/wood) in T, "A wrench made planks from a ligneous honeycomb.")
	var/obj/item/weapon/hatchet/hatchet = allocate(/obj/item/weapon/hatchet, T)
	comb.attackby(hatchet, user)
	TEST_ASSERT(QDELETED(comb), "A hatchet did not cut a ligneous honeycomb.")
	var/obj/item/stack/sheet/wood/comb_planks = locate(/obj/item/stack/sheet/wood) in T
	TEST_ASSERT_NOTNULL(comb_planks, "A hatchet made no wooden planks from a ligneous honeycomb.")
	TEST_ASSERT_EQUAL(comb_planks.amount, LIGNEOUS_COMB_WOOD, "A ligneous honeycomb made the wrong number of wooden planks.")

	var/obj/item/weapon/reagent_containers/food/snacks/honeycomb/knife_comb = allocate(/obj/item/weapon/reagent_containers/food/snacks/honeycomb, T)
	knife_comb.genome = hornet_genome
	var/obj/item/weapon/kitchen/utensil/knife/knife = allocate(/obj/item/weapon/kitchen/utensil/knife, T)
	knife_comb.attackby(knife, user)
	TEST_ASSERT(QDELETED(knife_comb), "A knife did not cut a ligneous honeycomb.")
	comb_planks = locate(/obj/item/stack/sheet/wood) in T
	TEST_ASSERT_EQUAL(comb_planks.amount, LIGNEOUS_COMB_WOOD * 2, "Cutting a second ligneous honeycomb did not add its planks to the stack.")

	var/obj/item/weapon/reagent_containers/food/snacks/honeycomb/plain_comb = allocate(/obj/item/weapon/reagent_containers/food/snacks/honeycomb, T)
	plain_comb.genome = SSplant.seeds["honeybee"]
	plain_comb.attackby(hatchet, user)
	TEST_ASSERT(!QDELETED(plain_comb), "A hatchet cut a non-ligneous honeycomb into planks.")

	var/turf/N = get_test_turf(2, 0)
	var/obj/machinery/apiary/wild/wild = allocate(/obj/machinery/apiary/wild, N)
	var/datum/bee/queen_bee/hornet/wild_queen = new()
	wild_queen.genome = hornet_genome
	wild.enterHive(wild_queen)
	wild.health = 0
	wild.updateHealth()
	var/obj/item/stack/sheet/wood/nest_planks = locate(/obj/item/stack/sheet/wood) in N
	TEST_ASSERT_NOTNULL(nest_planks, "A wild nest built by a ligneous queen dropped no wooden planks.")
	TEST_ASSERT_EQUAL(nest_planks.amount, LIGNEOUS_NEST_WOOD, "A wild ligneous nest dropped the wrong number of wooden planks.")

	var/turf/B = get_test_turf(4, 0)
	var/obj/machinery/apiary/wild/plain_wild = allocate(/obj/machinery/apiary/wild, B)
	var/datum/bee/queen_bee/plain_queen = new()
	plain_queen.genome = SSplant.seeds["honeybee"]
	plain_wild.enterHive(plain_queen)
	plain_wild.health = 0
	plain_wild.updateHealth()
	TEST_ASSERT_NULL(locate(/obj/item/stack/sheet/wood) in B, "A non-ligneous wild nest dropped wooden planks.")

/datum/unit_test/beekeeping_items/poppy_pretzel_queen_packet/start()
	var/obj/machinery/microwave/microwave = allocate(/obj/machinery/microwave)
	var/datum/recipe/poppypretzel/recipe = new()
	var/obj/item/queen_bee/packet = allocate(/obj/item/queen_bee, microwave)
	allocate(/obj/item/seeds/poppyseed, microwave)
	allocate(/obj/item/weapon/reagent_containers/food/snacks/egg, microwave)
	microwave.reagents.add_reagent(FLOUR, 5)
	TEST_ASSERT_EQUAL(recipe.check_items(microwave), -1, "A queen packet did not count as an extra item in the poppy pretzel recipe.")
	TEST_ASSERT_NULL(select_recipe(list(recipe), microwave), "The poppy pretzel recipe matched with a queen packet in the microwave.")
	TEST_ASSERT(!QDELETED(packet), "A refused poppy pretzel recipe consumed the queen packet.")
	packet.forceMove(get_turf(microwave))
	TEST_ASSERT_EQUAL(select_recipe(list(recipe), microwave), recipe, "The poppy pretzel recipe did not match once the queen packet was removed.")
