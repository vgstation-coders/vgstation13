
//**************************************************************
//
// Map Objects
// ---------------
// Slap these on the map and they do their shit
//
//***************************************************************

/obj/abstract/map
	alpha = 255
	invisibility = 101
	mouse_opacity = 0
	var/spawns_on_initialize = TRUE // FALSE for spawners that something else tells when to spawn

/obj/abstract/map/initialize(mapload)
	. = ..()
	if(spawns_on_initialize)
		perform_spawn()

//Spawn proc that can be modified, so New() can inherit properly
/obj/abstract/map/proc/perform_spawn()
	return
