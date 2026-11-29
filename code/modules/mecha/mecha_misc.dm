// Mecha subsystem: integrity HUD helper, mech painter and the mecha fist (split out of mecha.dm).

/proc/mech_integrity_to_icon_state(var/integrity_ratio)
	switch(integrity_ratio)
		if(1.0 to INFINITY)
			return "huddiagmax"
		if(0.85 to 1.0)
			return "huddiaggood"
		if(0.70 to 0.85)
			return "huddiaghigh"
		if(0.55 to 0.70)
			return "huddiagmed"
		if(0.40 to 0.55)
			return "huddiaglow"
		if(0.10 to 0.40)
			return "huddiagcrit"
		if(0 to 0.10)
			return "huddiagdead"
	return "huddiagmax"

/obj/item/device/mech_painter
	name = "mecha painter"
	desc = "A device used to paint mechs in various colours and fashions."
	icon = 'icons/obj/RCD.dmi'
	icon_state = "rpd"//placeholder art, someone please sprite it
	force = 0

/obj/item/device/mech_painter/afterattack(var/obj/mecha/M, var/mob/user)
	if(!istype(M))
		return 0
	if (!M.paintable)
		to_chat(user, "<span class='warning'>This mech cannot be painted.</span>")
		return 1
	if (!M.mech_sprites.len)
		to_chat(user, "<span class='warning'>This mech has no other paint-jobs.</span>")
		return 1
	if (M.occupant) //this check seems pointless and I would love to get rid of it, but because there's no way to figure out the current state of the mech when painting it, it's a necessary evil
		to_chat(user, "<span class='warning'>This mech has an occupant. It must be empty before you can paint it.</span>")
		return 1

	var/icontype = input("Select the paint-job!")in M.mech_sprites
//Sanity checks because icontype can be selected at an arbitrary amount of time.
	if(!user.Adjacent(M) || user.incapacitated() || user.lying)
		return 1
	if(M.occupant)
		to_chat(user, "<span class='warning'>This mech has an occupant. It must be empty before you can paint it.</span>")
		return 1
	if(icontype == M.initial_icon)
		to_chat(user, "<span class='warning'>This mech is already painted in that style.</span>")
		return 1
	if(icontype)
		to_chat(user, "<span class='info'>You paint the mech.</span>")
		M.initial_icon = icontype
		M.icon_state = icontype +"-open"
		if(!M.enclosed)
			M.vis_contents.Cut()
			QDEL_NULL(M.visholder)
			QDEL_NULL(M.seat)
		for(var/spell/mech/MS in M.intrinsic_spells)
			MS.update_spell_icon()
		M.refresh_spells() //I think this does something important
	return 1

/////////////
/obj/item/weapon/mecha_fist/ // An invisible weapon representing the mech's punching force. Used for melee attacks.
	name = "mecha fist"
	desc = "The fist of a powerful mech. You probably shouldn't be seeing this."
	abstract = TRUE

/////////////
