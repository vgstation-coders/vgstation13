// Behavior tree statuses, node types and policies.
// Ported from tgstation/tgstation (code/__DEFINES/ai/behavior_trees.dm).
// See code/datums/ai/README.md.

// BT node return values
/// Node completed its goal and succeeded.
#define BT_SUCCESS 1
/// Node failed.
#define BT_FAILURE 2
/// Node has an action running.
#define BT_RUNNING 3

// Parallel node completion policies (mutually exclusive per axis)
/// Parallel succeeds when child 1 succeeds (default).
#define BT_PARALLEL_SUCCESS_CHILD_ONE 0
/// Parallel succeeds only when all children succeed.
#define BT_PARALLEL_SUCCESS_ALL 1
/// Parallel fails when child 1 fails (default).
#define BT_PARALLEL_FAILURE_CHILD_ONE 0
/// Parallel fails when any child fails.
#define BT_PARALLEL_FAILURE_ANY 1

/// Subplan propagates BT_SUCCESS when all children succeed (default).
#define BT_SUBPLAN_SUCCEED_ON_SUCCESS 0
/// Subplan resets and loops (returns BT_RUNNING) when all children succeed.
#define BT_SUBPLAN_LOOP_ON_SUCCESS 1
/// Subplan propagates BT_FAILURE when a child fails (default).
#define BT_SUBPLAN_FAIL_ON_FAILURE 0
/// Subplan resets and loops (returns BT_RUNNING) when a child fails.
#define BT_SUBPLAN_LOOP_ON_FAILURE 1

/// No observer abort registered.
#define BT_ABORT_NONE 0
/// Abort this branch when the watched condition becomes FALSE.
#define BT_ABORT_SELF (1<<0)
/// Abort lower-priority running behaviors when the watched condition becomes TRUE.
#define BT_ABORT_LOWER_PRIORITY (1<<1)
/// Both BT_ABORT_SELF and BT_ABORT_LOWER_PRIORITY.
#define BT_ABORT_BOTH (BT_ABORT_SELF | BT_ABORT_LOWER_PRIORITY)

// Keys used by behavior tree descriptors/JSON.
/// Key storing the node typepath in a descriptor list.
#define BT_DESC_TYPE "type"
/// Key storing the children list in a descriptor list.
#define BT_DESC_CHILDREN "children"
/// Key storing the override slot ID in a subtree descriptor.
#define BT_DESC_OVERRIDE_ID "override_id"

/// Resolves the compiled JSON path from a behavior tree's source JSON path.
/// Compiled trees are committed under code/datums/ai/compiled/ and produced by
/// tools/behavior_tree/bt_compiler.py.
#define BT_COMPILED_PATH(json_path) (replacetext("code/datums/ai/compiled/" + json_path, ".json", ".compiled.json"))

// Return flags for ai_behavior/perform().
/// Update this behavior's cooldown.
#define AI_BEHAVIOR_DELAY (1<<0)
/// Finish the behavior successfully.
#define AI_BEHAVIOR_SUCCEEDED (1<<1)
/// Finish the behavior unsuccessfully.
#define AI_BEHAVIOR_FAILED (1<<2)
/// Performed to completion without returning a terminal flag.
#define AI_BEHAVIOR_INSTANT 0
/// perform() handed off to a background action (async_perform); the leaf keeps
/// returning RUNNING until the background action reports back.
#define AI_BEHAVIOR_ASYNC (1<<3)

// AI controller status. Controllers in AI_STATUS_OFF are not ticked.
#define AI_STATUS_ON "ai_on"
#define AI_STATUS_OFF "ai_off"

// Minimal blackboard keys used by the controller and the starter behaviors.
#define BB_MY_PAWN "my_pawn"
#define BB_TARGET "target"
/// Set by the deer spook handling; the deer tree flees while this key exists.
#define BB_SPOOKED "spooked"
/// world.time of the next melee attack. Shared by every attack_target leaf of a
/// tree, so switching branches cannot attack twice inside one cooldown.
#define BB_NEXT_ATTACK_TIME "next_attack_time"

