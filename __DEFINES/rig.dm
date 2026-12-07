// Rigsuit module complexity budget and capacity tiers.

// Module cost grades. Legacy modules are deliberately cheap: the full
// mechfab-buildable set has to keep fitting every rig subtype, including the
// civilian hardsuit, so that no existing combination is lost.
#define RIG_MODULE_COMPLEXITY_MINOR  4
#define RIG_MODULE_COMPLEXITY_LOW    5
#define RIG_MODULE_COMPLEXITY_MEDIUM 6

// Deliberately expensive modules that the budget is meant to gate.
#define RIG_COMPLEXITY_MAJOR   25
#define RIG_COMPLEXITY_EXTREME 30

// Capacity tiers. CIVILIAN and DEPARTMENTAL share a value on purpose: the
// lowest real suit must still carry the whole legacy buildable set, which costs
// RIG_MODULE_COMPLEXITY_LEGACY_SET below.
#define RIG_COMPLEXITY_CIVILIAN     30
#define RIG_COMPLEXITY_DEPARTMENTAL 30
#define RIG_COMPLEXITY_FIELD        35
#define RIG_COMPLEXITY_ADVANCED     40
#define RIG_COMPLEXITY_ELITE        45
#define RIG_COMPLEXITY_PRIME        50
#define RIG_COMPLEXITY_MAXIMUM      55

// Cost of the full legacy buildable set (heavier radiation module):
// health_readout + tank_refiller + speed_boost + plasma_proof + emp_shield +
// rad_shield/adv. Kept as a named value for the balance unit test.
#define RIG_MODULE_COMPLEXITY_LEGACY_SET (RIG_MODULE_COMPLEXITY_MINOR + RIG_MODULE_COMPLEXITY_LOW * 4 + RIG_MODULE_COMPLEXITY_MEDIUM)

// Servo overdrive module.
#define RIG_OVERDRIVE_POWER_USAGE 60

// Capacity expansion module: enough headroom to add one heavy module (overdrive
// is 25) to a full legacy loadout on a departmental suit.
#define RIG_EXPANSION_CAPACITY 25
