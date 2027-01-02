//Beekeeping 3.0 on 07/20/2017 by Deity Link

#define TIME_TO_POLLINATE	4//how long (in seconds) will a bee remain on a plant before moving to the next one
#define DURATION_OF_POLLINATION	8//how long (in seconds) will the plant be enhanced by the bees (starts as soon as the bees begin pollination)
#define FATIGUE_PER_POLLINATIONS	4//how much extra fatigue does the bee receive from performing a successful pollination (if set to 0, the bee won't stop until there are no more flowers in range)
#define FATIGUE_TO_RETURN	20//once reached, the bee will head back to its hive

#define BOREDOM_TO_RETURN	30//once reached, the bee will head back to its hive

#define EXHAUSTION_TO_DIE	300//once reached, the bee will begin to die

var/bee_mobs_count = 0

//Lingering effects that affect bees: smoke calms, water wets, holy water calms.
var/list/bee_calmers = list(
	/obj/effect/decal/chemical_puff,
	/obj/effect/smoke,
	/obj/effect/water,
	/obj/effect/foam,
	)

var/list/bee_carnivore_prey = list(
	/mob/living/simple_animal/hostile/giant_spider/spiderling,
	/mob/living/simple_animal/cockroach,
	/mob/living/simple_animal/cricket,
	/mob/living/simple_animal/hostile/retaliate/creatinecricket,
	)

/mob/living/simple_animal/bee
	name = "swarm of bees"
	icon = 'icons/obj/apiary_bees_etc.dmi'
	icon_state = "bees1"
	icon_dead = "bee_dead"

	mob_property_flags = MOB_SWARM
	size = SIZE_TINY
	can_butcher = 0

	var/intent_change = 0//if set to 1, the bee mob will check if it should split based on its bee datums' intents
	var/intent = BEE_ROAMING//this controls the bee's current behaviour
	var/atom/destination = null
	var/list/bees = list()
	var/mob/target = null
	var/turf/target_turf = null
	var/current_poison_damage = 0
	var/obj/machinery/apiary/home = null
	var/calmed = 0
	var/wet_until = 0
	var/next_cuddle = 0
	var/next_thorny_message = 0
	var/heat_slowdown_fraction = 0
	var/light_erratic_chance = 0
	var/mob/fast_walk_target = null
	var/fast_walk_lag = 0
	var/fast_walk_last_moved = 0
	var/hunt_scan_cooldown = 0
	var/next_bluespace_teleport = 0
	var/pollinating = 0
	var/obj/machinery/portable_atmospherics/hydroponics/target_plant = null
	var/list/visited_plants = list()
	var/datum/bee_species/bee_species = null
	var/turf/building = null
	var/sorting = 0
	pass_flags = PASSTABLE | PASSRAILING
	turns_per_move = 6
	density = 0
	gender = PLURAL

	// Allow final solutions.
	min_oxy = 5
	max_oxy = 0
	min_tox = 0
	max_tox = 1
	min_co2 = 0
	max_co2 = 5
	min_n2 = 0
	max_n2 = 0
	minbodytemp = 0
	maxbodytemp = 360
	heat_damage_per_tick = 0
	cold_damage_per_tick = 0

	holder_type = null //Can't pick BEES up!
	flying = 1
	meat_type = 0

	held_items = list()

	blooded = FALSE // certainly not enough blood there to matter

	var/single_direction = TRUE

/mob/living/simple_animal/bee/Move(NewLoc, Dir = 0, step_x = 0, step_y = 0, glide_size_override = 0)
	if(light_erratic_chance && prob(light_erratic_chance))
		var/list/open_turfs = list()
		for(var/step_dir in alldirs)
			var/turf/candidate = get_step(src, step_dir)
			if(candidate && !is_blocked_turf(candidate) && check_path_to(src, candidate, 1))
				open_turfs += candidate
		while(open_turfs.len)
			var/turf/erratic_turf = pick(open_turfs)
			open_turfs -= erratic_turf
			if(turf_has_lit_campfire(erratic_turf))
				roast()
				return FALSE
			if(is_wet())
				return FALSE
			. = ..(erratic_turf, get_dir(src, erratic_turf), step_x, step_y, glide_size_override)
			if(.)
				if(single_direction)
					dir = SOUTH
				return .
	if(isturf(NewLoc) && turf_has_lit_campfire(NewLoc))
		roast()
		return FALSE
	if(is_wet())
		return FALSE
	. = ..()
	if(single_direction)
		dir = SOUTH
	return .

///////////////////////////////Basic Procs//////////////////////////////////

/mob/living/simple_animal/bee/New(loc, var/obj/machinery/apiary/new_home)
	..()
	bee_mobs_count++
	home = new_home

/mob/living/simple_animal/bee/proc/is_wet()
	return world.time < wet_until

/mob/living/simple_animal/bee/proc/get_wet()
	if(!is_wet())
		visible_message("<span class='warning'>\The [src] drops to the ground, soaked and dripping.</span>")
		transform = matrix().Turn(BEE_WET_TURN_ANGLE)
		flying = FALSE
	walk(src, 0)
	fast_walk_target = null
	fast_walk_lag = 0
	fast_walk_last_moved = 0
	wander = FALSE
	wet_until = world.time + BEE_WET_DURATION

/mob/living/simple_animal/bee/proc/roast()
	var/roast_damage = 0
	for(var/datum/bee/B in bees)
		roast_damage += B.health
	visible_message("<span class='danger'>\The [src] flies into the flames and is burnt to a crisp!</span>")
	adjustBruteLoss(roast_damage, TRUE)

/mob/living/simple_animal/bee/proc/turf_has_lit_campfire(turf/T)
	if(!T)
		return FALSE
	for(var/obj/machinery/space_heater/campfire/C in T)
		if(C.is_lit())
			return TRUE
	return FALSE

/mob/living/simple_animal/bee/proc/move_towards(var/atom/target)
	if(!target || is_wet())
		return
	var/heat_multiplier = get_heat_slowdown_multiplier()
	if(heat_multiplier > 1 && prob((1 - 1 / heat_multiplier) * 100))
		return
	var/turf/here = get_turf(src)
	var/turf/goal = get_turf(target)
	if(!here || !goal)
		return
	var/turf/next = get_step_towards(here, goal)
	if(!next)
		return
	if(!turf_has_lit_campfire(next))
		step_to(src, goal)
		return
	var/best_dist = get_dist(here, goal)
	var/best_dir = 0
	for(var/dir in alldirs)
		var/turf/candidate = get_step(here, dir)
		if(!candidate || turf_has_lit_campfire(candidate))
			continue
		var/candidate_dist = get_dist(candidate, goal)
		if(candidate_dist < best_dist || (!best_dir && candidate_dist == best_dist))
			best_dist = candidate_dist
			best_dir = dir
	if(best_dir)
		step(src, best_dir)

/mob/living/simple_animal/bee/proc/crush_bees(var/count)
	for(var/i = 1 to count)
		if(!bees.len)
			break
		var/datum/bee/B = pick(bees)
		B.death()
	if(!bees.len)
		qdel(src)
	else
		updateDamage()

/mob/living/simple_animal/bee/proc/get_swarm_genome()
	if(!bees || !bees.len)
		return null
	var/datum/bee/B = bees[1]
	return B.genome

/mob/living/simple_animal/bee/proc/is_carnivorous()
	var/datum/seed/genome = get_swarm_genome()
	if(!genome)
		return FALSE
	return genome.voracious == VORACIOUS_CARNIVOROUS && !genome.tranquil

