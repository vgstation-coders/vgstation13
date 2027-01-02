//http://www.youtube.com/watch?v=-1GadTfGFvU

#define EXILE_RESTRICTION	200

/*

> apiary
> angry-bee hive

*/
var/list/apiary_reservation = list()

var/list/apiaries_list = list()

/obj/machinery/apiary
	name = "apiary"
	icon = 'icons/obj/apiary_bees_etc.dmi'
	icon_state = "apiary"
	var/apiary_icon = "apiary"
	density = 1
	anchored = 1
	pass_flags_self = PASSTABLE
	w_type = RECYK_WOOD
	flammable = TRUE
	thermal_mass = 20//same as apiary kits
	fire_sprite = "fire_apiary"
	var/beezeez = 0//beezeez removes 1 toxic and adds 1 nutrilevel per cycle
	var/nutrilevel = 0//consumed every round based on how many bees the apiary is sustaining.
	var/yieldmod = 1
	var/damage = 1
	var/toxic = 0

	var/lastcycle = 0
	var/cycledelay = 100
	var/list/pollen = list()//mostly unused for now. but might come handy later if we want to check what plants where pollinated by an apiary's bees

	var/queen_bees_inside = 0
	var/worker_bees_inside = 0
	var/list/brood = list()
	var/list/foreign_workers = list()
	var/next_foreign_worker_leave = 0
	var/list/rival_queens = list()
	var/list/bees_outside_hive = list()

	var/kit_type = /obj/item/apiary

	var/obj/item/weapon/reagent_containers/glass/consume = null

	var/wild = APIARY_WILDERNESS_NONE

	var/datum/bee_species/species = null
	var/datum/seed/genome = null

	var/open_for_exile = 0

	var/faction = null

	machine_flags = WRENCHMOVE

/obj/machinery/apiary/splashable()
	return FALSE

/obj/machinery/apiary/New()
	..()
	apiaries_list.Add(src)
	create_reagents(100)
	update_icon()
	consume = new()
	spawn(EXILE_RESTRICTION)
		open_for_exile = 1

/obj/machinery/apiary/proc/set_genome(var/datum/seed/new_genome)
	genome = new_genome
	if(genome && genome.noreact)
		flags |= NOREACT
	else
		flags &= ~NOREACT

/obj/machinery/apiary/proc/age_workers()
	if(!genome || genome.lifespan <= 0 || worker_bees_inside <= 0)
		return
	var/lifespan_cycles = genome.lifespan * BEE_LIFESPAN_UNIT / cycledelay
	if(lifespan_cycles <= 0)
		return
	var/age_loss = worker_bees_inside / lifespan_cycles
	var/age_deaths = floor(age_loss)
	if(prob((age_loss - age_deaths) * 100))
		age_deaths++
	worker_bees_inside = max(0, worker_bees_inside - age_deaths)

//Workers die off while the air is outside the genome's range, so callers also hold back their swarms.
/obj/machinery/apiary/proc/check_air()
	if(!genome || genome.air_tolerated(return_air()))
		return TRUE
	var/deaths = ceil(worker_bees_inside * BEE_HIVE_AIR_DEATH_FRACTION)
	worker_bees_inside -= deaths
	for(var/i = 1 to deaths)
		new species.corpse(get_turf(src))
	return FALSE

/obj/machinery/apiary/Destroy()
	apiaries_list.Remove(src)
	brood.Cut()
	for(var/datum/bee/B in foreign_workers)
		qdel(B)
	foreign_workers.Cut()
	for(var/datum/bee/queen_bee/Q in rival_queens)
		qdel(Q)
	rival_queens.Cut()
	for (var/datum/bee/B in bees_outside_hive)
		B.home = null
		if (B.mob)
			B.mob.home = null
	..()

/obj/machinery/apiary/wrenchAnchor(var/mob/user, var/obj/item/I, var/time_to_wrench = 3 SECONDS)
	. = ..()
	if (.)
		update_icon()

/obj/machinery/apiary/attack_hand(var/mob/user)
	if(isobserver(user) && !isAdminGhost(user))
		to_chat(user, "<span class='warning'>Your ghostly limb passes right through \the [src].</span>")
		return
	var/can_raid_larva = species && species.feeds_larva_meat && brood.len
	if(reagents.total_volume <= 0 && !can_raid_larva)
		alert(user,"There's no honey to harvest yet!","[name]","Ok")
		return

	if(alert(user,"Harvest the honeycombs?[((queen_bees_inside || worker_bees_inside) && species.angery) ? " Be ready to handle some angry bees!" : ""]","[name]","Yes","No")== "Yes")
		user.visible_message("<span class='notice'>\The [user] begins dismantling the apiary.</span>","<span class='danger'>You begin harvesting the honeycombs.</span>")

		if((queen_bees_inside || worker_bees_inside) && species.angery)
			user.visible_message("<span class='danger'>The [species.common_name] don't like that.</span>")
			angry_swarm(user)

		if(do_after(user, loc, 50))
			var/had_honey = reagents.total_volume >= 1
			var/had_larva = species && species.feeds_larva_meat && brood.len
			if(harvest_honeycombs())
				if(had_honey && had_larva)
					to_chat(user, "<span class='notice'>You harvest the honeycombs and collect some wasp larva.</span>")
				else if(had_larva)
					to_chat(user, "<span class='notice'>You raid the brood comb and collect some wasp larva.</span>")
				else
					to_chat(user, "<span class='notice'>You successfully harvest the honeycombs.</span>")
			else
				to_chat(user, "<span class='notice'>You somehow didn't find a single honeycomb in there.</span>")

