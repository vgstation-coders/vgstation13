/// Cheap enough that the whole buildable set fits every suit.
#define RIG_MODULE_COST_MINOR  4
#define RIG_MODULE_COST_LOW    5
#define RIG_MODULE_COST_MEDIUM 6

#define RIG_MODULE_COST_MAJOR   25
#define RIG_MODULE_COST_EXTREME 30

/// Civilian and departmental are both 30 so the smallest suit fits the whole buildable set.
#define RIG_CAPACITY_CIVILIAN     30
#define RIG_CAPACITY_DEPARTMENTAL 30
#define RIG_CAPACITY_FIELD        35
#define RIG_CAPACITY_ADVANCED     40
#define RIG_CAPACITY_ELITE        45
#define RIG_CAPACITY_PRIME        50
#define RIG_CAPACITY_MAXIMUM      55

#define RIG_MODULE_COST_BUILDABLE_SET (RIG_MODULE_COST_MINOR + RIG_MODULE_COST_LOW * 4 + RIG_MODULE_COST_MEDIUM)

#define RIG_OVERDRIVE_POWER_USAGE 60

/// Lets a departmental suit hold overdrive plus the buildable set without the speed boost.
#define RIG_EXPANSION_CAPACITY 25
