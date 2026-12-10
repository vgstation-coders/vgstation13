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
/// Fallback move_to_delay when a pawn has none, in world ticks.
#define AI_DEFAULT_MOVE_DELAY 5
/// Default max path cost for movement behaviors.
#define AI_DEFAULT_PATH_RANGE 30
/// Maximum distance covered by the cheap straight-line route. A short chase in an
/// open room is just a handful of LinkBlockedWithAccess() checks; anything with
/// an obstacle falls back to the real A* search.
#define AI_DIRECT_PATH_RANGE 12
/// Sub-tick epsilon for the movement step scheduler.
#define AI_STEP_TIME_EPSILON 0.001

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