/obj/machinery/apiary/proc/get_comb_colour()
	var/chem_colour = (reagents && reagents.reagent_list.len) ? mix_color_from_reagents(reagents.reagent_list) : null
	if(genome && genome.biolum && genome.biolum_colour)
		if(!(genome.chems && genome.chems.len) || !chem_colour)
			return genome.biolum_colour
		return BlendRGB(genome.biolum_colour, chem_colour, BEE_COMB_COLOR_BLEND)
	return chem_colour

/obj/machinery/apiary/update_icon()
	overlays.len = 0
	icon_state = "[apiary_icon][anchored ? "-anchored" : ""]"

	var/image/I = null
	switch(reagents.total_volume)
		if(30 to 60)
			I = image('icons/obj/apiary_bees_etc.dmi', icon_state="[apiary_icon]_honey_1")
		if(60 to 90)
			I = image('icons/obj/apiary_bees_etc.dmi', icon_state="[apiary_icon]_honey_2")
		if(90 to INFINITY)
			I = image('icons/obj/apiary_bees_etc.dmi', icon_state="[apiary_icon]_honey_3")
	if(I)
		I.color = get_comb_colour()
		overlays += I
	if (on_fire)
		overlays += fire_overlay
	if(genome && genome.biolum)
		var/image/glow = image(icon, src, icon_state)
		update_moody_light_index("biolum", image_override = glow, moody_color = genome.biolum_colour)
		var/glow_range = genome.get_biolum()
		if(light_range != glow_range || light_color != genome.biolum_colour)
			set_light(glow_range, l_color = genome.biolum_colour)
	else
		kill_moody_light_index("biolum")
		if(light_range)
			set_light(0)

/obj/machinery/apiary/examine(mob/user)
	..()
	var/species_name = BEESPECIES_NORMAL//people would expect an apiary to contain bees by default I guess.
	if (species)
		species_name = species.common_name
	if(!worker_bees_inside && !queen_bees_inside)
		to_chat(user, "<span class='info'>There doesn't seem to be any [species_name]s in it.</span>")
	else
		if(worker_bees_inside < 10)
			to_chat(user, "<span class='info'>You can hear a few [species_name]s buzzing inside.</span>")
		else if(worker_bees_inside > 35)
			to_chat(user, "<span class='danger'>The [species_name]s are over-crowded!</span>")
		else
			to_chat(user, "<span class='info'>You hear a loud buzzing from the inside.</span>")

		if(nutrilevel < 0)
			to_chat(user, "<span class='danger'>The [species_name]s inside appear to be starving.</span>")
		else if(nutrilevel < 10)
			to_chat(user, "<span class='warning'>The [species_name]s inside appear to be low on food reserves.</span>")

		if(beezeez > 0)
			to_chat(user, "<span class='info'>The [species_name]s are collecting the beezeez pellets.</span>")

		if(toxic > 5)
			if (toxic < 33)
				to_chat(user, "<span class='warning'>The [species_name]s look a bit on edge, their diet might be toxic.</span>")
			else if (toxic < 50)
				to_chat(user, "<span class='warning'>The [species_name]s are starting to act violent, the hive's toxicity is rising.</span>")
			else
				to_chat(user, "<span class='danger'>The [species_name]s are violent and exhausted, the hive's toxicity is reaching critical levels.</span>")

	if (species?.worker_product)
		switch(reagents.total_volume)
			if(30 to 60)
				to_chat(user, "<span class='info'>Looks like there's a bit of [reagent_name(species.worker_product)] in it.</span>")
			if(60 to 90)
				to_chat(user, "<span class='info'>There's a decent amount of [reagent_name(species.worker_product)] dripping from it!</span>")
			if(90 to INFINITY)
				to_chat(user, "<span class='info'>It's full of [reagent_name(species.worker_product)]!</span>")

/obj/machinery/apiary/Cross(atom/movable/mover, turf/target, height=1.5, air_group = 0)
	if(air_group || (height==0))
		return 1
	if(istype(mover) && mover.checkpass(pass_flags_self))
		return 1
	else
		return 0

/obj/machinery/apiary/bullet_act(var/obj/item/projectile/Proj)
	if(src)
		angry_swarm()
	return ..()

/obj/machinery/apiary/hitby(var/atom/movable/AM)
	. = ..()
	if(.)
		return
	visible_message("<span class='warning'>\The [src] was hit by \the [AM].</span>", 1)
	angry_swarm()

