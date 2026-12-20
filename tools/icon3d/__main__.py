"""
Makes, draws and checks 3D textures (.3d.dmi files) for OpenDream's 3D view. icons/3d_textures.md is the guide.

  python tools/icon3d new icons/obj/vending.dmi snack      make a first version from the 2D sprite
  python tools/icon3d preview icons/obj/vending.dmi snack  see it from four sides, without the game
  python tools/icon3d check icons/obj/vending.3d.dmi       find mistakes
"""

import argparse
import sys

try:
    import PIL  # noqa: F401
except ImportError:
    sys.exit("This needs Pillow, which reads and writes images. Install it with: python -m pip install Pillow")

import check
import preview
import starter
from dmi import DmiError
from model import Icon, boxes_of, path_3d


def list_states(icon):
    has = boxes_of(icon.textures().states, icon.width, icon.height)
    print(f"Give one or more of the icon states in {icon.path} (* has 3D textures already):")
    for name in icon.states:
        print(f"  {'*' if name in has else ' '} {name}")


def run_new(args):
    icon = Icon(args.dmi)
    if not args.states:
        list_states(icon)
        return True

    made, left = starter.make(icon, args.states, args.replace, depth=args.depth, height=args.height, top=args.top,
                              side=args.side, gap=args.gap)
    if left:
        print(f"Left alone, as they have 3D textures already: {', '.join(left)}. Add --replace to make them again.")
    if made:
        print(f"Made {', '.join(made)} in {path_3d(icon.path)}")
        names = " ".join('"' + name + '"' if " " in name else name for name in made)
        print(f"To see it: python tools/icon3d preview {args.dmi} {names}")
    return not left


def run_preview(args):
    picture = preview.preview(Icon(args.dmi), args.states, args.overlay, frame=args.frame - 1, wall=args.wall, scale=args.scale)
    preview.present(picture, args.out)
    return True


def run_check(args):
    return not check.report(args.files or check.find_all(), args.all or bool(args.files))


def main():
    parser = argparse.ArgumentParser(prog="python tools/icon3d", description=__doc__,
                                     formatter_class=argparse.RawDescriptionHelpFormatter)
    commands = parser.add_subparsers(required=True, metavar="command")

    number = {"type": int, "metavar": "N"}

    new = commands.add_parser(
        "new", help="make a first version from a 2D sprite",
        description="Makes a box out of a 2D sprite, in the .3d.dmi beside its .dmi. Icon states given together get the same size, "
                    "so give a machine's states (on, off, broken) at once. What else is in the .3d.dmi stays as it is.")
    new.add_argument("dmi", help="the 2D icon, such as icons/obj/vending.dmi")
    new.add_argument("states", nargs="*", metavar="state", help="its icon states. Leave them out for a list")
    new.add_argument("--depth", **number, help="how deep the box is, front to back, in pixels. Half a tile if left out")
    new.add_argument("--height", **number, help="how high the front is, in pixels from the floor. What the sprite has above that "
                                                "shows the top")
    new.add_argument("--top", **number, help="how many rows at the top of the sprite show the object's top. 2 if left out")
    new.add_argument("--side", **number, help="how many columns at the right of the sprite show its side. 2 or 0 if left out, "
                                              "whichever looks right")
    new.add_argument("--gap", **number, default=2, help="how far it stands from the back of its tile, in pixels. 2 if left out")
    new.add_argument("--replace", action="store_true",
                     help="throw away the 3D textures these icon states have, and make them again")
    new.set_defaults(run=run_new)

    show = commands.add_parser(
        "preview", help="draw models from four sides, without the game",
        description="Draws the 2D sprite, and the model from the front, right, back and left, as the game would.")
    show.add_argument("dmi", help="the 2D icon, such as icons/obj/vending.dmi")
    show.add_argument("states", nargs="*", metavar="state", help="icon states to draw. All that have 3D textures if left out")
    show.add_argument("--out", metavar="FILE.png", help="save the picture here instead of opening it")
    show.add_argument("--frame", **number, default=1, help="which frame of animations to draw. 1 is the first")
    show.add_argument("--overlay", action="append", default=[], metavar="STATE",
                      help="an icon state to put on top, such as a panel. \"other.dmi>state\" takes it from another icon. Lights are "
                           "drawn as plain pictures")
    show.add_argument("--wall", action="store_true", help="stand a wall behind it")
    show.add_argument("--scale", **number, default=5, help="how big to draw each pixel. 5 if left out")
    show.set_defaults(run=run_preview)

    checks = commands.add_parser(
        "check", help="find mistakes", description="Finds mistakes in .3d.dmi files, and says how to fix them.")
    checks.add_argument("files", nargs="*", metavar="file.3d.dmi", help="files to check. All in the game if left out")
    checks.add_argument("--all", action="store_true", help="also show what's only worth a look when checking every file")
    checks.set_defaults(run=run_check)

    args = parser.parse_args()
    try:
        sys.exit(0 if args.run(args) else 1)
    except DmiError as error:
        sys.exit(str(error))


if __name__ == "__main__":
    main()
