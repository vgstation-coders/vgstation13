"""
The 3D texture format (see icons/3d_textures.md), and what scripts need to build models in it. README.md shows how.

Everything is in pixels, 32 to a tile. x runs right and y runs back from the front-left corner of the tile, as seen from in
front of the object, and z runs up from the floor.
"""

import difflib
import os

from PIL import Image

import dmi

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
FACES = ("front", "back", "left", "right", "side", "top")
SPECIAL = ("rest", "fixed", "door")  # Not faces, but they go after an icon state's name like one


def path_3d(path):
    return path[:-len(".dmi")] + ".3d.dmi"


def path_2d(path):
    return path[:-len(".3d.dmi")] + ".dmi"


def split_name(name):
    """
    Splits a 3D texture's name as the game does: "snack front2" is ("snack", "front", 2). "rest", "fixed" and
    "door" have the number None, and so has a name the game doesn't know.
    """
    icon_state, _, face = name.rpartition(" ")
    face = face.lower()
    if face in SPECIAL:
        return icon_state, face, None

    letters = face.rstrip("0123456789")
    return (icon_state, letters, int(face[len(letters):] or 1)) if letters in FACES else (icon_state, face, None)


class Icon:
    """
    A 2D .dmi, by its path from the current folder or from the repository's main folder. tall is how high the images in its
    .3d.dmi have to be, for models taller than the icon: a wall is 40 pixels high.
    """

    def __init__(self, path, tall=0):
        if path.lower().endswith(".3d.dmi"):
            path = path_2d(path)
        if not path.lower().endswith(".dmi"):
            raise dmi.DmiError(f"{path} isn't a .dmi file.")

        self.path = path if os.path.exists(path) else os.path.join(ROOT, path)
        contents = dmi.read(self.path)
        self.width, self.height = contents.width, contents.height
        self.states = {}
        for state in contents.states:
            self.states.setdefault(state.name, state)

        path = path_3d(self.path)
        self.tall = max(tall, self.height, dmi.read(path).height if os.path.exists(path) else 0)

    def __getitem__(self, name):
        if name in self.states:
            return self.states[name]

        close = difflib.get_close_matches(name, self.states, 3, 0.5)
        hint = f" Did you mean {' or '.join(map(repr, close))}?" if close else ""
        raise dmi.DmiError(f"{self.path} has no icon state {name!r}.{hint}")

    def frames(self, name, dir=0):
        """An icon state's frames. dir counts in a DMI's order: south, north, east, west."""
        state = self[name]
        return state.images[dir if dir < state.dirs else 0::state.dirs]

    def image(self, name, dir=0):
        """An icon state's first frame"""
        return self.frames(name, dir)[0]

    def textures(self):
        """What's in its .3d.dmi: an empty Dmi if there's none yet"""
        path = path_3d(self.path)
        textures = dmi.read(path) if os.path.exists(path) else dmi.Dmi(self.width, self.tall)
        if textures.height < self.tall:  # The floor stays at the bottom
            for state in textures.states:
                state.images = [image.crop((0, textures.height - self.tall, image.width, image.height)) for image in state.images]
            textures.height = self.tall
        return textures


class Box:
    """One box of a model, measured from the opaque pixels of its faces' first frames as the game measures it"""

    def __init__(self, number, faces, width, height):
        self.number = number
        self.faces = faces  # dmi.State of each face it has
        self.opaque = {face: state.images[0].getchannel("A").getbbox() for face, state in faces.items()}
        front, left, back, top = (self.opaque.get(face) for face in ("front", "left", "back", "top"))
        right = self.opaque.get("right" if "right" in faces else "side")

        self.x, self.y = (0, width), (0, min(width, height))
        if top:
            self.x, self.y = (top[0], top[2]), (height - top[3], height - top[1])
        else:
            if front:
                self.x = front[0], front[2]
            if right:
                self.y = right[0], right[2]
            elif left:
                self.y = width - left[2], width - left[0]

        upright = front or right or left or back
        self.z = (height - upright[3], height - upright[1]) if upright else (0, height)


def boxes_of(states, width, height):
    """The boxes a .3d.dmi's states make, as {icon state: [Box]}, lowest number first"""
    faces = {}
    for state in states:
        icon_state, face, number = split_name(state.name)
        if number is not None and state.images:
            faces.setdefault(icon_state, {}).setdefault(number, {})[face] = state

    return {icon_state: [Box(number, numbers[number], width, height) for number in sorted(numbers)]
            for icon_state, numbers in faces.items()}


