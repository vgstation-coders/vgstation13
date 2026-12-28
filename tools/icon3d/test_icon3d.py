"""Tests for the 3D texture tools. Run them with: python tools/icon3d/test_icon3d.py"""

import contextlib
import io
import os
import runpy
import sys
import tempfile
import unittest
from pathlib import Path
from unittest import mock

from PIL import Image

import check
import dmi
import preview
import starter
from model import Box, Icon, Model, blank, boxes_of, path_3d, save, split_name

COLORS = {"front": (200, 0, 0), "right": (0, 200, 0), "back": (0, 0, 200), "left": (200, 200, 0), "top": (0, 200, 200)}


def contents(textures):
    """All of a Dmi, in a form that can be compared"""
    return textures.width, textures.height, [(state.name, state.dirs, state.frames, state.delays, state.other,
                                              [image.tobytes() for image in state.images]) for state in textures.states]


def face(left, top, right, bottom):
    image = blank(32, 32)
    image.paste((90, 90, 90), (left, top, right, bottom))
    return dmi.State("", [image])


class TemporaryIcon(unittest.TestCase):
    """Works on a 2D icon in a folder of its own, with a machine that's on, off and broken"""

    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.path = os.path.join(folder.name, "machine.dmi")

        frames = []
        for color in (250, 0, 0), (0, 250, 0):
            frame = blank(32, 32)
            frame.paste((40, 40, 40), (6, 4, 26, 31))
            frame.paste(color, (8, 8, 22, 28))
            frame.paste((120, 120, 120), (24, 5, 25, 31))
            frames.append(frame)
        dmi.write(self.path, dmi.Dmi(32, 32, [dmi.State("on", frames, frames=2, delays="2,5", other=["rewind = 1"]),
                                              dmi.State("off", frames[:1]), dmi.State("broken one", frames[1:]),
                                              dmi.State("turns", frames[:1] * 4, dirs=4)]))
        self.icon = Icon(self.path)

    def textures(self):
        return dmi.read(path_3d(self.path))


class DmiTests(TemporaryIcon):
    def test_everything_survives_writing(self):
        before = dmi.read(self.path)
        dmi.write(self.path, before)
        self.assertEqual(contents(dmi.read(self.path)), contents(before))

    def test_every_texture_in_the_game_survives_writing(self):
        for path in check.find_all():
            before = dmi.read(path)
            dmi.write(self.path, before)
            self.assertEqual(contents(dmi.read(self.path)), contents(before), path)

    def test_unusable_files_are_explained(self):
        plain = self.path + ".png"
        Image.new("RGBA", (32, 32)).save(plain)
        for path in plain, self.path + "missing", __file__:
            with self.assertRaises(dmi.DmiError):
                dmi.read(path)


class FormatTests(unittest.TestCase):
    """The same cases as the client's Icon3DTests"""

    def test_names(self):
        self.assertEqual(split_name("snack front"), ("snack", "front", 1))
        self.assertEqual(split_name("two words Top12"), ("two words", "top", 12))
        self.assertEqual(split_name("bed rest"), ("bed", "rest", None))
        self.assertEqual(split_name("snack fornt2"), ("snack", "fornt2", None))
        self.assertEqual(split_name("front"), ("", "front", 1))

    def test_box_is_measured_from_its_top_and_front(self):
        box = Box(1, {"top": face(4, 12, 28, 26), "front": face(4, 7, 28, 22)}, 32, 32)
        self.assertEqual((box.x, box.y, box.z), ((4, 28), (6, 20), (10, 25)))

    def test_without_a_top_the_sides_give_the_depth(self):
        box = Box(1, {"front": face(5, 2, 27, 32), "side": face(8, 2, 24, 32)}, 32, 32)
        self.assertEqual((box.x, box.y), ((5, 27), (8, 24)))
        box = Box(1, {"front": face(5, 2, 27, 32), "left": face(2, 2, 18, 32)}, 32, 32)
        self.assertEqual((box.x, box.y), ((5, 27), (14, 30)))


