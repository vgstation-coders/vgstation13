// Overtime Credits: rewards for playing while the server is under-populated. See code/modules/seeding/.
// Population thresholds, rates and caps that hosts may want to tune live in the config (SEEDING_*).

#define SEEDING_AFK_LIMIT (5 MINUTES)	// inactivity before a player stops counting as active
#define SEEDING_SESSION_GAP 15			// minutes away before a player's play session starts over
#define SEEDING_STEP_SIZE 5				// population steps come every this many players, plus the target itself
#define SEEDING_STEP_HOLD 5				// minutes the population must stay at a step before it pays out
#define SEEDING_STEP_PRESENCE 20		// minutes a player must have played this session to share a step bonus
#define SEEDING_STEP_BONUS 15			// credits for each step below the target
#define SEEDING_TARGET_BONUS 60			// credits for the target step

// Perks sold in the Overtime Credits window (see seeding_offers in code/modules/seeding/shop.dm)
#define SEEDING_PERK_PRIORITY "priority"
#define SEEDING_PERK_RESPAWN "respawn"
#define SEEDING_PERK_ANTAG "antag"
#define SEEDING_PERK_CASH "cash"
#define SEEDING_CASH_AMOUNT 500		// dollars the cash perk pays into the buyer's bank account

#define SEEDING_NOW_MINUTES round(world.realtime / 600)
