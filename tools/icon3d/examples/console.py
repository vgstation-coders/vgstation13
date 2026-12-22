"""Two boxes: a computer's desk, and its monitor standing on it. The screen is animated if the sprite is."""

import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from model import Icon, Model, filled, framed, stretch  # noqa: E402
from preview import show  # noqa: E402

OUTLINE = (28, 28, 28)
CASE = (70, 70, 70)
DARK = (44, 44, 44)


def console(icon, state):
    frames = icon.frames(state)
    delays = icon[state].delays
    model = Model(icon, state)

    # The desk is 28 wide, 20 deep and 13 high. The sprite's keyboard goes on its top, in front of the monitor.
    top = framed(28, 20, CASE, OUTLINE)
    top.paste(stretch(filled(frames[0].crop((4, 17, 28, 19))), 24, 4), (2, 14))
    model.box((2, 30), (6, 26), (0, 13), front=filled(frames[0].crop((2, 19, 30, 32))),
              side=framed(20, 13, DARK, OUTLINE), back=framed(28, 13, DARK, OUTLINE), top=top)

    # The monitor stands on it, from 13 to 28 high. Every frame of the sprite makes a frame of its front.
    model.box((2, 30), (14, 22), (13, 28), front=[filled(frame.crop((2, 2, 30, 17))) for frame in frames], delays=delays,
              side=framed(8, 15, CASE, OUTLINE), back=framed(28, 15, CASE, OUTLINE), top=framed(28, 8, CASE, OUTLINE))
    return model


computers = Icon("icons/obj/computer.dmi")
show(console(computers, "atmos"), console(computers, "crew"))
