/turf/simulated/floor/airless
	icon_state = "floor"
	name = "airless floor"
	oxygen = 0.01
	nitrogen = 0.01
	temperature = TCMB

/turf/simulated/floor/airless/initialize(mapload)
	. = ..()
	name = "floor"


/turf/simulated/floor/plating/vox
	icon_state = "plating"
	name = "vox plating"
	//icon = 'icons/turf/shuttle-debug.dmi'
	oxygen=0 // BIRDS HATE OXYGEN FOR SOME REASON
	nitrogen = MOLES_O2STANDARD+MOLES_N2STANDARD // So it totals to the same pressure

/turf/simulated/floor/plating/vox/initialize(mapload)
	. = ..()
	name = "plating"

/turf/simulated/floor/vox
	icon_state = "floor"
	name = "vox floor"
	//icon = 'icons/turf/shuttle-debug.dmi'
	oxygen=0 // BIRDS HATE OXYGEN FOR SOME REASON
	nitrogen = MOLES_O2STANDARD+MOLES_N2STANDARD // So it totals to the same pressure

/turf/simulated/floor/vox/initialize(mapload)
	. = ..()
	name = "floor"

/turf/simulated/floor/vox/wood
	icon_state = "wood"

	soot_type = null
	melt_temperature = 0 // Doesn't melt.

/turf/simulated/floor/vox/wood/create_floor_tile()
	floor_tile = new /obj/item/stack/tile/wood(null)

/turf/simulated/floor/light
	name = "Light floor"
	luminosity = 5
	icon_state = "light_on"

/turf/simulated/floor/light/create_floor_tile()
	floor_tile = new /obj/item/stack/tile/light(null)

/turf/simulated/floor/light/initialize(mapload)
	..()
	return INITIALIZE_HINT_LATELOAD

/turf/simulated/floor/light/LateInitialize()
	update_icon()
	name = initial(name) // In case something renamed it while it was set up

/turf/simulated/floor/wood
	name = "floor"
	icon_state = "wood"
	soot_type = null
	melt_temperature = 0 // Doesn't melt.
	flammable = TRUE
	thermal_material = new/datum/thermal_material/wood()
	thermal_mass = 5

/turf/simulated/floor/wood/initialize(mapload)
	. = ..()
	footstep_sound = sounds_wood
	footstep_sound_barefoot = sounds_wood_barefoot
	footstep_sound_claw = sounds_wood_claw

/turf/simulated/floor/wood/create_floor_tile()
	floor_tile = new /obj/item/stack/tile/wood(null)

/turf/simulated/floor/vault
	icon_state = "rockvault"

/turf/simulated/floor/vault/initialize(mapload, type)
	icon_state = "[type]vault" // Before the floor's initialize(), so it's the look the floor goes back to
	. = ..()

/turf/simulated/wall/vault
	icon_state = "rockvault"

/turf/simulated/wall/vault/initialize(mapload, type)
	. = ..()
	icon_state = "[type]vault"

/turf/simulated/floor/engine
	name = "reinforced floor"
	icon_state = "engine"
	icon_plating = "engine"
	thermal_conductivity = 0.025
	heat_capacity = 325000
	protect_infrastructure = TRUE

	soot_type = null
	melt_temperature = 0 // Doesn't melt.
	var/secured = FALSE

/turf/simulated/floor/engine/create_floor_tile()
	return

/turf/simulated/floor/engine/attackby(obj/item/C as obj, mob/user as mob)
	if(!C)
		return
	if(!user)
		return
	if(C.is_wrench(user) && !floor_tile && !secured)
		to_chat(user, "<span class='notice'>Removing rods...</span>")
		C.playtoolsound(src, 80)
		if(do_after(user, src, 30) && istype(src, /turf/simulated/floor/engine)) // Somehow changing the turf does NOT kill the current running proc.
			new /obj/item/stack/rods(src, 2)
			ChangeTurf(/turf/simulated/floor)
			var/turf/simulated/floor/F = src
			F.make_plating()
			return
	if(iscrowbar(C))
		if (user.a_intent != I_HELP) //We assume the user is fighting
			to_chat(user, "<span class='notice'>You swing the crowbar in front of you.</span>")
			return
		else
			if(floor_tile)
				if(secured)
					to_chat(user, "<span class='warning'>Unsecure the [floor_tile.name] first!</span>")
				else
					to_chat(user, "<span class='notice'>You remove the [floor_tile.name].</span>")
					floor_tile.forceMove(src)
					floor_tile = null
					make_plating()
					// Can't play sounds from areas. - N3X
					C.playtoolsound(src, 80)
	if(istype(C, /obj/item/stack/tile/metal/plasteel) && !floor_tile)
		var/obj/item/stack/tile/T = C
		if(T.use(1))
			make_tiled_floor(T)
	if(istype(C, /obj/item/stack/bolts) && !floor_tile)
		var/obj/item/stack/bolts/B = C
		if(B.use(1))
			ChangeTurf(/turf/simulated/floor/engine/bolted)
	if(C.is_screwdriver(user) && floor_tile)
		to_chat(user, "<span class='notice'>You start [secured ? "unsecuring" : "securing"] the [floor_tile.name].</span>")
		C.playtoolsound(src, 80)
		if(do_after(user, src, 30))
			to_chat(user, "<span class='notice'>You [secured ? "unsecure" : "secure"] the [floor_tile.name] in place.</span>")
			secured = !secured
			C.playtoolsound(src, 80)
			update_icon()

