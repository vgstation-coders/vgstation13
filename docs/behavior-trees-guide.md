# Working with the behavior tree AI

A practical guide for adding mobs, behaviors, target sources and abilities. Read
[behavior-trees.md](behavior-trees.md) first for the system overview, and keep
[`code/datums/ai/README.md`](../code/datums/ai/README.md) open for the full
contract and the per-mob migration notes.

## The three rules

Every bug in the port so far came from breaking one of these:

1. **One decision layer.** A migrated pawn must not also run its old `Life()`
   target/move/attack code. When you install a tree, the legacy acquisition and
   movement must be off (the installers do this for you).
2. **One movement system.** A migrated pawn moves through
   `controller.ai_movement` only. Do not call `walk_to()`/`walk()` from a leaf or
   from `Life()` for the same mob.
3. **The blackboard is the target.** `target`, `stance` and `search_objects`
   remain compatibility fields for `AttackingTarget()` and non-migrated subtypes;
   the tree reads and writes `BB_TARGET` and its own keys.

## I want to…

| goal | start here |
|---|---|
| make a hostile mob use the default combat AI | nothing — `use_hostile_tree()` installs it on the first `Life()` tick |
| give a hostile a custom tree | `use_hostile_tree(bt_my_tree())` in `New()` |
| make a passive mob wander/rest | `use_idle_tree(bt_idle_tree())` in `New()` |
| make a pet hunt something | `bt_hunting_idle_tree(/mob/path)` + `ai_hunt_kill()` |
| add a reusable action | write a leaf (`/datum/bt_node/ai_behavior/...`) |
| add “pick a different target” | write a `/datum/target_source/...` |
| add a cooldown action (shot, charge) | write a `/datum/ai_ability/...` |
| change how a mob moves | configure `move_to_delay`/`movespeed`, not the leaf |
| debug a mob | admin **View Behavior Tree**, then the MC tab |

## Add a mob

### Hostiles

Every `/mob/living/simple_animal/hostile` already gets a controller on its first
`Life()` tick: retaliators get the retaliate tree, ranged mobs (`ranged_mode()`)
the keep-distance tree, everything else the shared melee combat tree. **Do
nothing** unless the mob needs a custom tree.

A custom tree is installed in `New()`:

```dm
/mob/living/simple_animal/hostile/my_mob/New()
	..()
	use_hostile_tree(bt_my_mob_tree())
```

`use_hostile_tree(tree_type)` creates the controller, builds the tree and seeds
any `pending_ai_target` (minions that were given a target before their first
tick). It does **not** disable legacy speech, health or your subtype's `Life()`
flavor — only acquisition/movement/attacks are the tree's.

Add the tree factory next to the mob. Build it from the shared pieces so the
tree keeps tgstation's layout: your branches in the primary slot of
`bt_with_target_finder()`, the combat branch behind the combat gate, and **one**
finder on the side:

```dm
/proc/bt_my_mob_tree()
	return bt_with_target_finder(
		list(
			list(BT_DESC_TYPE = /datum/bt_node/ai_behavior/flee_hazard, hazard_type = /obj/structure/fire),
			bt_hostile_combat_branch(),	// or bt_target_gate(<your own branch>)
			bt_idle_tree(),
		),
		bt_target_finder(/datum/target_source/enemies),
	)
```

Rules for the shape:

- **Never put an `acquire_target` leaf in a branch.** The finder is the only node
  that searches; it runs on the side once a second (`BT_FIND_TARGET_RATE`, at a
  staggered phase) and only scans while no target is stored. Branches read
  `BB_TARGET` behind `bt_target_gate()`, which re-checks the target with the
  finder's rules and drops it (`ai_target_lost()`, `LoseAggro()`, walker
  stopped) once it is invalid.
- **One finder per kind of target.** A mob that looks for two kinds (the corgi:
  food and points; the mouse: food and cables; the hog: enemies and food) puts
  both finders in `bt_target_finders(list(...))`, tried in order on the side, and
  gives each branch `bt_target_gate(branch, source_type)` so it only takes the
  targets its finder found. Pass `preempt = TRUE` when the first kind should
  interrupt the second, as the old AI did (the hog drops its food for an enemy,
  the mouse a cable for food); leave it off when a started errand ran to its
  end (the corgi, the gourmonger). Check the old `Life()` before choosing.
