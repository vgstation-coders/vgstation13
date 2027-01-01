"""Draws models as OpenDream's 3D view does, without the game. The numbers and rules here are the client's."""

import argparse
import math
import os
import sys
import tempfile

from PIL import Image, ImageChops, ImageDraw

import dmi
from model import Icon, boxes_of, save

TILT = math.radians(40)  # opendream.view3d_tilt
DISTANCE = 20 * 32  # opendream.view3d_distance
WALL_HEIGHT = 40  # opendream.view3d_wall_height
TITLES = ("2D", "front", "right", "back", "left")
LABEL = 16


class Camera:
    """Looks at the middle of a model's tile from in front (turn 0), from its right, from behind or from its left"""

    def __init__(self, turn, scale, icon, middle):
        self.ahead = (0, -1, 0, 1)[turn], (1, 0, -1, 0)[turn]
        self.right = self.ahead[1], -self.ahead[0]
        self.tile = min(icon.width, icon.height)
        self.center = icon.width / 2, self.tile / 2
        away = DISTANCE * math.sin(TILT)
        self.position = (self.center[0] - self.ahead[0] * away, self.center[1] - self.ahead[1] * away, DISTANCE * math.cos(TILT))
        self.scale, self.middle = scale, middle

    def project(self, point):
        x, y, z = (a - b for a, b in zip(point, self.position))
        ahead = x * self.ahead[0] + y * self.ahead[1]
        across = x * self.right[0] + y * self.right[1]
        scale = self.scale * DISTANCE / (ahead * math.sin(TILT) - z * math.cos(TILT))
        return self.middle[0] + across * scale, self.middle[1] - (ahead * math.cos(TILT) + z * math.sin(TILT)) * scale

    def ground(self, ahead, across, z=0):
        """A point on the ground, from the middle of the tile"""
        return self.project((*(middle + a * ahead + b * across for middle, a, b in zip(self.center, self.ahead, self.right)), z))


def draw_quad(canvas, camera, corners, image, pixels):
    """Draws part of an image on a flat four-sided shape: its corners, and the pixel of the image at each"""
    screen = [camera.project(corner) for corner in corners]
    equations = []
    for (x, y), (u, v) in zip(screen, pixels):
        equations += [[x, y, 1, 0, 0, 0, -u * x, -u * y, u], [0, 0, 0, x, y, 1, -v * x, -v * y, v]]
    drawn = image.transform(canvas.size, Image.Transform.PERSPECTIVE, solve(equations), Image.Resampling.NEAREST)

    mask = Image.new("L", canvas.size)
    ImageDraw.Draw(mask).polygon(screen, fill=255)
    drawn.putalpha(ImageChops.darker(drawn.getchannel("A"), mask))
    canvas.alpha_composite(drawn)


def solve(rows):
    """Solves linear equations, each a list of factors and then what they add up to"""
    for i in range(len(rows)):
        pivot = max(range(i, len(rows)), key=lambda row: abs(rows[row][i]))
        rows[i], rows[pivot] = rows[pivot], rows[i]
        rows[i] = [value / rows[i][i] for value in rows[i]]
        for j, row in enumerate(rows):
            if j != i:
                rows[j] = [a - row[i] * b for a, b in zip(row, rows[i])]
    return [row[-1] for row in rows]


def can_cover(box, other, position):
    """Whether a box could hide some of another: not if the camera and the other box are both past one of its sides"""
    return not any((b[0] >= a[1] and at >= a[1]) or (b[1] <= a[0] and at <= a[0])
                   for a, b, at in zip((box.x, box.y, box.z), (other.x, other.y, other.z), position))


