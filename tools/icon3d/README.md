# 3D texture tools

These make `.3d.dmi` files for OpenDream's 3D view. **[icons/3d_textures.md](../../icons/3d_textures.md) is the guide**: how to make your
first one, the commands, and every rule of the format. This page is about scripts that build models, and about the tools themselves.

They need Python 3 and Pillow (`python -m pip install Pillow`).

## Models from a script

A script is handy for a model of many boxes, or for many machines that look alike. Start from the example closest to what you're making:

| Example | Shows |
| --- | --- |
| [examples/locker.py](examples/locker.py) | One box, with faces cut out of the 2D sprite |
| [examples/console.py](examples/console.py) | Two boxes, an animated screen, and one function for many consoles |
| [examples/bed.py](examples/bed.py) | Four boxes, and a place for people to lie |

```
python tools/icon3d/examples/locker.py              draws it and opens the picture
python tools/icon3d/examples/locker.py --save       puts it in the game's .3d.dmi
```

The examples are simpler than the 3D textures the game has for these objects, so don't commit what `--save` does with them.

A model is made of boxes, and each box has a place and faces:

```python
model = Model(Icon("icons/obj/closet.dmi"), "closed")
model.box(x=(9, 22), y=(18, 32), z=(0, 27), front=picture, side=(80, 80, 80), top=(146, 146, 146))
```

- Everything is in pixels, 32 to a tile. `x` runs from left to right, `y` from the front of the tile to the back, `z` from the floor up.
- `Icon(path, tall=40)` gives a model room to be as high as a wall. Without it, it's as high as the 2D icon at most.
- A face is a color, an image exactly as big as that side of the box, or a list of images for an animation.
- `model.py` has the rest: what `box()` takes, `rest()`, `fixed()` and `door()`, and helpers to paint with, such as `framed()` and `stretch()`.

## Files

| File | Does |
| --- | --- |
| `__main__.py` | The commands |
| `dmi.py` | Reads and writes `.dmi` files |
| `model.py` | The format's rules, as the game's client has them, and what scripts use |
| `starter.py` | `new`: makes a box from a 2D sprite |
| `preview.py` | `preview`: draws models as the client does |
| `check.py` | `check`: finds mistakes |
| `guide/` | The guide's pictures |

The format is set by OpenDream's client, in `OpenDreamClient/Resources/ResourceTypes/Icon3DResource.cs`, and drawn by `QueueModelPart` in
`OpenDreamClient/Rendering/DreamViewOverlay.View3D.cs`. If those change, `model.py` and `preview.py` have to follow.

Run the tests after changing anything here: `python tools/icon3d/test_icon3d.py`
