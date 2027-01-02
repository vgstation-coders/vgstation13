/********************************************
*                IN THIS FILE               *
*          Climate Datum, Weather Datum     *
*                                           *
********************************************/

#define PREDICTION_MINIMUM 4 //minimum number of forecast entries, counts separate weather entries indifferent to their length
#define PREDICTION_MAXIMUM 10 //maximum attempts we will try to forecast, this matters because the same weather might get rolled repeatedly
//this is important because if the next forecasted weather is the same as the one before it, it just adds to the first's timer instead
//Forecast will stay unchanged until there are less than PREDICTION_MINIMUM weathers, at which point it will make a new forecast
//Every forecast is freshly generated, which means forecasts change!

#define INTENSIFY 1
#define ABATE -1

var/list/weathertracker = list() //associative list, gathers time spent one each weather for scoreboard

/datum/climate
	var/name = "climate"
	var/datum/weather/current_weather
	var/list/datum/weather/forecasts = list()
	var/cycle_freq = list(3 MINUTES,6 MINUTES) //shortest possible time, longest possible time until next weather
	var/datum/virtual_z/v //virtual z-level the climate is occupying
	var/list/datum/virtual_z/additional_v= list() //additional v-levels we occupy treated as secondary.
	var/list/allowed_weather_types = list() // List of weather types this climate can have
	var/list/weather_transitions = list() // Associative list: weather_type = list(possible_transitions)
	var/list/weather_intensities = list() // Associative list: weather_type = intensity_level
	var/starting_weather_type = null // The initial weather type for this climate
	var/weather_image_type = /obj/effect/weather_holder // The type of weather holder this climate uses
	var/obj/effect/weather_holder/weather_image = null // The weather holder object for this climate
	var/alist/weather_turfs = alist() // All turfs affected by this climate (includes snow turfs and other outdoor turfs), as turf = TRUE. An alist, so adding, removing and checking a turf never scans it.

/datum/climate/New(var/datum/virtual_z/vz,var/random_starting_weather = FALSE)
	..()
	if(!vz)
		CRASH("Attempted to create climate with null virtual_z.")
	v = vz
	setup_weather_system()
	if(random_starting_weather)
		starting_weather_type = pick(allowed_weather_types)
	if(starting_weather_type)
		current_weather = new starting_weather_type(src)
		forecast()
	else
		WARNING("Climate tried to forecast without a starting weather.")
		message_admins("Climate tried to forecast without a starting weather.")
	if(!weather_image_type)
		return
	if(!weather_image)
		weather_image = new weather_image_type(src)
	if(current_weather)
		weather_image.UpdatePrecipitation(current_weather.precip_intensity)
	else
		weather_image.UpdatePrecipitation(WEATHER_CALM)
#ifdef OPENDREAM_WEATHER_EXISTS
	opendream_wind_angle = rand(0, 359)
	update_opendream_weather(0)
#endif

// Register any outdoor turf with this climate (generalized for all weather types)
/datum/climate/proc/register_weather_turf(var/turf/T,var/force = FALSE)
	if(!T)
		return
	if(!force)
		if(!isopensurface(T.loc))
			// A turf registered while outdoors that is now under a roof (e.g. a camp loaded over open ground) must lose its weather image too, not just its place in the list
			if(weather_turfs[T])
				unregister_weather_turf(T)
			return
	weather_turfs[T] = TRUE
	if(weather_image)
		T.vis_contents |= weather_image
#ifdef OPENDREAM_WEATHER_EXISTS
	T.opendream_exposed = TRUE // Drawn rain and snow fall where the sprites are
#endif

// Unregister an outdoor turf from this climate
/datum/climate/proc/unregister_weather_turf(var/turf/T)
	if(!T)
		return
	weather_turfs -= T
	if(weather_image && (weather_image in T.vis_contents))
		T.vis_contents -= weather_image
#ifdef OPENDREAM_WEATHER_EXISTS
	T.opendream_exposed = FALSE
#endif

// Makes this climate also cover another virtual z-level, sharing its weather with the main one.
// Call it once the level's areas are final (e.g. after vault generation), as it registers the level's outdoor turfs.
/datum/climate/proc/add_vlevel(var/datum/virtual_z/vz)
	if(!vz || vz == v || (vz in additional_v))
		return FALSE
	additional_v += vz
	vz.register_weather_turfs(src)
#ifdef OPENDREAM_WEATHER_EXISTS
	opendream_skies_changed()
#endif
	return TRUE

// Names every virtual z-level this climate covers, e.g. "vZ-1" or "vZ-1+(vZ-4)". For admin-facing text.
/datum/climate/proc/vlevel_label()
	. = "vZ-[v.id]"
	if(additional_v.len)
		var/list/extra = list()
		for(var/datum/virtual_z/a_vz in additional_v)
			extra += "vZ-[a_vz.id]"
		. += "+([jointext(extra, ",")])"

// Override this in climate subtypes to define the weather system
/datum/climate/proc/setup_weather_system()
	return

