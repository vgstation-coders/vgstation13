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
