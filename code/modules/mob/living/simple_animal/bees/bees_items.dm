
/*

> queen bee packet
> bee net
> moveable apiary
> packet of BeezEez
> empty packet of BeezEez
> honeycomb
> The Ins and Outs of Apiculture - A Precise Art
> Deployable Hornet Hive

*/


////////////////////QUEEN BEE PACKET/////////////////////

////////////REGULAR BEES

/obj/item/queen_bee
	parent_type = /obj/item/seeds
	name = "queen bee packet"
	desc = "Place her into an apiary so she can get busy."
	icon = 'icons/obj/apiary_bees_etc.dmi'
	icon_state = "queen_larvae"
	w_class = W_CLASS_TINY
	var/datum/bee_species/species = null

/obj/item/queen_bee/New()
	..()
	if(SSobj && SSobj.initialized)
		initialize()

/obj/item/queen_bee/initialize()
	if(!species)
		species = bees_species[BEESPECIES_NORMAL]
	..()

/obj/item/queen_bee/update_seed()
	if(!seed && species)
		seed = new species.genome_type
		if(SSplant)
			var/datum/seed/baseline = SSplant.seeds[seed.name]
			if(baseline)
				seed.uid = baseline.uid
				seed.roundstart = baseline.roundstart
	update_appearance()

/obj/item/queen_bee/update_appearance()
	if(!seed)
		return
	name = "[initial(name)] ([seed.seed_name])"

/obj/item/queen_bee/examine_genome(mob/user)
	if(species)
		to_chat(user, "<span class='info'>The [species.common_name] queen inside looks [species.angery ? "feisty" : "placid"].</span>")

/obj/item/queen_bee/can_be_planted()
	return FALSE

/obj/item/queen_bee/proc/on_insertion(var/obj/machinery/apiary/A,var/mob/user)
	return

/////////////////CHILL BUG PACKET

/obj/item/queen_bee/chill
	name = "chill bug queen packet"
	desc = "Place her into an apiary so she can get busy. This species is particularly non-violent. Produces wax with calming properties."
	icon = 'icons/obj/apiary_bees_etc.dmi'
	icon_state = "chill_queen_larvae"
	w_class = W_CLASS_TINY
	species = null

/obj/item/queen_bee/chill/initialize()
	species = bees_species[BEESPECIES_VOX]
	..()

/////////////////HORNET PACKET

/obj/item/queen_bee/hornet
	name = "hornet queen packet"
	desc = "Place her into an apiary so she can get busy. The queen will remember you and teach its spawn not to attack you. Don't forget to pour some beez-ez as hornets do not pollinate."
	icon = 'icons/obj/apiary_bees_etc.dmi'
	icon_state = "hornet_queen_larvae"
	w_class = W_CLASS_TINY
	species = null

/obj/item/queen_bee/hornet/initialize()
	species = bees_species[BEESPECIES_HORNET]
	..()

/obj/item/queen_bee/hornet/on_insertion(var/obj/machinery/apiary/A,var/mob/user)
	if (!A||!user)
		return
	A.faction = "\ref[user]"


////////////////////BEE SMOKER/////////////////////

/obj/item/weapon/bee_smoker
	name = "bee smoker"
	desc = "A metal canister with a spout and bellows, used to puff cool smoke over a hive."
	icon = 'icons/obj/apiary_bees_etc.dmi'
	icon_state = "bee_smoker"
	item_state = "bee_smoker"
	inhand_states = list("left_hand" = 'icons/mob/in-hand/left/beekeeping.dmi', "right_hand" = 'icons/mob/in-hand/right/beekeeping.dmi')
	w_class = W_CLASS_SMALL
	starting_materials = list(MAT_IRON = CC_PER_SHEET_METAL * BEE_SMOKER_METAL_COST)
	w_type = RECYK_METAL
	var/fuel = 0