/datum/climate/proc/forecast()
	if(!current_weather)
		CRASH("Forecast called with null current_weather on [src]")
	if(!istype(current_weather, /datum/weather))
		CRASH("Forecast called with invalid current_weather ([current_weather]) on [src] - expected weather instance, got [current_weather.type]")

	// Validate that current weather type has transitions defined
	if(!(current_weather.type in weather_transitions))
		CRASH("Forecast called but current weather type [current_weather.type] not found in weather_transitions for [src]")

	var/cycle = 1
	clear_forecast()
	forecasts = list(current_weather) //project based on current weather
	while(forecasts.len <= PREDICTION_MINIMUM+1 && cycle <= PREDICTION_MAXIMUM)
		var/datum/weather/W = forecasts[forecasts.len]
		if(!istype(W, /datum/weather))
			CRASH("Forecast found invalid weather in forecasts list: [W]")
		var/list/possible_transitions = weather_transitions[W.type]
		if(!possible_transitions || !possible_transitions.len)
			break //No further transitions possible
		var/path = pickweight(possible_transitions)
		if(isnull(path))
			CRASH("Forecast got null path from pickweight for weather type [W.type] - transitions: [json_encode(possible_transitions)]")
		if(!ispath(path, /datum/weather))
			CRASH("Forecast got invalid path [path] from pickweight for weather type [W.type] - expected weather type path")
		if(path == W.type)
			W.timeleft += round(rand(cycle_freq[1],cycle_freq[2]),SS_WAIT_WEATHER)
		else
			var/datum/weather/future = new path(src)
			forecasts += future
		if(possible_transitions.len == 1)
			break //Forecast no further.
		cycle++
	forecasts -= current_weather //remove it from our future weather

/datum/climate/proc/clear_forecast()
	while(forecasts.len)
		var/datum/weather/W = forecasts[1]
		forecasts -= W
		qdel(W)

/datum/climate/proc/tick()
	if(!current_weather)
		return
	if(!v.active)
		return
	current_weather.tick()
	if(current_weather.timeleft <= 0)
		change_weather(forecasts[1],force = TRUE)
		forecasts -= forecasts[1]
	if(forecasts.len < PREDICTION_MINIMUM)
		forecast()

// Get the planet associated with this climate's virtual_z level
/datum/climate/proc/get_planet()
	if(!v)
		return null
	return v.planet

#define INVALID_STEP -1
#define CANNOT_CHANGE -2
//step -1 to go down a step, 1 to go up a step
/datum/climate/proc/weather_shift(var/direction = INTENSIFY)
	if(direction**2 != 1)
		return INVALID_STEP //must be 1 or -1
	if(current_weather)
		var/current_intensity = weather_intensities[current_weather.type]
		if(isnull(current_intensity))
			return CANNOT_CHANGE
		var/target_intensity = current_intensity + direction
		var/preferred_weather = null
		for(var/weather_type in allowed_weather_types)
			if(weather_intensities[weather_type] == target_intensity)
				var/list/possible_transitions = weather_transitions[current_weather.type]
				if(possible_transitions && (weather_type in possible_transitions))
					preferred_weather = weather_type
					break
		if(!preferred_weather)
			return CANNOT_CHANGE
		if(preferred_weather == current_weather.type)
			return FALSE
		current_weather.timeleft = min(1 MINUTES, current_weather.timeleft)
		var/list/old_transitions = weather_transitions[current_weather.type]
		weather_transitions[current_weather.type] = list()
		weather_transitions[current_weather.type][preferred_weather] = 100
		forecast()
		weather_transitions[current_weather.type] = old_transitions
		return TRUE

/datum/climate/proc/change_weather(weather, force = FALSE)
	if(ispath(weather))
		//We have been provided a path. Let's see if it's identical to the one we have.
		if(weather == current_weather.type) //This is a separate check so that we can have our warning work.
			return //No need to change, this is our current type.
		else
			if(force)
				if(current_weather)
					current_weather.stop_weather_sounds()
				qdel(current_weather)
				current_weather = new weather(src)
				current_weather.execute()
				current_weather.update_weather_sounds()
			else
				weather_transitions[current_weather.type] = list()
				weather_transitions[current_weather.type][weather] = 100

	else if(istype(weather,/datum/weather))
		//We have been given a specific weather datum. It may be modified, so run it no matter what.
		if(force)
			if(current_weather)
				current_weather.stop_weather_sounds()
			qdel(current_weather)
			current_weather = weather
			current_weather.execute()
			current_weather.update_weather_sounds()
		else
			var/datum/weather/W = weather
			weather_transitions[current_weather.type] = list()
			weather_transitions[current_weather.type][W.type] = 100

	else
		WARNING("Change weather was called with [weather], neither a weather datum nor a path.")

