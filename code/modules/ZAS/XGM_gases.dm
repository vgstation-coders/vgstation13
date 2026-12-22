/datum/gas
	var/id = ""
	var/name = "Unnamed Gas"
	var/short_name // HTML-formatted short name.
	var/specific_heat = 20	// J/(mol*K)
	var/molar_mass = 0.032	// kg/mol

	var/list/tile_overlay = null //Variants of /obj/effect/overlay/gas_overlay to draw over tiles containing this gas if it is visible. Each tile picks one.
	var/overlay_limit = null //If the molar_density of this gas in a zone is strictly greater than this number, it is visible.

	var/flags = 0
	/// Its colour on gauges and displays, such as a gas injector's fuel lines
	var/color = "#ffffff"

/obj/effect/overlay/gas_overlay
	name = "gas"
	plane =	GAS_PLANE
	layer = FLY_LAYER
	icon = 'icons/effects/tile_effects.dmi'
	mouse_opacity = 0

/datum/gas/proc/is_human_safe(moles, datum/gas_mixture/mixture)
	return TRUE

/datum/gas/oxygen
	id = GAS_OXYGEN
	name = "Oxygen"
	short_name = "O<sub>2</sub>"
	specific_heat = 20	// J/(mol*K)
	molar_mass = 0.032	// kg/mol
	color = "#2688ee"

	flags = XGM_GAS_NOTEWORTHY

/datum/gas/oxygen/is_human_safe(moles, datum/gas_mixture/mixture)
	return abs(moles/mixture.total_moles() - O2STANDARD) < 0.02

/datum/gas/nitrogen
	id = GAS_NITROGEN
	name = "Nitrogen"
	short_name = "N<sub>2</sub>"
	specific_heat = 20	// J/(mol*K)
	molar_mass = 0.028	// kg/mol

	flags = XGM_GAS_NOTEWORTHY

/datum/gas/nitrogen/is_human_safe(moles, datum/gas_mixture/mixture)
	return abs(moles/mixture.total_moles() - N2STANDARD) < 0.2

/datum/gas/carbon_dioxide
	id = GAS_CARBON
	name = "Carbon Dioxide"
	short_name = "CO<sub>2</sub>"
	specific_heat = 30	// J/(mol*K)
	molar_mass = 0.044	// kg/mol

	flags = XGM_GAS_NOTEWORTHY | XGM_GAS_LOGGED

/datum/gas/carbon_dioxide/is_human_safe(moles, datum/gas_mixture/mixture)
	return moles/mixture.total_moles() < 0.01

/datum/gas/plasma
	id = GAS_PLASMA
	name = "Plasma"
	short_name = "Plasma"

	//Note that this has a significant impact on TTV yield.
	//Because it is so high, any leftover plasma soaks up a lot of heat and drops the yield pressure.
	specific_heat = 200	// J/(mol*K)

	//Hypothetical group 14 (same as carbon), period 8 element.
	//Using multiplicity rule, it's atomic number is 162
	//and following a N/Z ratio of 1.5, the molar mass of a monatomic gas is:
	molar_mass = 0.405	// kg/mol
	color = "#aa34c8"

	tile_overlay = newlist(
			/obj/effect/overlay/gas_overlay/plasma,
			/obj/effect/overlay/gas_overlay/plasma/two,
			/obj/effect/overlay/gas_overlay/plasma/three
		)
	overlay_limit = MOLES_PLASMA_VISIBLE / CELL_VOLUME
	flags = XGM_GAS_NOTEWORTHY | XGM_GAS_LOGGED

/datum/gas/plasma/is_human_safe(moles, datum/gas_mixture/mixture)
	return moles/mixture.total_moles() < 0.01

/obj/effect/overlay/gas_overlay/plasma
	name = "plasma"
	icon_state = "plasma"

/obj/effect/overlay/gas_overlay/plasma/two
	icon_state = "plasma2"

/obj/effect/overlay/gas_overlay/plasma/three
	icon_state = "plasma3"

