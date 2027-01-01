#!/usr/bin/env python3
"""Builds and runs the worlds /vg-pr-review checks, so the agent doesn't have to.

Every command takes the change to work on: a PR number, or --branch REF for a branch with no PR
yet (REF is HEAD by default). The head is that commit. The control is its merge-base with the
base branch: the same code without the change.

  fetch Make a worktree for the head and one for the control, and print their paths. Nothing
        is compiled, so the change can be read before any of its code runs.
  up    Make the worktrees if fetch hasn't, compile both, launch both under auxtools and wait
        until they have initialised. Prints JSON: each world's pid (for auxtools --pid), and
        what the head has that the control doesn't: compile errors and warnings,
        `auxtools check` findings, startup runtimes. Takes about 5 minutes.
  ci    Run CI's checks on the head: the linters, the build with every map, and the unit tests.
        A check that fails runs on the control too, to tell a new failure from an old one.
        Prints JSON. Takes about 5 minutes.
  down  Stop the worlds and remove the worktrees.

Run it from inside a vgstation13 checkout. Its files go in --dir: by default a folder named after
the change in the system temp folder. Progress goes to stderr, the result to stdout.
"""
import argparse
import collections
import concurrent.futures
import json
import os
import re
import shutil
import socket
import subprocess
import sys
import tempfile
import time

REPO = "vgstation-coders/vgstation13"
UPSTREAM = "https://github.com/" + REPO + ".git"
WINDOWS = os.name == "nt"
STATE = "state.json"
# The parts of CI that `ci` doesn't run.
CI_NOT_RUN = ["OpenDream compile (in 'Run linters')", "Run shuttle tests on the Odyssey",
              "Compare performance"]


class Failure(Exception):
    pass


def log(message):
    print("[worlds] " + message, file=sys.stderr, flush=True)


def run(cmd, cwd=None, env=None, timeout=None, stdin=None, merge=True):
    """Runs cmd. Returns (exit code, stdout, stderr); the exit code is None on a timeout."""
    try:
        proc = subprocess.run(cmd, cwd=cwd, env=env, timeout=timeout, stdin=stdin,
                              stdout=subprocess.PIPE,
                              stderr=subprocess.STDOUT if merge else subprocess.PIPE,
                              text=True, encoding="utf-8", errors="replace")
    except subprocess.TimeoutExpired as e:
        out = e.stdout.decode("utf-8", "replace") if isinstance(e.stdout, bytes) else (e.stdout or "")
        return None, out, ""
    return proc.returncode, proc.stdout, proc.stderr or ""


def must(cmd, **kwargs):
    code, out, err = run(cmd, **kwargs)
    if code != 0:
        raise Failure("`{}` failed ({}): {}".format(" ".join(cmd[:3]), code, (out + err).strip()[-2000:]))
    return out.strip()


def tail(text, lines=40):
    return "\n".join(text.strip().splitlines()[-lines:])


# --- Tools ---

def find_exe(names, env_var=None, dirs=()):
    candidates = []
    value = os.environ.get(env_var) if env_var else None
    if value:
        candidates += [os.path.join(value, n) for n in names] if os.path.isdir(value) else [value]
    candidates += [os.path.join(d, n) for d in dirs for n in names]
    for candidate in candidates:
        if os.path.isfile(candidate):
            return candidate
    for name in names:
        if shutil.which(name):
            return shutil.which(name)
    return None


def byond_dirs():
    dirs = []
    if os.environ.get("BYOND_SYSTEM"):
        dirs.append(os.path.join(os.environ["BYOND_SYSTEM"], "bin"))
    if WINDOWS:
        for base in (os.environ.get("ProgramFiles(x86)"), os.environ.get("ProgramFiles")):
            if base:
                dirs.append(os.path.join(base, "BYOND", "bin"))
    return dirs


TOOLS = {
    "git": (["git"], None, False, "install git"),
    "gh": (["gh"], None, False, "install the GitHub CLI and run `gh auth login`"),
    "dm": (["dm.exe"] if WINDOWS else ["DreamMaker"], None, True, "install BYOND"),
    "dd": (["dd.exe"] if WINDOWS else ["DreamDaemon"], None, True, "install BYOND"),
    "auxtools": (["auxtools.exe" if WINDOWS else "auxtools"], "AUXTOOLS_PATH", False,
                 "put auxtools 4.x (with debug_server.dll on Windows) from "
                 "https://github.com/auxtools/auxtools/releases on PATH or in AUXTOOLS_PATH"),
    "dreamchecker": (["dreamchecker.exe" if WINDOWS else "dreamchecker"], "DREAMCHECKER_PATH", False, None),
}