/obj/machinery/apiary/attackby(var/obj/item/O, var/mob/user)
	if(..())
		return
	if(istype(O, /obj/item/device/analyzer/plant_analyzer))
		to_chat(user, "<span class='warning'>That's not a plant you dummy. You can get basic info about \the [src] by simply examining it.</span>")
		return
	if (wild != APIARY_WILDERNESS_NONE)
		return
	if(istype(O, /obj/item/queen_bee))
		var/obj/item/queen_bee/bee_packet = O
		if(user.drop_item(bee_packet))
			var/queen_result = receive_queen(bee_packet.species, bee_packet.seed, user)
			if(queen_result)
				nutrilevel = max(15,nutrilevel+15)
				if(queen_result == BEE_QUEEN_INSTALLED)
					bee_packet.on_insertion(src,user)
					to_chat(user, "<span class='notice'>You carefully insert the queen into \the [src], she gets busy managing the hive.</span>")
				else
					to_chat(user, "<span class='notice'>You place the queen inside \the [src]; she will leave the resident queen be and move on shortly.</span>")
			qdel(bee_packet)
	else if(istype(O, /obj/item/weapon/reagent_containers/food/snacks/beezeez))
		var/i = O.reagents.trans_id_to(consume,NUTRIMENT,3)
		if (i)
			beezeez += i * 10
			if(queen_bees_inside || worker_bees_inside)
				to_chat(user, "<span class='notice'>You pour the BeezEez into \the [src]. A relaxed humming appears to pick up.</span>")
			else
				to_chat(user, "<span class='notice'>You pour the BeezEez into \the [src]. Now it just needs some bees.</span>")
			playsound(src, "sand", 50, 0)
		else
			to_chat(user, "<span class='notice'>There is no BeezEez in \the [O].</span>")
			return
		user.drop_from_inventory(O)
		var/obj/item/trash/beezeez/TrashItem = new /obj/item/trash/beezeez(user)
		user.put_in_hands(TrashItem)
		qdel(O)
	else if(istype(O, /obj/item/stack/bee_eggs))
		var/obj/item/stack/bee_eggs/eggs = O
		if(!queen_bees_inside)
			to_chat(user, "<span class='warning'>\The [src] has no queen to tend new eggs.</span>")
			return
		if(!genome || !eggs.genome || !genome.same_line(eggs.genome))
			to_chat(user, "<span class='warning'>\The [eggs] belong to a different colony line, and \the [src]'s queen would reject them.</span>")
			return
		var/room = get_brood_room()
		var/added = min(eggs.amount, room)
		if(added <= 0)
			to_chat(user, "<span class='warning'>\The [src] has no room for more brood.</span>")
			return
		var/brood_time = BEE_BROOD_STAGES * genome.maturation
		var/brood_fed = !(species && species.feeds_larva_meat)
		for(var/i = 1 to added)
			brood.Add(new /datum/bee_brood(brood_time, brood_fed))
		eggs.use(added)
		to_chat(user, "<span class='notice'>You place [added] [added == 1 ? "egg" : "eggs"] into the brood comb of \the [src].</span>")
	else if(istype(O, /obj/item/weapon/hatchet) || iscrowbar(O))
		user.visible_message("<span class='notice'>\The [user] begins dismantling the apiary.</span>","<span class='danger'>You begin to dismantle the apiary.</span>")

		if((queen_bees_inside || worker_bees_inside) && species.angery)
			user.visible_message("<span class='danger'>The [species.common_name] don't like that.</span>")
			angry_swarm(user)

		if(do_after(user, loc, 50))
			new kit_type(loc)

			if(harvest_honeycombs())
				to_chat(user, "<span class='notice'>You finish dismantling the apiary after harvesting the honeycombs that were inside.</span>")
			else
				to_chat(user, "<span class='notice'>You finish dismantling the apiary.</span>")
			playsound(src, 'sound/items/Deconstruct.ogg', 50, 1)

			if (queen_bees_inside || worker_bees_inside || foreign_workers.len)
				empty_beehive()

			qdel(src)

	else if(istype(O, /obj/item/weapon/bee_net))
		var/obj/item/weapon/bee_net/N = O
		if(N.caught_bees.len)
			if (N.caught_bees.len+worker_bees_inside+queen_bees_inside+bees_outside_hive.len+brood.len+foreign_workers.len <= MAX_BEES_PER_HIVE)
				for (var/datum/bee/B in N.caught_bees)
					if (!species || !(queen_bees_inside || worker_bees_inside))
						species = B.species
					if (!genome || !(queen_bees_inside || worker_bees_inside))
						set_genome(B.genome)
					if (species == B.species || istype(B, /datum/bee/queen_bee))
						enterHive(B, user)
						N.caught_bees.Remove(B)
				N.current_species = null
				to_chat(user, "<span class='notice'>You empty the [species.common_name] into the apiary.</span>")
			else
				var allowed = MAX_BEES_PER_HIVE - (worker_bees_inside+queen_bees_inside+bees_outside_hive.len+brood.len+foreign_workers.len)
				if (allowed <= 0)
					to_chat(user, "<span class='warning'>There are too many [species.common_name] in the apiary already.</span>")
				else
					for (var/i = 1 to allowed)
						var/datum/bee/B = pick(N.caught_bees)
						if (!species || !(queen_bees_inside || worker_bees_inside))
							species = B.species
						if (!genome || !(queen_bees_inside || worker_bees_inside))
							set_genome(B.genome)
						if (species == B.species || istype(B, /datum/bee/queen_bee))
							enterHive(B, user)
							N.caught_bees.Remove(B)
					to_chat(user, "<span class='notice'>You empty [allowed] [species.common_name] into the apiary.</span>")
		else
			to_chat(user, "<span class='notice'>There are no more bees in the net.</span>")
	else
		user.visible_message("<span class='warning'>\The [user] hits \the [src] with \the [O]!</span>","<span class='warning'>You hit \the [src] with \the [O]!</span>")
		angry_swarm(user)

