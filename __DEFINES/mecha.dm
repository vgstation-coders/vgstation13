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

#define MECH_PAI_COPILOT 1
#define MECH_PAI_PILOT 2

#define MECHA_PAI_MMI_INSERT_DELAY (4 SECONDS)

// Deciseconds a wormhole stays open on top of the generator's cooldown.
#define WORMHOLE_LIFETIME_MIN 150
#define WORMHOLE_LIFETIME_MAX 300

/// Sample count for the wormhole lifetime range check (unit test).
#define MECHA_RANDOM_TEST_SAMPLES 30

/// How long it takes to pour a box or magazine into a weapon's special feed hopper.
#define MECHA_FEED_LOAD_TIME (2 SECONDS)

/// Deciseconds between the rounds of an Ultra AC 2 burst.
#define MECHA_LMG_BURST_INTERVAL 2

/// Volume of the click when rounds go into a hopper.
#define MECHA_FEED_SOUND_VOLUME 50
