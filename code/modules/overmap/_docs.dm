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
- The helm of a ship with can_reroute (the Odyssey) can change course or drop out to deep space mid-flight. Ships on
  engines are flown by hand instead (see Helm below).
- Everything on the chart is always visible (no fog of war). The Deep Space Scanner only adds new PoIs.
  Exceptions: planets an admin hid from the scanner, and `secret` PoIs (an antag's home base) that only ships with
  a docking port there can see. Ships idle at a place a viewer can't see are hidden from it too, and so is the
  course of a ship flying there. A ship that set out from such a place shows as an unidentified ship with no course
  until it stops somewhere the viewer can see.
- Travel costs time only, except for ships on engines (see Engines below). No extra cooldown.
- Other shuttles (trader, vox, salvage...) are tracked as ships too and travel at their own speed, so reaching a
  far-away Odyssey takes longer.
- Small craft (the Odyssey's transfer shuttle) can only fly to points within `range` of their mothership. The
  mothership and the craft's `home_port` are always in reach, so it can't be stranded. The transfer shuttle only
  sets out for the Odyssey while it is parked in deep space, and turns back if the Odyssey leaves on the way.
- The round-end Recall Jump stays special: CentComm is not on the chart and the jump takes over from any course.
- A map can chart one docking port apart from its vLevel (add_dock_site()). The Odyssey charts Central Command's supply
  dock as the NT Supply Depot, a fixed distance from the Orbital Reef. It shows on the chart, but no course can be
  plotted to it. The supply shuttle still gets there on its own run, and a call takes as long as the station end is
  far from the depot (/datum/shuttle/supply/proc/call_time()).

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
		/dock                         one docking port charted apart from its vLevel (port.overmap_poi points back)
		/planet                       a generated planet; visible unless planet.hidden
		/encounter                    a scanner encounter zone
		/deep_space                   invisible; where a ship that stopped in empty space is parked
	/ship                             wraps a /datum/shuttle (shuttle.overmap_ship points back)

A docking port resolves to an overmap object through /datum/overmap/proc/object_for_port():
1. a port aboard a tracked ship (shuttle.docking_ports_aboard) -> that ship
2. a ship's own parking port -> its deep_space PoI
3. a port charted apart from its vLevel -> port.overmap_poi, if that PoI is on this overmap
4. otherwise the port's vLevel -> vz.overmap_poi, if that PoI is on this overmap
5. any other port in a ship's parking vLevel (a dock made to dock alongside it) -> that ship's deep_space PoI
6. nothing -> the port is off the chart (CentComm, transit, dungeons) and travel to/from it is not changed.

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

Engines (code/modules/overmap/engines)
--------------------------------------
A ship opts in with ship.use_engines(rated, free), which a map calls from configure_ship() once the ship's engines
are on the map. On the Odyssey the ship itself, the Hospital Ship and the Research Vessel do, and the Cargo Freighter
does on free engines. Ships that don't opt in fly as before.
Mapped engines start full: ion banks on the map at round start are charged, and gas injectors mapped with
`start_fuelled` fill their fuel line with the ideal mix to GAS_INJECTOR_FILL_PRESSURE.

- Engines: each engine machine holds a /datum/ship_engine. The gas injector burns plasma and oxygen from the pipe
  behind it; the ion capacitor bank runs off a battery that charges from the cable knot under it, or fast from shore
  power: parked aboard another ship, or at a berth with destination.shore_power. A ship gets none in hyperspace, nor
  from the shuttles it carries (/datum/shuttle/proc/shore_power_source()). Both fire through the intact propulsion
  nozzle on the next tile ahead, facing the same way, and need engineering access to change. A nozzle
  there that faces another way shows as "Nozzle faces wrong way" in the machine's window.
- Installing: an engine machine built from its board starts loose and has rotate verbs. It only bolts down facing a
  nozzle that points its way, with SHIP_ENGINE_EXHAUST_CLEARANCE tiles of open space or open ground behind the nozzle
  (ship_engine_can_install()). That's never checked again, so a ship keeps its engines wherever it lands. A window pane
  between the machine and its nozzle is allowed, to keep the engine room's air in.
  Ships flagged with `free` (the Cargo Freighter) also count one free engine per pre-heater aboard when they opt in,
  rated like a stock gas injector; free engines never run dry and keep working once destroyed.
- Speed: thrust is the sum of the engines' output, mass is the floor tiles of the ship's areas and of every ship it
  carries along. When it opts in the ship records its stock thrust per tile (one stock gas injector's if it has no
  engines yet). Top speed = rated speed * sqrt(thrust per tile / stock thrust per tile), at most
  SHIP_ENGINE_SPEED_CAP times the rated speed. set_rated_speed_for_run() rates a ship from a run's distance and time.
- Flying: no course, landing or takeoff without thrust. travel_to() checks engines_allow_travel(), and depart() checks it
  again as the countdown ends or a held departure leaves, and calls the flight off if it fails. The course plot warns
  when the fuel aboard won't last the trip but doesn't refuse it. In flight the ship is flown by hand (see Helm below):
  each tick burns fuel at the helm's throttle and sets the speed from what the engines gave; if every engine stops, the
  ship stops, like a brake, at its parking spot in deep space, which use_engines() makes if the ship has none. Off-chart
  trips and local hops burn nothing. The Recall Jump, admin moves and carried ships don't need engines.
- Planets: thrust-to-weight ratio = thrust / (mass * SHIP_TILE_WEIGHT). Under SHIP_PLANET_MIN_TWR a ship can't land
  on a planet or lift off from one (engines_allow_travel(), reroutes too). If it falls under that on the way down,
  the ship stops in the planet's orbit instead of landing. The bridge panel's Engines list shows the ratio.
- Exhaust: only nozzles with a working engine behind them fire it, except on ships flagged for free engines. It
  follows the engine behind the nozzle: red from a gas injector, the nozzle's own (blue) otherwise. In flight each
  engine that gives thrust fires its nozzle every SHIP_ENGINE_FLIGHT_EXHAUST_DELAY.
- Sprites: the machines draw their gauges and panels as overlays. Gauges show whenever the machine is intact and
  closed: the gas injector's fuel lines fill with each fuel's share of the ideal mix at the rated pressure, tinted
  with /datum/gas/var/color, and the ion bank lights a capacitor cell on each side per quarter of charge. They're
  cut with one mask (ship_engine_gauge()). The panel lights only while the engine fires (firing()), brighter with
  its share of top output (burn_level()), and eases in and out over SHIP_ENGINE_WARMUP_TIME and
  SHIP_ENGINE_COOLDOWN_TIME (ease_panel()).
- Hyperspace: engines on space tiles, like nozzles, show the hyperspace their tiles cover beneath them
  (update_hyperspace_underlay(), from their after_shuttle_move()).

Helm (code/modules/overmap/engines/helm.dm, jolts.dm)
------------------------------------------------------
Ships on engines are flown by hand from the bridge panel, which lays out in three columns around the star map:
what the ship has to fly on to the left (HelmGauges in tgui/.../common/Helm.tsx, from engines_payload() and the
console's fuel sensors, helm_gauges.dm), the helm's controls to the right (HelmControls). Anyone with bridge access
(access_heads) or the console's own access may use the controls (helm_allowed()); plotting and departing keep the
console's access.

- Heading: the ship flies along `heading`, degrees clockwise from the top of the chart, and turns toward
  `heading_goal` at turn_rate(): SHIP_HELM_TURN_RATE at SHIP_HELM_TURN_MASS tiles, by sqrt(that / mass). Turning keeps
  the speed and burns nothing. With a course, the compass shows a chevron at the next waypoint, then the target; the
  ETA (get_eta(), helm_eta()) shows only while the heading is within SHIP_HELM_ETA_ARC of it. Waypoints are flown
  through once the ship passes within SHIP_HELM_WAYPOINT_RANGE. Nobody at the helm, the ship flies on; the chart's
  edges wrap. On a chart that's flown, every distance and bearing takes the short way round (overmap_dx()), for
  autopilots too, and the star map draws courses and ranges across the edges.
- Throttle: speed = master throttle * top speed, where each engine burns at the master throttle times the helm's
  throttle for its kind (kind_throttles; burn() and burn_rate() take that share). Cutting one kind saves its fuel for
  less speed, by the square root. The lever's changes are instant; Full ahead and Ease to stop ramp at
  SHIP_HELM_RAMP_RATE. The emergency brake stops at once. Thrust-to-weight and the landing checks ignore the helm's
  throttle.
- Stopping: at 0% the ship stops (stop_flight()). Within SHIP_HELM_ARRIVAL_RANGE of the target it arrives as before.
  Elsewhere, within that range of an encounter zone, it heads into the zone as if a course to it were set
  (head_for_zone_in_reach()). Otherwise, or if the target is a ship under way on its engines (nothing docks with
  those), a taken port or one the shuttle refuses (overmap_arrival_refusal(): the Odyssey during the Recall Jump, but
  for its home port), it drops out to its parking spot where it is (drop_out()). abort() brakes. Throttling up while stopped in deep space spools
  the ship up: the usual departure countdown, SHIP_HELM_SPOOL_TIME long (get_pre_flight_delay()), then free flight
  with no course until one is plotted. Any course can be plotted in flight.
- Departure: the countdown is the engines' warm-up. They warm up over its last SHIP_ENGINE_WARMUP_TIME (heaters on, the
  engines' panels lit to the throttle set, glow_at_throttle()), so they're warm as it ends; nothing else moves or
  sounds before. Then the ship lifts off (lift_off(): the takeoff sound and the nozzles' exhaust) at the throttle set,
  or ramps up to it after Full ahead. Bound for hyperspace with no thrust set, it holds where it is, engines warm
  (hold_departure()), and lifts off once the helm throttles up; a local hop (a docking approach, a landing) never
  holds. A flight refused when the countdown ends (refuse_flight()), or that the engines can't make any more
  (engines_refusal()), doesn't hold, and a held one is checked again when it leaves (depart()). Either brake calls a departure off until it leaves (cancel_departure()), and so does the
  Recall Jump. While the jump charges, a stopped or docked Odyssey can only leave for its home port, so it can't spool
  up into free flight (jump_refusal()). The landing sound plays only as the
  ship leaves hyperspace, and its engines fade from their glow with the heaters as it lands (cool_engines()).
- Hyperspace: in its own hyperspace a ship's streaks flicker in three speed bands by its throttle
  (update_hyperspace_band()): slow under HYPERSPACE_MEDIUM_THROTTLE, medium, then fast from HYPERSPACE_FAST_THROTTLE.
  Each band's speedspace states in icons/turf/space.dmi are the stock frames held 3, 2 and 1 ticks. Only a band change
  touches the turfs.
- Fuel: the console reads the tanks of the gas sensors it's linked to with a multitool (the shuttle's
  fuel_sensor_tags until then), and estimates the minutes each lasts at the throttle set.
- Docking: ships stopped within SHIP_DOCK_RANGE of each other can dock. Farther apart, the requester picks a rendezvous
  point on the chart and the other crew accepts it; once both are there, the requester docks without asking again
  (code/datums/docking.dm). A docking approach is a local hop, never an overmap trip. On a chart nobody flies (a
  station map's), range doesn't limit docking and there are no rendezvous.
- Jolts: a sudden change of speed (a ramp's own steps aside) as a share of the rated speed trips everyone loose aboard
  from SHIP_JOLT_TRIP_SHARE and throws them from SHIP_JOLT_THROW_SHARE: toward the bow on a brake or a failure,
  the stern on a throttle-up. Aft is the way most nozzles face. Buckled people and magboots ride it out; loose items
  slide a tile or two. Ships carried along are jolted too. Shuttles riding on engines skip the knockdown every shuttle
  move gives (after_flight(), rides_on_engines()), so a move the helm didn't make jolts them instead
  (jolt_on_engines()): the Recall Jump throws everyone toward the stern. Landings stay smooth.
- Tick: SSovermap ticks every OVERMAP_FAST_TICK while a ship flown by hand is in hyperspace, else OVERMAP_SLOW_TICK.
  The compass interpolates the turn between updates.

Discovery
---------
SSmapping calls SSovermap.on_planet_generated() when a planet finishes generating and on_encounter_generated()
when the scanner makes an encounter; load_dungeon() calls on_vlevel_loaded(). The map's overmap decides where the
new PoI goes (random, keeping min_spacing from other PoIs).

Later (not v1)
--------------
Fog of war and sensor range, hazards (asteroid fields, ion storms) that fire events when crossed, flying the
station maps' charts, ship-to-ship interception.
*/
