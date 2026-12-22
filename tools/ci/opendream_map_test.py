#!/usr/bin/env python3
"""Compiles one map with OpenDream's DMCompiler and, unless --compile-only is given, boots it on
OpenDreamServer. Used by .github/workflows/opendream_maps.yml.

The boot works like the unit test run in ci.yml: unit tests compiled in, a short lobby, the round
starts on its own, the unit tests run, and then the world deletes itself, which stops the server.

Usage: tools/ci/opendream_map_test.py [--map <n>] [--compile-only | --report-only] <opendream_dir> <log_dir>
  --map <n>       Use the map that "#define MAP_OVERRIDE <n>" selects (see __DEFINES/__compile_options.dm).
                  Without it, a boot uses test_tiny, the map the unit test build selects, and --compile-only
                  uses the map vgstation13.dme includes.
  --compile-only  Compile the map as a server would run it, without unit tests, and don't boot it.
                  Run it before any boot in the same checkout: a boot adds the unit test defines.
  --report-only   Boot, but report the boot's problems as warnings and exit 0 for them. A compile error
                  still fails.
  opendream_dir   OpenDream checkout with DMCompiler and OpenDreamServer built (bin/DMCompiler, bin/Content.Server).
  log_dir         Where compiler.log and server.log are written.

This checkout is modified in place (compile options, od_lints.dm, config, rust_g), so don't run it on a
working copy you care about.

Environment:
  OD_BOOT_TIMEOUT  Seconds the server may run before it is killed and the boot fails. Default 1500.

What fails
  A compile error always fails. Unless --report-only is given, a boot fails if:
   - the server exits with an error, or doesn't shut down within the timeout;
   - no unit test ran, which means the round never started;
   - a DM runtime error or a failed unit test is not a known problem of the map.

Known problems
  tools/ci/opendream_known_problems/<map>.txt lists the runtimes and failed unit tests a map is known to
  have on OpenDream, so that only new ones fail the boot. A map with no file has none. One problem per
  line, written as this script prints it:
      Runtime in <file>: <message>
      UNIT TEST FAIL: <test type>
  (or the text of one of the other runtime forms listed at RUNTIME_RE). Blank lines and lines that start
  with # are ignored. A runtime's line number is left out, so that editing the file above it doesn't
  change the entry. The match is exact and counts aren't compared: a listed runtime may occur any number
  of times.
   - Fixed a problem? Delete its line. A listed problem that didn't occur is reported as a notice, but it
     doesn't fail the boot, because some of them depend on what the round randomly generates.
   - The boot fails on a problem the change didn't cause? It prints the lines to add.
  Changing a map's file makes the workflow boot that map (see opendream_maps.py).
"""
import argparse
import os
import re
import shutil
import signal
import subprocess
import sys
import threading
import time
import urllib.request
from pathlib import Path

VG_DIR = Path(__file__).resolve().parents[2]
COMPILE_OPTIONS = "__DEFINES/__compile_options.dm"
MAP_OVERRIDE_FILE = "maps/_map_override.dm"
DME = "vgstation13.dme"
OD_LINTS = "tools/ci/od_lints.dm"
KNOWN_PROBLEMS_DIR = "tools/ci/opendream_known_problems"

WINDOWS = sys.platform in ("win32", "cygwin", "msys")
EXE = ".exe" if WINDOWS else ""
RUST_G_FILE = "rust_g64.dll" if WINDOWS else "librust_g64.so"

# GitHub shows at most 10 error annotations per step.
MAX_COMPILE_ANNOTATIONS = 10
MAX_SUMMARY_LINES = 50
# After the timeout the server gets this long to stop on SIGTERM before it is killed (not on Windows).
KILL_AFTER_SECONDS = 30

ANSI_RE = re.compile(r"\x1b\[[0-9;]*m")
# DMCompiler reports an error as "Error OD<code> at <file>:<line>:<column>: <message>", with <file>
# relative to the repository, so each one can be annotated on its line.
COMPILE_ERROR_RE = re.compile(r"^Error (OD[0-9]+) at ([^:]+):([0-9]+):([0-9]+): (.*)$")