/obj/item/weapon/bee_smoker/attackby(var/obj/item/W, var/mob/user)
	if(istype(W, /obj/item/stack/sheet/wood))
		if(fuel >= BEE_SMOKER_MAX_FUEL)
			to_chat(user, "<span class='warning'>\The [src] is already full.</span>")
			return
		var/obj/item/stack/sheet/wood/planks = W
		if(!planks.use(1))
			return
		fuel = min(fuel + BEE_SMOKER_FUEL_PER_PLANK, BEE_SMOKER_MAX_FUEL)
		to_chat(user, "<span class='notice'>You pack [planks.singular_name] into \the [src].</span>")
		return
	if(istype(W, /obj/item/weapon/paper))
		if(fuel >= BEE_SMOKER_MAX_FUEL)
			to_chat(user, "<span class='warning'>\The [src] is already full.</span>")
			return
		var/paper_name = W.name
		qdel(W)
		fuel = min(fuel + BEE_SMOKER_FUEL_PER_PAPER, BEE_SMOKER_MAX_FUEL)
		to_chat(user, "<span class='notice'>You stuff \the [paper_name] into \the [src].</span>")
		return
	return ..()

/obj/item/weapon/bee_smoker/attack_self(var/mob/user)
	puff(get_turf(user), user)

/obj/item/weapon/bee_smoker/afterattack(var/atom/A, var/mob/user, var/proximity_flag, var/click_parameters)
	var/turf/T = get_turf(A)
	if(!T)
		return
	if(get_dist(user, T) > BEE_SMOKER_RANGE)
		to_chat(user, "<span class='warning'>\The [src] cannot reach that far.</span>")
		return
	puff(T, user)

/obj/item/weapon/bee_smoker/proc/puff(var/turf/T, var/mob/user)
	if(!T)
		return FALSE
	if(user && !(T in view(BEE_SMOKER_RANGE, user)))
		to_chat(user, "<span class='warning'>You can't see that spot from here.</span>")
		return FALSE
	if(fuel < BEE_SMOKER_FUEL_PER_PUFF)
		if(user)
			to_chat(user, "<span class='warning'>\The [src] is empty.</span>")
		return FALSE
	fuel -= BEE_SMOKER_FUEL_PER_PUFF
	if(user)
		user.visible_message("<span class='notice'>[user] works the bellows of \the [src], sending out a cloud of smoke.</span>", "<span class='notice'>You work the bellows of \the [src], sending out a cloud of smoke.</span>")
	var/datum/effect/system/smoke_spread/smoke = new /datum/effect/system/smoke_spread()
	smoke.set_up(BEE_SMOKER_PUFF_TILES, TRUE, T)
	smoke.start()
	return TRUE


////////////////////BUG NET/////////////////////

/obj/item/weapon/bee_net
	name = "bug net"
	desc = "For catching insects."
	icon = 'icons/obj/apiary_bees_etc.dmi'
	icon_state = "bee_net"
	item_state = "bee_net"
	w_class = W_CLASS_MEDIUM
	inhand_states = list("left_hand" = 'icons/mob/in-hand/left/beekeeping.dmi', "right_hand" = 'icons/mob/in-hand/right/beekeeping.dmi')
	var/list/caught_bees = list()
	var/datum/bee_species/current_species = null
	var/capacity = MAX_BEES_PER_NET

/obj/item/weapon/bee_net/bluespace
	name = "bluespace bug net"
	desc = "A bug net woven with bluespace fibres, capable of holding an unlimited number of insects."
	capacity = null
	color = "#66ccff"

/obj/item/weapon/bee_net/examine(mob/user)
	..()
	if(caught_bees.len == 1)
		to_chat(user, "<span class='info'>There's only 1 caught [current_species.common_name] in it!</span>")
		return
	if(caught_bees.len > 0)
		to_chat(user, "<span class='info'>There's [caught_bees.len] caught [current_species.common_name]\s in it!</span>")
	else
		to_chat(user, "<span class='info'>It has no bugs in it.</span>")

