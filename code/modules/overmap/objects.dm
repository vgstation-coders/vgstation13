/**
 * # Overmap object
 *
 * Anything with a position on the overmap. See code/modules/overmap/_docs.dm.
 */
/datum/overmap_object
	var/name = "unknown contact"
	var/desc = ""
	/// Star map glyph (OVERMAP_KIND_*)
	var/kind = OVERMAP_KIND_SITE
	/// Extra detail for the star map, like the planet type
	var/subkind = null
	/// Icon state in icons/ui/overmap/overmap.dmi. Ships add a direction suffix on the star map.
	var/sprite = "site_generic"
	/// Unique per overmap, set by add_object()
	var/id
	var/x = 0
	var/y = 0
	/// Only ships with a docking port here can see it
	var/secret = FALSE
	var/datum/overmap/overmap

/datum/overmap_object/Destroy()
	overmap?.remove_object(src)
	overmap = null
	return ..()

/datum/overmap_object/proc/get_x()
	return x

/datum/overmap_object/proc/get_y()
	return y

/datum/overmap_object/proc/distance_to(datum/overmap_object/O)
	return overmap_distance(get_x(), get_y(), O.get_x(), O.get_y())

/datum/overmap_object/proc/is_visible_to(datum/overmap_object/ship/viewer)
	if(secret)
		return viewer?.shuttle && length(ports_for(viewer.shuttle))
	return TRUE

/// Whether viewer may know where this is, even if it has no marker of its own. Ships idle here, or headed here, are hidden otherwise.
/datum/overmap_object/proc/location_visible_to(datum/overmap_object/ship/viewer)
	return is_visible_to(viewer)

/// Docking ports of S's that are at this object
/datum/overmap_object/proc/ports_for(datum/shuttle/S)
	return list()

/// Whether S could get a docking port here, even if it has none yet
/datum/overmap_object/proc/can_host(datum/shuttle/S)
	return length(ports_for(S)) > 0

/// The port S should fly to: a free one if there is one, otherwise any (travel_to() reports it as in use)
/datum/overmap_object/proc/resolve_port(datum/shuttle/S)
	var/list/ports = ports_for(S)
	for(var/obj/docking_port/destination/D in ports)
		if(!D.docked_with)
			return D
	if(ports.len)
		return ports[1]

//////////////////////////////
// Points of interest
//////////////////////////////

/datum/overmap_object/poi
	/// vLevels at this point; each one's overmap_poi points back here
	var/list/datum/virtual_z/vlevels = list()

/datum/overmap_object/poi/Destroy()
	for(var/datum/virtual_z/vz in vlevels)
		if(vz.overmap_poi == src)
			vz.overmap_poi = null
	vlevels.Cut()
	return ..()

/datum/overmap_object/poi/proc/link_vlevel(datum/virtual_z/vz)
	vlevels |= vz
	vz.overmap_poi = src

/datum/overmap_object/poi/ports_for(datum/shuttle/S)
	. = list()
	if(!S)
		return
	for(var/obj/docking_port/destination/D in S.docking_ports)
		if(D.loc && (D.get_virtual_z() in vlevels))
			. += D

/// A fixed place: the outpost, a derelict, a satellite, a parking spot
/datum/overmap_object/poi/site

/// One docking port on the chart, apart from its vLevel: the Odyssey's NT Supply Depot is Central Command's supply dock,
/// while the rest of Central Command stays off the chart. It shows on the chart, but no course can be plotted to it.
/// Only shuttles that get there without the overmap, like the supply shuttle on its own run, dock there.
/datum/overmap_object/poi/dock
	kind = OVERMAP_KIND_STATION
	var/list/obj/docking_port/destination/docks = list()

/datum/overmap_object/poi/dock/Destroy()
	for(var/obj/docking_port/destination/D in docks)
		if(D.overmap_poi == src)
			D.overmap_poi = null
	docks.Cut()
	return ..()

/datum/overmap_object/poi/dock/proc/link_dock(obj/docking_port/destination/D)
	docks |= D
	D.overmap_poi = src

/datum/overmap_object/poi/dock/ports_for(datum/shuttle/S)
	return list()

/// A generated planet. Any shuttle can land; the landing zone is made on demand.
/datum/overmap_object/poi/planet
	kind = OVERMAP_KIND_PLANET
	sprite = "planet_moon"
	var/datum/planet_type/planet

/datum/overmap_object/poi/planet/is_visible_to(datum/overmap_object/ship/viewer)
	if(planet?.hidden)
		return FALSE
	return ..()

/// Icon state in icons/turf/planet_backdrops.dmi, drawn behind the stars for ships in this planet's orbit
/datum/overmap_object/poi/planet/proc/backdrop_state()
	var/static/list/backdrop_states
	if(!backdrop_states)
		backdrop_states = icon_states('icons/turf/planet_backdrops.dmi')
	var/state = planet?.icon_state
	return (state in backdrop_states) ? state : "moon"

/datum/overmap_object/poi/planet/can_host(datum/shuttle/S)
	return S?.linked_port && planet?.v

/datum/overmap_object/poi/planet/resolve_port(datum/shuttle/S)
	. = ..()
	if(. || !planet?.v)
		return
	var/list/size = S.get_size()
	if(!size)
		return null
	var/obj/docking_port/destination/D = planet.v.get_shuttle_landing_zone(S, size)
	if(D)
		D.link_to_shuttle(S)
	return D

/// A Deep Space Scanner encounter zone. Any shuttle can come; the approach point is made on demand.
/datum/overmap_object/poi/encounter
	kind = OVERMAP_KIND_ENCOUNTER
	sprite = "encounter"
	var/datum/encounter/encounter

/datum/overmap_object/poi/encounter/is_visible_to(datum/overmap_object/ship/viewer)
	if(encounter?.hidden)
		return FALSE
	return ..()

/datum/overmap_object/poi/encounter/can_host(datum/shuttle/S)
	return S?.linked_port && encounter?.v

/datum/overmap_object/poi/encounter/resolve_port(datum/shuttle/S)
	. = ..()
	if(. || !encounter)
		return
	var/obj/docking_port/destination/D = encounter.get_shuttle_docking_port(S)
	if(D)
		D.link_to_shuttle(S)
	return D

/// Where a ship that stopped in empty space is parked. Never drawn: the ship's own marker shows it.
/datum/overmap_object/poi/deep_space
	name = "deep space"
	kind = OVERMAP_KIND_DEEP_SPACE
	sprite = null
	var/datum/overmap_object/ship/owner

/datum/overmap_object/poi/deep_space/Destroy()
	if(owner?.deep_space == src)
		owner.deep_space = null
	owner = null
	return ..()

/datum/overmap_object/poi/deep_space/is_visible_to(datum/overmap_object/ship/viewer)
	return FALSE

/// Not drawn, but not a secret either: the ship parked here shows on the chart
/datum/overmap_object/poi/deep_space/location_visible_to(datum/overmap_object/ship/viewer)
	return TRUE

/datum/overmap_object/poi/deep_space/ports_for(datum/shuttle/S)
	if(owner?.parking_port && S == owner.shuttle)
		return list(owner.parking_port)
	return list()
