//This was put here because I don't want to overcomplicate my PR
/obj/effect/decal
	//var/global/list/decals = list()
	layer = DECAL_LAYER
	plane = ABOVE_TURF_PLANE
	mouse_opacity = 1 //So we can actually click these

/obj/effect/decal/New()
	..()
	decals += src

/obj/effect/decal/Destroy()
	decals -= src
	..()

/obj/effect/decal/point
	name = "arrow"
	icon = 'icons/mob/screen1.dmi'
	icon_state = "arrow"
	plane = EFFECTS_PLANE
	layer = POINTER_LAYER
	anchored = 1
	mouse_opacity = 0
	w_type = NOT_RECYCLABLE
	var/mob/pointer
	var/atom/target

/obj/effect/decal/point/New()
	..()
	//Species with a laser instinct can't resist a dot on the floor. The proc handles chance/cooldown.
	for(var/mob/living/carbon/human/H in view(src, 7))
		if(H.incapacitated() || !H.species)
			continue
		H.species.laser_instinct(src, H)

/obj/effect/decal/point/cargo_load
	icon_state = "load_this"

/obj/effect/decal/point/cargo_unload
	icon_state = "unload_here"

/obj/effect/decal/point/go_here
	icon_state = "goto_cross"
/obj/effect/decal/snow
	name = "snow"
	density = 0
	anchored = 1
	icon = 'icons/turf/snow.dmi'
	w_type = NOT_RECYCLABLE


/obj/effect/decal/snow/clean/edge
	icon_state = "snow_corner"

/obj/effect/decal/snow/sand/edge
	icon_state = "gravsnow_corner"

/obj/effect/decal/snow/clean/surround
	icon_state = "snow_surround"

/obj/effect/decal/snow/sand/surround
	icon_state = "gravsnow_surround"