/mob/living/simple_animal/bee/proc/is_foreign_swarm(var/mob/living/simple_animal/bee/other)
	if(!istype(other) || other == src)
		return FALSE
	var/datum/seed/own_genome = get_swarm_genome()
	var/datum/seed/other_genome = other.get_swarm_genome()
	if(!own_genome || !other_genome)
		return FALSE
	return !own_genome.same_line(other_genome)

/mob/living/simple_animal/bee/proc/is_hunt_target(var/mob/living/L)
	if(!istype(L) || L == src || L.stat == DEAD)
		return FALSE
	if(istype(L, /mob/living/simple_animal/bee))
		var/mob/living/simple_animal/bee/other = L
		return is_foreign_swarm(other)
	return is_type_in_list(L, bee_carnivore_prey)

/mob/living/simple_animal/bee/proc/get_endurance_damage_multiplier()
	var/datum/seed/genome = get_swarm_genome()
	if(!genome)
		return 1
	var/endurance = clamp(genome.endurance, BEE_ENDURANCE_MIN, BEE_ENDURANCE_MAX)
	return 2 ** ((BEE_ENDURANCE_REFERENCE - endurance) / BEE_ENDURANCE_HALVING)

/mob/living/simple_animal/bee/proc/get_heat_slowdown_multiplier()
	return 1 + heat_slowdown_fraction * (BEE_HEAT_SLOWDOWN_FACTOR - 1)

/mob/living/simple_animal/bee/proc/get_toxin_affinity()
	var/datum/seed/genome = get_swarm_genome()
	if(!genome)
		return BEE_TOX_AFFINITY_MIN
	return clamp(genome.toxin_affinity, BEE_TOX_AFFINITY_MIN, BEE_TOX_AFFINITY_MAX)

/mob/living/simple_animal/bee/proc/kill_bee_fraction(var/fraction)
	if(fraction <= 0 || !bees.len)
		return
	var/kill_count = fraction * bees.len
	var/rounded = floor(kill_count + BEE_KILL_ROUNDING_EPSILON)
	var/partial = kill_count - rounded
	if(partial > BEE_KILL_ROUNDING_EPSILON && prob(partial * 100))
		rounded++
	if(rounded > 0)
		crush_bees(rounded)

/mob/living/simple_animal/bee/proc/apply_water()
	if(!is_wet())
		var/affinity = get_toxin_affinity()
		if(affinity > BEE_TOX_AFFINITY_MID)
			kill_bee_fraction((affinity - BEE_TOX_AFFINITY_MID) / (BEE_TOX_AFFINITY_MAX - BEE_TOX_AFFINITY_MID))
			if(QDELETED(src))
				return
	get_wet()


/mob/living/simple_animal/bee/Destroy()
	walk(src, 0) //walk_to holds a ref even after the function returns so it needs to be canceled manually
	apiary_reservation -= src //we may have been added by reserve_apiary() and not yet removed by its spawn(300) (lmao)
	bee_mobs_count--
	if(home)
		for (var/datum/bee/B in bees)
			home.bees_outside_hive -= B
		home = null
	destination = null
	target = null
	fast_walk_target = null
	fast_walk_lag = 0
	fast_walk_last_moved = 0
	target_turf = null
	target_plant = null
	building = null
	for (var/datum/bee/B in bees)
		qdel(B)//it'll get removed from the bees list in the datum's Destroy() proc.
	bees.len = 0
	visited_plants.len = 0
	..()

/mob/living/simple_animal/bee/death(var/gibbed = FALSE)
	..(gibbed)
	qdel(src)

/mob/living/simple_animal/bee/gib(var/animation = 0, var/meat = 1)
	if(status_flags & BUDDHAMODE)
		adjustBruteLoss(200, TRUE)
		return
	death(1)
	monkeyizing = 1
	canmove = 0
	icon = null
	invisibility = 101

	dead_mob_list -= src

	qdel(src)

/mob/living/simple_animal/bee/Cross(atom/movable/mover, turf/target, height=1.5, air_group = 0)
	if(istype(mover, /obj/item/projectile) && !istype(mover, /obj/item/projectile/bullet/beegun))

		//Projectiles are more likely to hit if there are many bees in the swarm
		if (prob(min(100,bees.len * 4)))
			return 0
	return 1

/mob/living/simple_animal/bee/Crossed(atom/movable/AM)
	. = ..()
	if(ishuman(AM))
		var/mob/living/carbon/human/H = AM
		if(H.on_foot())
			var/thorny_count = 0
			var/max_potency = 0
			for(var/datum/bee/B in bees)
				if(B.genome && B.genome.thorny && !B.genome.tranquil)
					thorny_count++
					max_potency = max(max_potency, B.genome.potency)
			if(thorny_count && !H.check_body_part_coverage(FEET))
				var/datum/organ/external/affecting = H.get_organ(pick(LIMB_LEFT_FOOT, LIMB_RIGHT_FOOT))
				if(affecting && affecting.is_organic())
					var/damage = min(BEE_THORNY_DAMAGE_MAX, BEE_THORNY_DAMAGE_BASE * thorny_count * (max_potency / INSECT_GENOME_POTENCY))
					if(damage > 0)
						affecting.take_damage(damage, 0, 0, "bee thorns")
						H.UpdateDamageIcon()
						if(world.time >= next_thorny_message)
							next_thorny_message = world.time + BEE_THORNY_MESSAGE_COOLDOWN
							to_chat(H, "<span class='danger'>You step on \the [src]'s sharp thorns!</span>")
		if(is_wet())
			H.visible_message("<span class='danger'>\The [H] tramples the sodden bees underfoot!</span>", "<span class='warning'>You trample the wet bees underfoot!</span>")
			crush_bees(BEE_WET_CRUSH_COUNT)

/mob/living/simple_animal/bee/examine(mob/user)
	..()
	var/weak = 0
	for(var/datum/bee/B in bees)
		if(B.spent)
			weak++
	if(weak)
		to_chat(user, "<span class='warning'>[weak] of them [weak == 1 ? "is" : "are"] flying weakly.</span>")
	if(get_toxin_affinity() == BEE_TOX_AFFINITY_MID)
		to_chat(user, "<span class='info'>They look oddly waterproof.</span>")

//DEALING WITH DAMAGE
/mob/living/simple_animal/bee/attackby(var/obj/item/O as obj, var/mob/user as mob)
	user.delayNextAttack(8)
	if (istype(O,/obj/item/weapon/bee_net)) return
	if (user.is_pacified(VIOLENCE_DEFAULT,src)) return
	if(O.force)
		var/damage = O.force
		if (O.damtype == HALLOSS)
			damage = 0
		if (O.damtype == BURN)
			adjustFireLoss(damage)
		else
			adjustBruteLoss(damage)
		user.visible_message("<span class='danger'>[src] has been attacked with [O] by [user]. </span>")
		panic_attack(user)

/mob/living/simple_animal/bee/hitby(AM as mob|obj)
	. = ..()
	if(.)
		return
	visible_message("<span class='warning'>\The [src] was hit by \the [AM].</span>", 1)
	var/mob/M = null
	if (ismob(AM))
		M = AM
	panic_attack(M)

/mob/living/simple_animal/bee/bullet_act(var/obj/item/projectile/P)
	. = ..()
	if(P && P.firer)
		panic_attack(P.firer)

