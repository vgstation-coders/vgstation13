---
name: live-debug
description: Debug a running vgstation13 world with the auxtools 4 CLI. Covers breakpoints, call stacks, variable inspection, DM eval, stepping, pausing on runtime errors, tracing, profiling and hot reload. Use when reproducing or diagnosing a runtime error or behaviour bug needs a live world, or when asked to debug, inspect or hot-reload DM code.
argument-hint: "[what to investigate]"
---

# Live debugging with auxtools

The `auxtools` CLI launches the world with a debugger attached and lets you drive it from
Bash. Every command takes `--json` for machine-readable output. Run
`auxtools help <command>` for the full options of any command.

Goal for this session: $ARGUMENTS

## 1. Check the tools

- `auxtools version` must print 4.x. The tool is found on `PATH` or through `AUXTOOLS_PATH`.
  If it's missing, tell the user. They need `auxtools.exe` and `debug_server.dll` (Windows) or
  `auxtools-linux.tar.gz` (Linux) from https://github.com/auxtools/auxtools/releases, both
  files in one directory on `PATH`. Don't download them yourself without the user's OK.
- The installed BYOND build must be supported. Run `dm.exe` with no arguments to see the
  version. auxtools 4.0 supports 515.1637 to 516.1689 except 516.1648–1651, 516.1660
  (Windows), 516.1665–1668 and 516.1678. On an unsupported build, `launch --json` reports
  the reason in `unavailable` and the world runs without a debugger.
- Line breakpoints need `#define DEBUG`, which `vgstation13.dme` already has.
- Leave `DEVELOPER_MODE` at 0. The launcher loads the debug library itself. The older hook
  in `code/world.dm` serves the SpacemanDMM VS Code debugger, and this workflow was tested
  with it off.
- **Git Bash on Windows rewrites arguments that start with `/`**, so `/datum/foo/proc/bar`
  becomes `C:/Program Files/Git/datum/...`. Prefix such commands with `MSYS_NO_PATHCONV=1`,
  or use `FILE:LINE` locations.

## 2. Build and launch

Compile the small test map. It initialises in about 6 seconds, against about a minute for a
full station. A `-D` flag selects it without touching `__DEFINES/__compile_options.dm`:

```sh
"/c/Program Files (x86)/BYOND/bin/dm.exe" -DMAP_OVERRIDE=6 vgstation13.dme   # Linux: DreamMaker
```

Pick another map only when the bug depends on it (numbers are in `maps/_map_override.dm`).
Then launch detached on a free port, with no hub listing:

```sh
auxtools launch vgstation13.dmb --detach --json --port 45117 -- -trusted -invisible
```

Check that `unavailable` is `null`. Subsystems don't fire until initialisation finishes:
`auxtools eval "Master.iteration"` stays at 0 until then, and
`auxtools log --output --last 5` shows "Initializations complete". Missing `config/*.txt`
errors at startup are normal on a dev machine.

## 3. Investigate

- **Runtime errors.** `auxtools log --runtimes --last 20` shows recent runtimes with full
  call stacks. To stop at the next matching one, run
  `auxtools wait pause --runtimes --runtime-filter "<text>" --hold-max 300`.
- **Breakpoints.** `auxtools wait pause --break code/foo.dm:120 --hold-max 300` or
  `--break /type/proc/name`. Add `--if "<DM condition>"` to make it conditional, or use
  `--change "src.some_var"` for a data breakpoint. `wait pause` sets the breakpoint, blocks
  until it is hit, and removes it when it returns.
- **Inspect a paused world.** Use `auxtools stack`, `auxtools vars [--frame N] [--globals]`,
  `auxtools eval "<expr>" [--frame N]`, and `auxtools proc` / `auxtools disassemble`.
- **Move.** Use `auxtools step-over`, `step-in` or `step-out` (each with `--hold-max 300`),
  then `auxtools continue`.
- **Make things happen.** Multi-statement eval reads from stdin, and `return` gives the
  result. Use `--spawn --wait` for code that sleeps or needs to run on a later tick:

  ```sh
  printf 'var/obj/item/weapon/reagent_containers/glass/beaker/B = new(locate(10,10,1))\nB.reagents.add_reagent(WATER, 10)\nreturn B.reagents.total_volume\n' | auxtools eval - --json
  ```

  Spawn whatever reproduces the bug (mobs, items, reagents), call the proc involved, and
  read back the state the issue says is wrong.
- **Find who calls what, and how often.** `auxtools trace /type/proc/name --by caller --for 5`
  answers that, and `auxtools profile --for 10` shows where the time goes.
- Always pass `--hold-max` (or set `AUXTOOLS_HOLD_MAX`) on commands that leave the world
  paused. Then the world resumes by itself if you stop driving it.

The CLI can't join as a player. If the user wants to reproduce something by hand, they can
connect DreamSeeker to `byond://127.0.0.1:<port>` while you watch with
`auxtools log --runtimes --follow`.

## 4. Fix and verify

Edit the source. Hot reload applies supported changes when the file is saved, and
`auxtools wait reload --timeout 90` reports whether the reload was applied or rejected. Then
re-run the same eval or breakpoint to confirm the fix. If the reload is rejected, recompile
and run `auxtools reboot` to load the new `.dmb`.

Hot reload only proves the fix live. Before reporting the work as done, still compile
cleanly (CI fails on warnings) and run `python tools/headless_test.py --control auto`.

## 5. Clean up

Run `auxtools stop --kill`. Remove any scratch procs or debug output you added to the source.
`vgstation13.dmb`, `.rsc` and `*.auxtools.log` are gitignored, so leave them.