/datum/climate/arctic
	name = "snow" //what scoreboard displays

	starting_weather_type = /datum/weather/snow/calm
	weather_image_type = /obj/effect/weather_holder/blizzard
	allowed_weather_types = list(
		/datum/weather/snow/calm,
		/datum/weather/snow/light,
		/datum/weather/snow/heavy,
		/datum/weather/snow/blizzard,
		/datum/weather/snow/blizzard/omega
	)
	weather_intensities = list(
		/datum/weather/snow/calm = 0,
		/datum/weather/snow/light = 1,
		/datum/weather/snow/heavy = 2,
		/datum/weather/snow/blizzard = 3,
		/datum/weather/snow/blizzard/omega = 4
	)
	weather_transitions = list(
		/datum/weather/snow/calm = list(
			/datum/weather/snow/calm = 60,
			/datum/weather/snow/light = 40
		),
		/datum/weather/snow/light = list(
			/datum/weather/snow/calm = 25,
			/datum/weather/snow/light = 55,
			/datum/weather/snow/heavy = 20
		),
		/datum/weather/snow/heavy = list(
			/datum/weather/snow/light = 30,
			/datum/weather/snow/heavy = 60,
			/datum/weather/snow/blizzard = 10
		),
		/datum/weather/snow/blizzard = list(
			/datum/weather/snow/heavy = 65,
			/datum/weather/snow/blizzard = 35
		),
		/datum/weather/snow/blizzard/omega = list(
			/datum/weather/snow/heavy = 100
		)
	)

/datum/climate/temperate
	name = "temperate"
	starting_weather_type = /datum/weather/standard
	weather_image_type = /obj/effect/weather_holder/temperate
	allowed_weather_types = list(
		/datum/weather/standard,
		/datum/weather/cloudy,
		/datum/weather/cloudy/rain,
		/datum/weather/cloudy/rain/heavy,
		/datum/weather/cloudy/storm,
	)
	weather_intensities = list(
		/datum/weather/standard = 0,
		/datum/weather/cloudy = 1,
		/datum/weather/cloudy/rain = 2,
		/datum/weather/cloudy/rain/heavy = 3,
		/datum/weather/cloudy/storm = 4,
	)
	weather_transitions = list(
		/datum/weather/standard = list(
			/datum/weather/standard = 60,
			/datum/weather/cloudy = 40,
		),
		/datum/weather/cloudy = list(
			/datum/weather/standard = 30,
			/datum/weather/cloudy = 40,
			/datum/weather/cloudy/rain = 30
		),
		/datum/weather/cloudy/rain = list(
			/datum/weather/cloudy = 35,
			/datum/weather/cloudy/rain = 45,
			/datum/weather/cloudy/rain/heavy = 20
		),
		/datum/weather/cloudy/rain/heavy = list(
			/datum/weather/cloudy/rain = 50,
			/datum/weather/cloudy/rain/heavy = 35,
			/datum/weather/cloudy/storm = 15
		),
		/datum/weather/cloudy/storm = list(
			/datum/weather/cloudy/rain/heavy = 85,
			/datum/weather/cloudy/storm = 15
		)
	)

/datum/climate/tropical
	name = "tropical"
	starting_weather_type = /datum/weather/standard
	weather_image_type = /obj/effect/weather_holder/tropical
	allowed_weather_types = list(
		/datum/weather/standard,
		/datum/weather/cloudy,
		/datum/weather/cloudy/rain,
		/datum/weather/cloudy/storm,
	)
	weather_intensities = list(
		/datum/weather/standard = 0,
		/datum/weather/cloudy = 1,
		/datum/weather/cloudy/rain = 2,
		/datum/weather/cloudy/storm = 3,
	)
	weather_transitions = list(
		/datum/weather/standard = list(
			/datum/weather/standard = 80,
			/datum/weather/cloudy = 20,
		),
		/datum/weather/cloudy = list(
			/datum/weather/standard = 50,
			/datum/weather/cloudy = 25,
			/datum/weather/cloudy/rain = 25,
		),
		/datum/weather/cloudy/rain = list(
			/datum/weather/cloudy = 50,
			/datum/weather/cloudy/rain = 38,
			/datum/weather/cloudy/storm = 12,
		),
		/datum/weather/cloudy/storm = list(
			/datum/weather/cloudy/rain = 85,
			/datum/weather/cloudy/storm = 15
		)
	)

/datum/climate/desert
	name = "desert"
	starting_weather_type = /datum/weather/desert
	weather_image_type = /obj/effect/weather_holder/desert
	allowed_weather_types = list(
		/datum/weather/desert,
		/datum/weather/dust_storm,
		/datum/weather/sand_storm,
		/datum/weather/heatwave,
	)
	weather_intensities = list(
		/datum/weather/desert = 0,
		/datum/weather/dust_storm = 1,
		/datum/weather/sand_storm = 2,
		/datum/weather/heatwave = 3,
	)
	weather_transitions = list(
		/datum/weather/desert = list(
			/datum/weather/desert = 70,
			/datum/weather/dust_storm = 30,
		),
		/datum/weather/dust_storm = list(
			/datum/weather/desert = 30,
			/datum/weather/dust_storm = 55,
			/datum/weather/sand_storm = 15,
		),
		/datum/weather/sand_storm = list(
			/datum/weather/dust_storm = 55,
			/datum/weather/sand_storm = 30,
			/datum/weather/heatwave = 15,
		),
		/datum/weather/heatwave = list(
			/datum/weather/sand_storm = 75,
			/datum/weather/heatwave = 25,
		)
	)