def find_tools(names):
    tools, missing = {}, []
    for name in names:
        exe_names, env_var, in_byond, fix = TOOLS[name]
        path = find_exe(exe_names, env_var, byond_dirs() if in_byond else ())
        if path:
            tools[name] = path
        elif fix:
            missing.append("{} not found: {}".format(name, fix))
    if "auxtools" in tools:
        code, out, _ = run([tools["auxtools"], "version"])
        if code != 0 or not re.search(r"\b4\.\d+", out):
            missing.append("auxtools 4.x is needed, `auxtools version` says: " + out.strip())
    if missing:
        raise Failure("; ".join(missing))
    return tools


# --- The change ---

def repo_root():
    code, out, _ = run(["git", "rev-parse", "--show-toplevel"])
    if code != 0:
        raise Failure("run this from inside a vgstation13 checkout")
    return out.strip()


def label_for(args, repo):
    if args.pr is not None:
        return "pr-{}".format(args.pr)
    name = args.branch
    if name == "HEAD":
        name = must(["git", "rev-parse", "--abbrev-ref", "HEAD"], cwd=repo)
        if name == "HEAD":
            name = must(["git", "rev-parse", "--short", "HEAD"], cwd=repo)
    return "branch-" + re.sub(r"[^A-Za-z0-9._-]+", "-", name)


def resolve(args, tools, repo):
    git = tools["git"]
    change = {}
    if args.pr is not None:
        info = json.loads(must([tools["gh"], "pr", "view", str(args.pr), "--repo", REPO,
                                "--json", "headRefOid,baseRefName,state"], merge=False))
        log("fetching PR #{}".format(args.pr))
        must([git, "fetch", "--quiet", UPSTREAM, "pull/{}/head".format(args.pr)], cwd=repo)
        head, base_ref = info["headRefOid"], info["baseRefName"]
        change.update(pr=args.pr, state=info["state"])
    else:
        head = must([git, "rev-parse", "--verify", args.branch + "^{commit}"], cwd=repo)
        base_ref = args.base
        change["branch"] = args.branch
        if args.branch == "HEAD" and must([git, "status", "--porcelain", "--untracked-files=no"], cwd=repo):
            change["uncommitted_changes_not_included"] = True
    log("fetching " + base_ref)
    must([git, "fetch", "--quiet", UPSTREAM, base_ref], cwd=repo)
    base_tip = must([git, "rev-parse", "FETCH_HEAD"], cwd=repo)
    change.update(head=head, base=must([git, "merge-base", head, base_tip], cwd=repo), base_ref=base_ref)
    return change


def work_dir(args, repo):
    path = args.dir or os.path.join(tempfile.gettempdir(), "vg-pr-review", label_for(args, repo))
    return os.path.abspath(path)


def load_state(folder):
    try:
        with open(os.path.join(folder, STATE)) as f:
            return json.load(f)
    except (OSError, ValueError):
        return {}


def save_state(folder, state):
    with open(os.path.join(folder, STATE), "w") as f:
        json.dump(state, f, indent=1)


def add_worktree(git, repo, path, sha, reuse=False):
    """Returns False if reuse kept a worktree already at sha."""
    if reuse and os.path.isdir(path):
        code, out, _ = run([git, "rev-parse", "HEAD"], cwd=path)
        if code == 0 and out.strip() == sha:
            return False
    remove_worktree(git, repo, path)
    must([git, "worktree", "add", "--detach", "--quiet", path, sha], cwd=repo)
    return True


def make_trees(tools, repo, folder, change):
    """The head and control worktrees. Ones already at the right commit are kept."""
    trees = {"head": os.path.join(folder, "head"), "base": os.path.join(folder, "base")}
    for name, path in trees.items():
        log("worktree {} at {}".format(name, change[name][:10]))
        if not add_worktree(tools["git"], repo, path, change[name], reuse=True):
            log("  (kept the one already there)")
    return trees


def remove_worktree(git, repo, path):
    if os.path.exists(path):
        run([git, "worktree", "remove", "--force", path], cwd=repo)
        shutil.rmtree(path, ignore_errors=True)
    run([git, "worktree", "prune"], cwd=repo)


