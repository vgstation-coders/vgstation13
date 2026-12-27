// Mecha defines shared across the chassis, equipment and unit tests.

/// Extra deciseconds before the scheduled ready refresh, so the world.time
/// cooldown timestamp has definitely expired when is_ready() reads it.
#define MECHA_COOLDOWN_REFRESH_GRACE 1

/// Any value above 0 makes a busy module's button draw the empty base icon.
#define MECHA_BUTTON_BUSY_COOLDOWN 1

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
// The values read as adjectives in the generated equipment descriptions.
#define MECH_HARDPOINT_INDUSTRIAL "industrial"
#define MECH_HARDPOINT_LOADER "loader"
#define MECH_HARDPOINT_FIREFIGHTING "firefighting"
#define MECH_HARDPOINT_ENGINEERING "engineering"
#define MECH_HARDPOINT_MEDICAL "medical"
#define MECH_HARDPOINT_WEAPON "armed"
#define MECH_HARDPOINT_CLOWN "clown"
#define MECH_HARDPOINT_ALIEN "alien"
#define MECH_HARDPOINT_ARMOUR "armoured"
#define MECH_HARDPOINT_HEAVY_WEAPON "heavily armed"
#define MECH_HARDPOINT_THRUSTER "thruster-equipped"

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

// Exosuit boosts
#define MECHA_QUICK_BOOST_CHARGE 1
#define MECHA_ASSAULT_BOOST_CHARGE 4
#define MECHA_BOOST_CHAMBER_VOLUME 70
/// Joules released per mole of charge by the best mix (55% plasma, 45% oxygen). Full thrust.
#define MECHA_BOOST_REFERENCE_ENERGY 220000
/// Joules per mole the ZAS fuel energy release was set to when the reference energy was measured.
#define MECHA_BOOST_REFERENCE_FUEL_RELEASE 2000000
#define MECHA_BOOST_FIZZLE_THRUST 0.1
#define MECHA_BOOST_CLEAN_THRUST 0.5
#define MECHA_BOOST_ROAR_THRUST 0.9
#define MECHA_BOOST_RAM_MIN_DAMAGE 5
#define MECHA_BOOST_RAM_MAX_DAMAGE 15
#define MECHA_QUICK_BOOST_MIN_TILES 1
#define MECHA_QUICK_BOOST_EXTRA_TILES 2
#define MECHA_ASSAULT_BOOST_MIN_TILES 3
#define MECHA_ASSAULT_BOOST_EXTRA_TILES 6
#define MECHA_BOOST_SLOWEST_STEP 3
#define MECHA_BOOST_FASTEST_STEP 1
#define MECHA_QUICK_BOOST_MIN_COOLDOWN (1 SECONDS)
#define MECHA_QUICK_BOOST_MAX_COOLDOWN (3 SECONDS)
#define MECHA_ASSAULT_BOOST_MIN_COOLDOWN (4 SECONDS)
#define MECHA_ASSAULT_BOOST_MAX_COOLDOWN (10 SECONDS)
#define MECHA_QUICK_BOOST_ARM_TIME (2 SECONDS)
#define MECHA_BOOST_IGNITION_POWER 20
#define MECHA_BOOST_EXHAUST_END 28
#define MECHA_BOOST_EXHAUST_SIDE 24
#define MECHA_QUICK_BOOST_EXHAUST_TIME 5
#define MECHA_BOOST_FIZZLE_EXHAUST_TIME 4
#define MECHA_BOOST_FULL_TANK_MOLES (10 * ONE_ATMOSPHERE * 70 / (R_IDEAL_GAS_EQUATION * T20C))
#define MECHA_BOOST_FUEL_COLOUR "#a280b2"
#define MECHA_BOOST_WAKE_TIME 5

/// Sample count for the wormhole lifetime range check (unit test).
#define MECHA_RANDOM_TEST_SAMPLES 30

// Pile bunker
#define MECHA_PILE_BUNKER_MAGAZINE 4
#define MECHA_PILE_BUNKER_STAKE_COST 400
#define MECHA_PILE_BUNKER_ARM_TIME (0.6 SECONDS)
#define MECHA_PILE_BUNKER_ARM_FRAME_STARTS list(0, 0.1 SECONDS, 0.3 SECONDS, 0.5 SECONDS)
#define MECHA_PILE_BUNKER_COOLDOWN (3 SECONDS)
#define MECHA_PILE_BUNKER_ARMED_DRAIN 15
#define MECHA_PILE_BUNKER_MOB_DAMAGE 45
#define MECHA_PILE_BUNKER_MECH_DAMAGE 80
#define MECHA_PILE_BUNKER_OBJ_DAMAGE 80
#define MECHA_PILE_BUNKER_THROW_MIN 1
#define MECHA_PILE_BUNKER_THROW_MAX 2
#define MECHA_PILE_BUNKER_COMBO_WINDOW (1 SECONDS)

#define OCCUPANT_MESSAGE_INTERVAL (0.5 SECONDS)
#define MECHA_PILE_BUNKER_COMBO_BONUS 0.5
#define MECHA_PILE_BUNKER_STRIKE_TIME 4