/datum/climate/lava
	name = "lava"
	starting_weather_type = /datum/weather/lava
	weather_image_type = /obj/effect/weather_holder/lava
	allowed_weather_types = list(
		/datum/weather/lava,
		/datum/weather/ash,
		/datum/weather/ash/storm,
	)
	weather_intensities = list(
		/datum/weather/lava = 0,
		/datum/weather/ash = 1,
		/datum/weather/ash/storm = 2,
	)
	weather_transitions = list(
		/datum/weather/lava = list(
			/datum/weather/lava = 60,
			/datum/weather/ash = 40,
		),
		/datum/weather/ash = list(
			/datum/weather/lava = 35,
			/datum/weather/ash = 50,
			/datum/weather/ash/storm = 15
		),
		/datum/weather/ash/storm = list(
			/datum/weather/ash = 80,
			/datum/weather/ash/storm = 20,
		)
	)

/datum/climate/wasteland
	name = "wasteland"
	starting_weather_type = /datum/weather/desert
	weather_image_type = /obj/effect/weather_holder/fallout
	allowed_weather_types = list(
		/datum/weather/fallout,
		/datum/weather/fallout/storm,
		/datum/weather/desert,
		/datum/weather/cloudy/rain/toxic,
		/datum/weather/cloudy/rain/heavy/toxic,
	)
	weather_intensities = list(
		/datum/weather/fallout/storm = 0,
		/datum/weather/fallout = 1,
		/datum/weather/desert = 2,
		/datum/weather/cloudy/rain/toxic = 3,
		/datum/weather/cloudy/rain/heavy/toxic = 4,
	)
	weather_transitions = list(
		/datum/weather/fallout/storm = list(
			/datum/weather/fallout = 80,
			/datum/weather/fallout/storm = 20,
		),
		/datum/weather/fallout = list(
			/datum/weather/fallout/storm = 15,
			/datum/weather/fallout = 55,
			/datum/weather/desert = 30
		),
		/datum/weather/desert = list(
			/datum/weather/fallout = 40,
			/datum/weather/desert = 45,
			/datum/weather/cloudy/rain/toxic = 15,
		),
		/datum/weather/cloudy/rain/toxic = list(
			/datum/weather/desert = 45,
			/datum/weather/cloudy/rain/toxic = 40,
			/datum/weather/cloudy/rain/heavy/toxic = 15,
		),
		/datum/weather/cloudy/rain/heavy/toxic = list(
			/datum/weather/cloudy/rain/toxic = 80,
			/datum/weather/cloudy/rain/heavy/toxic = 20,
		)
	)

/datum/climate/xeno
	name = "xenoclime"
	starting_weather_type = /datum/weather/standard
	weather_image_type = /obj/effect/weather_holder/xeno
	allowed_weather_types = list(
		/datum/weather/standard,
		/datum/weather/cloudy/rain/acid,
		/datum/weather/cloudy/rain/heavy/acid,
	)
	weather_intensities = list(
		/datum/weather/standard = 0,
		/datum/weather/cloudy/rain/acid = 1,
		/datum/weather/cloudy/rain/heavy/acid = 2,
	)
	weather_transitions = list(
		/datum/weather/standard = list(
			/datum/weather/standard = 65,
			/datum/weather/cloudy/rain/acid = 35,
		),
		/datum/weather/cloudy/rain/acid = list(
			/datum/weather/standard = 50,
			/datum/weather/cloudy/rain/acid = 35,
			/datum/weather/cloudy/rain/heavy/acid = 15
		),
		/datum/weather/cloudy/rain/heavy/acid = list(
			/datum/weather/cloudy/rain/acid = 80,
			/datum/weather/cloudy/rain/heavy/acid = 20,
		)
	)


//junglestation's climate
/datum/climate/jungle
	name = "jungle"
	starting_weather_type = /datum/weather/standard
	weather_image_type = /obj/effect/weather_holder/tropical
	cycle_freq = list(5 MINUTES, 10 MINUTES)
	allowed_weather_types = list(
		/datum/weather/standard,
		/datum/weather/cloudy/rain,
		/datum/weather/cloudy/rain/heavy,
		/datum/weather/cloudy/rain/monsoon,
	)
	weather_intensities = list(
		/datum/weather/standard = 0,
		/datum/weather/cloudy/rain = 1,
		/datum/weather/cloudy/rain/heavy = 2,
		/datum/weather/cloudy/rain/monsoon = 3,
	)
	weather_transitions = list(
		/datum/weather/standard = list(
			/datum/weather/standard = 50,
			/datum/weather/cloudy/rain = 50,
		),
		/datum/weather/cloudy/rain = list(
			/datum/weather/standard = 30,
			/datum/weather/cloudy/rain = 35,
			/datum/weather/cloudy/rain/heavy = 35,
		),
		/datum/weather/cloudy/rain/heavy = list(
			/datum/weather/cloudy/rain = 20,
			/datum/weather/cloudy/rain/heavy = 65,
			/datum/weather/cloudy/rain/monsoon = 15,
		),
		/datum/weather/cloudy/rain/monsoon = list(
			/datum/weather/cloudy/rain/heavy = 67,
			/datum/weather/cloudy/rain/monsoon = 33
		)
	)


