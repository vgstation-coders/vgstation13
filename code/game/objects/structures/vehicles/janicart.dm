/obj/item/key/janicart
	name = "janicart key"
	desc = "A keyring with a small steel key, and a pink fob reading \"Pussy Wagon\"."
	icon_state = "jani_keys"

/obj/item/key/janicart/initialize(mapload)
	. = ..()
	janikeys_list.Add(src)

/obj/item/key/janicart/Destroy()
	janikeys_list.Remove(src)
	..()

/obj/item/mecha_parts/janicart_upgrade
	name = "Janicart Cleaner Upgrade"
	desc = "This device upgrades the janicart to automatically clean surfaces when driving."
	icon = 'icons/obj/module.dmi'
	icon_state = "cyborg_upgrade"

#define JANICLEAN_NONE 0
#define JANICLEAN_NOGRAFFITI 1
#define JANICLEAN_ALL 2

/obj/structure/bed/chair/vehicle/janicart
	name = "janicart"
	icon_state = "pussywagon"
	nick = "pimpin' ride"
	keytype = /obj/item/key/janicart
	flags = OPENCONTAINER
	wreckage_type = /obj/effect/decal/mecha_wreckage/vehicle/janicart
	var/amount_per_transfer_from_this = 5 //shit I dunno, adding this so syringes stop runtime erroring. --NeoFite
	var/obj/item/weapon/storage/bag/trash/mybag	= null
	var/cleanmode = JANICLEAN_ALL
	var/upgraded = 0

/obj/structure/bed/chair/vehicle/janicart/initialize(mapload)
	. = ..()
	create_reagents(100)
	janicart_list.Add(src)

/obj/structure/bed/chair/vehicle/janicart/Destroy()
	janicart_list.Remove(src)
	..()

/obj/structure/bed/chair/vehicle/janicart/examine(mob/user)
	..()
	if(in_range(src, user) && reagents.has_any_reagents(LUBES))
		to_chat(user, "<span class='warning'>Something is very off about this water.</span>")
	switch(health)
		if(75 to 99)
			to_chat(user, "<span class='info'>It appears slightly dented.</span>")
		if(40 to 74)
			to_chat(user, "<span class='warning'>It appears heavily dented.</span>")
		if(1 to 39)
			to_chat(user, "<span class='warning'>It appears severely dented.</span>")
		if((INFINITY * -1) to 0)
			to_chat(user, "<span class='danger'>It appears completely unsalvageable.</span>")
	if(mybag)
		to_chat(user, "\A [mybag] is hanging on \the [nick].")

/obj/structure/bed/chair/vehicle/janicart/attackby(obj/item/W, mob/user)
	..()
	if(istype(W, /obj/item/mecha_parts/janicart_upgrade) && !upgraded)
		if(user.drop_item(W))
			qdel(W)
			to_chat(user, "<span class='notice'>You upgrade \the [nick].</span>")
			upgraded = 1
			verbs += /obj/structure/bed/chair/vehicle/janicart/proc/toggle_cleanmode
			name = "upgraded [name]"
			icon_state = "pussywagon_upgraded"
	else if(istype(W, /obj/item/weapon/storage/bag/trash))
		if(mybag)
			to_chat(user, "<span class='warning'>There's already a [W.name] on \the [nick]!</span>")
			return
		if(user.drop_item(W, src))
			to_chat(user, "<span class='notice'>You hook \the [W] onto \the [nick].</span>")
			mybag = W

/obj/structure/bed/chair/vehicle/janicart/mop_act(obj/item/weapon/mop/M, mob/user)
	if(istype(M))
		if(reagents.total_volume >= 2)
			reagents.trans_to(M, 3)
			to_chat(user, "<span class='notice'>You wet the mop in \the [nick].</span>")
			playsound(src, 'sound/effects/slosh.ogg', 25, 1)
		if(reagents.total_volume < 1)
			to_chat(user, "<span class='notice'>\The [nick] is out of water!</span>")
	return 1

/obj/structure/bed/chair/vehicle/janicart/verb/remove_trashbag()
	set name = "Remove Trash Bag"
	set category = "Object"
	set src in oview(1)

	if(mybag && !usr.incapacitated() && Adjacent(usr) && usr.dexterity_check())
		usr.put_in_hands(mybag)
		mybag = null