def draw_box(canvas, camera, box, faces, sprite, frame):
    """
    Draws the sides of a box the camera sees. faces is the box itself, or that of an overlay painted on it. sprite is
    what its front shows if it has none, or None.
    """
    (x0, x1), (y0, y1), (z0, z1) = box.x, box.y, box.z
    own = box is faces
    images = {face: state.south()[frame % state.frames] for face, state in faces.faces.items()}
    width = next(iter(images.values())).width
    front = images.get("front", sprite)
    fill = front if own else None  # An overlay without one of the faces leaves the box's own showing

    def upright(image, start, end, u0, u1):
        if image:
            draw_quad(canvas, camera, [(*start, z0), (*end, z0), (*end, z1), (*start, z1)], image,
                      [(u0, image.height - z0), (u1, image.height - z0), (u1, image.height - z1), (u0, image.height - z1)])

    camera_x, camera_y, camera_z = camera.position
    side = images.get("side")
    if camera_y < y0:
        upright(front, (x0, y0), (x1, y0), x0, x1)
    if camera_x > x1:
        if right := images.get("right", side):
            upright(right, (x1, y0), (x1, y1), y0, y1)
        else:
            upright(fill, (x1, y0), (x1, y1), x1 - 0.5, x1 - 0.5001)
    if camera_x < x0:
        if left := images.get("left"):
            upright(left, (x0, y1), (x0, y0), width - y1, width - y0)
        elif side:
            upright(side, (x0, y1), (x0, y0), y1, y0)
        else:
            upright(fill, (x0, y1), (x0, y0), x0 + 0.5, x0 + 0.5001)
    if camera_y > y1:
        if back := images.get("back"):
            upright(back, (x1, y1), (x0, y1), width - x1, width - x0)
        elif own and side:
            upright(side, (x1, y1), (x0, y1), y0, y1)
        else:
            upright(fill, (x1, y1), (x0, y1), x0 + 0.5, x0 + 0.5001)
    if camera_z > z1:
        corners = [(x0, y0, z1), (x1, y0, z1), (x1, y1, z1), (x0, y1, z1)]
        if top := images.get("top"):
            draw_quad(canvas, camera, corners, top,
                      [(x0, top.height - y0), (x1, top.height - y0), (x1, top.height - y1), (x0, top.height - y1)])
        elif fill:
            row = fill.height - z1 + 0.5
            draw_quad(canvas, camera, corners, fill, [(x0, row), (x1, row), (x1, row + 0.0001), (x0, row + 0.0001)])


def draw_boxes(canvas, camera, pairs, sprite, frame):
    """Draws boxes far to near, each with the faces that go on it"""
    while pairs:
        chosen = next((pair for pair in pairs if not any(pair[0] is not other[0] and can_cover(pair[0], other[0], camera.position)
                                                         for other in pairs)), pairs[0])
        pairs.remove(chosen)
        draw_box(canvas, camera, *chosen, sprite if chosen[1].number == 1 else None, frame)


def front_seen(box, boxes):
    """What of a box's front other boxes don't hide, seen from straight in front: (left, bottom, right, top) pieces"""
    pieces = [(box.x[0], box.z[0], box.x[1], box.z[1])]
    for other in boxes:
        if other.y[0] >= box.y[0]:
            continue
        left = []
        for x0, z0, x1, z1 in pieces:
            a0, a1 = max(x0, other.x[0]), min(x1, other.x[1])
            b0, b1 = max(z0, other.z[0]), min(z1, other.z[1])
            if a0 >= a1 or b0 >= b1:
                left.append((x0, z0, x1, z1))
            else:
                left += [piece for piece in ((x0, z0, x1, b0), (x0, b1, x1, z1), (x0, b0, a0, b1), (a1, b0, x1, b1))
                         if piece[0] < piece[2] and piece[1] < piece[3]]
        pieces = left
    return pieces


def draw_flat_overlay(canvas, camera, boxes, image):
    """Paints an overlay without 3D textures on the fronts of the boxes, where it's drawn in 2D"""
    for box in boxes:
        if camera.position[1] >= box.y[0]:
            continue
        pieces = [(0, 0, *image.size)] if len(boxes) == 1 else front_seen(box, boxes)
        for x0, z0, x1, z1 in pieces:
            y = box.y[0]
            draw_quad(canvas, camera, [(x0, y, z0), (x1, y, z0), (x1, y, z1), (x0, y, z1)], image,
                      [(x0, image.height - z0), (x1, image.height - z0), (x1, image.height - z1), (x0, image.height - z1)])


def draw_room(canvas, camera, wall):
    """The floor around the model, and a wall behind it as the camera sees it"""
    draw = ImageDraw.Draw(canvas)
    tiles = math.ceil(camera.center[0] / 32) + 1
    for ahead in range(-tiles, tiles + 1):
        for across in range(-tiles, tiles + 1):
            corners = [(32 * (ahead + a) - 16, 32 * (across + b) - 16) for a, b in ((0, 0), (0, 1), (1, 1), (1, 0))]
            draw.polygon([camera.ground(*corner) for corner in corners],
                         fill=(104, 104, 104) if (ahead + across) % 2 else (96, 96, 96), outline=(78, 78, 78))
    if wall:
        near, far, wide = camera.tile / 2, camera.tile / 2 + 32, camera.center[0] + 32
        low = [camera.ground(near, -wide), camera.ground(near, wide)]
        high = [camera.ground(near, wide, WALL_HEIGHT), camera.ground(near, -wide, WALL_HEIGHT)]
        back = [camera.ground(far, -wide, WALL_HEIGHT), camera.ground(far, wide, WALL_HEIGHT)]
        draw.polygon(low + high, fill=(70, 68, 60), outline=(40, 40, 36))
        draw.polygon(back + high, fill=(84, 82, 74), outline=(40, 40, 36))