/turf/simulated/floor/engine/proc/explode_layers(var/layers = 1)
	if(secured)		//plasteel tile, screwed in
		secured = FALSE
		update_icon()
		layers -= 1
		if(!layers)
			return
	if(floor_tile)	//plasteel tile, unscrewed
		qdel(floor_tile)
		floor_tile = null
		icon_state = "engine"
		update_icon()
		layers -= 1
		if(!layers)
			return
	//reinforced floor
	new /obj/item/stack/rods(src, 1)
	ChangeTurf(/turf/simulated/floor)
	var/turf/simulated/floor/F = src
	F.make_plating()
	layers -= 1

	//normal plating
	if(!layers)
		return

	var/severity = 2
	if(layers > 1)
		severity = 1
	for(var/obj/structure/cable/C in src)
		C.ex_act(severity)
	for(var/obj/machinery/atmospherics/pipe/P in src)
		P.ex_act(severity)
	for(var/obj/structure/disposalpipe/D in src)
		D.ex_act(severity)
	src.ex_act(severity)

/turf/simulated/floor/engine/ex_act(severity)
	switch(severity)
		if(1.0)
			explode_layers(pick(2,3))
		if(2.0)
			explode_layers(1)
		if(3.0)
			if(prob(10))
				explode_layers(1)

/turf/simulated/floor/engine/make_plating()
	if(floor_tile)
		floor_tile.forceMove(src)
		floor_tile = null
	intact = 0
	fix_floor()
	material = "metal"

	update_icon()
	levelupdate()

/turf/simulated/floor/engine/update_icon()
	overlays.Cut()
	icon_plating = "engine" //hotfix for now
	..()
	if(floor_tile)
		if(secured)
			overlays.Add(image('icons/turf/floors.dmi', icon_state = "r_floor"))
		else
			overlays.Add(image('icons/turf/floors.dmi', icon_state = "r_floor_unsec"))

/turf/simulated/floor/engine/bolted
	name = "bolted floor"
	desc = "This floor has jutting bolts that would make crawling across it impossible."
	icon_state = "boltedfloor"

/turf/simulated/floor/engine/bolted/attackby(obj/item/C as obj, mob/user as mob)
	if(!user || !C)
		return
	if(!C.is_wrench(user))
		return
	if(user.loc != src)
		to_chat(user, "<span class='warning'>You must stand directly on the bolted floor to unbolt it.</span>")
		return
	C.playtoolsound(src, 80)
	if(do_after(user, src, 6 SECONDS))
		new /obj/item/stack/bolts(src)
		ChangeTurf(/turf/simulated/floor/engine)

// For mappers
/turf/simulated/floor/engine/plated
	icon_state = "floor"
	secured = TRUE

/turf/simulated/floor/engine/plated/create_floor_tile()
	if(!floor_tile)
		floor_tile = new /obj/item/stack/tile/metal/plasteel(null)
		floor_tile.amount = 1
	update_icon()

/turf/simulated/floor/engine/plated/airless
	oxygen = 0.01
	nitrogen = 0.01

/turf/simulated/floor/engine/cult
	name = "engraved floor"
	icon_state = "cult"

/turf/simulated/floor/engine/cult/attack_construct(mob/user as mob)
	return 0

/turf/simulated/floor/engine/cult/cultify()
	return

/turf/simulated/floor/engine/cult/decultify()
	ChangeTurf(/turf/simulated/floor/plating)

/turf/simulated/floor/engine/cult/clockworkify()
	return

/turf/simulated/floor/engine/airless
	oxygen = 0.01
	nitrogen = 0.01

/turf/simulated/floor/engine/n20
	oxygen = 0
	nitrogen = 0
	misc_gases = list(GAS_SLEEPING = 36000)

/turf/simulated/floor/engine/nitrogen
	name = "nitrogen floor"
	icon_state = "engine"
	oxygen=0
	nitrogen = MOLES_O2STANDARD+MOLES_N2STANDARD // So it totals to the same pressure


