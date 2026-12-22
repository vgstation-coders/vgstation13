#!/usr/bin/env python3
"""Measures how much work the server does to start and to run a quiet round, and compares two versions of the code.
Used by .github/workflows/performance.yml.

Usage:
  tools/ci/performance.py measure <results_dir> base=<checkout> head=<checkout>
      Builds both checkouts with tools/ci/performance_benchmark.dm in them, runs them side by side, and writes
      base.json, head.json and the logs to <results_dir>. The checkouts are modified in place, so don't give it a
      working copy you care about. Needs DreamMaker and DreamDaemon on the PATH (dm and dd on Windows).
  tools/ci/performance.py compare <results_dir>
      Writes a Markdown report, to the job summary too when it runs in GitHub Actions.
  tools/ci/performance.py history <results_dir> <history.csv> <date> <commit>
      Adds head's main results to a CSV file, one per line.

What is compared
  Proc calls, not time. The same code makes the same calls every time, to within 0.05%, while the time that a proc
  takes differs by 10% or more between two runs on one machine. performance_benchmark.dm explains what keeps the
  calls the same. They don't show a longer loop inside one proc, or work done by BYOND itself such as icon operations,
  so the report also lists procs that took much longer. Read that part with care.
  The calls are the same on another machine too, but the times are not, so both versions run in the same job. A base
  kept from an earlier job would have to go without that list.

Thresholds
  A result past its threshold is worth a look. It isn't an error: new content costs something, and nothing here fails
  the job because of it.
"""
import csv
import itertools
import json
import os
import shutil
import subprocess
import sys
import threading
import time
from pathlib import Path

VG_DIR = Path(__file__).resolve().parents[2]
DME = "vgstation13.dme"
BENCHMARK = "tools/ci/performance_benchmark.dm"
COMPILE_OPTIONS = "__DEFINES/__compile_options.dm"
CONFIG = "tools/travis/config/config.txt"
RESULTS = "data/performance"
# Seconds. In CI they took 17 and 127 when this was written.
COMPILE_TIMEOUT = 600
RUN_TIMEOUT = 600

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
}
MAX_ROWS = 10


def annotate(level, message):
    if os.environ.get("GITHUB_ACTIONS"):
        message = "::{} title=Performance::{}".format(level, message)
    print(message, flush=True)


# Measuring

def prepare(checkout):
    """Adds the benchmark to a checkout and turns on unit tests, which give the world a fixed random seed."""
    # Both versions run this checkout's benchmark: the base may have an older one, or none.
    benchmark = (VG_DIR / BENCHMARK).read_text(encoding="utf-8")
    (checkout / BENCHMARK).write_text(benchmark, encoding="utf-8")
    with open(checkout / DME, "a", encoding="utf-8") as file:
        file.write('\n#include "{}"\n'.format(BENCHMARK.replace("/", "\\")))
    with open(checkout / COMPILE_OPTIONS, "a", encoding="utf-8") as file:
        file.write("\n#define UNIT_TESTS_ENABLED 1\n")
    # Without holidays, which put other things on the station and so would change the results from day to day.
    config = (VG_DIR / CONFIG).read_text(encoding="utf-8")
    (checkout / "config/config.txt").write_text(config.replace("ALLOW_HOLIDAYS", ""), encoding="utf-8")
    shutil.rmtree(checkout / RESULTS, ignore_errors=True)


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


def measure(name, checkout, results_dir, tools, problems):
    compiler, server = tools
    prepare(checkout)

    dmb = checkout / "vgstation13.dmb"
    dmb.unlink(missing_ok=True)
    compile_log = results_dir / (name + "-compile.log")
    seconds = run_logged([compiler, DME], checkout, compile_log, COMPILE_TIMEOUT)
    if seconds is None or not dmb.exists():
        lines = compile_log.read_text(errors="replace").splitlines()
        errors = [line for line in lines if ":error" in line] or lines[-1:]
        problems[name] = "it did not compile. " + " | ".join(errors[:3])
        return
    print("{}: compiled in {:.0f} s".format(name, seconds), flush=True)

    # The world takes half a minute to delete itself, so it isn't waited for once the results are there.
    done = checkout / RESULTS / "done"
    server_log = results_dir / (name + "-server.log")
    seconds = run_logged([server, dmb.name, "-close", "-trusted"], checkout, server_log, RUN_TIMEOUT, done)
    if not done.exists():
        problems[name] = "the server stopped before the benchmark finished. See {}.".format(server_log.name)
        return
    print("{}: ran in {:.0f} s".format(name, seconds), flush=True)

    results = read_json(checkout / RESULTS / "results.json")
    results["startup_procs"] = read_profile(checkout / RESULTS / "startup.json")
    results["round_procs"] = read_profile(checkout / RESULTS / "round.json")
    results["files"] = {suffix: dmb.with_suffix(suffix).stat().st_size for suffix in (".dmb", ".rsc")}
    (results_dir / (name + ".json")).write_text(json.dumps(results), encoding="utf-8")


