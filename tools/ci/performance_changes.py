"""Finds which procs, types and unit tests differ between two versions of the code, for tools/ci/performance.py."""
import re
import subprocess
from collections import Counter

UNIT_TESTS = "code/modules/unit_tests/"
# Too general to make one of: what a change to these does shows in the objects that inherit it.
PARENT_TYPES = {"/obj", "/mob", "/obj/item", "/obj/machinery", "/obj/structure", "/obj/effect", "/mob/living",
                "/mob/living/carbon", "/mob/living/silicon", "/mob/living/simple_animal"}
# These end the round, need a player, or aren't things in the world. An object like this can't be used by itself.
UNUSABLE_TYPES = re.compile(r"singularity|narsie|nuclearbomb|/mob/(new_player|dead|camera|link_player)|"
                            r"/mob/living/silicon/ai\b|/obj/(docking_port|abstract)|/admin\b")
# Used for a change to the benchmark itself, which otherwise wouldn't be tested.
SAMPLE = ("/obj/item/device/flashlight", "/obj/item/weapon/storage/toolbox/mechanical", "/obj/machinery/vending/snack",
          "/obj/machinery/door/airlock", "/obj/structure/closet", "/mob/living/simple_animal/mouse",
          "/mob/living/carbon/monkey")
# These start lines that look like a proc's.
KEYWORDS = {"if", "for", "while", "switch", "return", "do", "spawn", "else", "sleep", "del", "new", "set", "in", "try",
            "catch", "step", "goto", "break", "continue", "throw", "list"}
PROC_START = re.compile(r"(/?[\w/]+)\s*\(")
HUNK = re.compile(r"@@ -\d+(?:,(\d+))? \+(\d+)(?:,(\d+))? @@")
# Lines that change no proc: blank ones, comments, and what is about the file as a whole.
NO_CODE = re.compile(r"\s*($|//|#\s*(define|undef|include)\b)")
# The two ways a ui_act() names its buttons: as a case of switch(action), or in a comparison.
BUTTON = re.compile(r'\bif\s*\(\s*("[\w-]+"(?:\s*,\s*"[\w-]+")*)\s*\)|\baction\s*==\s*("[\w-]+")')


def git(checkout, *args):
    output = subprocess.run(["git", *args], cwd=checkout, check=True, stdout=subprocess.PIPE).stdout
    return output.decode("utf-8", "replace")


def diff(base, head, *args):
    commit = git(base, "rev-parse", "HEAD").strip()
    return git(head, "-c", "core.quotePath=false", "diff", commit, "HEAD", *args)


def owner(proc):
    """The type a proc is defined on, or an empty string for a global one."""
    return re.sub(r"/(proc|verb)/\w+$|/\w+$", "", proc)


def parse(text):
    """Returns the proc and the type that each line of a DM file belongs to, by line number. Procs are named as in
    BYOND's profile. It goes by the indentation, which gets 99% of the procs of a profile right."""
    procs, types = {}, {}
    parents = []  # The lines that this one is indented under: (indentation, path)
    proc, proc_indentation = None, 0
    in_comment = False
    for number, line in enumerate(text.split("\n"), 1):
        code = line.strip()
        if in_comment or code.startswith("/*"):
            in_comment = "*/" not in code
            continue
        if not code or code.startswith(("//", "#")):
            if proc:
                procs[number] = proc
            continue
        indentation = len(line) - len(line.lstrip())
        if proc and indentation > proc_indentation:
            procs[number] = proc
            continue
        proc = None
        while parents and parents[-1][0] >= indentation:
            parents.pop()
        prefix = "".join(path for _, path in parents)
        start = PROC_START.match(code)
        name = prefix + "/" + start[1].strip("/") if start else ""
        # A global one has /proc/ in it, so a name alone is something else, such as a line of a list.
        if name.count("/") > 1 and name.split("/")[-1] not in KEYWORDS:
            proc, proc_indentation = name, indentation
            procs[number] = proc
            continue
        path = code.split("//")[0].strip().strip("/")
        if re.fullmatch(r"[\w/]+", path) and not path.startswith("var/") and path != "var":
            parents.append((indentation, "/" + path))
            prefix += "/" + path
        if prefix:
            types[number] = prefix
    return procs, types


def take(lines, count):
    """The next lines of a diff, without their + or -."""
    taken = []
    while len(taken) < count:
        line = next(lines)
        if not line.startswith("\\"):  # "\\ No newline at end of file"
            taken.append(line[1:])
    return taken


def changed_lines(base, head):
    """Yields each changed DM file, and the numbers of its lines with code that the head added or changed. Where it
    removed code from inside something, that has the line before it too. Blank lines and comments don't count: those
    around a new proc would make the one above it look changed."""
    path, numbers = None, set()
    lines = iter(diff(base, head, "-U0", "--", "*.dm").split("\n"))
    for line in lines:
        if line.startswith("+++ "):
            if path and numbers:
                yield path, numbers
            # A name with spaces has a tab after it.
            path, numbers = line[6:].rstrip("\t") if line.startswith("+++ b/") else None, set()
        elif line.startswith("@@"):
            removed_count, first, added_count = (int(count or 1) for count in HUNK.match(line).groups())
            removed, added = take(lines, removed_count), take(lines, added_count)
            numbers.update(first + i for i, code in enumerate(added) if not NO_CODE.match(code))
            lost = [code for code in removed if not NO_CODE.match(code)]
            # Without indentation, it is the start of something that was removed whole.
            if lost and lost[0][0].isspace():
                numbers.add(first - 1 if added else first)
    if path and numbers:
        yield path, numbers


def find_changes(base, head):
    """Returns the changed procs, unit tests and maps, and the changed types of object and mob, the most changed first,
    with the actions of the tgui window that each has."""
    changed_procs, changed_types, tests = Counter(), Counter(), set()
    window_actions = {}
    for path, numbers in changed_lines(base, head):
        text = git(head, "show", "HEAD:" + path)
        procs, types = parse(text)
        if path.startswith(UNIT_TESTS):
            # Not what they share, such as a global proc: that would leave all of them out of the comparison.
            owners = {owner(procs[number]) for number in numbers if number in procs}
            tests.update(name for name in owners if name.startswith("/datum/unit_test/"))
            continue
        if path.startswith("tools/"):
            continue
        changed_procs.update(procs[number] for number in numbers if number in procs)
        changed_types.update(owner(procs[number]) if number in procs else types[number]
                             for number in numbers if number in procs or number in types)
        lines = text.split("\n")
        for number, proc in procs.items():
            if proc.endswith("/ui_act"):
                for names in BUTTON.finditer(lines[number - 1]):
                    # A dictionary, for each of them once and in order.
                    window_actions.setdefault(owner(proc), {}).update(
                        dict.fromkeys(re.findall(r"[\w-]+", names[1] or names[2])))

    objects = {name: list(window_actions.get(name, [])) for name, _ in changed_types.most_common()
               if name.startswith(("/obj/", "/mob/")) and name not in PARENT_TYPES and not UNUSABLE_TYPES.search(name)}
    if diff(base, head, "--name-only", "--", "tools/ci/performance*"):
        objects = dict.fromkeys(SAMPLE, []) | objects
    maps = diff(base, head, "--name-only", "--diff-filter=d", "--", "*.dmm").split("\n")
    return {"procs": sorted(changed_procs), "tests": sorted(tests), "maps": [path for path in maps if path],
            "objects": objects}