/turf/simulated/floor/engine/vacuum
	name = "vacuum floor"
	icon_state = "engine"
	oxygen = 0
	nitrogen = 0.001
	temperature = TCMB

/turf/simulated/floor/engine/acoustic
	name = "acoustic panel"
	desc = "A special floor designed to muffle sound."
	icon_state = "acoustic"
	volume_mult = 0.1

/turf/simulated/floor/plating
	name = "plating"
	icon_state = "plating"
	intact = 0
	plane = PLATING_PLANE

/turf/simulated/floor/plating/deck
	name = "deck"
	icon_state = "deck"
	icon_plating = "deck"
	desc = "Children love to play on this deck."
	flammable = TRUE
	thermal_material = new/datum/thermal_material/wood()
	thermal_mass = 5

/turf/simulated/floor/plating/deck/initialize(mapload)
	. = ..()
	icon_state = "deck"

/turf/simulated/floor/plating/deck/update_icon()
	icon_plating = "deck"
	..()
	if(!floor_tile)
		name = "deck"
		icon_state = "deck"
		desc = "Children love to play on this deck."
	else
		name = "floor"
		desc = null

/turf/simulated/floor/plating/deck/airless
	name = "airless deck"
	oxygen = 0.01
	nitrogen = 0.01
	temperature = TCMB

/turf/simulated/floor/plating/deck/airless/initialize(mapload)
	. = ..()
	name = "deck"

/turf/simulated/floor/plating/create_floor_tile()
	return


/turf/simulated/floor/plating/airless
	icon_state = "plating"
	name = "airless plating"
	oxygen = 0.01
	nitrogen = 0.01
	temperature = TCMB

/turf/simulated/floor/plating/airless/initialize(mapload)
	. = ..()
	name = "plating"

/turf/simulated/floor/bluegrid
	icon = 'icons/turf/floors.dmi'
	icon_state = "bcircuit"

/turf/simulated/floor/greengrid
	icon = 'icons/turf/floors.dmi'
	icon_state = "gcircuit"

/turf/simulated/floor/beach
	name = "Beach"
	icon = 'icons/misc/beach.dmi'
	soot_type = null
	melt_temperature = 0 // Doesn't melt.

/turf/simulated/floor/beach/sand
	name = "Sand"
	icon_state = "sand"

/turf/simulated/floor/beach/coastline
	name = "Coastline"
	icon = 'icons/misc/beach2.dmi'
	icon_state = "sandwater"

/turf/simulated/floor/beach/coastline/north
	icon_state = "sandwater_north"

/turf/simulated/floor/beach/coastline/east
	icon = 'icons/misc/beach3.dmi'
	icon_state = "sandwater_east"

/turf/simulated/floor/beach/coastline/west
	icon = 'icons/misc/beach3.dmi'
	icon_state = "sandwater_west"

/turf/simulated/floor/beach/water
	name = "Water"
	icon_state = "water"

/turf/simulated/floor/beach/water/initialize(mapload)
	. = ..()
	if(!BW)
		BW = new
	vis_contents.Add(BW)

/turf/simulated/floor/beach/water/Destroy()
	vis_contents.Cut()
	..()

/turf/simulated/floor/grass
	name = "Grass patch"
	icon_state = "grass1"
	flammable = TRUE
	thermal_material = new/datum/thermal_material/wood()
	thermal_mass = 5
	base_icon_state = "grass"
	min_icon_states = 2
	max_icon_states = 4
	variance = 50

/turf/simulated/floor/grass/create_floor_tile()
	floor_tile = new /obj/item/stack/tile/grass(null)

/turf/simulated/floor/grass/initialize(mapload)
	. = ..()
	footstep_sound = sounds_grass
	footstep_sound_barefoot = sounds_grass
	footstep_sound_claw = sounds_grass

/turf/simulated/floor/carpet
	name = "Carpet"
	icon_state = "carpet"
	var/has_siding=1
	flammable = TRUE
	thermal_material = new/datum/thermal_material/fabric()
	thermal_mass = 5

/turf/simulated/floor/carpet/create_floor_tile()
	floor_tile = new /obj/item/stack/tile/carpet(null)

/turf/simulated/floor/carpet/New()
	if(!icon_state)
		icon_state = initial(icon_state)
	..()

/turf/simulated/floor/carpet/initialize(mapload)
	. = ..()
	if(has_siding)
		return INITIALIZE_HINT_LATELOAD

/turf/simulated/floor/carpet/LateInitialize()
	update_icon()
	for(var/direction in alldirs)
		if(istype(get_step(src,direction),/turf/simulated/floor))
			var/turf/simulated/floor/FF = get_step(src,direction)
			FF.update_icon() //so siding get updated properly

	footstep_sound = sounds_carpet
	footstep_sound_barefoot = sounds_carpet_barefoot
	footstep_sound_claw = sounds_carpet_barefoot