/obj/structure/bed/chair/vehicle/janicart/proc/toggle_cleanmode()
	set name = "Toggle Clean Mode"
	set category = "Object"
	set src in oview(1)

	if(upgraded && !usr.incapacitated() && Adjacent(usr) && usr.dexterity_check())
		cleanmode = (cleanmode+1)%3
		var/msg = ""
		switch(cleanmode)
			if(JANICLEAN_NONE)
				msg = "nothing"
				icon_state = "pussywagon_upgraded_off"
			if(JANICLEAN_NOGRAFFITI)
				msg = "everything except floor art"
				icon_state = "pussywagon_upgraded"
			if(JANICLEAN_ALL)
				msg = "everything"
				icon_state = "pussywagon_upgraded"
		to_chat(usr,"<span class='notice'>[src] is now set to clean [msg].</span>")

/obj/structure/bed/chair/vehicle/janicart/setup_wreckage(var/obj/effect/decal/mecha_wreckage/wreck)
	// Add janicart upgrade to wreck, if it passes the roll.
	if(upgraded)
		wreck.add_salvagable(new /obj/item/mecha_parts/janicart_upgrade(src)) // 30% chance

	// Same with the bag
	if(mybag)
		wreck.add_salvagable(mybag, 75)
		mybag = null

/obj/structure/bed/chair/vehicle/janicart/attack_hand(mob/user)
	if(occupant && occupant == user)
		return ..()
	if(mybag)
		remove_trashbag()
	else
		..()

/obj/structure/bed/chair/vehicle/janicart/AltClick()
	if(mybag)
		remove_trashbag()
		return
	..()

/obj/structure/bed/chair/vehicle/janicart/Move(NewLoc, Dir = 0, step_x = 0, step_y = 0, glide_size_override = 0)
	..()
	if(upgraded && cleanmode > JANICLEAN_NONE)
		var/turf/tile = loc
		if(isturf(tile))
			if(arcanetampered)
				var/dirttype = pick(subtypesof(/obj/effect/decal/cleanable))
				new dirttype(tile)
			else
				tile.clean_act(CLEANLINESS_SPACECLEANER)

				if (cleanmode > JANICLEAN_NOGRAFFITI && istype(tile, /turf/simulated))
					var/turf/simulated/F = tile
					if (F.advanced_graffiti)
						F.overlays -= F.advanced_graffiti_overlay
						F.advanced_graffiti_overlay = null
						qdel(F.advanced_graffiti)

				for(var/atom/A in tile)
					if(istype(A, /obj/effect))
						if(iscleanaway(A))
							qdel(A)
					else if(istype(A, /obj/item))
						var/obj/item/cleaned_item = A
						cleaned_item.clean_act(CLEANLINESS_SPACECLEANER)
					else if(istype(A, /mob/living/carbon/human))
						var/mob/living/carbon/human/cleaned_human = A
						if(cleaned_human.lying)
							if(cleaned_human.head)
								cleaned_human.head.clean_act(CLEANLINESS_SPACECLEANER)
								cleaned_human.update_inv_head(0)
							if(cleaned_human.wear_suit)
								cleaned_human.wear_suit.clean_act(CLEANLINESS_SPACECLEANER)
								cleaned_human.update_inv_wear_suit(0)
							else if(cleaned_human.w_uniform)
								cleaned_human.w_uniform.clean_act(CLEANLINESS_SPACECLEANER)
								cleaned_human.update_inv_w_uniform(0)
							if(cleaned_human.shoes)
								cleaned_human.shoes.clean_act(CLEANLINESS_SPACECLEANER)
								cleaned_human.update_inv_shoes(0)
							cleaned_human.clean_act(CLEANLINESS_SPACECLEANER)
							to_chat(cleaned_human, "<span class='warning'>[src] cleans your face!</span>")

/obj/structure/bed/chair/vehicle/janicart/upgraded
	name = "upgraded janicart"
	icon_state = "pussywagon_upgraded"
	upgraded = 1

/obj/structure/bed/chair/vehicle/janicart/upgraded/initialize(mapload)
	. = ..()
	verbs += /obj/structure/bed/chair/vehicle/janicart/proc/toggle_cleanmode

/obj/effect/decal/mecha_wreckage/vehicle/janicart
	icon = 'icons/obj/vehicles.dmi'
	icon_state = "pussywagon_destroyed"
	name = "janicart wreckage"
	desc = "Guess it's back to the mop."

#undef JANICLEAN_NONE
#undef JANICLEAN_NOGRAFFITI
#undef JANICLEAN_ALL