/obj/machinery/apiary/proc/receive_queen(var/datum/bee_species/queen_species, var/datum/seed/queen_genome, var/mob/user = null)
	if(!queen_species)
		return BEE_QUEEN_REJECTED
	var/queen_rank = queen_species.queen_rank
	var/resident_rank = species ? species.queen_rank : BEE_QUEEN_RANK_BEE
	var/same_species = species == queen_species
	var/is_same_line = same_species && genome && queen_genome && genome.same_line(queen_genome)
	if(queen_bees_inside > 0)
		if(is_same_line)
			queen_bees_inside++
			return BEE_QUEEN_INSTALLED
		if(same_species)
			var/datum/bee/queen_bee/leaving = new queen_species.queen_type()
			leaving.genome = queen_genome
			leaving.rival_leave_time = world.time + BEE_RIVAL_QUEEN_LEAVE_TIME
			rival_queens.Add(leaving)
			queen_bees_inside++
			return BEE_QUEEN_LEAVING
		if(queen_rank <= resident_rank)
			new queen_species.queen_corpse(get_turf(src))
			var/weaker_resident_name = species ? species.common_name : BEESPECIES_NORMAL
			if(user)
				to_chat(user, "<span class='warning'>The [queen_species.common_name] queen dies inside \the [src]; the resident [weaker_resident_name]s reject her.</span>")
			else
				visible_message("<span class='warning'>The [queen_species.common_name] queen dies inside \the [src]; the resident [weaker_resident_name]s reject her.</span>")
			return BEE_QUEEN_REJECTED
		var/datum/bee_species/resident_species = species ? species : queen_species
		var/resident_queen_count = queen_bees_inside
		for(var/i = 1 to resident_queen_count)
			new resident_species.queen_corpse(get_turf(src))
		for(var/datum/bee/queen_bee/Q in rival_queens)
			qdel(Q)
		rival_queens.Cut()
		var/killed_resident_name = resident_species.common_name
		if(user)
			to_chat(user, "<span class='warning'>The resident [killed_resident_name] queen dies inside \the [src]; the [queen_species.common_name]s take over the hive.</span>")
		else
			visible_message("<span class='warning'>The resident [killed_resident_name] queen dies inside \the [src]; the [queen_species.common_name]s take over the hive.</span>")
		queen_bees_inside = 0
	else
		if(!(worker_bees_inside > 0 || foreign_workers.len > 0))
			species = queen_species
			set_genome(queen_genome)
			queen_bees_inside++
			return BEE_QUEEN_INSTALLED
		if(is_same_line)
			queen_bees_inside++
			return BEE_QUEEN_INSTALLED
		if(!same_species && queen_rank <= resident_rank)
			new queen_species.queen_corpse(get_turf(src))
			var/queenless_resident_name = species ? species.common_name : BEESPECIES_NORMAL
			if(user)
				to_chat(user, "<span class='warning'>The [queen_species.common_name] queen dies inside \the [src]; the resident [queenless_resident_name]s reject her.</span>")
			else
				visible_message("<span class='warning'>The [queen_species.common_name] queen dies inside \the [src]; the resident [queenless_resident_name]s reject her.</span>")
			return BEE_QUEEN_REJECTED
	var/datum/bee_species/old_species = species
	var/datum/seed/old_genome = genome
	if(old_species && worker_bees_inside > 0)
		for(var/i = 1 to worker_bees_inside)
			var/datum/bee/B = new old_species.bee_type(src)
			B.genome = old_genome
			B.home = null
			foreign_workers.Add(B)
		worker_bees_inside = 0
		next_foreign_worker_leave = world.time + BEE_DISPLACE_INTERVAL
	species = queen_species
	set_genome(queen_genome)
	queen_bees_inside++
	return BEE_QUEEN_INSTALLED

//Called every time a bee enters the hive.
/obj/machinery/apiary/proc/enterHive(var/datum/bee/B, var/mob/user = null)
	bees_outside_hive.Remove(B)
	if (istype(B,/datum/bee/queen_bee))
		var/datum/bee/queen_bee/Q = B
		if (Q.colonizing)
			apiary_reservation.Remove(src)
		if (!receive_queen(Q.species, Q.genome, user))
			qdel(B)
			update_icon()
			return
		if (Q.colonizing)
			nutrilevel = max(15,nutrilevel+15)
	else
		worker_bees_inside++
		if (!species)
			species = B.species
		if (!genome)
			set_genome(B.genome)
		else
			set_genome(genome)
	B.home = src
	B.intent = null
	B.health = B.maxHealth
	var/datum/seed/chem_genome = B.genome ? B.genome : genome
	if(B.pollens && B.pollens.len && chem_genome && chem_genome.chems && chem_genome.chems.len)
		var/list/chem_amounts = chem_genome.get_grown_chem_amounts(round(chem_genome.potency))
		for(var/chem in chem_amounts)
			var/amount = chem_amounts[chem] * BEE_HONEY_CHEM_FRACTION * yieldmod
			if(amount > 0)
				var/difference = amount + reagents.total_volume - reagents.maximum_volume
				if(difference > 0)
					reagents.trans_to(consume, difference)
				reagents.add_reagent(chem, amount)
	if(species.worker_product)
		for (var/datum/seed/S in B.pollens)
			var/potency = round(S.potency)
			var/totalreagents = 0
			for(var/chem in S.chems)
				var/list/reagent_data = list()
				if (chem == NUTRIMENT)
					if (S.products.len && juice_items.Find(S.products[1]))
						reagent_data = S.chems[chem]
					else
						continue
				else
					reagent_data = S.chems[chem]
				var/rtotal = reagent_data[1]
				if(reagent_data.len > 1 && potency > 0)
					rtotal += round(potency/reagent_data[2])
				totalreagents += rtotal

			if(totalreagents)
				for(var/chem in S.chems)
					var/list/reagent_data = list()
					var/chemToAdd = null
					if (chem == NUTRIMENT)
						if (S.products.len && juice_items.Find(S.products[1]))
							var/i = juice_items.Find(S.products[1])
							chemToAdd = pick(juice_items[juice_items[i]])
							reagent_data = S.chems[chem]
						else
							continue
					else
						reagent_data = S.chems[chem]
						chemToAdd = chem
					var/rtotal = reagent_data[1]
					if(reagent_data.len > 1 && potency > 0)
						rtotal += round(potency/reagent_data[2])
					var/amountToAdd = min(1, max(0.25, rtotal/4))
					var/difference = amountToAdd + 0.25 + reagents.total_volume - reagents.maximum_volume
					if (difference>0)
						reagents.trans_to(consume, difference)//This allows bees to bring in new reagents even if the hive is full
					reagents.add_reagent(chemToAdd, amountToAdd * yieldmod)
			if (!pollen.Find(S))
				pollen.Add(S)
			if (istype(B,/datum/bee/queen_bee) && species.queen_product)
				reagents.add_reagent(species.queen_product,0.75 * yieldmod)
			else if (species.worker_product)
				reagents.add_reagent(species.worker_product,0.75 * yieldmod)
			reagents.add_reagent(SUGAR, 0.1 * yieldmod)

	if (B.toxins > toxic)
		toxic += B.toxins * 0.1

	if(B.carried_blood)
		reagents.add_reagent(BLOOD, B.carried_blood.volume, B.carried_blood.data)
		B.carried_blood = null

	if(B.carried_meat && species && species.feeds_larva_meat)
		var/meals = B.carried_meat
		for(var/datum/bee_brood/L in brood)
			if(meals <= 0)
				break
			if(!L.fed)
				L.fed = TRUE
				L.starve = 0
				meals--
		B.carried_meat = 0

	qdel(B)
	update_icon()

