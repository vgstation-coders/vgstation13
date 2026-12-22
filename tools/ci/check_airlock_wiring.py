#!/usr/bin/env python3
"""Checks how the radio airlock controllers in the map files are wired to their doors, pump and sensors.

A controller (/obj/machinery/embedded_controller/radio) works its airlock over the radio, through the id_tags its
tag_* vars name. A mistake there only shows when someone cycles the airlock in game, so this finds them in the maps.
It applies the rules of wiring_problems() in code/modules/unit_tests/airlock_controllers.dm: change both together.

Run it from the repository root: python3 tools/ci/check_airlock_wiring.py [map files...]
With no arguments it checks every .dmm file under maps/. It fails if any controller is miswired.
CI (.github/workflows/ci.yml) runs it on the maps a pull request changes.
"""
import os
import re
import sys
from collections import defaultdict

# AIRLOCK_CONTROL_RANGE in code/game/machinery/airlock_control.dm: how far door and sensor reports travel.
CONTROL_RANGE = 8

CONTROLLER = "/obj/machinery/embedded_controller/radio"
ACCESS_CONTROLLER = "/obj/machinery/embedded_controller/radio/access_controller"
KINDS = {
    "/obj/machinery/door/airlock": "airlock",
    "/obj/machinery/airlock_sensor": "airlock sensor",
    "/obj/machinery/atmospherics/unary/vent_pump": "vent pump",
    "/obj/machinery/atmospherics/binary/dp_vent_pump": "vent pump",
}
TAG_KINDS = {
    "tag_exterior_door": "airlock",
    "tag_interior_door": "airlock",
    "tag_airpump": "vent pump",
    "tag_chamber_sensor": "airlock sensor",
    "tag_interior_sensor": "airlock sensor",
    "tag_exterior_sensor": "airlock sensor",
}
# Access controllers only work doors.
ACCESS_TAG_KINDS = {"tag_exterior_door": "airlock", "tag_interior_door": "airlock"}
VARS = {"frequency", "id_tag", "master_tag", *TAG_KINDS}

TYPE_RE = re.compile(r"^(/obj/machinery[\w/]*)\s*(?://.*)?$")
VAR_RE = re.compile(r"^\t(?:var/)?(?:[\w/]+/)?(\w+)\s*=\s*(.+?)\s*(?://.*)?$")
KEY_RE = re.compile(r'^"(\w+)" = \((.*?)\)\n(?="|\n)', re.S | re.M)
BLOCK_RE = re.compile(r'^\((\d+),(\d+),(\d+)\) = \{"\n?(.*?)\n?"\}', re.S | re.M)
OBJECT_RE = re.compile(r"^(/[\w/]+)\s*(?:\{(.*)\})?$", re.S)


def is_type(path, base):
    return path == base or path.startswith(base + "/")


def device_kind(path):
    for base, kind in KINDS.items():
        if is_type(path, base):
            return kind
    return None


def split_outside_quotes(text, separators):
    """Splits text at any of separators that isn't inside a string or braces."""
    parts, current, quoted, depth, i = [], "", False, 0, 0
    while i < len(text):
        char = text[i]
        if quoted:
            if char == "\\" and i + 1 < len(text):
                current += text[i:i + 2]
                i += 2
                continue
            if char == '"':
                quoted = False
        elif char == '"':
            quoted = True
        elif char == "{":
            depth += 1
        elif char == "}":
            depth -= 1
        elif char in separators and depth == 0:
            parts.append(current)
            current = ""
            i += 1
            continue
        current += char
        i += 1
    parts.append(current)
    return parts


def parse_value(raw):
    """A DM literal as Python: strings, numbers and null. Anything else stays as its text."""
    raw = raw.strip()
    if raw == "null":
        return None
    if len(raw) >= 2 and raw[0] == '"' and raw[-1] == '"':
        return raw[1:-1].replace('\\"', '"')
    try:
        return float(raw)
    except ValueError:
        return raw


