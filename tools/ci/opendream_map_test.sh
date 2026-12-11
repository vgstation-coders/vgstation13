#!/usr/bin/env bash
# Compiles one map with OpenDream's DMCompiler and, unless --compile-only is given, boots it on
# OpenDreamServer. Used by .github/workflows/opendream_maps.yml.
#
# The boot works like the unit test run in ci.yml: unit tests compiled in, a short lobby, the round
# starts on its own, the unit tests run, and then the world deletes itself, which stops the server.
# It fails on DM runtime errors, failed unit tests or a server that doesn't stop.
#
# Usage: tools/ci/opendream_map_test.sh [--map <n>] [--compile-only | --report-only] <opendream_dir> <log_dir>
#   --map <n>       Use the map that "#define MAP_OVERRIDE <n>" selects (see __DEFINES/__compile_options.dm).
#                   Without it, a boot uses test_tiny, the map the unit test build selects, and --compile-only
#                   uses the map vgstation13.dme includes.
#   --compile-only  Compile the map as a server would run it, without unit tests, and don't boot it.
#                   Run it before any boot in the same checkout: a boot adds the unit test defines.
#   --report-only   Boot, but report boot problems as warnings and exit 0 for them. A compile error still fails.
#   opendream_dir   OpenDream checkout with DMCompiler and OpenDreamServer built (bin/DMCompiler, bin/Content.Server).
#   log_dir         Where compiler.log and server.log are written.
#
# This checkout is modified in place (compile options, od_lints.dm, config, rust_g), so don't run it on a
# working copy you care about.
#
# Environment:
#   OD_BOOT_TIMEOUT  Seconds the server may run before it is killed and the boot fails. Default 1500.
set -euo pipefail

usage() {
	echo "Usage: $0 [--map <n>] [--compile-only | --report-only] <opendream_dir> <log_dir>" >&2
	exit 2
}

map_override=""
compile_only=0
report_only=0
while [[ $# -gt 0 ]]; do
	case "$1" in
		--map)
			[[ $# -ge 2 && "$2" =~ ^[0-9]+$ ]] || usage
			map_override="$2"
			shift 2
			;;
		--compile-only)
			compile_only=1
			shift
			;;
		--report-only)
			report_only=1
			shift
			;;
		--)
			shift
			break
			;;
		-*) usage ;;
		*) break ;;
	esac
done
[[ $# -eq 2 ]] || usage
[[ $compile_only -eq 1 && $report_only -eq 1 ]] && usage
# How boot problems are annotated.
problem_level=error
[[ $report_only -eq 1 ]] && problem_level=warning

vg_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
od_dir="$(cd "$1" && pwd)"
mkdir -p "$2"
log_dir="$(cd "$2" && pwd)"
timeout_seconds="${OD_BOOT_TIMEOUT:-1500}"

compiler_log="$log_dir/compiler.log"
server_log="$log_dir/server.log"

# Prints a GitHub Actions annotation when running in Actions, plain text otherwise.
annotate() {
	local level="$1"
	shift
	if [[ -n "${GITHUB_ACTIONS:-}" ]]; then
		echo "::$level::$*"
	else
		echo "${level^^}: $*"
	fi
}

summary() {
	if [[ -n "${GITHUB_STEP_SUMMARY:-}" ]]; then
		echo "$*" >> "$GITHUB_STEP_SUMMARY"
	fi
}

case "$(uname -s)" in
	MINGW*|MSYS*|CYGWIN*) exe=".exe" rust_g_file="rust_g64.dll" ;;
	*) exe="" rust_g_file="librust_g64.so" ;;
esac

compiler="$od_dir/bin/DMCompiler/DMCompiler$exe"
server="$od_dir/bin/Content.Server/OpenDreamServer$exe"
for bin in "$compiler" "$server"; do
	if [[ $compile_only -eq 1 && "$bin" == "$server" ]]; then
		continue
	fi
	if [[ ! -x "$bin" ]]; then
		annotate error "$bin was not found. Build DMCompiler and OpenDreamServer first."
		exit 1
	fi
done

cd "$vg_dir"

# shellcheck disable=SC1091
source ./dependencies.sh