class ModelTests(TemporaryIcon):
    def test_box_is_where_it_was_put(self):
        model = Model(self.icon, "on").box((4, 28), (6, 20), (10, 25), **COLORS).box((8, 12), (8, 12), (25, 30), **COLORS)
        first, second = boxes_of(model.states, 32, 32)["on"]
        self.assertEqual((first.x, first.y, first.z), ((4, 28), (6, 20), (10, 25)))
        self.assertEqual((second.number, second.x, second.y, second.z), (2, (8, 12), (8, 12), (25, 30)))
        self.assertEqual(first.opaque["left"], (12, 7, 26, 22))
        self.assertEqual(first.opaque["right"], (6, 7, 20, 22))

    def test_mistakes_are_refused(self):
        model = Model(self.icon, "on")
        with self.assertRaises(ValueError):
            model.box((4, 40), (6, 20), (0, 10), **COLORS)
        with self.assertRaises(ValueError):
            model.box((4, 28), (6, 20), (0, 10), front=blank(3, 3, (1, 1, 1)))
        with self.assertRaises(dmi.DmiError):
            Model(self.icon, "no such state")

    def test_rest(self):
        (rest,) = Model(self.icon, "on").rest((2, 30), 13).states
        self.assertEqual(rest.images[0].getbbox(), (2, 18, 30, 19))

    def test_taller_than_the_icon(self):
        save(Model(self.icon, "off").box((4, 28), (6, 20), (0, 25), **COLORS).rest((4, 28), 25))
        icon = Icon(self.path, tall=40)
        save(Model(icon, "on").box((0, 32), (0, 32), (0, 40), **COLORS).door())

        textures = self.textures()
        self.assertEqual((textures.width, textures.height), (32, 40))
        self.assertTrue(all(image.size == (32, 40) for state in textures.states for image in state.images))
        self.assertIn("on door", [state.name for state in textures.states])
        boxes = boxes_of(textures.states, 32, 40)
        self.assertEqual((boxes["on"][0].y, boxes["on"][0].z), ((0, 32), (0, 40)))
        self.assertEqual((boxes["off"][0].x, boxes["off"][0].y, boxes["off"][0].z), ((4, 28), (6, 20), (0, 25)))  # Still on the floor
        self.assertEqual(textures.states[[state.name for state in textures.states].index("off rest")].images[0].getbbox(), (4, 14, 28, 15))
        self.assertEqual(Icon(self.path).tall, 40)
        self.assertEqual(check.check(path_3d(self.path)), {})
        with self.assertRaises(ValueError):
            Model(icon, "on").box((0, 32), (0, 40), (0, 40), **COLORS)  # Still a tile deep


class NewTests(TemporaryIcon):
    def test_states_share_a_size_and_animations_are_kept(self):
        starter.make(self.icon, ["on", "broken one"], depth=12, height=20)
        textures = self.textures()
        boxes = boxes_of(textures.states, 32, 32)
        for name in "on", "broken one":
            (box,) = boxes[name]
            self.assertEqual((box.x, box.y, box.z), ((6, 24), (18, 30), (0, 20)))
        front = textures.states[0]
        self.assertEqual((front.name, front.frames, front.delays, front.other), ("on front", 2, "2,5", ["rewind = 1"]))
        self.assertFalse(check.check(path_3d(self.path)))

    def test_other_states_are_kept_exactly(self):
        starter.make(self.icon, ["on"])
        before = contents(self.textures())[2]
        self.assertEqual(starter.make(self.icon, ["off", "on"]), (["off"], ["on"]))
        self.assertEqual(contents(self.textures())[2][:len(before)], before)

        starter.make(self.icon, ["on"], replace=True, depth=8)
        names = [state.name for state in self.textures().states]
        self.assertEqual(sorted(names), ["off front", "off side", "off top", "on front", "on side", "on top"])

    def test_sprites_with_directions_give_every_side(self):
        starter.make(self.icon, ["turns"])
        (box,) = boxes_of(self.textures().states, 32, 32)["turns"]
        self.assertEqual(set(box.faces), {"front", "back", "left", "right", "top"})
        self.assertEqual(box.y, (10, 30))  # As deep as the sprite facing west is wide

    def test_impossible_sizes_are_explained(self):
        for options in {"depth": 99}, {"height": 31}, {"top": 30}, {"side": 20}:
            with self.assertRaises(dmi.DmiError):
                starter.make(self.icon, ["on"], **options)