# The first line of a server log entry is "[LEVL] sawmill: text"; what the world logs has the sawmill
# "world.log". The lines of a multi-line message follow as they are, and /world/Error indents the details
# of a runtime, so those are "[LEVL] world.log:   detail".
ENTRY_RE = re.compile(r"^\[[A-Z]+\] ")
DETAIL_MARK = "world.log:  "
ENTRY_PREFIX_RE = re.compile(r"^\[[A-Z]+\] (?:world\.log: )?(?:\[[0-9:]+\] )?")
# A DM runtime error reaches the log in one of these forms:
#  - "Runtime in <file>,<line>: <message>"                 /world/Error (code/modules/error_handler/error_handler.dm)
#  - "Skipped <n> runtimes in <file>,<line>: <message>"    /world/Error, for a runtime it silenced as spam
#  - "Uncaught exception: ..."                             /world/Error, for a non-/exception throw
#  - "Exception occurred: ..."                             OpenDream's default /world/Error, used when ours defers
#                                                          to it (a runtime early in initialization)
#  - "CRITICAL: An error occurred in /world/Error()"       OpenDream, when /world/Error itself runtimes
# Only the first line of a log entry counts. That skips the indented details that /world/Error prints after
# "Runtime in" (they include OpenDream's "Exception occurred:" text again) and the copy of a runtime in a
# failed unit test's "REASON #n:" lines.
RUNTIME_RE = re.compile(
    r"Runtime in |Skipped [0-9]+ runtimes in |Uncaught exception: |Exception occurred: "
    r"|CRITICAL: An error occurred in /world/Error\(\)"
)
LOCATED_RUNTIME_RE = re.compile(r"(?:Runtime|Skipped [0-9]+ runtimes) in (.+?),[0-9]+: (.*)$")
# "UNIT TEST PASS: <test type> <duration>s", and FAIL followed by "REASON #n:" lines.
UNIT_TEST_RE = re.compile(r"UNIT TEST (PASS|FAIL): (\S+)")
# The master controller logs this once the map is loaded and initialized, before the lobby.
INIT_RE = re.compile(r"Initializations complete\. Took ([0-9.]+) seconds")

OVERRIDE_DEFINE_RE = re.compile(r"^[ \t]*#define[ \t]+MAP_OVERRIDE(?:[ \t]+([0-9]+))?(?:[ \t].*)?\r?$\n?", re.MULTILINE)
OVERRIDE_BRANCH_RE = re.compile(r"^\s*#(?:el)?if\s+MAP_OVERRIDE\s*==\s*([0-9]+)\s*$")
BRANCH_END_RE = re.compile(r"^\s*#(?:elif|else|endif)\b")
INCLUDE_RE = re.compile(r'^\s*#include\s+"([^"]+)"')
# The .dme's map line, as tools/travis/build.py matches it.
DME_MAP_RE = re.compile(r'^#include "maps\\([a-zA-Z0-9][a-zA-Z0-9_]*)\.dm"')
EXPORT_RE = re.compile(r"^\s*export\s+([A-Za-z_][A-Za-z0-9_]*)=(\S*)")


def annotate(level, message):
    """Prints a GitHub Actions annotation when running in Actions, plain text otherwise."""
    if os.environ.get("GITHUB_ACTIONS"):
        print(f"::{level}::{message}")
    else:
        print(f"{level.upper()}: {message}")


def summary(*lines):
    path = os.environ.get("GITHUB_STEP_SUMMARY")
    if path:
        with open(path, "a", encoding="utf-8", newline="\n") as file:
            file.write("\n".join(lines) + "\n")


def summary_block(title, lines):
    shown = lines[:MAX_SUMMARY_LINES]
    if len(lines) > len(shown):
        shown.append(f"... and {len(lines) - len(shown)} more")
    summary("", f"#### {title}", "```", *shown, "```")


def read_text(path):
    # newline="" keeps the file's line endings, so writing it back changes nothing else.
    with open(path, encoding="utf-8", errors="surrogateescape", newline="") as file:
        return file.read()


def write_text(path, text):
    with open(path, "w", encoding="utf-8", errors="surrogateescape", newline="") as file:
        file.write(text)