#ifdef OPENDREAM_WEATHER_EXISTS
///////////////////////////////////  OPENDREAM //////////////////////////////
// On OpenDream clients draw rain, snow, the shadows of clouds and lightning themselves, under the sky of a vLevel (see
// daynightcycle.dm). Weather it can't draw keeps its sprites, and so does a vLevel without a sky.

/datum/climate
	var/opendream_wind_angle = 0 // Which way the wind blows here

/datum/weather
	var/opendream_kind // "rain", "snow", or null for nothing that OpenDream can draw
	var/opendream_strength = 0 // How hard it comes down, from 0 to 1
	var/opendream_clouds = 0 // How cloudy it is, from 0 to 1. Clouds are larger from 0.65, and at 1 they cover the sky evenly.
	var/opendream_wind = 0.8 // In tiles a second. The shadows of clouds go 0.4 times as fast.

// Whether each vLevel we cover has a sky to draw weather under
/datum/climate/proc/has_opendream_sky()
	for(var/datum/virtual_z/vz in list(v) + additional_v)
		if(!vz.opendream_sky)
			return FALSE
	return TRUE

// Whether clients draw what's falling now, so that it needs no sprites
/datum/climate/proc/opendream_draws_weather()
	return current_weather?.opendream_kind && has_opendream_sky()

/datum/climate/proc/update_opendream_weather(var/fade)
	var/datum/weather/W = current_weather
	if(!W)
		return
	var/kind = opendream_draws_weather() ? W.opendream_kind : null // A vLevel with a sky shows the sprites too, if another one needs them
	for(var/datum/virtual_z/vz in list(v) + additional_v)
		if(vz.opendream_sky)
			opendream_weather(vz.opendream_sky, kind, W.opendream_strength, W.opendream_clouds, W.opendream_wind * cos(opendream_wind_angle), W.opendream_wind * sin(opendream_wind_angle), fade)

// Call when a vLevel we cover gets a sky, or when we cover another vLevel: draws the weather there, and puts the sprites on or takes them off
/datum/climate/proc/opendream_skies_changed()
	update_opendream_weather(0)
	weather_image?.UpdatePrecipitation(current_weather ? current_weather.precip_intensity : WEATHER_CALM)

/datum/weather/snow/calm
	opendream_kind = "snow"
	opendream_strength = 0.2
	opendream_clouds = 0.5

/datum/weather/snow/light
	opendream_kind = "snow"
	opendream_strength = 0.45
	opendream_clouds = 0.65
	opendream_wind = 1

/datum/weather/snow/heavy
	opendream_kind = "snow"
	opendream_strength = 0.75
	opendream_clouds = 0.8
	opendream_wind = 2.5

/datum/weather/snow/blizzard
	opendream_kind = "snow"
	opendream_strength = 1
	opendream_clouds = 1
	opendream_wind = 7

/datum/weather/standard
	opendream_clouds = 0.25

/datum/weather/cloudy
	opendream_clouds = 0.5
	opendream_wind = 0.9

/datum/weather/cloudy/rain
	opendream_kind = "rain"
	opendream_strength = 0.4
	opendream_clouds = 0.65
	opendream_wind = 1.1

/datum/weather/cloudy/rain/heavy
	opendream_strength = 0.7
	opendream_clouds = 0.8
	opendream_wind = 2

/datum/weather/cloudy/rain/monsoon
	opendream_strength = 1
	opendream_clouds = 1
	opendream_wind = 6

/datum/weather/cloudy/storm
	opendream_kind = "rain"
	opendream_strength = 1
	opendream_clouds = 1
	opendream_wind = 4

// These have sprites of their own
/datum/weather/cloudy/storm/dry
	opendream_kind = null

/datum/weather/cloudy/rain/toxic
	opendream_kind = null

/datum/weather/cloudy/rain/heavy/toxic
	opendream_kind = null

/datum/weather/cloudy/rain/acid
	opendream_kind = null

/datum/weather/cloudy/rain/heavy/acid
	opendream_kind = null
#endif

///////////////////////////////////  WEATHER DATUMS //////////////////////////////
/datum/weather
	var/name = "weather"
	var/timeleft = 1
	var/datum/climate/parent
	var/temperature = T20C
	var/precip_intensity = WEATHER_CALM
	var/tile_interval = 5
	var/precip_prob = 0
	var/precip_rate = list(0,0)
	var/precip_estimate = "snowing"
	var/weather_sound = null // Sound file for this weather type
	var/weather_sound_volume = 50 // Volume for the weather sound
	var/light_modifier = 1 // Light reduction multiplier (1 = normal, 0.8 = 20% darker, etc.)
	var/exposed_damage = 0 //damage per tick to unprotected limbs
	var/damage_type = BRUTE //type of damage to deal
	var/precip_reagent = null //reagent ID of what's falling (WATER, PACID), so species that react to it (ACID4WATER) can be handled
	var/slowdown = 0 //speed reduction to apply to mobs
	var/vision_reduction = 0 //tiles of vision reduction (0 = none, 1 = slight, 3 = significant)

