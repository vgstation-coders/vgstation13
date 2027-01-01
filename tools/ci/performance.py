#!/usr/bin/env python3
"""Measures how much work the server does, and compares two versions of the code. Used by
.github/workflows/performance.yml.

Usage:
  tools/ci/performance.py measure <results_dir> base=<dir> head=<dir> base-tests=<dir> head-tests=<dir>
      Builds the checkouts and runs them side by side, up to three times. Writes changes.json, runs.json, the logs, and
      run-<n>/<name>.json to <results_dir>. The -tests ones are further checkouts of the same two commits, for the
      build that runs the unit tests. The checkouts are modified in place and every other untracked or ignored file in
      them is deleted, so don't give it a working copy you care about. Needs DreamMaker and DreamDaemon on the PATH (dm
      and dd on Windows).
  tools/ci/performance.py compare <results_dir>
      Writes a Markdown report, to the job summary too when it runs in GitHub Actions.
  tools/ci/performance.py history <results_dir> <history.csv> <date> <commit>
      Adds head's main results to a CSV file, one per line.

What is measured
  - Starting the server on Box and a quiet round, by performance_benchmark.dm.
  - On that same server, using each type of object and mob that the change touches, by performance_objects.dm.
  - The unit tests, by performance_unit_tests.dm. A change can add one that uses what it adds.
  performance_changes.py finds what the change touches. The report says which of the procs and maps it changes weren't
  measured, because the results say nothing about those. A proc that only new or edited unit tests ran has nothing to be
  compared with either, so the report only gives its calls.

What is compared
  Proc calls, not time. The same code makes the same calls every time, to within 0.05%, while the time that a proc
  takes differs by 10% or more between two runs on one machine. performance_benchmark.dm explains what keeps the
  calls the same. They don't show a longer loop inside one proc, or work done by BYOND itself such as icon or list
  operations, so the report also lists procs that took much longer. Read that part with care. A proc that the change
  edits is listed for much less time than others. Nothing shows how long a proc waits.
  The calls are the same on another machine too, but the times are not, so both versions run in the same job. A base
  kept from an earlier job would have to go without that list.

Thresholds
  What a change adds or renames has nothing to be compared with, so it isn't pointed out for its proc calls, although
  they count in the totals. LIMITS are for what is worth a look in anything new, such as an object that adds more things
  to the world every time it is processed.
  A result past its threshold is worth a look. It isn't an error: new content costs something, and nothing here fails
  the job because of it, unless BLOCKING is turned on.

Runs
  When a run doesn't finish, or a result passes its threshold, both versions run again, without being compiled again,
  until a run is clean or there were MAX_RUNS. Only what passed its threshold in every finished run is pointed out.
"""
import csv
import itertools
import json
import os
import shutil
import subprocess
import sys
import time
from collections import Counter
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

import performance_changes

VG_DIR = Path(__file__).resolve().parents[2]
DME = "vgstation13.dme"
CI = "tools/ci/"
# What is added to each build, in this order.
BENCHMARKS = {
    "server": ("performance_common.dm", "performance_benchmark.dm", "performance_objects.dm"),
    "tests": ("performance_common.dm", "performance_unit_tests.dm"),
}
OPTIONS = {
    # Unit tests give the world a fixed random seed.
    "server": "#define UNIT_TESTS_ENABLED 1\n",
    # As in tools/travis/build.py, on test_tiny.
    "tests": "#define UNIT_TESTS_ENABLED 1\n#define UNIT_TESTS_AUTORUN 1\n#define UNIT_TESTS_STOP_SERVER_WHEN_DONE 1\n"
             "#define MAP_OVERRIDE 6\n#define GAMETICKER_LOBBY_DURATION 2 SECONDS\n",
}
# The map that each build starts on. They load a few smaller ones on it, and save which.
STATION_MAPS = {"server": "maps/tgstation.dmm", "tests": "maps/test_tiny.dmm"}
OBJECTS = CI + "performance_objects.json"
COMPILE_OPTIONS = "__DEFINES/__compile_options.dm"
CONFIG = "tools/travis/config/config.txt"
RESULTS = "data/performance"
# Seconds, about twice what they take in CI. The job's timeout-minutes has to cover MAX_RUNS runs.
COMPILE_TIMEOUT = 300
RUN_TIMEOUT = 360
MAX_RUNS = 3
# Whether `compare` fails the job for what passed its threshold in every run. Times never do.
BLOCKING = False
# Types to use. Each takes about a third of a second on a fast machine. A change to more has the most changed ones used.
MAX_OBJECTS = 100

