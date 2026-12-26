"""Makes a first version of a model out of a 2D sprite: one box, with faces cut out of the sprite."""

import dmi
from model import Model, blank, filled, save, shade, split_name, stretch

NORTH, EAST, WEST = 1, 2, 3  # A DMI's order of dirs, after south


class Starter:
    """
    How big the box is, and which part of the sprite is its front, top and side. It's worked out from one icon state and used
    for the others too, so a machine doesn't change size when it breaks or turns off.
    """

    def __init__(self, icon, name, depth=None, height=None, top=None, side=None, gap=2):
        self.icon = icon
        state, sprite = icon[name], icon.image(name)
        bounds = sprite.getchannel("A").getbbox()
        if bounds is None:
            raise dmi.DmiError(f"{name!r} is empty in its first frame, so there's nothing to make a model from.")

        left, highest, right, _ = bounds
        turns = state.dirs > 1  # Its sides and back have sprites of their own
        if side is None:
            side = 2 if not turns and shows_side(sprite.crop(bounds)) else 0
        if height is None:
            height = icon.height - highest - (2 if top is None else top)
        self.first_row = icon.height - height
        if top is None:
            top = max(0, self.first_row - highest)
        if self.first_row < highest:
            raise dmi.DmiError(f"{name!r} is only {icon.height - highest} pixels high, so --height can't be {height}.")
        if height < 1 or top > self.first_row or side >= right - left:
            raise dmi.DmiError(f"That leaves nothing of {name!r} for the front. Give a smaller --top or --side.")

        self.side_columns = right - side, right
        if depth is None:
            west = self._columns(WEST, name)
            depth = west[1] - west[0] if turns else icon.width // 2
        tile = min(icon.width, icon.height)
        if not 2 <= depth <= tile:
            raise dmi.DmiError(f"--depth has to be from 2 to {tile}, not {depth}.")

        far = tile - min(gap, tile - depth)
        self.x, self.y, self.z = (left, right - side), (far - depth, far), (0, height)
        self.top_rows = top
        self.depth, self.height = depth, height

    def _columns(self, dir, name):
        bounds = self.icon.image(name, dir).getchannel("A").getbbox() or (0, 0, self.icon.width, 0)
        return bounds[0], bounds[2]

    def model(self, name):
        state = self.icon[name]
        fronts = [self._cut(frame, self.x) for frame in state.south()]
        faces = {"front": fronts, "top": self._top(state.images[0], fronts[0])}
        if state.dirs > 1:
            for face, dir in ("back", NORTH), ("left", EAST), ("right", WEST):
                columns = self._columns(dir, name)
                width = self.x[1] - self.x[0] if face == "back" else self.depth
                images = [stretch(self._cut(frame, columns), width, self.height) for frame in self.icon.frames(name, dir)]
                faces[face] = images if any(image != images[0] for image in images) else images[0]
        else:
            faces["side"] = self._side(state.images[0], fronts[0])

        model = Model(self.icon, name).box(self.x, self.y, self.z, delays=state.delays, **faces)
        model.states[0].other = list(state.other)
        return model

    def _cut(self, frame, columns):
        """What a sprite has in some columns, from the model's top to the floor"""
        return filled(frame.crop((columns[0], self.first_row, columns[1], self.icon.height)))

    def _side(self, sprite, front):
        """The strip on the right of the sprite, carried back. The strip's last column is taken to be the outline."""
        strip = self._cut(sprite, self.side_columns) if self.side_columns[0] < self.side_columns[1] else front
        edge = strip.crop((strip.width - 1, 0, strip.width, strip.height))
        if self.side_columns[1] - self.side_columns[0] > 1:
            middle = strip.crop((0, 0, strip.width - 1, strip.height))
        else:
            column = max(0, front.width - 2)
            middle = shade(front.crop((column, 0, column + 1, front.height)), 0.8)

        image = stretch(edge, self.depth, self.height)
        if self.depth > 2:
            image.paste(stretch(middle, self.depth - 2, self.height), (1, 0))
        return image

    def _top(self, sprite, front):
        """The strip above the front, carried back. The strip's first row is taken to be the outline."""
        rows = range(self.first_row - self.top_rows, self.first_row)
        side = self.side_columns[1] - self.side_columns[0]
        strip = [stretch(row.crop((bounds[0], 0, max(bounds[0] + 1, bounds[2] - side), 1)), front.width, 1)
                 for row in (sprite.crop((0, y, sprite.width, y + 1)) for y in rows)
                 if (bounds := row.getchannel("A").getbbox())]  # It's often a little narrower than the front, or off to its right
        if len(strip) > 1:
            edge, middle = strip[0], blank(front.width, len(strip) - 1)
            for y, row in enumerate(strip[1:]):
                middle.paste(row, (0, y))
        else:
            row = min(1, front.height - 1)
            edge, middle = front.crop((0, 0, front.width, 1)), shade(front.crop((0, row, front.width, row + 1)), 1.15)

        image = stretch(edge, front.width, self.depth)
        if self.depth > 2:
            image.paste(stretch(middle, front.width, self.depth - 2), (0, 1))
        if side:  # The sprite's right outline is past its side
            image.paste(image.crop((0, 0, 1, self.depth)), (front.width - 1, 0))
        return image


def shows_side(sprite):
    """
    Whether the two columns on the right of a sprite look like a machine's side: drawn nearly all the way down, and not
    just the mirror image of the two on its left
    """
    if sprite.width < 8 or sprite.height < 8:
        return False

    right = [(sprite.getpixel((sprite.width - 1, y)), sprite.getpixel((sprite.width - 2, y))) for y in range(sprite.height)]
    left = [(sprite.getpixel((0, y)), sprite.getpixel((1, y))) for y in range(sprite.height)]
    drawn = sum(inner[3] > 0 for _, inner in right)
    mirrored = sum(a == b for a, b in zip(left, right))
    return drawn >= 0.75 * sprite.height and mirrored < 0.75 * sprite.height


def make(icon, names, replace=False, **options):
    """Puts models of icon states in an icon's .3d.dmi. Returns those it made, and those it left alone as they have one."""
    textures = icon.textures()
    had = {name for name in names if any(split_name(state.name)[0] == name for state in textures.states)}
    makes = [name for name in names if replace or name not in had]
    if makes:
        starter = Starter(icon, names[0], **options)
        save(*(starter.model(name) for name in makes))
    return makes, [name for name in names if name not in makes]