/datum/weather/New(var/datum/climate/C)
	parent = C
	timeleft = round(rand(parent.cycle_freq[1],parent.cycle_freq[2]),SS_WAIT_WEATHER)
	//round to 2 seconds, since that's how often we check in

/datum/weather/proc/execute()
#ifdef OPENDREAM_WEATHER_EXISTS
	parent.update_opendream_weather(SKY_WEATHER_FADE_TIME)
#endif
	if(parent.weather_image)
		parent.weather_image.UpdatePrecipitation(precip_intensity)

	// Update lighting based on weather conditions
	var/datum/virtual_z/vz = parent.v
	if(!vz)
		CRASH("execute called on weather with null virtual_z.")
	for(var/datum/virtual_z/lit_vz in list(vz) + parent.additional_v)
		if(lit_vz.weather_mod == light_modifier) // As bright as the last weather, nothing to relight
			continue
		lit_vz.weather_mod = light_modifier
		SSDayNight.update_lighting(lit_vz, immediate = TRUE)

/datum/weather/proc/tick()
	timeleft -= SS_WAIT_WEATHER
	weathertracker[name] += SS_WAIT_WEATHER


/datum/weather/proc/weather_details()
	return //additional info to report to the climate computer

/datum/weather/proc/get_weather_affected_players()
	var/list/playerlist = list()
	var/list/players_near_weather = list()

	var/datum/virtual_z/vz = parent.v
	if(!vz)
		CRASH("get_weather_affected_players called on weather with null virtual_z.")
	players_near_weather = vz.get_players()
	for(var/datum/virtual_z/extra_vz in parent.additional_v)
		players_near_weather += extra_vz.get_players()

	// Filter to only players in open surface areas (not caves/indoors)
	for(var/mob/M in players_near_weather)
		if(!istype(M, /mob/living))
			continue
		var/mob/living/L = M
		var/area/A = get_area(L)
		if(A && isopensurface(A))
			playerlist += L

	return playerlist

/datum/weather/proc/update_weather_sounds()
	var/list/affected_players = get_weather_affected_players()
	for(var/mob/living/M in affected_players)
		M.update_weather_sounds(FALSE)

/datum/weather/proc/stop_weather_sounds()
	var/list/affected_players = get_weather_affected_players()
	for(var/mob/living/M in affected_players)
		M.update_weather_sounds(TRUE)

/datum/weather/snow
	precip_intensity = WEATHER_CALM
	tile_interval = 5
	precip_prob = 0
	precip_rate = list(0,0)
	precip_estimate = "snowing"

/datum/weather/snow/weather_details()
	return "<b>Snowfall:</b> <div class='line'>[precip_estimate] </div>"

/datum/weather/snow/New(var/datum/climate/C)
	..()

/datum/weather/snow/execute()
	for(var/obj/machinery/teleport/hub/emergency/E in machines)
		var/datum/virtual_z/hub_vz = E.get_virtual_z()
		if(hub_vz != parent.v && !(hub_vz in parent.additional_v)) // Snowing on another level, like an arctic planet
			continue
		E.alarm(!(precip_intensity % WEATHER_SEVERE))
		//sends 1 if precip_intensity equals blizzard exactly, otherwise sends 0
	..()
	// Update environment for snow turfs that respond to weather changes
	for(var/turf/unsimulated/floor/snow/tile in parent.weather_turfs)
		if(tile.real_snow_tile && !tile.ignore_blizzard_updates)
			tile.update_environment()
	force_update_snowfall_sfx()

/datum/weather/snow/tick()
	..()
	if(!prob(precip_prob))
		return
	var/i = rand(1,tile_interval)
	for(var/turf/unsimulated/floor/snow/tile in parent.weather_turfs)
		if(i == tile_interval)
			tile.change_snowballs(precip_rate[1],precip_rate[2])
			tile.ClearSnowprints()
			i = 1
		else
			i++

/datum/weather/snow/proc/force_update_snowfall_sfx() //Since the vision blocking UI only updates on Entered, let's call it.
	var/list/affected_players = get_weather_affected_players()
	for(var/mob/M in affected_players)
		if(M && M.client)
			var/turf/unsimulated/floor/snow/snow = get_turf(M)
			if(snow && istype(snow))
				snow.Entered(M)

//////////////////////// SNOW SUBTYPES ////////////////////////

/datum/weather/snow/calm
	name = "calm"
	precip_intensity = WEATHER_CALM
	precip_prob = 3
	precip_rate = list(-1,0)
	temperature = T_ARCTIC
	precip_estimate = "minimal"
	weather_sound = 'sound/misc/snowstorm/snowfall_calm.ogg'
	weather_sound_volume = 30

