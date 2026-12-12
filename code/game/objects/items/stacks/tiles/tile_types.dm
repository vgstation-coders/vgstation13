/* Diffrent misc types of tiles
 * Contains:
 *		Grass
 *		Wood
 *		Carpet
 */

/*
 * Grass
 */
/obj/item/stack/tile/grass
	name = "grass tile"
	singular_name = "grass floor tile"
	desc = "A patch of grass, like they often use on golf courses."
	icon_state = "tile_grass"
	w_class = W_CLASS_MEDIUM
	w_type = RECYK_BIOLOGICAL
	force = 1.0
	throwforce = 1.0
	throw_speed = 5
	throw_range = 20
	flags = FPRINT
	siemens_coefficient = 0 //no conduct
	max_amount = 60
	origin_tech = Tc_BIOTECH + "=1"
	flammable = TRUE
	material = "grass"
	floor_thermal_material = /datum/thermal_material/wood

/obj/item/stack/tile/grass/set_floor_footsteps(var/turf/simulated/floor/F)
	F.footstep_sound = sounds_grass
	F.footstep_sound_barefoot = sounds_grass
	F.footstep_sound_claw = sounds_grass

/*
 * Wood
 */
/obj/item/stack/tile/wood
	name = "wooden floor tile"
	singular_name = "wooden floor tile"
	desc = "An easy to fit wooden floor tile."
	icon_state = "tile-wood"
	w_class = W_CLASS_MEDIUM
	w_type = RECYK_WOOD
	flammable = TRUE
	force = 1.0
	throwforce = 1.0
	throw_speed = 5
	throw_range = 20
	flags = FPRINT
	siemens_coefficient = 0 //no conduct
	max_amount = 60
	sheet_type = /obj/item/stack/sheet/wood
	material = "wood"
	floor_thermal_material = /datum/thermal_material/wood
	floor_soot = FALSE

/obj/item/stack/tile/wood/set_floor_footsteps(var/turf/simulated/floor/F)
	F.footstep_sound = sounds_wood
	F.footstep_sound_barefoot = sounds_wood_barefoot
	F.footstep_sound_claw = sounds_wood_claw

/obj/item/stack/tile/wood/build(turf/S as turf)
	if(S.air)
		var/datum/gas_mixture/GM = S.air
		if(GM.pressure > HALF_ATM)
			S.ChangeTurf(/turf/simulated/floor/plating/deck)
			return
	S.ChangeTurf(/turf/simulated/floor/plating/deck/airless)


/obj/item/stack/tile/wood/afterattack(atom/target, mob/user, adjacent, params)
	if(adjacent)
		if(isturf(target) || istype(target, /obj/structure/lattice/wood))
			var/turf/T = get_turf(target)
			var/obj/structure/lattice/L
			L = locate(/obj/structure/lattice/wood) in T
			if(!istype(L))
				return
			var/obj/item/stack/tile/wood/S = src
			if(!(T.canBuildPlating(S)))
				to_chat(user, "<span class='warning'>You can't get that deck up without some support!</span>")
				return
			if(S.use(1))
				playsound(src, 'sound/weapons/Genhit.ogg', 50, 1)
				S.build(T)
				if(T.canBuildPlating(S) == BUILD_SUCCESS)
					qdel(L)

/obj/item/stack/tile/wood/attackby(var/obj/item/weapon/W, var/mob/user)
	if(W.is_wrench(user))
		if(use(4))
			W.playtoolsound(user, 50)
			drop_stack(sheet_type, get_turf(user), 1, user)
		else
			to_chat(user, "<span class='warning'>You need at least 4 [src]\s to get a wooden plank back!</span>")
		return

	. = ..()

/*
 * Carpets
 */
/obj/item/stack/tile/carpet
	name = "length of carpet"
	singular_name = "length of carpet"
	desc = "A piece of carpet. It is the same size as a floor tile."
	icon_state = "tile-carpet"
	w_class = W_CLASS_MEDIUM
	w_type = RECYK_FABRIC
	flammable = TRUE
	force = 1.0
	throwforce = 1.0
	throw_speed = 5
	throw_range = 20
	flags = FPRINT
	siemens_coefficient = 0 //no conduct
	max_amount = 60

	material = "fabric"
	floor_thermal_material = /datum/thermal_material/fabric

/obj/item/stack/tile/carpet/set_floor_footsteps(var/turf/simulated/floor/F)
	F.footstep_sound = sounds_carpet
	F.footstep_sound_barefoot = sounds_carpet_barefoot
	F.footstep_sound_claw = sounds_carpet_barefoot

/obj/item/stack/tile/carpet/shag
	name = "length of shag carpet"
	singular_name = "length of shag carpet"
	desc = "A shaggy piece of carpet."
	icon_state = "tile-shag"

/obj/item/stack/tile/arcade
	name = "length of arcade carpet"
	singular_name = "length of arcade carpet"
	desc = "A piece of arcade carpet. It has a snazzy space theme."
	icon_state = "tile-arcade"
	w_class = W_CLASS_MEDIUM
	w_type = RECYK_FABRIC
	flammable = TRUE
	force = 1.0
	throwforce = 1.0
	throw_speed = 5
	throw_range = 20
	flags = FPRINT
	siemens_coefficient = 0 //no conduct
	max_amount = 60
	material = "fabric"
	floor_thermal_material = /datum/thermal_material/fabric

/obj/item/stack/tile/slime
	name = "tile of slime"
	desc = "A flat piece of slime made through xenobiology."
	icon_state = "tile-slime"
	w_class = W_CLASS_MEDIUM
	w_type = RECYK_BIOLOGICAL
	flammable = TRUE
	force = 1
	throwforce = 1.0
	throw_speed = 5
	throw_range = 20
	flags = FPRINT
	siemens_coefficient = 1
	max_amount = 60


/obj/item/stack/tile/slime/adjust_slowdown(mob/living/L, current_slowdown)
	if(isslimeperson(L) || isslime(L))
		current_slowdown *= 5
	else
		current_slowdown *= 0.01
	..()

/obj/item/stack/tile/plated_catwalk
	name = "plated catwalk frame"
	singular_name = "plated catwalk frame"
	desc = "A frame for a plated catwalk. Add rods after installing."
	icon_state = "ptile"
	force = 1.0
	throwforce = 5
	throw_speed = 5
	throw_range = 10
	material = "metal"
	w_class = W_CLASS_MEDIUM
	w_type = RECYK_METAL
	flags = FPRINT
	siemens_coefficient = 0
	max_amount = 60
	var/catwalk_suffix = ""

/obj/item/stack/tile/plated_catwalk/dark
	name = "black plated catwalk frame"
	singular_name = "black plated catwalk frame"
	desc = "A frame for a black plated catwalk. Add rods after installing."
	catwalk_suffix = "d"