/obj/machinery/apiary/proc/harvest_honeycombs()
	var/larva_count = 0
	if(species && species.feeds_larva_meat && brood.len)
		larva_count = min(brood.len, WASP_LARVA_PER_RAID)
		for(var/i = 1 to larva_count)
			new /obj/item/weapon/reagent_containers/food/snacks/wasp_larva(get_turf(src))
		brood.Cut(1, larva_count + 1)
	if (reagents.total_volume < 1)
		return larva_count > 0

	var/number_of_honeycombs = min(round(reagents.total_volume / 12.5) + 1 , 8)
	var/reagents_per_honeycomb = reagents.total_volume / number_of_honeycombs
	var/turf/T = get_turf(src)

	var/image/I = image('icons/obj/food.dmi', icon_state="honeycomb-color")
	I.color = get_comb_colour()

	var/image/glint = image('icons/obj/food.dmi',icon_state="honeycomb-glint")
	glint.blend_mode = BLEND_ADD

	for (var/i = 1 to number_of_honeycombs)
		var/obj/item/weapon/reagent_containers/food/snacks/honeycomb/H = new(T)
		H.genome = genome
		if(genome && genome.noreact)
			H.flags |= NOREACT
		H.reagents.clear_reagents()
		H.reagents.add_reagent(NUTRIMENT, 0.5)
		H.icon_state = "[species.prefix]honeycomb-base"
		H.extra_food_overlay.overlays.len = 0 // removing the one added in the honeycomb's New()
		H.extra_food_overlay.overlays += I
		H.extra_food_overlay.overlays += glint
		H.update_icon()
		reagents.trans_to(H,reagents_per_honeycomb)
		H.authentify()
	update_icon()
	return 1

/obj/machinery/apiary/proc/empty_beehive()
	brood.Cut()
	if (!queen_bees_inside && !worker_bees_inside && !foreign_workers.len && !rival_queens.len)
		return
	if (!genome)
		set_genome(new species.genome_type)
	var/mob/living/simple_animal/bee/lastBees = new /mob/living/simple_animal/bee(get_turf(src))
	for(var/i = 1 to worker_bees_inside)
		worker_bees_inside--
		var/datum/bee/B = new species.bee_type()
		B.genome = genome
		lastBees.addBee(B)
	while(foreign_workers.len)
		var/datum/bee/B = foreign_workers[1]
		foreign_workers.Cut(1, 2)
		lastBees.addBee(B)
	while(rival_queens.len)
		var/datum/bee/queen_bee/Q = rival_queens[1]
		rival_queens.Cut(1, 2)
		if(queen_bees_inside > 0)
			queen_bees_inside--
		lastBees.addBee(Q)
	for(var/i = 1 to queen_bees_inside)
		queen_bees_inside--
		var/datum/bee/B = new species.queen_type()
		B.genome = genome
		lastBees.addBee(B)

/obj/machinery/apiary/proc/exile_swarm(var/obj/machinery/apiary/A)
	if (A == src)//can't colonize our own apiary
		return 0
	if (!A.open_for_exile)//This hive was made recently, homeless queen bees have priority to claim it for themselves
		return 0
	if (A in apiary_reservation)//another queen has marked this one for herself
		return 0
	if (A.queen_bees_inside > 0 || locate(/datum/bee/queen_bee) in A.bees_outside_hive)//another queen made her way there somehow
		return 0
	create_exile_swarm(A)
	return 1

/obj/machinery/apiary/proc/create_exile_swarm(var/obj/machinery/apiary/destination)
	var/mob/living/simple_animal/bee/B_mob = new /mob/living/simple_animal/bee(get_turf(src), src)
	var/datum/bee/queen_bee/new_queen = new species.queen_type(src)
	queen_bees_inside--
	B_mob.addBee(new_queen)
	var/worker_count = min(worker_bees_inside, BEE_EXILE_WORKERS)
	for (var/i = 1 to worker_count)
		var/datum/bee/B = new species.bee_type(src)
		B_mob.addBee(B)
		worker_bees_inside--
	if(destination)
		new_queen.setHome(destination)
		destination.reserve_apiary(B_mob)
	else
		for(var/datum/bee/B in B_mob.bees)
			B.home = null
		B_mob.home = null
		B_mob.mood_change(BEE_ROAMING)
	return B_mob

/obj/machinery/apiary/proc/reserve_apiary(var/mob/living/simple_animal/bee/B_swarm)
	apiary_reservation.Add(B_swarm)
	spawn (300)
		apiary_reservation.Remove(B_swarm)
		if (B_swarm)//so we can't reach the apiary somehow? then we've become homeless
			B_swarm.visible_message("<span class='notice'>A swarm has lost its way.</span>")
			B_swarm.mood_change(BEE_ROAMING)

/obj/machinery/apiary/proc/campfire_calms()
	for(var/obj/machinery/space_heater/campfire/C in range(BEE_CAMPFIRE_CALM_RANGE, src))
		if(C.is_lit())
			return TRUE
	return FALSE

/obj/machinery/apiary/proc/get_brood_room()
	return min(MAX_BEES_PER_HIVE/2 - (worker_bees_inside + foreign_workers.len + brood.len), MAX_BEES_PER_HIVE - (worker_bees_inside + foreign_workers.len + queen_bees_inside + bees_outside_hive.len + brood.len))