# How much a result may grow before the report points it out: by this share, and by at least this amount.
# Two runs of the same code differ by up to 0.01% in the calls to start the server, 0.05% in those of the round and
# 0.06% in datums. Ten pull requests merged in December 2026 changed the first by up to 0.2%, and passed none of these.
THRESHOLDS = {
    "startup": (0.005, 0),
    "round": (0.01, 0),
    "subsystem startup": (0.05, 20000),
    "subsystem fire": (0.05, 250),
    "startup proc": (0.10, 20000),
    "round proc": (0.10, 2000),
    "atoms": (0.01, 0),
    "datums": (0.01, 0),
    "processing": (0.01, 10),
    # Heavy procs with the same calls took up to 2.3 times as long.
    "seconds": (2.0, 0.5),
    # For a proc that the change edits. None of 9,200 procs with the same code passed this in three runs out of three.
    "changed proc seconds": (2.0, 0.02),
    "unit test proc": (0.10, 5000),
    # An object that a change touches is expected to change.
    "object": (0.25, 1000),
    "object round": (0.25, 100),
}
# Pointed out from this on, unless it was already nearly as bad. Of 298 types that changed in December 2026, 11 would
# have passed one of these if they had been new.
LIMITS = {
    "idle processing": 1,
    # How many times the proc calls of one of them grow when there are 30 together.
    "crowding": 2,
    # How many things each one adds to the world every time it is processed.
    "makes": 0.1,
    # Times are in loops over every object in the world, measured in the same run: 14 milliseconds on a fast machine.
    "action loops": 0.7,
    # Making the icon for the chat takes most of it.
    "examine loops": 2,
    # To process 30 of them once.
    "round loops": 5,
}
ALREADY_BAD = 1.5
# Not compared in the unit tests. The garbage collector goes by the real clock, so it runs during whichever test happens
# to be waiting. A test that finds the z-levels full makes another one, of 30,000 turfs, and a new test can fill them.
NOT_IN_UNIT_TESTS = ("/datum/subsystem/garbage/", "/turf/New")
# How many rows of a table to show, unless more than that are flagged
MAX_ROWS = 10
MAX_LISTED = 100
SECONDS_TABLE = "Seconds in a proc itself"
OBJECT_TIMES_TABLE = "Milliseconds to use what changed"
TIME_TABLES = (SECONDS_TABLE, OBJECT_TIMES_TABLE)


def annotate(level, message):
    if os.environ.get("GITHUB_ACTIONS"):
        message = "::{} title=Performance::{}".format(level, message)
    print(message, flush=True)


# Measuring

def build_of(name):
    return "tests" if name.endswith("-tests") else "server"


def prepare(checkout, build, objects):
    """Adds the benchmark of this build to a checkout, and the types it should use."""
    # Both versions run this checkout's benchmark: the base may have an older one, or none.
    files = [CI + name for name in BENCHMARKS[build]]
    for path in files:
        (checkout / path).write_text((VG_DIR / path).read_text(encoding="utf-8"), encoding="utf-8")
    (checkout / OBJECTS).write_text(json.dumps(objects), encoding="utf-8")
    with open(checkout / DME, "a", encoding="utf-8") as file:
        file.writelines('\n#include "{}"\n'.format(path.replace("/", "\\")) for path in files)
    with open(checkout / COMPILE_OPTIONS, "a", encoding="utf-8") as file:
        file.write("\n" + OPTIONS[build])
    # Without holidays, which put other things on the station and so would change the results from day to day.
    config = (VG_DIR / CONFIG).read_text(encoding="utf-8")
    (checkout / "config/config.txt").write_text(config.replace("ALLOW_HOLIDAYS", ""), encoding="utf-8")
    # What reset() goes back to.
    git(checkout, "add", "--update")
    git(checkout, "add", "--force", *files, OBJECTS, "config/config.txt")


