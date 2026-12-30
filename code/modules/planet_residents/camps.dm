// Camps for planet residents. One is placed on the shared home planet the first time someone settles there.
// These are deliberately NOT /datum/map_element/ruin subtypes, so planet generation never rolls them as ruins.
// Ships can't crush them: a ship with nowhere safe to land comes down on ruins, but never on the residents' home.

/area/ruin/resident_camp
	name = "settlement"
	shuttle_can_crush = FALSE

/area/exposed_ruin/resident_camp
	name = "settlement grounds"
	shuttle_can_crush = FALSE

/// Spawn point for planet residents. Collected and deleted when the camp is placed.
/obj/effect/landmark/planet_resident
	name = "planet_resident"

/// Wooden barrel that starts full of drinking water
/obj/structure/reagent_dispensers/cauldron/barrel/wood/water
	name = "water barrel"

/obj/structure/reagent_dispensers/cauldron/barrel/wood/water/initialize(mapload)
	. = ..()
	reagents.add_reagent(WATER, 300)
	update_icon()

/// Metal barrel full of fuel that is already burning, for light and warmth
/obj/structure/reagent_dispensers/cauldron/barrel/burning
	name = "fire barrel"

/obj/structure/reagent_dispensers/cauldron/barrel/burning/initialize(mapload)
	. = ..()
	reagents.add_reagent(FUEL, 150)
	burning = TRUE
	processing_objects.Add(src)
	update_icon()

/// Fireplace that starts stoked and burning
/obj/machinery/space_heater/campfire/stove/fireplace/lit

/obj/machinery/space_heater/campfire/stove/fireplace/lit/initialize(mapload)
	. = ..()
	cell.charge = cell.maxcharge
	on = TRUE
	update_icon()

/datum/map_element/resident_camp
	own_areas = TRUE // Like ruins
	name = "resident camp"
	type_abbreviation = "RC"
	file_path = null

/datum/map_element/resident_camp/grey
	name = "Grey survey outpost"
	file_path = "maps/ruins/resident_camps/grey_outpost.dmm"

/datum/map_element/resident_camp/jungle
	name = "tribal village"
	file_path = "maps/ruins/resident_camps/jungle_village.dmm"

/datum/map_element/resident_camp/grass
	name = "hunter's longhouse"
	file_path = "maps/ruins/resident_camps/grass_longhouse.dmm"

/datum/map_element/resident_camp/beach
	name = "castaway hut"
	file_path = "maps/ruins/resident_camps/beach_hut.dmm"

/datum/map_element/resident_camp/desert
	name = "nomad camp"
	file_path = "maps/ruins/resident_camps/desert_camp.dmm"

/datum/map_element/resident_camp/lava
	name = "mining camp"
	file_path = "maps/ruins/resident_camps/lava_mining_camp.dmm"

/datum/map_element/resident_camp/snow
	name = "trapper's cabin"
	file_path = "maps/ruins/resident_camps/snow_cabin.dmm"

/datum/map_element/resident_camp/urban
	name = "scavenger shack"
	file_path = "maps/ruins/resident_camps/urban_shack.dmm"