/datum/gas/sleeping_agent
	id = GAS_SLEEPING
	name = "Sleeping Agent"
	short_name = "N<sub>2</sub>O"
	specific_heat = 40	// J/(mol*K)
	molar_mass = 0.044	// kg/mol. N₂O

	tile_overlay = newlist(
			/obj/effect/overlay/gas_overlay/sleeping_agent,
			/obj/effect/overlay/gas_overlay/sleeping_agent/two,
			/obj/effect/overlay/gas_overlay/sleeping_agent/three
		)
	overlay_limit = 1 / CELL_VOLUME
	flags = XGM_GAS_NOTEWORTHY | XGM_GAS_LOGGED

/datum/gas/sleeping_agent/is_human_safe(moles, datum/gas_mixture/mixture)
	return moles/mixture.total_moles() < 0.01

/obj/effect/overlay/gas_overlay/sleeping_agent
	name = "sleeping agent"
	icon_state = "sleeping_agent"

/obj/effect/overlay/gas_overlay/sleeping_agent/two
	icon_state = "sleeping_agent2"

/obj/effect/overlay/gas_overlay/sleeping_agent/three
	icon_state = "sleeping_agent3"

/datum/gas/volatile_fuel
	id = GAS_VOLATILE
	name = "Volatile Fuel"
	short_name = "Fuel<sub>V</sub>"

	specific_heat = 30
	molar_mass = 0.163 // @MoMMI#9954 roll 32 405

	flags = XGM_GAS_LOGGED

/datum/gas/volatile_fuel/is_human_safe(moles, datum/gas_mixture/mixture)
	return moles/mixture.total_moles() < 0.01

/datum/gas/oxygen_agent_b
	id = GAS_OXAGENT
	name = "Oxygen Agent B"
	short_name = "Oxy Agent<sub>B</sub>"

	specific_heat = 300
	molar_mass = 0.300

	flags = XGM_GAS_LOGGED

/datum/gas/oxygen_agent_b/is_human_safe(moles, datum/gas_mixture/mixture)
	return moles/mixture.total_moles() < 0.01

/datum/gas/cryotheum
	id = GAS_CRYOTHEUM
	name = "Cryotheum"
	short_name = "O<sub>2</sub>β"
	specific_heat = 10

	molar_mass = 0.032

	tile_overlay = newlist(
			/obj/effect/overlay/gas_overlay/cryotheum,
			/obj/effect/overlay/gas_overlay/cryotheum/two,
			/obj/effect/overlay/gas_overlay/cryotheum/three,
			/obj/effect/overlay/gas_overlay/cryotheum/four,
			/obj/effect/overlay/gas_overlay/cryotheum/five,
			/obj/effect/overlay/gas_overlay/cryotheum/six
		)
	overlay_limit = MOLES_CRYOTHEUM_VISIBLE / CELL_VOLUME
	flags = XGM_GAS_NOTEWORTHY | XGM_GAS_LOGGED

/datum/gas/cryotheum/is_human_safe(moles, datum/gas_mixture/mixture)
	return moles/mixture.total_moles() < 0.01

/obj/effect/overlay/gas_overlay/cryotheum
	name = "cryotheum"
	icon_state = "cryotheum"

/obj/effect/overlay/gas_overlay/cryotheum/two
	icon_state = "cryotheum2"

/obj/effect/overlay/gas_overlay/cryotheum/three
	icon_state = "cryotheum3"

/obj/effect/overlay/gas_overlay/cryotheum/four
	icon_state = "cryotheum4"

/obj/effect/overlay/gas_overlay/cryotheum/five
	icon_state = "cryotheum5"

/obj/effect/overlay/gas_overlay/cryotheum/six
	icon_state = "cryotheum6"

/datum/gas/radon
	id = GAS_RADON
	name = "Radon"
	short_name = "Rn"
	specific_heat = 20

	molar_mass = 0.222 //i think i did this right

	flags = XGM_GAS_NOTEWORTHY | XGM_GAS_LOGGED

/datum/gas/radon/is_human_safe(moles, datum/gas_mixture/mixture)
	return moles/mixture.total_moles() < 0.01





