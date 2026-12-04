// Planet resident themes: who you become when you settle on each kind of procgen planet.
// One theme per /datum/planet_type. The controller picks the theme matching the shared home planet.

/datum/planet_resident_theme
	/// Planet type this theme is used on
	var/planet_type
	/// What the resident is called in logs, the spawn alert and the intro
	var/role_name = "Planet Resident"
	/// Species name passed to set_species()
	var/species = "Human"
	/// Outfit equipped on spawn
	var/outfit_type
	/// Camp map element placed the first time someone settles on the planet
	var/camp_type
	/// Name given to the camp's areas once it's placed
	var/camp_name = "settlement"
	/// Every language the resident knows. Replaces the species defaults.
	var/list/languages = list(LANGUAGE_HUMAN)
	/// Language used by plain "say"
	var/default_language = LANGUAGE_HUMAN
	/// Flavour text shown on spawn
	var/intro = ""

/datum/planet_resident_theme/proc/make_name(var/mob/living/carbon/human/H)
	return H.species.makeName(H.gender, H)

/datum/planet_resident_theme/proc/apply_languages(var/mob/living/carbon/human/H)
	for(var/datum/language/L in H.languages.Copy())
		H.remove_language(L.name)
	for(var/language_name in languages)
		H.add_language(language_name)
	H.default_language = all_languages[default_language]

/datum/planet_resident_theme/proc/knows_common()
	return (LANGUAGE_GALACTIC_COMMON in languages)

// ----- Unknown (xeno) planet: Grey surveyors

/datum/planet_resident_theme/grey
	planet_type = /datum/planet_type/xeno
	role_name = "Grey Surveyor"
	species = "Grey"
	outfit_type = /datum/outfit/special/planet_resident/grey
	camp_type = /datum/map_element/resident_camp/grey
	camp_name = "Grey Survey Outpost"
	languages = list(LANGUAGE_GREY)
	default_language = LANGUAGE_GREY
	intro = "Your survey team was left behind on this world when the mothership moved on. The outpost is all you have left of home, and the water here burns your skin as badly as anywhere else."

// ----- Jungle planet: tribals

/datum/planet_resident_theme/tribal
	planet_type = /datum/planet_type/jungle
	role_name = "Jungle Tribal"
	outfit_type = /datum/outfit/special/planet_resident/tribal
	camp_type = /datum/map_element/resident_camp/jungle
	camp_name = "Tribal Village"
	intro = "Your tribe has lived under this canopy for as long as anyone can remember. Sky-canoes come down from the stars more often lately, carrying strangers who do not speak the old tongue."

/datum/planet_resident_theme/tribal/make_name(var/mob/living/carbon/human/H)
	return caveman_name()

// ----- Grass planet: tribal hunters

/datum/planet_resident_theme/tribal/hunter
	planet_type = /datum/planet_type/grass
	role_name = "Tribal Hunter"
	outfit_type = /datum/outfit/special/planet_resident/tribal/hunter
	camp_type = /datum/map_element/resident_camp/grass
	camp_name = "Hunter's Longhouse"
	intro = "Your clan follows the herds across these plains and returns to the longhouse when the hunt is done. Strangers from the sky have started walking your hunting grounds."

// ----- Beach planet: islanders

/datum/planet_resident_theme/islander
	planet_type = /datum/planet_type/beach
	role_name = "Islander"
	outfit_type = /datum/outfit/special/planet_resident/islander
	camp_type = /datum/map_element/resident_camp/beach
	camp_name = "Castaway Hut"
	intro = "Your people washed up on these shores generations ago, and the old wreck on the beach is all that's left of the ship that brought them. You fish, you swim, and you watch the sky for anyone who might come looking."

/datum/planet_resident_theme/islander/make_name(var/mob/living/carbon/human/H)
	var/static/list/islander_names = list("Kai", "Koa", "Makoa", "Keoni", "Nalu", "Kaimana", "Ikaika", "Akoni", "Kele", "Manu",
		"Lani", "Leilani", "Malia", "Mahina", "Noelani", "Kaila", "Iolana", "Pua", "Alana", "Hoku")
	var/static/list/islander_epithets = list("of the Reef", "Wave-Rider", "Shell-Diver", "Tide-Caller", "Crab-Catcher",
		"Driftwood", "Net-Mender", "Salt-Eye", "Coral-Foot", "Storm-Watcher")
	var/name = pick(islander_names)
	if(prob(50))
		name += " [pick(islander_epithets)]"
	return name

// ----- Desert planet: nomads

/datum/planet_resident_theme/nomad
	planet_type = /datum/planet_type/desert
	role_name = "Desert Nomad"
	outfit_type = /datum/outfit/special/planet_resident/nomad
	camp_type = /datum/map_element/resident_camp/desert
	camp_name = "Nomad Camp"
	languages = list(LANGUAGE_HUMAN, LANGUAGE_GALACTIC_COMMON)
	default_language = LANGUAGE_GALACTIC_COMMON
	intro = "Your caravan crosses the dunes from well to well, trading with anyone who still lives out here. Keep to the shade when the sandstorms roll in."

