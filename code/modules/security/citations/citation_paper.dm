/obj/item/weapon/paper/citation
	name = "paper - 'Official Caution'"
	icon_state = "paper_caution"
	display_y = 320
	// The clean "Official Caution - <recipient>" text for the browse window's title bar. The
	// item's own .name keeps the "paper - '...'" convention other code relies on (examine text,
	// the rename verb, inventory listings); only the window title is different.
	var/window_title

//No "paper_caution_words" state exists, so skip the base paper's icon_state+="_words" behavior.
/obj/item/weapon/paper/citation/update_icon()
	icon_state = initial(icon_state)

// Overridden (rather than just letting ..() set a bgcolor from color) because color also tints
// the item's icon, and the citation sprite is already the slip colour: tinting it again would
// muddy it. The body background instead comes from render_info()'s own <style> tag, matching how
// /obj/item/weapon/paper/merchant colours its page.
/obj/item/weapon/paper/citation/show_text(var/mob/user, var/links = FALSE, var/starred = FALSE)
	var/info_text = links ? info_links : info
	var/info_image = ""

	if(!user.can_read())
		starred = TRUE
	if(starred)
		info_text = stars(info_text)

	if(img)
		user << browse_rsc(img.img, "tmp_photo.png")
		info_image = "<img src='tmp_photo.png' width='192' style='image-rendering: pixelated' /><br><a href='?src=\ref[src];picture=1'>Remove</a><br>"

	user << browse("<HTML><HEAD><TITLE>[window_title || name]</TITLE></HEAD><BODY>[info_image][info_text][stamps]</BODY></HTML>", "window=[name];size=[display_x]x[display_y]")
	onclose(user, "[name]")

/obj/item/weapon/paper/citation/worn
	color = "#d9c48d"