def dm_text(value):
    if isinstance(value, float) and value.is_integer():
        return str(int(value))
    return str(value)


def load_defaults(roots):
    """The VARS each /obj/machinery type sets in code, by type path."""
    defaults = defaultdict(dict)
    for root in roots:
        for folder, _, files in os.walk(root):
            for name in files:
                if not name.endswith(".dm"):
                    continue
                current = None
                with open(os.path.join(folder, name), encoding="utf-8", errors="replace") as file:
                    for line in file:
                        match = TYPE_RE.match(line)
                        if match:
                            current = match.group(1)
                            continue
                        if line[:1] not in ("\t", " ", "\n", "\r", ""):
                            current = None
                            continue
                        if current:
                            match = VAR_RE.match(line)
                            if match and match.group(1) in VARS:
                                defaults[current].setdefault(match.group(1), parse_value(match.group(2)))
    return defaults


def effective(defaults, path, edits, var):
    if var in edits:
        return edits[var]
    while path.count("/") > 1:
        if var in defaults.get(path, {}):
            return defaults[path][var]
        path = path.rsplit("/", 1)[0]
    return None


def parse_map(path):
    """Yields (type path, {var: value}, x, y, z) for every controller and airlock device in the map file."""
    with open(path, encoding="utf-8", errors="replace") as file:
        text = file.read()
    keys = {}
    for match in KEY_RE.finditer(text):
        objects = []
        for part in split_outside_quotes(match.group(2), ","):
            object_match = OBJECT_RE.match(part.strip())
            if not object_match:
                continue
            type_path = object_match.group(1)
            if not (is_type(type_path, CONTROLLER) or device_kind(type_path)):
                continue
            edits = {}
            for assignment in split_outside_quotes(object_match.group(2) or "", ";\n"):
                if "=" in assignment:
                    var, value = assignment.split("=", 1)
                    if var.strip() in VARS:
                        edits[var.strip()] = parse_value(value)
            objects.append((type_path, edits))
        keys[match.group(1)] = objects
    if not keys:
        return
    key_length = len(next(iter(keys)))
    for match in BLOCK_RE.finditer(text):
        x0, y0, z = int(match.group(1)), int(match.group(2)), int(match.group(3))
        rows = match.group(4).split("\n")
        for row_index, row in enumerate(rows):
            for column in range(0, len(row), key_length):
                for type_path, edits in keys.get(row[column:column + key_length], ()):
                    yield type_path, edits, x0 + column // key_length, y0 + len(rows) - 1 - row_index, z


class Device:
    def __init__(self, defaults, type_path, edits, x, y, z):
        self.type = type_path
        self.kind = device_kind(type_path)
        self.pos = (x, y, z)
        self.vars = {var: effective(defaults, type_path, edits, var) for var in VARS}
        self.id_tag = self.vars["id_tag"]
        self.frequency = self.vars["frequency"]

    def location(self):
        return "({},{},{})".format(*self.pos)

    def distance(self, other):
        if self.pos[2] != other.pos[2]:
            return float("inf")
        return max(abs(self.pos[0] - other.pos[0]), abs(self.pos[1] - other.pos[1]))


def frequency_problem(device, frequency):
    if device.frequency == frequency:
        return None
    if not device.frequency:
        return "has no frequency, so it has no radio."
    return "is on frequency {}, not the controller's {}.".format(dm_text(device.frequency), dm_text(frequency))