/// Target-search radius for tree pawns that have no legacy vision_range to inherit.
#define BT_DEFAULT_SEARCH_RANGE 7
/// Target-search radius for the hunting branch (cats and other small predators).
#define BT_HUNT_SEARCH_RANGE 4
/// Target-search radius for the pet fetch/forage branches (corgi, mouse).
#define BT_FETCH_SEARCH_RANGE 5
/// Default fraction of max health below which pawn_health_below fires.
#define BT_DEFAULT_HEALTH_THRESHOLD 0.3
/// Minimum seconds a delayed controller pass may report.
#define AI_MIN_SECONDS_PER_TICK 0.1
/// Fallback step delay (deciseconds) for a tree pawn with no legacy walk delay.
#define AI_DEFAULT_MOVE_DELAY 5
/// Default max path cost for movement behaviors.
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
/// Maximum distance covered by the cheap straight-line route. A short chase in an
/// open room is just a handful of LinkBlockedWithAccess() checks; anything with
/// an obstacle falls back to the real A* search.
#define AI_DIRECT_PATH_RANGE 12
/// How close (tiles) a melee chase must be to its target before a blocked step
/// slides around the crowd towards a free side of the target instead of
/// dropping the route (/datum/ai_movement/basic/proc/crowd_step()).
#define AI_CROWD_STEP_RANGE 3

// AI controller / hostile behavior tuning.
/// How close a client must be for a pawn floating in space to keep planning.
#define AI_NEARBY_CLIENT_RANGE 12
/// Chance (percent) a hostile retargets on damage instead of keeping its target.
#define HOSTILE_DAMAGE_RETARGET_CHANCE 25
/// Radius the hog food branch scans; matches the legacy default food_search_radius.
#define HOG_FOOD_SEARCH_RANGE 7
/// The gourmonger smells food across most of a screen before charging it.
#define GOURMONGER_SNIFF_RANGE 50
/// How long a target the parrot could not reach is skipped by the item search.
#define PARROT_UNREACHABLE_COOLDOWN 30 SECONDS

// Feral grey behavior tuning.
#define GREY_GRENADIER_FIRE_DISTANCE 6
#define GREY_GRENADIER_RELOAD_DISTANCE 9
#define GREY_GRENADIER_RELOAD_TIME 8 SECONDS
#define GREY_HEAVY_SHIELD_HEALTH 150
#define GREY_SPACE_RANGED_FIRE_DISTANCE 5
#define GREY_SPACE_RANGED_DEFENSIVE_DISTANCE 8
#define GREY_SPACE_RANGED_DEFENSIVE_HEALTH 70
#define GREY_LEADER_FIRE_DISTANCE 8
#define GREY_LEADER_AGGRESSIVE_DISTANCE 2

// Leaves run on every controller pass (SS_WAIT_AI_CONTROLLERS) and are written
// against elapsed time, as in tgstation: timers hold deciseconds and advance by
// `seconds_per_tick SECONDS`, chances roll with SPT_PROB()/SPT_PROB_PER(), and
// actions with a rate (a step every few seconds, an attack every 2 s) use a
// /datum/ai_interval or a world.time deadline with AI_PASS_SLACK.
/// Half a controller pass. A world.time deadline checked once per pass is
/// overshot by up to a pass; deadlines that must keep an exact rate (one attack
/// per 2 s) are allowed through this much early, so they land on the pass
/// nearest the deadline instead of always the one after it.
#define AI_PASS_SLACK (SS_WAIT_AI_CONTROLLERS / 2)
/// Minimum time between two searches (view(), oview(), ohearers(), client
/// loops) by one leaf, and between two path rebuilds of one walker. The 1 s
/// planning tick the port started with set this budget; a 0.25 s pass must not
/// search four times as often.
#define AI_SCAN_INTERVAL (1 SECONDS)
/// How often a tree's single target finder runs (tgstation's
/// BASIC_MOB_FIND_TARGET_RATE): the repeat delay of the finder parallel built by
/// bt_with_target_finder(). The old Life() searched once per 2 s tick.
#define BT_FIND_TARGET_RATE AI_SCAN_INTERVAL
/// A controller that is on but was not passed for this long is stalled
/// (/datum/ai_controller/proc/is_stalled()): the idle schedule never waits
/// longer than AI_ACTION_INTERVAL between two passes.
#define AI_STALLED_AFTER (10 SECONDS)
/// Mobs whose whole AI ran in the 2 s Life() tick before the port (bees, complex
/// animals, the rampaging hog) act on this rhythm: one attack, bite, sting or
/// dash per interval, with the random wander step taken first. See
/// /mob/living/simple_animal/proc/ai_action_due().
#define AI_ACTION_INTERVAL (2 SECONDS)
