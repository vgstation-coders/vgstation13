#!/usr/bin/env python3
import os
import shutil

import travis_utils

# The world writes this file only when every unit test ran and passed and none was focused.
# Keep in sync with UNIT_TEST_CLEAN_RUN_FILE in __DEFINES/unit_tests.dm.
CLEAN_RUN_FILE = "data/clean_run.lk"
RESULTS_FILE = "data/unit_tests.json"

def main():
    if os.environ.get("DM_UNIT_TESTS") != "1":
        print("DM_UNIT_TESTS is not set, not running tests.")
        return

    dmb = "vgstation13.dmb"

    executable = "DreamDaemon"
    dreamdaemon = shutil.which(executable)
    if not dreamdaemon:
        print("Unable to find {}.".format(executable))
        exit(1)

    # Files left over from an earlier run must not count for this one.
    for path in (CLEAN_RUN_FILE, RESULTS_FILE):
        if os.path.exists(path):
            os.remove(path)

    code = travis_utils.run_command([dreamdaemon, dmb, "-close", "-trusted"])

    if not os.path.exists(CLEAN_RUN_FILE):
        print("::error::The unit tests did not finish cleanly: a test failed, a test was focused, "
              "or the world stopped before the tests ran to the end.", flush=True)
        exit(1)

    with open(CLEAN_RUN_FILE) as file:
        print(file.read().strip(), flush=True)
    exit(code)

if __name__ == "__main__":
    main()