/obj/item/weapon/bee_net/afterattack(var/atom/A, var/mob/user, var/proximity_flag, var/click_parameters)
	if(!proximity_flag)
		return
	if(istype(A,/obj/machinery/apiary))
		return
	var/turf/T = get_turf(A)
	if(user.a_intent == I_GRAB)
		var/mob/living/simple_animal/bee/queen_swarm = null
		var/any_swarm = FALSE
		for(var/mob/living/simple_animal/bee/S in T)
			any_swarm = TRUE
			if(locate(/datum/bee/queen_bee) in S.bees)
				queen_swarm = S
				break
		if(!queen_swarm)
			if(any_swarm)
				to_chat(user, "<span class='warning'>There's no queen in that swarm to sort out.</span>")
			else
				to_chat(user, "<span class='warning'>There are no bugs in front of you!</span>")
			return
		if (capacity && caught_bees.len >= capacity)
			to_chat(user, "<span class='warning'>There are too many [current_species.common_name]\s inside \the [src] already! You have to release some before you can catch more.</span>")
			return
		if (current_species && current_species != queen_swarm.bee_species)
			to_chat(user, "<span class='warning'>You gotta empty \the [src] of [current_species.common_name]\s before you can catch [queen_swarm.bee_species.common_name]\s with it!</span>")
			return
		var/datum/bee/queen_bee/queen = locate(/datum/bee/queen_bee) in queen_swarm.bees
		var/datum/bee_species/queen_species = queen_swarm.bee_species
		user.visible_message("<span class='notice'>[user] starts sorting through the [queen_species.common_name]\s for the queen.</span>", "<span class='notice'>You start sorting through the [queen_species.common_name]\s for the queen.</span>")
		var/gloved = FALSE
		if(ishuman(user))
			var/mob/living/carbon/human/H = user
			if(H.gloves)
				gloved = TRUE
		var/mob/previous_target = queen_swarm.target
		var/turf/previous_target_turf = queen_swarm.target_turf
		var/angry_at_user = queen_swarm.intent == BEE_OUT_FOR_ENEMIES && queen_swarm.target == user
		if(queen_species.stings_while_sorting && !gloved)
			queen_swarm.target = user
			queen_swarm.target_turf = get_turf(user)
			queen_swarm.AttackTarget()
			if(!angry_at_user)
				queen_swarm.target = previous_target
				queen_swarm.target_turf = previous_target_turf
		queen_swarm.sorting++
		var/sorted = do_after(user, queen_swarm, BEE_QUEEN_SORT_TIME)
		if(!queen_swarm.gcDestroyed)
			queen_swarm.sorting = max(0, queen_swarm.sorting - 1)
		if(!sorted)
			return
		if(queen_swarm.gcDestroyed || !(queen in queen_swarm.bees))
			to_chat(user, "<span class='warning'>The queen slipped away before you could net her.</span>")
			return
		queen_swarm.bees.Remove(queen)
		queen.mob = null
		queen.home = null
		if(queen_swarm.home)
			queen_swarm.home.bees_outside_hive.Remove(queen)
		caught_bees.Add(queen)
		current_species = queen_species
		if(queen_swarm.bees.len)
			queen_swarm.updateDamage()
		else
			qdel(queen_swarm)
		user.visible_message("<span class='notice'>[user] sorts the [queen_species.common_name] queen out of the swarm.</span>", "<span class='notice'>You sort the [queen_species.common_name] queen out of the swarm.</span>")
		return
	var/caught = FALSE
	for(var/mob/living/simple_animal/bee/B in T)
		if (capacity && caught_bees.len >= capacity)
			to_chat(user, "<span class='warning'>There are too many [current_species.common_name]\s inside \the [src] already! You have to release some before you can catch more.</span>")
			return

		if (current_species)
			if (current_species != B.bee_species)
				to_chat(user, "<span class='warning'>You gotta empty \the [src] of [current_species.common_name]\s before you can catch [B.bee_species.common_name]\s with it!</span>")
				return
		else
			current_species = B.bee_species

		caught = TRUE
		var/wet = B.is_wet()
		var/campfire_calmed = B.home && B.home.campfire_calms()
		if(wet || B.calmed > 0 || (B.intent != BEE_OUT_FOR_ENEMIES))
			if (wet || !B.bee_species.angery || prob(max(0,100-B.bees.len*5)))
				var/list/caught_now = list()
				var/list/slipped = list()
				for (var/datum/bee/BEES in B.bees)
					if(BEES.genome && BEES.genome.juicy == PLANT_JUICY_SLIPPERY)
						slipped += BEES
					else
						caught_now += BEES
				for (var/datum/bee/BEES in caught_now)
					caught_bees.Add(BEES)
					B.bees.Remove(BEES)
					BEES.home = null
					if (B.home)
						B.home.bees_outside_hive.Remove(BEES)
				if(caught_now.len)
					user.visible_message("<span class='notice'>[user] nets some [B.bee_species.common_name]\s.</span>","<span class='notice'>You net up some of the [B.bee_species.common_name]\s.</span>")
				if(slipped.len)
					user.visible_message("<span class='warning'>[user] swings at some [B.bee_species.common_name]\s, but the slippery ones slip free!</span>","<span class='warning'>The slippery [B.bee_species.common_name]\s slip out of your net!</span>")
				if(B.bees.len)
					B.updateDamage()
				else
					qdel(B)
				B = null
			else
				user.visible_message("<span class='warning'>[user] swings at some [B.bee_species.common_name]\s, they don't seem to like it.</span>","<span class='warning'>You swing at some [B.bee_species.common_name]\s, they don't seem to like it.</span>")
		else
			user.visible_message("<span class='warning'>[user] swings at some [B.bee_species.common_name]\s, they don't seem to like it.</span>","<span class='warning'>The [B.bee_species.common_name]\s are too angry to let themselves get caught.</span>")
		if(B)
			if(campfire_calmed)
				B.calming()
				B.target = null
			else
				B.intent = BEE_OUT_FOR_ENEMIES
				B.target = user
	if(!caught)
		to_chat(user, "<span class='warning'>There are no bugs in front of you!</span>")

	if (!caught_bees.len)
		current_species = null