def git(checkout, *args):
    subprocess.run(["git", *args], cwd=checkout, check=True, stdout=subprocess.DEVNULL)


def reset(checkout, results_dir):
    """Puts a checkout back as it was before the server ran, so that nothing it saved reaches the next run."""
    keep = ["/vgstation13.dmb", "/vgstation13.rsc"]
    if results_dir.is_relative_to(checkout):
        keep.append("/" + results_dir.relative_to(checkout).as_posix())
    git(checkout, "checkout", "--", ".")
    git(checkout, "clean", "-ffdxq", *("--exclude=" + path for path in keep))


def run_logged(command, checkout, log, timeout, done=None):
    """Runs a program with its output in a log, until it ends or the file `done` exists. Returns the seconds it took,
    or None if it ran out of time."""
    start = time.monotonic()
    with open(log, "w") as file:
        process = subprocess.Popen(command, cwd=checkout, stdout=file, stderr=subprocess.STDOUT)
        try:
            while process.poll() is None and not (done and done.exists()):
                if time.monotonic() - start > timeout:
                    return None
                time.sleep(0.5)
        finally:
            process.kill()
            process.wait()
    return time.monotonic() - start


def read_json(path):
    # Names can have characters that aren't valid UTF-8.
    return json.loads(path.read_text(encoding="utf-8", errors="replace"))


def read_profile(path):
    """Returns the calls and the seconds of each proc."""
    procs = {}
    for entry in read_json(path):
        if "performance_benchmark" in entry["name"] or not entry["calls"]:
            continue
        # A proc defined in more than one place, or overridden on the same type, has several entries.
        cost = procs.setdefault(entry["name"], [0, 0])
        cost[0] += entry["calls"]
        cost[1] = round(cost[1] + entry["self"], 3)
    return procs


def read_objects(path):
    """Leaves out the types that stopped the benchmark's own code with a runtime."""
    objects = read_json(path) or {}  # DM writes an empty list as []
    return {name: results for name, results in objects.items()
            if results and "idle_processing" in results and None not in results.values()}


def compile_checkout(name, checkout, results_dir, compiler):
    """Returns what went wrong, or None."""
    dmb = checkout / "vgstation13.dmb"
    dmb.unlink(missing_ok=True)
    compile_log = results_dir / (name + "-compile.log")
    seconds = run_logged([compiler, DME], checkout, compile_log, COMPILE_TIMEOUT)
    if seconds is None or not dmb.exists():
        lines = compile_log.read_text(errors="replace").splitlines()
        errors = [line for line in lines if ":error" in line] or lines[-1:]
        return "it did not compile. " + " | ".join(errors[:3])
    print("{}: compiled in {:.0f} s".format(name, seconds), flush=True)
    return None


def run_benchmark(name, checkout, results_dir, run_dir, server):
    """Returns what went wrong, or None."""
    reset(checkout, results_dir)
    dmb = checkout / "vgstation13.dmb"
    # The world takes half a minute to delete itself, so it isn't waited for once the results are there.
    done = checkout / RESULTS / "done"
    server_log = run_dir / (name + "-server.log")
    seconds = run_logged([server, dmb.name, "-close", "-trusted"], checkout, server_log, RUN_TIMEOUT, done)
    if not done.exists():
        return "the server stopped before the benchmark finished. See {}/{}.".format(run_dir.name, server_log.name)
    print("{}: {} took {:.0f} s".format(name, run_dir.name, seconds), flush=True)

    build = build_of(name)
    maps = [STATION_MAPS[build], *read_json(checkout / RESULTS / "maps.json")]
    if build == "tests":
        tests = read_json(checkout / RESULTS / "unit_tests.json")
        results = {"unit_tests": tests, "unit_test_procs": dict.fromkeys(itertools.chain(*tests.values())),
                   "unit_test_maps": maps}
    else:
        results = read_json(checkout / RESULTS / "results.json")
        results["maps"] = maps
        results["objects"] = read_objects(checkout / RESULTS / "objects.json")
        results["files"] = {suffix: dmb.with_suffix(suffix).stat().st_size for suffix in (".dmb", ".rsc")}
    for profile in (checkout / RESULTS).glob("*_procs.json"):
        results[profile.stem] = read_profile(profile)
    (run_dir / (name + ".json")).write_text(json.dumps(results), encoding="utf-8")
    return None