/mob/living/simple_animal/bee/ex_act(severity)
	switch(severity)
		if (1)
			qdel(src)
		if (2)
			adjustBruteLoss(100, TRUE)
		if (3)
			adjustBruteLoss(20, TRUE)

/mob/living/simple_animal/bee/nuke_act()
	//first of all, we don't want more bees to come out of a hive that got nuked (for now at least)
	if (home && home.z == z)
		home.queen_bees_inside = 0
		home.worker_bees_inside = 0
		home.brood.Cut()
		for(var/datum/bee/B in home.foreign_workers)
			qdel(B)
		home.foreign_workers.Cut()
		for(var/datum/bee/queen_bee/Q in home.rival_queens)
			qdel(Q)
		home.rival_queens.Cut()
		home.next_foreign_worker_leave = 0

	//this may or may not kill them all, but it'll at least spawn a good amount of bee corpses
	adjustBruteLoss(100, TRUE)

	//cleanup
	if (src)
		qdel(src)

/mob/living/simple_animal/bee/reagent_act(id, method, volume)
	if(isDead())
		return

	.=..()

	switch(id)
		if(TOXIN)
			visible_message("<span class='danger'>The bees stop moving...</span>")
			adjustBruteLoss(rand(40,110), TRUE) //Kills 4-11 bees. Maximum bees per swarm 20.
			panic_attack() //Bees don't know who is responsible, but they'll get mad at everyone!
		if(INSECTICIDE)
			var/affinity = get_toxin_affinity()
			if(affinity < BEE_TOX_AFFINITY_MID)
				visible_message("<span class='danger'>The bees writhe in agony before falling to the floor, dead.</span>")
				kill_bee_fraction((BEE_TOX_AFFINITY_MID - affinity) / (BEE_TOX_AFFINITY_MAX - BEE_TOX_AFFINITY_MID))
			else
				get_wet()
			if(!QDELETED(src))
				panic_attack()

/mob/living/simple_animal/bee/unarmed_attacked(mob/living/attacker, damage, damage_type, zone)
	..()
	panic_attack(attacker)

/mob/living/simple_animal/bee/attack_paw(var/mob/M)
	..()
	panic_attack(M)

/mob/living/simple_animal/bee/attack_alien(var/mob/M)
	..()
	panic_attack(M)

/mob/living/simple_animal/bee/kick_act(mob/living/carbon/human/H)
	if(is_wet())
		H.visible_message("<span class='danger'>\The [H] stomps on the sodden bees!</span>", "<span class='warning'>You stomp on the sodden bees!</span>")
		crush_bees(BEE_WET_STOMP_COUNT)
		return
	if(prob(10))
		..()

	panic_attack(H)

/mob/living/simple_animal/bee/bite_act(mob/living/carbon/human/H)
	if(prob(10))
		..()

	panic_attack(H)

/mob/living/simple_animal/bee/proc/distribute_bee_damage(var/amount)
	while (amount > 0 && bees.len)
		var/datum/bee/B = pick(bees)
		if (B.health > amount)
			B.health -= amount
			amount = 0
		else
			amount -= B.health
			B.death()

	if (bees.len <= 0)
		qdel(src)
	updateDamage()

/mob/living/simple_animal/bee/adjustBruteLoss(var/amount, var/ignore_endurance = FALSE)
	if(status_flags & GODMODE)
		return 0
	if(amount <= 0)
		return 0
	if(!ignore_endurance)
		amount *= get_endurance_damage_multiplier()
	distribute_bee_damage(amount)

/mob/living/simple_animal/bee/adjustFireLoss(var/amount)
	amount = get_fire_loss_after_modifiers(amount)
	if(isnull(amount) || amount <= 0)
		return 0
	amount *= get_endurance_damage_multiplier()
	distribute_bee_damage(amount)

/mob/living/simple_animal/bee/adjustOxyLoss(var/damage)
	if(damage > 0)
		damage *= get_endurance_damage_multiplier()
	return ..()

/mob/living/simple_animal/bee/handle_environment(var/datum/gas_mixture/environment)
	var/atmos_suitable = ..()
	if(!bees || !bees.len)
		return
	var/datum/seed/genome = get_swarm_genome()
	if(!genome)
		return
	var/damage_conditions = 0
	if(environment)
		if(atmos_suitable && check_environment_susceptibility())
			var/missing_gas = FALSE
			if(genome.consume_gasses && genome.consume_gasses.len)
				for(var/gas in genome.consume_gasses)
					if(environment.molar_density(gas) < BEE_GAS_MIN_PRESSURE / CELL_VOLUME)
						missing_gas = TRUE
						if(gas == GAS_OXYGEN)
							oxygen_alert = 1
						break
				if(!missing_gas && (GAS_OXYGEN in genome.consume_gasses))
					oxygen_alert = 0
			if(missing_gas)
				adjustOxyLoss(unsuitable_atmos_damage)
		if(environment.total_moles > 0)
			var/air_changed = FALSE
			if(genome.consume_gasses && genome.consume_gasses.len)
				var/consume_mult = genome.gas_absorb ? 2 : 1
				for(var/gas in genome.consume_gasses)
					var/amount = min(environment[gas], genome.consume_gasses[gas] * bees.len * BEE_GAS_EXCHANGE_SCALE * consume_mult)
					if(amount > 0)
						environment.adjust_gas(gas, -amount, FALSE)
						air_changed = TRUE
			if(genome.exude_gasses && genome.exude_gasses.len)
				for(var/gas in genome.exude_gasses)
					var/amount = genome.exude_gasses[gas] * bees.len * BEE_GAS_EXCHANGE_SCALE
					if(amount > 0)
						environment.adjust_gas(gas, amount, FALSE)
						air_changed = TRUE
			if(air_changed)
				environment.update_values()
			if(genome.alter_temp && abs(environment.temperature - genome.ideal_heat) > genome.heat_tolerance)
				var/energy_cap = genome.potency * bees.len * BEE_TEMP_ENERGY_SCALE
				var/energy_change = clamp(environment.get_thermal_energy_change(genome.ideal_heat), -energy_cap, energy_cap)
				if(energy_change)
					environment.add_thermal_energy(energy_change)
					environment.update_values()
		var/temperature_distance = abs(environment.temperature - genome.ideal_heat)
		if(!genome.temperature_tolerated(environment))
			damage_conditions++
		var/comfort_limit = genome.heat_tolerance * BEE_HEAT_COMFORT_FRACTION
		if(temperature_distance > comfort_limit)
			var/edge_span = genome.heat_tolerance - comfort_limit
			heat_slowdown_fraction = edge_span > 0 ? clamp((temperature_distance - comfort_limit) / edge_span, 0, 1) : 1
		else
			heat_slowdown_fraction = 0
		if(!genome.pressure_tolerated(environment))
			damage_conditions++
	else
		heat_slowdown_fraction = 0
	var/turf/T = get_turf(src)
	var/light_level = BEE_LIGHT_LEVEL_DEFAULT
	if(T && T.dynamic_lighting)
		light_level = T.get_lumcount() * BEE_LIGHT_LEVEL_MAX
	var/light_excess = abs(light_level - genome.ideal_light) - genome.light_tolerance
	if(light_excess > 0)
		light_erratic_chance = min(BEE_LIGHT_ERRATIC_MAX_CHANCE, light_excess / BEE_LIGHT_LEVEL_MAX * BEE_LIGHT_ERRATIC_MAX_CHANCE)
	else
		light_erratic_chance = 0
	if(damage_conditions)
		adjustBruteLoss(BEE_ENVIRONMENT_DAMAGE * bees.len * damage_conditions)