def draw_row(icon, name, boxes, overlays=(), frame=0, wall=False, scale=5):
    """A picture of an icon state: its 2D sprite, then its model from four sides. overlays are (2D frames, boxes) pairs."""
    cell = (icon.width + 20) * scale, (icon.tall + 24) * scale
    row = Image.new("RGBA", (cell[0] * 5, cell[1] + LABEL), (40, 40, 48))
    draw = ImageDraw.Draw(row)
    for index, title in enumerate(TITLES):
        draw.text((cell[0] * index + 4, 2), f"{name}: {title}" if index == 0 else title, fill=(230, 230, 230))

    sprite = icon.frames(name)[frame % icon[name].frames]
    flat = sprite.copy()
    for images, _ in overlays:
        flat.paste(images[frame % len(images)], (0, 0), images[frame % len(images)])
    flat = flat.resize((icon.width * scale, icon.height * scale), Image.Resampling.NEAREST)
    row.alpha_composite(flat, ((cell[0] - flat.width) // 2, LABEL + (cell[1] - flat.height) // 2))

    for turn in range(4):
        canvas = Image.new("RGBA", cell)
        camera = Camera(turn, scale, icon, (cell[0] / 2, cell[1] * 0.64))
        draw_room(canvas, camera, wall)
        draw_boxes(canvas, camera, [(box, box) for box in boxes], sprite, frame)
        for images, overlay_boxes in overlays:
            if overlay_boxes:
                by_number = {box.number: box for box in boxes}
                draw_boxes(canvas, camera, [(by_number.get(box.number, box), box) for box in overlay_boxes], None, frame)
            else:
                draw_flat_overlay(canvas, camera, boxes, images[frame % len(images)])
        row.alpha_composite(canvas, (cell[0] * (turn + 1), LABEL))
    return row


def stacked(rows):
    sheet = Image.new("RGB", (max(row.width for row in rows), sum(row.height for row in rows)), (40, 40, 48))
    y = 0
    for row in rows:
        sheet.paste(row, (0, y))
        y += row.height
    return sheet


def preview(icon, names, overlays=(), **options):
    """Draws icon states from an icon's .3d.dmi: all it has if none are named. overlays are written as "[file.dmi>]state"."""
    models = boxes_of(icon.textures().states, icon.width, icon.tall)
    names = names or [name for name in models if name in icon.states]
    for name in names:
        icon[name]
        if name not in models:
            raise dmi.DmiError(f"{name!r} has no 3D textures yet. Make some with: python tools/icon3d new {icon.path} {name}")
    if not names:
        raise dmi.DmiError(f"{icon.path} has no 3D textures yet. Make some with: python tools/icon3d new {icon.path} <icon state>")

    drawn = []
    for overlay in overlays:
        path, _, state = overlay.rpartition(">")
        other = Icon(path) if path else icon
        of_other = boxes_of(other.textures().states, other.width, other.tall) if path else models
        drawn.append((other.frames(state), of_other.get(state)))
    return stacked([draw_row(icon, name, models[name], drawn, **options) for name in names])


def show(*models):
    """For a script that builds models: draws them, or with --save, puts them in the game's files"""
    parser = argparse.ArgumentParser(description="Draws the model this script builds.")
    parser.add_argument("--out", metavar="FILE.png", help="save the picture here instead of opening it")
    parser.add_argument("--save", action="store_true", help="put the model in the .3d.dmi beside its icon")
    args = parser.parse_args()

    rows = []
    for model in models:
        boxes = boxes_of(model.states, model.icon.width, model.icon.tall)[model.state]
        rows.append(draw_row(model.icon, model.state, boxes))
    present(stacked(rows), args.out)
    if args.save:
        save(*models)
        print("Saved", ", ".join(repr(model.state) for model in models))


def present(picture, out):
    """Saves a picture, or without a name for it, opens it"""
    path = out or os.path.join(tempfile.gettempdir(), "icon3d_preview.png")
    picture.save(path)
    print(f"Drew {path}")
    if not out:
        if sys.platform == "win32":
            os.startfile(path)
        else:
            picture.show()
