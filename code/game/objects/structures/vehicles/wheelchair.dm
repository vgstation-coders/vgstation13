/obj/structure/bed/chair/vehicle/wheelchair
	name = "wheelchair"
	nick = "cripplin' ride"
	desc = "A chair with fitted wheels. Used by handicapped to make life easier, however it still requires hands to drive."
	icon = 'icons/obj/vehicles.dmi'
	icon_state = "wheelchair"

	anchored = 0
	density = 1

	movement_delay = 6

	health = 50
	max_health = 50

	can_have_carts = FALSE

	var/image/wheel_overlay
	var/multi_people = 0

/obj/structure/bed/chair/vehicle/wheelchair/initialize(mapload)
	. = ..()
	wheel_overlay = image("icons/obj/vehicles.dmi", "[icon_state]_overlay", MOB_LAYER + 0.1)
	wheel_overlay.plane = MOB_PLANE

/obj/structure/bed/chair/vehicle/wheelchair/attackby(obj/item/weapon/W, mob/user)
	if(occupant)
		return
	if(istype(W, /obj/item/weapon/gun_barrel))
		to_chat(user, "You place \the [W] on \the [src].")
		var/obj/structure/bed/chair/vehicle/wheelchair/wheelchair_assembly/I = new (get_turf(src.loc))
		I.base_wheelchair = src
		I.dir = dir
		for (var/atom/movable/AM in locked_atoms)
			unlock_atom(AM)
		forceMove(I)
		qdel(W)

/obj/structure/bed/chair/vehicle/wheelchair/unlock_atom(var/atom/movable/AM)
	. = ..()
	density = 1
	update_icon()

/obj/structure/bed/chair/vehicle/wheelchair/lock_atom(var/atom/movable/AM)
	. = ..()
	density = 0
	update_icon()

/obj/structure/bed/chair/vehicle/wheelchair/update_icon()
	..()
	if(occupant)
		overlays |= wheel_overlay
	else
		overlays -= wheel_overlay

/obj/structure/bed/chair/vehicle/wheelchair/can_buckle(mob/M, mob/user)
	if(!Adjacent(user) || (!ishigherbeing(user) && !isalien(user) && !ismonkey(user)) || user.stat || (((user.restrained() || user.locked_to)) && !arcanetampered) || (!multi_people && occupant)) //Same as vehicle/can_buckle, minus check for user.lying as well as allowing monkey and ayliens
		return 0
	if(M_HULK in M.mutations)
		if(M == user)
			to_chat(M, "<span class='warning'>You are too muscular to fit in the wheelchair!</span>")
		return 0
	if(isanimal(M) && M.size <= SIZE_TINY)
		to_chat(user, "<span class='warning'>\The [M] is too small to buckle in.</span>")
		return 0
	return 1

/obj/structure/bed/chair/vehicle/wheelchair/proc/check_hands(var/mob/user)
	//Returns a number from 0 to 4 depending on usability of user's hands
	//Human with no hands gets 0
	//Human with one hand holding something gets 1
	//Human with one empty hand gets 2
	//Human with two hands both holding something gets 2
	//Human with one empty and one full hand gets 3
	//Human with two empty hands gets 4

	//Wheelchair's speed depends on the resulting value
	var/mob/living/carbon/M = user
	if(!M)
		return 0

	//Speed is determined by availability of hands
	//Initial score is amount of hands * 2
	//Each hand is checked. If the hand isn't usable, 2 is subtraced from the score. If the hand is holding an item, 1 is subtracted from the score.
	//Because you only need two hands to use a wheelchair, the end score is capped at 4.

	var/available_hands = M.held_items.len * 2
	for(var/i = 1 to M.held_items.len)

		var/datum/organ/external/OE = M.find_organ_by_grasp_index(i)

		if(hasorgans(M) && (!OE || (OE.status & ORGAN_DESTROYED))) //Mob has organs, and the used hand is missing or unusable
			available_hands -= 2
		else if(M.held_items[i])
			available_hands -= 1

	available_hands = clamp(available_hands, 0, 4)

	return available_hands

	/*var/left_hand_exists = 1
	var/right_hand_exists = 1

	if(M.handcuffed)
		return 0

	if(ishuman(M)) //Human check - 0 to 4
		var/mob/living/carbon/human/H = user

		if(H.l_hand == null)
			left_hand_exists++ //Check to see if left hand is holding anything
		var/datum/organ/external/left_hand = H.get_organ(LIMB_LEFT_HAND)
		if(!left_hand)
			left_hand_exists = 0
		else if(left_hand.status & ORGAN_DESTROYED)
			left_hand_exists = 0

		if(H.r_hand == null)
			right_hand_exists++
		var/datum/organ/external/right_hand = H.get_organ(LIMB_RIGHT_HAND)
		if(!right_hand)
			right_hand_exists = 0
		else if(right_hand.status & ORGAN_DESTROYED)
			right_hand_exists = 0
	else if( ismonkey(M) || isalien(M) ) //Monkey and alien check - 0 to 2
		left_hand_exists = 0
		if(user.l_hand == null)
			left_hand_exists++

		right_hand_exists = 0
		if(user.r_hand == null)
			right_hand_exists++

	return ( left_hand_exists + right_hand_exists )*/