def dependencies():
    """The versions dependencies.sh exports."""
    found = {}
    for line in read_text("dependencies.sh").splitlines():
        match = EXPORT_RE.match(line)
        if match:
            found[match.group(1)] = match.group(2)
    return found


def map_name(override):
    """The name of the map file that MAP_OVERRIDE <override> compiles, or None."""
    # maps/_map_override.dm includes the map file for each MAP_OVERRIDE value. A value it doesn't handle
    # would compile with no map at all, since every map file is skipped once MAP_OVERRIDE is defined.
    found = False
    for line in read_text(MAP_OVERRIDE_FILE).splitlines():
        branch = OVERRIDE_BRANCH_RE.match(line)
        if branch and int(branch.group(1)) == override:
            found = True
        elif found and INCLUDE_RE.match(line):
            return Path(INCLUDE_RE.match(line).group(1).replace("\\", "/")).stem
        elif found and BRANCH_END_RE.match(line):
            # A value that includes no map leaves MAP_OVERRIDE undefined, so the map vgstation13.dme
            # includes compiles (MAP_OVERRIDE 7 does this for tgstation).
            for dme_line in read_text(DME).splitlines():
                match = DME_MAP_RE.match(dme_line)
                if match:
                    return match.group(1)
            return None
    return None


def defined_map_override():
    """The MAP_OVERRIDE that __compile_options.dm defines (the last one wins), or None."""
    values = [match.group(1) for match in OVERRIDE_DEFINE_RE.finditer(read_text(COMPILE_OPTIONS))]
    return int(values[-1]) if values and values[-1] else None


def configure_unit_tests():
    print("=== Configuring the unit test build", flush=True)
    # Use tools/travis/build.py's helper so the defines stay the same as ci.yml's unit test run.
    if not re.search(r"^#define UNIT_TESTS_AUTORUN 1", read_text(COMPILE_OPTIONS), re.MULTILINE):
        sys.path.insert(0, "tools/travis")
        import build
        build.append_unit_tests_macros_to_compile_options_file()
    shutil.copy("tools/travis/config/config.txt", "config/")
    # With unit tests enabled, vgstation13.dme includes some unit test files both directly and through
    # code/modules/unit_tests/__unit_test_includes.dm. BYOND skips a repeated #include, but od_lints.dm
    # makes it a compile error, so downgrade it to a warning for this build.
    lints = read_text(OD_LINTS)
    write_text(OD_LINTS, re.sub(r"^#pragma FileAlreadyIncluded error", "#pragma FileAlreadyIncluded warning",
                                lints, flags=re.MULTILINE))


def select_map(override):
    # Remove any MAP_OVERRIDE already defined (the unit test helper selects test_tiny) and select the map last.
    options = OVERRIDE_DEFINE_RE.sub("", read_text(COMPILE_OPTIONS))
    write_text(COMPILE_OPTIONS, f"{options.rstrip()}\n\n#define MAP_OVERRIDE {override}\n")


def download(url, destination, attempts=5):
    for attempt in range(1, attempts + 1):
        try:
            with urllib.request.urlopen(url, timeout=60) as response, open(f"{destination}.part", "wb") as file:
                shutil.copyfileobj(response, file)
            os.replace(f"{destination}.part", destination)
            return
        except OSError as error:
            if attempt == attempts:
                raise
            print(f"Download failed ({error}); retrying", flush=True)
            time.sleep(2 * attempt)


def kill_tree(process):
    """Stops the process and everything it started."""
    if WINDOWS:
        subprocess.run(["taskkill", "/F", "/T", "/PID", str(process.pid)],
                       stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, check=False)
        return
    # run_logged started it in its own session, so its process group is its own.
    try:
        os.killpg(process.pid, signal.SIGTERM)
        try:
            process.wait(KILL_AFTER_SECONDS)
        except subprocess.TimeoutExpired:
            pass
        os.killpg(process.pid, signal.SIGKILL)
    except ProcessLookupError:
        pass


