// Capacity cost of each rigsuit module, and how much capacity each suit tier has.

// Capacity cost of the existing buildable modules. They are cheap so that the
// whole buildable set still fits on every suit, including the civilian hardsuit.
#define RIG_MODULE_COST_MINOR  4
#define RIG_MODULE_COST_LOW    5
#define RIG_MODULE_COST_MEDIUM 6

// Overdrive and artificial muscle tissue use enough capacity to limit what else fits.
#define RIG_MODULE_COST_MAJOR   25
#define RIG_MODULE_COST_EXTREME 30

// Suit capacity tiers. Civilian and departmental suits both have 30 because even
// the smallest suit must fit the whole buildable set, which costs 30 (see
// RIG_MODULE_COST_LEGACY_SET below).
#define RIG_CAPACITY_CIVILIAN     30
#define RIG_CAPACITY_DEPARTMENTAL 30
#define RIG_CAPACITY_FIELD        35
#define RIG_CAPACITY_ADVANCED     40
#define RIG_CAPACITY_ELITE        45
#define RIG_CAPACITY_PRIME        50
#define RIG_CAPACITY_MAXIMUM      55

// Total cost of the buildable modules with the larger radiation shield: health
// readout, tank refiller, speed boost, plasma sealant, EMP shield and advanced
// radiation shield. The unit tests check every suit against it.
#define RIG_MODULE_COST_LEGACY_SET (RIG_MODULE_COST_MINOR + RIG_MODULE_COST_LOW * 4 + RIG_MODULE_COST_MEDIUM)

// Power the servo overdrive module draws from the suit's cell on every process tick while it is active.
#define RIG_OVERDRIVE_POWER_USAGE 60

// Capacity the expander adds. Overdrive costs 25 and cannot share a suit with the
// speed boost, so with an expander a departmental suit holds the other buildable
// modules plus overdrive (50 of 55).
#define RIG_EXPANSION_CAPACITY 25
