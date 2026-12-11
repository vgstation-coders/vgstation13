
/obj/machinery/processor
	name = "Food Processor"
	icon = 'icons/obj/kitchen.dmi'
	icon_state = "processor"
	density = 1
	anchored = 1
	var/broken = 0
	var/processing = 0
	var/opened = 0.0

	machine_flags = SCREWTOGGLE | CROWDESTROY | WRENCHMOVE | FIXED2WORK

	use_power = MACHINE_POWER_USE_IDLE
	idle_power_usage = 20
	active_power_usage = 500
	var/time_coeff = 1
	var/content_limit = 3

/********************************************************************
**   Adding Stock Parts to VV so preconstructed shit has its candy **
********************************************************************/
/obj/machinery/processor/initialize(mapload)
	. = ..()

	component_parts = newlist(
		/obj/item/weapon/circuitboard/processor,
		/obj/item/weapon/stock_parts/scanning_module,
		/obj/item/weapon/stock_parts/manipulator,
		/obj/item/weapon/stock_parts/manipulator
	)

	RefreshParts()

/obj/machinery/processor/RefreshParts()
	var/manipcount = 0
	var/scancount = 0
	for(var/obj/item/weapon/stock_parts/SP in component_parts)
		if(istype(SP, /obj/item/weapon/stock_parts/manipulator))
			manipcount += SP.rating
		if(istype(SP, /obj/item/weapon/stock_parts/scanning_module))
			scancount += SP.rating
	time_coeff = 2/manipcount
	content_limit = 3 * scancount

/datum/food_processor_process
	var/input
	var/output
	var/time = 40

/datum/food_processor_process/proc/process(loc, what)
	if (output && loc)
		new output(loc)
	if (what)
		QDEL_NULL(what)

/* objs */
/datum/food_processor_process/poison/process(loc, atom/movable/what)
	if(loc && istype(what,/obj/item/weapon/reagent_containers/food/snacks/meat))
		var/obj/item/weapon/reagent_containers/food/snacks/meat/M = what
		if(M.poisonsacs)
			M.poisonsacs.forceMove(loc)
			M.poisonsacs = null
			M.desc = "An excellent [M.name]!"
			M.reagents.del_reagent(TOXIN)
			M.reagents.del_reagent(CARPOTOXIN)
		what.forceMove(loc)

/datum/food_processor_process/poison/spiderleg
	input = /obj/item/weapon/reagent_containers/food/snacks/meat/spiderleg

/datum/food_processor_process/poison/spidermeat
	input = /obj/item/weapon/reagent_containers/food/snacks/meat/spidermeat

/datum/food_processor_process/poison/carpmeat
	input = /obj/item/weapon/reagent_containers/food/snacks/meat/carpmeat

/datum/food_processor_process/food/meat
	input = /obj/item/weapon/reagent_containers/food/snacks/meat
	output = /obj/item/weapon/reagent_containers/food/snacks/faggot/processed

/datum/food_processor_process/food/potato
	input = /obj/item/weapon/reagent_containers/food/snacks/grown/potato
	output = /obj/item/weapon/reagent_containers/food/snacks/fries/processed

/datum/food_processor_process/food/diamondcarrot
	input = /obj/item/weapon/reagent_containers/food/snacks/grown/carrot/diamond
	output = /obj/item/weapon/reagent_containers/food/snacks/diamondfries/processed

/datum/food_processor_process/food/carrot
	input = /obj/item/weapon/reagent_containers/food/snacks/grown/carrot
	output = /obj/item/weapon/reagent_containers/food/snacks/carrotfries/processed

/datum/food_processor_process/food/soybeans
	input = /obj/item/weapon/reagent_containers/food/snacks/grown/soybeans
	output = /obj/item/weapon/reagent_containers/food/snacks/soydope/processed


/datum/food_processor_process/food/process(loc, var/obj/what)
	var/processed = new output(loc)
	what.reagents.trans_to(processed, what.reagents.total_volume)
	qdel(what)

/* beeswax */
/datum/food_processor_process/beeswax
	input = /obj/item/weapon/reagent_containers/food/snacks/honeycomb
	output = /obj/item/stack/sheet/wax

/datum/food_processor_process/beeswax/process(loc, var/obj/what)
	var/obj/item/stack/sheet/wax/processed_wax = new (loc)
	processed_wax.amount = WAX_PER_HONEYCOMB
	processed_wax.color = mix_color_from_reagents(what.reagents.reagent_list)
	qdel(what)

/* mobs */
/datum/food_processor_process/mob/slime
	input = /mob/living/carbon/slime
	output

/datum/food_processor_process/mob/slime/process(loc, what)
	var/mob/living/carbon/slime/S = what
	var/C = S.cores
	if(S.stat != DEAD)
		S.forceMove(loc)
		S.visible_message("<span class='notice'>[S] crawls free of the processor!</span>")
		return
	score.slimes++
	for(var/i = 1, i <= C, i++)
		new S.coretype(loc)
		feedback_add_details("slime_core_harvested","[replacetext(S.colour," ","_")]")
	..()