# --- Compiling ---

DM_PROBLEM = re.compile(r"^(?P<file>[^:\s][^:]*):(?P<line>\d+):(?P<kind>error|warning)\b(?P<text>.*)$")
DM_SUMMARY = re.compile(r"(\d+) errors?, (\d+) warnings?")


def compile_result(code, out, dmb, log_path):
    with open(log_path, "w", encoding="utf-8") as f:
        f.write(out)
    problems = [line.strip() for line in out.splitlines() if DM_PROBLEM.match(line.strip())]
    summary = DM_SUMMARY.findall(out)
    errors, warnings = (int(n) for n in summary[-1]) if summary else (None, None)
    return {"ok": code == 0 and bool(summary) and errors == 0 and os.path.exists(dmb),
            "errors": errors, "warnings": warnings, "problems": problems, "log": log_path}


def problem_key(line):
    # Line numbers move between the two builds, so they aren't part of what's compared.
    m = DM_PROBLEM.match(line)
    return "{}:{}{}".format(m["file"], m["kind"], m["text"]) if m else line


def new_items(head_items, base_items, key=lambda x: x):
    """Items of head_items that base_items doesn't have, counting duplicates."""
    left = collections.Counter(key(x) for x in base_items)
    new = []
    for item in head_items:
        k = key(item)
        if left[k]:
            left[k] -= 1
        else:
            new.append(item)
    return new


def compile_world(tools, wt, defines, log_path):
    cmd = [tools["dm"]] + ["-D" + d for d in defines] + ["vgstation13.dme"]
    code, out, _ = run(cmd, cwd=wt, timeout=1800)
    return compile_result(code, out, os.path.join(wt, "vgstation13.dmb"), log_path)


def auxtools_check(tools, wt, defines):
    cmd = [tools["auxtools"], "check", "vgstation13.dme", "--json"]
    for d in defines:
        cmd += ["-D", d]
    code, out, err = run(cmd, cwd=wt, timeout=1800, merge=False)
    if code not in (0, 5):
        return {"ok": False, "error": tail(out + err, 10)}
    return {"ok": True, "found": json.loads(out).get("found", [])}


# --- Worlds ---

def aux(tools, pid, *args, timeout=60):
    code, out, err = run([tools["auxtools"], "--pid", str(pid)] + list(args), timeout=timeout, merge=False)
    if code != 0:
        raise Failure("`auxtools {}` on world {} failed ({}): {}".format(args[0], pid, code, tail(out + err, 10)))
    return out


def journal(tools, pid, *flags):
    out = aux(tools, pid, "log", "--json", *flags)
    return [json.loads(line) for line in out.splitlines() if line.strip()]


def free_port():
    with socket.socket() as s:
        s.bind(("127.0.0.1", 0))
        return s.getsockname()[1]


def launch_world(tools, wt, defines, full_config, start_round, timeout):
    if not full_config:
        # CI's config skips vault and minimap generation, so the world starts faster.
        shutil.copy(os.path.join(wt, "tools", "travis", "config", "config.txt"), os.path.join(wt, "config", "config.txt"))
    port = free_port()
    cmd = [tools["auxtools"], "launch", os.path.join(wt, "vgstation13.dmb"), "--detach", "--json", "--port", str(port)]
    for d in defines:
        cmd += ["-D", d]
    cmd += ["--", "-trusted", "-invisible"]
    code, out, err = run(cmd, cwd=wt, timeout=300, merge=False)
    if code != 0:
        raise Failure("auxtools launch failed ({}): {}".format(code, tail(out + err, 10)))
    info = json.loads(out.strip().splitlines()[-1])
    world = {"pid": info["pid"], "port": port, "worktree": wt, "log": info.get("log")}
    if info.get("unavailable"):
        world["debugger_unavailable"] = info["unavailable"]
        return world
    deadline = time.time() + timeout
    while not any("Initializations complete" in json.dumps(e) for e in journal(tools, world["pid"], "--output")):
        if time.time() > deadline:
            raise Failure("world {} didn't log 'Initializations complete' within {} s".format(world["pid"], timeout))
        time.sleep(3)
    if start_round:
        aux(tools, world["pid"], "eval", "ticker.current_state = 2")
        deadline = time.time() + 180
        while aux(tools, world["pid"], "eval", "ticker.current_state", "--json").strip() != "3":
            if time.time() > deadline:
                raise Failure("world {}: the round didn't start within 180 s".format(world["pid"]))
            time.sleep(2)
    return world