////////////////////////////////LIFE////////////////////////////////////////

/mob/living/simple_animal/bee/Life()
	if(timestopped)
		return 0
	if(wet_until && !is_wet())
		wet_until = 0
		transform = matrix()
		flying = TRUE
		visible_message("<span class='notice'>\The [src] dries off and takes flight again.</span>")
	if(isturf(loc) && turf_has_lit_campfire(loc))
		roast()
		return
	if(is_wet())
		walk(src, 0)
		fast_walk_target = null
		fast_walk_lag = 0
		fast_walk_last_moved = 0
		wander = FALSE
	..()
	if (!bees || bees.len <= 0)
		qdel(src)
		return
	if (!bee_species.slow && !target && !is_wet())
		walk(src,0)
		fast_walk_target = null
		fast_walk_lag = 0
		fast_walk_last_moved = 0
	if(stat == DEAD)
		death()
		return
	//Taking damage from high toxicity
	if (((current_poison_damage - bees.len)/bees.len*100) > bee_species.toxic_threshold_death)
		if (prob((((current_poison_damage - bees.len)/bees.len*100)-50)*2))
			adjustBruteLoss(3, TRUE)
		if (bees.len <= 0)
			return

	var/bee_died = FALSE
	for(var/i = bees.len, i >= 1, i--)
		var/datum/bee/B = bees[i]
		if(!istype(B, /datum/bee/queen_bee) && B.genome && world.time > B.birth + B.genome.lifespan * BEE_LIFESPAN_UNIT)
			B.death()
			bee_died = TRUE
			continue
		if(B.spent && world.time >= B.spent + BEE_STING_DEATH_DELAY)
			B.death()
			bee_died = TRUE
	if(!bees.len)
		qdel(src)
		return
	if(bee_died)
		updateDamage()

	for(var/obj/effect/check_effect in loc)
		if(!is_type_in_list(check_effect, bee_calmers))
			continue
		if(istype(check_effect, /obj/effect/smoke))
			calming()
		if(check_effect.reagents)
			if(check_effect.reagents.has_reagent(WATER))
				apply_water()
				if(QDELETED(src))
					return
			if(check_effect.reagents.has_reagent(HOLYWATER))
				calming()

	if((intent == BEE_ROAMING || intent == BEE_OUT_FOR_PLANTS) && world.time >= next_cuddle)
		for(var/mob/living/carbon/human/H in range(1, src))
			if(H.stat == DEAD)
				continue
			if(prob(CHILL_CUDDLE_CHANCE) && bee_species.cuddle(H))
				next_cuddle = world.time + CHILL_CUDDLE_COOLDOWN
			break

	if(is_wet())
		return

	if (calmed > 0)
		calmed--
		//Calmed bees will split apart until there's no more than 5 bee per swarm.
		if(target)
			target = null
		if(bees.len > 5)
			//calm down and spread out a little
			var/list/bees_to_split = list()
			for (var/datum/bee/B in bees)
				if (bees_to_split.len == 0 || prob(33))
					bees_to_split += B
					if (bees_to_split.len >= 5)
						break
			step_rand(SplitSwarm(bees_to_split,intent))

		if (!calmed)//wild bees will re-become angry right away
			for (var/datum/bee/B in bees)
				if (B.wild)
					if (B.home && B.home.campfire_calms())
						B.intent = BEE_HEADING_HOME
					else
						B.intent = BEE_OUT_FOR_ENEMIES
					intent_change = TRUE

	//A change of intent has been detected among the swarm so we'll split up if needed and re-assess our current main intent
	if (intent_change)
		UpdateIntent()

	//Making noise
	if(prob(1))
		if(prob(50))
			src.visible_message("<span class='notice'>[pick("Buzzzz.","Hmmmmm.","Bzzz.")]</span>")
		playsound(src, 'sound/effects/bees.ogg', min(20 * bees.len, 100), 1)


	var/carnivorous = is_carnivorous()
	if(carnivorous)
		for(var/mob/living/simple_animal/bee/other in loc)
			if(QDELETED(other) || other == src)
				continue
			if(is_foreign_swarm(other))
				other.crush_bees(BEE_CARNIVORE_BEES_EATEN)

	//If there are other bee mobs on our tile we might group up with them
	for(var/mob/living/simple_animal/bee/B_mob in src.loc)
		if(B_mob == src || QDELETED(B_mob))
			continue
		//bees don't mix with bees from other hives
		if(B_mob.home != home)
			continue
		//or other species
		if(B_mob.bee_species != bee_species)
			continue
		if(is_foreign_swarm(B_mob) && (carnivorous || B_mob.is_carnivorous()))
			continue
		//no more than 20 bees per swarm to avoid people abusing their damage
		if(bees.len + B_mob.bees.len > MAX_BEES_PER_SWARM)
			continue
		//angry bees will drag other bees along with them
		if(intent == BEE_OUT_FOR_ENEMIES)
			if((prob(10) && B_mob.intent == BEE_OUT_FOR_PLANTS) || (prob(60) && B_mob.intent == BEE_OUT_FOR_ENEMIES))
				MergeSwarms(B_mob)
		else if((intent == BEE_BUILDING) || (prob(30) && intent != BEE_OUT_FOR_ENEMIES && pollinating <= 0  && B_mob.pollinating <= 0 && intent == B_mob.intent))
			MergeSwarms(B_mob)

	//We might also randomly split up, with increased chance the more bees in the swarm
	if(bees.len > 1 && pollinating <= 0 && prob(bees.len*2) && intent != BEE_SWARM && intent != BEE_BUILDING && intent != BEE_HEADING_HOME)
		var/queen = 0
		for (var/single_B in bees)
			if (istype(single_B,/datum/bee/queen_bee))
				queen = 1
				break
		if (intent != BEE_ROAMING || !queen)//homeless bees spread out if there's no queen among them
			step_rand(SplitSwarm(list(pick(bees)),intent))

	var/mob/living/hunt_target = null
	if(carnivorous && (intent == BEE_ROAMING || intent == BEE_OUT_FOR_PLANTS))
		if(target && (target in view(src, BEE_HUNT_RANGE)) && is_hunt_target(target) && target.stat != DEAD)
			hunt_target = target
		else if(!hunt_scan_cooldown)
			hunt_scan_cooldown = BEE_HUNT_SCAN_INTERVAL - 1
			var/list/prey = list()
			for(var/mob/living/L in view(src, BEE_HUNT_RANGE))
				if(is_hunt_target(L))
					prey += L
			if(prey.len)
				hunt_target = pick(prey)
				target = hunt_target
			else if(target && target.stat == DEAD)
				target = null
		else
			hunt_scan_cooldown--

	if(!bee_species.slow && target)
		if(fast_walk_target && last_moved == fast_walk_last_moved)
			fast_walk_target = null
			fast_walk_lag = 0
		fast_walk_last_moved = last_moved

	///////// Combat ! ////////

	if(intent == BEE_OUT_FOR_ENEMIES)
		target_turf = null
		if(target && (target in view(src,7)) && target.stat != DEAD)//making sure that we still have our target in sight and breathing
			target_turf = get_turf(target)
			wander = 0
		else//no target? let's find one!
			FindTarget()

		var/teleported = FALSE
		if(target && target_turf && !is_wet())
			var/datum/seed/bluespace_genome = get_swarm_genome()
			if(bluespace_genome && bluespace_genome.teleporting && world.time >= next_bluespace_teleport)
				next_bluespace_teleport = world.time + BEE_BLUESPACE_COOLDOWN
				var/precise_fraction = clamp(bluespace_genome.potency / BEE_BLUESPACE_PRECISE_POTENCY, 0, 1)
				var/scatter_radius = max(1, (1 - precise_fraction) * BEE_BLUESPACE_MAX_SCATTER)
				var/scan_range = ceil(scatter_radius)
				var/list/visible_turfs = list()
				for(var/turf/visible in view(scan_range, target_turf))
					visible_turfs[visible] = TRUE
				var/list/landing_turfs = list()
				for(var/turf/landing in range(scan_range, target_turf))
					if(landing == target_turf || get_dist(landing, target_turf) > scatter_radius)
						continue
					if(!visible_turfs[landing])
						continue
					if((landing.turf_flags & NOJAUNT) || istype(landing, /turf/unsimulated/wall/supermatter))
						continue
					if(landing.get_virtual_z() != target_turf.get_virtual_z())
						continue
					if(is_blocked_turf(landing) || turf_has_lit_campfire(landing))
						continue
					var/datum/gas_mixture/landing_air = landing.return_air()
					if(!landing_air || landing_air.total_moles <= 0)
						continue
					landing_turfs += landing
				if(landing_turfs.len)
					var/turf/chosen_landing = pick(landing_turfs)
					if(do_teleport(src, chosen_landing))
						teleported = TRUE
						visible_message("<span class='warning'>\The [src] blinks through blue-space!</span>")

		if(target_turf)//got a target? let's move toward them now.
			if(!teleported)
				MoveToTarget()

			if(loc == target_turf)
				wander = 1

		//Attacking our current target if it's adjacent
		if(target in view(src,1))
			AttackTarget()

		//bees out for enemies eventually get bored and go back home
		for (var/datum/bee/B in bees)
			if (!B.wild)//unless they're "wild"!
				B.bored++
				if (B.bored > BOREDOM_TO_RETURN)
					if (B.home)
						B.homeCall()

	//////////// Pollinating ! //////////

	if(intent == BEE_OUT_FOR_PLANTS && !hunt_target)
		if (pollinating <= 0)//not yet pollinating
			target_turf = null
			if(target_plant && (target_plant in view(src,7)))
				target_turf = get_turf(target_plant)
				wander = 0
			else
				var/list/nearbyPlants = list()
				var/datum/seed/forage_genome = get_swarm_genome()
				for(var/obj/machinery/portable_atmospherics/hydroponics/H in view(src,2))//small search radius to more easily control which plants may the bees harvest pollen from
					if (!H.dead && H.seed && !H.closed_system && (!forage_genome || forage_genome.air_tolerated(H.loc.return_air())))
						nearbyPlants += H
				nearbyPlants -= visited_plants
				if (nearbyPlants.len > 0)
					target_plant = pick(nearbyPlants)
				else
					for (var/datum/bee/B in bees)
						B.fatigue++
						if (B.fatigue > FATIGUE_TO_RETURN)
							B.homeCall()
			if(target_turf)
				if (calmed <= 0)
					var/turf/loc_old = loc
					move_towards(target_turf)
					if (loc == loc_old)//our path is blocked for whatever reason
						for (var/datum/bee/B in bees)
							B.fatigue++
							if (B.fatigue > FATIGUE_TO_RETURN)
								B.homeCall()
				if(loc == target_turf)
					add_plants(list(target_plant))
					pollinating = TIME_TO_POLLINATE
					target_plant.pollination = DURATION_OF_POLLINATION//technically the plant gets the benefits immediately
		else if (pollinating > 0)//currently pollinating
			pollinating--
			if (pollinating == 0)
				for (var/datum/bee/B in bees)
					B.pollens += target_plant.seed
					B.last_pollen = target_plant.seed
					B.last_pollen_time = world.time
					B.toxins += target_plant.get_toxinlevel()
					B.fatigue += FATIGUE_PER_POLLINATIONS
					if (B.fatigue > FATIGUE_TO_RETURN)
						B.homeCall()
				if(target_plant)
					var/datum/seed/pollinating_genome = get_swarm_genome()
					if(pollinating_genome && pollinating_genome.voracious >= VORACIOUS_EATER && !pollinating_genome.tranquil)
						target_plant.add_pestlevel(-BEE_VORACIOUS_PEST_EAT)
						target_plant.add_weedlevel(-BEE_VORACIOUS_WEED_EAT)
				target_plant = null
				wander = 1

