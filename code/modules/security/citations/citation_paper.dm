/obj/item/weapon/paper/citation
	name = "paper - 'Official Caution'"
	icon_state = "paper_caution"
	display_y = 320
	// The browse window's title bar; .name keeps the "paper - '...'" convention.
	var/window_title

//No "paper_caution_words" state exists, so skip the base paper's icon_state+="_words" behavior.
/obj/item/weapon/paper/citation/update_icon()
	icon_state = initial(icon_state)

// Background comes from render_info()'s own <style> tag, not a bgcolor (which would also tint the icon).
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
