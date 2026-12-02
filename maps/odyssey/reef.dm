/* The Orbital Reef: the NTEV Odyssey's home port, a station grown into an asteroid.

The Odyssey starts the round docked to the Reef's atrium. The Cargo Freighter (the supply shuttle), the Hospital Ship
and the Research Vessel are loaded from their own DMMs by the shuttle loader and start docked at their Reef berths.
The Reef also has berths for the trade shuttle, the crew transfer shuttle and visiting shuttles.
Its engineering wing runs the station on its own: gas miners feed the air supply and a solar array charges the SMES.

The Vox trade shuttle starts docked at its space dock (odyssey/vox_parking.dmm) and the Vox casino sits in its own
space vLevel (odyssey/vox_casino.dmm). The title screen lobby is a hidden vLevel of its own (odyssey/lobby.dmm).

The freighter's other end is the NT Supply Warehouse (odyssey/warehouse.dmm), another hidden vLevel, sealed off so only
the freighter reaches it. Approved cargo orders are delivered to its dispatch floor for the crew to fly out and collect.
*/

//////////////////////////////
// Areas
//////////////////////////////

/area/orbital_reef
	name = "\improper Orbital Reef"
	icon_state = "hallC"

/area/orbital_reef/atrium
	name = "\improper Reef Atrium"
	icon_state = "hallC"

/area/orbital_reef/gangway
	name = "\improper Odyssey Gangway"
	icon_state = "hallP"

/area/orbital_reef/lounge
	name = "\improper Reef Transfer Lounge"
	icon_state = "entry"

/area/orbital_reef/promenade
	name = "\improper Reef Promenade"
	icon_state = "hallF"

/area/orbital_reef/market
	name = "\improper Reef Market"
	icon_state = "bar"

/area/orbital_reef/north_pier
	name = "\improper Reef North Pier"
	icon_state = "hallP"

/area/orbital_reef/garden
	name = "\improper Reef Garden"
	icon_state = "hydro"

/area/orbital_reef/docks
	name = "\improper Reef Docking Arm"
	icon_state = "hallS"

/area/orbital_reef/south_wing
	name = "\improper Reef South Wing"
	icon_state = "hallA"

/area/orbital_reef/west_hall
	name = "\improper Reef West Hall"
	icon_state = "hallP"

/area/orbital_reef/maintenance
	name = "\improper Reef Maintenance"
	icon_state = "maintcentral"

/area/orbital_reef/engineering
	name = "\improper Reef Engineering"
	icon_state = "engine"

/area/orbital_reef/atmospherics
	name = "\improper Reef Atmospherics"
	icon_state = "atmos"

/area/orbital_reef/solars
	name = "\improper Reef Solar Array"
	icon_state = "yellow"
	requires_power = 0

/area/orbital_reef/solar_control
	name = "\improper Reef Solar Control"
	icon_state = "SolarcontrolP"

/area/orbital_reef/bar
	name = "\improper Rainak's Bar n Grill"
	icon_state = "bar"

/area/orbital_reef/administration
	name = "\improper Reef Administration"
	icon_state = "conference"

/area/orbital_reef/server
	name = "\improper Reef Server Room"
	icon_state = "server"

/area/orbital_reef/old_store
	name = "\improper Abandoned Reef Store"
	icon_state = "storage"

/area/orbital_reef/disposal
	name = "\improper Reef Disposals"
	icon_state = "disposal"

/area/orbital_reef/canteen
	name = "\improper Reef Canteen"
	icon_state = "cafeteria"

/area/orbital_reef/freighter_berth
	name = "\improper Reef Freighter Berth"
	icon_state = "cargo_bay"

/area/orbital_reef/brig
	name = "\improper Reef Brig"
	icon_state = "brig"

// Cargo Freighter (the supply shuttle). The hold is /area/shuttle/supply itself.
/area/shuttle/supply/no_trade/office
	name = "\improper Freighter Office"
	icon_state = "cargo_office"

/area/shuttle/supply/no_trade/processing
	name = "\improper Freighter Ore Processing"
	icon_state = "mining_production"

