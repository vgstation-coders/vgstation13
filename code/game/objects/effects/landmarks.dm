/obj/effect/landmark
	name = "landmark"
	icon = 'icons/mob/screen1.dmi'
	icon_state = "x2"
	anchored = 1
	w_type=NOT_RECYCLABLE

// Map elements loaded as the world starts look for landmarks before the rest of the map initializes.
INITIALIZE_IMMEDIATE(/obj/effect/landmark)

/obj/effect/landmark/initialize(mapload)
	. = ..()
	tag = text("landmark*[]", name)
	invisibility = 101
	landmarks_list += src
	switch(name)			//some of these are probably obsolete
		if("shuttle")
			shuttle_z = z
			return INITIALIZE_HINT_QDEL

		if("airtunnel_stop")
			airtunnel_stop = x

		if("airtunnel_start")
			airtunnel_start = x

		if("airtunnel_bottom")
			airtunnel_bottom = y

		if("monkey")
			monkeystart += loc
			return INITIALIZE_HINT_QDEL
		if("start")
			newplayer_start += loc
			// If this landmark comes from a map element, lobby players who logged in before it loaded were put at (1,1,1). Bring them here.
			for(var/mob/new_player/NP in player_list)
				if(!(NP.loc in newplayer_start))
					NP.loc = loc
			return INITIALIZE_HINT_QDEL

		if("wizard")
			wizardstart += loc
			return INITIALIZE_HINT_QDEL

		if("JoinLate")
			latejoin += loc
			return INITIALIZE_HINT_QDEL
		if("AssetJoinLate")
			assistant_latejoin += loc
			return INITIALIZE_HINT_QDEL

		//prisoners
		if("prisonwarp")
			prisonwarp += loc
			return INITIALIZE_HINT_QDEL
	//	if("mazewarp")
	//		mazewarp += loc
		if("Holding Facility")
			holdingfacility += loc
		if("tdome1")
			tdome1	+= loc
		if("tdome2")
			tdome2 += loc
		if("tdomeadmin")
			tdomeadmin	+= loc
		if("tdomeobserve")
			tdomeobserve += loc
		if("tdomepacks")
			tdomepacks += loc
		//not prisoners
		if("prisonsecuritywarp")
			prisonsecuritywarp += loc
			return INITIALIZE_HINT_QDEL

		//the ACTUAL prisoners
		if("Prisoner")
			var/turf/T = get_turf(src)
			var/obj/structure/bed/chair/chair = locate(/obj/structure/bed/chair) in T.contents
			prisonerstart += chair	//the prisoners start buckled in chairs that are on shuttles, add those to the list
			return INITIALIZE_HINT_QDEL

		if("blobstart")
			blobstart += loc
			return INITIALIZE_HINT_QDEL

		if("xeno_spawn")
			xeno_spawn += loc
			return INITIALIZE_HINT_QDEL

		if("endgame_exit")
			endgame_safespawns += loc
			return INITIALIZE_HINT_QDEL
		if("bluespacerift")
			endgame_exits += loc
			return INITIALIZE_HINT_QDEL

		if("grinchstart")
			grinchstart += loc

		if("voxstart")
			voxstart += loc

		if("voxlocker")
			voxlocker += loc

		if("ninjastart")
			ninjastart += loc

		if("timeagentstart")
			timeagentstart += loc

/obj/effect/landmark/Destroy()
	landmarks_list -= src
	..()

// Opposite corners of the area the unit tests run in (see code/modules/unit_tests/README.md).
// They stay on the map for the whole round, so the tests can find the area at any time.
var/obj/effect/landmark/unit_test_bottom_left/unit_test_area_bottom_left
var/obj/effect/landmark/unit_test_top_right/unit_test_area_top_right

/obj/effect/landmark/unit_test_bottom_left
	name = "unit test area bottom left"

/obj/effect/landmark/unit_test_bottom_left/initialize(mapload)
	. = ..()
	unit_test_area_bottom_left = src

/obj/effect/landmark/unit_test_bottom_left/Destroy()
	if(unit_test_area_bottom_left == src)
		unit_test_area_bottom_left = null
	return ..()

/obj/effect/landmark/unit_test_top_right
	name = "unit test area top right"

/obj/effect/landmark/unit_test_top_right/initialize(mapload)
	. = ..()
	unit_test_area_top_right = src

/obj/effect/landmark/unit_test_top_right/Destroy()
	if(unit_test_area_top_right == src)
		unit_test_area_top_right = null
	return ..()

/obj/effect/landmark/start
	name = "start"
	icon_state = "x"
	var/override_latejoin_behavior=FALSE //up to you to code what this does. see new_player.dm:proc/Meteortype_Latejoin for an example.

/obj/effect/narration
	name = "narrator"
	icon_state = "megaphone"

	var/msg
	var/play_sound
	var/list/saw_ckeys = list() //List of ckeys which have seen the message

/obj/effect/narration/initialize(mapload)
	. = ..()

	invisibility = 101

/obj/effect/narration/Crossed(mob/living/O)
	if(istype(O))
		if(!saw_ckeys.Find(O.ckey))
			saw_ckeys.Add(O.ckey)

			display(O)

	return ..()