- **Nothing ahead of `use_ability` may hold RUNNING.** In a ranged stance every
  walk must be non-blocking (`non_blocking = TRUE`, or a leaf that seeds the
  path and returns success), or the selector resumes at the walk and never
  re-checks the gun; `bt_ranged_combat_selector()` is built that way.
- **Do not embed a whole `bt_*_tree()` in a selector next to other target
  branches**: that adds a second finder. Use the branch builders
  (`bt_hostile_combat_branch()`, `bt_melee_combat_selector()`,
  `bt_ranged_combat_branch()`) inside your own primary list instead. Prefixing a
  full tree with leaves that always fail (the grey heavy's shield toggle) is
  fine.
- **Complex animals:** read the surroundings through `get_objects_in_view()`,
  walk to random roam goals with `ai_roam_to()` (real targets keep
  `ai_move_to()`), and call `ai_controller?.wake()` whenever code outside the
  animal's own pass sets `revenge_target`, `food_target`, `trespass_target`,
  `flee_target` or `special_mode`.
- **Idle mobs sleep between deadlines.** A finder tree with no target is
  passed only when a leaf asked for it (`controller.request_wake(time)`) or once
  a second. Code outside the tree that changes what the mob should do must go
  through `set_blackboard_key()`/`clear_blackboard_key()` or call
  `controller.wake()`, never write the blackboard directly; a new leaf with its
  own deadline that runs while idle should call `request_wake()` when it is not
  due yet.
- Gameplay code that needs a target now calls `controller.find_target_now()`;
  it runs the finder once without moving its slot.
- `unit_test_bt_check_finders()` in the unit tests checks the shape; add your
  tree to `behavior_tree_single_finder_per_tree`.

### Non-hostiles

```dm
/mob/living/simple_animal/my_pet/New()
	..()
	use_idle_tree(bt_idle_tree())
```

`use_idle_tree()` installs the idle tree. Random wandering belongs to the tree:
`set_ai_tree()` adds the `wander` leaf as the controller's second root, and
`simple_animal/Life()` no longer wanders a mob that has a controller. The leaf
keeps the pre-port contract: it steps once every `turns_per_move` x 2 s, only
while `wander` is set, `stop_automated_movement` is clear and the controller has
no target, through `take_wander_step()`, so a custom `wander_move()` override
(cricket chirps, snail trails, capybara rest) keeps working — but it must accept
the destination argument and forward to `..(dest)`. Keep the mob's pre-port
`wander`/`stop_automated_movement` values; toggle them at runtime as before.

Both helpers end in `set_ai_tree(tree)`, which creates the controller and
installs one tree. Call it directly for a mob whose tree does not need the
hostile selection (the deer, the nurse spider and the test guard do this); do
not repeat the `new`/`behavior_nodes`/`initialize_behavior_tree` block in
`New()`. Pass `wander_root = FALSE` only for a mob that takes its wander step
itself (`ai_action_due()`) or never had the base wander (SCP-173).

### Pets and hunters

The cat is the reference:

```dm
/mob/living/simple_animal/cat/New()
	..()
	use_idle_tree(bt_hunting_idle_tree(/mob/living/simple_animal/mouse))

/mob/living/simple_animal/cat/ai_hunt_kill(atom/target)
	if(istype(target, /mob/living/simple_animal/mouse))
		var/mob/living/simple_animal/mouse/M = target
		M.splat()
		visible_message("<span class='warning'>\The [name] splats \the [M]!</span>")
		return TRUE
	return ..()
```

`prey` sources bypass `CanAttack()` on purpose so a friendly mob can hunt food it
is not allowed to “attack”; the kill goes through `ai_hunt_kill()`.

### Complex animals

Use the branch hooks, not a new state machine. `complex_idle_action()` extends the
idle flavor, `complex_special_action()` runs a bespoke mode while
`special_mode` is set, `complex_flee_tick()` can forgive a threat, and
`complex_revenge_tick()` can give up a retaliation. If you need a new branch,
give it its own target variable and return running while engaged.

## Compose a tree

### Descriptor syntax

```dm
list(
	BT_DESC_TYPE = /datum/bt_node/composite/selector,
	BT_DESC_CHILDREN = list(
		list(BT_DESC_TYPE = /datum/bt_node/decorator/pawn_health_below,
			threshold = 0.3, observer_abort = BT_ABORT_SELF,
			BT_DESC_CHILDREN = list(
				list(BT_DESC_TYPE = /datum/bt_node/ai_behavior/flee_target, flee_distance = 6),
			)),
		list(BT_DESC_TYPE = /datum/bt_node/decorator/bb_key_exists/valid_target,
			BT_DESC_CHILDREN = list(
				list(BT_DESC_TYPE = /datum/bt_node/ai_behavior/attack_target),
			)),
		bt_idle_tree(),
	),
)
```

(That selector is the primary of a finder parallel; on its own it would never
get a target.) Any extra key is assigned to a same-named variable by `configure()`. Decorators
wrap **exactly one** child: put the child inside the decorator's
`BT_DESC_CHILDREN`, otherwise the decorator is childless and fails every tick.

### JSON trees and the compiler

Reusable trees can live in `code/datums/ai/trees/*.bt.json` and be compiled:

```json
{
  "type": "selector",
  "children": [
    {"type": "subtree", "subtree": "combat"},
    {"type": "wander"}
  ]
}
```

```sh
python tools/behavior_tree/bt_compiler.py --repo . --strict --check
```

The compiler resolves short node names against the scanned `/datum/bt_node`
declarations, expands subtrees inline and converts enum names to defines. Commit
both the source and `compiled/*.compiled.json`; `--check` fails on stale output.

The [BT/vg/](https://marketplace.visualstudio.com/items?itemName=jknpj.bt-vg)
editor for VS Code (`jknpj.bt-vg`, VSIX releases at
https://github.com/jknpj/bt-vg/releases) shows and edits these files as a tree.
A pull request that changes a tree gets a drawing of the change in the job
summary of its "Behavior tree diff" run, and as a comment once
`behavior_tree_diff_comment.yml` is on `Bleeding-Edge`.

## Write a behavior leaf

```dm
/datum/bt_node/ai_behavior/my_action
	var/target_key = BB_TARGET
	var/cooldown = 2 SECONDS
	var/next_action_time = 0

/datum/bt_node/ai_behavior/my_action/setup(datum/ai_controller/controller)
	var/atom/target = controller.blackboard[target_key]
	if(!target || QDELETED(target))
		return FALSE
	return get_dist(controller.pawn, target) <= 2

/datum/bt_node/ai_behavior/my_action/perform(seconds_per_tick, datum/ai_controller/controller)
	var/mob/living/pawn = controller.pawn
	var/atom/target = controller.blackboard[target_key]
	if(!target || QDELETED(target) || !pawn)
		return AI_BEHAVIOR_FAILED
	if(world.time < next_action_time)
		return AI_BEHAVIOR_SUCCEEDED   // still engaged; wait out the cadence
	next_action_time = world.time + cooldown
	// ... do the thing, using pawn/target ...
	return AI_BEHAVIOR_DELAY
```

Return flags:

| flag | meaning |
|---|---|
| `AI_BEHAVIOR_SUCCEEDED` | this leaf is done (a selector moves on / the tick ends) |
| `AI_BEHAVIOR_FAILED` | not applicable; a selector falls through to the next child |
| `AI_BEHAVIOR_DELAY` | keep running; optionally set `time_between_perform` |
| `AI_BEHAVIOR_INSTANT` | no flag: the leaf stays running and performs again on its next pass |
| `AI_BEHAVIOR_ASYNC` | hand off to `async_perform()`; the leaf stays running until it reports back |

- **Do not sleep in `perform()`.** Use `async_perform()` for `do_after` and
  friends; the async context is the only one that may sleep.
- **Write against elapsed time.** The controller passes every 0.25 s and the
  old `Life()` ran every 2 s; a leaf must be right at any pass length. Timers
  hold deciseconds (`timer -= seconds_per_tick SECONDS`; a legacy `> N` tick
  counter fired after (N + 1) x 2 s), chances are
  `SPT_PROB_PER(percent, period_seconds, seconds_per_tick)`, and an action that
  used to run once per tick runs once per interval: a `/datum/ai_interval`, or a
  `world.time` deadline allowed through `AI_PASS_SLACK` early (also through
  `get_cooldown()` for `time_between_perform`). A plain deadline lands on the
  pass after it, every time.
- **Search at most once per `AI_SCAN_INTERVAL`.** `view()`, `oview()`,
  `ohearers()`, `range()` and client loops must not run four times as often
  because the pass got shorter: keep a time stamp. Target searches belong in a
  target source run by the tree's finder, which is already paced.
- **Gate visible output.** `visible_message`, icon work and speech need a
  cooldown or a chance gate.
- **Use `setup()` for activation checks**, `perform()` for the action, and
  `finish_action()` for cleanup; call `..()` in `finish_action()`.
- **Own your target.** If the leaf is async, re-validate the target after every
  sleep; legacy procs can be re-entered.

## Write a target source

```dm
/datum/target_source/my_source
	var/prey_type = /mob/living/simple_animal/mouse
	var/avoid_poisonous = TRUE

/datum/target_source/my_source/find_targets(datum/ai_controller/controller, mob/living/pawn, search_range)
	var/list/candidates = list()
	for(var/mob/living/candidate in oview(search_range, pawn))
		if(candidate == pawn || candidate.stat == DEAD)
			continue
		if(!isturf(candidate.loc))
			continue
		if(prey_type && !istype(candidate, prey_type))
			continue
		if(avoid_poisonous && istype(candidate, /mob/living/simple_animal))
			var/mob/living/simple_animal/animal = candidate
			if(animal.is_poisonous)
				continue
		candidates += candidate
	return candidates

/datum/target_source/my_source/is_valid_target(datum/ai_controller/controller, mob/living/pawn, atom/existing)
	return istype(existing, prey_type)
```

The four hooks:

- `find_targets()` — candidates in range. Called on acquisition only, by the
  tree's finder while no target is stored. Return early without scanning when
  the answer is known to be empty (`enemies/retaliate` does this for an
  unprovoked retaliator: `hostile` switch on → plain enemies scan, empty
  `enemies` list → no scan, otherwise the scan narrowed to the enemies).
  Enemy-like sources call `scan_candidates()` for the scan itself.
- `pick_target()` — one candidate. Defaults to closest; `enemies` applies the
  legacy fuzzy rules; `wounded` picks the weakest.
- `is_reachable_target()` — still on a turf and in range. The default is
  `get_dist() <= search_range`; a source that tracks a contained target (a snack
  in a hand) overrides it. This replaces the old `ListTargets()` scan.
- `is_valid_target()` — still worth chasing (faction, stat, anger, custom).

Keep sources cheap. `find_targets()` runs at most once per `BT_FIND_TARGET_RATE`
per finder; a chance rolled inside it uses `poll_elapsed()`, the time since
the previous search.

## Write an ability

```dm
/datum/ai_ability/my_shot
	cooldown_deciseconds = 3 SECONDS

/datum/ai_ability/my_shot/can_use(datum/ai_controller/controller)
	if(!..())
		return FALSE
	var/mob/living/simple_animal/hostile/hostile = controller.pawn
	return istype(hostile) && hostile.ranged_cooldown <= 0

/datum/ai_ability/my_shot/perform(datum/ai_controller/controller, atom/target)
	if(!target || QDELETED(target))
		return AI_BEHAVIOR_FAILED
	var/mob/living/simple_animal/hostile/hostile = controller.pawn
	var/atom/old_target = hostile.target
	hostile.target = target   // some legacy Shoot() overrides read src.target
	hostile.OpenFire(target)
	hostile.target = old_target
	return AI_BEHAVIOR_SUCCEEDED
```

Abilities must not sleep. Anything with a windup belongs in a leaf with
`AI_BEHAVIOR_DELAY` or an async action.

## Movement rules

Leaves only start or refresh the path; `SSai_movement` steps it:

```dm
if(controller.ai_movement.needs_repath(controller, target))
	if(!controller.ai_movement.start_moving_towards(controller, target, max_distance))
		return AI_BEHAVIOR_FAILED
return AI_BEHAVIOR_DELAY
```

- Never call `process()` from a leaf; the ticker owns it.
- Never move several tiles in one planning tick — that is a teleport.
- `take_blocked(controller)` tells you the last step failed; return failure so a
  selector can try `smash_surroundings` or another branch.
- `get_step_interval()` reads the pawn's `ai_step_delay()` in deciseconds:
  `move_to_delay` (hostiles), `movespeed` (complex), or a per-mob override with
  the delay the old code walked with. Adjust those, not the adapter.
- Obstacles: the direct path checks doors/windows with
  `LinkBlockedWithAccess()`; a blocked line falls back to A*. Closed airlocks
  still block a mob without access, by design.

## Hooks reference

| hook | called by | use for |
|---|---|---|
| `ai_target_acquired(target)` | acquisition | emotes, sounds, icon swaps that used to live in `FindTarget()` |
| `ai_target_lost(target)` | target drop | give-up flavor, returning to a mode |
| `ai_get_follow_target()` | `follow_leader` | pets/chickens returning their `master` |
| `ai_hunt_kill(target)` | `hunt_target` | special kills (cat splat) |
| `ai_wants_food()` | `target_source/food` | pets that only beg when hungry |
| `ai_idle_work()` | `idle_work` | slow, sleeping work (webs, eggs, evolution) |
| `ai_get_chase_timeout()` | `move_to_target` | giving up on unreachable targets |
| `ai_beg_for_food(target, holder)` | `fetch_food` | the corgi's puppy-face line |

## Legacy compatibility

- `GiveTarget(target)` writes `BB_TARGET` for controlled mobs and stores
  `pending_ai_target` for minions spawned before their first tick. `LoseTarget()`
  clears it. Aggro propagation keeps working.
- `FindTarget()` returns the acquisition leaf's answer for controlled mobs.
- `AttackTarget()`/`MoveToTarget()` are inert while a controller is attached;
  do not call them from new code.
- `attack_target` points the legacy `target` var at the blackboard target for
  `AttackingTarget()` and clears it afterwards, so mob overrides keep working.
- Acquiring a target calls `Aggro()`; dropping one calls `LoseAggro()`, which
  clears `stop_automated_movement` so the idle wander resumes.
- Damage handling must keep dropping object targets and suspending
  `search_objects`; the acquisition leaf restores object searching when there is
  nothing left to fight.

## Testing checklist

1. Compile: `dm.exe vgstation13.dme` → 0 errors, 0 warnings.
2. Compiler check: `python tools/behavior_tree/bt_compiler.py --repo . --strict
   --check`.
3. Unit tests: add a case to `code/modules/unit_tests/behavior_trees.dm` for the
   state invariant you touched, then run the repo test scripts
   (`tools/travis/build.py`, `tools/travis/run_tests.py`).
4. Spawn the mob (admin spawn or a local test) and open **View Behavior Tree**:
   the tree resolves, the blackboard has the expected target, nodes light up.
5. Watch it for a minute: it must walk (one tile at a time), acquire, attack,
   lose and re-acquire; no runtime, no double movement, no teleporting.
6. Check the MC tab: AI cost stays in the same range as similar mobs.
7. If the mob is mapped or in a game mode, run the full round once: spawn,
   speech, death, cleanup.

## Common pitfalls

| symptom | cause | fix |
|---|---|---|
| mob teleports several tiles | several `Move()`s in one tick, or `walk()` + ticker both running | one step per tick; stop the legacy walk when installing the tree |
| mob never moves | leaf moves in a loop; or `process()` called from the leaf and the ticker gate blocks it | only start the path; let `SSai_movement` step |
| mob frozen in the lobby | z gate: no client on its z (lobby is z = 0) | expected; test in a live round |
| decorator never fires | child listed next to the decorator instead of inside it | put the child in `BT_DESC_CHILDREN` |
| target never drops | source does not implement `is_valid_target`/`is_reachable_target` | implement both; return false when out of range/dead |
| attacks too fast | leaf runs every 0.25 s pass, action used to run every 2 s | an interval or a deadline with `AI_PASS_SLACK` |
| runtime and a stalled tick | `perform()` sleeps (`do_after`, `sleep`) | move it to `async_perform()` |
| double speech | `handle_automated_speech` + `speak_line` | drop one, or gate the leaf on the legacy speech |
| mob never wanders | `wander` zeroed or `stop_automated_movement` left set, or `wander_root = FALSE` | keep the pre-port flags; let the wander root step |
| mob stalls on a wall | path blocked, no smash branch | add `smash_surroundings`, or fail via `take_blocked()` |
| mob walks into a window | direct path/A* should reject it; check `LinkBlockedWithAccess` and the turf/area | do not bypass `LinkBlockedWithAccess` |
| target scan is slow | source rebuilds `view()` per tick | scan on acquisition only; use cheap range checks for validity |
| `Move()` returns null | vg's living `Move()` can return null while moving | compare `get_turf()` before/after, never trust the return |

## Style and PR checklist

- Keep tree factories near the mob, named `bt_<mob>_tree()`.
- Comments in English; no magic numbers — name cooldowns and ranges.
- Do not leave `behavior_state`-style flags for new code; if you need a branch,
  give it a target and return running.
- Do not add a second movement system, a second target scan or a leaf that sleeps.
- Add a unit test for any state transition you introduce.
- Update [`code/datums/ai/README.md`](../code/datums/ai/README.md) and this guide
  when the contract or a helper changes.
