#!/usr/bin/env python3
# Reads DreamMaker's output on stdin and prints it back out unchanged, adding a
# GitHub Actions annotation for every compiler error and warning.
# Exits with status 1 if the compile had any errors or warnings.
#
# Usage: tools/travis/build.py 2>&1 | tools/ci/annotate_byond.py
import re
import sys

# code/foo.dm:46:warning (unused_var): bar: variable defined but not used
# code/foo.dm:46:error: bar: undefined var
# BYOND 515 and later put the name of the diagnostic in parentheses.
DIAGNOSTIC_RE = re.compile(r"^(?P<file>.+?):(?P<line>\d+):(?P<type>error|warning)(?: \((?P<code>\w+)\))?: ?(?P<message>.*)$")

# vgstation13.dmb - 0 errors, 1 warning (11/28/26 9:13 pm)
SUMMARY_RE = re.compile(r" - (?P<errors>\d+) errors?, (?P<warnings>\d+) warnings?")

def escape_message(text):
    return text.replace("%", "%25").replace("\r", "%0D").replace("\n", "%0A")

def escape_property(text):
    return escape_message(text).replace(":", "%3A").replace(",", "%2C")

def main():
    # DreamMaker echoes source text in some messages, which is not always valid UTF-8.
    sys.stdin.reconfigure(errors="replace")

    found = {"error": 0, "warning": 0}
    saw_summary = False

    for line in sys.stdin:
        line = line.rstrip("\r\n")
        print(line, flush=True)

        diagnostic = DIAGNOSTIC_RE.match(line)
        if diagnostic:
            kind = diagnostic["type"]
            found[kind] += 1
            title = "DreamMaker " + kind
            if diagnostic["code"]:
                title += " ({})".format(diagnostic["code"])
            print("::{} file={},line={},title={}::{}".format(
                kind,
                escape_property(diagnostic["file"]),
                diagnostic["line"],
                escape_property(title),
                escape_message(diagnostic["message"])), flush=True)
            continue

        # Trust DreamMaker's own count too, in case it reports a problem
        # in a format the pattern above does not recognise.
        summary = SUMMARY_RE.search(line)
        if summary:
            saw_summary = True
            found["error"] = max(found["error"], int(summary["errors"]))
            found["warning"] = max(found["warning"], int(summary["warnings"]))

    if not saw_summary:
        print("::error title=DreamMaker::DreamMaker did not print a summary line, the compile did not finish.", flush=True)
        sys.exit(1)

    if found["error"] or found["warning"]:
        print("DreamMaker reported {} error(s) and {} warning(s). Warnings fail the build.".format(found["error"], found["warning"]), flush=True)
        sys.exit(1)

if __name__ == "__main__":
    main()