//////////////// Going Home ! ////////////////////

	if(intent == BEE_HEADING_HOME || intent == BEE_SWARM)
		wander = 0
		target_turf = get_turf(home)
		if(target_turf)
			if(src.loc == target_turf)
				if (!home.species || bee_species == home.species || locate(/datum/bee/queen_bee) in bees)
					var/list/arriving = bees.Copy()
					for(var/datum/bee/queen_bee/Q in arriving)
						home.enterHive(Q)
					var/skipped = FALSE
					for(var/datum/bee/B in arriving)
						if(istype(B, /datum/bee/queen_bee))
							continue
						if(home && home.species && home.species != B.species)
							skipped = TRUE
							continue
						home.enterHive(B)
					if(skipped)
						home = null
						mood_change(BEE_ROAMING)
					else
						qdel(src)
				else
					visible_message("<span class='notice'>A swarm has lost its way.</span>")
					home = null
					mood_change(BEE_ROAMING)
			if (calmed <= 0)
				move_towards(target_turf)
		else
			visible_message("<span class='notice'>A swarm has lost its way.</span>")
			home = null
			mood_change(BEE_ROAMING)

//////////////// Being Homeless ! ////////////////////

	if(intent == BEE_ROAMING)
		wander = hunt_target ? 0 : 1
		for (var/datum/bee/B in bees)
			B.home = null
		home = null
		//if there's a queen among us, let's gather a following
		var/datum/bee/queen_bee/queen = null
		var/list/queen_list = list()
		for (var/D in bees)
			if (istype(D,/datum/bee/queen_bee))
				queen_list.Add(D)
				queen = D
		if (queen)//a queen being part of the swarm will keep it alive indefinitely
			if (bees.len < MAX_BEES_PER_SWARM)
				var/turf/T = get_turf(loc)
				for(var/mob/living/simple_animal/bee/B in range(src,3))
					if (bee_species == B.bee_species && B.intent == BEE_ROAMING && B.loc != T)
						B.move_towards(T)//come closer, the GROUPING segment above should take care of the merging after a moment.

			var/min_build_bees = BEE_EXILE_WORKERS + 1
			if (queen.genome && queen.genome.spread == PLANT_SPREAD_VINE)
				min_build_bees = BEE_VINE_EXILE_WORKERS + 1
			if (!hunt_target && bees.len >= min_build_bees)
			//once there's enough of us, let's find a new home
				for(var/obj/machinery/apiary/A in range(src,3))
					if (exile_swarm(A))
						mood_change(BEE_SWARM,null,A)
						A.reserve_apiary(src)
						queen.colonizing = 1
						update_icon()
						return

				for (var/datum/bee/queen_bee/QB in queen_list)
					QB.searching++
					if (QB.searching>60)
						//and if there isn't any decent home nearby (after searching for a while)...let's build one!
						var/list/available_turfs = list()
						for (var/turf/simulated/floor/T in range(src,2))
							if(!T.has_dense_content() && !(locate(/obj/structure/wild_apiary) in T))
								available_turfs.Add(T)
						if (available_turfs.len>0)
							building = pick(available_turfs)
							if (building)
								mood_change(BEE_BUILDING)
						break


		else//swarms without a queen will eventually die of exhaustion, unless they're hornets or the produce of infestations
			for (var/datum/bee/B in bees)
				if (!B.wild)
					B.exhaustion++
					if (B.exhaustion > EXHAUSTION_TO_DIE)
						adjustBruteLoss(1)

		if (intent == BEE_ROAMING && home && home.loc)
			mood_change(BEE_HEADING_HOME)


	//BUILDING A WILD APIARY
	if(intent == BEE_BUILDING)
		wander = 0
		var/datum/bee/queen_bee/queen = null
		for (var/D in bees)
			if (istype(D,/datum/bee/queen_bee))
				queen = D
		if(queen && building)
			if (bees.len < MAX_BEES_PER_SWARM)//Gathering some more volunteers.
				var/turf/T = get_turf(loc)
				for(var/mob/living/simple_animal/bee/B in range(src,3))
					if (bee_species == B.bee_species && B.intent == BEE_ROAMING && B.loc != T)
						B.move_towards(T)

			if (building != loc)
				move_towards(building)
			else
				var/obj/structure/wild_apiary/W = locate() in building
				if (W)
					W.work()
				else
					new /obj/structure/wild_apiary(loc,bee_species.prefix)
		else
			mood_change(BEE_ROAMING)

	if(hunt_target && !is_wet())
		if(QDELETED(hunt_target))
			target = null
		else
			var/turf/hunt_turf = get_turf(hunt_target)
			target_turf = hunt_turf
			if(istype(hunt_target, /mob/living/simple_animal/bee))
				if(hunt_turf && hunt_turf != get_turf(src))
					MoveToTarget()
			else
				if(!Adjacent(hunt_target))
					MoveToTarget()
				if(Adjacent(hunt_target))
					AttackTarget()

	update_icon()

