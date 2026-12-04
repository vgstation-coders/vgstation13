#!/usr/bin/env python3
"""Compile the game with unit tests enabled and run them in a headless DreamDaemon.

Your checkout is never modified. The script snapshots it (HEAD plus any uncommitted
and untracked changes) into a throwaway git worktree, turns on the unit-test defines
there the same way CI does, compiles, runs the tests, and removes the worktree.

With --control, a second worktree at another commit (by default the merge-base with
upstream Bleeding-Edge) is built and tested in parallel, so failures that were already
there before your change are reported separately from new ones.

Examples:
    python tools/headless_test.py
    python tools/headless_test.py --control auto
    python tools/headless_test.py --map odyssey --control auto --json results.json
    python tools/headless_test.py --ref upstream/Bleeding-Edge --json base.json   # record a baseline
    python tools/headless_test.py --baseline-json base.json   # compare with an earlier --json run

Exit codes: 0 no (new) failures, 1 test failures, 2 build or run problem.
"""

import argparse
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

UPSTREAM_SLUG = "vgstation-coders/vgstation13"
UPSTREAM_BRANCH = "Bleeding-Edge"
DEFAULT_MAP = "test_tiny"
TEST_LINE_RE = re.compile(r"UNIT TEST (PASS|FAIL): (\S+)")
REASON_RE = re.compile(r"^\s*REASON #\d+: (.*)")
COMPILE_SUMMARY_RE = re.compile(r"(\d+) errors?, (\d+) warnings?")
DIAGNOSTIC_RE = re.compile(r":\d+:(error|warning)\b")


def log(msg):
    print(msg, flush=True)


def git(args, cwd, check=True, input_bytes=None):
    result = subprocess.run(["git"] + args, cwd=cwd, input=input_bytes,
                            stdout=subprocess.PIPE, stderr=subprocess.PIPE)
    if check and result.returncode != 0:
        raise RuntimeError("git {} failed: {}".format(" ".join(args), result.stderr.decode(errors="replace").strip()))
    return result.stdout


def find_byond_tools(byond_dir):
    """Return (compiler, server) paths for DreamMaker and DreamDaemon."""
    candidates = []
    if byond_dir:
        candidates.append(byond_dir)
    for var in ("BYOND_SYSTEM", "BYOND_DIR"):
        if os.environ.get(var):
            candidates.append(os.environ[var])
    if os.name == "nt":
        for base in (os.environ.get("ProgramFiles(x86)"), os.environ.get("ProgramFiles")):
            if base:
                candidates.append(os.path.join(base, "BYOND"))
        names = ("dm.exe", "dd.exe")
    else:
        candidates += [os.path.expanduser("~/byond"), "/usr/local/byond", "/usr/share/byond"]
        names = ("DreamMaker", "DreamDaemon")

    for base in candidates:
        for sub in ("bin", ""):
            compiler = os.path.join(base, sub, names[0])
            server = os.path.join(base, sub, names[1])
            if os.path.isfile(compiler) and os.path.isfile(server):
                return compiler, server
    compiler, server = shutil.which(names[0]), shutil.which(names[1])
    if compiler and server:
        return compiler, server
    raise RuntimeError("Could not find {} and {}. Pass --byond <BYOND install dir> or set BYOND_SYSTEM.".format(*names))


def map_number(repo, wanted):
    """Translate a map name (odyssey, test_tiny.dm) or number into its MAP_OVERRIDE value."""
    if wanted.isdigit():
        return int(wanted)
    with open(os.path.join(repo, "maps", "_map_override.dm"), encoding="utf-8", errors="replace") as f:
        text = f.read()
    table = {name.lower(): int(num) for num, name in
             re.findall(r"MAP_OVERRIDE == (\d+)\s*#undef MAP_OVERRIDE\s*#include \"([^\"]+)\.dm\"", text)}
    key = wanted.lower()
    if key.endswith(".dm"):
        key = key[:-3]
    if key not in table:
        raise RuntimeError("Unknown map '{}'. Known maps: {}".format(wanted, ", ".join(sorted(table))))
    return table[key]


