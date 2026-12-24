"""Finds mistakes in .3d.dmi files."""

import difflib
import os

import dmi
from model import FACES, ROOT, SPECIAL, boxes_of, path_2d, split_name

# What's certainly wrong, and what's often wrong but has good uses too
MISTAKE, LOOK = "MISTAKE", "look at"


def find_all():
    """Every .3d.dmi in the repository"""
    found = []
    for folder in "icons", "goon", "maps":
        for at, _, names in os.walk(os.path.join(ROOT, folder)):
            found += [os.path.join(at, name) for name in names if name.lower().endswith(".3d.dmi")]
    return sorted(os.path.relpath(path) if os.path.splitdrive(path)[0] == os.path.splitdrive(os.getcwd())[0] else path
                  for path in found)


def check(path):
    """
    Looks for mistakes in a .3d.dmi. Returns {(MISTAKE or LOOK, what's wrong and what to do): [the names it's wrong for]}.
    """
    findings = {}

    def found(level, advice, name):
        findings.setdefault((level, advice), []).append(name)

    try:
        textures = dmi.read(path)
    except dmi.DmiError as error:
        return {(MISTAKE, str(error)): []}

    icon = None
    try:
        icon = dmi.read(path_2d(path))
    except dmi.DmiError:
        found(MISTAKE, f"There's no 2D icon beside it, so the game never loads it. It has to be named like one: this one goes with "
                       f"{os.path.basename(path_2d(path))}. If that was renamed or removed, rename or remove this file too.",
              os.path.basename(path))
    if icon and (icon.width != textures.width or icon.height > textures.height):
        found(MISTAKE, f"Its images are another size than the 2D icon's. Make both {icon.width}x{icon.height}. Only what's taller than "
                       "the icon, such as a door as high as a wall, needs higher images.",
              f"{textures.width}x{textures.height}")

    check_names(textures, icon, found)
    for icon_state, boxes in boxes_of(textures.states, textures.width, textures.height).items():
        check_boxes(icon_state, boxes, textures.width, found)
    return findings


def check_names(textures, icon, found):
    icon_states = {state.name for state in icon.states} if icon else None
    with_faces = {split_name(state.name)[0] for state in textures.states if split_name(state.name)[1] in FACES}
    seen = set()
    for state in textures.states:
        icon_state, face, number = key = split_name(state.name)
        if face not in FACES + SPECIAL:
            close = difflib.get_close_matches(face.rstrip("0123456789"), FACES + SPECIAL, 1)
            hint = f": '{icon_state} {close[0]}'?" if close else ""
            found(MISTAKE, "The game doesn't know this face. Names are an icon state, a space, and front, back, left, right, side or "
                           "top, with a number straight after it for more boxes (\"snack front2\"). Rename it.", f"{state.name!r}{hint}")
            continue
        if icon_states is not None and icon_state not in icon_states:
            close = [name for name in icon_states if name.lower() == icon_state.lower()] or \
                difflib.get_close_matches(icon_state, icon_states, 1, 0.8)
            found(MISTAKE, "The 2D icon has no icon state of that name, so this is never shown. Rename it to match, capitals too, or "
                           "remove it.", f"{state.name!r}" + (f": {close[0]!r}?" if close else ""))
        if key in seen:
            found(MISTAKE, "Two states are for the same face, and only one is shown. Remove the other.", repr(state.name))
        seen.add(key)
        if state.dirs > 1:
            found(MISTAKE, "It has more than one direction, but only south is shown. Make it one direction: the game turns the box.",
                  repr(state.name))
        if face in SPECIAL and icon_state not in with_faces:
            found(MISTAKE, f"It does nothing for an icon state without faces. Draw {icon_state!r} a front and a top, or remove it.",
                  repr(state.name))
        if face == "rest" and not state.images[0].getbbox():
            found(MISTAKE, "It's empty, so nobody can lie there. Draw a row of pixels as high up as people should lie.", repr(state.name))