class Model:
    """The boxes that make one icon state of an Icon"""

    def __init__(self, icon, state):
        icon[state]  # Says so if there's none
        self.icon = icon
        self.state = state
        self.states = []
        self.boxes = 0

    def box(self, x, y, z, delays=None, number=None, **faces):
        """
        Adds a box from x[0] to x[1], y[0] to y[1] and z[0] to z[1]. Its faces are given by name: front, back, left, right,
        side (both sides) and top. Each is one of:
          a color, such as (90, 90, 90)
          an image exactly as big as that side of the box, drawn as it's seen from outside the box
          a list of images, for an animation. delays is then how long each shows, such as "2,2,4", in tenths of a second.
        The front is on the left of right and side, on the right of left, and at the bottom of top.
        Boxes count up from 1. An overlay's are painted on the machine's box with the same number, which number can give.
        """
        self.boxes = number or self.boxes + 1
        icon, label = self.icon, f"{self.state!r} box {self.boxes}"
        if not (0 <= x[0] < x[1] <= icon.width and 0 <= y[0] < y[1] <= icon.height and 0 <= z[0] < z[1] <= icon.tall):
            raise ValueError(f"{label} is empty or goes past the {icon.width}x{icon.height} icon, {icon.tall} high: {x} {y} {z}")

        # Where each face goes in its image: its left edge, its top edge, width and height
        width, depth, height = x[1] - x[0], y[1] - y[0], z[1] - z[0]
        above = icon.tall - z[1]
        places = {
            "front": (x[0], above, width, height),
            "back": (icon.width - x[1], above, width, height),
            "side": (y[0], above, depth, height),
            "right": (y[0], above, depth, height),
            "left": (icon.width - y[1], above, depth, height),
            "top": (x[0], icon.tall - y[1], width, depth),
        }
        for face in sorted(faces, key=FACES.index):
            left, top, *size = places[face]
            images = faces[face] if isinstance(faces[face], list) else [faces[face]]
            state = dmi.State(f"{self.state} {face}{self.boxes if self.boxes > 1 else ''}", frames=len(images))
            if len(images) > 1:
                state.delays = delays or ",".join("1" * len(images))

            for image in images:
                if isinstance(image, tuple):
                    image = blank(*size, image)
                if image.size != tuple(size):
                    raise ValueError(f"{label}: its {face} is {image.size} pixels, but has to be {tuple(size)}")
                canvas = blank(icon.width, icon.tall)
                canvas.paste(image, (left, top))
                state.images.append(canvas)

            if face in ("front", "top"):
                opaque = state.images[0].getchannel("A").getbbox()
                if opaque != (left, top, left + size[0], top + size[1]):
                    raise ValueError(f"{label}: the edges of its {face} are see-through, and they set the box's size. Make the box "
                                     "smaller, or give two opposite corners a nearly see-through pixel, such as (0, 0, 0, 1)")
            self.states.append(state)

        return self

    def rest(self, x, *heights):
        """Makes it a bed, for lying on from x[0] to x[1] at a height. More than one height makes shelves."""
        canvas = blank(self.icon.width, self.icon.tall)
        for height in heights:
            canvas.paste(blank(x[1] - x[0], 1, (255, 255, 255)), (x[0], self.icon.tall - height - 1))
        self.states.append(dmi.State(f"{self.state} rest", [canvas]))
        return self

    def fixed(self):
        """Keeps it from being turned away from the wall it's against"""
        return self._mark("fixed")

    def door(self):
        """Stands it across the way through, between what's beside it, whatever its dir"""
        return self._mark("door")

    def _mark(self, name):
        self.states.append(dmi.State(f"{self.state} {name}", [blank(self.icon.width, self.icon.tall, (255, 255, 255))]))
        return self


def save(*models):
    """Puts models in their icons' .3d.dmi files, in place of what those icon states had. Other icon states stay as they are."""
    paths = {}
    for model in models:
        paths.setdefault(model.icon.path, []).append(model)

    for path, of_icon in paths.items():
        replaced = {model.state for model in of_icon}
        textures = of_icon[0].icon.textures()
        textures.states = [state for state in textures.states if split_name(state.name)[0] not in replaced]
        for model in of_icon:
            textures.states += model.states
        dmi.write(path_3d(path), textures)


# Painting helpers. Each returns a new image.

def blank(width, height, color=(0, 0, 0, 0)):
    return Image.new("RGBA", (width, height), color)


def shade(image, factor):
    """An image or a color made darker (below 1) or lighter (above 1)"""
    if isinstance(image, tuple):
        return tuple(min(255, round(value * factor)) for value in image[:3]) + tuple(image[3:])

    *colors, alpha = image.split()
    return Image.merge("RGBA", [color.point(lambda value: min(255, round(value * factor))) for color in colors] + [alpha])


def framed(width, height, fill, edge):
    """A rectangle with an outline a pixel wide"""
    image = blank(width, height, edge)
    image.paste(blank(width - 2, height - 2, fill), (1, 1))
    return image


def mirror(image):
    return image.transpose(Image.Transpose.FLIP_LEFT_RIGHT)


def stretch(image, width, height):
    """An image made bigger by repeating its pixels, or smaller by leaving some out"""
    return image.resize((width, height), Image.Resampling.NEAREST)


def filled(image):
    """
    An image with the see-through pixels around its picture filled in from the nearest ones beside or above them, as a
    box's faces go right up to its edges. Holes in the picture stay.
    """
    result = image.copy()
    rows = []
    for y in range(image.height):
        row = image.crop((0, y, image.width, y + 1))
        bounds = row.getchannel("A").getbbox()
        if bounds:
            left, _, right, _ = bounds
            row.paste(row.getpixel((left, 0)), (0, 0, left, 1))
            row.paste(row.getpixel((right - 1, 0)), (right, 0, image.width, 1))
            rows.append((y, row))

    for y in range(image.height):
        above = [row for at, row in rows if at <= y]
        result.paste(above[-1] if above else rows[0][1] if rows else blank(image.width, 1, (0, 0, 0, 1)), (0, y))
    return result
