// Mecha defines shared across the chassis, equipment and unit tests.

/// Extra deciseconds before the scheduled ready refresh, so the world.time
/// cooldown timestamp has definitely expired when is_ready() reads it.
#define MECHA_COOLDOWN_REFRESH_GRACE 1

// Slot keys used by mecha equipment and the UI.
#define MECHA_SLOT_WEAPON "weapon"
#define MECHA_SLOT_UTILITY "utility"
#define MECHA_SLOT_MEDICAL "medical"
#define MECHA_SLOT_SPECIAL "special"

// Bolt states used across the chassis, interaction and UI files.
#define STATE_BOLTSHIDDEN 0
#define STATE_BOLTSEXPOSED 1
#define STATE_BOLTSOPENED 2

// What an exosuit has mounts for. Equipment lists the ones it needs, and any one will do.
// The values name the exosuits in the generated equipment descriptions.
#define MECH_HARDPOINT_INDUSTRIAL "working"
#define MECH_HARDPOINT_LOADER "Ripley"
#define MECH_HARDPOINT_FIREFIGHTING "firefighting"
#define MECH_HARDPOINT_ENGINEERING "engineering"
#define MECH_HARDPOINT_MEDICAL "medical"
#define MECH_HARDPOINT_WEAPON "combat"
#define MECH_HARDPOINT_CLOWN "H.O.N.K."
#define MECH_HARDPOINT_ALIEN "alien"
#define MECH_HARDPOINT_ARMOUR "armoured"

#define MECH_PAI_COPILOT 1
#define MECH_PAI_PILOT 2

#define MECHA_PAI_MMI_INSERT_DELAY (4 SECONDS)

// Deciseconds a wormhole stays open on top of the generator's cooldown.
#define WORMHOLE_LIFETIME_MIN 150
#define WORMHOLE_LIFETIME_MAX 300

/// Sample count for the wormhole lifetime range check (unit test).
#define MECHA_RANDOM_TEST_SAMPLES 30