/datum/weather/snow/light
	name = "light"
	precip_intensity = WEATHER_MODERATE
	precip_prob = 5
	precip_rate = list(1,8)
	temperature = T_ARCTIC - 5
	precip_estimate = "about 1.5cm/minute (light)"
	weather_sound = 'sound/misc/snowstorm/snowfall_average.ogg'
	weather_sound_volume = 40
	vision_reduction = 1

/datum/weather/snow/heavy
	name = "<font color='orange'>heavy</font>"
	precip_intensity = WEATHER_HEAVY
	precip_prob = 8
	precip_rate = list(2,15)
	temperature = T_ARCTIC - 10
	precip_estimate = "<font color='orange'>about 4.8cm/minute (heavy)</font>"
	weather_sound = 'sound/misc/snowstorm/snowfall_hard.ogg'
	weather_sound_volume = 60
	vision_reduction = 2

/datum/weather/snow/blizzard
	name = "<font color='red'>blizzard</font>"
	precip_intensity = WEATHER_SEVERE
	tile_interval = 3
	precip_prob = 12
	precip_rate = list(3,20)
	temperature = T_ARCTIC - 20
	precip_estimate = "<font color='red'>about 10.8cm/minute (ALERT)</font>"
	weather_sound = 'sound/misc/snowstorm/snowfall_blizzard.ogg'
	weather_sound_volume = 80
	vision_reduction = 3

/datum/weather/snow/blizzard/omega
	name = "<font color='purple'>dark season</font>"
	precip_prob = 15
	precip_estimate = "<font color='purple'>more than 13.5cm/minute (Dark Season)</font>"

/datum/weather/snow/blizzard/omega/New()
	..()
	timeleft = 2 HOURS

//////////////////////// STANDARD ////////////////////////
/datum/weather/standard
	name = "sunny"
	precip_intensity = WEATHER_CALM
	temperature = T20C
	precip_estimate = "none expected"
	light_modifier = 1 // Normal brightness

//////////////////////// CLOUDY ////////////////////////
/datum/weather/cloudy
	name = "cloudy"
	precip_intensity = WEATHER_CALM
	temperature = T20C
	precip_estimate = "none expected"
	light_modifier = 0.8 // 20% light reduction

/datum/weather/cloudy/fog
	name = "fog"
	precip_intensity = WEATHER_HEAVY
	precip_estimate = "none expected"

/datum/weather/cloudy/rain
	name = "rain shower"
	precip_intensity = WEATHER_MODERATE
	precip_rate = list(0,-1)
	temperature = T20C - 2
	precip_estimate = "about 5mm/hour (average)"
	weather_sound = 'sound/effects/weather/rain_light.ogg'
	weather_sound_volume = 40
	precip_reagent = WATER

/datum/weather/cloudy/rain/heavy
	name = "heavy rainfall"
	precip_intensity = WEATHER_HEAVY
	precip_rate = list(1,-2)
	precip_estimate = "<font color='orange'>about 50mm/hour (heavy)</font>"
	weather_sound = 'sound/effects/weather/rain_heavy.ogg'
	weather_sound_volume = 60
	vision_reduction = 1

/datum/weather/cloudy/storm
	name = "severe thunderstorm"
	precip_intensity = WEATHER_SEVERE
	precip_rate = list(3,-2)
	temperature = T20C - 2
	precip_estimate = "<font color='red'>about 100mm/hour (ALERT)</font>"
	var/lightning_chance = 10
	var/list/thunder_sounds = list('sound/effects/weather/thunder1.ogg', 'sound/effects/weather/thunder2.ogg', 'sound/effects/weather/thunder3.ogg')
	weather_sound = 'sound/effects/weather/rain_storm.ogg'
	weather_sound_volume = 80
	vision_reduction = 2
	precip_reagent = WATER

/datum/weather/cloudy/storm/tick()
	..()
	if(prob(lightning_chance))
		lightning()
		var/delay = rand(1,5) SECONDS
		spawn(delay)
			thunder()
	else if(prob(lightning_chance))
		thunder()

/datum/weather/cloudy/storm/proc/thunder()
	var/playerlist = get_weather_affected_players()
	var/chosen_sound = pick(thunder_sounds)
	var/sound/S = sound(chosen_sound, 0, 0, 0, 100)
	var/sound/S_quiet = sound('sound/effects/explosionfar.ogg', 0, 0, 0, 100)
	for(var/mob/living/M in playerlist)
		if(istype(get_area(M),/area/planet/cave))
			M << S_quiet
		else
			M << S

/datum/weather/cloudy/storm/proc/lightning()
#ifdef OPENDREAM_WEATHER_EXISTS
	if(parent.has_opendream_sky()) // It lights up the sky, instead of flashing everyone's screen
		for(var/datum/virtual_z/vz in list(parent.v) + parent.additional_v)
			opendream_lightning(vz.opendream_sky, rand(60, 100) / 100)
		return
#endif
	var/playerlist = get_weather_affected_players()
	for(var/mob/living/ML in playerlist)
		if(!istype(ML))
			continue
		if(istype(get_area(ML),/area/planet/cave))
			continue
		ML.flash_eyes(visual = 1)