def upstream_merge_base(repo):
    """Merge-base of HEAD and upstream Bleeding-Edge, fetching the branch first."""
    remotes = git(["remote", "-v"], repo).decode().splitlines()
    remote = None
    for line in remotes:
        parts = line.split()
        if len(parts) >= 2 and UPSTREAM_SLUG in parts[1]:
            remote = parts[0]
            break
    if remote is None:
        remote = "origin"
    git(["fetch", "--quiet", remote, UPSTREAM_BRANCH], repo)
    return git(["merge-base", "HEAD", "{}/{}".format(remote, UPSTREAM_BRANCH)], repo).decode().strip()


def add_worktree(repo, path, ref):
    git(["worktree", "add", "--quiet", "--detach", path, ref], repo)


def copy_local_changes(repo, worktree):
    """Carry uncommitted tracked changes and untracked files into the snapshot worktree."""
    diff = git(["diff", "HEAD", "--binary"], repo)
    if diff.strip():
        git(["apply", "--binary", "--whitespace=nowarn"], worktree, input_bytes=diff)
    untracked = git(["ls-files", "--others", "--exclude-standard", "-z"], repo).decode().split("\0")
    for rel in filter(None, untracked):
        dest = os.path.join(worktree, rel)
        os.makedirs(os.path.dirname(dest) or worktree, exist_ok=True)
        shutil.copy2(os.path.join(repo, rel), dest)
    return bool(diff.strip()), len([u for u in untracked if u])


def enable_unit_tests(worktree, map_num):
    # Same defines CI appends in tools/travis/build.py. The #undefs make this safe even
    # when the developer's own __compile_options.dm already defines some of them.
    defines = {
        "UNIT_TESTS_ENABLED": "1",
        "UNIT_TESTS_AUTORUN": "1",
        "UNIT_TESTS_STOP_SERVER_WHEN_DONE": "1",
        "MAP_OVERRIDE": str(map_num),
        "GAMETICKER_LOBBY_DURATION": "2 SECONDS",
    }
    with open(os.path.join(worktree, "__DEFINES", "__compile_options.dm"), "a", encoding="utf-8") as f:
        f.write("\n// Added by tools/headless_test.py\n")
        for name, value in defines.items():
            f.write("#ifdef {0}\n#undef {0}\n#endif\n#define {0} {1}\n".format(name, value))
    os.makedirs(os.path.join(worktree, "config"), exist_ok=True)
    shutil.copy2(os.path.join(worktree, "tools", "travis", "config", "config.txt"),
                 os.path.join(worktree, "config", "config.txt"))


def compile_world(compiler, worktree, timeout):
    started = time.time()
    result = subprocess.run([compiler, os.path.join(worktree, "vgstation13.dme")], cwd=worktree,
                            stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=timeout)
    output = result.stdout.decode(errors="replace")
    summary = COMPILE_SUMMARY_RE.findall(output)
    errors = int(summary[-1][0]) if summary else None
    warnings = int(summary[-1][1]) if summary else None
    diagnostics = [line.strip() for line in output.splitlines() if DIAGNOSTIC_RE.search(line)]
    # CI fails the build on warnings as well as errors (tools/ci/annotate_byond.py), so this does too.
    ok = result.returncode == 0 and errors == 0 and warnings == 0
    return {
        "ok": ok,
        "errors": errors,
        "warnings": warnings,
        "diagnostics": diagnostics[:50],
        "seconds": round(time.time() - started),
        "tail": "" if ok else "\n".join(output.splitlines()[-30:]),
    }


def free_port():
    with socket.socket(socket.AF_INET, socket.SOCK_STREAM) as s:
        s.bind(("127.0.0.1", 0))
        return s.getsockname()[1]


def run_world(server, worktree, timeout):
    started = time.time()
    args = [server, os.path.join(worktree, "vgstation13.dmb"), str(free_port()), "-trusted", "-close", "-invisible"]
    timed_out = False
    try:
        result = subprocess.run(args, cwd=worktree, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=timeout)
        output = result.stdout.decode(errors="replace")
        code = result.returncode
    except subprocess.TimeoutExpired as e:
        output = (e.stdout or b"").decode(errors="replace")
        code = None
        timed_out = True

    tests = {}
    current = None
    for line in output.splitlines():
        match = TEST_LINE_RE.search(line)
        if match:
            status, path = match.groups()
            current = path
            entry = tests.setdefault(path, {"status": status, "reasons": []})
            # A test can print more than once if something sleeps during the run. Keep the worst result.
            if status == "FAIL":
                entry["status"] = "FAIL"
            continue
        reason = REASON_RE.match(line)
        if reason and current:
            if reason.group(1) not in tests[current]["reasons"]:
                tests[current]["reasons"].append(reason.group(1))
            continue
        current = None

    runtimes = [line.strip() for line in output.splitlines() if "runtime error:" in line]
    return {
        "ok": bool(tests) and not timed_out,
        "timed_out": timed_out,
        "exit_code": code,
        "seconds": round(time.time() - started),
        "tests": tests,
        "runtime_errors": runtimes[:50],
        "tail": "" if tests else "\n".join(output.splitlines()[-40:]),
    }