def run_logged(command, log_path, timeout=None):
    """Runs a command, copying its output to the console and to log_path without color codes.

    Returns its exit code and whether it was killed for running longer than timeout seconds.
    """
    process = subprocess.Popen(command, stdin=subprocess.DEVNULL, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                               start_new_session=not WINDOWS)
    timed_out = threading.Event()

    def on_timeout():
        timed_out.set()
        kill_tree(process)

    timer = threading.Timer(timeout, on_timeout) if timeout else None
    if timer:
        timer.daemon = True
        timer.start()
    try:
        with open(log_path, "w", encoding="utf-8", newline="\n") as log:
            # Ends when the process and anything else holding its output have exited.
            for raw in process.stdout:
                line = ANSI_RE.sub("", raw.decode("utf-8", errors="replace").rstrip("\r\n"))
                log.write(line + "\n")
                print(line, flush=True)
        status = process.wait()
    finally:
        if timer:
            timer.cancel()
        if process.poll() is None:
            kill_tree(process)
    return status, timed_out.is_set()


def read_log(path):
    with open(path, encoding="utf-8", errors="replace") as file:
        return file.read().splitlines()


def compile_map(compiler, label, compiler_log):
    """Compiles vgstation13.dme. Returns the seconds it took, or None if it failed."""
    deps = dependencies()
    print(f"=== Compiling {DME}", flush=True)
    if os.path.exists("vgstation13.json"):
        os.remove("vgstation13.json")
    start = time.monotonic()
    status, _ = run_logged([str(compiler), DME, "--suppress-unimplemented", "--suppress-unsupported",
                            f"--version={deps['BYOND_MAJOR']}.{deps['BYOND_MINOR']}"], compiler_log)
    seconds = round(time.monotonic() - start)
    print(f"=== DMCompiler exited with code {status} after {seconds}s", flush=True)
    if status == 0 and os.path.exists("vgstation13.json"):
        return seconds

    errors = [line for line in read_log(compiler_log) if line.startswith("Error")]
    if os.environ.get("GITHUB_ACTIONS"):
        located = [match for match in map(COMPILE_ERROR_RE.match, errors) if match]
        for match in located[:MAX_COMPILE_ANNOTATIONS]:
            code, file, line, column, message = match.groups()
            print(f"::error file={file},line={line},col={column}::{code}: {message}")
    annotate("error", f"OpenDream failed to compile {label} (exit code {status}, {len(errors)} error(s))")
    summary(f"### {label}: OpenDream compile failed after {seconds}s")
    summary_block("Compile errors", errors)
    return None


def problem_key(text):
    """How a runtime is written in a known problems file: without its line number."""
    located = LOCATED_RUNTIME_RE.match(text)
    return f"Runtime in {located.group(1)}: {located.group(2)}" if located else text


def parse_server_log(lines):
    """Returns the runtimes as {key: [index of each occurrence's log line]}, the unit tests that passed,
    the ones that failed as {test type: index of its log line}, and the world initialization time."""
    runtimes = {}
    passed = []
    failed = {}
    init_seconds = None
    for index, line in enumerate(lines):
        if not ENTRY_RE.match(line) or DETAIL_MARK in line:
            continue
        text = ENTRY_PREFIX_RE.sub("", line)
        # The unit test framework also prints each runtime and failure as a GitHub Actions command
        # ("::error file=...::<message>", details URL-encoded). It repeats an entry already logged.
        if text.startswith("::"):
            continue
        test = UNIT_TEST_RE.match(text)
        if test:
            if test.group(1) == "PASS":
                passed.append(test.group(2))
            else:
                failed.setdefault(test.group(2), index)
            continue
        runtime = RUNTIME_RE.search(text)
        if runtime:
            runtimes.setdefault(problem_key(text[runtime.start():]), []).append(index)
        elif init_seconds is None and INIT_RE.search(text):
            init_seconds = INIT_RE.search(text).group(1)
    return runtimes, passed, failed, init_seconds


def entry_with_details(lines, index):
    """A log entry with the lines that belong to it: its detail entries and continuation lines."""
    end = index + 1
    while end < len(lines) and (not ENTRY_RE.match(lines[end]) or DETAIL_MARK in lines[end]):
        end += 1
    return lines[index:end]