/obj/structure/bed/chair/vehicle/wheelchair/getMovementDelay()
	//Speed is determined by amount of usable hands and whether they're carrying something
	var/hands = check_hands(occupant) //See check_hands() proc above
	if(hands <= 0)
		return 0
	return movement_delay * (4 / hands)

/obj/structure/bed/chair/vehicle/wheelchair/relaymove(var/mob/user, direction)
	if(!check_key(user))
		if(can_warn())
			to_chat(user, "<span class='warning'>You need at least one hand to use [src]!</span>")
		return 0
	if(M_HULK in user.mutations)
		to_chat(user, "<span class='warning'>\The [src] won't budge under your hulking weight!</span>")
		return 0
	return ..()

/obj/structure/bed/chair/vehicle/wheelchair/handle_layer()
	if(dir == NORTH)
		plane = ABOVE_HUMAN_PLANE
		layer = VEHICLE_LAYER
	else
		layer = OBJ_LAYER
		plane = OBJ_PLANE

/obj/structure/bed/chair/vehicle/wheelchair/check_key(var/mob/user)
	if(check_hands(user))
		return 1
	return 0

/obj/structure/bed/chair/vehicle/wheelchair/emp_act(severity)
	return

/obj/structure/bed/chair/vehicle/wheelchair/make_offsets()
	offsets = list(
		"[SOUTH]" = list("x" = 0, "y" = 3 * PIXEL_MULTIPLIER),
		"[WEST]" = list("x" = 0, "y" = 3 * PIXEL_MULTIPLIER),
		"[NORTH]" = list("x" = 0, "y" = 3 * PIXEL_MULTIPLIER),
		"[EAST]" = list("x" = 0, "y" = 3 * PIXEL_MULTIPLIER)
		)

/obj/structure/bed/chair/vehicle/wheelchair/die()
	new /obj/item/stack/sheet/metal(get_turf(src), 4)
	new /obj/item/stack/rods(get_turf(src), 2)
	qdel(src)

/obj/structure/bed/chair/vehicle/wheelchair/arcane_act(mob/user)
	multi_people = TRUE
	..()
	return "H'LLA R'D!"

/obj/structure/bed/chair/vehicle/wheelchair/bless()
	multi_people = FALSE
	..()

/obj/structure/bed/chair/vehicle/wheelchair/multi_people
	nick = "hella ride"
	desc = "A chair with fitted wheels. Something seems off about this one..."
	multi_people = 1

/obj/structure/bed/chair/vehicle/wheelchair/multi_people/arcane_act(mob/user)
	. = ..()
	multi_people = FALSE //l'inverse

/obj/structure/bed/chair/vehicle/wheelchair/multi_people/bless()
	..()
	multi_people = TRUE // nice try, not today

/obj/structure/bed/chair/vehicle/wheelchair/examine(mob/user)
	..()
	if(multi_people && is_locking(/datum/locking_category/buckle/chair/vehicle) > 9)
		to_chat(user, "<b>WHAT THE FUCK</b>")

/obj/structure/bed/chair/vehicle/wheelchair/update_mob()
	if(multi_people)
		var/i = 0
		for(var/mob/living/L in get_locked(/datum/locking_category/buckle/chair/vehicle))
			L.pixel_x = 0
			L.pixel_y = 3 * PIXEL_MULTIPLIER + (i * 6 * PIXEL_MULTIPLIER) //Stack people on top of each other!

			i++
	else
		..()

/obj/structure/bed/chair/vehicle/wheelchair/manual_unbuckle(mob/user, var/resisting)
	..()
	if(multi_people)
		update_mob() //Update the rest

/obj/structure/bed/chair/vehicle/wheelchair/motorized
	name = "motorized wheelchair"
	nick = "cripplin' revenge"
	desc = "A chair with fitted wheels which is powered by an internal cell. It propels itself without the need for hands as long as it is charged."
	var/maintenance = 0
	var/const/default_cell_path = /obj/item/weapon/cell/high
	var/obj/item/weapon/cell/internal_battery = null

/obj/structure/bed/chair/vehicle/wheelchair/motorized/get_cell()
	return internal_battery

/obj/structure/bed/chair/vehicle/wheelchair/motorized/initialize(mapload)
	. = ..()
	internal_battery = new default_cell_path(src)