REF = re.compile(r"\[?0x[0-9a-fA-F]+\]?")


def runtime_key(entry):
    # Line numbers move between the two builds, and refs differ between worlds.
    return tuple(REF.sub("[ref]", str(entry.get(k))) for k in ("file", "proc", "message"))


def stop_worlds(tools, state):
    for name, world in state.get("worlds", {}).items():
        code, out, err = run([tools["auxtools"], "--pid", str(world["pid"]), "stop", "--kill"], timeout=60)
        log("stopped {} world {}".format(name, world["pid"]) if code == 0 else
            "{} world {} wasn't running".format(name, world["pid"]))
    state["worlds"] = {}


# --- Commands ---

def cmd_fetch(args, repo, folder):
    tools = find_tools(["git", "gh"] if args.pr is not None else ["git"])
    change = resolve(args, tools, repo)
    trees = make_trees(tools, repo, folder, change)
    save_state(folder, dict(load_state(folder), **change))
    return dict(change, worktrees=trees)


def cmd_up(args, repo, folder):
    tools = find_tools(["git", "gh", "dm", "auxtools"] if args.pr is not None else ["git", "dm", "auxtools"])
    old = load_state(folder)
    if old.get("worlds"):
        stop_worlds(tools, old)
    change = resolve(args, tools, repo)
    defines = ["MAP_OVERRIDE={}".format(args.map)]
    state = dict(change, map=args.map, dir=folder, worlds={})
    save_state(folder, state)
    trees = make_trees(tools, repo, folder, change)

    log("compiling both builds and running `auxtools check` on both")
    with concurrent.futures.ThreadPoolExecutor(4) as pool:
        builds = {n: pool.submit(compile_world, tools, trees[n], defines, os.path.join(folder, n + ".compile.log")) for n in trees}
        checks = {n: pool.submit(auxtools_check, tools, trees[n], defines) for n in trees}
        builds = {n: f.result() for n, f in builds.items()}
        checks = {n: f.result() for n, f in checks.items()}

    result = dict(state)
    result["build"] = {n: {k: b[k] for k in ("ok", "errors", "warnings", "log")} for n, b in builds.items()}
    result["new_compile_problems"] = new_items(builds["head"]["problems"], builds["base"]["problems"], problem_key)
    if checks["head"]["ok"] and checks["base"]["ok"]:
        result["new_check_findings"] = new_items(checks["head"]["found"], checks["base"]["found"],
                                                 lambda f: (f.get("id"), f.get("file"), f.get("proc")))
    else:
        result["check_error"] = {n: c.get("error") for n, c in checks.items() if not c["ok"]}
    if not all(b["ok"] for b in builds.values()):
        result["error"] = "a build failed to compile: see build.*.log; no world was launched"
        return result

    log("launching both worlds")
    with concurrent.futures.ThreadPoolExecutor(2) as pool:
        futures = {n: pool.submit(launch_world, tools, trees[n], defines, args.full_config, args.start_round, args.init_timeout)
                   for n in trees}
        for n, f in futures.items():
            try:
                state["worlds"][n] = f.result()
            except Failure as e:
                result.setdefault("launch_errors", {})[n] = str(e)
    save_state(folder, state)
    result["worlds"] = state["worlds"]
    if result.get("launch_errors") or any(w.get("debugger_unavailable") for w in state["worlds"].values()):
        result["error"] = "a world didn't start with the debugger: see launch_errors / debugger_unavailable"
        return result

    runtimes = {n: journal(tools, w["pid"], "--runtimes") for n, w in state["worlds"].items()}
    for n, w in state["worlds"].items():
        last = journal(tools, w["pid"], "--last", "1")
        w["last_entry"] = last[-1]["number"] if last else 0
        w["startup_runtimes"] = len(runtimes[n])
    result["new_startup_runtimes"] = [{k: r.get(k) for k in ("file", "line", "proc", "message")}
                                      for r in new_items(runtimes["head"], runtimes["base"], runtime_key)]
    save_state(folder, state)
    return result


