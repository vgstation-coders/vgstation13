/atom/var/obj/item/weapon/sticker/ribbon/sticker_ribbon

/obj/item/weapon/sticker/ribbon
	name = "ribbon"
	desc = "A small award ribbon with a pin backing."
	icon_state = "awardmisc"
	var/ribbon_label = "Decorated"

/obj/item/weapon/sticker/ribbon/get_stick_refusal(atom/target, mob/user)
	. = ..()
	if(.)
		return
	if(!isliving(target) && !isobj(target))
		return "anything but a living creature or an object"

// Matches the string set_labeled() with default args would produce, so a plain name compare tells
// us whether a hand labeler relabelled the host since this ribbon stuck.
/obj/item/weapon/sticker/ribbon/proc/label_suffix()
	return " ([ribbon_label])"

/obj/item/weapon/sticker/ribbon/on_stuck(mob/user)
	if(stuck_to.sticker_ribbon && stuck_to.sticker_ribbon != src)
		stuck_to.sticker_ribbon.destroy_while_stuck()
	stuck_to.set_labeled(ribbon_label)
	stuck_to.sticker_ribbon = src

/obj/item/weapon/sticker/ribbon/on_unstuck(atom/host)
	if(host.sticker_ribbon != src)
		return
	host.sticker_ribbon = null
	if(host.labeled == label_suffix())
		host.remove_label()

// A hand labeler relabelling a ribboned host goes through here too (set_labeled calls remove_label
// on the old label first); that destroys the ribbon, but the new label applies after and survives.
/atom/remove_label()
	if(sticker_ribbon && labeled == sticker_ribbon.label_suffix())
		var/obj/item/weapon/sticker/ribbon/ribbon = sticker_ribbon
		sticker_ribbon = null
		ribbon.destroy_while_stuck()
	..()

/obj/item/weapon/sticker/ribbon/first_place
	name = "1st place ribbon"
	desc = "A blue ribbon for first place."
	icon_state = "1st_place"
	ribbon_label = "1st Place"

/obj/item/weapon/sticker/ribbon/second_place
	name = "2nd place ribbon"
	desc = "A red ribbon for second place."
	icon_state = "2nd_place"
	ribbon_label = "2nd Place"

/obj/item/weapon/sticker/ribbon/third_place
	name = "3rd place ribbon"
	desc = "A green ribbon for third place."
	icon_state = "3rd_place"
	ribbon_label = "3rd Place"

/obj/item/weapon/sticker/ribbon/participant
	name = "participation ribbon"
	desc = "A white ribbon handed out to everyone who entered."
	icon_state = "no_place"
	ribbon_label = "Participant"

/obj/item/weapon/storage/fancy/sticker_dispenser/ribbon_box
	name = "ribbon box"
	desc = "A box of assorted award ribbons."
	icon_state = "ribbon_box"
	item_state = "ribbon_box"
	full_icon_state = "ribbon_box"
	empty_icon_state = "ribbon_box"
	storage_slots = 12
	can_only_hold = list("/obj/item/weapon/sticker/ribbon")
	icon_type = "ribbon"
	box_type = "box"

/obj/item/weapon/storage/fancy/sticker_dispenser/ribbon_box/New()
	..()
	for(var/i in 1 to storage_slots)
		var/ribbon_type = pick(typesof(/obj/item/weapon/sticker/ribbon))
		new ribbon_type(src)
	update_icon()
