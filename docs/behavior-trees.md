# Behavior trees: the simple-animal AI

This page describes the behavior-tree AI that drives vgstation's simple animals
and complex (jungle) animals. It covers what the system does, how a decision runs,
what is migrated, how to debug it, and where to extend it. For a hands-on
contributor guide see [behavior-trees-guide.md](behavior-trees-guide.md); for the
exhaustive implementation notes see
[`code/datums/ai/README.md`](../code/datums/ai/README.md).

## Why behavior trees

The old simple-animal AI was a single `Life()` state machine per mob family:
target acquisition, stance changes, movement and attacks shared the same variables
and the same proc. That made every mob override a copy of the decision logic, and
it made simple changes (keep distance, flee, use an ability) hard to compose.

The port replaces that **decision layer** with a small reusable engine:

- **Composable AI.** A tree is data: a sequence, a selector, a decorator and a few
  leaves. Adding a behavior means composing nodes, not editing `Life()`.
- **Predictable reactivity.** The plan re-evaluates on every controller tick, so a
  provoked mob reacts on the next tick instead of holding a blocking wait.
- **One implementation.** Target acquisition, movement and attacks have one owner
  and one set of hooks for every migrated mob.
- **Testable.** The engine has in-repo unit tests, and leaves are small enough to
  test directly.

The port does **not** change health, speech, atmos, reagents, butchering, spells,
vending or any other non-decision gameplay. Only the per-tick decisions moved.

## What is migrated

Every simple animal that makes a decision is on a tree. That includes:

- **All `/hostile` mobs**, installed lazily on the first `Life()` tick: melee
  combat, retaliators (`enemies` list), ranged/keep-distance mobs (including
  `minimum_distance` chase and dynamic `retreat_distance`), humanoids
  (melee/gunner variants), fleeing-when-hurt mobs, hazard avoidance, idle-work
  mobs (nest dragging, egg laying, evolution, burrowing) and the special families
  (nurse spider cocoons, queen roach eggs, gourmonger, hex, mining drone, bee
  swarm, SCP-173, mimic, deer, frog, arcane golem, corgi, parrot, cat, mouse,
  spiderling, grue, hog, wendigo/wolf).
- **Non-hostile idle mobs**: cows, chickens, penguins, rabbits, pet slimes,
  roaches, crickets, snails, pollywogs, holograms, puddi, wild capybara, the chick
  (while it grows into the tree-driven chicken), the hamster (its treadmill is a
  tree branch and it idles like a pet off the wheel) and the rest of the shared
  idle families.
- **Complex animals** (jungle bears, crocodiles, dinosaurs, frogs, gorillas,
  panthers, parrots, capybaras): the old state machine is gone; retaliation,
  hunger, territorial defense, fleeing, special flavor and idle are tree branches.

**Not migrated on purpose:** player-controlled or event-driven mobs with no
decision tick — borers, cult constructs, shades, the vox armalis, the spiderbot,
dracson, the anchored Spessmart robots, bait, meat blobs and eggs.
Their behavior lives in client verbs, `Crossed`/`attackby` hooks or scripted
`Life()` bodies, not in a decision loop.

## How a decision runs

### The controller

Each pawn owns a `/datum/ai_controller`. The controller holds:

- the **blackboard** (`alist`) — the data leaves exchange, including `BB_TARGET`
  (`"target"`), `BB_MY_PAWN` and mob-specific keys;
- the **resolved tree** (`behavior_nodes`) and the movement adapter
  (`ai_movement`);
- the **status** (`AI_STATUS_ON`, `AI_STATUS_OFF`) and the
  time bookkeeping (`seconds_per_tick`, `last_bt_tick`).

`SelectBehaviors(seconds_per_tick)` ticks the roots until one returns running. A
tick that finds `BT_RUNNING` keeps that branch; the next tick starts from the
root again, so higher-priority branches can preempt naturally.

### Subsystems and rates

