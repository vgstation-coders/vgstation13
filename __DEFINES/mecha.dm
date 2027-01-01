/// Extra deciseconds so the cooldown timestamp has definitely expired when is_ready() reads it.
#define MECHA_COOLDOWN_REFRESH_GRACE 1

/// Any value above 0 makes a busy module's button draw the empty base icon.
#define MECHA_BUTTON_BUSY_COOLDOWN 1

#define MECHA_SLOT_WEAPON "weapon"
#define MECHA_SLOT_UTILITY "utility"
#define MECHA_SLOT_MEDICAL "medical"
#define MECHA_SLOT_SPECIAL "special"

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
#define MECH_HARDPOINT_ARMOR "armored"

#define MECH_PAI_COPILOT 1
#define MECH_PAI_PILOT 2

#define MECHA_PAI_MMI_INSERT_DELAY (4 SECONDS)

// Deciseconds a wormhole stays open on top of the generator's cooldown.
#define WORMHOLE_LIFETIME_MIN 150
#define WORMHOLE_LIFETIME_MAX 300

#define MECHDRILL_SAND_SPEED 2
#define MECHDRILL_ROCK_SPEED 3
#define MECHDRILL_WALL_DELAY 2
#define MECHDRILL_RWALL_DELAY 10
#define MECHDRILL_DELAY_NORMAL 1
#define MECHDRILL_SEVERITY 2
#define MECHDRILL_LEVEL_BASIC 1
#define MECHDRILL_LEVEL_DIAMOND 2

#define MECHA_RANDOM_TEST_SAMPLES 30

#define MECHA_FEED_LOAD_TIME (2 SECONDS)

#define MECHA_LMG_BURST_INTERVAL 2

#define MECHA_FEED_SOUND_VOLUME 50
