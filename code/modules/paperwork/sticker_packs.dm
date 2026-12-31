/obj/item/weapon/storage/fancy/sticker_dispenser/sticker_pack
	name = "sticker pack"
	desc = "A pack of assorted decorative stickers."
	icon_state = "sticker_pack"
	item_state = "sticker_pack"
	full_icon_state = "sticker_pack"
	empty_icon_state = "sticker_pack_empty"
	storage_slots = 10
	can_only_hold = list("/obj/item/weapon/sticker/decorative")
	icon_type = "sticker"
	box_type = "pack"

/obj/item/weapon/storage/fancy/sticker_dispenser/sticker_pack/New()
	..()
	for(var/i in 1 to storage_slots)
		var/sticker_type = pick(typesof(/obj/item/weapon/sticker/decorative))
		new sticker_type(src)
	update_icon()
