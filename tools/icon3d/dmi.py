"""Reads and writes .dmi files: a PNG sheet of icons, with a list of the icon states in its "Description" text."""

import math
import os
from dataclasses import dataclass, field

from PIL import Image
from PIL.PngImagePlugin import PngInfo


class DmiError(Exception):
    """A file that can't be read as a .dmi. The message is for the person running the tool."""


@dataclass
class State:
    """One icon state. Its images are in the file's order: every dir of the first frame, then of the second..."""

    name: str
    images: list = field(default_factory=list)
    dirs: int = 1
    frames: int = 1
    delays: str = None  # As written in the file, such as "2,2,4"
    other: list = field(default_factory=list)  # Lines this tool doesn't use (loop, rewind...), kept as they are

    def south(self):
        """Its frames, facing south"""
        return self.images[::self.dirs]


@dataclass
class Dmi:
    width: int = 32
    height: int = 32
    states: list = field(default_factory=list)


def read(path):
    if not os.path.exists(path):
        raise DmiError(f"{path} doesn't exist. Check the spelling, and run this from the repository's main folder.")
    try:
        with Image.open(path) as image:
            description = image.info.get("Description")
            sheet = image.convert("RGBA")
    except OSError as error:
        raise DmiError(f"{path} can't be opened as an image: {error}") from error
    if description is None:
        raise DmiError(f"{path} has no list of icon states, so it's a plain image. Save it as a .dmi from a DMI editor.")

    dmi = Dmi()
    for line in description.splitlines():
        key, _, value = (part.strip() for part in line.partition("="))
        if not key or key.startswith("#") or key == "version":
            continue
        if key == "state":
            dmi.states.append(State(value[1:-1]))
        elif not dmi.states:
            if key in ("width", "height"):
                setattr(dmi, key, int(value))
        elif key in ("dirs", "frames"):
            setattr(dmi.states[-1], key, int(value))
        elif key == "delay":
            dmi.states[-1].delays = value
        else:
            dmi.states[-1].other.append(line.strip())

    columns = sheet.width // dmi.width
    needed = sum(state.dirs * state.frames for state in dmi.states)
    if needed > columns * (sheet.height // dmi.height):
        raise DmiError(f"{path} is damaged: its image is too small for the {needed} icons its list names.")

    index = 0
    for state in dmi.states:
        for _ in range(state.dirs * state.frames):
            x, y = index % columns * dmi.width, index // columns * dmi.height
            state.images.append(sheet.crop((x, y, x + dmi.width, y + dmi.height)))
            index += 1

    return dmi


def write(path, dmi):
    count = sum(len(state.images) for state in dmi.states)
    columns = max(1, math.ceil(math.sqrt(count)))
    sheet = Image.new("RGBA", (columns * dmi.width, max(1, math.ceil(count / columns)) * dmi.height))
    lines = ["# BEGIN DMI", "version = 4.0", f"\twidth = {dmi.width}", f"\theight = {dmi.height}"]

    index = 0
    for state in dmi.states:
        if len(state.images) != state.dirs * state.frames:
            raise ValueError(f"{state.name!r} has {len(state.images)} images for {state.dirs} dirs of {state.frames} frames")
        if '"' in state.name or "\n" in state.name:
            raise ValueError(f"{state.name!r}: icon state names can't have quotes or line breaks in them")

        lines += [f'state = "{state.name}"', f"\tdirs = {state.dirs}", f"\tframes = {state.frames}"]
        if state.delays:
            lines.append(f"\tdelay = {state.delays}")
        lines += ["\t" + line for line in state.other]
        for image in state.images:
            sheet.paste(image, (index % columns * dmi.width, index // columns * dmi.height))
            index += 1

    info = PngInfo()
    info.add_text("Description", "\n".join([*lines, "# END DMI", ""]), zip=True)

    # Written beside it first, so a game that's running or a crash never sees half a file
    temporary = path + ".tmp"
    sheet.save(temporary, "PNG", pnginfo=info)
    os.replace(temporary, path)
