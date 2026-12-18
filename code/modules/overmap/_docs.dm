/*
OVERMAP
=======

The overmap is a 2D chart of the sector a map's ships fly around in. Ships and points of interest (PoIs) have
positions on it; travelling between two of them takes time in proportion to the distance. It is map-agnostic:
a map picks its chart with /datum/map/var/overmap_type. The Odyssey flies its own (maps/odyssey/overmap.dm).

Chart-only sectors
------------------
Every other map gets a chart-only sector (/datum/overmap/var/navigable = FALSE) for its wall star maps:
- Station maps get /datum/overmap/station (code/modules/overmap/station.dm). The station sits near the middle and
  the map's other z-levels go around it in new spots each round: the telecommunications satellite (when the hub is
  off the station), the mining asteroid, and a derelict or DJ satellite where one is mapped. More decks of the
  station, and the planet a surface station stands on, are the station's place too. Empty space, vault levels and
  CentComm aren't charted. Planets and encounters land anywhere as the Deep Space Scanner finds them, except ones an
  admin hid from the scanner. The station is drawn on its planet on jungle and snow maps; a map can pick its own
  station sprite with /datum/map/var/overmap_station_sprite (Asteroid Station does).
- The Theseus has no chart (overmap_type = null), as it has no wall star maps.
Shuttles keep their own consoles and trip times there: consoles get no star map, nothing waits in hyperspace for the
overmap, and no transit areas are made for it. While a shuttle is in hyperspace on its own trip between two places on
the chart, its ship is drawn cruising from one to the other over the shuttle's transit delay (OVERMAP_SHIP_CRUISING).
A trip that ends without landing (an obstructed dock) leaves it holding where it's drawn, and its next trip sets off
from there.
The station chart leaves off antagonist and CentComm shuttles, and shuttles that never leave one place (taxis).
A wall star map with no ship to follow marks the place it's at ("You are here").

Scope of v1
-----------
- Movement is "plot a course": pick a PoI (or, for ships that can stop in deep space, any point) on the star map,
  the ship waits out its pre-flight delay, enters its hyperspace transit vLevel and stays there until the overmap
  says it has arrived. There is no free flight or thrust.
- A course can bend through up to OVERMAP_MAX_WAYPOINTS waypoints (shift-click on the star map). The ETA and the
  trip's length follow the whole path.
- Ships that can stop in deep space can orbit a planet: they park in deep space on the planet's spot. Landing from
  orbit is a local hop.
- The helm of a ship with can_reroute (the Odyssey) can change course or drop out to deep space mid-flight.
- Everything on the chart is always visible (no fog of war). The Deep Space Scanner only adds new PoIs.
  Exceptions: planets an admin hid from the scanner, and `secret` PoIs (an antag's home base) that only ships with
  a docking port there can see. Ships idle at a place a viewer can't see are hidden from it too, and so is the
  course of a ship flying there. A ship that set out from such a place shows as an unidentified ship with no course
  until it stops somewhere the viewer can see.
- Travel costs time only. No fuel, power or extra cooldown.
- Other shuttles (trader, vox, salvage...) are tracked as ships too and travel at their own speed, so reaching a
  far-away Odyssey takes longer.
- Small craft (the Odyssey's transfer shuttle) can only fly to points within `range` of their mothership. The
  mothership and the craft's `home_port` are always in reach, so it can't be stranded. The transfer shuttle only
  sets out for the Odyssey while it is parked in deep space, and turns back if the Odyssey leaves on the way.
- The round-end Recall Jump stays special: CentComm is not on the chart and the jump takes over from any course.

Coordinates and time
--------------------
Overmap units are abstract; the chart is `width` x `height` units with (0,0) at the bottom left. Ship speed is in
units per second. A trip takes max(distance / speed, overmap.min_travel_time). Trips shorter than
OVERMAP_LOCAL_DISTANCE (two ports at the same PoI) are local: the shuttle uses its own transit_delay as before.

Objects (code/modules/overmap/objects.dm, ship.dm)
-------------------------------------------------
/datum/overmap_object                 name, kind, sprite (icons/ui/overmap/overmap.dmi), x/y, secret
	/poi                              owns one or more vLevels (vz.overmap_poi points back)
		/site                         fixed places: the outpost, derelict, DJ sat, vox parking...
		/planet                       a generated planet; visible unless planet.hidden
		/encounter                    a scanner encounter zone
		/deep_space                   invisible; where a ship that stopped in empty space is parked
	/ship                             wraps a /datum/shuttle (shuttle.overmap_ship points back)

A docking port resolves to an overmap object through /datum/overmap/proc/object_for_port():
1. a port aboard a tracked ship (shuttle.docking_ports_aboard) -> that ship
2. a ship's own parking port -> its deep_space PoI
3. otherwise the port's vLevel -> vz.overmap_poi
4. any other port in a ship's parking vLevel (a dock made to dock alongside it) -> that ship's deep_space PoI
5. nothing -> the port is off the chart (CentComm, transit, dungeons) and travel to/from it is not changed.

An idle ship sits on its `anchor` (the object its current port resolves to) and follows it, so a shuttle docked
to the Odyssey moves with the Odyssey. A travelling ship moves toward its target each SSovermap tick; if the
target is another ship it chases it.

Travel flow
-----------
1. The console plots a course: idle ships go through /datum/shuttle/proc/travel_to() as usual (access, cooldown,
   warm-up, announcements). Travelling ships with can_reroute call ship.reroute() instead, which makes the same
   lockdown and port checks (/datum/shuttle/proc/can_select_destination()) and refuses ports off the chart.
2. /datum/shuttle/proc/pre_flight() asks overmap_ship.wants_transit(destination). If the trip is not local it
   calls enter_overmap_transit(): the ship moves into its transit vLevel and ship.begin_transit() starts the
   clock. No spawn() timer and no transit_timeout: SSovermap decides when the ship arrives. A local trip calls
   ship.begin_local_hop() instead, which moves the deep space point when the hop parks the ship there.
3. Each tick the ship moves along its route (the waypoints left, then the target). On arrival it calls
   shuttle.complete_flight(). If the destination port is taken, it holds position in hyperspace until the port
   frees up or the helm picks another. If the port is deleted on the way, the ship stops in deep space (or turns
   back). If something else sets a new destination_port, the ship flies there instead. If something else moves
   the shuttle out of hyperspace, the trip ends and on_overmap_flight_abandoned() undoes the flight's effects.
4. Shuttle hooks on_overmap_departed/eta/arriving/rerouted/holding let a map announce things (the Odyssey uses
   them for captain announcements and the status displays).

Discovery
---------
SSmapping calls SSovermap.on_planet_generated() when a planet finishes generating and on_encounter_generated()
when the scanner makes an encounter; load_dungeon() calls on_vlevel_loaded(). The map's overmap decides where the
new PoI goes (random, keeping min_spacing from other PoIs).

Later (not v1)
--------------
Fog of war and sensor range, fuel, hazards (asteroid fields, ion storms) that fire events when crossed, flying the
station maps' charts, ship-to-ship interception.
*/
