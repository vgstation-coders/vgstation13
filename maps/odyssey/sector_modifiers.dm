//////////////////////////////////////////////
//  Odyssey sector modifiers                //
//  One rolls per round; the vars they use  //
//  are in code/datums/sector_modifier.dm   //
//////////////////////////////////////////////

/datum/sector_modifier/nebula
	name = "Nebula"
	desc = "The sector is a nebula. Scans take longer, but find more contacts."
	scan_time_multiplier = 1.5
	encounter_chance_bonus = 15

/datum/sector_modifier/asteroid_belt
	name = "Asteroid Belt"
	desc = "The sector is an asteroid belt. Expect more debris in hyperspace, and richer ore."
	event_weights = list(
		/datum/event/micro_meteors = 3,
	)
	planet_weights = list(
		/datum/planet_type/desert = 2,
		/datum/planet_type/lava = 2,
	)
	ore_chance_multiplier = 1.5

/datum/sector_modifier/raider_territory
	name = "Raider Territory"
	desc = "Vox raiders are active in this sector."
	ruleset_weights = list(
		/datum/role/vox_raider = 3,
	)
	scenario_weights = list(
		/datum/encounter_scenario/distress_call/vox_raiders = 3, //Raiders posing as a wreck's survivors
	)
	planet_weights = list(
		/datum/planet_type/urban = 2,
	)

/datum/sector_modifier/quarantine_zone
	name = "Quarantine Zone"
	desc = "Disease is common in this sector. Screen crew returning from planets."
	event_weights = list(
		/datum/event/viral_infection = 2,
		/datum/event/viral_outbreak = 2,
	)
	planet_weights = list(
		/datum/planet_type/jungle = 2,
		/datum/planet_type/xeno = 2,
	)

/datum/sector_modifier/solar_storm_season
	name = "Solar Storm Season"
	desc = "The local star is active. Expect solar flares and radiation storms; solar panels produce more."
	event_weights = list(
		/datum/event/solar_flare = 3,
		/datum/event/grid_check = 1.5, //Announced as a solar microflare on the Odyssey
		/datum/event/radiation_storm = 1.5,
	)
	solar_output_multiplier = 1.5

/datum/sector_modifier/calm_sector
	name = "Calm Sector"
	desc = "Nothing of note in this sector. Expect fewer incidents."
	event_delay_multiplier = 1.5
	planet_weights = list(
		/datum/planet_type/beach = 2,
		/datum/planet_type/grass = 2,
	)
