/obj/item/weapon/paper/citation
	name = "paper - 'Official Caution'"
	icon_state = "paper_caution"

//The citation slip never shows as blank, so skip the base paper's icon_state+="_words" behavior; there's no "paper_caution_words" state.
/obj/item/weapon/paper/citation/update_icon()
	icon_state = initial(icon_state)

/obj/item/weapon/paper/citation/worn
	color = "#d9c48d"
