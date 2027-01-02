
var/bees_count = 0

/datum/bee_brood
	var/time = 0
	var/fed = FALSE
	var/starve = 0

/datum/bee_brood/New(var/remaining, var/is_fed = FALSE)
	time = remaining
	fed = is_fed

/datum/bee
	var/mob/living/simple_animal/bee/mob = null
	var/obj/machinery/apiary/home = null
	var/damage = 1//the brute damage dealt by a sting. Set when leaving the hive (spawning).
	var/toxic = 0//the extra toxic damage dealt by a sting. Set when leaving the hive (spawning).
	var/health = 10
	var/maxHealth = 10
	var/list/pollens = list()//flowers (seed_datums) that were pollinated by that bee
	var/datum/seed/last_pollen = null
	var/last_pollen_time = 0
	var/intent = BEE_ROAMING
	var/fatigue = 0//increases after a successful pollination or when searching for flowers in vain
	var/bored = 0//increases when searching for enemies in vain
	var/exhaustion = 0//increases when roaming without a queen
	var/corpse = /obj/effect/decal/cleanable/bee
	var/toxins = 0
	var/datum/bee_species/species = null
	var/species_key = BEESPECIES_NORMAL
	var/datum/seed/genome = null
	var/spent = 0
	var/wild = 0//will keep being angry whenever not calmed
	var/birth = 0
	var/datum/reagent/blood/carried_blood = null
	var/carried_meat = 0
	var/cbiomass = CBIOMASS_PER_BEE

//When a bee leaves the hive, it takes on the hive's damage and toxic values
/datum/bee/New(var/obj/machinery/apiary/spawner = null)
	..()
	birth = world.time
	if(!bees_species[BEESPECIES_NORMAL])
		initialize_beespecies()
	bees_count++
	species = bees_species[species_key]
	if (spawner)
		home = spawner
		damage = spawner.damage
		toxic = spawner.toxic
		if(!spawner.genome)
			spawner.set_genome(new species.genome_type)
		genome = spawner.genome
	else
		if(!species.baseline_genome)
			species.baseline_genome = new species.genome_type
		genome = species.baseline_genome

/datum/bee/proc/can_sting()
	return !spent

/datum/bee/proc/on_sting()
	if(genome && genome.ligneous)
		return
	spent = world.time

/datum/bee/proc/get_sting_brute(var/damage_coef)
	return (damage / 2) * damage_coef

//call to make bees go look out for plants
/datum/bee/proc/goPollinate()
	intent = BEE_OUT_FOR_PLANTS
	mob.intent_change = 1

//call to make bees go look out for kills. angry bees are red-eyed.
/datum/bee/proc/angerAt(var/mob/M = null)
	if (intent == BEE_SWARM)
		return
	intent = BEE_OUT_FOR_ENEMIES
	mob.target = M
	mob.target_turf = get_turf(M)
	mob.intent_change = 1

//call to make bees go home. Hive-less bees never calm down
/datum/bee/proc/homeCall()
	if (home)
		intent = BEE_HEADING_HOME
		mob.intent_change = 1
	else
		fatigue = 0
		bored = 0
		intent = BEE_ROAMING
		mob.intent_change = 1

/datum/bee/proc/death(var/gibbed = FALSE)
	if (mob)
		var/turf/mob_turf = get_turf(mob)
		var/obj/effect/decal/cleanable/bee/existing = null
		if(mob_turf)
			for(var/obj/effect/decal/cleanable/bee/other in mob_turf)
				existing = other
				break
		var/obj/effect/decal/cleanable/bee/decal = new corpse(mob_turf)
		if(genome && genome.teleporting)
			if(QDELETED(decal))
				if(existing && !QDELETED(existing))
					existing.teleporting = TRUE
			else
				decal.teleporting = TRUE
	qdel(src)

/datum/bee/Destroy()
	bees_count--
	if (mob)
		mob.bees.Remove(src)
		mob = null
	if (home)
		home.bees_outside_hive -= src
		home = null
	carried_blood = null
	carried_meat = 0
	..()

//QUEEN BEE
/datum/bee/queen_bee
	health = 15
	maxHealth = 15
	corpse = /obj/effect/decal/cleanable/bee/queen_bee
	cbiomass = CBIOMASS_PER_QUEEN
	var/colonizing = 0
	var/searching = 0//only attempt building our own hive once we've searched for a while already.
	var/rival_leave_time = 0

/datum/bee/queen_bee/can_sting()
	return ..() && prob(BEE_QUEEN_STING_CHANCE)

/datum/bee/queen_bee/on_sting()
	return

/datum/bee/queen_bee/get_sting_brute(var/damage_coef)
	return BEE_QUEEN_STING_DAMAGE

/datum/bee/queen_bee/proc/setHome(var/obj/machinery/apiary/A)
	intent = BEE_SWARM
	colonizing = 1
	mob.destination = A
	mob.intent_change = 1

/proc/initialize_beespecies()
	for(var/x in typesof(/datum/bee_species))
		var/datum/bee_species/species = new x
		bees_species[species.common_name] = species