///////////////////////////Custom Procs//////////////////////////////////

//Adds a previously created bee datum to our swarm
/mob/living/simple_animal/bee/proc/addBee(var/datum/bee/B,var/update = TRUE)
	bees.Add(B)
	B.mob = src
	home = B.home
	if (!bee_species)
		bee_species = B.species
		min_oxy = 0
		max_oxy = bee_species.max_oxy
		min_tox = bee_species.min_tox
		max_tox = bee_species.max_tox
		min_co2 = bee_species.min_co2
		max_co2 = bee_species.max_co2
		max_n2 = bee_species.max_n2
		var/datum/seed/genome = B.genome
		if(genome)
			minbodytemp = genome.ideal_heat - genome.heat_tolerance
			maxbodytemp = genome.ideal_heat + genome.heat_tolerance
	if (update)
		updateDamage()

/mob/living/simple_animal/bee/proc/get_sting_damage(var/list/stingers)
	if(!stingers || !stingers.len)
		return list(0, 0)
	var/brute = 0
	var/toxic = 0
	for (var/datum/bee/BEE in stingers)
		brute += BEE.get_sting_brute(bee_species.damage_coef)
		toxic += BEE.toxic
	var/poison = (stingers.len + (toxic/stingers.len)/100)*bee_species.toxic_coef
	return list(brute, poison)

//updates our damage values and our appearance
/mob/living/simple_animal/bee/proc/updateDamage()
	if (bees.len <= 0)
		return

	var/list/damage = get_sting_damage(bees)
	current_poison_damage = damage[2]//1 regular bee = 1 tox; 20 regular bees = 20 tox; 20 intoxicated(100 toxic) bees = 40 tox;
	update_icon()

//sends all nearby bees too attack an aggressor
/mob/living/simple_animal/bee/proc/panic_attack(mob/damagesource)
	var/datum/seed/swarm_genome = get_swarm_genome()
	if (swarm_genome && swarm_genome.tranquil)
		return
	if (!bee_species.angery)
		return
	if (home && home.campfire_calms())
		return

	for(var/mob/living/simple_animal/bee/B in range(src,3))
		if (B.intent == BEE_SWARM || B.intent == BEE_BUILDING || B.calmed > 0)
			continue
		//only their friends from the same apiary will answer their call. homeless bees will also help each others.
		if (B.home == home)//incidentally this also means ourselves
			B.mood_change(BEE_OUT_FOR_ENEMIES,damagesource)

//adding a plant to the list of already-pollinated plants so we don't go there again
/mob/living/simple_animal/bee/proc/add_plants(var/list/new_plants)
	if(!new_plants || new_plants.len <= 0)
		return
	for (var/obj/machinery/portable_atmospherics/hydroponics/new_plant in new_plants)
		if (!(new_plant in visited_plants))
			visited_plants += new_plant

//merges the other swarm's bees into ours
/mob/living/simple_animal/bee/proc/MergeSwarms(var/mob/living/simple_animal/bee/other_swarm)
	if(is_wet() || other_swarm.is_wet())
		return
	for (var/datum/bee/B in other_swarm.bees)
		addBee(B)
	other_swarm.bees = list()
	add_plants(other_swarm.visited_plants)
	if(!target)
		target = other_swarm.target
	if(!faction)
		faction = other_swarm.faction
	qdel(other_swarm)
	updateDamage()

//create a new swarm from some of our bees (that were previously selected)
/mob/living/simple_animal/bee/proc/SplitSwarm(var/list/bees_to_split = list(), var/new_intent = BEE_ROAMING)
	if (bees_to_split.len <= 0)
		return
	var/mob/living/simple_animal/bee/new_swarm = new /mob/living/simple_animal/bee(get_turf(src))
	for (var/datum/bee/B in bees_to_split)
		new_swarm.addBee(B)
		bees.Remove(B)
		new_swarm.calmed = calmed
		new_swarm.home = home
		new_swarm.intent = new_intent
		new_swarm.target = target
		new_swarm.add_plants(visited_plants)
		new_swarm.faction = faction
		new_swarm.updateDamage()
	updateDamage()
	return new_swarm

//forget our previous target and try to find a new one
/mob/living/simple_animal/bee/proc/FindTarget()
	target = null
	var/list/nearbyMobs = list()
	for(var/mob/living/L in view(src,7))
		if (L == src)
			continue
		if (L.flags & INVULNERABLE)
			continue
		if(istype(L, /mob/living/simple_animal/bee))
			continue
		if(istype(L, /mob/living/silicon/robot/mommi)) //Do not bully the crab
			continue
		if(istype(L, /mob/living/simple_animal/hostile/lizard) && !bee_species.wild) //natural predator, need to be pretty aggressive to fight them
			continue
		if(faction == "\ref[L]")
			continue
		if (L.stat != DEAD)
			nearbyMobs += L
	if (nearbyMobs.len > 0)
		target = pick(nearbyMobs)
		target_turf = get_turf(target)
		if (target)
			var common = BEESPECIES_NORMAL
			if (bee_species)
				common = bee_species.common_name
			if(bees.len <= 1)
				for (var/D in bees)
					if (istype(D,/datum/bee/queen_bee))
						common = "queen [common]"
				visible_message("<span class='warning'>The [common] flies after [target]!</span>")

			else
				visible_message("<span class='warning'>The [common]s swarm after [target]!</span>")