def side_by_side(function, checkouts, *args):
    """Calls the function for every checkout at once. Returns what went wrong, by name."""
    with ThreadPoolExecutor() as pool:
        calls = {name: pool.submit(function, name, checkout, *args) for name, checkout in checkouts.items()}
    return {name: call.result() for name, call in calls.items() if call.result()}


def measure_all(results_dir, checkouts):
    windows = sys.platform in ("win32", "cygwin")
    compiler, server = (shutil.which(tool) for tool in (("dm", "dd") if windows else ("DreamMaker", "DreamDaemon")))
    if not compiler or not server:
        annotate("error", "BYOND's compiler and server are not on the PATH.")
        return 1
    shutil.rmtree(results_dir, ignore_errors=True)
    results_dir.mkdir(parents=True)

    changes = performance_changes.find_changes(checkouts["base"], checkouts["head"])
    objects = dict(itertools.islice(changes["objects"].items(), MAX_OBJECTS))
    changes["unused_objects"] = len(changes["objects"]) - len(objects)
    (results_dir / "changes.json").write_text(json.dumps(changes), encoding="utf-8")
    print("{} changed, and {} to use".format(
        plural(len(changes["procs"]), "proc"), plural(len(objects), "type")), flush=True)

    # One after the other: in CI this script is in the head, where preparing it rewrites the benchmark they both read.
    for name, checkout in checkouts.items():
        prepare(checkout, build_of(name), objects)
    # A compile error would only happen again, so it isn't retried.
    problems = side_by_side(compile_checkout, checkouts, results_dir, compiler)
    compiled = {name: checkout for name, checkout in checkouts.items() if name not in problems}
    runs = []
    while "head" in compiled and len(runs) < MAX_RUNS:
        run_dir = results_dir / "run-{}".format(len(runs) + 1)
        run_dir.mkdir()
        run_problems = side_by_side(run_benchmark, compiled, results_dir, run_dir, server)
        runs.append(run_problems)
        for name, problem in run_problems.items():
            annotate("warning", "{}, {}: {}".format(name, run_dir.name, problem))
        if run_problems:
            continue
        if "base" not in compiled:
            break
        flagged = passed(compare(*read_run(run_dir), changes))
        print("{}: {} results passed their threshold".format(run_dir.name, len(flagged)), flush=True)
        if not flagged:
            break
    (results_dir / "runs.json").write_text(json.dumps(runs), encoding="utf-8")

    for name in checkouts:
        if runs and name not in problems and not any(results_dir.glob("run-*/{}.json".format(name))):
            problems[name] = "no run finished."
    for name, problem in problems.items():
        # The base's problems aren't those of the change, and ci.yml runs the unit tests, so neither fails the job.
        annotate("error" if name == "head" else "warning", "Could not measure {}: {}".format(name, problem))
    return 1 if "head" in problems else 0


def read_run(run_dir):
    """The results of base and head, with those of their unit tests if both have them."""
    versions = [read_json(run_dir / name) for name in ("base.json", "head.json")]
    tests = [run_dir / name for name in ("base-tests.json", "head-tests.json")]
    if all(path.exists() for path in tests):
        for results, path in zip(versions, tests):
            results.update(read_json(path))
    return versions


# Comparing

