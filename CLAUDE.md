# vgstation13

Space Station 13 server code in BYOND's DM language. Upstream is
`vgstation-coders/vgstation13`; PRs target the `Bleeding-Edge` branch. A folder-by-folder
map of the codebase is in `codebase_structure.md`.

## Rules for every change

- **Work from your fork, never from the main repo.** Don't create or push branches on
  `vgstation-coders/vgstation13`, even if you have push access. Start each branch from an
  up-to-date upstream `Bleeding-Edge` (`git fetch <upstream remote> Bleeding-Edge`), push it
  to your fork, and open a cross-repo PR:
  `gh pr create --repo vgstation-coders/vgstation13 --base Bleeding-Edge --head <your-github-user>:<branch>`.
  If you have no fork yet, run `gh repo fork --remote` inside a clone of the main repo. It
  creates the fork and adds it as a remote.
- **PRs must be atomic** (CONTRIBUTING.md). Don't mix bug fixes with new content. Several
  related bug fixes in the same system can share a PR.
- **The PR body follows `.github/PULL_REQUEST_TEMPLATE.md`**: What this does, Why it's good,
  How it was tested, and a `:cl:` changelog block. Put `Closes #N` lines under "What this
  does". On merge, a workflow builds the changelog from the PR body
  (`tools/changelog/gen_cl.py`), so never edit `html/changelog*` or `html/changelogs/` by hand.
  Changelog tags: `bugfix`, `rscadd`, `rscdel`, `tweak`, `imageadd`, `imagedel`,
  `soundadd`, `sounddel`, `spellcheck`, `experiment`, `wip`.
- **"How it was tested" needs real evidence.** At minimum a clean compile. For behaviour
  changes, a headless test run (see below) or an in-game check.
- **Balance changes need player feedback first** (CONTRIBUTING.md). Don't make one unless
  you were asked to.
- **Never commit `__DEFINES/__compile_options.dm`.** It holds each developer's local
  toggles (map override, unit tests, developer mode).
- **Never tick a test map or vault in `vgstation13.dme`.** CI rejects it.
- `gh pr edit` fails on this repo with a Projects (classic) GraphQL error. Edit PR bodies with
  `gh api -X PATCH repos/vgstation-coders/vgstation13/pulls/<n> -F body=@file` instead.

## Tool setup

All of these are optional. Each one makes the checks below faster or richer.

- **Python 3 on `PATH` as `python`.** The test runner, the Stop hook and the LSP launcher use it.
- **BYOND** at the version in `dependencies.sh`, for compiling and the headless tests.
- **dreamchecker** from SpacemanDMM `suite-1.11` (the version CI pins), and **auxtools 4.x**
  (`auxtools.exe` plus `debug_server.dll` in one folder). Put them on `PATH`, or point
  `DREAMCHECKER_PATH` and `AUXTOOLS_PATH` at them.
- **The `dm-lsp` plugin** for go-to-definition, find-references and diagnostics after edits.
  `.claude/settings.json` offers it from the repo's marketplace (`.claude-plugin/`). It runs
  the `dm-langserver` bundled with the "DreamMaker Language Client" VS Code extension, or one
  on `PATH`, or the one `DM_LANGSERVER_PATH` names.

## Checking your work

From fastest to slowest:

1. **Static checks (seconds).** dreamchecker (SpacemanDMM `suite-1.11`, configured by
   `SpacemanDMM.toml`) and `auxtools check vgstation13.dme`. Both report **0 diagnostics** on
   `Bleeding-Edge`, so anything they print was introduced by the change. A Stop hook
   (`.claude/hooks/dm_check.py`) runs both automatically when `.dm` or `.dme` files changed.
   It finds the tools on `PATH`, or through `DREAMCHECKER_PATH` and `AUXTOOLS_PATH`.
2. **Compile (about 1.5 min).** `dm.exe vgstation13.dme` on Windows (in
   `C:\Program Files (x86)\BYOND\bin`), `DreamMaker vgstation13.dme` on Linux.
   **CI fails on any warning, not only errors.** `tools/build/build` (or `BUILD.cmd`) also
   builds tgui, which you only need after touching `tgui/`.
3. **Unit tests (a few minutes).** Run `python tools/headless_test.py --control auto`. It
   snapshots your working tree into a throwaway worktree, enables the unit-test defines
   there, compiles, and runs a headless DreamDaemon on `test_tiny` (the CI map; use
   `--map <name>` for another). `--control auto` builds the merge-base with upstream
   `Bleeding-Edge` alongside it and separates new failures from pre-existing ones. Exit
   code: 0 means no new failures, 1 means new test failures, 2 means a build or run problem.
4. **Live debugging.** Use the `/live-debug` skill (auxtools 4 CLI): breakpoints, variable
   inspection, `eval`, tracing, and hot reload against a running world.

CI also runs the OpenDream compiler as a linter (`tools/ci/od_lints.dm`) and
`tools/travis/check_map_files.py` on maps.

## DM conventions

- **Write every type and proc with its full path**: `/obj/item/foo/proc/bar()`, never a proc
  or subtype nested under an indented parent. `SpacemanDMM.toml` disallows relative
  definitions. Vars may still be indented under their type.
- Indent with tabs (`.editorconfig`). Python files use spaces.
- **Every new `.dm` file needs an `#include` in `vgstation13.dme`**, placed in alphabetical
  order among the existing includes.
- Defines and global constants go in `__DEFINES/`; shared helper procs in `code/__HELPERS/`.
- Delete game objects with `qdel()` and clean up references in `Destroy()`; don't use `del`.
- Search for an existing helper or proc before writing a new one. The codebase is large and
  usually already has it.
- Unit tests: `/datum/unit_test` subtypes in `code/modules/unit_tests/`, listed in
  `__unit_test_includes.dm`. See that folder's README. Never `sleep()` in a unit test: the
  ticker re-enters `run_unit_tests()` while it waits, and the suite runs several times at once.
- Maps (`.dmm`): don't set `step_x`, `step_y`, `layer` or `pixel_w` on map instances, and
  run `python tools/travis/check_map_files.py maps/` after editing.

## Bug reports

About 60% of open issues are in-game reports filed by the `D3athrow-Issues` account. They
have a fixed format: Revision (the commit the server was running), BYOND version,
Description, Steps to Reproduce, What you Expected, What Actually Happened.
`git log --oneline <revision>..upstream/Bleeding-Edge -- <relevant paths>` shows what
changed since the report.

**Reproduce a reported bug in a running world before fixing it** (`/live-debug`). Code
reading and `git log` are leads, not proof. If the bug no longer happens, don't change code:
comment on the issue with your exact reproduction steps and what you observed, and say the
report is no longer valid.

The `/bugspray` skill works through the backlog in parallel: it triages, batches related
bugs, reproduces and fixes them in worktrees, and opens PRs once you approve.