/mob/living/simple_animal/bee/proc/MoveToTarget()
	if (!target_turf)
		return
	if (bee_species.slow)
		move_towards(target_turf)//1 step per Life()
	else
		if (!target)
			return
		var/fast_lag = BEE_FAST_MOVE_DELAY * get_heat_slowdown_multiplier()
		if (target != fast_walk_target || abs(fast_lag - fast_walk_lag) > BEE_FAST_WALK_LAG_CHANGE_THRESHOLD)
			fast_walk_target = target
			fast_walk_lag = fast_lag
			start_walk_to(target, 0, fast_lag)//fast bees however never stop chasing until their target is either dead or out of sight.

/mob/living/simple_animal/bee/proc/AttackTarget(var/force_pierce = FALSE)
	if (sorting > 0)
		return
	if (!target)
		return
	if (!Adjacent(target))
		return
	if(istype(target, /mob/living/simple_animal/bee))
		return
	if(isliving(target))
		var/mob/living/L = target
		if(!L.tangibility)
			return
	var/datum/seed/swarm_genome = get_swarm_genome()
	var/hematophage = swarm_genome && swarm_genome.hematophage && !swarm_genome.tranquil
	var/carnivorous = is_carnivorous()
	var/bites = carnivorous && !bee_species.feeds_larva_meat
	if(carnivorous && !bites && home && home.species && home.species.feeds_larva_meat)
		for(var/datum/bee_brood/L in home.brood)
			if(!L.fed)
				bites = TRUE
				break
	if(!bee_species.can_sting() && !hematophage && !bites)
		if(force_pierce) // Bullets call AttackTarget(TRUE) to force a hit, skipping the cuddle cooldown.
			bee_species.cuddle(target)
		else if(world.time >= next_cuddle && bee_species.cuddle(target))
			next_cuddle = world.time + CHILL_CUDDLE_COOLDOWN
		return
	if(!isliving(target))
		return
	var/mob/living/M = target
	var/mob/living/carbon/human/H
	if(ishuman(M))
		H = M
	var/sting_prob = 100
	if(H)
		var/obj/item/clothing/worn_suit = H.wear_suit
		var/obj/item/clothing/worn_helmet = H.head
		if(worn_suit)
			var/bio_block = min(worn_suit.armor["bio"],70)
			var/perm_block = 70-70*worn_suit.permeability_coefficient
			sting_prob -= max(bio_block,perm_block) // Is your suit sealed? I can't get to 70% of your body.
		if(worn_helmet)
			var/bio_block = min(worn_helmet.armor["bio"],30)
			var/perm_block = 30-30*worn_helmet.permeability_coefficient
			sting_prob -= max(bio_block,perm_block) // Is your helmet sealed? I can't get to 30% of your body.
	var/genome_pierces = FALSE
	for(var/datum/bee/B in bees)
		if(B.genome && (B.genome.ligneous || (B.genome.thorny && !B.genome.tranquil)))
			genome_pierces = TRUE
			break
	var/sting_quality = BEE_STING_NORMAL
	if (!prob(sting_prob))
		if (prob(bee_species.pierce_chance) || force_pierce || genome_pierces)
			sting_quality = BEE_STING_PIERCE
		else
			sting_quality = BEE_STING_BLOCK
	if(sting_quality == BEE_STING_BLOCK)
		M.visible_message("<span class='notice'>\The [M]'s protection shields them from \the [src]!</span>", "<span class='warning'>Your protection shields you from \the [src]!</span>")
		return
	var/list/candidates = list()
	for(var/datum/bee/B in bees)
		if(hematophage || bites || B.can_sting())
			candidates += B
	if(!candidates.len)
		return
	var/sting_min = BEE_STING_COUNT_MIN
	var/sting_max = BEE_STING_COUNT_MAX
	if(swarm_genome && swarm_genome.hyperaggressive)
		sting_min = BEE_HYPER_STING_COUNT_MIN
		sting_max = BEE_HYPER_STING_COUNT_MAX
	var/count = min(rand(sting_min, sting_max), candidates.len)
	var/list/stingers = list()
	for(var/i = 1 to count)
		stingers += pick_n_take(candidates)
	if(hematophage)
		if(!ishuman(M) && !istype(M, /mob/living/carbon/monkey) && !istype(M, /mob/living/simple_animal/mouse))
			return
		var/drew_blood = FALSE
		for(var/datum/bee/B in stingers)
			var/datum/reagent/blood/drawn = M.take_blood(null, BEE_HEMATOPHAGE_BLOOD)
			if(!drawn)
				continue
			if(B.carried_blood)
				B.carried_blood.volume += drawn.volume
				B.carried_blood.handle_data_mix(drawn.data, drawn.volume)
			else
				B.carried_blood = drawn
			drew_blood = TRUE
		if(drew_blood)
			M.visible_message("<span class='warning'>\The [src] [gender == PLURAL ? "feed" : "feeds"] on \the [M]'s blood!</span>", "<span class='warning'>\The [src] [gender == PLURAL ? "drink" : "drinks"] your blood!</span>")
		return
	if(bites)
		if(sting_quality == BEE_STING_PIERCE)
			M.visible_message("<span class='warning'>\The [src] [gender == PLURAL ? "are" : "is"] biting \the [M] through their protection!</span>", "<span class='warning'>You have been bitten by \the [src] through your protection!</span>")
		else
			M.visible_message("<span class='warning'>\The [src] [gender == PLURAL ? "are" : "is"] biting \the [M]!</span>", "<span class='warning'>You have been bitten by \the [src]!</span>")
		for(var/datum/bee/B in stingers)
			B.carried_meat++
		M.apply_damage(count * BEE_BITE_DAMAGE, BRUTE)
		if(H)
			H.flash_pain()
		return
	var/list/damage = get_sting_damage(stingers)
	var/brute_damage = damage[1]
	var/tox_damage = damage[2]
	if (sting_quality == BEE_STING_PIERCE)
		brute_damage = brute_damage*bee_species.pierce_damage/100
		tox_damage = tox_damage*bee_species.pierce_damage/100
	if (sting_quality == BEE_STING_PIERCE)
		M.visible_message("<span class='warning'>\The [src] [gender == PLURAL ? "are" : "is"] stinging \the [M] through their protection!</span>", "<span class='warning'>You have been stung by \the [src] through your protection!</span>")
	else
		M.visible_message("<span class='warning'>\The [src] [gender == PLURAL ? "are" : "is"] stinging \the [M]!</span>", "<span class='warning'>You have been stung by \the [src]!</span>")
	M.apply_damage(brute_damage, BRUTE)
	M.apply_damage(tox_damage, TOX)
	if(H)
		H.flash_pain()
	var/juicy_count = 0
	var/list/burst_chems = list()
	var/burst_total = 0
	var/burst_splasharea = 0
	var/turf/burst_turf = null
	var/datum/seed/burst_genome = null
	for(var/datum/bee/B in stingers)
		var/datum/seed/genome = B.genome
		if(genome)
			var/chem_mult = 1
			if(genome.juicy == PLANT_JUICY_SLIPPERY)
				chem_mult = BEE_SLIPPERY_CHEM_MULT
			else if(genome.juicy == PLANT_JUICY_SPLATTER)
				chem_mult = BEE_JUICY_CHEM_MULT
			var/list/genome_chems = genome.get_grown_chem_amounts(round(genome.potency))
			for(var/chem in genome_chems)
				if(M.reagents)
					M.reagents.add_reagent(chem, genome_chems[chem] * BEE_STING_CHEM_FRACTION * chem_mult)
			if(B.last_pollen && B.last_pollen_time && world.time - B.last_pollen_time <= BEE_POLLEN_MEMORY && prob(BEE_POLLEN_STING_CHANCE))
				var/list/pollen_chems = B.last_pollen.get_grown_chem_amounts(round(B.last_pollen.potency))
				for(var/chem in pollen_chems)
					if(M.reagents)
						M.reagents.add_reagent(chem, pollen_chems[chem] * BEE_STING_CHEM_FRACTION * chem_mult)
			if(genome.juicy)
				juicy_count++
				if(!burst_genome)
					burst_genome = genome
					burst_turf = get_turf(M)
				for(var/chem in genome_chems)
					var/burst_amount = genome_chems[chem] * BEE_STING_CHEM_FRACTION * chem_mult
					burst_chems[chem] = (burst_chems[chem] || 0) + burst_amount
					burst_total += burst_amount
				burst_splasharea = max(burst_splasharea, genome.juicy * ceil(genome.potency / INSECT_GENOME_POTENCY))
				B.death()
				continue
		B.on_sting()
	if(juicy_count)
		if(burst_genome && burst_turf)
			if(burst_genome.splat_type)
				new burst_genome.splat_type(burst_turf)
			if(burst_total > 0)
				var/datum/reagents/burst = new(burst_total)
				burst.my_atom = burst_turf
				for(var/chem in burst_chems)
					burst.add_reagent(chem, burst_chems[chem])
				burst.splashplosion(burst_splasharea, FALSE)
		visible_message("<span class='danger'>\The [src] bursts in a splash of chemicals!</span>")
		updateDamage()
		if(!bees.len)
			qdel(src)
			return

