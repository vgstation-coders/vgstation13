
////////////////////////////BEE PRESETS/////////////////////////////////////

///////////////REGULAR BEES

/mob/living/simple_animal/bee/adminSpawned/initialize(mapload)
	. = ..()
	var/datum/bee/B = new()
	addBee(B)
	update_icon()

/mob/living/simple_animal/bee/adminSpawnedQueen/initialize(mapload)
	. = ..()
	var/datum/bee/queen_bee/B = new()
	B.colonizing = 1//so it can start a colony if someone places it in an empty hive
	addBee(B)
	update_icon()

/mob/living/simple_animal/bee/adminSpawnedSwarm/initialize(mapload)
	. = ..()
	for (var/i = 1 to MAX_BEES_PER_SWARM)
		var/datum/bee/B = new()
		addBee(B,FALSE)
	updateDamage()

/mob/living/simple_animal/bee/adminSpawnedSwarm/angry/initialize(mapload)
	. = ..()
	mood_change(BEE_OUT_FOR_ENEMIES)
	update_icon()

/mob/living/simple_animal/bee/angry/initialize(mapload)
	. = ..()
	var/datum/bee/B = new()
	B.species = bees_species[BEESPECIES_NORMAL]
	B.toxic = 50
	B.damage = 2
	addBee(B)
	mood_change(BEE_OUT_FOR_ENEMIES)
	updateDamage()
	update_icon()

/mob/living/simple_animal/bee/hornetgun/initialize(mapload)
	. = ..()
	var/datum/bee/hornet/B = new()
	B.toxic = 25
	B.damage = 4
	addBee(B)
	mood_change(BEE_OUT_FOR_ENEMIES)
	updateDamage()
	update_icon()

/mob/living/simple_animal/bee/chillgun/initialize(mapload)
	. = ..()
	var/datum/bee/chill/B = new()
	B.toxic = 0
	B.damage = 0
	addBee(B)
	mood_change(BEE_OUT_FOR_PLANTS)
	updateDamage()
	update_icon()

//a swarm of angry bees, used in the Bee-iefcase
/mob/living/simple_animal/bee/swarm/initialize()
	. = ..()
	for (var/i = 1 to MAX_BEES_PER_SWARM)
		var/datum/bee/B = new()
		B.toxic = 50
		B.damage = 2
		B.wild = 1
		addBee(B,FALSE)
	mood_change(BEE_OUT_FOR_ENEMIES)
	updateDamage()

///////////////CHILL BUGS

/mob/living/simple_animal/bee/adminSpawned_chill/initialize(mapload)
	. = ..()
	var/datum/bee/chill/B = new()
	addBee(B)
	update_icon()

/mob/living/simple_animal/bee/adminSpawnedQueen_chill/initialize(mapload)
	. = ..()
	var/datum/bee/queen_bee/chill/B = new()
	B.colonizing = 1//so it can start a colony if someone places it in an empty hive
	addBee(B)
	update_icon()

/mob/living/simple_animal/bee/adminSpawnedSwarm_chill/initialize(mapload)
	. = ..()
	for (var/i = 1 to MAX_BEES_PER_SWARM)
		var/datum/bee/chill/B = new()
		addBee(B,FALSE)
	updateDamage()

///////////////HORNETS

/mob/living/simple_animal/bee/adminSpawned_hornet/initialize(mapload)
	. = ..()
	var/datum/bee/hornet/B = new()
	addBee(B)
	update_icon()

/mob/living/simple_animal/bee/adminSpawned_hornet/angry/initialize(mapload)
	. = ..()
	mood_change(BEE_OUT_FOR_ENEMIES)
	update_icon()

/mob/living/simple_animal/bee/adminSpawnedQueen_hornet/initialize(mapload)
	. = ..()
	var/datum/bee/queen_bee/hornet/B = new()
	B.colonizing = 1//so it can start a colony if someone places it in an empty hive
	addBee(B)
	update_icon()

/mob/living/simple_animal/bee/adminSpawnedSwarm_hornet/initialize(mapload)
	. = ..()
	for (var/i = 1 to MAX_BEES_PER_SWARM)
		var/datum/bee/hornet/B = new()
		B.toxic = 25
		B.damage = 4
		addBee(B,FALSE)
	mood_change(BEE_OUT_FOR_ENEMIES)
	updateDamage()
