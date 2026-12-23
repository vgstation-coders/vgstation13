#!/usr/bin/env python3
"""Measures how much work the server does to start and to run a quiet round, and compares two versions of the code.
Used by .github/workflows/performance.yml.

Usage:
  tools/ci/performance.py measure <results_dir> base=<checkout> head=<checkout>
      Builds both checkouts with tools/ci/performance_benchmark.dm in them and runs them side by side, up to three
      times. Writes runs.json, the logs, and run-<n>/base.json and head.json to <results_dir>. The checkouts are
      modified in place and every other untracked or ignored file in them is deleted, so don't give it a working
      copy you care about. Needs DreamMaker and DreamDaemon on the PATH (dm and dd on Windows).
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
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

VG_DIR = Path(__file__).resolve().parents[2]
DME = "vgstation13.dme"
BENCHMARK = "tools/ci/performance_benchmark.dm"
COMPILE_OPTIONS = "__DEFINES/__compile_options.dm"
CONFIG = "tools/travis/config/config.txt"
RESULTS = "data/performance"
# Seconds. In CI they took 17 and 127 when this was written. The job's timeout-minutes has to cover MAX_RUNS runs.
COMPILE_TIMEOUT = 300
RUN_TIMEOUT = 300
MAX_RUNS = 3
# Whether `compare` fails the job for what passed its threshold in every run. Times never do.
BLOCKING = False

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
SECONDS_TABLE = "Seconds in a proc itself"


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
    # What reset() goes back to.
    git(checkout, "add", "--update")
    git(checkout, "add", "--force", BENCHMARK, "config/config.txt")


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

    results = read_json(checkout / RESULTS / "results.json")
    results["startup_procs"] = read_profile(checkout / RESULTS / "startup.json")
    results["round_procs"] = read_profile(checkout / RESULTS / "round.json")
    results["files"] = {suffix: dmb.with_suffix(suffix).stat().st_size for suffix in (".dmb", ".rsc")}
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

    # One after the other: in CI this script is in the head, where preparing it rewrites the benchmark they both read.
    for checkout in checkouts.values():
        prepare(checkout)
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
        flagged = passed(compare(*read_run(run_dir)))
        print("{}: {} results passed their threshold".format(run_dir.name, len(flagged)), flush=True)
        if not flagged:
            break
    (results_dir / "runs.json").write_text(json.dumps(runs), encoding="utf-8")

    for name in checkouts:
        if runs and name not in problems and not any(results_dir.glob("run-*/{}.json".format(name))):
            problems[name] = "no run finished."
    for name, problem in problems.items():
        # The base's problems aren't those of the change, so they don't fail the job.
        annotate("warning" if name == "base" else "error", "Could not measure {}: {}".format(name, problem))
    return 1 if "head" in problems else 0


def read_run(run_dir):
    return [read_json(run_dir / name) for name in ("base.json", "head.json")]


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
    """The rows of each table of the report, by its title."""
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

    return {
        "Total": total_rows,
        "Subsystem, proc calls": subsystem_rows,
        "Proc, calls": proc_rows,
        SECONDS_TABLE: slow_rows,
    }


def passed(tables):
    """The table and name of each result that passed its threshold."""
    return {(title, row[0]) for title, rows in tables.items() for row in rows if row[3]}


def plural(count, noun):
    return "{} {}{}".format(count, noun, "" if count == 1 else "s")


def report(results_dir):
    """Returns the report, and what passed its threshold in every finished run."""
    lines = ["## Performance", ""]
    runs_file = results_dir / "runs.json"
    runs = read_json(runs_file) if runs_file.exists() else []
    finished = []
    for number_of_run in range(1, len(runs) + 1):
        run_dir = results_dir / "run-{}".format(number_of_run)
        if all((run_dir / name).exists() for name in ("base.json", "head.json")):
            finished.append(compare(*read_run(run_dir)))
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
    lines += ["", ran]
    if not_repeated:
        names = ["{} ({})".format(name, title.lower()) for title, name in sorted(not_repeated)]
        lines += ["", "Passed a threshold in one run but not in all, so probably chance: {}{}.".format(
            ", ".join(names[:MAX_ROWS]), " and {} more".format(len(names) - MAX_ROWS) if len(names) > MAX_ROWS else "")]

    for title, rows in finished[-1].items():
        if title == SECONDS_TABLE:
            # Times are only worth showing when they repeat.
            rows = [row for row in rows if (title, row[0]) in flagged]
            if not rows:
                continue
        elif not rows:
            lines += ["", "{}: no change of 1% or more.".format(title)]
            continue
        rows = sorted(rows, key=lambda row: (title, row[0]) not in flagged) if title != "Total" else rows
        shown = rows if title == "Total" else rows[:MAX_ROWS]
        lines += table(title, shown, flagged)
        if len(rows) > len(shown):
            lines += ["", "{} smaller changes are not shown.".format(len(rows) - len(shown))]
        if title == SECONDS_TABLE:
            lines += ["", "Times are much less exact than calls, so check these before relying on them."]
    return "\n".join(lines) + "\n", flagged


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
        text, flagged = report(Path(args[0]))
        print(text)
        if os.environ.get("GITHUB_STEP_SUMMARY"):
            with open(os.environ["GITHUB_STEP_SUMMARY"], "a", encoding="utf-8") as file:
                file.write(text)
        if BLOCKING and any(title != SECONDS_TABLE for title, _ in flagged):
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