def wiring_problems(controller, devices, devices_by_tag):
    """What is wrong with how controller is wired, one line each, as wiring_problems() in DM reports it."""
    problems = []
    frequency = controller.frequency
    tag_kinds = ACCESS_TAG_KINDS if is_type(controller.type, ACCESS_CONTROLLER) else TAG_KINDS
    sensor_tags = []
    for tag_var, kind in tag_kinds.items():
        tag = controller.vars[tag_var]
        if not tag:
            continue
        if kind == "airlock sensor":
            sensor_tags.append(tag)
        tagged = [device for device in devices_by_tag.get(dm_text(tag), ()) if device.kind == kind]
        if not tagged:
            problems.append('{} is "{}", but no {} has that id_tag.'.format(tag_var, dm_text(tag), kind))
            continue
        if kind == "vent pump":
            # The controller's commands reach its whole frequency, so the pump can be anywhere on it.
            if not any(device.frequency == frequency for device in tagged):
                for device in tagged:
                    problems.append('The {} "{}" at {} {}'.format(kind, dm_text(tag), device.location(), frequency_problem(device, frequency)))
            continue
        in_range = [device for device in tagged if controller.distance(device) <= CONTROL_RANGE]
        if not in_range:
            nearest = min(controller.distance(device) for device in tagged)
            where = "" if nearest == float("inf") else " (the nearest is {} tiles away)".format(nearest)
            problems.append('{} is "{}", but no {} with that id_tag is within {} tiles on this z-level{}, so its reports never arrive.'.format(
                tag_var, dm_text(tag), kind, CONTROL_RANGE, where))
            continue
        for device in in_range:
            problem = frequency_problem(device, frequency)
            if problem:
                problems.append('The {} "{}" at {} {}'.format(kind, dm_text(tag), device.location(), problem))

    if not controller.id_tag:
        return problems

    # A sensor reports under its own id_tag, so the controller only hears those its sensor tags name.
    if "tag_chamber_sensor" in tag_kinds:
        for device in devices:
            if (device.kind == "airlock sensor" and controller.distance(device) <= CONTROL_RANGE
                    and device.vars["master_tag"] == controller.id_tag and device.frequency == frequency
                    and device.id_tag not in sensor_tags):
                problems.append("The airlock sensor at {} has this controller as its master_tag, but its id_tag \"{}\" is none of the controller's sensor tags, so the controller ignores its readings.".format(
                    device.location(), dm_text(device.id_tag)))

    # Buttons send commands under the controller's id_tag, and the controller takes anything under it for one.
    for device in devices_by_tag.get(dm_text(controller.id_tag), ()):
        if device.frequency == frequency and controller.distance(device) <= CONTROL_RANGE:
            problems.append("The {} at {} has the controller's own id_tag \"{}\", so their signals get mixed up.".format(
                device.kind, device.location(), dm_text(controller.id_tag)))
    return problems


def check_map(path, defaults):
    controllers, devices = [], []
    for type_path, edits, x, y, z in parse_map(path):
        device = Device(defaults, type_path, edits, x, y, z)
        (devices if device.kind else controllers).append(device)
    devices_by_tag = defaultdict(list)
    for device in devices:
        if device.id_tag is not None:
            devices_by_tag[dm_text(device.id_tag)].append(device)
    found = []
    for controller in controllers:
        name = controller.type.split("/")[-1].replace("_", " ")
        for problem in wiring_problems(controller, devices, devices_by_tag):
            found.append('{} "{}" at {}: {}'.format(name, dm_text(controller.id_tag), controller.location(), problem))
    return found


def main(paths):
    defaults = load_defaults(["code", "maps"])
    if not paths:
        paths = sorted(os.path.join(folder, name) for folder, _, files in os.walk("maps") for name in files if name.endswith(".dmm"))
    annotate = os.environ.get("GITHUB_ACTIONS") == "true"
    failed = 0
    for path in dict.fromkeys(path.replace("\\", "/") for path in paths):
        for problem in check_map(path, defaults):
            failed += 1
            print("::error file={},title=Airlock wiring::{}".format(path, problem) if annotate else "{}: {}".format(path, problem))
    if failed:
        print("{} airlock wiring problem(s). See the top of tools/ci/check_airlock_wiring.py.".format(failed))
        return 1
    print("Checked {} map(s): every airlock controller is wired up.".format(len(paths)))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