/obj/item/weapon/bee_net/attack_self(var/mob/user)
	empty_bees()

/obj/item/weapon/bee_net/verb/empty_bees()
	set src in usr
	set name = "Empty bee net"
	set category = "Object"
	var/mob/living/carbon/M
	if(isliving(usr))
		M = usr

	if (caught_bees.len > 0)
		var/max_release = BEE_NET_MAX_RELEASE_SWARMS * MAX_BEES_PER_SWARM
		var/partial_release = caught_bees.len > max_release
		if (current_species.angery)
			if(partial_release)
				to_chat(M, "<span class='warning'>You shake some of the [current_species.common_name]\s out of \the [src]. They are furious!</span>")
			else
				to_chat(M, "<span class='warning'>You empty \the [src]. The [current_species.common_name]\s are furious!</span>")
		else
			if(partial_release)
				to_chat(M, "<span class='notice'>You shake some of the [current_species.common_name]\s out of \the [src].</span>")
			else
				to_chat(M, "<span class='notice'>You empty \the [src].</span>")
		var/released_swarms = 0
		while(caught_bees.len > 0 && released_swarms < BEE_NET_MAX_RELEASE_SWARMS)
			var/mob/living/simple_animal/bee/B = new(get_turf(src))
			var/swarm_size = min(MAX_BEES_PER_SWARM, caught_bees.len)
			for (var/i = 1 to swarm_size)
				var/datum/bee/BEE = pick(caught_bees)
				caught_bees.Remove(BEE)
				if (current_species.angery)
					BEE.intent = BEE_OUT_FOR_ENEMIES
				B.addBee(BEE)
			if (current_species.angery)
				B.intent = BEE_OUT_FOR_ENEMIES
				B.target = M
			released_swarms++
		if(caught_bees.len > 0)
			to_chat(M, "<span class='warning'>Some of the [current_species.common_name]\s are still inside \the [src].</span>")
		else
			current_species = null
	else
		to_chat(M, "<span class='warning'>There are no bees inside the net!</span>")