def check_boxes(icon_state, boxes, width, found):
    # Overlays, such as screens and panels, only have the faces they paint on, on the boxes of another icon state
    first = boxes[0]
    if first.number != 1 or not {"front", "top"} <= first.faces.keys():
        if len(boxes) == 1 and "front" in first.faces and first.faces.keys() & {"side", "left", "right"} and "top" not in first.faces:
            found(LOOK, "It has a front and sides but no top. That's fine for an overlay, such as a screen. If it's an object, draw its "
                        "top, or the front's top row is carried back over it.", repr(icon_state))
        return

    def name(face):
        return repr(f"{icon_state} {face}{box.number if box.number > 1 else ''}")

    for box in boxes:
        front, top = box.opaque.get("front"), box.opaque.get("top")
        for face in "front", "top":
            if face not in box.faces:
                if face == "front" or not is_covered(box, boxes):
                    found(LOOK, "This face is missing. Give every box a front and a top, unless another box hides it.", name(face))
            elif not box.opaque[face] and any(image.getbbox() for image in box.faces[face].images):
                found(MISTAKE, "Its animation starts with an empty frame, and the box's size is taken from that frame. Put a nearly "
                               "see-through pixel in two opposite corners of the face in the first frame.", name(face))

        if front and top and (top[0] - front[0] > 1 or front[2] - top[2] > 1):
            found(LOOK, "The top is narrower than the front. The box is only as wide as the top, so the front's edges are cut off. Make "
                        "them as wide as each other.", f"{name('front')} (columns {front[0]}-{front[2] - 1}, the top has {top[0]}-{top[2] - 1})")

        for face, (low, high), across in (("side", box.y, True), ("right", box.y, True), ("left", box.y, False), ("back", box.x, False)):
            opaque = box.opaque.get(face)
            if not opaque:
                continue
            if not across:  # These are seen from the other way round
                low, high = width - high, width - low
            if low - opaque[0] > 1 or opaque[2] - high > 1:
                found(MISTAKE, "Some of it is outside the box, so it's cut off. The top sets where the box is: draw this face in the same "
                               "columns, or move the top.", f"{name(face)} (columns {opaque[0]}-{opaque[2] - 1}, the box has {low}-{high - 1})")

    whole = [box for box in boxes if box.opaque.get("front") and box.opaque.get("top")]
    for i, box in enumerate(whole):
        for other in whole[:i]:
            if all(min(a[1], b[1]) - max(a[0], b[0]) > 1 for a, b in ((box.x, other.x), (box.y, other.y), (box.z, other.z))) \
                    and are_seen_together(box, other):
                found(LOOK, "Two of its boxes are partly inside each other, so the wrong one can show in front. Make one smaller, or move "
                            "it, until they only touch.", f"{icon_state!r} (boxes {other.number} and {box.number})")


def are_seen_together(box, other):
    """Whether two boxes are ever seen in the same frame. Those of something that moves may take turns."""
    def seen(box, frame):
        return any(state.images[frame % state.frames].getextrema()[3][1] > 1 for state in box.faces.values())

    frames = max(state.frames for state in (*box.faces.values(), *other.faces.values()))
    return any(seen(box, frame) and seen(other, frame) for frame in range(frames))


def is_covered(box, boxes):
    """Whether boxes standing on a box hide nearly all of its top"""
    hidden = {(x, y) for other in boxes if other is not box and other.z[0] <= box.z[1] < other.z[1]
              for x in range(*other.x) for y in range(*other.y)}
    pixels = [(x, y) in hidden for x in range(*box.x) for y in range(*box.y)]
    return sum(pixels) >= 0.9 * len(pixels)


def report(paths, everything):
    """Prints what's found. everything includes what may well be meant. Returns whether there are mistakes."""
    mistakes = looks = 0
    for path in paths:
        findings = check(path)
        mistakes += sum(max(1, len(names)) for (level, _), names in findings.items() if level == MISTAKE)
        looks += sum(len(names) for (level, _), names in findings.items() if level == LOOK)
        shown = sorted((item for item in findings.items() if everything or item[0][0] == MISTAKE), key=lambda item: item[0][0] != MISTAKE)
        if shown:
            print(path)
        for (level, advice), names in shown:
            print(f"  {level}: {advice}")
            for name in names[:8]:
                print(f"    {name}")
            if len(names) > 8:
                print(f"    and {len(names) - 8} more")

    print(f"Checked {len(paths)} file{'s' if len(paths) != 1 else ''}: {mistakes or 'no'} mistake{'s' if mistakes != 1 else ''}, "
          f"{looks or 'nothing'} worth a look.")
    if looks and not everything:
        print("To see those, check one file by its name, or add --all.")
    return mistakes > 0