def build_and_test(label, compiler, server, worktree, args):
    log("[{}] compiling...".format(label))
    build = compile_world(compiler, worktree, args.compile_timeout)
    if not build["ok"]:
        log("[{}] compile FAILED ({} errors, {} warnings)".format(label, build["errors"], build["warnings"]))
        return {"build": build, "run": None}
    log("[{}] compiled in {}s ({} warnings), running tests...".format(label, build["seconds"], build["warnings"]))
    run = run_world(server, worktree, args.timeout)
    log("[{}] tests finished in {}s".format(label, run["seconds"]))
    return {"build": build, "run": run}


def failures(result):
    if not result or not result["run"]:
        return set()
    return {path for path, t in result["run"]["tests"].items() if t["status"] == "FAIL"}


def report(head, control, control_ref):
    lines = []
    for label, res in (("change", head), ("control", control)):
        if res is None:
            continue
        build = res["build"]
        if not build["ok"]:
            lines.append("[{}] COMPILE FAILED: {} errors, {} warnings (CI fails on either)".format(
                label, build["errors"], build["warnings"]))
            lines += ["    " + l for l in build["diagnostics"][:20]] or ["    " + l for l in build["tail"].splitlines()]
            continue
        run = res["run"]
        if run["timed_out"]:
            lines.append("[{}] DreamDaemon TIMED OUT after {}s".format(label, run["seconds"]))
        if not run["tests"]:
            lines.append("[{}] no unit test output found. Last lines of DreamDaemon output:".format(label))
            lines += ["    " + l for l in run["tail"].splitlines()]
            continue
        total = len(run["tests"])
        failed = sorted(failures(res))
        lines.append("[{}] {} tests, {} passed, {} failed, {} runtime errors logged".format(
            label, total, total - len(failed), len(failed), len(run["runtime_errors"])))

    head_fail = failures(head)
    if control is not None and control["run"] and control["run"]["tests"]:
        control_fail = failures(control)
        new = sorted(head_fail - control_fail)
        old = sorted(head_fail & control_fail)
        fixed = sorted(control_fail - head_fail)
        lines.append("")
        lines.append("Compared with control {}:".format(control_ref[:10]))
        lines.append("  NEW failures (caused by the change): {}".format(len(new)))
        for path in new:
            lines.append("    {}".format(path))
            for reason in head["run"]["tests"][path]["reasons"][:5]:
                lines.append("        {}".format(reason))
        lines.append("  Pre-existing failures (also fail on control): {}".format(", ".join(old) or "none"))
        lines.append("  Fixed by the change: {}".format(", ".join(fixed) or "none"))
    elif head["run"] and head_fail:
        lines.append("")
        lines.append("Failures (run with --control auto to see which ones already fail upstream):")
        for path in sorted(head_fail):
            lines.append("    {}".format(path))
            for reason in head["run"]["tests"][path]["reasons"][:5]:
                lines.append("        {}".format(reason))
    if head["run"] and head["run"]["runtime_errors"]:
        lines.append("")
        lines.append("First runtime errors in the change's run:")
        lines += ["    " + l for l in head["run"]["runtime_errors"][:10]]
    return "\n".join(lines)