/obj/item/apiary
	name = "apiary kit"
	icon = 'icons/obj/apiary_bees_etc.dmi'
	icon_state = "apiary_item"
	item_state = "apiary"
	inhand_states = list("left_hand" = 'icons/mob/in-hand/left/beekeeping.dmi', "right_hand" = 'icons/mob/in-hand/right/beekeeping.dmi')
	w_class = W_CLASS_HUGE
	w_type = RECYK_WOOD
	flammable = TRUE
	throwforce = 5
	var/buildtype = /obj/machinery/apiary

/obj/item/apiary/attack_self(var/mob/user)
	to_chat(user, "<span class='warning'>You must build this kit on an empty and adjacent floor.</span>")

/obj/item/apiary/afterattack(var/atom/A, var/mob/living/user, var/proximity_flag, var/click_parameters)
	if(!proximity_flag)
		to_chat(user, "<span class='warning'>You must build this kit on an empty and adjacent floor.</span>")
		return
	if (!isturf(A))
		return
	var/turf/T = A
	if(!T.density && !T.has_dense_content())
		build_apiary(user, T)

/obj/item/apiary/proc/build_apiary(var/mob/user, var/turf/T)
	if (!T)
		T = get_turf(src)
	if (!isfloor(T) || T.has_dense_content())
		to_chat(user, "<span class='warning'>There is no room to build an apiary there!</span>")
		return

	if(do_after(user, T, 25))
		playsound(src, 'sound/items/Deconstruct.ogg', 50, 1)
		user.drop_item(src, force_drop = 1)
		new buildtype(T)
		qdel(src)

/obj/item/stack/bee_eggs
	name = "bee eggs"
	singular_name = "bee egg"
	desc = "A clutch of bee eggs, each carrying the genome of the hive they came from."
	icon = 'icons/obj/apiary_bees_etc.dmi'
	icon_state = "bee_eggs"
	item_state = "egg"
	w_class = W_CLASS_TINY
	max_amount = BEE_EGGS_MAX_AMOUNT
	w_type = RECYK_BIOLOGICAL
	var/datum/seed/genome = null

/obj/item/stack/bee_eggs/New(var/loc, var/amount=null, var/datum/seed/genome)
	..()
	if(genome)
		src.genome = genome

/obj/item/stack/bee_eggs/can_stack_with(obj/item/other_stack)
	if(ispath(other_stack))
		return ..()
	if(!istype(other_stack, /obj/item/stack/bee_eggs))
		return FALSE
	var/obj/item/stack/bee_eggs/E = other_stack
	if(genome != E.genome && (!genome || !E.genome || !genome.same_line(E.genome)))
		return FALSE
	return ..(other_stack)

/obj/item/stack/bee_eggs/transfer_data_from(var/obj/item/stack/bee_eggs/S, var/amount)
	..()
	if(istype(S, /obj/item/stack/bee_eggs) && !genome)
		genome = S.genome

/obj/item/weapon/reagent_containers/food/snacks/beezeez
	name = "packet of BeezEez"
	desc = "Delicious nutrients for domesticated bees. Helps jumpstarting a new colony, and purging an existing one from toxins."
	icon = 'icons/obj/apiary_bees_etc.dmi'
	icon_state = "beezeez"
	trash = /obj/item/trash/beezeez
	volume = 3

/obj/item/weapon/reagent_containers/food/snacks/beezeez/New()
	..()
	reagents.add_reagent(NUTRIMENT, 3)
	bitesize = 1


/obj/item/trash/beezeez
	name = "empty packet of BeezEez"
	icon = 'icons/obj/apiary_bees_etc.dmi'
	icon_state = "beezeez-empty"

/obj/item/weapon/reagent_containers/food/snacks/wasp_larva
	name = "wasp larva"
	desc = "A plump, wriggling wasp larva. It is rich in nutrients."
	icon = 'icons/obj/apiary_bees_etc.dmi'
	icon_state = "wasp_larva"
	w_class = W_CLASS_TINY