def totals(results):
    """The main results, by the name the report gives them."""
    types = results["types"]
    atoms = sum(count for path, count in types.items() if path.startswith(("/area", "/turf", "/obj", "/mob", "/atom")))
    lists = results["lists_in_round"]
    return {
        "Proc calls to start the server": sum(calls for calls, _ in results["startup_procs"].values()),
        "Proc calls in 40 s of a quiet round": sum(calls for _, calls, _ in results["round"].values()),
        "Atoms after startup": atoms,
        "Other datums after startup": sum(types.values()) - atoms,
        "Machines and objects that keep processing": sum(
            lists.get(name, 0) for name in ("machines", "fast_machines", "processing_objects", "fast_objects")),
        "Seconds to start the server": results["startup_seconds"],
        "Size of the .dmb, in MB": results["files"][".dmb"] / 1e6,
        "Size of the .rsc, in MB": results["files"][".rsc"] / 1e6,
    }


TOTAL_THRESHOLDS = {
    "Proc calls to start the server": "startup",
    "Proc calls in 40 s of a quiet round": "round",
    "Atoms after startup": "atoms",
    "Other datums after startup": "datums",
    "Machines and objects that keep processing": "processing",
}


def passes(kind, base, head):
    share, amount = THRESHOLDS[kind]
    return head - base > base * share and head - base >= amount


def over_limit(kind, base, head):
    return head >= LIMITS[kind] and head >= ALREADY_BAD * (base or 0)


def number(value):
    if value is None:
        return ""
    if isinstance(value, bool):
        return "yes" if value else "no"
    if isinstance(value, int):
        return "{:,}".format(value)
    return "{:,.1f}".format(value) if value >= 1 else "{:.2g}".format(value)


def change(base, head):
    if not base:
        return "new" if head else "0%"
    share = (head - base) / base
    if share > 2:
        return "{:.0f} times".format(head / base)
    return "{:+.2%}".format(share) if abs(share) >= 0.0001 else "0%"


def table(title, rows, flagged):
    """Rows of (name, base, head, whether it passed its threshold), with those in `flagged` in bold."""
    lines = ["", "| {} | Base | This change | Difference |".format(title), "| --- | ---: | ---: | ---: |"]
    for name, base, head, _ in rows:
        difference = "**{}**".format(change(base, head)) if (title, name) in flagged else change(base, head)
        lines.append("| {} | {} | {} | {} |".format(name, number(base), number(head), difference))
    return lines


def short(path):
    return path.replace("/datum/subsystem/", "")


def init_calls(results):
    return {short(path): calls for path, (calls, _) in results["init"].items()}


def fire_calls(results):
    return {short(path): round(calls / fires) for path, (fires, calls, _) in results["round"].items() if fires}


def proc_calls(results, part):
    return {"`{}`".format(name): calls for name, (calls, _) in results[part + "_procs"].items()}


def proc_seconds(results, part):
    return {"`{}`".format(name): seconds for name, (_, seconds) in results[part + "_procs"].items()}


def procs_that_ran(results):
    return set().union(*(results[part] for part in results if part.endswith("_procs")))


def changed(label, kind, smallest, base, head, known=None):
    """Table rows for what changed by 1% and by `smallest` or more. Only the names in `known` can pass the threshold, if
    it is given."""
    for name in base.keys() | head.keys():
        old, new = base.get(name, 0), head.get(name, 0)
        if abs(new - old) >= max(smallest, old * 0.01):
            may_pass = known is None or name in known
            yield "{}, {}".format(name, label), old, new, may_pass and passes(kind, old, new)


def unit_test_calls(results, other, changed_tests):
    """Calls of each proc in the tests that both versions have and the change doesn't edit. Not by test: some work, such
    as making a z-level, is done by the first test that needs it, which is another one when a change adds a test."""
    calls = Counter()
    for test, procs in results.get("unit_tests", {}).items():
        if test in other["unit_tests"] and not any((test + "/").startswith(parent + "/") for parent in changed_tests):
            calls.update(procs)
    return {"`{}`".format(name): count for name, count in calls.items() if not name.startswith(NOT_IN_UNIT_TESTS)}