/obj/machinery/apiary/proc/angry_swarm(var/mob/M = null)
	if (genome && genome.tranquil)
		return
	if (!species || !species.angery || campfire_calms())
		return

	for(var/datum/bee/B in bees_outside_hive)
		B.angerAt(M)

	var/mob/living/simple_animal/bee/B_mob = new /mob/living/simple_animal/bee(get_turf(src), get_turf(src), src)
	for (var/i=1 to worker_bees_inside)
		var/datum/bee/B = new species.bee_type(src)
		B_mob.addBee(B)
		worker_bees_inside--
		bees_outside_hive.Add(B)
	B_mob.mood_change(BEE_OUT_FOR_ENEMIES,M)
	B_mob.update_icon()


/obj/machinery/apiary/process()
	if(world.time > (lastcycle + cycledelay))//about 10 seconds by default
		lastcycle = world.time

		if(!queen_bees_inside && !worker_bees_inside && !brood.len && !foreign_workers.len && !rival_queens.len)//if the apiary is empty, let's not waste time processing it
			return
		else if (!species)//preventing runtimes caused by casual varedits
			species = bees_species[BEESPECIES_NORMAL]
		if (!genome)
			set_genome(new species.genome_type)

		//HANDLE BEEZEEZ
		if(beezeez)
			beezeez--
			nutrilevel++

			if(toxic > 0)
				toxic--

		var/nutrition_multiplier = 1
		if(genome)
			var/consumption = (genome.nutrient_consumption + genome.fluid_consumption) / 2
			nutrition_multiplier = clamp(consumption / INSECT_GENOME_NUTRITION_REFERENCE, BEE_NUTRITION_MIN_FACTOR, BEE_NUTRITION_MAX_FACTOR)
		//HANDLE NUTRILEVEL
		nutrilevel -= ((worker_bees_inside + brood.len) / 20 + queen_bees_inside /5 + bees_outside_hive.len / 10) * nutrition_multiplier //Bees doing work need more nutrients

		nutrilevel += 5 * reagents.trans_to(consume, reagents.total_volume / 100)

		//reagents left in small enough quantities get removed, except nutriments so they can build up
		for(var/datum/reagent/R in reagents.reagent_list)
			if (R.volume < 0.01)
				if (R == NUTRIMENT) continue
				reagents.del_reagent(R.id,update_totals=0)

		if(brood.len)
			var/hatched = 0
			var/larva_income = 0
			var/feeds_larva_meat = species.feeds_larva_meat
			var/no_adult_workers = !worker_bees_inside && !foreign_workers.len && !bees_outside_hive.len
			for(var/i = brood.len, i >= 1, i--)
				var/datum/bee_brood/L = brood[i]
				if(feeds_larva_meat && !L.fed)
					if(no_adult_workers)
						L.starve++
						if(L.starve >= WASP_LARVA_STARVE_CYCLES)
							brood.Cut(i, i + 1)
					continue
				if(feeds_larva_meat)
					larva_income += WASP_LARVA_NUTRIENT
				L.time -= 1
				if(L.time <= 0)
					brood.Cut(i, i + 1)
					hatched++
			worker_bees_inside += hatched
			nutrilevel += larva_income

		nutrilevel = min(max(nutrilevel,-10),100)

		//PRODUCING QUEEN BEES
		if(reagents.get_reagent_amount(species.queen_product) >= 0.5 && nutrilevel > 10 && queen_bees_inside < species.max_queen_inside && worker_bees_inside > 1)
			queen_bees_inside++
			reagents.remove_reagent(species.queen_product, 0.5)
			worker_bees_inside--
		if(genome && genome.harvest_repeat > 0 && queen_bees_inside < species.max_queen_inside && nutrilevel > 10 && worker_bees_inside > 1)
			if(prob(BEE_HARVEST_QUEEN_CHANCE * genome.harvest_repeat))
				queen_bees_inside++
				worker_bees_inside--


		//PRODUCING WORKER BEES
		if(nutrilevel > 10 && queen_bees_inside > 0 && get_brood_room() > 0)
			if(genome && genome.yield > 0)
				var/available_brood = get_brood_room()
				var/birth_count = min(queen_bees_inside * genome.yield, available_brood)
				var/whole_births = floor(birth_count + BEE_BROOD_ROUNDING_EPSILON)
				var/partial_birth = birth_count - whole_births
				if(partial_birth > BEE_BROOD_ROUNDING_EPSILON && prob(partial_birth * 100))
					whole_births++
				whole_births = min(whole_births, available_brood)
				var/brood_fed = !species.feeds_larva_meat
				for(var/i = 1 to whole_births)
					brood.Add(new /datum/bee_brood(BEE_BROOD_STAGES * genome.maturation, brood_fed))

		// We're getting in dire need of nutrients, let's starve bees so others can survive
		else if (nutrilevel < -5 && worker_bees_inside >= 10)
			nutrilevel += 3
			worker_bees_inside--
			new species.corpse(get_turf(src))

		//We're low on nutrients, let's call back some bees to reduce our food costs
		else if (nutrilevel <= 0 && bees_outside_hive.len > 1)
			for (var/i = 1 to max(1,round(bees_outside_hive.len/3)))
				var/datum/bee/B = locate() in bees_outside_hive
				if (istype(B))
					B.homeCall()

		age_workers()
		var/air_tolerated = check_air()

		if(foreign_workers.len && world.time >= next_foreign_worker_leave)
			var/datum/bee/B = foreign_workers[1]
			foreign_workers.Cut(1, 2)
			if(B)
				var/mob/living/simple_animal/bee/B_mob = new /mob/living/simple_animal/bee(get_turf(src))
				B_mob.addBee(B)
				B_mob.mood_change(BEE_ROAMING)
				B_mob.update_icon()
			next_foreign_worker_leave = world.time + BEE_DISPLACE_INTERVAL

		for(var/i = rival_queens.len, i >= 1, i--)
			var/datum/bee/queen_bee/Q = rival_queens[i]
			if(world.time >= Q.rival_leave_time)
				rival_queens.Cut(i, i + 1)
				queen_bees_inside = max(0, queen_bees_inside - 1)
				var/mob/living/simple_animal/bee/B_mob = new /mob/living/simple_animal/bee(get_turf(src))
				B_mob.addBee(Q)
				B_mob.mood_change(BEE_ROAMING)
				B_mob.update_icon()

		//HANDLE TOXICITY
		for(var/datum/reagent/R in consume.reagents.reagent_list)
			if (species.toxic_reagents.Find(R.id))
				toxic += R.volume * species.toxic_reagents[R.id]
			if (R.id == MUTAGEN)
				damage = round(rand(0,3))

		if(toxic > 0)
			toxic -= 0.1
		toxic = min(100,max(0,toxic))

		//NOISE
		if(prob(2))
			playsound(src, 'sound/effects/bees.ogg', min(20+(reagents.total_volume),100), 1)

		update_icon()

		//SENDING OUT BEES
		var/production_threshold = genome ? genome.production : INSECT_GENOME_PRODUCTION
		if(air_tolerated && worker_bees_inside >= production_threshold && bees_outside_hive.len < 11)
			var/turf/T = get_turf(src)
			var/mob/living/simple_animal/bee/B_mob = new /mob/living/simple_animal/bee(T, src)
			var/datum/bee/B = null
			if (species.queen_wanders && queen_bees_inside > 0 && nutrilevel > 0 && worker_bees_inside > 15 && prob(nutrilevel/3))
				B = new species.queen_type(src)
				queen_bees_inside--
			else
				B = new species.bee_type(src)
				worker_bees_inside--
			bees_outside_hive.Add(B)
			if (wild == APIARY_WILDERNESS_DANGER)
				B.wild = 1 // out for blood!
			B_mob.addBee(B)
			if (faction)
				B_mob.faction = faction
			if (!campfire_calms() && (B.wild || (toxic > species.toxic_threshold_anger && prob(toxic/1.5))))//if our beehive is full of toxicity, bees will become ANGRY
				B_mob.mood_change(BEE_OUT_FOR_ENEMIES)
			else
				B_mob.mood_change(BEE_OUT_FOR_PLANTS)
			B_mob.update_icon()

		//OFF TO COLONIZE EMPTY BEE-HIVES
		var/exile_workers = BEE_EXILE_WORKERS
		if(genome && genome.spread == PLANT_SPREAD_VINE)
			exile_workers = BEE_VINE_EXILE_WORKERS
		if(queen_bees_inside > 1 && worker_bees_inside >= exile_workers)
			var/exiled = FALSE
			for(var/obj/machinery/apiary/A in range(src,5))
				if (exile_swarm(A))
					exiled = TRUE
					break
			if(!exiled && genome && genome.spread != PLANT_SPREAD_NONE)
				var/nest_chance = 0
				if(genome.spread == PLANT_SPREAD_CREEPER)
					nest_chance = BEE_CREEP_NEST_CHANCE
				else if(genome.spread == PLANT_SPREAD_VINE)
					nest_chance = BEE_VINE_NEST_CHANCE
				if(nest_chance && prob(nest_chance))
					create_exile_swarm(null)

		consume.reagents.clear_reagents()