class PreviewTests(TemporaryIcon):
    def test_each_side_shows_its_face(self):
        save(Model(self.icon, "on").box((6, 26), (6, 26), (0, 20), **COLORS))
        picture = preview.preview(Icon(self.path), ["on"], scale=4)
        cell = picture.width // 5
        for index, seen in enumerate(("front", "right", "back", "left"), 1):
            column = picture.crop((cell * index + cell // 2, 0, cell * index + cell // 2 + 1, picture.height))
            colors = {color for _, color in column.getcolors()}
            self.assertEqual({name for name, color in COLORS.items() if color in colors}, {seen, "top"})

    def test_frames(self):
        starter.make(self.icon, ["on"])
        first, second = (preview.preview(self.icon, ["on"], frame=frame) for frame in (0, 1))
        self.assertNotEqual(first.tobytes(), second.tobytes())


class CheckTests(TemporaryIcon):
    def found(self, *models, change=lambda states: None):
        save(*models)
        textures = self.textures()
        change(textures.states)
        dmi.write(path_3d(self.path), textures)
        return [(level, name) for (level, _), names in check.check(path_3d(self.path)).items() for name in names]

    def model(self):
        return Model(self.icon, "on").box((6, 26), (6, 26), (0, 20), **COLORS)

    def test_good_models_pass(self):
        self.assertEqual(self.found(self.model().box((6, 26), (6, 26), (20, 25), **COLORS).rest((6, 26), 25)), [])

    def test_names(self):
        def change(states):
            states[0].name, states[1].name, states[2].name = "on fornt", "On back", "on right1"
        self.assertEqual(self.found(self.model(), change=change), [
            (check.MISTAKE, "'on fornt': 'on front'?"), (check.MISTAKE, "'On back': 'on'?"), (check.MISTAKE, "'on right'")])

    def test_boxes_inside_each_other(self):
        self.assertEqual(self.found(self.model().box((10, 20), (10, 20), (15, 25), **COLORS)), [(check.LOOK, "'on' (boxes 1 and 2)")])

    def test_boxes_that_take_turns(self):
        def moving(shown):
            faces = {}
            for name, size in ("front", (20, 20)), ("top", (20, 20)):
                empty = blank(*size)
                empty.putpixel((0, 0), (0, 0, 0, 1))
                empty.putpixel((19, 19), (0, 0, 0, 1))
                faces[name] = [blank(*size, COLORS[name]) if frame == shown else empty for frame in range(2)]
            return faces
        model = Model(self.icon, "on").box((6, 26), (6, 26), (0, 20), **moving(0)).box((8, 28), (6, 26), (0, 20), **moving(1))
        self.assertEqual(self.found(model), [])

    def test_top_narrower_than_the_front(self):
        def change(states):
            states[-1].images[0].paste((0, 0, 0, 0), (0, 0, 12, 32))
        (first, *_) = self.found(self.model(), change=change)
        self.assertEqual(first, (check.LOOK, "'on front' (columns 6-25, the top has 12-25)"))

    def test_side_outside_the_box(self):
        def change(states):
            states[2].images[0] = face(0, 12, 20, 32).images[0]
        self.assertEqual(self.found(self.model(), change=change), [(check.MISTAKE, "'on left' (columns 0-19, the box has 6-25)")])

    def test_animation_that_starts_empty(self):
        def change(states):
            states[0].images, states[0].frames = [blank(32, 32), *states[0].images], 2
        self.assertEqual(self.found(self.model(), change=change), [(check.MISTAKE, "'on front'")])

    def test_missing_2d_icon(self):
        save(self.model())
        os.remove(self.path)
        ((level, _),) = check.check(path_3d(self.path))
        self.assertEqual(level, check.MISTAKE)


class ExampleTests(unittest.TestCase):
    def test_examples_run(self):
        with tempfile.TemporaryDirectory() as folder:
            for example in (Path(__file__).parent / "examples").glob("*.py"):
                out = os.path.join(folder, example.stem + ".png")
                with mock.patch.object(sys, "argv", [str(example), "--out", out]), contextlib.redirect_stdout(io.StringIO()):
                    runpy.run_path(str(example), run_name="__main__")
                self.assertTrue(os.path.exists(out))


if __name__ == "__main__":
    unittest.main()
