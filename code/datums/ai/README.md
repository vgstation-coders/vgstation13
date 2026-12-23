# Behavior trees (WIP port from tgstation)

Source: [tgstation/tgstation](https://github.com/tgstation/tgstation) `master`,
`code/datums/ai/_ai_bt_*.dm`, `code/datums/ai/_ai_behavior.dm`,
`code/datums/ai/_ai_controller.dm` and `code/__DEFINES/ai/behavior_trees.dm`.

**Status:** phase 27. The core, subsystem/possession path, sentience hooks,
z-level-gated subsystem, path-cached movement, starter behavior leaves (attack,
flee, retreat, hold, smash, wait, wander, hunt, follow, idle work, speak,
blackboard keys), async actions, target lifecycle hooks and target sources
(enemies, wounded, retaliate, prey, food, pointer, wires, including wanted
objects), an ability system with a ranged and a charge ability, a health
decorator, the `.bt.json` compiler, the admin BT viewer, an example hostile
consumer and the full hostile simple animal tree (every hostile mob gets a
controller, either explicitly or lazily on its first `Life()` tick) plus the
out-of-dir `complex_animal` branch set and a set of non-hostile idle mobs
compile and pass the auxtools scenario. The remaining player-controlled/no-AI
mobs (borer, shade, spiderbot, space_worm, constructs, vox armalis, dracson, grue_egg)
are out of scope.

## Documentation

- [System overview](../../../docs/behavior-trees.md): what the system does, how a
  decision runs, what is migrated and how to debug it.
- [Contributor guide](../../../docs/behavior-trees-guide.md): add a mob, a leaf, a
  target source or an ability, with testing and pitfalls.
- This file: the full port log, the per-mob migration notes and the
  state-ownership contract.

## Ported so far

- `trees/*.bt.json` + `compiled/*.compiled.json`: `.bt.json` sources and their
  committed compiled output (`guard` and the shared `combat` subtree).
- `tools/behavior_tree/bt_compiler.py`: validates sources against the scanned
  `/datum/bt_node` declarations, expands subtrees, converts enum names to DM
  defines and emits full-typepath descriptors. `--check` guards against stale
  output in CI.
- `__DEFINES/behavior_trees.dm`: statuses, abort modes, subplan and
  parallel policies, descriptor keys, AI statuses, starter blackboard keys.
- `_ai_bt_node.dm`: node base, execution indices, tick/reset/finalize hooks.
- `_ai_bt_composites.dm`: sequence, selector, subplan, parallel.
- `_ai_bt_decorators.dm`: condition gate, blackboard key conditions, polling
  observer aborts, override slot gate, `pawn_health_below` health gate and the
  combat gate `bb_key_exists/valid_target`.
- `_ai_bt_subtree.dm`: named reusable subtree and runtime override slots.
- `_ai_behavior.dm`: behavior leaf base (setup/perform/finish/cooldown) with the
  async path: `perform()` may return `AI_BEHAVIOR_ASYNC`, which starts
  `async_perform()` in a background context; a token invalidates results from
  cancelled actions.
- `_ai_controller.dm`: blackboard, descriptor/typepath tree construction,
  `SelectBehaviors()`, cancellation, tick-state reset, AI status, possession,
  sentience (`/event/living_login`, `/event/logout`), subsystem routing, movement
  adapter, pawn death handling and the `ai_target_acquired()` /
  `ai_target_lost()` mob hooks.
- `_ai_movement.dm`: basic walker for short unobstructed chases (a cardinal
  straight-line route) with a `get_path_to()` fallback that caches the path per
  controller/target, plus a greedy step while the pathfinder is busy or has no
  route. Repaths only when the target changes, or when it left the turf the
  cached path ends on (at most once per `AI_SCAN_INTERVAL`, as is the greedy
  stand-in). The path is stepped by `SSai_movement` (a ticker subsystem), never
  by the planning pass.
- `_ai_target_sources.dm`: `target_source` base plus `enemies` (closest pick,
  legacy distance rule, `isValidTarget()`/`CanAttack()` filters, plus wanted
  objects while the pawn still searches for them), `enemies/wounded` (weakest
  pick), `enemies/retaliate` (legacy `ListTargets()` order: `hostile` switch ->
  plain enemies scan, empty `enemies` list -> no scan, otherwise the scan
  narrowed to `enemies`) and `prey` (a specific mob type, ignoring `CanAttack` so friendly hunters
  work) sources.
- `_ai_abilities.dm`: `ai_ability` base with cooldowns, plus `ranged_attack`
  (wraps the legacy `OpenFire`/`ranged_cooldown`) and `charge` (closes two tiles).
- `_ai_behaviors_basic.dm`: the hostile tree builders (see "Hostile tree
  shape"), `acquire_target` (the tree's finder: target sources, dead/invalid
  target cleanup), `move_to_target`, `attack_target`, `flee_target` (also the
  `retreat_from_target` keep-distance stance), `speak_line`, `use_ability`,
  `smash_surroundings`, `wait`, `set_blackboard_key`,
  `clear_blackboard_key` and `wander`, plus the `bt_hostile_combat_tree()` /
  `bt_basic_hostile_tree()` / `bt_fleeing_hostile_tree()` /
  `bt_ranged_hostile_tree()` / `bt_idle_tree()` / `bt_idle_hostile_tree()` /
  `bt_hunting_idle_tree()` / `bt_following_idle_tree()` descriptors and the
  `hunt_target` and `follow_leader` leaves.
- `bt_guard.dm`: example first consumer, a hostile simple animal whose decision
  layer is a behavior tree controller (not mapped; admin/spawn use). It composes
  a fleeing combat tree in parallel with ambient chatter.
- `bear.dm`: first existing mapped mob migration. Space bears (and their
  subtypes) now run the shared starter tree; the legacy hostile target
  acquisition is disabled.
- `carp.dm`: second existing mapped mob migration. Space carp (and their
  subtypes) now run the shared starter tree; their legacy target acquisition is
  disabled and the "gnashes at" emote moved to the `ai_target_acquired()` hook.
- `hivebot.dm`: third migration and the ranged consumers. `hivebot/strong`,
  `hivebot/range` and `hivebot/rapid` run `bt_ranged_hostile_tree()`: melee when
  adjacent, fire at range, back off to `retreat_distance`, chase otherwise. Idle
  hivebots take the pre-port occasional step through the controller's wander
  root. The beacon-spawned base `hivebot` and the `tele` beacon itself stay on
  the legacy AI on purpose.
- `viscerator.dm` + `bear.dm`: fourth migration. Both run the plain combat tree
  and wander through the controller's wander root while they have no target; the
  viscerator is also the first migrated mob that deletes itself on death, so it
  exercises controller cleanup (see below).
- `cow.dm`: fifth migration and the first non-hostile consumer. Cows run
  `bt_idle_tree()` and wander through the wander root at their pre-port rate;
  legacy speech/milking stay untouched.
- `goat.dm`: sixth migration and the first production retaliator. Goats run the
  retaliate combat tree: passive while the legacy `enemies` list stays empty
  (anger or damage fills it), then fight; the wander root keeps the idle behavior.
  `Calm()` clears the tree's blackboard target as well as the legacy one.
- `chicken.dm`: seventh migration. Chickens run the plain idle tree and only
  wander, as they did before. Egg laying, feather regen and speech stay in
  `Life()`.
- `cat.dm`: eighth migration and the first hunter. Cats run
  `bt_hunting_idle_tree(/mob/living/simple_animal/mouse)`: the `prey` source finds
  mice, `hunt_target` walks over and calls `ai_hunt_kill()`, which the cat
  overrides to splat the mouse with its legacy kill verbs, only when the mouse
  is `Adjacent()` (never through a thin window or a wall corner, as the old
  `Life()` loop required). The legacy Life hunt loop was removed; the growl
  moved to `ai_target_acquired()`. Melee chases in general arrive on
  `Adjacent()`, not on distance 1 (`goal_reached()`, `move_to_target`).
- `crab.dm` + `bigroach.dm`: ninth and tenth migrations. The megamadcrab and the
  roaches (queen included) run the shared combat tree; the queen keeps laying
  eggs because `attack_target` bridges to the legacy `AttackingTarget()` hook.
- `gingerbreadman.dm`, `gingerbreadmobs.dm` + `skeletonjack.dm`: eleventh to
  thirteenth migrations. The gingerbread man, the whole ginger family (chef,
  knight, broodmother, ...) and skeleton jack run the shared combat tree; the
  broodmother's special attack and skeleton jack's candybucket drop are untouched.
- `warriorbug.dm`, `retaliate/clown.dm`, `retaliate/mime.dm`,
  `retaliate/tomato.dm` + `puddi.dm`: fourteenth to eighteenth migrations. The
  warrior bug fights with the shared combat tree; clown, mime and tomato use
  `use_retaliating_tree()` (added on the retaliate base, now shared with the
  goat); puddi is a friendly idle/wander pet.
- `giant_spider/hunter.dm`: nineteenth migration. The hunter runs the idle combat
  tree, keeps the base spider's poison bite through the `AttackingTarget()` bridge
  and still smashes wanted objects (lights/bots) because `enemies` now includes
  them while `search_objects` is set.
- `human/pirate.dm` + `human/russian.dm`: twentieth and twenty-first migrations.
  A shared `use_humanoid_tree()` picks the ranged tree when `ranged_mode()` is set
  (gunner variants) and the melee combat tree otherwise; corpses/items on death
  are untouched.
- `giant_spider/nurse.dm`: twenty-second and twenty-third migrations (nurse and
  queen). They run a cocooning tree with async attacks (do_after cocoons no longer
  stall the tick), async idle work (web spinning, egg laying, evolution checks)
  and the queen's web projectile through the ranged ability.
- `human/syndicate.dm`, `human/mummy.dm` + `human/jackal.dm`: the syndicate,
  mummy and jackal families run `use_humanoid_tree()` (melee or gunner variants).
  The mummy priests and jackal pyromaniac keep their custom `Shoot()` spells
  because `ranged_attack` points the legacy `target` var at the shot target; the
  jackal embalmer targets dead bodies through the normal `CanAttack`/stat_attack
  rules.
- `human/vox.dm`: the vox families (prisoners, spaceraiders, crossbows, ions) run
  `use_humanoid_tree()`. Vox loot works because spacecash is a wanted object (the
  tree targets it and `AttackingTarget()` pockets it) and `ranged_attack` asks
  `ranged_mode()` with the blackboard target, so raiders run to the money instead
  of shooting it.
- `human/grey.dm`: the grey family (prisoners, soldiers, researchers, leader) runs
  `use_humanoid_tree()`. Weapon-mode switching and grenadier reloading live in
  `Shoot()`, the heavy's shield, the wounded space trooper's stance and the
  leader's psychic support are tree branches, and the leader's legacy focus-fire
  propagation was removed because it would flip soldiers back to the legacy
  stance/movement.
- `human/nazi.dm`: the nazi family runs `use_humanoid_tree()`. Ammo counting and
  the "out of ammo -> knife" switch stay in `afterShoot()`; the drawn-weapon
  overlays now also key off `ai_has_target()` because the tree does not touch
  `stance`.
- `hostile.dm` (generic migration): every hostile simple animal that survives
  `New()` gets a controller. Mobs that do not install a custom tree are migrated
  lazily on their first `Life()` tick by `use_hostile_tree()`: retaliators get
  the retaliate combat tree, ranged mobs get the keep-distance tree and the rest
  share the melee combat tree. The legacy stance switch and `Life()`-driven
  target/move/attack code are gone; the compatibility procs (`FindTarget()`,
  `GiveTarget()`, `LoseTarget()`, `AttackTarget()`) ask or seed the blackboard
  instead of running a second decision layer. Idle wandering is the controller's
  wander root, which steps while the controller has no target, as the old
  wander did while `MoveToTarget()` was not holding `stop_automated_movement`.
  `is_legacy_idle()`
  / `is_legacy_engaged()` let idle flavor code (wolf pack following, grue feeding,
  glare/light checks) keep running only while the tree has no target; the
  alien/leaper/rockernaut idle work uses the `idle_work` leaf instead.
  The controller re-checks `is_pacified()` (cached for `AI_SCAN_INTERVAL` in
  `next_pacified_check`/`pawn_pacified`, since it searches for auras) because the
  legacy `Life()` early return no longer covers the tree; a pacified pawn also has
  its walker stopped, matching the old "return 0 mid-Life" behaviour.
- `arcane_golem.dm`: uses the new companion tree: it attacks adjacent enemies and
  otherwise follows its master through `ai_get_follow_target()` instead of the
  legacy `Goto(master)` loop.
- `mining_mobs.dm`: the basilisk cold stare and the goldgrub ore/flee reactions
  moved from `GiveTarget()` overrides to `ai_target_acquired()`, which the tree
  calls on acquisition.
- `hive_aliens.dm`: the hive defender returns to movement mode through
  `ai_target_lost()` because the tree no longer calls `LostTarget()`.
- `simple_animal.dm` (generic friendly migration): `use_idle_tree()` installs
  the idle tree on non-hostile mobs. Penguins, rabbits, pet slimes, cockroaches,
  crickets, snails, pollywogs, amogus flashes and holograms use it. Random
  wandering belongs to the tree: `set_ai_tree()` adds the `wander` leaf as the
  controller's second root, and `simple_animal/Life()` only wanders mobs that
  have no controller. Both run `can_wander()` (the pre-port gates: `wander`,
  `stop_automated_movement`, a turf, `canmove`, no player) and
  `take_wander_step()` (the move events, the `must_wander` retry and
  `wander_move()`, so cricket chirps, roach animation, snail trails and crab
  scuttles still run). The leaf steps once every `turns_per_move` x 2 s, the
  pre-port rhythm, and only while the controller has no target. Every runtime
  toggle of `wander` and `stop_automated_movement` (the saint corgi's rescue, the
  capybara's rest, the hamster's wheel, the hex's guard mode) keeps working. The
  snail pauses its controller while shelled or romantic.
- `friendly/corgi.dm`: the corgi's `corgi_status` state machine became
  `bt_corgi_tree()`: food target (`target_source/food`, gated by
  `ai_wants_food()`), pointer target (`target_source/pointer`, owner always
  wins) and idle. `fetch_food` is generic; the corgi overrides
  `ai_beg_for_food()` for its puppy-face line. The saint corgi keeps its rescue
  `Life()` and uses a plain idle tree.
- `friendly/mouse.dm`: mice run `bt_mouse_tree()`: snacks first, then an
  occasional cable chew (`target_source/wires`, 10% per 2 s), then idle. The
  disease, cage and nutrition code stays in `Life()`.
- `parrot.dm`: the perch/steal/return/flee state machine became
  `bt_parrot_tree()` leaves (`parrot_flee`, `parrot_attack`, `parrot_steal`,
  `parrot_return`, `parrot_perch`, `parrot_wander`). The damage/attack handlers
  still set the legacy `parrot_state` bits and `parrot_interest`, which the leaves
  consume; the headset speech cycling moved to `parrot_cycle_radio_speech()`.
  Each state body (attack, grab, wander step, stuck check, searches) runs every
  2 s through `ai_action_due()`; the perch countdown holds deciseconds.
- `bees/bees_mob.dm`: the swarm state machine became `bt_bee_tree()`, a sequence
  of `bee_upkeep` (poison, calming, merging/splitting, noise, intent re-evaluation),
  an intent selector (`bee_combat`, `bee_pollinate`, `bee_go_home`, `bee_roam`,
  `bee_build`) and `bee_finish` (icon refresh). The swarm still tracks its legacy
  `intent` and bee datums; the leaves gate on them. The leaves run on every pass
  against elapsed time: calm, boredom, fatigue, exhaustion, search and
  pollination timers hold deciseconds, chances roll per 2 s with
  `SPT_PROB_PER()`, and steps, stings, splits, searches and the icon jiggle
  happen every 2 s on the pass `ai_action_due()` reports, after that interval's
  wander step.
- `scp_173.dm`: the statue's `Life()` is gone. `bt_scp_tree()` is a sequence of
  `scp_active_gate` (not player-controlled, not hibernating) and `scp_los_gate`
  (nobody observing, darkness counts as unobserved), then a selector of
  `scp_snap_adjacent`, `scp_chase` (nearest conscious human) and `scp_idle`
  (stroll/vent, async because the vent slide sleeps). The gate lets the tree
  through every 2 s, the old `Life()` rate, and the statue has no wander root
  (its old `Life()` never reached the base wander). The existing
  `handle_target()` / `handle_idle()` procs stay as the action bodies and remain
  usable by the player-controlled `ClickOn`.
- `_ai_behaviors_basic.dm` idle-work tree: `bt_idle_hostile_work_tree()` puts an
  async `idle_work` leaf between combat and the idle wander layer. The alien nest
  dragging, necro zombie evolution, leaper vent climbing
  and rockernaut burrowing moved from `Life()` into `ai_idle_work()`.
- `gremlin.dm`: the unreachable-target give-up moved into `move_to_target` via
  `ai_get_chase_timeout()`; `stand_still()` now extends that timeout instead of a
  Life counter.
- `duck.dm`: the roboduck keeps its legacy `enemies` list and only attacks mobs
  that attacked it first. `target_source/enemies/duck` reads that list at any
  range (legacy `ListTargets()` returned it whole), so a far enemy is acquired
  and `ai_target_acquired()` keeps the gag: it teleports the duck next to a
  target beyond `vision_range` and `Aggro()` still plays the angered animation.
  The `roboduck_teleport` leaf under the combat gate repeats the teleport while
  the target stays at or beyond `vision_range`, at most once per 2 s counting
  the acquisition one, as the old `MoveToTarget()` did every `Life()` tick.
- `wendigo.dm` + `wolf.dm`: campfire avoidance is the `flee_hazard` leaf in
  `bt_hazard_hostile_tree()`, not a `walk_away` loop in `Life()`.
- `hog.dm`: foraging is `bt_hog_tree()`: `target_source/hog_food` keeps the
  legacy idle_search priority list and `hog_forage` walks/eats it.
- `grue.dm`: `bt_grue_tree()`: combat, then `ai_idle_work()` (moulting, feeding,
  egg laying), then the light-aware `grue_wander` leaf.
- `complex_animal/base.dm`: `bt_complex_tree()` is a selector with one branch per
  behavior: retaliation (`revenge_target` set by the damage hooks), hunger
  (`pick_food_target()` ranking + eat on contact), territorial defense,
  fleeing, bespoke special flavor and idle. Each branch owns its target and
  returns RUNNING while engaged, preserving the old state-machine priority
  (revenge > hunger > territory > fear > special > idle) without a
  `behavior_state` variable. Each of the first four branches is wrapped in a
  `complex_interrupt` watch with a polled lower-priority abort, so a running
  branch is still left the way the old `Life()` left a state: revenge
  (`aggro_drawn()`) at once over everything, hunger (`interrupt_hunger()`) over
  flee and special, territory (`interrupt_territory()`) over flee and special,
  fear (`interrupt_fear()`) over special, the last three checked every 2 s.
  Hunger and territory never interrupt each other (HUNTING and DEFENDING were
  exempt from the old interrupts). Subtypes extend `complex_idle_action()`,
  `complex_special_action()`, `complex_flee_tick()` and
  `complex_revenge_tick()`, which all take `seconds_per_tick`. The leaves run on
  every pass against elapsed time: `revenge_time` holds deciseconds, flavor rolls
  are "X percent per 2 s" (`SPT_PROB_PER()`), and mob attacks, bites, idle wander
  goals and the dinosaur stomp happen every 2 s on the pass `ai_action_due()`
  reports. On that pass the animal first takes its random wander step (one per
  `turns_per_move` intervals, in every state, as the old `Life()` did), then
  acts: an animal that has just stepped away walks back instead of attacking,
  which is what kept the old hit rate. `complex_action/tick()` banks the pass
  whichever leaf runs first, so a resumed branch keeps that order.
- `power/gourmonger.dm`: `bt_gourmonger_tree()` keeps the legacy hunger/sniff/
  charge behavior: `target_source/enemies/gourmonger_sniff` adds client mobs
  within 50 tiles while hangry, `gourmonger_charge` drives the through-wall
  charge, `gourmonger_escape` leaves a structure when there is nobody to chase,
  and the generic combat tree handles food/corpses with the legacy random target
  pick. `AttackingTarget()` captures its target before the eating thread sleeps.
- `bloodcult/bloodcult_mobs_and_constructs.dm`: the hex runs `bt_hex_tree()`.
  Guard mode fights normally and walks back to `guard_spot` afterwards; escort
  mode shoots/melees without chasing and trails the master's satellite through
  `get_escort_anchor()`; roaming keeps the ranged tree plus idle wander. Guard
  and escort modes set `stop_automated_movement` in `Life()` again, as before,
  and the guard's look-around turns once every 2 s.
- `giant_spider/spiderling.dm`: `bt_spiderling_tree()` is the idle tree;
  spiderlings wander/grow and do not acquire combat targets, matching the
  legacy behavior.
- `mining/mine_items.dm`: `bt_mining_drone_tree()` switches between collect
  (ore target + wander) and combat (ranged tree) on every tick through the
  `mining_drone_collect` decorator; mode toggles clear the stale target, and
  collecting an ore clears its blackboard entry.
- `hostile.dm`: `LoseTarget()` clears `BB_TARGET` on controlled mobs as well, so
  legacy give-up paths release the tree target. Target sources pick through the
  legacy `PickTarget()` fuzzy rules, so target priority matches the old AI.
- `_ai_target_sources.dm`: added `food`, `pointer` and `wires` sources.
- `mimic.dm`: mimics run the combat tree with `target_source/enemies/mimic`,
  which stays empty until `anger()`; losing the target calls `calm_down()` again
  (re-disguise) because the tree never calls `LoseTarget()`.
- `frog.dm`: hoppers run the ranged tree; their `Shoot()` (leap or spear throw)
  keeps working because `ranged_attack` sets the legacy target, and the
  spear/climb logic stays in `AttackingTarget()`/`Life()`.
- `deer.dm`: deer acquire targets with the tree and set `BB_SPOOKED` through
  `ai_target_acquired()`; a decorator runs the flee stance and self-aborts when
  `calm_down()` clears the flag. Nearby deer get spooked too.
- `_ai_bt_viewer.dm` + `code/modules/admin/verbs/behavior_trees.dm`: admin
  "View Behavior Tree" verb rendering the tree, blackboard and live markers.
- `living.dm`: `/mob/living/Destroy()` now deletes the attached
  `ai_controller`, so a qdeleted pawn cannot leave an orphaned entry in the AI
  subsystem.
- `code/controllers/subsystem/ai_controllers.dm`: `SSai_controllers` ticks
  `AI_STATUS_ON` controllers every `SS_WAIT_AI_CONTROLLERS` (0.25 s, tgstation's
  rate); leaves are written against elapsed time (see "Keep the legacy cadence").
  Controllers created
  before the subsystem starts (mapped mobs load first) wait in
  `ai_controllers_pending` and are adopted when it starts.
- `behavior_tree_test.dm`: test leaves used by the auxtools scenario.

## Hostile tree shape

Every tree that looks for targets has tgstation's layout
(`basic_mobs/simple_hostile_combat.bt.json`):

```
parallel (finish_on_primary, repeat_secondary every BT_FIND_TARGET_RATE, stagger_secondary)
  primary:   selector
               bb_key_exists/valid_target (observer abort SELF) -> combat branch
               ...the mob's other branches (idle work, follow, forage, idle)
  secondary: acquire_target (the finder), or a selector of finders
```

- **One finder per kind of target, on the side.** `acquire_target` is the only
  node that searches. The parallel re-runs it once per `BT_FIND_TARGET_RATE`
  (1 s), allowed through `AI_PASS_SLACK` early; with a target stored it keeps it
  and does not scan. The leaf has no pacing of its own. `stagger_secondary`
  starts each parallel's slot at a phase spread over the passes of the second
  (`bt_parallel_phase_counter`, consecutive controllers on consecutive passes)
  and picks a new phase when the parallel was not ticked for a whole delay (z
  level asleep, pawn pacified), so mobs woken together do not scan on the same
  pass. A plan cancel clears the slot; the finder then runs on the next pass, as
  tgstation's does.
- **Combat leaves read the stored target.** The gate re-checks it with the rules
  of the finder responsible for it (`controller.get_target_validator()`:
  `target_acquirer`, else `default_acquire_node`) whenever the tree reaches the
  gate, and drops an invalid one through `drop_target()` (hooks, `LoseAggro()`,
  walker stop). A blocking chase does the same on every pass. The observer only
  watches whether the key is set. `source_type` on the gate limits a branch to
  targets of one finder (corgi food/pointer, hog enemies/food).
- `find_target_now()` calls `acquire(controller, TRUE)` on the default finder:
  re-check a stored target, search if none is left (or if the stored target
  belongs to a finder it outranks, below). It does not move the slot.
- `bt_target_finders(finders, preempt)` numbers its finders (`finder_rank`).
  With `preempt = TRUE` (hog, mouse) an earlier finder keeps searching while a
  later finder's target is stored and replaces it (`outranks()`, old target
  dropped through its own finder, new one stored with the hooks); the gate's
  observer also watches `source_type`, so the branch working on the replaced
  target stops. `stored_target_outranked()` lets hostile `adjustBruteLoss()`
  treat such a pawn as idle and look for the attacker at once (the old hog was
  still in HOSTILE_STANCE_IDLE while foraging). Corgi and gourmonger keep a
  started errand (old corgi states, gourmonger sniff only without a target).
- Builders: `bt_target_finder()`, `bt_target_finders()`,
  `bt_with_target_finder()`, `bt_target_gate()`, `bt_melee_combat_selector()` /
  `bt_hostile_combat_branch()`, `bt_ranged_combat_selector()` /
  `bt_ranged_combat_branch()`. Mob trees with extra branches (hex, hog, corgi,
  mouse, gourmonger, grue, nurse, deer, mining drone, spiderling) build their own
  primary list from these pieces.
- Deviations from tgstation's shape, kept for vg behaviour: the combat branch is
  the vg selector (retreat distance, attack if adjacent, chase then attack,
  smash; ranged: melee if adjacent, ability, non-blocking retreat, non-blocking
  chase to `minimum_distance`, smash; nothing in it holds RUNNING, so the gun is
  re-checked every pass)
  rather than tg's attack/move parallel, because that order is what reproduces
  the legacy `MoveToTarget()`/`AttackTarget()` cadence; the gate re-checks
  validity when ticked (tg's only checks the key) because the legacy AI re-ran
  `CanAttack()` on every tick; the gate aborts `SELF` only, not `BOTH`, so a
  running lower-priority branch (async idle work, escort/guard walks, foraging)
  finishes before combat is evaluated, as it did before, and because a polled
  lower-priority abort would cost a whole pass on every acquisition
  (`active_execution_index` is sticky); random walk stays the controller's
  wander root (below) instead of the tree's fallback.

## Descriptor format

Trees are nested lists keyed by `BT_DESC_TYPE`, `BT_DESC_CHILDREN` and optional
config vars (`configure()` assigns them to same-named vars). A decorator wraps
exactly one child, so the child node must go inside the decorator's
`BT_DESC_CHILDREN`; listing it next to the decorator leaves the decorator
childless and it fails every tick.

## Deliberate deviations from tgstation

- **No DCS signals.** vgstation uses `/event` handlers instead of TG's
  `RegisterSignal`/`COMSIG` system. Decorator observer aborts use the polling
  fallback (`polling_observers` + `polling_interval_deciseconds`) instead of signals, and
  sentience listens to the vg `/event/living_login` and `/event/logout` events.
- **One controller subsystem, z-level buckets, player gating.** The subsystem
  keeps controllers in per-z buckets and skips z levels without a client: an
  unobserved z level does not need to simulate decisions. Buckets self-heal when
  a pawn changes z (`sync_z_buckets()`, run by `fire()` once a second, so a pawn
  that changed level is picked up within a second). The per-controller rate is
  unchanged.
- **Simplified movement.** `ai_movement/basic` first tries a cardinal straight
  line (`try_direct_path()`, up to `AI_DIRECT_PATH_RANGE`) and only calls
  `get_path_to()` when something obstructs it; both share the per-controller path
  cache. If `SSpathfinder.mobs` is not initialized or returns no route, it falls
  back to a greedy step instead of runtiming. The ticker re-issues the next greedy
  step itself between planning passes, so an unpathable chase (space, a saturated
  pathfinder) keeps the legacy walking rate instead of one tile per plan tick.
  That fallback has no obstacle avoidance: a blocked step is reported through
  `take_blocked()`, the movement leaf fails and the tree retries or smashes on the
  next planning tick, so a pawn can stall on a single blocker.
- **Starter hostile behavior only.** The shared trees have acquire/move/attack,
  plus opt-in flee (`bt_fleeing_hostile_tree`), ranged combat with retreat, the
  ranged ability and chase to `minimum_distance` (`bt_ranged_hostile_tree`) and
  `speak_line`. Chatting leaves should pass explicit speech_lines when the mob keeps
  legacy `handle_automated_speech()` to avoid double-speaking.
- **Ranged stance is selector-based.** The ranged tree evaluates melee, ability,
  retreat, chase to `minimum_distance` and the shared combat tree in order. The
  melee branch comes first so a ranged mob bites a target that reaches it before
  it retreats, and a mob without `retreat_distance` (the goliath) keeps closing
  until it can punch. A retreat that finds no farther tile, or whose step was
  blocked, slides to the open cardinal tile farthest from the target, closer or
  not, as `walk_away()` did. When that tile is the only open one and gains no
  distance, the step also counts against the mob's interest, so one shut in a
  space of two tiles gives its target up. In a room corner two tiles are open
  and it keeps its target, as legacy did. `use_ability` is checked before the
  retreat so a backing-off mob still fires, mirroring legacy `MoveToTarget()`
  (OpenFire, then walk_away). Both the retreat and the chase are non-blocking:
  they seed a path, report success and let `SSai_movement` step the pawn, so
  the selector re-checks `use_ability` every planning tick. A RUNNING
  chase/retreat used to pin the selector and a ranged mob stopped firing as
  soon as it started walking. The retreat goal is `retreat_distance` measured
  from the target (like `walk_away()`), not the map edge, so backing off stops
  at the keep distance.
- **The rampage hog dashes at the legacy 2 s cadence.** Its tree is the
  `rampage_dash` leaf alone. Every 2 s (`ai_action_due()`) it takes the random
  wander step first, path or not, then spends `dashspeed` path steps (~1.5
  tiles/s), as the old `Life()` did. The leaf fails when it has no path.
- **Environment smashing is a fallback branch.** It calls the legacy
  `DestroySurroundings()` on a 2 second cooldown, only after the chase branch
  failed to move. It does not replace the legacy `EscapeConfinement()` loop.
  A mob that stands its ground never reaches that branch, so
  `ai_lose_interest()` smashes for it once per action interval, and all round
  when it gives up. Whatever a smash hits renews the mob's interest, as it did
  on legacy.
- **Retaliation reads the legacy enemies list.** `target_source/enemies/retaliate`
  follows the legacy `ListTargets()`: with the `hostile` switch on (the
  malfunctioning combat drone) it scans like `enemies`; with an empty `enemies`
  list it returns nothing without scanning; otherwise it scans and keeps only
  `pawn.enemies`, which the `/hostile/retaliate` base fills on damage (and the
  goat fills on anger). A stored target that is not an enemy is invalid while
  `hostile` is off (legacy `MoveToTarget()` dropped targets missing from
  `ListTargets()`). The base damage hook acquires immediately, but
  `Retaliate()` runs just after it, so a retaliator still reacts on its next
  controller tick. Mob code that clears the legacy target (`goat/Calm()`) must
  also clear `BB_TARGET`; the goat does.
- **Prey sources bypass CanAttack.** `target_source/prey` matches its configured
  `prey_type` on a turf instead, so a friendly hunter (the cat) can target mice it
  is not allowed to "attack". The kill goes through the `ai_hunt_kill()` pawn
  hook, which defaults to `UnarmedAttack()` and is overridden for special kills.
- **attack_target bridges to legacy `AttackingTarget()`.** For hostile pawns the
  leaf points the legacy `target` var at the blackboard target and invokes
  `AttackingTarget()`. It stays pointed at the current target between attacks, so
  external readers (pack code, legacy hooks) see the target that the tree is
  actually chasing. Non-hostile pawns fall back to `UnarmedAttack()`.
- **Target acquisition calls `Aggro()`.** Acquiring a new target invokes the
  legacy `Aggro()` hook (vision range, spider icon swap, russian taunt).
  `LoseAggro()` is deliberately not called because it re-enables legacy automated
  movement; mobs that need an idle state restore it themselves.
- **Following uses a pawn hook.** `follow_leader` asks `ai_get_follow_target()`
  (default null; no mob overrides it yet) and gives up when the leader is
  on another z level or farther than `max_distance`, falling back to idle.
- **Three small hooks.** `ai_may_move(target)` lets a pawn veto a walk the tree
  is about to start. `backing_off(threat, distance)` on the controller holds the
  choice between backing off and closing in for one action interval.
  `ai_lose_interest(anchor)` drops a chase that stood still out of sight of its
  target for `hostile_interest` action intervals. A ranged mob that stands at
  its `minimum_distance` drops a target it can see as well, as legacy did, and
  takes no new one that is not adjacent until it has moved.
- **Target sources are polled, not event driven.** The tree's finder asks its
  `target_source` for candidates on each run (once a second while no target is
  stored), so sources are cheap filters instead of signal subscriptions.
- **Abilities run synchronously.** `ai_ability/perform` must not sleep; anything
  with a windup belongs in a behavior leaf using `AI_BEHAVIOR_DELAY`. The ranged
  ability also respects the mob's legacy `ranged_cooldown`.
- **Legacy entry points are compatibility bridges.** `FindTarget()` runs the
  tree's acquisition, `GiveTarget()`/`LoseTarget()` seed/clear the blackboard and
  the legacy `target` var, `MoveToTarget()` seeds the movement adapter and
  `AttackTarget()` hits an adjacent blackboard target. The legacy `Life()` stance
  switch and its target/move/attack code are gone; mob flavor that used to live
  in `FindTarget()` overrides now uses `ai_target_acquired()`. The target leaf
  also drops dead or unattackable targets instead of chasing them forever.
- **Death and sentience hooks.** Possession registers `/event/death`,
  `/event/living_login` and `/event/logout`; a client turns the AI off and
  logout resumes it unless the pawn is dead.
- **Compiled trees are generated, not authored in DM.** Sources live in
  `code/datums/ai/trees/*.bt.json`; `tools/behavior_tree/bt_compiler.py` validates
  them against the scanned `/datum/bt_node` declarations and writes
  `code/datums/ai/compiled/*.compiled.json` (committed). `--check` fails when the
  output is stale. Subtree references are expanded inline, so override slots are
  not reachable through JSON yet.
- **Async actions run in a background context.** `async_perform()` may sleep (the
  nurse's `do_after` cocoons use this). Cancellation invalidates the action's
  result through a token, but it cannot interrupt a `do_after` already in
  progress: the side effect may still land. Event logging (`EVLOG_*`) is still
  deferred; the viewer renders on demand and does not drain a per-tick log.
- **Synchronous leaves are may-sleep.** `SelectBehaviors()`, `bt_node/tick()`,
  `ai_behavior/perform()` and `ai_ability/perform()` are marked
  `SHOULD_NOT_SLEEP(FALSE)` because legacy leaf actions can reach rare sleeping
  overrides (`Move()`/`Crossed`, death, emotes, attacks). Anything that must
  sleep belongs in `async_perform()`; the async path is the only one that
  intentionally sleeps.
- **Ranged shots set the legacy target.** Some legacy `Shoot()` overrides ignore
  their arguments and read `src.target`; `ranged_attack` sets it before
  `OpenFire()`. The legacy `Life()`'s idle `GiveTarget(null)` clears it again.
  `can_use()` also exposes the blackboard target while it asks `ranged_mode()`, so
  overrides like the vox raider's can tell money from a real target.
- **Ranged retreat distance is dynamic.** The ranged tree's retreat leaf reads
  `pawn.retreat_distance` on every activation, so mobs that change it at runtime
  (grey grenadier reloading, nazi switching to a knife when out of ammo) stop or
  start keeping distance without rebuilding the tree.
- **Dead bodies are not pre-filtered.** For simple animals the enemy source leaves
  the dead/alive decision to `CanAttack()` (which encodes `stat_attack` and
  `stat_exclusive`), so embalmers and nurse spiders can target corpses.
- **Controller death safety net.** `SelectBehaviors()` turns the AI off when the
  pawn is dead, covering death overrides that skip `..()` and never fire
  `/event/death`.

## State ownership contract

Every bug in this port so far came from a legacy proc doing two jobs at once:
deciding *and* maintaining state. Keep these rules when touching a migrated mob:

- **The blackboard is the target.** `target`/`stance`/`search_objects` stay as
  compatibility fields for `AttackingTarget()` and the non-migrated subtypes;
  the tree reads and writes `BB_TARGET`.
- **Target sources answer both questions.** `find_targets()`/`pick_target()`
  decide whether to start something; `is_reachable_target()`/`is_valid_target()`
  decide whether the stored target is still valid. Reachability defaults to
  `oview(search_range)` (the legacy `ListTargets()` gate); hostile pawns inherit
  their legacy `vision_range`, everything else falls back to
  `BT_DEFAULT_SEARCH_RANGE`. Sources that track a contained target (a snack in
  someone's hand) override `is_reachable_target()`. The one container exception is
  the legacy `FindHidden()` set (closet, disposal, sleeper): a target inside one of
  those stays reachable for a hostile that can smash containers, its chase anchor
  becomes the container (`ai_chase_anchor()`), and `smash_surroundings` attacks the
  container itself. Every other contained target is dropped.
- **Melee is `Adjacent()`, not `get_dist()`.** The attack leaf gates on
  `target.Adjacent(pawn)` (legacy `AttackTarget()`), so a border window, an airlock
  edge or a wall corner blocks a bite even at distance 1. The receiver is the
  target so a target inside a container stays unreachable; the smasher anchor
  above is what closes that gap.
- **Mechs are candidates without `search_objects`.** Legacy `ListTargets()` added
  every visible mech while `!search_objects`; the enemies source keeps that
  behaviour and lets `CanAttack()` reject an empty mech and apply the pilot's
  faction/stat rules (`CanAttack(M.occupant)`).
- **Keep the legacy cadence.** The controller passes every 0.25 s
  (`SS_WAIT_AI_CONTROLLERS`, as in tgstation); the legacy `Life()` ran every 2 s.
  The controller has no planning throttle: leaves are written against elapsed
  time and must be right at any pass length.
  - Timers hold deciseconds and advance by `seconds_per_tick SECONDS`. A legacy
    counter that went up by one per tick and fired on `> N` fired after
    (N + 1) x 2 seconds: bee calm 14 s, boredom 62 s, fatigue 42 s, Schnapps
    10 s.
  - Chances are "X percent per N seconds": `SPT_PROB_PER(X, N, seconds_per_tick)`,
    or `SPT_PROB()` per second. A legacy per-tick `prob(10)` is
    `SPT_PROB_PER(10, 2, seconds_per_tick)`, not 5% per second.
  - An action that happened once per tick (a step, an attack, a dash, an emote)
    happens once per interval: a `/datum/ai_interval` (banks elapsed time,
    carries the remainder, caps the bank), or a `world.time` deadline allowed
    through `AI_PASS_SLACK` early (`attack_target`, `smash_surroundings`,
    `idle_work`, ability cooldowns, `time_between_perform` via `get_cooldown()`).
    Never both on the same thing, and never limit twice what a real-time
    cooldown (`attack_delayer`, a walk delay) already paces.
  - Mobs whose whole AI ran in the old `Life()` (bees, complex animals, the
    parrot, the rampaging hog) act on `ai_action_due()`: one action per 2 s, after
    that interval's wander step where the old `Life()` took one.
  - Searches (`view()`, `oview()`, `ohearers()`, `range()`, client loops) run at
    most once per `AI_SCAN_INTERVAL` (1 s): the tree's one finder per kind of
    target (on the side, staggered, only while no target is stored) and the
    target sources it calls, `flee_hazard`, the movement adapter's path rebuilds
    and the controller's pacify-aura check. Re-validating the stored target (the
    combat gate, a blocking chase) runs every pass the branch is evaluated.
- **Damage is a transition, not just health.** `adjustBruteLoss()` drops object
  targets, suspends `search_objects`, aggros tree pawns and, for mobs that are not
  currently searching objects, acquires a target immediately (legacy parity).
  `acquire_target()` restores object searching once nothing is left. Never put
  `!ai_controller` around a block that only maintains state.
- **Async leaves own their target** for the whole action. Legacy procs that
  sleep (`spin_cocoon`, `lay_eggs`) must be safe to re-enter and guard against
  double work: `spin_cocoon()` checks the turf, because after the first success
  the target lives inside the cocoon.
- **One movement system per mob.** Migrated pawns use `controller.ai_movement`;
  `start_walk_to()` (greedy `walk_to`, no pathfinding) is only for the documented
  legacy exceptions. Leaves only start/refresh the path; `SSai_movement` (a
  `SS_TICKER` subsystem, one fire per world tick) spends at most one step per
  tick at the legacy rate (`get_step_interval()` = the pawn's `ai_step_delay()`,
  deciseconds: `move_to_delay` for hostiles, `movespeed` for complex animals,
  the old walker's delay for the cat, corgi and mouse), with the glide set from
  that delay. Near a live target a step blocked by another mob slides towards
  the nearest free side of the target (`crowd_step()`) instead of dropping the
  route.
  Never move several tiles inside one planning pass: that is a teleport to every
  observer. A blocked step drops the path and sets `take_blocked()`, so the tree
  can fall through to `smash_surroundings` instead of retrying the wall. Before
  every step the adapter requires `get_dist(pawn, next_step) <= 1` and passes that
  direction to `Move()`; BYOND accepts a non-adjacent turf, so a stale cached step
  used to teleport the pawn, and a displaced pawn now drops the route and repaths
  on the next plan tick. A mob that keeps the greedy walk handles "cannot reach
  it" itself: the parrot skips a target it failed to reach for
  `PARROT_UNREACHABLE_COOLDOWN`.
- **The z gate is a deliberate optimization.** Only z levels with a client are
  ticked; controllers on unobserved z levels are skipped because nobody can see
  them act. A client is counted on the z of its turf, so a player inside a mech,
  locker, sleeper or vent (`mob.z == 0`) still keeps their level awake. The lobby
  mob reports z = 0, so no AI runs before a round starts (that is why mobs look
  frozen while you are still in the lobby). On a watched z,
  pawns floating in the base `/area` (space) are additionally skipped unless a
  client is within `AI_NEARBY_CLIENT_RANGE`; station and ruin areas always tick.
- **The plan tick never sleeps.** `get_path_to()` `stoplag()`s until a pathfinder
  slot frees up, so the movement adapter checks `SSpathfinder.mobs.run`: when the
  cache is full it queues the path on the pathfinder subsystem (`/datum/path_request`,
  drained by its own fire only while a slot is free, with a callback) and takes
  the greedy step until the queued path arrives. Async actions (`do_after`) stay
  in the async leaf path.
- **The idle schedule.** A controller whose main root is a finder parallel
  (`bt_with_target_finder()`) or the plain idle leaf, with nothing to decide (no
  target stored, no root RUNNING, no path being walked), is passed again only at
  the earliest deadline a leaf asked for with `request_wake()` (the finder's
  next slot, the wander step, idle work) and at the latest after the finder
  rate in force (`idle_pass_cap`; `BT_FIND_TARGET_RATE` without a finder)
  (`update_idle_schedule()`, `next_pass_time`; the
  subsystem skips it until then and hands the next pass the real elapsed time,
  so every timer, interval and chance keeps its rate). `wake()` puts it back on
  every pass: blackboard writes (`set_blackboard_key()` /
  `clear_blackboard_key()`, which `GiveTarget()`, `LoseTarget()`, the deer, the
  goat and the gourmonger use), `find_target_now()`, hostile damage
  (`adjustBruteLoss()`), `Retaliate()` (and the allies it hands enemies to),
  status changes, a rebuilt tree and the hex's mode switch. Grue and gourmonger
  opt out (`ai_allow_idle_schedule()`); trees with other roots (bees, the
  parrot, SCP-173, the rampage hog, the hamster, the
  grey and lich wrappers) are never on it.
- **Complex animals have their own idle schedule** (`ai_custom_idle_schedule()`,
  `ai_idle_next_pass()`). A pass that ended in the idle branch (no revenge,
  food, trespasser or threat, no special state, not trapped or inside
  something) puts the next pass on the pass at or after the next 2 s action
  (what `ai_action_interval` has left), also while the roam path is walked; the
  hunger/territory/fear polls are moved onto that pass, so each keeps one poll
  per 2 s. `aggro_drawn()`, the damage handlers that set `flee_target`,
  `beartrap_act()` and `rally_hunt()` call `wake()`. Their surroundings list is
  built on demand (`get_objects_in_view()`, reused for 2 s) instead of in
  `Life()`; `allow_msg()` walks the clients instead of building range(src,16).
  Roam goals (idle wander, territory drift, the hungry roam, the crocodile's
  water) go through `ai_roam_to()`, the old `walk_to(src, goal, 0, movespeed)`:
  onto the goal, next to it when nothing can stand on it
  (`goal_enterable()`, then `mintargetdist` 1), and as far towards it as the
  ground allows when it is out of reach or far away (`start_roam()`). Either
  straight staircase costs no search. Otherwise a best-effort search (path to
  the closest tile found, at most `AI_ROAM_SEARCH_NODES` nodes, scans held to
  the range by `bound_subscans`) looks no farther than `roam_range()`, the
  steps walked before the next 2 s goal plus `AI_ROAM_RANGE_MARGIN`
  (`AI_ROAM_RANGE_MIN`..`AI_ROAM_RANGE_MAX` tiles); a goal beyond it is
  approached through the tile on the straight line at that range. A straggler
  that gets no closer that way runs one detour search towards the goal itself
  (`AI_ROAM_DETOUR_RANGE`, `AI_ROAM_DETOUR_NODES`, jump scans cut every
  `AI_ROAM_DETOUR_SCAN` tiles by `/datum/pathfind`'s `scan_cap` so one node
  costs at most about 0.3 ms, run on the movement ticker through
  `begin_search()`/`step_search()`/`finish_search()`). Each world tick the
  ticker gives the oldest search `AI_ROAM_SEARCH_TICK_NODES` nodes, then spends
  up to `AI_ROAM_SEARCH_TICK_MS` on the searches, oldest first: five pending
  together all finish within about a second. The animal stands meanwhile but
  may take its wander steps; the finished path is joined from where it stands
  (`join_detour()`: a straight line to one of the first `AI_ROAM_DETOUR_JOIN`
  tiles within `AI_ROAM_DETOUR_JOIN_GAP`), and so is a detour a wander step
  knocks it off while walking. A blocked detour step (another animal in the
  way) is tried again up to `AI_ROAM_DETOUR_BLOCKED_STEPS` times. The detour is
  kept, pending or walked, while later goals stay within `AI_ROAM_DETOUR_KEEP`
  tiles of its goal, or half the distance to it when that is more; one that
  finds nothing to walk blocks new ones for `AI_ROAM_DETOUR_COOLDOWN`.
- **Object searchers search at their old rate.** While a hostile pawn's
  `search_objects` is on, the finder parallel repeats every
  `AI_ACTION_INTERVAL` (`object_search_rate`, `current_secondary_delay()`); once
  it drops object search (it was hit) it is back on `BT_FIND_TARGET_RATE` at
  once.
- **Validation is paced, attacks are not.** The combat gate, the blocking chase
  and the walker re-validate the stored target at most once per
  `AI_SCAN_INTERVAL` (`is_target_still_valid_paced()`; a deleted target fails
  at once, a target the finder just stored counts as validated). The attack
  itself validates in full before it lands (`attack_target/do_attack()`).
- **Per-pass bookkeeping is trimmed.** The finder parallel only resets a
  secondary that is still RUNNING; a SELF-only observer is not polled while its
  child is idle (the baseline is taken when the child starts);
  `is_controller_watched()` is cached per controller for a second; the enemies
  scan applies the base faction rule before `isValidTarget()`/`CanAttack()`
  except for the types in `bt_faction_skip_excluded`.
- **Pets search at the old rate.** `bt_with_target_finder(..., rate)`: the
  corgi, the mouse and the cat look every 2 s (`AI_ACTION_INTERVAL`), as their
  old `Life()` did; hostile finders stay at 1 s. The finder's interval also caps
  the elapsed time a source rolls its chances over (`poll_cap`).
- **Telemetry is part of the subsystem.** The stat entry reports the pass cost,
  the rolling average and the worst controller of the last pass, so a regression
  is visible in the MC tab instead of only in a benchmark.

## Legacy AI exceptions

- `bait` and `meat_blob_chunk` live outside the `simple_animal/` directory and
  have no decision AI to port: `bait` is a static lure and `meat_blob_chunk` is
  a dead corpse that deletes itself on `Life()`. The hamster's treadmill run is
  a `hamster_wheel` tree branch, with `bt_idle_tree()` as the off-wheel fallback;
  the wheel switches `wander` off as before. The chick and the capybara run
  `bt_idle_tree()`; their growth/rest flavor stays in their own procs.
- The `GiveTarget()` compatibility bridge seeds the blackboard for controlled
  mobs and stores `pending_ai_target` for minions spawned before their lazy
  controller install, so legacy aggro propagation still works. `LoseTarget()`
  clears the same blackboard key.

## Next phases

1. **Behaviors:** port the remaining basic mob leaves (speech variants, more
   target sources, mob-specific specials, idle/wander) and keep migrating
   existing mobs.
2. **Controller integration:** z-level lists if AI becomes a hotspot; higher
   level path caching and multi-step movement.
3. **Tree tooling:** richer viewer (execution log, TGUI window) and a subtree
   override editor.
4. **Migration:** complete for simple animal decision AI. The hostile tree covers
   every `/hostile` simple animal, the idle tree covers the simple non-hostiles,
   and the out-of-dir `complex_animal` decision layer is tree branches.
   Player-controlled/no-AI mobs (borer, shade, spiderbot, space_worm, constructs,
   vox armalis, dracson, grue_egg) are out of scope.

## Testing

The repo unit tests (`code/modules/unit_tests/behavior_trees.dm`) pin the state
invariants above: a target contained in a non-hiding container is dropped, damage
suspends object searching and clears the blackboard, object searching is restored
once nothing is left, `spin_cocoon()` does not nest cocoons, and a held snack
stays reachable through its holder. The tree-shape tests check that every
hostile tree has one finder per kind of target on the side
(`behavior_tree_single_finder_per_tree`), that an idle mob searches once a second
(`behavior_tree_target_scan_paced`), that an unprovoked retaliator does not scan
(`behavior_tree_retaliate_scan_gate`), that a target is noticed within 1 s and
attacked, that a dead or deleted target is dropped with the loss hook firing
once, and that mobs woken together search on different passes
(`behavior_tree_finder_stagger`). `unit_test_bt_pass()` simulates a pass by
moving the trees' world.time deadlines back instead of the clock forward.

The repository also has a live-world auxtools scenario and a legacy-vs-tree
parity scenario (not tracked here); the parity run has the same DM scenario on
the pre-port ref and on this branch and diffs melee cadence, cocoon count, the
parrot steal and the damage retarget. The scenario builds a
sequence/selector/decorator/subtree, tick it across RUNNING/SUCCESS/
FAILURE, exercise the descriptor builder, cancel a running leaf, possess a mob,
verify sentience login/logout and high/low subsystem routing (per-z buckets),
trigger its death event, test the path cache, load and run the compiled
`guard.bt.compiled.json` tree, render a tree with the BT viewer, move it towards
a blackboard target, drive the
example `bt_guard` against an adjacent victim, make it flee while badly hurt and
resume combat after healing (in a cleared arena so the path is deterministic),
say a line, drop a dead target during acquisition, verify the closest and
wounded target sources pick the expected victim, fire the strong hivebot's
ranged ability, make it melee at adjacency, charge with a pawn, verify a ranged
hivebot retreats to its keep distance, smash surroundings as a hostile pawn,
test the wait/blackboard-key leaves, verify a retaliator stays passive until its
enemies list is filled, verify a destroyed pawn deletes its controller, verify
the cow and chicken idle trees wander, verify the goat fights its enemies and
`Calm()` clears the tree target, verify the cat hunts and kills a mouse, verify
the crab attacks through the combat tree, verify the queen roach lays an egg
through the legacy `AttackingTarget()`
bridge, verify the gingerbread/ginger/skeleton jack batch attacks through the
combat tree, verify the warrior bug/clown/tomato batch attacks, verify puddi's
idle tree wanders, verify the spider hunter targets a wanted object and then
attacks a living victim, verify the pirate/russian melee batch attacks and the
pirate gunner fires its ranged ability, exercise the async leaf state machine,
verify the nurse spider has the async attack leaf and spins a web in idle work,
verify the syndicate melee/gunner, mummy warrior/priest and jackal embalmer
families behave, verify the vox assassin fires and the base raider loots
spacecash, verify the grey regular fires and a grey prisoner melees, verify the
nazi trooper fires at its keep distance, verify the mimic stays passive until
angered, verify the frog leaps and the deer spooks/flees/calms, verify the
migrated space bear and space carp attack adjacent humans, verify the complex
animal tree hunts, retaliates, defends its territory and flees, generic hostiles
wander through the tree's wander root, the four bespoke AIs keep their tree controllers,
and the `GiveTarget()`/`LoseTarget()` bridge seeds and clears the blackboard.
Keep the test leaves in `behavior_tree_test.dm` until real leaves and unit tests
replace them.