// The NT Supply Warehouse (odyssey/warehouse.dmm), the Cargo Freighter's other end of the run. Only the freighter goes there,
// so nothing may teleport or portal in or out.
/area/supply_warehouse
	name = "\improper NT Supply Warehouse"
	icon_state = "cargo_bay"
	requires_power = 0
	dynamic_lighting = 0
	shuttle_can_crush = FALSE
	jammed = SUPER_JAMMED
	flags = NO_PERSISTENCE|NO_TELEPORT|NO_PORTALS

// Where the freighter docks
/area/supply_warehouse/hangar
	name = "\improper NT Supply Warehouse Hangar"
	icon_state = "storage"

// Where approved orders are delivered, the freighter's order_area
/area/supply_warehouse/dispatch
	name = "\improper NT Supply Warehouse Dispatch"
	icon_state = "cargo_delivery"

/area/supply_warehouse/office
	name = "\improper NT Supply Warehouse Office"
	icon_state = "cargo_office"

/area/shuttle/hospital
	name = "\improper Hospital Ship"
	icon_state = "medbay"

/area/shuttle/hospital/bridge
	name = "\improper Hospital Ship Bridge"
	icon_state = "bridge"

/area/shuttle/hospital/virology
	name = "\improper Hospital Ship Virology"
	icon_state = "virology"

/area/shuttle/hospital/isolation
	name = "\improper Hospital Ship Isolation Ward"
	icon_state = "patients"

/area/shuttle/research_vessel
	name = "\improper Research Vessel"
	icon_state = "toxlab"

/area/shuttle/research_vessel/bridge
	name = "\improper Research Vessel Bridge"
	icon_state = "bridge"

/area/shuttle/research_vessel/xenoarch
	name = "\improper Research Vessel Anomaly Lab"
	icon_state = "anolab"

//////////////////////////////
// Docking ports
//////////////////////////////

// The Odyssey's berth. A subtype of the outpost dock, so the Odyssey's home-port code finds it.
/obj/docking_port/destination/odyssey/outpost/reef
	areaname = "Orbital Reef"

/obj/docking_port/destination/supply/station/reef
	areaname = "Orbital Reef freighter berth"

// The freighter's berth at the warehouse, which stands in for Central Command's loading bay
/obj/docking_port/destination/supply/warehouse
	areaname = "NT supply warehouse"
	base_turf_type = /turf/unsimulated/floor
	base_turf_icon_state = "plating"
	base_turf_override = TRUE
	refill_area = /area/supply_warehouse/hangar

/obj/docking_port/destination/reef
	areaname = "Orbital Reef"

/obj/docking_port/destination/reef/hospital
	areaname = "Orbital Reef medical berth"

/obj/docking_port/destination/reef/research
	areaname = "Orbital Reef research berth"

// Free berths for visiting shuttles
/obj/docking_port/destination/reef/berth_a
	areaname = "Orbital Reef berth A"

/obj/docking_port/destination/reef/berth_b
	areaname = "Orbital Reef berth B"

// The trade shuttle's Reef berth
/obj/docking_port/destination/trade/station/reef
	areaname = "Orbital Reef trade berth"

// The Odyssey's trade shuttle can also fly to the Vox casino
/datum/shuttle/trade/initialize()
	. = ..()
	add_dock(/obj/docking_port/destination/trade/extra)

//////////////////////////////
// Shuttles
//////////////////////////////

// Room in the Odyssey's parking vLevel for the Hospital Ship, the longest Reef shuttle, to dock at its port airlock
/datum/shuttle/odyssey
	docking_clearance = 8

// The freighter's bow port, which mates with the Odyssey's cargo bay. The whitelist lives here rather than in freighter.dmm
// because the runtime map loader strips the closing parenthesis of list() vars.
/obj/docking_port/shuttle/dynamic/freighter_bow
	name = "freighter bow docking port"
	shuttle_whitelist = list(/datum/shuttle/odyssey)

/datum/map_element/shuttle/freighter
	name = "Cargo Freighter"
	file_path = "maps/odyssey/shuttles/freighter.dmm"
	shuttle_datum_path = /datum/shuttle/supply
	start_port_type = /obj/docking_port/destination/supply/station/reef

