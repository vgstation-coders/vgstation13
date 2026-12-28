"""One box: a locker. The front and the side are cut out of its 2D sprite, and the back and the top are drawn here."""

import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from model import Icon, Model, framed, stretch  # noqa: E402
from preview import show  # noqa: E402

icon = Icon("icons/obj/closet.dmi")
sprite = icon.image("closed")

OUTLINE = (50, 50, 50)
STEEL = (104, 104, 104)
LID = (146, 146, 146)

# The box is 13 wide, 14 deep and 27 high, and stands against the back of its tile
x, y, z = (9, 22), (18, 32), (0, 27)

# crop() takes left, top, right and bottom, counted from the sprite's top left. The side is one column of the sprite, carried
# back as far as the box is deep.
front = sprite.crop((9, 3, 22, 30))
side = stretch(sprite.crop((22, 3, 23, 30)), 14, 27)

locker = Model(icon, "closed")
locker.box(x, y, z, front=front, side=side, back=framed(13, 27, STEEL, OUTLINE), top=framed(13, 14, LID, OUTLINE))

show(locker)
