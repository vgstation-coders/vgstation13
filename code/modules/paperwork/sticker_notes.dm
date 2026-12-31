#define STICKY_NOTE_MAX_LENGTH 128

/obj/item/weapon/sticker/note
	name = "sticky note"
	desc = "A small yellow sticky note."
	icon = 'icons/obj/stickers.dmi'
	icon_state = "postit"
	var/info
	var/stamped_with

/obj/item/weapon/sticker/note/examine(mob/user)
	..()
	to_chat(user, note_text_line())
	if(stamped_with)
		to_chat(user, "<span class='notice'>It's stamped: [stamped_with].</span>")

/obj/item/weapon/sticker/note/proc/note_text_line()
	if(info)
		return "<span class='notice'>It reads: \"[info]\"</span>"
	return "<span class='notice'>It's blank.</span>"

// Notes stay clickable (for writing, stamping and peeling), unlike other stuck stickers.
/obj/item/weapon/sticker/note/stuck_is_clickable()
	return TRUE

/obj/item/weapon/sticker/note/takes_click_while_stuck(mob/user, obj/item/held_item)
	return ..() || istype(held_item, /obj/item/weapon/pen) || istype(held_item, /obj/item/weapon/stamp)

/obj/item/weapon/sticker/note/attack_hand(mob/user)
	if(stuck_to)
		peel(user)
		return
	return ..()

/obj/item/weapon/sticker/note/proc/peel(mob/user)
	var/atom/host = stuck_to
	unstick(user)
	to_chat(user, "<span class='notice'>You carefully work \the [src] free from \the [host].</span>")
	add_fingerprint(user)

/obj/item/weapon/sticker/note/attackby(obj/item/W, mob/user)
	if(istype(W, /obj/item/weapon/pen))
		write_note(user, W)
		return
	if(istype(W, /obj/item/weapon/stamp))
		stamp_note(W, user)
		return
	return ..()

/obj/item/weapon/sticker/note/proc/write_note(mob/user, obj/item/weapon/pen/pen)
	if(!user.Adjacent(stuck_to || src))
		return
	if(!user.can_read())
		to_chat(user, "<span class='warning'>You can't make out how to write anything coherent!</span>")
		return
	// Not stripped_input(): it turns a cancelled prompt into "", which would wipe the note.
	var/new_text = input(user, "Write a note:", "Sticky note", html_decode(info)) as null|text
	if(isnull(new_text) || user.incapacitated() || !user.is_holding_item(pen) || !user.Adjacent(stuck_to || src))
		return
	set_note_text(strip_html_simple(new_text, STICKY_NOTE_MAX_LENGTH))
	to_chat(user, "<span class='notice'>You write on \the [src].</span>")
	add_fingerprint(user)

/obj/item/weapon/sticker/note/proc/set_note_text(text)
	// Truncate before encoding so the cut can't split an HTML entity.
	info = sanitize(copytext(text, 1, STICKY_NOTE_MAX_LENGTH + 1))
	update_note_icon()

/obj/item/weapon/sticker/note/proc/update_note_icon()
	if(stamped_with)
		return
	if(!length(info))
		icon_state = "postit"
		return
	switch(copytext(info, length(info)))
		if("?")
			icon_state = "postit_question"
		if("!")
			icon_state = "postit_exclaim"
		else
			icon_state = "postit_writing"

/obj/item/weapon/sticker/note/proc/stamp_note(obj/item/weapon/stamp/S, mob/user)
	if(stamped_with)
		to_chat(user, "<span class='warning'>\The [src] is already stamped.</span>")
		return
	if(istype(S, /obj/item/weapon/stamp/denied))
		stamped_with = "DENIED"
		icon_state = "postit_denied"
	else if(istype(S, /obj/item/weapon/stamp/clown))
		stamped_with = "HONK"
		icon_state = "postit_clown"
	else
		stamped_with = S.name
		icon_state = "postit_approved"
	to_chat(user, "<span class='notice'>You stamp \the [src] with \the [S].</span>")
	add_fingerprint(user)

/obj/item/weapon/storage/fancy/sticker_dispenser/postit_pad
	name = "sticky note pad"
	desc = "A pad of blank sticky notes."
	icon_state = "postit_pad"
	item_state = "postit_pad"
	full_icon_state = "postit_pad"
	empty_icon_state = "postit_pad_empty"
	storage_slots = 20
	can_only_hold = list("/obj/item/weapon/sticker/note")
	icon_type = "note"
	box_type = "pad"

/obj/item/weapon/storage/fancy/sticker_dispenser/postit_pad/New()
	..()
	for(var/i in 1 to storage_slots)
		new /obj/item/weapon/sticker/note(src)
	update_icon()

#undef STICKY_NOTE_MAX_LENGTH
