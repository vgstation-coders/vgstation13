"""Four boxes, and rest(), which says how high up people lie on it."""

import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from model import Icon, Model, blank, framed, shade  # noqa: E402
from preview import show  # noqa: E402

icon = Icon("icons/obj/stools-chairs-beds.dmi")
sprite = icon.image("bed")

METAL = (153, 153, 153)
SHEET = (240, 240, 240)
LEG = (101, 101, 101)

bed = Model(icon, "bed")

# The mattress is centered from front to back, as that's where people lie. Its pattern is a piece of the sprite, repeated.
top = blank(28, 18, SHEET)
for left in range(0, 28, 4):
    for row in range(1, 17, 4):
        top.paste(sprite.crop((5, 15, 9, 19)), (left, row))
edge = blank(28, 10, METAL)
edge.paste(SHEET, (0, 0, 28, 4))
bed.box((2, 30), (7, 25), (3, 13), front=edge, back=edge, side=METAL, top=top)

# The pillow lies on it, on the right: that's where heads go
bed.box((23, 29), (9, 23), (13, 15), front=SHEET, side=shade(SHEET, 0.9), top=framed(6, 14, (255, 255, 255), shade(SHEET, 0.9)))

# The boards at both ends, the right one higher
for x, height in ((0, 2), 16), ((30, 32), 20):
    bed.box(x, (5, 27), (0, height), front=LEG, side=framed(22, height, METAL, LEG), top=shade(METAL, 1.1))

bed.rest((2, 30), 13)

show(bed)
