// Overmap: the sector chart ships travel across. See code/modules/overmap/_docs.dm.

/// Trips shorter than this (in overmap units) are local and keep the shuttle's own timing
#define OVERMAP_LOCAL_DISTANCE 0.5
/// How long before arrival a ship gets its on_overmap_arriving() warning
#define OVERMAP_ARRIVAL_WARNING (10 SECONDS)
/// Most waypoints one course can have
#define OVERMAP_MAX_WAYPOINTS 8

// Overmap object kinds; the star map uses them to layer markers and place labels
#define OVERMAP_KIND_SITE "site"
#define OVERMAP_KIND_STATION "station"
#define OVERMAP_KIND_PLANET "planet"
#define OVERMAP_KIND_ENCOUNTER "encounter"
#define OVERMAP_KIND_SHIP "ship"
#define OVERMAP_KIND_DEEP_SPACE "deep_space"

// Ship states
/// Sitting at its anchor, or in transit on a local trip
#define OVERMAP_SHIP_IDLE 0
/// In hyperspace on an overmap course
#define OVERMAP_SHIP_TRAVELING 1
/// Docked somewhere that isn't on the chart (CentComm, a dungeon)
#define OVERMAP_SHIP_OFFMAP 2
/// On a chart-only sector, in hyperspace on the shuttle's own trip: drawn flying to where it lands, on the shuttle's timing
#define OVERMAP_SHIP_CRUISING 3

// Ship engines, for ships whose map opts them in. See code/modules/overmap/engines.
#define SHIP_ENGINE_GAS "gas"
#define SHIP_ENGINE_ION "ion"
/// The propulsion and pre-heater pairs every mapped shuttle has: they never run dry and never break
#define SHIP_ENGINE_FREE "free"

// Why an engine isn't firing
#define SHIP_ENGINE_OK 0
#define SHIP_ENGINE_OFF 1
#define SHIP_ENGINE_UNSECURED 2
#define SHIP_ENGINE_NO_NOZZLE 3
#define SHIP_ENGINE_NO_FUEL 4
#define SHIP_ENGINE_BROKEN 5
/// A gas injector over its maximum pressure shuts itself off until the pressure drops
#define SHIP_ENGINE_CUTOFF 6
/// The nozzle on the next tile ahead points another way than the engine does
#define SHIP_ENGINE_NOZZLE_MISALIGNED 7

/// Tiles of open space or open ground an engine's nozzle needs behind it for the engine to be bolted down. Only checked
/// then, so a ship keeps its engines wherever it lands.
#define SHIP_ENGINE_EXHAUST_CLEARANCE 5

/// Top speed is never more than this many times a ship's rated speed
#define SHIP_ENGINE_SPEED_CAP 2

/// Weight (kN) of one floor tile of ship at standard gravity. Thrust-to-weight ratio = thrust / (mass * this).
#define SHIP_TILE_WEIGHT 1
/// A ship needs at least this thrust-to-weight ratio to land on a planet or lift off from one
#define SHIP_PLANET_MIN_TWR 1

/// How long an engine stays lit after it last fired: a little over an overmap tick, so it stays lit through a flight
#define SHIP_ENGINE_LIT_TIME (3 SECONDS)
/// How often a nozzle fires its exhaust while its engine burns in flight
#define SHIP_ENGINE_FLIGHT_EXHAUST_DELAY (5 SECONDS)
/// How long an engine's panel takes to light up fully, and to go dark from full
#define SHIP_ENGINE_WARMUP_TIME (1.5 SECONDS)
#define SHIP_ENGINE_COOLDOWN_TIME (3 SECONDS)
/// Length in pixels of an engine's gauges: the gas injector's fuel lines, the ion bank's capacitor cells
#define SHIP_ENGINE_GAUGE_LENGTH 14

