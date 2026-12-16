//**************************************************************
// Sector Modifiers
// --------------
// Maps that set has_sector_modifier roll one modifier per round,
// covering the whole sector. A modifier mostly reweights things that
// already roll at random: events, planet types and dynamic rulesets.
//
// To add one, subtype /datum/sector_modifier and set the vars below.
// Anything left at its default changes nothing.
//**************************************************************

var/datum/sector_modifier/sector_modifier = null //This round's modifier. Null on maps without them.

/datum/sector_modifier
	var/name = "Sector"
	var/desc = "" //Shown in the roundstart status summary. Keep it to a sentence or two.
	var/roll_weight = 1 //Odds of being rolled against the other modifiers. 0 means admins can force it, but it never rolls.

	var/list/event_weights = list() //Random event type (subtypes included) = multiplier on its weight in the draw
	var/event_delay_multiplier = 1 //Multiplier on the time between random events
	var/list/planet_weights = list() //Planet type (subtypes included) = multiplier on its odds when a planet is generated
	var/list/ruleset_weights = list() //Dynamic ruleset type or role type (subtypes included) = multiplier on the ruleset's weight
	var/list/scenario_weights = list() //Encounter scenario type (subtypes included) = multiplier on its odds when a scanner encounter gets one

	var/scan_time_multiplier = 1 //Multiplier on how long deep space scans take
	var/encounter_chance_bonus = 0 //Added to the percent chance that a scan finds an encounter instead of a planet
	var/ore_chance_multiplier = 1 //Multiplier on the chance that a random mineral turf holds ore
	var/solar_output_multiplier = 1 //Multiplier on solar panel output

/datum/sector_modifier/proc/event_weight(var/datum/event/E)
	. = 1
	for(var/event_type in event_weights)
		if(istype(E, event_type))
			. *= event_weights[event_type]

/datum/sector_modifier/proc/planet_weight(var/planet_type)
	. = 1
	for(var/weighted_type in planet_weights)
		if(ispath(planet_type, weighted_type))
			. *= planet_weights[weighted_type]

/datum/sector_modifier/proc/ruleset_weight(var/datum/dynamic_ruleset/DR)
	. = 1
	for(var/weighted_type in ruleset_weights)
		if(istype(DR, weighted_type) || ispath(DR.role_category, weighted_type))
			. *= ruleset_weights[weighted_type]

/datum/sector_modifier/proc/scenario_weight(var/datum/encounter_scenario/S)
	. = 1
	for(var/weighted_type in scenario_weights)
		if(istype(S, weighted_type))
			. *= scenario_weights[weighted_type]

//The section the modifier adds to the roundstart status summary (see /datum/gamemode/dynamic/send_intercept())
/datum/sector_modifier/proc/get_report_text()
	return "<center><b>Sector Conditions: [name]</b></center><BR>[desc]"

/proc/roll_sector_modifier()
	var/list/pool = list()
	for(var/modifier_type in subtypesof(/datum/sector_modifier))
		var/datum/sector_modifier/SM = modifier_type
		if(initial(SM.roll_weight) > 0)
			pool[modifier_type] = initial(SM.roll_weight)
	if(!pool.len)
		return null
	var/picked_type = pickweight(pool)
	return new picked_type

/proc/set_sector_modifier(var/datum/sector_modifier/new_modifier)
	sector_modifier = new_modifier
	log_game("Sector modifier set to [new_modifier ? new_modifier.name : "none"].")
	//Scanners cache the energy their next scan needs
	for(var/obj/machinery/planet_scanner/S in world)
		S.calculate_required_energy()

/datum/admins/proc/sector_modifier_panel()
	set category = "Admin"
	set name = "Sector Modifier"
	set desc = "Shows or changes this round's sector modifier"

	if(!check_rights(R_ADMIN))
		return

	var/list/choices = list()
	for(var/modifier_type in subtypesof(/datum/sector_modifier))
		var/datum/sector_modifier/SM = modifier_type
		choices[initial(SM.name)] = modifier_type
	if(!choices.len)
		to_chat(usr, "<span class='notice'>This map has no sector modifiers.</span>")
		return
	choices["None"] = null

	var/current = sector_modifier ? sector_modifier.name : "None"
	var/choice = input(usr, "This round's sector modifier is [current]. Pick another to replace it.", "Sector Modifier", current) as null|anything in choices
	if(!choice || choice == current)
		return
	var/modifier_type = choices[choice]
	set_sector_modifier(modifier_type ? new modifier_type : null)
	log_admin("[key_name(usr)] set the sector modifier to [choice].")
	message_admins("[key_name_admin(usr)] set the sector modifier to [choice].")