/datum/weather/cloudy/storm/dry
	name = "dry thunderstorm"
	precip_intensity = WEATHER_HEAVY
	precip_rate = list(0,0)
	temperature = T20C
	precip_estimate = "none expected"
	lightning_chance = 20
	precip_reagent = null

/datum/weather/cloudy/rain/monsoon
	name = "monsoon"
	precip_estimate = "<font color='red'>about 200mm/hour (ALERT)</font>"
	weather_sound = 'sound/effects/weather/rain_storm.ogg'
	precip_intensity = WEATHER_SEVERE
	vision_reduction = 3
	slowdown = 0.6
	weather_sound_volume = 90

/datum/weather/desert
	name = "desert"
	precip_intensity = WEATHER_CALM
	temperature = T20C + 10
	precip_estimate = "none expected"

/datum/weather/dust_storm
	name = "dust storm"
	precip_intensity = WEATHER_MODERATE
	temperature = T20C + 10
	precip_estimate = "none expected"
	light_modifier = 0.8
	exposed_damage = 1
	weather_sound = 'sound/effects/wind/wind_4_1.ogg'
	weather_sound_volume = 50
	slowdown =  0.9
	vision_reduction = 1

/datum/weather/sand_storm
	name = "sand storm"
	precip_intensity = WEATHER_HEAVY
	temperature = T20C + 10
	precip_estimate = "none expected"
	light_modifier = 0.5
	exposed_damage = 2
	weather_sound = 'sound/effects/wind/wind_5_1.ogg'
	weather_sound_volume = 80
	slowdown = 0.7
	vision_reduction = 3

/datum/weather/heatwave
	name = "heatwave"
	precip_intensity = WEATHER_SEVERE
	temperature = T20C + 30
	precip_estimate = "none expected"
	light_modifier = 1.5

/datum/weather/heatwave/New()
	..()
	if(Holiday == APRIL_FOOLS_DAY)
		weather_sound = 'sound/effects/weather/desert.ogg'
		weather_sound_volume = 80

/datum/weather/lava
	name = "scorched air"
	precip_intensity = WEATHER_CALM
	temperature = T20C + 15
	precip_estimate = "none expected"

/datum/weather/ash
	name = "light ashfall"
	precip_intensity = WEATHER_MODERATE
	temperature = T20C + 30
	precip_estimate = "none expected"
	light_modifier = 0.8
	exposed_damage = 1
	damage_type = BURN
	weather_sound = 'sound/effects/wind/wind_4_1.ogg'
	weather_sound_volume = 50
	vision_reduction = 1

/datum/weather/ash/storm
	name = "ash storm"
	precip_intensity = WEATHER_HEAVY
	temperature = T20C + 60
	precip_estimate = "none expected"
	light_modifier = 0.5
	exposed_damage = 2
	damage_type = BURN
	weather_sound = 'sound/effects/wind/wind_5_1.ogg'
	weather_sound_volume = 80
	vision_reduction = 2


/datum/weather/fallout
	name = "nuclear fallout"
	precip_intensity = WEATHER_MODERATE
	temperature = T20C
	precip_estimate = "none expected"
	light_modifier = 0.8
	exposed_damage = 1
	damage_type = IRRADIATE
	weather_sound = 'sound/effects/wind/wind_4_1.ogg'
	weather_sound_volume = 50

/datum/weather/fallout/storm
	name = "heavy nuclear fallout"
	precip_intensity = WEATHER_HEAVY
	light_modifier = 0.5
	exposed_damage = 2
	weather_sound = 'sound/effects/wind/wind_5_1.ogg'
	weather_sound_volume = 80
	vision_reduction = 1

/datum/weather/cloudy/rain/toxic
	name = "toxic rain"
	precip_intensity = WEATHER_SEVERE
	exposed_damage = 1
	damage_type = TOX
	precip_reagent = null

/datum/weather/cloudy/rain/heavy/toxic
	name = "toxic downpour"
	precip_intensity = WEATHER_EXTREME
	exposed_damage = 2
	damage_type = TOX
	vision_reduction = 1
	precip_reagent = null

/datum/weather/cloudy/rain/acid
	name = "acid rain"
	precip_intensity = WEATHER_MODERATE
	exposed_damage = 1
	damage_type = BURN
	precip_reagent = PACID

/datum/weather/cloudy/rain/heavy/acid
	name = "acid downpour"
	precip_intensity = WEATHER_HEAVY
	exposed_damage = 2
	damage_type = BURN
	vision_reduction = 1
	precip_reagent = PACID

/mob/living/proc/update_weather_sounds(var/clear = FALSE)
	if(clear)
		src << sound(null, repeat = 0, wait = 0, channel = CHANNEL_WEATHER, volume = 0)
		return
	var/datum/climate/C = SSweather.get_climate_from_turf(get_turf(src))
	if(!C?.current_weather)
		return
	var/datum/weather/W = C.current_weather
	if(!W.weather_sound)
		return
	src << sound(W.weather_sound, repeat = 1, wait = 0, channel = CHANNEL_WEATHER, volume = W.weather_sound_volume)