| subsystem | rate | purpose |
|---|---|---|
| `SSai_controllers` | 0.25 s (`SS_WAIT_AI_CONTROLLERS`, tgstation's rate) | decisions (`AI_STATUS_ON`) |
| `SSai_movement` | every world tick | steps movement paths at the legacy walk rate |

The controller plans on every pass, as in tgstation; nothing paces a tree at
the old 2 s `Life()` rate. Leaves are written against elapsed time instead:
timers hold deciseconds and advance by `seconds_per_tick SECONDS`, chances are
"X percent per N seconds" (`SPT_PROB_PER()`), and actions with a rate (a
random step every `turns_per_move` x 2 s, one attack every 2 s) use a
`/datum/ai_interval`, which banks elapsed time and carries the remainder, or a
`world.time` deadline allowed through `AI_PASS_SLACK` (half a pass) early.
Searches (`view()`, `ohearers()`, client loops, path rebuilds) run at most once
per `AI_SCAN_INTERVAL` (1 s) per leaf, so the short pass does not multiply them.

Random wandering is the tree's job: `set_ai_tree()` gives every simple animal
the `wander` leaf as a second root. It honours the legacy `wander` and
`stop_automated_movement` flags, waits while the controller has a target, and
steps at the pawn's pre-port rate; `simple_animal/Life()` only wanders mobs
without a controller. Bees, complex animals and the rampaging hog take that
step themselves in `ai_action_due()`, before the action of each 2 s interval.

`SSai_controllers` keeps controllers in **per-z buckets** and skips z
levels without a client (nobody can see them act), adopts controllers created
before the subsystem starts, and moves a controller when its pawn changes z. On a
watched z, pawns floating in the base `/area` (space) are skipped unless a client
is nearby; stations and ruins always tick. This is why mobs look frozen in the
lobby: the lobby mob is on z = 0.

### Lifecycle

1. **Install.** The controller is created in `New()` (idle/custom trees) or
   lazily on the first `Life()` tick by `use_hostile_tree()` (all hostiles). The
   tree is built from a descriptor list and finalized.
2. **Sentience.** A client turns the AI off (`/event/living_login`); logging out
   resumes it unless the pawn is dead. This is how players take over pets and
   possessing mobs.
3. **Death.** `/event/death` and a death safety net in `SelectBehaviors()` switch
   the controller off; `Destroy()` deletes the controller and the movement
   adapter, and the movement ticker drops the pawn.
4. **Status routing.** `set_ai_status()` moves the controller between the two
   subsystems, or off.

### The blackboard

Leaves never rely on hidden state: they read and write the blackboard. The
controller's `find_target_now()` runs the tree's acquisition leaf once for legacy
code that needs an immediate answer (for example `FindTarget()` in spells or
`GiveTarget()` callers). `GiveTarget(target)` writes `BB_TARGET` (and
`pending_ai_target` for minions spawned before their controller), `LoseTarget()`
clears it.

## Building blocks

### Nodes and descriptors

A tree is a list:

```dm
list(
	BT_DESC_TYPE = /datum/bt_node/composite/selector,
	BT_DESC_CHILDREN = list(
		list(BT_DESC_TYPE = /datum/bt_node/ai_behavior/acquire_target),
		list(BT_DESC_TYPE = /datum/bt_node/ai_behavior/attack_target),
	),
)
```

`BT_DESC_TYPE` is a typepath, `BT_DESC_CHILDREN` the children list, and any extra
key is assigned to a same-named node variable by `configure()`. Leaves return one
of the `AI_BEHAVIOR_*` flags from `perform()`.

### Composites and decorators

| type | behavior |
|---|---|
| `composite/sequence` | runs children in order; fails on the first failure |
| `composite/selector` | runs children in order; stops at the first success |
| `composite/subplan` | a resumable sub-plan (success/failure policies) |
| `composite/parallel` | ticks children together (success/failure policies) |
| `decorator/bb_key_exists` / `bb_key_equals` / `bb_key_greater` | blackboard gates |
| `decorator/pawn_health_below` | health threshold, with observer abort |
| `decorator/override_id_set` | runtime subtree override slot gate |

Decorators wrap **exactly one** child: put the child inside the decorator's
`BT_DESC_CHILDREN`. A decorator listed next to its child is childless and fails
every tick.

### Leaves

Leaves are `/datum/bt_node/ai_behavior` subtypes with a `setup()` / `perform()` /
`finish_action()` lifecycle. `setup()` runs once when the leaf first activates;
`perform()` runs each tick while it is running; `finish_action()` runs on success,
failure or cancellation. `time_between_perform` (or `AI_BEHAVIOR_DELAY`) keeps a
slow action at its legacy cadence; `async_perform()` is the only place that may
sleep. Existing leaves include acquire/move/attack/flee/retreat, hunt, follow,
fetch food, wander, wait, idle, idle work, speak, abilities, smash and
blackboard get/set/clear. Ranged mobs chase to their `minimum_distance` instead
of holding position.

### Target sources

`acquire_target` asks a `/datum/target_source` for candidates and a pick:

- `find_targets(controller, pawn, search_range)` — candidates in range;
- `pick_target(controller, pawn, candidates)` — closest by default; `enemies`
  uses the legacy fuzzy rules; `wounded` picks the weakest;
- `is_reachable_target()` — still on a turf and in range (the legacy
  `ListTargets()` gate, cheaply);
- `is_valid_target()` — still worth chasing (faction, stat, anger, etc.).

Built-in sources: `enemies`, `enemies/wounded`, `enemies/retaliate`, `prey`
(a specific mob type, bypassing `CanAttack` for friendly hunters), `food`
(loose/held snacks), `pointer` (the corgi's finger), `wires` (mice chewing
cables), plus bespoke ones (hog food, gourmonger sniff, mimic).

### Abilities

`/datum/ai_ability` is a reusable action with `can_use()` and `perform()`, started
by the `use_ability` leaf. Built-ins: `ranged_attack` (wraps the legacy
`OpenFire`/`ranged_cooldown` and keeps `ranged_mode()` overrides working) and
`charge` (closes two tiles). Abilities must not sleep; windups belong in a leaf.

### Movement

Leaves start or refresh a path; they never step the pawn:

```dm
if(controller.ai_movement.needs_repath(controller, target))
	controller.ai_movement.start_moving_towards(controller, target, max_distance)
```

`SSai_movement` takes at most **one tile per world tick** at the legacy rate
(`move_to_delay` world ticks). Short unobstructed chases use a cardinal
straight-line route; only obstructed routes call `get_path_to()`. A failed step
drops the path and sets `take_blocked()`, which lets the tree fall through to
`smash_surroundings` instead of retrying a wall forever. When the pathfinder
cache is busy, the adapter queues the real path on `SSpathfinder` and takes a
greedy step meanwhile, so the planning tick never sleeps.

## The target lifecycle and the legacy bridge

- `CanAttack()` and `isValidTarget()` remain the vg-specific predicates: factions,
  `attack_same`, `friendly_fire`, `stat_attack`/`stat_exclusive`, `search_objects`
  and wanted objects, invulnerable/MoMMI exclusions. The enemy source uses them.
- Acquiring a target calls `Aggro()`; losing it calls `ai_target_lost()`. Mobs use
  `ai_target_acquired()` for flavor that used to live in `FindTarget()` overrides.
  Dropping a target also calls `LoseAggro()`, which clears
  `stop_automated_movement` as before, so the idle wander resumes.
- `attack_target` bridges to the legacy `AttackingTarget()` (queen roach eggs,
  flying skull animation, spider venom), and `GiveTarget()`/`LoseTarget()` keep
  working for spells and aggro propagation.
- Damage is a transition: `adjustBruteLoss()` drops object targets, suspends
  `search_objects`, aggros tree pawns and immediately acquires a target (object
  searchers wait for the next tick); acquisition restores object searching when
  nothing is left.

## Complex animals

`/mob/living/simple_animal/complex` runs `bt_complex_tree()`, a selector with one
branch per behavior:

1. **retaliation** — `revenge_target` set by `attack_hand`, `assaulted_by`,
   `unarmed_attacked` and beartraps (with pack rally);
2. **hunger** — `pick_food_target()` keeps the legacy food ranking (size,
   poison, kin, corpses, plants, nutrition thresholds) and eats on contact;
3. **territorial defense** — a trespasser within 5 tiles of `territory`, dropped
   at 10;
4. **fleeing** — a hook-set `flee_target` or `determine_isthreat()`;
5. **special flavor** — `complex_special_action()` (parrot perch, dinosaur stomp,
   capybara rest);
6. **idle** — `complex_idle_action()` sounds, territory drift and wander.

Each branch owns its target and returns running while engaged, which preserves
the old priority (retaliation > hunger > territory > fear > special > idle)
without a `behavior_state` variable. Subtypes extend `complex_idle_action()`,
`complex_special_action()`, `complex_flee_tick()` and `complex_revenge_tick()`,
which all receive `seconds_per_tick`. Attacks, bites and idle wander goals
happen every 2 s on the pass `ai_action_due()` reports, after that interval's
random wander step, the order the old `Life()` had.

## Debugging

- **View Behavior Tree** (admin `Debug` verb) renders the resolved tree, the
  blackboard and live node status. It opens on your current mob, or asks for one
  in view with a controller.
- **MC tab**: the AI subsystems report `AI:[count]|Cost:…|Avg:…|Worst:…` and the
  movement subsystem reports the number of moving controllers.
- **Unit tests**: `code/modules/unit_tests/behavior_trees.dm` pins the state
  ownership invariants (contained targets, damage transitions, cocoon nesting,
  movement cadence, direct path, path reuse, pacify aura, idle walkers) and the
  legacy bridges (GiveTarget/LoseTarget, pack target propagation, mobcapsule
  capture/release, lazarus revive, vision-range acquisition, wander flags).
- **Compiled trees**: `python tools/behavior_tree/bt_compiler.py --repo . --strict
  --check` validates `trees/*.bt.json` and catches stale compiled output.

## Performance

The same hostile workload (60 hostiles + 12 durable humans, 50 rounds modelled as
`Life()` + two `SelectBehaviors()` per round) went from **5.81 s to 0.89 s**
median on a fresh world, about **6.6x faster**; per mob per 2 s, 1.94 ms → 0.30 ms.
The per-proc profile shows the legacy target scan disappearing (`CanAttack` calls
280k → 14k, `FindTarget`/`ListTargets`/`isValidTarget` gone), A* essentially off
the path (4 searches per 12 s instead of 851), and the per-tick pacify scan
becoming a registry check (`is_pacified` 365 ms → 19 ms; `isDead` calls 163k →
3.3k).

The rules that keep it fast:

- **The plan tick never sleeps.** Pathfinding slots, `do_after` and anything that
  waits belong to subsystems or `async_perform()`.
- **Movement is a ticker.** Never spend multiple steps inside one planning tick;
  that is a teleport to every observer.
- **Target acquisition is the only scan**, and each acquire leaf searches at
  most once per `AI_SCAN_INTERVAL` while it has no target, however short the
  controller pass. Path rebuilds and the pacify-aura check have the same budget.
- **Aura and other global scans are gated** by cheap registries.

## Deliberate deviations from tgstation

- vg has no DCS signals. Observer aborts use polling (`polling_observers`) and
  sentience uses vg's `/event/living_login` / `/event/logout`.
- Two controller subsystems with per-z buckets and a client gate, instead of one
  global controller list.
- Movement is vg's `get_path_to()` (JPS) plus a straight-line fast path, stepped
  by a ticker subsystem, not tg's cell-tracker/Move loop.
- Target sources are polled, not event driven.
- Abilities run synchronously and must not sleep.
- Async actions cannot interrupt a `do_after` already in progress; cancellation
  only invalidates the result, so the side effect may still land.

## Known limitations

- Ambient speech and emotes still run from the base `Life()` tick via
  `handle_automated_speech()`; they are flavor, not decisions.
- Player-controlled/no-AI mobs stay out of scope (borers, constructs, shade,
  spiderbot, vox armalis, dracson, anchored robots, grue egg).
- Non-complex predators keep their type-based prey source (the cat hunts mice
  with `target_source/prey`); extending the complex food ranking to pets and
  giving them a hunger model is follow-up work.
- JSON subtrees are expanded inline; runtime override slots are not reachable
  through the compiler yet.
- Async cancellation cannot stop an in-flight legacy `do_after`.

## Where the code lives

| path | contents |
|---|---|
| `__DEFINES/behavior_trees.dm` | statuses, descriptor keys, AI statuses, blackboard keys |
| `code/datums/ai/` | node base, composites, decorators, subtrees, leaves, controller, movement, target sources, abilities, viewer |
| `code/datums/ai/trees/`, `compiled/` | `.bt.json` sources and committed compiled trees |
| `code/controllers/subsystem/ai_controllers.dm` | decision subsystems, z buckets, telemetry |
| `code/controllers/subsystem/ai_movement.dm` | the movement ticker |
| `code/controllers/subsystem/pathfinder.dm` | async path requests |
| `tools/behavior_tree/bt_compiler.py` | tree compiler and `--check` |
| `code/modules/unit_tests/behavior_trees.dm` | state-ownership and engine tests |
| `code/modules/admin/verbs/behavior_trees.dm` | the **View Behavior Tree** verb |

## Further reading

- [Contributor guide](behavior-trees-guide.md) — add mobs, leaves, sources and
  abilities, with testing and pitfalls.
- [`code/datums/ai/README.md`](../code/datums/ai/README.md) — full port log,
  per-mob migration notes and the state-ownership contract.