/datum/food_processor_process/mob/voxchicken //Do not relocate please I will cry; I tried sorting all fancylike with some help, but it seems the file is scuffed beyond my mortal means
	input = /mob/living/carbon/monkey/vox
	output = /obj/item/weapon/reagent_containers/food/snacks/vox_nuggets

/datum/food_processor_process/mob/monkey
	input = /mob/living/carbon/monkey
	output = null

/datum/food_processor_process/mob/monkey/process(loc, what)
	var/mob/living/carbon/monkey/O = what
	if (O.client) //grief-proof
		O.visible_message("<span class='notice'>[O] suddenly jumps out of \the [O.loc]!</span>", \
				"You jump out from the processor", \
				"You hear a slimy sound")
		O.forceMove(loc)
		return
	var/obj/item/weapon/reagent_containers/glass/bucket/bucket_of_blood = new(loc)
	O.take_blood(bucket_of_blood, 70)
	..()

/datum/food_processor_process/mob/chicken
	input = /mob/living/simple_animal/chicken
	output = /obj/item/weapon/reagent_containers/food/snacks/chicken_nuggets

/datum/food_processor_process/mob/chicken/process(loc, what)
	playsound(loc, 'sound/machines/ya_dun_clucked.ogg', 50, 1)
	..()

/datum/food_processor_process/mob/voxchicken/process(loc, what)
	playsound(loc, 'sound/machines/ya_dun_clucked.ogg', 50, 1)
	..()

/datum/food_processor_process/mob/chick
	input = /mob/living/simple_animal/chick
	output = /obj/item/weapon/reagent_containers/food/snacks/chicken_nuggets

/datum/food_processor_process/mob/chick/process(loc, what)
	playsound(loc, 'sound/machines/ya_dun_clucked.ogg', 50, 1)
	..()

/datum/food_processor_process/mob/human
	input = /mob/living/carbon/human
	output = null

/datum/food_processor_process/mob/human/process(loc, what)
	var/mob/living/carbon/human/target = what
	if (istype(target.wear_suit,/obj/item/clothing/suit/chickensuit) && istype(target.head,/obj/item/clothing/head/chicken))
		target.visible_message("<span class='danger'>Bwak! Bwak! Bwak!</span>")
		playsound(loc, 'sound/machines/ya_dun_clucked.ogg', 50, 1)
		target.canmove = 0
		target.icon = null
		target.invisibility = 101
		target.setDensity(FALSE)
		var/throwzone = list()
		for(var/turf/T in orange(loc,4))
			throwzone += T
		for(var/obj/I in target.contents)
			I.forceMove(loc)
			I.throw_at(pick(throwzone),rand(2,5),0)
		hgibs(loc, target.virus2, target.dna, target.species.flesh_color, target.species.blood_color)
		QDEL_NULL(target)
		for(var/i = 1;i<=6;i++)
			new /obj/item/weapon/reagent_containers/food/snacks/chicken_nuggets(loc)
			sleep(2)
		..()
	else
		target.forceMove(loc)
		target.visible_message("<span class='danger'>The processor's safety protocols won't allow it to cut something that looks human!</span>")

/obj/machinery/processor/proc/select_recipe(var/X)
	for (var/Type in typesof(/datum/food_processor_process) - /datum/food_processor_process - /datum/food_processor_process/mob)
		var/datum/food_processor_process/P = new Type()
		if (!istype(X, P.input))
			continue
		return P
	return 0

/obj/machinery/processor/crowbarDestroy(mob/user, obj/item/tool/crowbar/I)
	if(contents.len)
		to_chat(user, "You can't do that while something is loaded in \the [src].")
		return 0
	return ..()

/obj/machinery/processor/attackby(var/obj/item/O, var/mob/user)
	if(..())
		return 1

	if(istype(O, /obj/item/weapon/storage/bag/plants))
		return fill(O, user)

	return add_to(O, user)

/obj/machinery/processor/suicide_act(var/mob/living/user)
	to_chat(viewers(user), "<span class='danger'>[user] is sticking \his head inside the [src] and turning it on! It looks like \he's trying to commit suicide!</span>")
	if(ishuman(user))
		var/mob/living/carbon/human/H = user
		var/datum/organ/external/head/head_organ = H.get_organ(LIMB_HEAD)
		if(head_organ)
			head_organ.explode()
		else
			user.gib()
	else
		user.gib()
	return (SUICIDE_ACT_BRUTELOSS)

