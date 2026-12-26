/turf/unsimulated/beach
	name = "Beach"
	icon = 'icons/misc/beach.dmi'

/turf/unsimulated/beach/initialize(mapload)
	. = ..()
	footstep_sound = sounds_sand
	footstep_sound_barefoot = sounds_sand
	footstep_sound_claw = sounds_sand

/turf/unsimulated/beach/sand
	name = "Sand"
	icon_state = "sand"

/turf/unsimulated/beach/sand/spread
	edge_flags = EDGE_CARDINAL
	edge_priority = SAND_EDGE_PRIORITY

/turf/unsimulated/beach/coastline
	name = "Coastline"
	icon = 'icons/misc/beach2.dmi'
	icon_state = "sandwater"

/turf/unsimulated/beach/water
	name = "Water"
	icon_state = "water"

/obj/effect/beach_water
	plane =	ABOVE_HUMAN_PLANE-1 // turf_plane is -1 without the float stuff
	icon = 'icons/misc/beach.dmi'
	icon_state = "water5"

/obj/effect/beach_water/unsimmed
	plane =	MOB_PLANE-1 // turf_plane is -1 without the float stuff
	layer = MOB_LAYER+0.1
	icon_state = "water2"

var/obj/effect/beach_water/BW
var/obj/effect/beach_water/unsimmed/BWU

/turf/unsimulated/beach/water/initialize(mapload)
	. = ..()
	if(!BWU)
		BWU = new
	vis_contents.Add(BWU)
	footstep_sound = sounds_water
	footstep_sound_barefoot = sounds_water
	footstep_sound_claw = sounds_water

/turf/unsimulated/beach/water/Destroy()
	vis_contents.Cut()
	..()

/turf/unsimulated/beach/water/deep
	name = "deep water"
	density = 1
	turf_flags = NO_RUINS|NO_FLORA|NO_LOOT

/turf/unsimulated/beach/sandbar
	name = "sandbar"
	desc = "Very shallow water that conceals a layer of sand."
	icon_state = "sandbar"
	turf_flags = NO_RUINS|NO_FLORA|NO_LOOT

/turf/unsimulated/beach/shallows
	name = "Shallows"
	desc = "Shallow water that you can submerge in only waist deep."
	icon_state = "water"
	var/image/water // Over the objects on the turf, but not over people
	var/image/wading_water // Over what wades in it, on its own plane
	turf_flags = NO_RUINS|NO_FLORA|NO_LOOT

/turf/unsimulated/beach/shallows/initialize(mapload)
	. = ..()
	water = image("icon"='icons/misc/beach.dmi',"icon_state"="shallow-water","layer"=CHAIR_LEG_LAYER+0.1)
	water.plane = relative_plane(OBJ_PLANE)
	wading_water = image("icon"='icons/misc/beach.dmi',"icon_state"="shallow-water","layer"=MOB_LAYER+0.1)

//Entered() takes place after the object enters
/turf/unsimulated/beach/shallows/Entered(atom/A, atom/OL)
	. = ..()
	//the atom was permitted entry, but we also have no previous contents
	if(isliving(A) || ismecha(A) || isbot(A))
		spawn(!istype(OL,/turf/unsimulated/beach/shallows)) //very small delay to reduce clipping on entry; 0 if already in shallows
			//The atom may leave before this runs, and entering several shallows in one tick queues several of these.
			if(A.loc == src)
				A.overlays -= wading_water
				A.overlays += wading_water //This thing is likely to move, so it gets to carry an overlay with it for smoother transitions
		return .
	if(count_objs() == 1) //just us here
		//objects however are less likely to move and have a tendency to pile up
		//therefore, they all share one for the turf
		overlays += water
	return .

//Exited() is after it exits
/turf/unsimulated/beach/shallows/Exited(atom/A, atom/newloc)
	. = ..()
	if(isliving(A) || ismecha(A) || isbot(A))
		A.overlays -= wading_water
		return .
	if(!count_objs()) //nothing left, get rid of it
		overlays -= water
	return .

/turf/unsimulated/beach/cultify()
	return

/turf/proc/count_objs()
	var/count = 0
	for(var/atom/A in contents)
		if(isrealobject(A) && !A.invisibility)
			count++
	return count