def exit_code(head, control):
    if not head["build"]["ok"] or not head["run"] or not head["run"]["ok"]:
        return 2
    head_fail = failures(head)
    if control is not None and control["run"] and control["run"]["tests"]:
        return 1 if head_fail - failures(control) else 0
    return 1 if head_fail else 0


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--map", default=DEFAULT_MAP, help="map name or MAP_OVERRIDE number (default: test_tiny, as CI uses)")
    parser.add_argument("--control", metavar="REF", help="also test REF and compare; 'auto' = merge-base with upstream Bleeding-Edge")
    parser.add_argument("--ref", metavar="REF",
                        help="test this commit instead of your working tree (e.g. to record a baseline)")
    parser.add_argument("--baseline-json", metavar="PATH",
                        help="compare against an earlier --json result instead of building a control "
                             "(lets several runs share one baseline)")
    parser.add_argument("--timeout", type=int, default=1200, help="seconds to let DreamDaemon run (default 1200)")
    parser.add_argument("--compile-timeout", type=int, default=900, help="seconds to let the compiler run (default 900)")
    parser.add_argument("--byond", help="BYOND install directory (default: auto-detect)")
    parser.add_argument("--json", metavar="PATH", help="also write full results as JSON to PATH")
    parser.add_argument("--keep", action="store_true", help="keep the throwaway worktrees for inspection")
    args = parser.parse_args()

    repo = git(["rev-parse", "--show-toplevel"], os.getcwd()).decode().strip()
    if args.control and args.baseline_json:
        log("error: use --control or --baseline-json, not both")
        return 2
    baseline = None
    try:
        compiler, server = find_byond_tools(args.byond)
        map_num = map_number(repo, args.map)
        if args.baseline_json:
            with open(args.baseline_json, encoding="utf-8") as f:
                saved = json.load(f)
            if saved.get("map") != map_num:
                raise RuntimeError("baseline was run on map {} but this run uses map {}".format(saved.get("map"), map_num))
            baseline = (saved["change"], saved["head"])
        control_ref = None
        if args.control:
            control_ref = upstream_merge_base(repo) if args.control == "auto" else \
                git(["rev-parse", "--verify", args.control + "^{commit}"], repo).decode().strip()
    except (RuntimeError, OSError) as e:
        log("error: {}".format(e))
        return 2

    tmp = tempfile.mkdtemp(prefix="vg-headless-")
    head_wt = os.path.join(tmp, "change")
    control_wt = os.path.join(tmp, "control")
    created = []
    try:
        if args.ref:
            head_sha = git(["rev-parse", "--verify", args.ref + "^{commit}"], repo).decode().strip()
            log("Checking out {} into {}".format(head_sha[:10], head_wt))
            add_worktree(repo, head_wt, head_sha)
            created.append(head_wt)
            dirty = False
        else:
            head_sha = git(["rev-parse", "HEAD"], repo).decode().strip()
            log("Snapshotting {} (HEAD {} plus local changes) into {}".format(repo, head_sha[:10], head_wt))
            add_worktree(repo, head_wt, head_sha)
            created.append(head_wt)
            dirty, untracked = copy_local_changes(repo, head_wt)
            log("  uncommitted changes: {}, untracked files copied: {}".format("yes" if dirty else "no", untracked))
        enable_unit_tests(head_wt, map_num)
        if control_ref:
            log("Control: {} in {}".format(control_ref[:10], control_wt))
            add_worktree(repo, control_wt, control_ref)
            created.append(control_wt)
            enable_unit_tests(control_wt, map_num)
        log("Map override {} ({}). DM: {}".format(map_num, args.map, compiler))

        with concurrent.futures.ThreadPoolExecutor(max_workers=2) as pool:
            head_future = pool.submit(build_and_test, "change", compiler, server, head_wt, args)
            control_future = pool.submit(build_and_test, "control", compiler, server, control_wt, args) if control_ref else None
            head = head_future.result()
            control = control_future.result() if control_future else None
        if baseline:
            control, control_ref = baseline

        log("")
        log(report(head, control, control_ref or ""))
        if args.json:
            with open(args.json, "w", encoding="utf-8") as f:
                json.dump({"head": head_sha, "dirty": dirty, "control_ref": control_ref, "map": map_num,
                           "change": head, "control": control}, f, indent=2)
        return exit_code(head, control)
    except (RuntimeError, OSError, subprocess.TimeoutExpired) as e:
        log("error: {}".format(e))
        return 2
    finally:
        if args.keep:
            log("Kept worktrees under {}".format(tmp))
        else:
            for wt in created:
                git(["worktree", "remove", "--force", wt], repo, check=False)
            shutil.rmtree(tmp, ignore_errors=True)
            git(["worktree", "prune"], repo, check=False)


if __name__ == "__main__":
    sys.exit(main())