// The freighter flies out to the Odyssey and docks against its cargo bay, wherever the Odyssey is parked in open space.
// While the Odyssey sits at the Reef, the freighter uses its Reef berth across the atrium instead.
// Its other end is the NT Supply Warehouse, which stands in for Central Command: approved orders are delivered to the
// warehouse's dispatch floor, and crew ride out to load them, so the freighter carries passengers.
/datum/map_element/shuttle/freighter/finalize()
	..()
	var/datum/shuttle/supply/S = shuttle
	if(!istype(S))
		return
	S.name = "Cargo Freighter"
	S.can_rotate = FALSE
	S.dockability = SHUTTLE_DOCKING_HIDDEN
	var/obj/docking_port/destination/supply/warehouse/W = locate() in all_docking_ports
	if(!W)
		warning("[type]: no NT supply warehouse on the map, so [S.name] uses its parking vLevel as Central Command")
	var/obj/docking_port/destination/centcom = W || parking_port
	if(S.dock_centcom && S.dock_centcom != centcom && S.dock_centcom != parking_port)
		S.remove_dock(S.dock_centcom)
	S.dock_centcom = S.add_dock(centcom)
	S.dock_station = start_port
	S.order_area = W ? locate(/area/supply_warehouse/dispatch) : null
	S.carries_passengers = TRUE
	S.serves_ship = odyssey_shuttle
	S.ship_home_port = odyssey_shuttle?.outpost_dock
	SSsupply_shuttle.at_station = (S.current_port == S.dock_station)

// The NT Supply Warehouse, a hidden vLevel walled off from everything else. Only the Cargo Freighter can reach it.
/datum/map_element/fixedvault/warehouse
	name = "NT supply warehouse"
	file_path = "maps/odyssey/warehouse.dmm"
	vz_type = VZ_PROTECTED

var/global/datum/shuttle/hospital/hospital_shuttle = new(starting_area = /area/shuttle/hospital)

/datum/shuttle/hospital
	name = "Hospital Ship"
	can_link_to_computer = LINK_FORBIDDEN
	dockability = SHUTTLE_DOCKING_VISIBLE
	cooldown = 30 SECONDS
	pre_flight_delay = 10 SECONDS
	transit_delay = 20 SECONDS
	stable = 0

/datum/shuttle/hospital/initialize()
	. = ..()
	add_dock(/obj/docking_port/destination/reef/hospital)
	add_dock(/obj/docking_port/destination/reef/berth_a)
	add_dock(/obj/docking_port/destination/reef/berth_b)

/datum/map_element/shuttle/hospital
	name = "Hospital Ship"
	file_path = "maps/odyssey/shuttles/hospital.dmm"
	shuttle_datum_path = /datum/shuttle/hospital
	start_port_type = /obj/docking_port/destination/reef/hospital

/obj/machinery/computer/shuttle_control/hospital
	name = "Hospital Ship control console"
	icon_state = "medcomp"
	light_color = LIGHT_COLOR_CYAN

/obj/machinery/computer/shuttle_control/hospital/New()
	link_to(hospital_shuttle)
	. = ..()

var/global/datum/shuttle/research_vessel/research_vessel_shuttle = new(starting_area = /area/shuttle/research_vessel)

/datum/shuttle/research_vessel
	name = "Research Vessel"
	can_link_to_computer = LINK_FORBIDDEN
	dockability = SHUTTLE_DOCKING_VISIBLE
	cooldown = 30 SECONDS
	pre_flight_delay = 10 SECONDS
	transit_delay = 20 SECONDS
	stable = 0

/datum/shuttle/research_vessel/initialize()
	. = ..()
	add_dock(/obj/docking_port/destination/reef/research)
	add_dock(/obj/docking_port/destination/reef/berth_a)
	add_dock(/obj/docking_port/destination/reef/berth_b)

/datum/map_element/shuttle/research_vessel
	name = "Research Vessel"
	file_path = "maps/odyssey/shuttles/research.dmm"
	shuttle_datum_path = /datum/shuttle/research_vessel
	start_port_type = /obj/docking_port/destination/reef/research

/obj/machinery/computer/shuttle_control/research_vessel
	name = "Research Vessel control console"
	icon_state = "rdcomp"
	light_color = LIGHT_COLOR_PINK

/obj/machinery/computer/shuttle_control/research_vessel/New()
	link_to(research_vessel_shuttle)
	. = ..()