/obj/structure/bed/chair/vehicle/wheelchair/motorized/examine(mob/user)
	..()
	if(internal_battery)
		to_chat(user, "<span class='info'>The battery meter reads: [round(internal_battery.percent(),1)]%</span>")
	else
		to_chat(user, "<span class='warning'>The 'check battery' light is blinking.</span>")

/obj/structure/bed/chair/vehicle/wheelchair/motorized/Move(NewLoc, Dir = 0, step_x = 0, step_y = 0, glide_size_override = 0)
	..()
	if(internal_battery)
		internal_battery.use(min(2, internal_battery.charge)) //Example use: 100 charge to get from the cargo desk to medbay side entrance

/obj/structure/bed/chair/vehicle/wheelchair/motorized/getMovementDelay()
	if(internal_battery && internal_battery.charge)
		return 1
	else
		return (..() * 2) //It's not designed to move this way!

/obj/structure/bed/chair/vehicle/wheelchair/motorized/check_key(var/mob/user)
	if(internal_battery && internal_battery.charge)
		return 1
	else
		return ..()

/obj/structure/bed/chair/vehicle/wheelchair/motorized/attackby(obj/item/weapon/W as obj, mob/user as mob)
	if(W.is_screwdriver(user))
		user.visible_message("<span class='notice'>[user] screws [maintenance ? "closed" : "open"] \the [src]'s battery compartment.</span>", "<span class='notice'>You screw [maintenance ? "closed" : "open"] the battery compartment.</span>", "You hear screws being loosened.")
		maintenance = !maintenance
	else if(iscrowbar(W)&&maintenance)
		if(internal_battery)
			user.put_in_hands(internal_battery)
			internal_battery = null
		user.visible_message("<span class='notice'>[user] pries out \the [src]'s battery.</span>", "<span class='notice'>You pry out \the [src]'s battery.</span>", "You hear a clunk.")
	else if(istype(W,/obj/item/weapon/cell)&&maintenance&&!internal_battery)
		if(user.drop_item(W,src))
			internal_battery = W
			user.visible_message("<span class='notice'>[user] inserts \the [W] into the \the [src].</span>", "<span class='notice'>You insert \the [W] into \the [src].</span>", "You hear something being slid into place.")
	else
		..()

/obj/structure/bed/chair/vehicle/wheelchair/motorized/syndicate
	name = "medical malpractice"
	nick = "medical malpractice"
	icon_state = "wheelchair-syndie"
	desc = "A high-riding wheelchair fitted with a powerful cell and blades under the carriage. Better get a table between you and it."
	var/attack_cooldown = 0

/obj/structure/bed/chair/vehicle/wheelchair/motorized/syndicate/to_bump(var/atom/A)
	if(isliving(A) && !attack_cooldown)
		var/mob/living/L = A
		if(isrobot(L))
			src.visible_message("<span class='warning'>[src] slams into [L]!</span>")
			L.Stun(2)
			L.Knockdown(2)
			L.adjustBruteLoss(rand(4,6))
		else
			src.visible_message("<span class='warning'>[src] knocks over [L]!</span>")
			L.stop_pulling()
			L.Stun(8)
			L.Knockdown(5)
			L.lying = 1
			L.update_icons()
		if(arcanetampered && multi_people)
			crush(L)
	..()

/obj/structure/bed/chair/vehicle/wheelchair/motorized/syndicate/proc/crush(var/mob/living/H,var/bloodcolor) //Basically identical to the MULE, see mulebot.dm
	src.visible_message("<span class='warning'>[src] drives over [H]!</span>")
	playsound(src, 'sound/effects/splat.ogg', 50, 1)
	var/damage = rand(5,10) //We're not as heavy as a MULE. Where it does 30-90 damage, we do 15-30 damage
	H.apply_damage(damage, BRUTE, LIMB_CHEST)
	H.apply_damage(damage, BRUTE, LIMB_LEFT_LEG)
	H.apply_damage(damage, BRUTE, LIMB_RIGHT_LEG)
	if(arcanetampered && multi_people)
		var/mob/living/owner = locate() in get_locked(/datum/locking_category/buckle/chair/vehicle)
		if(owner)
			buckle_mob(H,owner)
	attack_cooldown = 1
	spawn(10)
		attack_cooldown = 0

/obj/item/syndicate_wheelchair_kit
	name = "Compressed Wheelchair Kit"
	desc = "Collapsed parts, prepared to immediately spring into the shape of a wheelchair. One use. The Syndicate is not responsible for injury related to the use of this product."
	icon = 'icons/obj/vehicles.dmi'
	icon_state = "wheelchair-item"
	item_state = "syringe_kit" //This is just a grayish square
	w_class = W_CLASS_LARGE

/obj/item/syndicate_wheelchair_kit/attack_self(mob/user)
	new /obj/structure/bed/chair/vehicle/wheelchair/motorized/syndicate(get_turf(user))
	user.visible_message("<span class='warning'>The wheelchair springs into shape!</span>")
	qdel(src)