def object_rows(base, head):
    """The proc calls of what is new or changed by 1%, and everything past a limit."""
    for path, new in head["objects"].items():
        old = base["objects"].get(path)
        for key, label, kind, smallest in (("calls", "used", "object", 50),
                                           ("round_calls", "each time it is processed", "object round", 5)):
            before, after = old and round(old[key]), round(new[key])
            if abs(after - (before or 0)) >= max(smallest, (before or 0) * 0.01):
                flagged = before is not None and passes(kind, before, after)
                yield "`{}`, {}".format(path, label), before, after, flagged
        before = old and bool(old["idle_processing"])
        if over_limit("idle processing", before, bool(new["idle_processing"])):
            yield "`{}`, processed although nobody uses it".format(path), before, True, True
        if new["round_calls"] >= 10 and over_limit("crowding", old and old["crowding"], new["crowding"]):
            yield ("`{}`, how many times the calls of each grow with 30 together".format(path),
                   old and old["crowding"], new["crowding"], True)
        if over_limit("makes", old and old["makes"], new["makes"]):
            yield ("`{}`, things it makes each time it is processed".format(path),
                   old and old["makes"], new["makes"], True)


def object_time_rows(base, head):
    def is_slow(kind, before, after):
        return over_limit(kind, before and before / base["world_loop"], after / head["world_loop"])

    for path, new in head["objects"].items():
        old = base["objects"].get(path)
        for action, milliseconds in (new["milliseconds"] or {}).items():
            before = old and old["milliseconds"] and old["milliseconds"].get(action)
            if is_slow("examine loops" if action == "examine" else "action loops", before, milliseconds):
                yield "`{}`, {}".format(path, action), before, milliseconds, True
        before = old and old["round_milliseconds"]
        if is_slow("round loops", before, new["round_milliseconds"]):
            yield "`{}`, processing 30 once".format(path), before, new["round_milliseconds"], True


def biggest_first(*rows):
    """Those past their threshold come first of all, so that none is cut off."""
    return sorted(itertools.chain(*rows), key=lambda row: (not row[3], -abs(row[2] - (row[1] or 0)), row[0]))


def slow_rows(base, head, changed_procs):
    """The procs that took much longer."""
    rows = {}  # By name, as a changed proc can pass both thresholds
    for part, label in (("startup", "starting"), ("round", "round")):
        old, new = proc_seconds(base, part), proc_seconds(head, part)
        edited = {name for name in old if name.strip("`") in changed_procs}
        for row in itertools.chain(changed(label, "seconds", 0.5, old, new),
                                   changed(label, "changed proc seconds", 0.02, old, new, edited)):
            if row[3]:
                rows[row[0]] = row
    return biggest_first(rows.values())


def compare(base, head, changes):
    """The rows of each table of the report, by its title."""
    changed_tests = changes["tests"]
    base_totals, head_totals = totals(base), totals(head)
    total_rows = []
    for name, old in base_totals.items():
        new = head_totals[name]
        kind = TOTAL_THRESHOLDS.get(name)
        total_rows.append((name, old, new, bool(kind) and passes(kind, old, new)))
    # What the base doesn't have can't pass for its calls. Otherwise a proc that only got another name would.
    base_procs = {"`{}`".format(name) for name in procs_that_ran(base)}
    subsystem_rows = biggest_first(
        changed("starting", "subsystem startup", 1000, init_calls(base), init_calls(head), init_calls(base)),
        changed("each fire", "subsystem fire", 50, fire_calls(base), fire_calls(head), fire_calls(base)))
    proc_rows = biggest_first(
        changed("starting", "startup proc", 200, proc_calls(base, "startup"), proc_calls(head, "startup"), base_procs),
        changed("round", "round proc", 200, proc_calls(base, "round"), proc_calls(head, "round"), base_procs),
        changed("unit tests", "unit test proc", 500, unit_test_calls(base, head, changed_tests),
                unit_test_calls(head, base, changed_tests), base_procs))

    return {
        "Total": total_rows,
        "Subsystem, proc calls": subsystem_rows,
        "Proc, calls": proc_rows,
        "What changed, proc calls": biggest_first(object_rows(base, head)),
        SECONDS_TABLE: slow_rows(base, head, set(changes["procs"])),
        OBJECT_TIMES_TABLE: biggest_first(object_time_rows(base, head)),
    }


