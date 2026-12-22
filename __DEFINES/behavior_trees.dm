// Ported from tgstation/tgstation (code/__DEFINES/ai/behavior_trees.dm).

#define BT_SUCCESS 1
#define BT_FAILURE 2
#define BT_RUNNING 3

#define BT_PARALLEL_SUCCESS_CHILD_ONE 0
#define BT_PARALLEL_SUCCESS_ALL 1
#define BT_PARALLEL_FAILURE_CHILD_ONE 0
#define BT_PARALLEL_FAILURE_ANY 1

#define BT_SUBPLAN_SUCCEED_ON_SUCCESS 0
/// Subplan resets and loops (returns BT_RUNNING) when all children succeed.
#define BT_SUBPLAN_LOOP_ON_SUCCESS 1
#define BT_SUBPLAN_FAIL_ON_FAILURE 0
/// Subplan resets and loops (returns BT_RUNNING) when a child fails.
#define BT_SUBPLAN_LOOP_ON_FAILURE 1

#define BT_ABORT_NONE 0
#define BT_ABORT_SELF (1<<0)
#define BT_ABORT_LOWER_PRIORITY (1<<1)
#define BT_ABORT_BOTH (BT_ABORT_SELF | BT_ABORT_LOWER_PRIORITY)

#define BT_DESC_TYPE "type"
#define BT_DESC_CHILDREN "children"
#define BT_DESC_OVERRIDE_ID "override_id"

/// Compiled trees are produced by tools/behavior_tree/bt_compiler.py.
#define BT_COMPILED_PATH(json_path) (replacetext("code/datums/ai/compiled/" + json_path, ".json", ".compiled.json"))

#define AI_BEHAVIOR_DELAY (1<<0)
#define AI_BEHAVIOR_SUCCEEDED (1<<1)
#define AI_BEHAVIOR_FAILED (1<<2)
#define AI_BEHAVIOR_INSTANT 0
/// perform() handed off to async_perform(); the leaf stays RUNNING until it reports back.
#define AI_BEHAVIOR_ASYNC (1<<3)

#define AI_STATUS_ON "ai_on"
#define AI_STATUS_OFF "ai_off"

#define BB_MY_PAWN "my_pawn"
#define BB_TARGET "target"
/// Set by the deer spook handling; the deer tree flees while this key exists.
#define BB_SPOOKED "spooked"
/// world.time of the next melee attack. Shared by every attack_target leaf of a
/// tree, so switching branches cannot attack twice inside one cooldown.
#define BB_NEXT_ATTACK_TIME "next_attack_time"
/// Whether a keep-distance pawn is backing off, from which threat, and until when that holds.
#define BB_RETREATING "retreating"
#define BB_RETREAT_THREAT "retreat_threat"
#define BB_RETREAT_RECHECK "retreat_recheck"
/// The goal the last route search failed for, and when to search for it again.
#define BB_PATH_FAILED_GOAL "path_failed_goal"
#define BB_PATH_RETRY_AT "path_retry_at"

