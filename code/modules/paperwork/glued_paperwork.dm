#define PAPERWORK_STICK_HALFSIZE 8

/obj/item/weapon/paper
	unstick_destroys = FALSE
	stick_art_halfsize = PAPERWORK_STICK_HALFSIZE
	stuck_scale = 0.5

/obj/item/weapon/paper/preattack(atom/target, mob/user, proximity_flag, click_parameters)
	if(proximity_flag && attempt_glue_stick(target, user, click_parameters))
		return 1
	return ..()

/obj/item/weapon/paper/stuck_is_clickable()
	return TRUE

/obj/item/weapon/paper/takes_click_while_stuck(mob/user, obj/item/held_item)
	return ..() || istype(held_item, /obj/item/weapon/pen) || istype(held_item, /obj/item/toy/crayon) || istype(held_item, /obj/item/weapon/stamp) || istype(held_item, /obj/item/weapon/photo) || held_item?.is_hot()

/obj/item/weapon/paper/attack_hand(mob/user)
	if(stuck_to)
		if(user.a_intent == I_HELP && current_glue_state == GLUE_STATE_TEMP)
			try_peel_glued(user)
			return
		examine(user)
		return
	return ..()

/obj/item/weapon/paper/ashify_item(mob/user)
	if(!stuck_to)
		return ..()
	user.visible_message( \
		"<span class='warning'>[user] sets fire to the [name], burning it down to a heap of ashes.</span>", \
		"<span class='warning'>You set fire to the [name], burning it down to a heap of ashes.</span>")
	var/ashtype = ashtype()
	new ashtype(get_turf(stuck_to))
	qdel(src)

/obj/item/weapon/photo
	unstick_destroys = FALSE
	stick_art_halfsize = PAPERWORK_STICK_HALFSIZE
	stuck_scale = 0.5

/obj/item/weapon/photo/preattack(atom/target, mob/user, proximity_flag, click_parameters)
	if(proximity_flag && attempt_glue_stick(target, user, click_parameters))
		return 1
	return ..()

/obj/item/weapon/photo/stuck_is_clickable()
	return TRUE

/obj/item/weapon/photo/takes_click_while_stuck(mob/user, obj/item/held_item)
	return ..() || istype(held_item, /obj/item/weapon/pen) || istype(held_item, /obj/item/toy/crayon)

/obj/item/weapon/photo/id/takes_click_while_stuck(mob/user, obj/item/held_item)
	return ..() || iswirecutter(held_item)

/obj/item/weapon/photo/attack_hand(mob/user)
	if(stuck_to)
		if(user.a_intent == I_HELP && current_glue_state == GLUE_STATE_TEMP)
			try_peel_glued(user)
			return
		show(user)
		return
	return ..()

#undef PAPERWORK_STICK_HALFSIZE