def passed(tables):
    """The table and name of each result that passed its threshold."""
    return {(title, row[0]) for title, rows in tables.items() for row in rows if row[3]}


def plural(count, noun):
    return "{} {}{}".format(count, noun, "" if count == 1 else "s")


def listed(names, most):
    more = " and {} more".format(len(names) - most) if len(names) > most else ""
    return ", ".join(names[:most]) + more


def folded(title, explanation, items):
    """The lines of a list that opens with a click."""
    lines = ["", "<details><summary>{}: {}</summary>".format(title, len(items)), "", explanation, ""]
    lines += ["- " + item for item in items[:MAX_LISTED]]
    if len(items) > MAX_LISTED:
        lines.append("- and {} more".format(len(items) - MAX_LISTED))
    return lines + ["", "</details>"]


def coverage(base, head, changes):
    """How many of the changed procs had their calls compared, and the lines that list the others."""
    procs = changes["procs"]
    if not procs:
        return "It changes no procs.", []
    in_tests = Counter()
    for calls in head.get("unit_tests", {}).values():
        in_tests.update(calls)
    compared_tests = unit_test_calls(head, base, changes["tests"])
    compared = {name for name in procs if "`{}`".format(name) in compared_tests or
                any(name in head[part] for part in ("startup_procs", "round_procs", "object_procs"))}
    only_in_tests = sorted((name for name in procs if name not in compared and in_tests[name]),
                           key=lambda name: (-in_tests[name], name))
    missed = [name for name in procs if name not in compared and not in_tests[name]]

    sentence = "Changed procs whose calls were compared: {} of {}.".format(len(compared), len(procs))
    if not compared:
        sentence = "**{}**".format(sentence)
    lines = []
    if only_in_tests:
        sentence += " {} more ran only in unit tests that can't be compared.".format(len(only_in_tests))
        lines += folded("Changed procs that ran only in unit tests that can't be compared",
                        "The change adds or edits these tests, or their calls differ from run to run, so there is "
                        "nothing to compare them with yet. This is how often they called each proc.",
                        ["`{}`: {}".format(name, number(in_tests[name])) for name in only_in_tests])
    if missed:
        lines += folded("Changed procs that never ran",
                        "Nothing here says how fast these are. A unit test that uses them would count their calls.",
                        ["`{}`".format(name) for name in missed])
    if lines:
        sentence += " The results say nothing about the others, listed at the end."
    if compared:
        sentence += (" Calls don't show waiting, and can miss slower work inside a proc, such as a longer loop or list "
                     "operation.")
    return sentence, lines


def maps_not_loaded(head, changes):
    loaded = head["maps"] + head.get("unit_test_maps", [])
    return ["`{}`".format(path) for path in changes["maps"] if path not in loaded]


