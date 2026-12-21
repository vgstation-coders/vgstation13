// Cheap so the whole buildable set fits every suit, including the civilian hardsuit.
#define RIG_MODULE_COST_MINOR  4
#define RIG_MODULE_COST_LOW    5
#define RIG_MODULE_COST_MEDIUM 6

#define RIG_MODULE_COST_MAJOR   25
#define RIG_MODULE_COST_EXTREME 30

// Civilian and departmental are both 30 because the smallest suit must fit the whole
// buildable set (RIG_MODULE_COST_LEGACY_SET).
#define RIG_CAPACITY_CIVILIAN     30
#define RIG_CAPACITY_DEPARTMENTAL 30
#define RIG_CAPACITY_FIELD        35
#define RIG_CAPACITY_ADVANCED     40
#define RIG_CAPACITY_ELITE        45
#define RIG_CAPACITY_PRIME        50
#define RIG_CAPACITY_MAXIMUM      55

// Health readout, tank refiller, speed boost, plasma sealant, EMP shield and advanced radiation shield.
#define RIG_MODULE_COST_LEGACY_SET (RIG_MODULE_COST_MINOR + RIG_MODULE_COST_LOW * 4 + RIG_MODULE_COST_MEDIUM)

#define RIG_OVERDRIVE_POWER_USAGE 60

// Sized so a departmental suit with an expander holds the other buildable modules plus
// overdrive, which cannot share a suit with the speed boost.
#define RIG_EXPANSION_CAPACITY 25
