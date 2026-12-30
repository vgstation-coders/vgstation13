//Mesons HUD
var/list/meson_wearers = list()
var/list/meson_images = list()

/datum/visioneffect/meson
	name = "mesons hud"
	vision_flags = SEE_TURFS
	see_invisible = SEE_INVISIBLE_MINIMUM
	eyeprot = -1
	my_dark_plane_alpha_override = "mesons"
	my_dark_plane_alpha_override_value = 255

/datum/visioneffect/meson/on_apply(var/mob/M)
	..()
	if(!M.client)
		return
	meson_wearers += M
	M.client.images += meson_images
	M.seedarkness = FALSE
	M.update_darkness()
	M.handle_regular_hud_updates()
//	M.update_perception()

/datum/visioneffect/meson/on_remove(var/mob/M)
	..()
	if(!M)
		return
	//These are kept on the mob, so they get undone even while nobody is connected to it.
	meson_wearers -= M
	if(M.dark_plane)
		M.dark_plane.alphas -= "mesons"
	M.seedarkness = TRUE
	M.update_darkness()
	if(!M.client)
		return
	M.client.images -= meson_images
	M.handle_regular_hud_updates()
//	M.update_perception()

/atom/movable
	var/image/meson_image
	var/is_on_mesons = FALSE

/atom/movable/initialize(mapload)
	. = ..()
	if(is_on_mesons)
		update_meson_image()

/atom/movable/Destroy()
	if(meson_image)
		is_on_mesons = FALSE
		update_meson_image()
	..()

/atom/movable/proc/set_on_mesons(var/set_on = 0)
	is_on_mesons = set_on
	update_meson_image()

/atom/movable/proc/update_meson_image(atom/movable/mover)
	if(meson_image)
		for (var/mob/L in meson_wearers)
			if (L.client)
				L.client.images -= meson_image
		meson_images -= meson_image
	if(is_on_mesons)
		//in case of the mover event calling this proc on something sent to the nullspace realm...
		if(isnull(loc))
			return
		meson_image = image(icon,loc,icon_state,layer,dir)
		if(!meson_image)
			return
		meson_image.plane = relative_plane_to_plane(plane, loc.plane)
		meson_images += meson_image
		for (var/mob/L in meson_wearers)
			if (L.client)
				L.client.images |= meson_image
		if(!has_event(/event/moved, src, nameof(src::update_meson_image())))
			register_event(/event/moved, src, nameof(src::update_meson_image()))
	else if(has_event(/event/moved, src, nameof(src::update_meson_image())))
		unregister_event(/event/moved, src, nameof(src::update_meson_image()))