label="vgstation13"
if [[ -n "$map_override" ]]; then
	# maps/_map_override.dm includes the map file for each MAP_OVERRIDE value. A value it doesn't handle
	# would compile with no map at all, since every map file is skipped once MAP_OVERRIDE is defined.
	map_name="$(awk -v n="$map_override" '
		$0 ~ "MAP_OVERRIDE == " n "[[:space:]]*$" { found = 1; next }
		found && /#include/ { sub(/.*#include[[:space:]]*"/, ""); sub(/\.dm".*/, ""); print; exit }
		found && /#(elif|else|endif)/ { print "<dme>"; exit }' maps/_map_override.dm)"
	if [[ "$map_name" == "<dme>" ]]; then
		# A value that includes no map leaves MAP_OVERRIDE undefined, so the map vgstation13.dme includes
		# compiles (MAP_OVERRIDE 7 does this for tgstation). That's the line tools/travis/build.py replaces.
		map_name="$(sed -n -E 's/^#include "maps\\([a-zA-Z0-9][a-zA-Z0-9_]*)\.dm".*/\1/p' vgstation13.dme | head -n 1)"
	fi
	if [[ -z "$map_name" ]]; then
		annotate error "maps/_map_override.dm doesn't include a map for MAP_OVERRIDE $map_override"
		exit 1
	fi
	label="$map_name"
fi

if [[ $compile_only -eq 0 ]]; then
	echo "=== Configuring the unit test build"
	# Use tools/travis/build.py's helper so the defines stay the same as ci.yml's unit test run.
	if ! grep -q '^#define UNIT_TESTS_AUTORUN 1' __DEFINES/__compile_options.dm; then
		python3 -c 'import sys; sys.path.insert(0, "tools/travis"); import build; build.append_unit_tests_macros_to_compile_options_file()'
	fi
	cp tools/travis/config/config.txt config/
	# With unit tests enabled, vgstation13.dme includes some unit test files both directly and through
	# code/modules/unit_tests/__unit_test_includes.dm. BYOND skips a repeated #include, but od_lints.dm
	# makes it a compile error, so downgrade it to a warning for this build.
	sed -i 's/^#pragma FileAlreadyIncluded error/#pragma FileAlreadyIncluded warning/' tools/ci/od_lints.dm
fi

if [[ -n "$map_override" ]]; then
	echo "=== Selecting $map_name (MAP_OVERRIDE $map_override)"
	# Remove any MAP_OVERRIDE already defined (the unit test helper selects test_tiny) and select the map last.
	sed -i -E '/^[[:space:]]*#define[[:space:]]+MAP_OVERRIDE([[:space:]]|$)/d' __DEFINES/__compile_options.dm
	printf '\n#define MAP_OVERRIDE %s\n' "$map_override" >> __DEFINES/__compile_options.dm
fi
tail -n 7 __DEFINES/__compile_options.dm

# With OpenDream, __DEFINES/rust_g.dm looks for the 64-bit rust_g build in the working directory,
# which OpenDream sets to the directory of the compiled .json.
if [[ $compile_only -eq 0 && ! -f "$rust_g_file" ]]; then
	echo "=== Downloading $rust_g_file $RUST_G_VERSION"
	curl -fsSL --retry 5 --retry-all-errors -o "$rust_g_file" \
		"https://github.com/tgstation/rust-g/releases/download/$RUST_G_VERSION/$rust_g_file"
fi

echo "=== Compiling vgstation13.dme"
rm -f vgstation13.json
compile_start=$SECONDS
compiler_status=0
"$compiler" vgstation13.dme --suppress-unimplemented --suppress-unsupported \
	"--version=$BYOND_MAJOR.$BYOND_MINOR" 2>&1 | tee "$compiler_log" || compiler_status=$?
compile_seconds=$((SECONDS - compile_start))
echo "=== DMCompiler exited with code $compiler_status after ${compile_seconds}s"
if [[ $compiler_status -ne 0 || ! -f vgstation13.json ]]; then
	# DMCompiler reports an error as "Error OD<code> at <file>:<line>:<column>: <message>", with <file>
	# relative to the repository, so each one can be annotated on its line.
	if [[ -n "${GITHUB_ACTIONS:-}" ]]; then
		sed -n -E 's/^Error (OD[0-9]+) at ([^:]+):([0-9]+):([0-9]+): (.*)$/::error file=\2,line=\3,col=\4::\1: \5/p' "$compiler_log" | head -n 10 || true
	fi
	annotate error "OpenDream failed to compile $label (exit code $compiler_status)"
	summary "### $label: OpenDream compile failed after ${compile_seconds}s"
	summary ""
	summary '```'
	summary "$(grep '^Error' "$compiler_log" | head -n 50 || true)"
	summary '```'
	exit 1
fi

if [[ $compile_only -eq 1 ]]; then
	summary "### $label: compiled on OpenDream in ${compile_seconds}s"
	echo "$label compiled with no errors."
	exit 0
fi

echo "=== Booting $label on OpenDreamServer (timeout ${timeout_seconds}s)"
boot_start=$SECONDS
server_status=0
timeout --kill-after=30 "$timeout_seconds" "$server" \
	--cvar opendream.json_path="$vg_dir/vgstation13.json" \
	--cvar opendream.always_show_exceptions=true \
	2>&1 | sed -u 's/\x1b\[[0-9;]*m//g' | tee "$server_log" || server_status=$?