/// Thrust (kN) of a gas injector with stock parts, burning a perfect mix at its rated pressure
#define GAS_INJECTOR_THRUST 100
/// Moles of gas a stock gas injector takes in per second at full output
#define GAS_INJECTOR_INTAKE 3
/// Inlet pressure (kPa) at which a gas injector reaches full thrust
#define GAS_INJECTOR_RATED_PRESSURE 1000
/// Above this inlet pressure (kPa) a gas injector cuts out, or takes damage if its cutoff is disabled
#define GAS_INJECTOR_MAX_PRESSURE 4000
/// Pressure (kPa) a mapped injector's fuel line starts at (start_fuelled): as full as it goes, a hair under the cutoff
#define GAS_INJECTOR_FILL_PRESSURE (GAS_INJECTOR_MAX_PRESSURE * 0.99)
/// Share of plasma (to plasma plus oxygen) above which an injector can backfire
#define GAS_INJECTOR_BACKFIRE_SHARE 0.5

/// Thrust (kN) of an ion capacitor bank with stock parts
#define ION_BANK_THRUST 50
/// Charge (J) a stock ion capacitor bank holds
#define ION_BANK_CAPACITY 6e6
/// Power (W) a stock ion capacitor bank uses at full output
#define ION_BANK_DRAIN 25000
/// Most power (W) a stock bank draws from the ship's grid to charge
#define ION_BANK_CHARGE_RATE 40000
/// Power (W) a bank charges at while its ship is parked aboard another ship or at a berth with shore power
#define ION_BANK_SHORE_RATE 250000

/// Thrust (kN) of one free engine: a stock gas injector at full burn
#define FREE_ENGINE_THRUST GAS_INJECTOR_THRUST

// The helm of ships on engines, flown by hand. See code/modules/overmap/engines/helm.dm.
/// How often the overmap moves ships while a ship on engines is in hyperspace, and the rest of the time
#define OVERMAP_FAST_TICK (0.2 SECONDS)
#define OVERMAP_SLOW_TICK (1 SECONDS)
/// Degrees a turn button turns the heading
#define SHIP_HELM_TURN_STEP 15
/// Degrees a second a ship of SHIP_HELM_TURN_MASS floor tiles turns. Heavier ships turn slower, by the square root of their mass.
#define SHIP_HELM_TURN_RATE 45
#define SHIP_HELM_TURN_MASS 400
/// No ship turns slower or faster than these, in degrees a second
#define SHIP_HELM_MIN_TURN_RATE 10
#define SHIP_HELM_MAX_TURN_RATE 90
/// Share of full throttle a second that Full ahead and Ease to stop move the throttle by
#define SHIP_HELM_RAMP_RATE 0.1
/// How long a ship stopped in deep space spools up before it leaves when it's throttled up
#define SHIP_HELM_SPOOL_TIME (10 SECONDS)
/// A ship that stops within this many chart units of its target arrives there instead of dropping out
#define SHIP_HELM_ARRIVAL_RANGE 2
/// A waypoint is flown through once the ship passes within this many chart units of it
#define SHIP_HELM_WAYPOINT_RANGE 1
/// The ETA shows while the heading is within this many degrees of the chevron
#define SHIP_HELM_ETA_ARC 10
/// Gas sensors a console's Fuel list reads at most
#define SHIP_HELM_MAX_FUEL_SENSORS 4
/// Ships stopped within this many chart units of each other can dock. Farther apart, they agree on a rendezvous point first.
#define SHIP_DOCK_RANGE 2

// Hyperspace speed bands: the streaks around a ship flown through hyperspace flicker slower at a lower throttle. Each
// band's speedspace states in icons/turf/space.dmi hold the same frames longer.
/// The stock streaks, a frame a tick
#define HYPERSPACE_FAST ""
/// A frame every 2 ticks
#define HYPERSPACE_MEDIUM "medium"
/// A frame every 3 ticks
#define HYPERSPACE_SLOW "slow"
/// Shares of full throttle from which the streaks go medium, then fast
#define HYPERSPACE_MEDIUM_THROTTLE (1/3)
#define HYPERSPACE_FAST_THROTTLE (2/3)

// Jolts: a sudden change of speed, as a share of the ship's rated speed, knocks people about
/// From this share people trip
#define SHIP_JOLT_TRIP_SHARE 0.2
/// From this share people are thrown
#define SHIP_JOLT_THROW_SHARE 0.5
#define SHIP_JOLT_NONE 0
#define SHIP_JOLT_TRIP 1
#define SHIP_JOLT_THROW 2
/// Tiles a jolt throws people
#define SHIP_JOLT_THROW_RANGE 3