def known_problems(label):
    path = Path(KNOWN_PROBLEMS_DIR) / f"{label}.txt"
    if not path.exists():
        return path, set()
    entries = (line.strip() for line in path.read_text(encoding="utf-8").splitlines())
    return path, {entry for entry in entries if entry and not entry.startswith("#")}


def boot_map(server, label, compile_seconds, server_log, timeout, level):
    """Boots the compiled map and reports on it, annotating its problems at level. Returns whether it passed."""
    print(f"=== Booting {label} on OpenDreamServer (timeout {timeout}s)", flush=True)
    start = time.monotonic()
    status, timed_out = run_logged([str(server), "--cvar", f"opendream.json_path={VG_DIR / 'vgstation13.json'}",
                                    "--cvar", "opendream.always_show_exceptions=true"], server_log, timeout)
    boot_seconds = round(time.monotonic() - start)
    print(f"=== OpenDreamServer exited with code {status} after {boot_seconds}s", flush=True)

    lines = read_log(server_log)
    runtimes, passed, failed, init_seconds = parse_server_log(lines)
    known_path, known = known_problems(label)
    failed_keys = {f"UNIT TEST FAIL: {test}": test for test in failed}  # as written in a known problems file
    new_runtimes = [key for key in runtimes if key not in known]
    new_failed = [key for key in failed_keys if key not in known]
    # Known problems that this boot didn't have.
    absent = sorted(known - runtimes.keys() - failed_keys.keys())
    runtime_count = sum(len(indexes) for indexes in runtimes.values())
    new_runtime_count = sum(len(runtimes[key]) for key in new_runtimes)

    summary(
        f"### {label} on OpenDream",
        "",
        "| Check | Result |",
        "| --- | --- |",
        f"| Compile time (with unit tests) | {compile_seconds}s |",
        f"| Boot time (start to shutdown) | {boot_seconds}s |",
        f"| World initialization | {init_seconds + 's' if init_seconds else 'not reached'} |",
        f"| Server exit code | {'killed after the timeout' if timed_out else status} |",
        f"| Runtime errors | {runtime_count} ({new_runtime_count} new, {runtime_count - new_runtime_count} known) |",
        f"| Unit tests passed | {len(passed)} |",
        f"| Unit tests failed | {len(failed)} ({len(new_failed)} new, {len(failed) - len(new_failed)} known) |",
    )

    ok = True
    if new_runtimes:
        ok = False
        annotate(level, f"{label} produced {len(new_runtimes)} new runtime error(s) on OpenDream. "
                          f"First: {new_runtimes[0]}")
        print("--- New runtime errors (first occurrence of each) ---")
        for key in new_runtimes:
            print(f"{len(runtimes[key])}x {key}")
            print("\n".join(entry_with_details(lines, runtimes[key][0])))
        summary_block("New runtime errors", [f"{len(runtimes[key])}x {key}" for key in new_runtimes])
    if new_failed:
        ok = False
        annotate(level, f"{len(new_failed)} unit test(s) failed on {label} on OpenDream. "
                          f"First: {failed_keys[new_failed[0]]}")
        print("--- New failed unit tests ---")
        for key in new_failed:
            print("\n".join(entry_with_details(lines, failed[failed_keys[key]])[:20]))
        summary_block("New failed unit tests", new_failed)
    if new_runtimes or new_failed:
        print(f"--- If this change didn't cause them, add these lines to {known_path.as_posix()} ---")
        print("\n".join(new_runtimes + new_failed))
    if runtimes.keys() & known or failed_keys.keys() & known:
        print(f"--- Known problems that occurred ({known_path.as_posix()}) ---")
        print("\n".join(sorted((runtimes.keys() | failed_keys.keys()) & known)))

    if not passed and not failed:
        ok = False
        annotate(level, f"{label} never ran its unit tests, so the round didn't start")
    if timed_out:
        ok = False
        annotate(level, f"OpenDreamServer didn't shut down within {timeout}s and was killed")
    elif status != 0:
        ok = False
        annotate(level, f"OpenDreamServer exited with code {status}")

    # Only when the round ran to its end: a boot that stopped early didn't get to most problems.
    if absent and (passed or failed) and not timed_out and status == 0:
        annotate("notice", f"{len(absent)} known problem(s) of {label} didn't occur in this boot. "
                           f"Delete the fixed ones from {known_path.as_posix()}. First: {absent[0]}")
        print("--- Known problems that didn't occur ---")
        print("\n".join(absent))
        summary_block(f"Known problems that didn't occur (delete the fixed ones from {known_path.as_posix()})", absent)

    engine_errors = sum(1 for line in lines if line.startswith("[ERRO]"))
    if engine_errors:
        annotate("warning", f"OpenDreamServer logged {engine_errors} [ERRO] line(s); see server.log")

    if ok:
        print(f"{label} booted, ran its unit tests and shut down with no new problems.")
    return ok