boot_seconds=$((SECONDS - boot_start))
echo "=== OpenDreamServer exited with code $server_status after ${boot_seconds}s"

failed=0

# A DM runtime error reaches the log in one of these forms:
#  - "Runtime in <file>,<line>: ..."           /world/Error (code/modules/error_handler/error_handler.dm)
#  - "Skipped <n> runtimes in <file>,<line>"    /world/Error, for a runtime it silenced as spam
#  - "Uncaught exception: ..."                 /world/Error, for a non-/exception throw
#  - "Exception occurred: ..."                 OpenDream's default /world/Error, used when ours defers to it
#                                              (a runtime early in initialization)
#  - "CRITICAL: An error occurred in /world/Error()"  OpenDream, when /world/Error itself runtimes
# Only the first line of a log entry counts ("[LEVL] sawmill: ..."). That skips the indented details that
# /world/Error prints after "Runtime in" (they include OpenDream's "Exception occurred:" text again) and the
# copy of a runtime in a failed unit test's "REASON #n:" lines.
runtime_pattern='Runtime in |Skipped [0-9]+ runtimes in |Uncaught exception: |Exception occurred: |CRITICAL: An error occurred in /world/Error[(][)]'
runtime_lines() {
	awk -v pat="$runtime_pattern" '/^\[[A-Z]+\] / && !/world\.log:  / && $0 ~ pat' "$server_log"
}
# Each runtime with the detail lines that follow it.
runtime_report() {
	awk -v pat="$runtime_pattern" '
		/^\[[A-Z]+\] / && !/world\.log:  / { printing = ($0 ~ pat) }
		printing' "$server_log"
}
runtime_count=$(runtime_lines | wc -l)

unit_test_pass=$(grep -c 'UNIT TEST PASS' "$server_log" || true)
unit_test_fail=$(grep -c 'UNIT TEST FAIL' "$server_log" || true)
# The master controller logs "Initializations complete. Took <n> seconds." once the map is loaded and
# initialized, before the lobby.
init_seconds=$(sed -n 's/.*Initializations complete\. Took \([0-9.]*\) seconds.*/\1/p' "$server_log" | head -n 1)

summary "### $label on OpenDream"
summary ""
summary "| Check | Result |"
summary "| --- | --- |"
summary "| Compile time (with unit tests) | ${compile_seconds}s |"
summary "| Boot time (start to shutdown) | ${boot_seconds}s |"
summary "| World initialization | ${init_seconds:-not reached}${init_seconds:+s} |"
summary "| Server exit code | $server_status |"
summary "| Runtime errors | $runtime_count |"
summary "| Unit tests passed | $unit_test_pass |"
summary "| Unit tests failed | $unit_test_fail |"

if [[ $runtime_count -gt 0 ]]; then
	failed=1
	annotate "$problem_level" "$label produced $runtime_count runtime error(s) on OpenDream. First: $(runtime_lines | head -n 1 | sed -E 's/^\[[A-Z]+\] world\.log: //')"
	echo "--- Runtime errors ---"
	runtime_report
	summary ""
	summary "#### Runtime errors"
	summary '```'
	summary "$(runtime_lines | sed -E 's/^\[[A-Z]+\] world\.log: //' | head -n 100)"
	summary '```'
fi

if [[ $unit_test_fail -gt 0 ]]; then
	failed=1
	annotate "$problem_level" "$unit_test_fail unit test(s) failed on $label"
	grep -A 3 'UNIT TEST FAIL' "$server_log" || true
	summary ""
	summary "#### Failed unit tests"
	summary '```'
	summary "$(grep -A 3 'UNIT TEST FAIL' "$server_log" | sed -E 's/^\[[A-Z]+\] world\.log: //' | head -n 100)"
	summary '```'
fi

if [[ $((unit_test_pass + unit_test_fail)) -eq 0 ]]; then
	failed=1
	annotate "$problem_level" "$label never ran its unit tests, so the round didn't start"
fi

if [[ $server_status -eq 124 || $server_status -eq 137 ]]; then
	failed=1
	annotate "$problem_level" "OpenDreamServer didn't shut down within ${timeout_seconds}s and was killed"
elif [[ $server_status -ne 0 ]]; then
	failed=1
	annotate "$problem_level" "OpenDreamServer exited with code $server_status"
fi

engine_errors=$(grep -c '^\[ERRO\]' "$server_log" || true)
if [[ $engine_errors -gt 0 ]]; then
	annotate warning "OpenDreamServer logged $engine_errors [ERRO] line(s); see server.log"
fi

if [[ $failed -eq 0 ]]; then
	echo "$label booted, ran its unit tests and shut down with no runtime errors."
elif [[ $report_only -eq 1 ]]; then
	echo "$label had boot problems; reported only (--report-only)."
	exit 0
fi
exit $failed