def measure_all(results_dir, checkouts):
    windows = sys.platform in ("win32", "cygwin")
    tools = [shutil.which(tool) for tool in (("dm", "dd") if windows else ("DreamMaker", "DreamDaemon"))]
    if not all(tools):
        annotate("error", "BYOND's compiler and server are not on the PATH.")
        return 1
    results_dir.mkdir(parents=True, exist_ok=True)
    problems = {}
    threads = [threading.Thread(target=measure, args=(name, checkout, results_dir, tools, problems))
               for name, checkout in checkouts.items()]
    for thread in threads:
        thread.start()
    for thread in threads:
        thread.join()
    for name in checkouts:
        if not (results_dir / (name + ".json")).exists():
            # The base's problems aren't those of the change, so they don't fail the job.
            annotate("warning" if name == "base" else "error", "Could not measure {}: {}".format(
                name, problems.get(name, "this script failed, see above.")))
    return 0 if (results_dir / "head.json").exists() else 1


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


def number(value):
    return "{:,}".format(value) if isinstance(value, int) else "{:,.1f}".format(value)


def change(base, head):
    if not base:
        return "new" if head else "0%"
    share = (head - base) / base
    if share > 2:
        return "{:.0f} times".format(head / base)
    return "{:+.2%}".format(share) if abs(share) >= 0.0001 else "0%"


def table(title, rows):
    """Rows of (name, base, head, whether it passed its threshold), with those that did in bold."""
    lines = ["", "| {} | Base | This change | Difference |".format(title), "| --- | ---: | ---: | ---: |"]
    for name, base, head, passed in rows:
        difference = "**{}**".format(change(base, head)) if passed else change(base, head)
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


def changed(label, kind, smallest, base, head):
    """Table rows for what changed by 1% and by `smallest` or more."""
    for name in base.keys() | head.keys():
        old, new = base.get(name, 0), head.get(name, 0)
        if abs(new - old) >= max(smallest, old * 0.01):
            yield "{}, {}".format(name, label), old, new, passes(kind, old, new)


def biggest_first(*rows):
    """Those past their threshold come first of all, so that none is cut off."""
    return sorted(itertools.chain(*rows), key=lambda row: (not row[3], -abs(row[2] - row[1]), row[0]))


def compare(base, head):
    base_totals, head_totals = totals(base), totals(head)
    total_rows = []
    for name, old in base_totals.items():
        new = head_totals[name]
        kind = TOTAL_THRESHOLDS.get(name)
        total_rows.append((name, old, new, bool(kind) and passes(kind, old, new)))
    subsystem_rows = biggest_first(
        changed("starting", "subsystem startup", 1000, init_calls(base), init_calls(head)),
        changed("each fire", "subsystem fire", 50, fire_calls(base), fire_calls(head)))
    proc_rows = biggest_first(
        changed("starting", "startup proc", 200, proc_calls(base, "startup"), proc_calls(head, "startup")),
        changed("round", "round proc", 200, proc_calls(base, "round"), proc_calls(head, "round")))
    slow_rows = biggest_first(
        changed("starting", "seconds", 0.5, proc_seconds(base, "startup"), proc_seconds(head, "startup")),
        changed("round", "seconds", 0.5, proc_seconds(base, "round"), proc_seconds(head, "round")))
    slow_rows = [row for row in slow_rows if row[3]]

    passed = sum(row[3] for row in total_rows + subsystem_rows + proc_rows)
    lines = ["## Performance", ""]
    if passed:
        lines.append("**{} result{} passed the suggested threshold**, in bold below. That is worth a look, but isn't "
                     "always a problem: new content costs something.".format(passed, "" if passed == 1 else "s"))
    else:
        lines.append("**Nothing passed the suggested thresholds.**")
    lines += table("Total", total_rows)
    for title, rows in (("Subsystem, proc calls", subsystem_rows), ("Proc, calls", proc_rows)):
        if not rows:
            lines += ["", "{}: no change of 1% or more.".format(title)]
            continue
        lines += table(title, rows[:MAX_ROWS])
        if len(rows) > MAX_ROWS:
            lines += ["", "{} smaller changes are not shown.".format(len(rows) - MAX_ROWS)]
    if slow_rows:
        lines += table("Seconds in a proc itself", slow_rows[:MAX_ROWS])
        lines += ["", "Times differ from run to run, so a proc in this last table may be there by chance."]
    return "\n".join(lines) + "\n"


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
    if command == "measure" and len(args) == 3:
        checkouts = dict(arg.split("=", 1) for arg in args[1:])
        return measure_all(Path(args[0]).resolve(), {name: Path(path).resolve() for name, path in checkouts.items()})
    if command == "compare" and len(args) == 1:
        paths = [Path(args[0]) / name for name in ("base.json", "head.json")]
        if all(path.exists() for path in paths):
            report = compare(*map(read_json, paths))
        else:
            report = "## Performance\n\nOne of the two versions could not be measured, so there is nothing to compare.\n"
        print(report)
        if os.environ.get("GITHUB_STEP_SUMMARY"):
            with open(os.environ["GITHUB_STEP_SUMMARY"], "a", encoding="utf-8") as file:
                file.write(report)
        return 0
    if command == "history" and len(args) == 4:
        add_to_history(read_json(Path(args[0]) / "head.json"), Path(args[1]), *args[2:])
        return 0
    print(__doc__)
    return 2


if __name__ == "__main__":
    sys.exit(main())