//the swarm will navigate to an empty apiary to inhabit (the swarm must include a queen)
/mob/living/simple_animal/bee/proc/exile_swarm(var/obj/machinery/apiary/A)
	if (A in apiary_reservation)//another queen has marked this one for herself
		return 0
	if (A.queen_bees_inside > 0 || locate(/datum/bee/queen_bee) in A.bees_outside_hive)//another queen made her way there somehow
		return 0
	return 1

//overriding the mood of every bee inside our swarm
/mob/living/simple_animal/bee/proc/mood_change(var/new_mood,var/new_target=null,var/new_home=null)
	for(var/datum/bee/B in bees)
		B.intent = new_mood
		if (new_home)
			B.home = new_home
	intent = new_mood
	if (new_target)
		target = new_target
	if (new_home)
		home = new_home

//will split the swarm, grouping bees depending on what they want to do
/mob/living/simple_animal/bee/proc/UpdateIntent()
	intent_change = 0
	var/list/swarmers = list()
	var/list/home_goers = list()
	var/list/pollinaters = list()
	var/list/fighters = list()
	var/list/roamers = list()
	//first let's check what each bee wants to do
	for (var/datum/bee/B in bees)
		if (B.intent == BEE_SWARM)
			swarmers.Add(B)
		if (B.intent == BEE_HEADING_HOME)
			home_goers.Add(B)
		if (B.intent == BEE_OUT_FOR_PLANTS)
			pollinaters.Add(B)
		if (B.intent == BEE_OUT_FOR_ENEMIES)
			fighters.Add(B)
		if (B.intent == BEE_ROAMING)
			roamers.Add(B)
	if (swarmers.len > 0) // this intent comes from a queen, and thus overrides the intents of every other bee in the swarm
		mood_change(BEE_SWARM,null,destination)
	else
		if (home_goers.len > 0)//who wants to go home? obviously only bees that DO have a home can have this intent
			if (home_goers.len == bees.len)
				mood_change(BEE_HEADING_HOME)
			else
				step_rand(SplitSwarm(home_goers,BEE_HEADING_HOME))

		if (pollinaters.len > 0)//I don't think that can actually happen since they only get that intent when leaving the hive but this might be useful in some edge cases
			if (pollinaters.len == bees.len)
				mood_change(BEE_OUT_FOR_PLANTS)
			else
				step_rand(SplitSwarm(pollinaters,BEE_OUT_FOR_PLANTS))

		if (fighters.len > 0)//if even one bee wants to fight, the homeless roamers will keep fighting
			mood_change(BEE_OUT_FOR_ENEMIES)

		else if (roamers.len > 0)//if all the fighters are bored AND homeless we'll calm down and go back to roaming until provoked again
			mood_change(BEE_ROAMING)

/mob/living/simple_animal/bee/proc/calming()
	calmed = 7
	if (intent == BEE_OUT_FOR_ENEMIES)
		src.visible_message("<span class='notice'>The bees calm down!</span>")
		mood_change(BEE_HEADING_HOME)

////////////////////////////////UPDATE ICON/////////////////////////////////

/mob/living/simple_animal/bee/update_icon()
	overlays.len = 0

	if(bees.len <= 0)
		return

	var common = BEESPECIES_NORMAL
	icon_state = ""
	if (bee_species)
		icon_state += bee_species.prefix
		common = bee_species.common_name

	var/queen = 0
	for (var/D in bees)
		if (istype(D,/datum/bee/queen_bee))
			queen = 1
	if (bees.len >= 15)
		icon_state += "bees-swarm"
	else
		icon_state += "bees[min(bees.len-queen,10)]"


	if (intent == BEE_OUT_FOR_ENEMIES)
		icon_state += "-feral"
		if (queen)
			overlays += image('icons/obj/apiary_bees_etc.dmi', icon_state="[bee_species.prefix]queen_bee-feral")
	else if (queen)
		overlays += image('icons/obj/apiary_bees_etc.dmi', icon_state="[bee_species.prefix]queen_bee")


	animate(src, pixel_x = rand(-12,12) * PIXEL_MULTIPLIER, pixel_y = rand(-12,12) * PIXEL_MULTIPLIER, time = 10, easing = SINE_EASING)

	//updating name
	var/prefix = ""

	switch (intent)
		if (BEE_ROAMING)
			prefix = "homeless "
		if (BEE_OUT_FOR_ENEMIES)
			if (((current_poison_damage - bees.len)/bees.len*100) > 51)
				prefix = "crazy "
			else
				prefix = "angry "


	if(bees.len <= 1)
		gender = NEUTER
		name = "[prefix][common]"
		for (var/D in bees)
			if (istype(D,/datum/bee/queen_bee))
				name = "[prefix] queen [common]"

	else
		gender = PLURAL
		name = "swarm of [prefix][common]s"

	var/datum/seed/glow_genome = null
	for(var/datum/bee/B in bees)
		if(B.genome && B.genome.biolum)
			if(!glow_genome || B.genome.potency > glow_genome.potency)
				glow_genome = B.genome
	if(glow_genome)
		var/glow_range = glow_genome.get_biolum()
		if(light_range != glow_range || light_color != glow_genome.biolum_colour)
			set_light(glow_range, l_color = glow_genome.biolum_colour)
	else if(light_range)
		set_light(0)



#undef TIME_TO_POLLINATE
#undef DURATION_OF_POLLINATION
#undef FATIGUE_PER_POLLINATIONS
#undef FATIGUE_TO_RETURN

#undef BOREDOM_TO_RETURN