/obj/item/weapon/reagent_containers/food/snacks/wasp_larva/New()
	..()
	reagents.add_reagent(NUTRIMENT, WASP_LARVA_NUTRIENT)
	bitesize = 2


/obj/item/weapon/reagent_containers/food/snacks/honeycomb
	name = "honeycomb"
	icon_state = "honeycomb"
	desc = "Dripping with sugary sweetness. Grind it to separate the honey."
	starting_materials = list(MAT_WAX = 4*CC_PER_SHEET_WAX)
	var/list/authentic = list()
	var/datum/seed/genome = null

/obj/item/weapon/reagent_containers/food/snacks/honeycomb/attackby(obj/item/W, mob/user)
	if(genome && genome.ligneous && (W.sharpness_flags & (CHOPWOOD|SHARP_BLADE)))
		to_chat(user, "<span class='notice'>You cut \the [src] into wooden planks.</span>")
		playsound(loc, 'sound/effects/woodcutting.ogg', 50, 1)
		drop_stack(/obj/item/stack/sheet/wood, get_turf(user), LIGNEOUS_COMB_WOOD, user)
		qdel(src)
		return
	return ..()

/obj/item/weapon/reagent_containers/food/snacks/honeycomb/New()
	. = ..()
	reagents.add_reagent(HONEY,10)
	reagents.add_reagent(NUTRIMENT, 0.5)
	reagents.add_reagent(SUGAR, 2)
	bitesize = 2

	var/image/I = image('icons/obj/food.dmi', icon_state="honeycomb-color")
	I.color = mix_color_from_reagents(reagents.reagent_list)
	icon_state = "honeycomb-base"
	extra_food_overlay.overlays += I
	var/image/glint = image('icons/obj/food.dmi',icon_state="honeycomb-glint")
	glint.blend_mode = BLEND_ADD
	extra_food_overlay.overlays += glint

	update_icon()

/obj/item/weapon/reagent_containers/food/snacks/honeycomb/chill
	name = "honeycomb"
	icon_state = "honeycomb"

/obj/item/weapon/reagent_containers/food/snacks/honeycomb/chill/New()
	. = ..()
	reagents.clear_reagents()
	reagents.add_reagent(CHILLWAX,10)
	reagents.add_reagent(NUTRIMENT, 0.5)
	reagents.add_reagent(SUGAR, 2)
	bitesize = 2

	var/image/I = image('icons/obj/food.dmi', icon_state="honeycomb-color")
	I.color = mix_color_from_reagents(reagents.reagent_list)
	icon_state = "chill_honeycomb-base"
	var/image/glint = image('icons/obj/food.dmi',icon_state="honeycomb-glint")
	glint.blend_mode = BLEND_ADD
	extra_food_overlay.overlays.len = 0
	extra_food_overlay.overlays += I
	extra_food_overlay.overlays += glint
	update_icon()

/obj/item/weapon/reagent_containers/food/snacks/honeycomb/proc/authentify()
	authentic = list()
	for (var/datum/reagent/R in reagents.reagent_list)
		authentic[R.id] = R.volume

/obj/item/weapon/reagent_containers/food/snacks/honeycomb/proc/verify()
	for (var/datum/reagent/R in reagents.reagent_list)
		if (!(R.id in authentic) || (authentic[R.id] != R.volume))//making sure that no reagent has been added or changed
			return FALSE
		else
			authentic -= R.id

	if (authentic.len <= 0)//are we sure no reagent has been removed shomehow
		return TRUE
	return FALSE