#define BT_DEFAULT_SEARCH_RANGE 7
#define BT_HUNT_SEARCH_RANGE 4
#define BT_CAT_HUNT_SEARCH_RANGE 3
#define BT_FETCH_SEARCH_RANGE 5
/// How long a corgi keeps wanting the snack it barked at.
#define BT_CORGI_POINTED_FOOD_TIME (30 SECONDS)
#define BT_DEFAULT_HEALTH_THRESHOLD 0.3
/// Minimum seconds a delayed controller pass may report.
#define AI_MIN_SECONDS_PER_TICK 0.1
/// Default delay between steps, in deciseconds.
#define AI_DEFAULT_MOVE_DELAY 5
#define AI_DEFAULT_PATH_RANGE 30
/// A roam plan looks no farther than the steps the pawn takes before its next
/// 2 s roam goal (AI_ACTION_INTERVAL / step delay) plus this margin...
#define AI_ROAM_RANGE_MARGIN 0
/// ...and at least / at most this many tiles.
#define AI_ROAM_RANGE_MIN 4
#define AI_ROAM_RANGE_MAX 10
/// Node cap of a roam search, run within the pass (best effort: the path to the
/// closest tile found).
#define AI_ROAM_SEARCH_NODES 8
/// A straggler's detour search towards a far roam goal: path length limit, node
/// cap (spread over the movement ticker), and how far a later roam goal may be
/// from it for the detour to be kept (at least; half the pawn's distance to the
/// goal when that is more).
#define AI_ROAM_DETOUR_RANGE 40
#define AI_ROAM_DETOUR_NODES 200
#define AI_ROAM_DETOUR_KEEP 8
/// After a detour search that found nothing to walk, no new one for this long.
#define AI_ROAM_DETOUR_COOLDOWN (10 SECONDS)
/// A detour step blocked (another mob in the way) is tried again up to this
/// many times in a row before the detour is dropped.
#define AI_ROAM_DETOUR_BLOCKED_STEPS 8
/// Jump scans of a detour search stop after this many tiles (/datum/pathfind
/// scan_cap): a node then costs at most about 0.3 ms on open ground, instead of
/// 5 ms for scans that run to the search range.
#define AI_ROAM_DETOUR_SCAN 8
/// A finished detour is joined from where the pawn stands (it may have taken
/// wander steps meanwhile): by a straight line to one of the path's first
/// AI_ROAM_DETOUR_JOIN tiles at most AI_ROAM_DETOUR_JOIN_GAP tiles away.
#define AI_ROAM_DETOUR_JOIN 8
#define AI_ROAM_DETOUR_JOIN_GAP 3
/// Per world tick the movement ticker gives the oldest detour search this many
/// nodes, then spends up to AI_ROAM_SEARCH_TICK_MS milliseconds in all on the
/// searches, oldest first.
#define AI_ROAM_SEARCH_TICK_NODES 4
#define AI_ROAM_SEARCH_TICK_MS 1
/// Longest route the cheap straight-line check covers before falling back to A*.
#define AI_DIRECT_PATH_RANGE 12
/// No new route search for a goal this long after one failed. Legacy ran one to
/// three searches every two blocked steps; this is one per goal in 3 s, and it
/// still retries inside the 4 s a default hostile stays interested.
#define AI_PATH_RETRY_DELAY (3 SECONDS)
/// How close (tiles) a melee chase must be to its target before a blocked step
/// slides around the crowd towards a free side of the target instead of
/// dropping the route (/datum/ai_movement/basic/proc/crowd_step()).
#define AI_CROWD_STEP_RANGE 3

#define AI_NEARBY_CLIENT_RANGE 12
/// Chance (percent) a hostile retargets on damage instead of keeping its target.
#define HOSTILE_DAMAGE_RETARGET_CHANCE 25
#define HOG_FOOD_SEARCH_RANGE 7
#define GOURMONGER_SNIFF_RANGE 50
#define PARROT_UNREACHABLE_COOLDOWN 30 SECONDS

#define GREY_GRENADIER_FIRE_DISTANCE 6
#define GREY_GRENADIER_RELOAD_DISTANCE 9
#define GREY_GRENADIER_RELOAD_TIME 8 SECONDS
#define GREY_HEAVY_SHIELD_HEALTH 150
#define GREY_SPACE_RANGED_FIRE_DISTANCE 5
#define GREY_SPACE_RANGED_DEFENSIVE_DISTANCE 8
#define GREY_SPACE_RANGED_DEFENSIVE_HEALTH 70
#define GREY_LEADER_FIRE_DISTANCE 8
#define GREY_LEADER_AGGRESSIVE_DISTANCE 2

// Use seconds_per_tick to keep actions at the same pace when updates vary. Use
// SPT_PROB_PER() for chances over time and /datum/ai_interval for repeated
// actions.
/// Half a controller pass. A world.time deadline checked once per pass is
/// overshot by up to a pass; deadlines that must keep an exact rate (one attack
/// per 2 s) are allowed through this much early, so they land on the pass
/// nearest the deadline instead of always the one after it.
#define AI_PASS_SLACK (SS_WAIT_AI_CONTROLLERS / 2)
/// Limit costly searches and path rebuilds to once a second per search or route.
#define AI_SCAN_INTERVAL (1 SECONDS)
/// The interval comes from tgstation's BASIC_MOB_FIND_TARGET_RATE.
#define BT_FIND_TARGET_RATE AI_SCAN_INTERVAL
/// A controller that is on but was not passed for this long is stalled
/// (/datum/ai_controller/proc/is_stalled()): the idle schedule never waits
/// longer than AI_ACTION_INTERVAL between two passes.
#define AI_STALLED_AFTER (10 SECONDS)
#define AI_ACTION_INTERVAL (2 SECONDS)