/obj/machinery/apiary/can_overload()
	return 0

///////////////////////////WILD BEEHIVES////////////////////////////

/obj/structure/wild_apiary
	name = "wild bug hive"
	icon = 'icons/obj/apiary_bees_etc.dmi'
	icon_state = "apiary-wild-inprogress0"
	density = 0
	anchored = 1
	w_type = RECYK_WOOD
	flammable = TRUE
	thermal_mass = 20
	var/base_icon_state = "apiary-wild-inprogress"
	var/prefix = ""
	var/remaining_work = 10
	health = 20

/obj/structure/wild_apiary/New(turf/loc, var/p = "")
	prefix = p
	icon_state = "[prefix][base_icon_state]0"

/obj/structure/wild_apiary/proc/work()
	remaining_work--
	switch(remaining_work)
		if (1 to 3)
			icon_state = "[prefix][base_icon_state]2"
		if (4 to 6)
			icon_state = "[prefix][base_icon_state]1"
		if (7 to 9)
			icon_state = "[prefix][base_icon_state]0"
	if (remaining_work<=0)
		var/obj/machinery/apiary/wild/W = new /obj/machinery/apiary/wild(loc)
		W.icon_state = "[prefix][W.icon_state]"
		for (var/mob/living/simple_animal/bee/B_mob in loc)
			//The bees that built the hive become its starting population
			if (B_mob.intent == BEE_BUILDING)
				for(var/datum/bee/B in B_mob.bees)
					W.enterHive(B)
				qdel(B_mob)

			//Nearby homeless bees get a free invite.
			if (W.species && W.species == B_mob.bee_species && (B_mob.bees.len + W.worker_bees_inside + W.queen_bees_inside + W.brood.len + W.foreign_workers.len) <= MAX_BEES_PER_HIVE)
				for(var/datum/bee/B in B_mob.bees)
					W.enterHive(B)
				qdel(B_mob)
		qdel(src)

/obj/structure/wild_apiary/attack_hand(var/mob/user)
	to_chat(user,"<span class='warning'>You don't think you can harvest that one by hand. Gotta break it apart.</span>")

/obj/structure/wild_apiary/bullet_act(var/obj/item/projectile/P)
	. = ..()
	if(P.damage && P.damtype != HALLOSS)
		health -= P.damage
		updateHealth()

/obj/structure/wild_apiary/attackby(var/obj/item/O as obj, var/mob/user as mob)
	if(..())
		return
	else if(O.force)
		to_chat(user,"<span class='warning'>You hit \the [src] with your [O].</span>")
		O.on_attack(src, user)
		health -= O.force
		updateHealth()