def main():
    parser = argparse.ArgumentParser(
        usage="%(prog)s [--map <n>] [--compile-only | --report-only] <opendream_dir> <log_dir>")
    parser.add_argument("--map", type=int, dest="override")
    modes = parser.add_mutually_exclusive_group()
    modes.add_argument("--compile-only", action="store_true")
    modes.add_argument("--report-only", action="store_true")
    parser.add_argument("opendream_dir", type=Path)
    parser.add_argument("log_dir", type=Path)
    args = parser.parse_args()
    if args.override is not None and args.override < 0:
        parser.error("--map takes a MAP_OVERRIDE number")

    # Output goes to a pipe in Actions: keep it in order with the compiler's and the server's.
    sys.stdout.reconfigure(errors="replace", line_buffering=True)
    timeout = int(os.environ.get("OD_BOOT_TIMEOUT") or 1500)
    od_dir = args.opendream_dir.resolve()
    args.log_dir.mkdir(parents=True, exist_ok=True)
    log_dir = args.log_dir.resolve()

    compiler = od_dir / "bin" / "DMCompiler" / f"DMCompiler{EXE}"
    server = od_dir / "bin" / "Content.Server" / f"OpenDreamServer{EXE}"
    for binary in [compiler] if args.compile_only else [compiler, server]:
        if not binary.is_file():
            annotate("error", f"{binary} was not found. Build DMCompiler and OpenDreamServer first.")
            return 1

    os.chdir(VG_DIR)

    if not args.compile_only:
        configure_unit_tests()
    if args.override is not None:
        label = map_name(args.override)
        if not label:
            annotate("error", f"{MAP_OVERRIDE_FILE} doesn't include a map for MAP_OVERRIDE {args.override}")
            return 1
        print(f"=== Selecting {label} (MAP_OVERRIDE {args.override})", flush=True)
        select_map(args.override)
    else:
        # The unit test build defines a MAP_OVERRIDE; a plain compile uses the .dme's map.
        override = defined_map_override()
        label = (map_name(override) if override is not None else None) or "vgstation13"
    print("\n".join(read_text(COMPILE_OPTIONS).splitlines()[-7:]))

    # With OpenDream, __DEFINES/rust_g.dm looks for the 64-bit rust_g build in the working directory,
    # which OpenDream sets to the directory of the compiled .json.
    if not args.compile_only and not os.path.exists(RUST_G_FILE):
        version = dependencies()["RUST_G_VERSION"]
        print(f"=== Downloading {RUST_G_FILE} {version}", flush=True)
        download(f"https://github.com/tgstation/rust-g/releases/download/{version}/{RUST_G_FILE}", RUST_G_FILE)

    compile_seconds = compile_map(compiler, label, log_dir / "compiler.log")
    if compile_seconds is None:
        return 1
    if args.compile_only:
        summary(f"### {label}: compiled on OpenDream in {compile_seconds}s")
        print(f"{label} compiled with no errors.")
        return 0

    passed = boot_map(server, label, compile_seconds, log_dir / "server.log", timeout,
                      "warning" if args.report_only else "error")
    if not passed and args.report_only:
        print(f"{label} had boot problems; reported only (--report-only).")
        return 0
    return 0 if passed else 1


if __name__ == "__main__":
    sys.exit(main())