def report(results_dir):
    """Returns the report, and what passed its threshold in every finished run."""
    lines = ["## Performance", ""]
    runs_file = results_dir / "runs.json"
    runs = read_json(runs_file) if runs_file.exists() else []
    changes_file = results_dir / "changes.json"
    changes = read_json(changes_file) if changes_file.exists() else {}
    finished = []
    for number_of_run in range(1, len(runs) + 1):
        run_dir = results_dir / "run-{}".format(number_of_run)
        if all((run_dir / name).exists() for name in ("base.json", "head.json")):
            base, head = read_run(run_dir)
            finished.append(compare(base, head, changes))
    if not finished:
        lines.append("There is no run in which both versions could be measured, so there is nothing to compare.")
        return "\n".join(lines) + "\n", set()

    results = [passed(tables) for tables in finished]
    flagged = set.intersection(*results)
    not_repeated = set.union(*results) - flagged
    if flagged:
        lines.append("**{} passed the suggested threshold**, in bold below. That is worth a look, but isn't always a "
                     "problem: new content costs something.".format(plural(len(flagged), "result")))
    elif not_repeated:
        lines.append("**Nothing passed the suggested thresholds in every run.**")
    else:
        lines.append("**Nothing passed the suggested thresholds.**")
    ran = "It took {}.".format(plural(len(runs), "run"))
    if len(finished) < len(runs):
        ran += " {} of them did not finish.".format(len(runs) - len(finished))
    if len(finished) > 1:
        ran += " The numbers are from the last finished run."
    compared, not_compared = coverage(base, head, changes)
    lines += ["", "{} {}".format(compared, ran)]
    if changes["unused_objects"]:
        lines[-1] += " It touches too many types to use them all: {} were left out.".format(changes["unused_objects"])
    maps = maps_not_loaded(head, changes)
    if maps:
        lines += ["", "**The results say nothing about these changed maps**, as neither the benchmark on Box nor the "
                  "unit tests load them: {}.".format(listed(maps, MAX_ROWS))]
    if "unit_tests" not in head:
        lines += ["", "The unit tests did not finish in both versions, so they are not compared."]
    if not_repeated:
        names = ["{} ({})".format(name, title.lower()) for title, name in sorted(not_repeated)]
        lines += ["", "Passed a threshold in one run but not in all, so probably chance: {}.".format(
            listed(names, MAX_ROWS))]

    for title, rows in finished[-1].items():
        if title in TIME_TABLES:
            # Times are only worth showing when they repeat.
            rows = [row for row in rows if (title, row[0]) in flagged]
            if not rows:
                continue
        elif not rows:
            lines += ["", "{}: no change of 1% or more.".format(title)]
            continue
        rows = sorted(rows, key=lambda row: (title, row[0]) not in flagged) if title != "Total" else rows
        # The flagged ones come first, and none of them is left out.
        shown = rows if title == "Total" else rows[:max(MAX_ROWS, sum((title, row[0]) in flagged for row in rows))]
        lines += table(title, shown, flagged)
        if len(rows) > len(shown):
            lines += ["", "{} smaller changes are not shown.".format(len(rows) - len(shown))]
        if title in TIME_TABLES:
            lines += ["", "Times are much less exact than calls, so check these before relying on them."]
    return "\n".join(lines + not_compared) + "\n", flagged


def add_to_history(results, history, date, commit):
    is_new = not history.exists()
    with open(history, "a", newline="", encoding="utf-8") as file:
        writer = csv.writer(file)
        if is_new:
            writer.writerow(("date", "commit", "result", "value"))
        for name, value in totals(results).items():
            writer.writerow((date, commit, name, round(value, 2)))
        for path, (calls, seconds) in results["init"].items():
            writer.writerow((date, commit, "Proc calls to start " + short(path), calls))
            writer.writerow((date, commit, "Seconds to start " + short(path), round(seconds or 0, 2)))
        for path, (fires, calls, milliseconds) in results["round"].items():
            if fires:
                writer.writerow((date, commit, "Proc calls in each fire of " + short(path), round(calls / fires)))
                writer.writerow((date, commit, "Milliseconds in each fire of " + short(path), round(milliseconds / fires, 2)))


def main():
    command, *args = sys.argv[1:] or [""]
    if command == "measure" and len(args) == 5:
        checkouts = dict(arg.split("=", 1) for arg in args[1:])
        return measure_all(Path(args[0]).resolve(), {name: Path(path).resolve() for name, path in checkouts.items()})
    if command == "compare" and len(args) == 1:
        text, flagged = report(Path(args[0]))
        print(text)
        if os.environ.get("GITHUB_STEP_SUMMARY"):
            with open(os.environ["GITHUB_STEP_SUMMARY"], "a", encoding="utf-8") as file:
                file.write(text)
        if BLOCKING and any(title not in TIME_TABLES for title, _ in flagged):
            return 1
        return 0
    if command == "history" and len(args) == 4:
        last = max(Path(args[0]).glob("run-*/head.json"))
        add_to_history(read_json(last), Path(args[1]), *args[2:])
        return 0
    print(__doc__)
    return 2


if __name__ == "__main__":
    sys.exit(main())