/datum/planet_resident_theme/nomad/make_name(var/mob/living/carbon/human/H)
	var/static/list/nomad_names = list("Sef", "Ashan", "Kesh", "Dorran", "Vashti", "Teyla", "Sarnai", "Orrin", "Jarek", "Nessa",
		"Zuri", "Kaden", "Mirel", "Tavi", "Rhosyn", "Ezra", "Ilsa", "Bram", "Corin", "Yeva")
	var/static/list/nomad_epithets = list("the Wanderer", "Dune-Walker", "Sand-Strider", "of the Long Road", "Water-Finder",
		"Sun-Scorched", "Wind-Reader", "Star-Guided", "of the Dry Wells", "Dust-Born")
	return "[pick(nomad_names)] [pick(nomad_epithets)]"

// ----- Lava planet: stranded space miners

/datum/planet_resident_theme/miner
	planet_type = /datum/planet_type/lava
	role_name = "Stranded Miner"
	outfit_type = /datum/outfit/special/planet_resident/miner
	camp_type = /datum/map_element/resident_camp/lava
	camp_name = "Mining Camp"
	languages = list(LANGUAGE_HUMAN, LANGUAGE_GALACTIC_COMMON)
	default_language = LANGUAGE_GALACTIC_COMMON
	intro = "Your mining outfit set up shop on this rock and the company stopped answering calls a long time ago. The ore is still good, the ash storms still burn, and the camp still keeps the worst of it out."

// ----- Frozen planet: trappers

/datum/planet_resident_theme/trapper
	planet_type = /datum/planet_type/snow
	role_name = "Trapper"
	outfit_type = /datum/outfit/special/planet_resident/trapper
	camp_type = /datum/map_element/resident_camp/snow
	camp_name = "Trapper's Cabin"
	languages = list(LANGUAGE_HUMAN, LANGUAGE_GALACTIC_COMMON)
	default_language = LANGUAGE_GALACTIC_COMMON
	intro = "You came out here for furs and solitude, and found plenty of both. Keep the fire going; the cold out there kills faster than the wolves do."

/datum/planet_resident_theme/trapper/make_name(var/mob/living/carbon/human/H)
	var/static/list/trapper_nicknames = list("Bearclaw", "Frostbeard", "Old Pine", "Grizzly", "Whittler", "Two-Traps",
		"Snowshoe", "Pelt", "Hatchet", "Moose", "Wolfbane", "Icicle", "Tinder", "Blackice", "Muskrat")
	var/first = capitalize(pick(H.gender == FEMALE ? first_names_female : first_names_male))
	var/last = capitalize(pick(last_names))
	if(prob(50))
		return "[first] \"[pick(trapper_nicknames)]\" [last]"
	return "[first] [last]"

// ----- Wasteland planet: wastelanders

/datum/planet_resident_theme/wastelander
	planet_type = /datum/planet_type/urban
	role_name = "Wastelander"
	outfit_type = /datum/outfit/special/planet_resident/wastelander
	camp_type = /datum/map_element/resident_camp/urban
	camp_name = "Scavenger Shack"
	languages = list(LANGUAGE_HUMAN, LANGUAGE_GALACTIC_COMMON)
	default_language = LANGUAGE_GALACTIC_COMMON
	intro = "Whatever war ended this world ended it long before you were born. You pick through the ruins for anything that still works, and you take your pills when the fallout comes down."

/datum/planet_resident_theme/wastelander/make_name(var/mob/living/carbon/human/H)
	var/static/list/wastelander_nicknames = list("Rust", "Scrap", "Rivet", "Patch", "Dusty", "Static", "Ashes", "Sixgun",
		"Tinman", "Gutter", "Bolt", "Cinder", "Geiger", "Mutt", "Chrome", "Grit", "Ratchet", "Sparks", "Junk", "Crowbar",
		"Glow", "Tetanus", "Brass", "Socket")
	var/nickname = pick(wastelander_nicknames)
	if(prob(50))
		return nickname
	return "[nickname] [capitalize(pick(last_names))]"

// ----- Shared name helpers

/proc/caveman_name()
	var/static/list/caveman_names = list("Grug", "Ugg", "Thak", "Krog", "Zog", "Brak", "Rok", "Durg", "Gorm", "Oog",
		"Mok", "Tor", "Brug", "Hrak", "Vor", "Ooka", "Ayla", "Rana", "Kiri", "Tala", "Shana", "Nuka", "Yara", "Mira",
		"Eka", "Lua", "Zeka", "Uma", "Ina", "Kala")
	var/static/list/caveman_epithets = list("Long-Spear", "Bear-Killer", "Fire-Keeper", "Stone-Fist", "Swift-Foot",
		"Many-Scars", "Wolf-Friend", "Sky-Watcher", "Root-Finder", "Loud-Voice", "Big-Club", "Snake-Eater", "Sharp-Eye",
		"Night-Walker", "Rock-Biter")
	var/name = pick(caveman_names)
	if(prob(60))
		name += " [pick(caveman_epithets)]"
	return name