def lint(tools, wt):
    failures, skipped = [], []
    py = sys.executable
    checks = [("map checker", [py, "tools/travis/check_map_files.py", "maps/"], None)]
    for schema in ("vgstation_dme.json", "unit_tests.json"):
        checks.append(("ticked file enforcement ({})".format(schema),
                       [py, "tools/ticked_file_enforcement/ticked_file_enforcement.py"],
                       os.path.join(wt, "tools", "ticked_file_enforcement", "schemas", schema)))
    if "dreamchecker" in tools:
        checks.append(("dreamchecker", [tools["dreamchecker"]], None))
    else:
        skipped.append("dreamchecker (not installed: put it on PATH or in DREAMCHECKER_PATH)")
    # CI runs on Linux, where Python reads files as UTF-8. Windows' default would fail on the maps.
    env = dict(os.environ, PYTHONUTF8="1")
    for name, cmd, stdin_path in checks:
        stdin = open(stdin_path) if stdin_path else None
        try:
            code, out, _ = run(cmd, cwd=wt, stdin=stdin, timeout=1200, env=env)
        finally:
            if stdin:
                stdin.close()
        if code != 0:
            # Without the worktree's path, the same failure on both builds compares equal.
            failures.append({"check": name, "output": tail(out.replace(wt, "<worktree>"))})
    # CI: find -name '*.dme' -exec cat {} \; | awk '/maps\\test.*|\.dmm/ { exit 1 }'
    ticked = []
    for root, _, files in os.walk(wt):
        for f in files:
            if f.endswith(".dme"):
                with open(os.path.join(root, f), encoding="utf-8", errors="replace") as dme:
                    ticked += [l.strip() for l in dme if re.search(r"maps\\test.*|\.dmm", l)]
    if ticked:
        failures.append({"check": "test maps or vaults ticked", "output": "\n".join(ticked)})
    return {"ok": not failures, "failures": failures, "skipped": skipped}


def ci_env(tools, **extra):
    env = dict(os.environ, PYTHONUTF8="1")
    env["PATH"] = os.path.dirname(tools["dm"]) + os.pathsep + env.get("PATH", "")
    env.update(extra)
    return env


def all_maps(wt):
    with open(os.path.join(wt, ".github", "workflows", "ci.yml"), encoding="utf-8") as f:
        m = re.search(r"^\s*ALL_MAPS:\s*(.+)$", f.read(), re.M)
    return m.group(1).strip() if m else None


def compile_all_maps(tools, wt, folder, name):
    maps = all_maps(wt)
    if not maps:
        return {"ok": False, "error": "no ALL_MAPS in .github/workflows/ci.yml"}
    code, out, _ = run([sys.executable, "tools/travis/build.py"], cwd=wt, timeout=3600, env=ci_env(tools, ALL_MAPS=maps))
    run([tools["git"], "checkout", "--", "vgstation13.dme"], cwd=wt)
    return compile_result(code, out, os.path.join(wt, "vgstation13.dmb"), os.path.join(folder, name + ".ci-maps.log"))


def unit_tests(tools, wt, folder, name, map_override):
    env = ci_env(tools, DM_UNIT_TESTS="1", DM_UNIT_TESTS_MAP=str(map_override))
    code, out, _ = run([sys.executable, "tools/travis/build.py"], cwd=wt, timeout=1800, env=env)
    build = compile_result(code, out, os.path.join(wt, "vgstation13.dmb"), os.path.join(folder, name + ".ci-tests-build.log"))
    if not build["ok"]:
        return {"ok": False, "error": "the unit test build didn't compile", "log": build["log"]}
    shutil.copy(os.path.join(wt, "tools", "travis", "config", "config.txt"), os.path.join(wt, "config", "config.txt"))
    clean_file = os.path.join(wt, "data", "clean_run.lk")
    results_file = os.path.join(wt, "data", "unit_tests.json")
    for path in (clean_file, results_file):
        if os.path.exists(path):
            os.remove(path)
    started = time.time()
    code, out, _ = run([tools["dd"], "vgstation13.dmb", str(free_port()), "-close", "-trusted", "-invisible"],
                       cwd=wt, timeout=1500)
    log_path = os.path.join(folder, name + ".ci-tests-run.log")
    with open(log_path, "w", encoding="utf-8") as f:
        f.write(out)
    try:
        with open(results_file, encoding="utf-8") as f:
            results = json.load(f)
    except (OSError, ValueError):
        results = {}
    failed = {r["name"]: r.get("message", "") for r in results.values() if r.get("status") != 0}
    return {"ok": os.path.exists(clean_file), "timed_out": code is None, "seconds": int(time.time() - started),
            "run": len(results), "failed": failed, "log": log_path}