/obj/machinery/processor/conveyor_act(var/atom/movable/AM, var/obj/machinery/conveyor/CB)
	if(src.processing || is_full())
		return FALSE
	if(istype(AM, /obj/item/weapon/storage/bag/plants))
		var/obj/item/weapon/storage/bag/plants/bag = AM
		var/items_transferred = 0
		for(var/obj/item/item in bag.contents)
			var/datum/food_processor_process/recipe = select_recipe(item)
			if (!recipe)
				continue
			bag.remove_from_storage(item,src)
			items_transferred++
		if(items_transferred == 0 && !is_full())
			return FALSE
	else
		if(ishuman(AM))
			var/mob/living/carbon/human/H = AM
			if(!H.lying)
				return FALSE
		var/datum/food_processor_process/P = select_recipe(AM)
		if (!P)
			return FALSE
		AM.forceMove(src)
		return TRUE
	return FALSE

/obj/machinery/processor/proc/add_to(var/atom/movable/A, var/mob/user)
	if(src.processing)
		to_chat(user, "<span class='warning'>[src] is already processing!</span>")
		return 1
	if(is_full()) //TODO: several items at once? several different items?
		warn_full(user)
		return 1
	if (istype(A, /obj/item/weapon/grab))
		var/obj/item/weapon/grab/G = A
		A = G.affecting

	var/datum/food_processor_process/P = select_recipe(A)
	if (!P)
		to_chat(user, "<span class='warning'>You can't process that.</span>")
		return 1
	user.visible_message("<span class='notice'>[user] puts [A] into [src].</span>", \
		"You put [A] into the [src].")
	if(A == user.get_active_hand())
		user.drop_item(A, src)
	else
		if(A.loc == user)
			user.drop_item(A)
		A.forceMove(src)
	return

/obj/machinery/processor/attack_hand(var/mob/user as mob)
	if (src.stat != 0) //NOPOWER etc
		return
	if(!anchored)
		to_chat(user, "<span class='warning'>[src] must be anchored first!</span>")
		return
	if(src.processing)
		to_chat(user, "<span class='warning'>[src] is already processing!</span>")
		return 1
	if(src.contents.len == 0)
		to_chat(user, "<span class='warning'>[src] is empty!</span>")
		return 1
	user.visible_message("<span class='notice'>[user] turns on [src]</span>.", \
	"You turn on \a [src].", \
	"You hear [src] start")
	for(var/O in src.contents)
		var/datum/food_processor_process/P = select_recipe(O)
		if (!P)
			log_admin("DEBUG: [O] in processor is not suitable. How did you put it in?") //-rastaf0
			continue
		src.processing = 1
		playsound(src, 'sound/machines/blender.ogg', 50, 1)
		use_power(500)
		sleep(P.time*time_coeff)
		P.process(src.loc, O)
		src.processing = 0
	src.visible_message("<span class='notice'>[src] is done.</span>", \
		"You hear [src] stop.")

/obj/machinery/processor/attack_ghost(mob/user as mob)
	user.examination(src)

/obj/machinery/processor/examine(mob/user)
	..()
	to_chat(user, "<span class='notice'>It can fit up to [content_limit] things!")

/obj/machinery/processor/MouseDropTo(atom/movable/O, mob/user)
	if(O.loc == user || !isturf(O.loc) || !isturf(user.loc) || !user.Adjacent(O))
		return
	if(user.incapacitated() || user.lying)
		return
	if(O.anchored || !Adjacent(user) || !user.Adjacent(src) || user.contents.Find(src))
		return
	if(!ishigherbeing(user) && !isrobot(user))
		return
	if(istype(O, /obj/item/weapon/storage/bag/plants))
		fill(O, user)
		return
	add_to(O,user)

/obj/machinery/processor/MouseDropFrom(over_object, src_location, var/turf/over_location, src_control, over_control, params)
	var/mob/user = usr
	if(user.incapacitated() || (user.loc != src))
		return
	over_location = get_turf(over_location)
	if(!istype(over_location) || over_location.density)
		return
	if(!Adjacent(over_location))
		return
	for(var/atom/movable/A in over_location.contents)
		if(A.density)
			if((A == src) || istype(A, /mob))
				continue
			return
	visible_message("[user] climbs out of \the [src].")
	user.forceMove(loc)

/obj/machinery/processor/proc/warn_full(var/mob/who)
	to_chat(who, "<span class='warning'>\The [src] is full, it cannot fit anymore.</span>")

/obj/machinery/processor/proc/is_full()
	return src.contents.len >= content_limit

/obj/machinery/processor/proc/fill(var/obj/item/weapon/storage/bag/plants/bag, var/mob/user)
	if(src.processing)
		to_chat(user, "<span class='warning'>[src] is already processing!</span>")
		return 1
	var/items_transferred = 0
	for(var/obj/item/item in bag.contents)
		if(is_full())
			if(items_transferred > 0)
				to_chat(user, "You fill \the [src] to the brim.")
			else
				warn_full(user)
			break
		var/datum/food_processor_process/recipe = select_recipe(item)
		if (!recipe)
			continue
		bag.remove_from_storage(item,src)
		items_transferred++
	if(items_transferred == 0 && !is_full())
		to_chat(user, "<span class='warning'>You can't process anything in \the [bag].</span>")
		return 1