/obj/effect/narration/proc/display(mob/living/L)
	if(msg)
		to_chat(L, msg)

	if(play_sound)
		L << play_sound

/obj/effect/landmark/grinchstart
	name = "grinchstart"

/obj/effect/landmark/xtra_cleanergrenades
	name = "xtra_cleanergrenades"

/obj/effect/landmark/vox_locker
	name = "vox_locker"

/obj/effect/landmark/hobostart
	name = "hobostart"
	var/preset = /datum/hobo_preset

/obj/effect/landmark/hobostart/initialize(mapload)
	. = ..()
	hobostart[loc] = preset

/obj/effect/landmark/hobostart/grey
	preset = /datum/hobo_preset/grey

/obj/effect/landmark/hobostart/insectoid
	preset = /datum/hobo_preset/insectoid

/obj/effect/landmark/hobostart/fungal
	preset = /datum/hobo_preset/fungal

/obj/effect/landmark/hobostart/exotic
	preset = /datum/hobo_preset/exotic

var/list/map_landmarks = list()

/obj/effect/landmark/map_element
	name = "map_element"
	icon_state = "x3"
	var/maptype = /datum/map_element
	var/rotatable = TRUE

/obj/effect/landmark/map_element/initialize(mapload)
	. = ..()
	map_landmarks += src // Fixed vaults are placed from this list as the world starts

// The map element mapload() places
/obj/effect/landmark/map_element/proc/choose_maptype()
	return maptype

/obj/effect/landmark/map_element/Destroy()
	map_landmarks -= src
	. = ..()
	
/obj/effect/landmark/map_element/proc/mapload()
	maptype = choose_maptype()
	if(maptype)
		var/datum/map_element/ME = new maptype
		if(istype(ME))
			ME.load(src.x-1,src.y-1,src.z,(rotatable && map.nameShort == "xoq" ? 180 : 0), override_can_rotate = (rotatable && map.nameShort == "xoq"))
	qdel(src)
			
/obj/effect/landmark/map_element/whiteship
	maptype = /datum/map_element/fixedvault/whiteship
    
/obj/effect/landmark/map_element/abandonted_aitele
	maptype = /datum/map_element/fixedvault/abandoned_aitele
    
/obj/effect/landmark/map_element/salvage_shuttle
	maptype = /datum/map_element/fixedvault/salvage_shuttle
	rotatable = FALSE
	
/obj/effect/landmark/map_element/salvage_shuttle_spiders
	maptype = /datum/map_element/fixedvault/salvage_shuttle_spiders
	rotatable = FALSE
	
/obj/effect/landmark/map_element/salvage_shuttle_bears
	maptype = /datum/map_element/fixedvault/salvage_shuttle_bears
	rotatable = FALSE
	
/obj/effect/landmark/map_element/salvage_shuttle_cockroaches
	maptype = /datum/map_element/fixedvault/salvage_shuttle_cockroaches
	rotatable = FALSE
	
/obj/effect/landmark/map_element/salvage_shuttle_skrites
	maptype = /datum/map_element/fixedvault/salvage_shuttle_skrites
	rotatable = FALSE
	
/obj/effect/landmark/map_element/salvage_shuttle_pets
	maptype = /datum/map_element/fixedvault/salvage_shuttle_pets
	rotatable = FALSE
    
/obj/effect/landmark/map_element/deepspaceruin
	maptype = /datum/map_element/fixedvault/deepspaceruin

/obj/effect/landmark/map_element/deepspaceruin_doom
	maptype = /datum/map_element/fixedvault/deepspaceruin_doom

/obj/effect/landmark/map_element/oldstation
	maptype = /datum/map_element/fixedvault/oldstation

/obj/effect/landmark/map_element/misc_derelict_west
	maptype = /datum/map_element/fixedvault/misc_derelict_west

/obj/effect/landmark/map_element/misc_derelict_east
	maptype = /datum/map_element/fixedvault/misc_derelict_east

/obj/effect/landmark/map_element/djsat
	maptype = /datum/map_element/fixedvault/djsat
	rotatable = FALSE
	
/obj/effect/landmark/map_element/djsat_notail
	maptype = /datum/map_element/fixedvault/djsat_notail
	rotatable = FALSE

/obj/effect/landmark/map_element/derelict_tele
	maptype = /datum/map_element/fixedvault/derelict_tele
	
/obj/effect/landmark/map_element/spacegym
	maptype = /datum/map_element/fixedvault/spacegym
	
/obj/effect/landmark/map_element/medship
	maptype = /datum/map_element/fixedvault/medship
	rotatable = FALSE

/obj/effect/landmark/map_element/spacetomb
	maptype = /datum/map_element/fixedvault/spacetomb

/obj/effect/landmark/map_element/clownroid
	maptype = /datum/map_element/fixedvault/clownroid

/obj/effect/landmark/map_element/deepspaceroid
	maptype = /datum/map_element/fixedvault/deepspaceroid
	
/obj/effect/landmark/start/trader_also_latejoin
	name = "Trader"
	override_latejoin_behavior=TRUE