def ci_build(tools, repo, folder, name, sha, steps, map_override):
    wt = os.path.join(folder, "ci-" + name)
    add_worktree(tools["git"], repo, wt, sha)
    try:
        out = {}
        if "lint" in steps:
            log("{}: linters".format(name))
            out["lint"] = lint(tools, wt)
        if "maps" in steps:
            log("{}: compiling every map".format(name))
            out["maps"] = compile_all_maps(tools, wt, folder, name)
        if "tests" in steps:
            log("{}: building and running the unit tests".format(name))
            out["tests"] = unit_tests(tools, wt, folder, name, map_override)
        return out
    finally:
        remove_worktree(tools["git"], repo, wt)


def cmd_ci(args, repo, folder):
    tools = find_tools(["git", "gh", "dm", "dd", "dreamchecker"] if args.pr is not None else ["git", "dm", "dd", "dreamchecker"])
    change = resolve(args, tools, repo)
    os.makedirs(folder, exist_ok=True)
    steps = ["lint", "maps", "tests"]
    head = ci_build(tools, repo, folder, "head", change["head"], steps, args.map)
    result = dict(change, head_results=head, not_run=CI_NOT_RUN + head["lint"]["skipped"])
    failed = [s for s in steps if not head[s]["ok"]]
    if not failed:
        result["passed"] = True
        return result
    log("failed on the head: {}; running those on the control".format(", ".join(failed)))
    base = ci_build(tools, repo, folder, "base", change["base"], failed, args.map)
    result.update(passed=False, base_results=base)
    new = {}
    if "lint" in failed:
        new["lint"] = new_items(head["lint"]["failures"], base["lint"]["failures"], lambda f: (f["check"], f["output"]))
    if "maps" in failed:
        new["maps"] = new_items(head["maps"].get("problems", []), base["maps"].get("problems", []), problem_key)
        if not head["maps"].get("problems"):
            new["maps"].append(head["maps"].get("error", "the build failed: see the log"))
    if "tests" in failed:
        new["tests"] = sorted(set(head["tests"].get("failed", {})) - set(base["tests"].get("failed", {})))
        if base["tests"]["ok"] and not new["tests"]:
            new["tests"].append(head["tests"].get("error") or "the run didn't finish cleanly: see the log")
    result["new_failures"] = new
    return result


def cmd_down(args, repo, folder):
    state = load_state(folder)
    tools = find_tools(["git", "auxtools"] if state.get("worlds") else ["git"])
    stop_worlds(tools, state)
    for name in ("head", "base", "ci-head", "ci-base"):
        remove_worktree(tools["git"], repo, os.path.join(folder, name))
    # Only what this script wrote: --dir may be a folder with other things in it.
    for f in os.listdir(folder):
        if f == STATE or f.endswith(".log"):
            os.remove(os.path.join(folder, f))
    if not os.listdir(folder):
        os.rmdir(folder)
    return {"removed": folder}


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("command", choices=["fetch", "up", "ci", "down"])
    parser.add_argument("pr", nargs="?", type=int, help="the PR number")
    parser.add_argument("--branch", help="a branch or commit with no PR (default HEAD)")
    parser.add_argument("--base", default="Bleeding-Edge", help="the branch it would merge into (--branch only)")
    parser.add_argument("--map", type=int, default=6, help="MAP_OVERRIDE number from maps/_map_override.dm (6 = test_tiny)")
    parser.add_argument("--full-config", action="store_true", help="up: keep vault and minimap generation on")
    parser.add_argument("--start-round", action="store_true", help="up: start the round, so SSobj, SSmob and the like fire")
    parser.add_argument("--init-timeout", type=int, default=300, help="up: seconds to wait for each world to initialise")
    parser.add_argument("--dir", help="where the worktrees and logs go")
    args = parser.parse_args()
    if args.pr is None and args.branch is None:
        args.branch = "HEAD"
    if args.pr is not None and args.branch is not None:
        parser.error("give a PR number or --branch, not both")

    try:
        repo = repo_root()
        folder = work_dir(args, repo)
        os.makedirs(folder, exist_ok=True)
        result = {"fetch": cmd_fetch, "up": cmd_up, "ci": cmd_ci, "down": cmd_down}[args.command](args, repo, folder)
    except Failure as e:
        result = {"error": str(e)}
    print(json.dumps(result, indent=1))
    sys.exit(1 if result.get("error") else 0)


if __name__ == "__main__":
    main()