/obj/item/weapon/book/manual/hydroponics_beekeeping
	name = "The Ins and Outs of Apiculture - A Precise Art"
	icon_state ="bookHydroponicsBees"
	item_state ="bookHydroponicsBees"
	author = "Beekeeper Dave"
	title = "The Ins and Outs of Apiculture - A Precise Art"
	id = 33
	dat = {"<html>
				<head>
				<style>
				h1 {font-size: 18px; margin: 15px 0px 5px;}
				h2 {font-size: 15px; margin: 15px 0px 5px;}
				li {margin: 2px 0px 2px 15px;}
				ul {list-style: none; margin: 5px; padding: 0px;}
				ol {margin: 5px; padding: 0px 15px;}
				</style>
				</head>
				<body>
				<h3>Raising Bees</h3>

				Bees are loving but fickle creatures. Don't mess with their hive or annoy them, and you'll avoid their ire.
				If you must get on their bad side, make sure to equip proper protection gear, or sufficiently impermeable clothing to reduce the chances of getting stung.
				Bee nets allow you to pick up bees, but if there's a lot of them they might get mad at you, at which point you'll have to deal with them first:
				smoke or a nearby lit campfire will calm them, while spraying water over them soaks their wings and drops them to the ground where you can net or stomp them.
				For that reason, make sure to carry an extinguisher, water sprayer, or a way to make smoke at all times.
				Beezeez is a mixture of pollen pellets fit for the nutrition of domesticated bees. Excellent to kickstart a colony, or reduce one's toxicity.
				Other than that, bees are excellent pets for all the family and are excellent caretakers of one's garden:
				having a hive or two around will aid in the longevity and growth rate of plants, but be careful, toxic plants will eventually harm your colony.

				<h3>Dealing with Feral Bees</h3>

				If someone attacks the hive or some of the bees, you can bet that they won't like it and retaliate with murderous intent.
				To fix such a situation, you will have to capture the bees and place them back into their apiary. Doing so is a two step process.
				But before that, you'll want to acquire yourself a Bio suit to protect yourself from stings.
				First you need to stop them: smoke or a lit campfire will calm them, while spraying them with water will soak their wings and drop them to the ground.
				Once the bees are calmed or soaking wet, swing your bee net at them. If the bees are still angry and dry, you will only anger them further!
				It is strongly disadvised to empty your bee net anywhere beside in the apiary, you might have to deal with an even more ferocious outbreak if you empty your net
				outside after having caught them all.

				<h3>Collecting Honeycombs</h3>

				Collecting honeycombs is a relatively simple process that can be done by hand, but you'll need to make some preparations, such as getting a beekeeping suit and ways to calm down the bees.
				The bees will become aggressive as soon as you start harvesting. After you calm them, they will naturally return to their apiary.
				The honeycombs harvested this way are full of honey, you can grind them to process the liquid, then place it in a Condimaster to conserve it in a honey pot.
				Or you can just eat the honeycombs if you feel like it,	they are delicious. You can produce a high variety of flavoured honey by having your bees harvest various plants.


				</body>
				</html>
				"}

/obj/item/deployable_wild_hornet_hive
	name = "deployable wild hornet hive"
	desc = "Cannot be picked up anymore once dropped or thrown."
	icon = 'icons/obj/apiary_bees_etc.dmi'
	icon_state = "hornet_apiary-wild"
	item_state = "trashbag"
	w_class = W_CLASS_SMALL

/obj/item/deployable_wild_hornet_hive/proc/spawn_hive(var/turf/T)
	if (!gcDestroyed && loc)
		if(!T)
			T = get_turf(src)
		playsound(get_turf(src), 'sound/weapons/hivehand_empty.ogg', 75, 1, -2)
		new /obj/machinery/apiary/wild/angry/hornet/deployable(T)
		qdel(src)


/obj/item/deployable_wild_hornet_hive/dropped(var/mob/user)
	..()
	spawn(1)//no way around it since throwing also drops the item
	if (isturf(loc) && !throwing)
		spawn_hive()

/obj/item/deployable_wild_hornet_hive/afterattack(var/atom/A, var/mob/living/user, var/proximity_flag, var/click_parameters)
	if(!proximity_flag)
		return
	var/turf/T = get_turf(A)
	if(!T.density && !T.has_dense_content())
		spawn_hive(T)

/obj/item/deployable_wild_hornet_hive/throw_impact(atom/hit_atom)
	spawn_hive()