/obj/structure/wild_apiary/proc/updateHealth()
	if(health <= 0)
		visible_message("<span class='notice'>\The [src] falls apart.</span>")
		qdel(src)

/obj/machinery/apiary/wild
	name = "hive"
	icon = 'icons/obj/apiary_bees_etc.dmi'
	icon_state = "apiary-wild"
	density = 1
	anchored = 1
	nutrilevel = 15

	cycledelay = 100

	health = 100

	//Cannot normally harvest the apiary other than by breaking it
	wild = APIARY_WILDERNESS_WILD

/obj/machinery/apiary/wild/bullet_act(var/obj/item/projectile/P)
	. = ..()
	if(P.damage && P.damtype != HALLOSS)
		health -= P.damage
		updateHealth()

/obj/structure/apiary/wild/attack_hand(var/mob/user)
	to_chat(user,"<span class='warning'>You don't think you can harvest that one by hand. Gotta break it apart.</span>")

/obj/machinery/apiary/wild/attackby(var/obj/item/O, var/mob/user)
	if(istype(O, /obj/item/queen_bee))
		to_chat(user, "<span class='warning'>This type of bee hive isn't fit for domesticated bees.</span>")
	else if(istype(O, /obj/item/weapon/reagent_containers/food/snacks/beezeez))
		to_chat(user, "<span class='warning'>These bees don't want your candies, they want your blood!</span>")
	else if(O.force)
		to_chat(user,"<span class='warning'>You hit \the [src] with your [O].</span>")
		if(queen_bees_inside || worker_bees_inside)
			angry_swarm(user)
		O.on_attack(src, user)
		health -= O.force
		updateHealth()
	else
		return ..()

/obj/machinery/apiary/wild/proc/updateHealth()
	if(health <= 0)
		visible_message("<span class='notice'>\The [src] falls apart.</span>")
		if(genome && genome.ligneous)
			drop_stack(/obj/item/stack/sheet/wood, get_turf(src), LIGNEOUS_NEST_WOOD, null)

		harvest_honeycombs()

		if (queen_bees_inside || worker_bees_inside || foreign_workers.len)
			empty_beehive()

		qdel(src)

/obj/machinery/apiary/wild/update_icon()
	overlays.len = 0
	if (on_fire)
		overlays += fire_overlay

/obj/machinery/apiary/wild/angry
	name = "angry-bee hive"
	icon = 'icons/obj/apiary_bees_etc.dmi'
	icon_state = "apiary-wild"
	density = 1
	anchored = 1
	nutrilevel = 100
	damage = 1.5
	toxic = 25

	cycledelay = 50

	//we'll allow those to start pumping out bees right away
	queen_bees_inside = 1
	worker_bees_inside = 20

	//Cannot normally harvest the apiary other than by breaking it
	//Those bees never stops being angry unless calm'd
	wild = APIARY_WILDERNESS_DANGER

	health = 100

/obj/machinery/apiary/wild/angry/New()
	..()
	reagents.add_reagent(ROYALJELLY,5)
	reagents.add_reagent(HONEY,75)
	reagents.add_reagent(NUTRIMENT, 4)
	reagents.add_reagent(SUGAR, 16)
	update_icon()
	initialize()

/obj/machinery/apiary/wild/angry/initialize()
	species = bees_species[BEESPECIES_NORMAL]
	set_genome(new species.genome_type)

/obj/machinery/apiary/wild/angry/process()
	if(world.time > (lastcycle + cycledelay))
		lastcycle = world.time

		if(!queen_bees_inside && !worker_bees_inside)
			return

		//PRODUCING WORKER BEES
		if(worker_bees_inside < 20)
			worker_bees_inside += queen_bees_inside

		age_workers()
		var/air_tolerated = check_air()

		//making noise
		if(prob(10))
			playsound(src, 'sound/effects/bees.ogg', min(20+(reagents.total_volume),100), 1)

		//sending out bees to KILL
		if(air_tolerated && worker_bees_inside >= 10 && bees_outside_hive.len < 15 && !campfire_calms())
			var/turf/T = get_turf(src)
			var/mob/living/simple_animal/bee/B_mob = new /mob/living/simple_animal/bee(T, src)
			var/datum/bee/B = new species.bee_type(src)
			//those bees never stops being angry unless calm'd
			B.wild = 1
			worker_bees_inside--
			bees_outside_hive.Add(B)
			B_mob.addBee(B)
			B_mob.mood_change(BEE_OUT_FOR_ENEMIES)
			B_mob.update_icon()


/obj/machinery/apiary/wild/angry/hornet
	name = "deadly hornet hive"
	icon = 'icons/obj/apiary_bees_etc.dmi'
	icon_state = "hornet_apiary-wild"
	density = 1
	anchored = 1
	nutrilevel = 100
	damage = 1//hornets are already pretty dangerous by themselves.
	toxic = 0

	cycledelay = 50

	//we'll allow those to start pumping out hornets right away
	queen_bees_inside = 1
	worker_bees_inside = 20

	//Cannot normally harvest the apiary other than by breaking it
	//Those bees never stops being angry unless calm'd
	wild = APIARY_WILDERNESS_DANGER

	health = 100

/obj/machinery/apiary/wild/angry/hornet/deployable
	worker_bees_inside = 8//will start producing hornets after a few seconds


/obj/machinery/apiary/wild/angry/hornet/New()
	..()
	reagents.clear_reagents()
	reagents.add_reagent(ROYALJELLY,15)
	reagents.add_reagent(NUTRIMENT, 64)
	reagents.add_reagent(SUGAR, 21)

/obj/machinery/apiary/wild/angry/hornet/initialize()
	species = bees_species[BEESPECIES_HORNET]
	set_genome(new species.genome_type)

#undef EXILE_RESTRICTION
