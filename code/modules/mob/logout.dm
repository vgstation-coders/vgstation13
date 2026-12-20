/mob/Logout()
	SStgui.on_logout(src)

	if(spell_masters)
		for(var/obj/abstract/screen/movable/spell_master/mech/mech_master in spell_masters)
			mech_master.stop_action_readout_updates()

	if (isobj(loc))
		var/obj/location = loc
		location.on_logout(src)

	if((flags & HEAR) && !(flags & HEAR_ALWAYS))
		if(virtualhearer)
			QDEL_NULL(virtualhearer)

	remove_spell_channeling() //remove spell channeling before we log out


	player_list -= src

	log_access("Logout: [key_name(src)] ([formatLocation(loc)])")

	clear_fullscreens(FALSE, 0)

	RemoveAllUIs() // Removes mind UIs

	if(client)
		for(var/datum/radial_menu/R in client.radial_menus)
			R.finish()

	remove_perception_filters()
	perception_filters.perception_planemasters.len = 0
	remove_screen_objs() //Used to remove hud elements

	if (src in science_goggles_wearers)
		science_goggles_wearers.Remove(src)
		if (client)
			for (var/obj/item/I in infected_items)
				client.images -= I.pathogen
			for (var/mob/living/L in infected_contact_mobs)
				client.images -= L.pathogen
			for (var/obj/effect/pathogen_cloud/C in pathogen_clouds)
				client.images -= C.pathogen
			for (var/obj/effect/decal/cleanable/C in infected_cleanables)
				client.images -= C.pathogen

	if(client && client.media)
		client.media.stop_music()


	unregister_event(/event/mob_area_changed, src, nameof(src::OnMobAreaChanged()))

	if(admin_datums[src.ckey])
		message_admins("Admin logout: [key_name(src)]")
		if (ticker && ticker.current_state == GAME_STATE_PLAYING) //Only report this stuff if we are currently playing.
			var/admins_number = admins.len
			var/admin_number_afk = get_afk_admins()

			var/available_admins = admins_number - admin_number_afk

			if(available_admins == 0) // Apparently the admin logging out is no longer an admin at this point, so we have to check this towards 0 and not towards 1. Awell.
				send2adminirc("[key_name(src, showantag = FALSE)] logged out - no more non-AFK admins online. - [admin_number_afk] AFK.")
				send2admindiscord("[key_name(src, showantag = FALSE)] logged out. **No more non-AFK admins online.** - **[admin_number_afk]** AFK", TRUE)

	INVOKE_EVENT(src, /event/logout, "user" = src)

	..()