/turf/simulated/floor/carpet/cultify()
	return

/turf/simulated/floor/carpet/broken/initialize(mapload)
	. = ..()
	break_tile()

/turf/simulated/floor/arcade
	name = "Arcade Carpet"
	icon_state = "arcade"
	flammable = TRUE
	thermal_material = new/datum/thermal_material/fabric()
	thermal_mass = 5

/turf/simulated/floor/arcade/create_floor_tile()
	floor_tile = new /obj/item/stack/tile/arcade(null)
	..()

/turf/simulated/floor/carpet/shag
	name = "Shag Carpet"
	icon_state = "shagcarpet-dark"
	has_siding = FALSE

/turf/simulated/floor/carpet/shag/create_floor_tile()
	floor_tile = new /obj/item/stack/tile/carpet/shag(null)

/turf/simulated/floor/damaged
	var/broken_prob = 71

/turf/simulated/floor/damaged/pick_icon_state()
	if(prob(broken_prob))
		break_tile()
	else // Burnt states.
		burn_tile()

	. = ..()

/turf/simulated/floor/damaged/broken
	broken_prob = 100

/turf/simulated/floor/damaged/burnt
	broken_prob = 0

/turf/simulated/floor/damaged/airless
	name        = "airless floor"
	oxygen      = 0.01
	nitrogen    = 0.01
	temperature = TCMB

/turf/simulated/floor/damaged/airless/broken
	broken_prob = 100

/turf/simulated/floor/damaged/airless/burnt
	broken_prob = 0

/turf/simulated/floor/plating/ironsand
	name = "Iron Sand"
	icon_state = "ironsand1"
	base_icon_state = "ironsand"
	min_icon_states = 1
	max_icon_states = 15
	variance = 100

/turf/simulated/floor/plating/damaged
	var/broken_prob = 75

/turf/simulated/floor/plating/damaged/broken
	broken_prob = 100

/turf/simulated/floor/plating/damaged/burnt
	broken_prob = 0

/turf/simulated/floor/plating/damaged/pick_icon_state()
	if(prob(broken_prob))
		break_tile()
	else // Burnt states.
		burn_tile()

	. = ..()

/turf/simulated/floor/plating/damaged/airless
	name = "airless plating"
	oxygen = 0.01
	nitrogen = 0.01
	temperature = TCMB

/turf/simulated/floor/plating/damaged/airless/broken
	broken_prob = 100

/turf/simulated/floor/plating/damaged/airless/burnt
	broken_prob = 0

//syndie themed
/turf/simulated/floor/dark
	icon_state = "dark"

//Server rooms, supercooled nitrogen atmosphere
/turf/simulated/floor/server
	icon_state = "dark"
	oxygen = 0
	temperature = 90
	nitrogen = MOLES_O2STANDARD+MOLES_N2STANDARD

/turf/simulated/floor/server/bluegrid
	icon_state = "bcircuit"

/turf/simulated/floor/server/one_atmosphere
	nitrogen = (ONE_ATMOSPHERE*CELL_VOLUME/(90*R_IDEAL_GAS_EQUATION))

/turf/simulated/floor/server/one_atmosphere/bluegrid
	icon_state = "bcircuit"

// VOX SHUTTLE SHIT
/turf/simulated/floor/shuttle/vox
	oxygen=0 // BIRDS HATE OXYGEN FOR SOME REASON
	nitrogen = MOLES_O2STANDARD+MOLES_N2STANDARD // So it totals to the same pressure
	//icon = 'icons/turf/shuttle-debug.dmi'

/turf/simulated/floor/shuttle/plating/vox
	oxygen=0 // BIRDS HATE OXYGEN FOR SOME REASON
	nitrogen = MOLES_O2STANDARD+MOLES_N2STANDARD // So it totals to the same pressure
	//icon = 'icons/turf/shuttle-debug.dmi'

// Plated catwalks
/turf/simulated/floor/plated_catwalk
	icon = 'icons/turf/catwalks.dmi'
	icon_state = "pcat0"
	name = "plated catwalk"
	desc = "A hybrid floor tile-catwalk which provides visibility and easy access to pipes and wires beneath it."
	plane = TURF_PLANE
	layer = PAINT_LAYER
	intact = 0
	hatch_installed = TRUE
	hatch_open = FALSE

/turf/simulated/floor/plated_catwalk/create_floor_tile()
	if(!floor_tile)
		floor_tile = new /obj/item/stack/tile/plated_catwalk(null)
		floor_tile.amount = 1

/turf/simulated/floor/plated_catwalk/initialize(mapload)
	. = ..()
	update_icon()

/turf/simulated/floor/plated_catwalk/dark
	icon_state = "pcat0d"
	catwalk_suffix = "d"
