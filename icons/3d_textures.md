# 3D textures for OpenDream's 3D view

OpenDream's client can draw the map through a tilted 3D camera. Walls, airlocks and windows become boxes on their own, but most
machines are 2D sprites standing up like cards. A machine looks solid once its icon has **3D textures**: a box built from a front,
sides and a top.

3D textures go in a second DMI beside the icon, a **3D DMI**, named with `.3d.dmi` in place of `.dmi`:

```
icons/obj/vending.dmi       the 2D icon the code uses
icons/obj/vending.3d.dmi    its 3D textures
```

They're optional: an icon or icon state without 3D textures is drawn from its 2D sprite. You don't need to change any code.

- [Your first 3D DMI](#your-first-3d-dmi): start here. It takes about 10 minutes.
- [Ways to make them](#ways-to-make-them)
- [See it in the game](#see-it-in-the-game)
- [Common mistakes](#common-mistakes)
- [Reference](#reference): every rule of the format

# Your first 3D DMI

You'll turn the SmartFridge into a box, and paint a vent on its side. You need a copy of this repository, and a program that edits
`.dmi` files, such as Dream Maker (it comes with BYOND).

### 1. Get ready (once)

1. Install Python from [python.org](https://www.python.org/downloads/). On the installer's first page, tick **Add python.exe to PATH**.
2. Open the repository's main folder, the one with `vgstation13.dme` in it. In Windows, click the address bar of that folder's window,
   type `cmd` and press Enter. A black window opens: the **command window**. Type the commands below there, one at a time, and press Enter
   after each.
3. Install Pillow, which lets Python read and write images:

```
python -m pip install Pillow
```

### 2. Make a first version

```
python tools/icon3d new icons/obj/vending.dmi smartfridge smartfridge-off smartfridge-broken
```

This cuts a front, a side and a top out of the 2D sprites, and puts them in `icons/obj/vending.3d.dmi`. The three names at the end are
**icon states**: the pictures inside a `.dmi`. A machine has one for each way it can look (on, off, broken), and each needs its own
3D textures. Leave the names out to see a list of them all.

### 3. Look at it

```
python tools/icon3d preview icons/obj/vending.dmi smartfridge
```

A picture opens. It has the 2D sprite, and the model from its front, right, back and left, as the game would draw it:

![The first version of the SmartFridge from four sides](../tools/icon3d/guide/first.png)

Is the box too thin or too deep? Make it again with another depth, in pixels. A tile is 32 pixels. `--replace` throws the old try away:

```
python tools/icon3d new icons/obj/vending.dmi smartfridge smartfridge-off smartfridge-broken --depth 20 --replace
```

### 4. Paint on it

Open `icons/obj/vending.3d.dmi` in your DMI editor. Near the end are `smartfridge front`, `smartfridge side` and `smartfridge top`.
Each is one side of the box:

![The front, side and top textures, and where each goes on the model](../tools/icon3d/guide/faces.png)

The side is at the right of its image because the fridge stands at the back of its tile. Paint on what's there, but don't move it.

Paint four short dark lines on `smartfridge side`, save, and look again with the command from step 3:

![The SmartFridge with a vent on its sides and back](../tools/icon3d/guide/painted.png)

The vent is on both sides and on the back, as there's no `smartfridge back` yet. To give it one, add an icon state named
`smartfridge back` and paint it as it's seen from behind.

### 5. Check it

```
python tools/icon3d check icons/obj/vending.3d.dmi
```

It says what's wrong, if anything, and how to fix it. When it says `no mistakes`, you're done. Put the `.3d.dmi` in your pull request like
any other icon. If you were only practicing, discard your change to `icons/obj/vending.3d.dmi`.

## When the first version looks wrong

The tool guesses which parts of the sprite show the top and the side. Tell it if it guessed wrong:

![Which parts of a sprite --top, --side and --height are about](../tools/icon3d/guide/sprite.png)

| Add | To say |
| --- | --- |
| `--top 5` | The 5 highest rows of the sprite show the object's top |
| `--side 0` | No part of the sprite shows its side. `--side 3`: the 3 columns on the right do |
| `--height 20` | The front is 20 pixels high. What the sprite has above that shows the top |
| `--depth 12` | The box is 12 pixels deep, from front to back. Half a tile if you don't say |
| `--gap 0` | It stands at the very back of its tile. 2 pixels from it if you don't say |
| `--replace` | Make these icon states again, though they have 3D textures already. What you painted on them is lost |

If the sprite has pictures for four directions, its sides and back are taken from those.

Some things aren't box-shaped, such as chairs and plants. One box can't look right for those: build them from
[more than one box](#more-than-one-box).

# Ways to make them

- **The tool, then a DMI editor**, as above. This is best for one machine.
- **[Flatpack](../tools/icon3d/editor/README.md)**, an editor for 3D DMIs that runs in your browser, with nothing to install. This is best
  for moving boxes and painting while you look at the model.
- **Only a DMI editor.** Add the icon states yourself, named and placed as the [reference](#reference) says.
- **A script**, for models of many boxes, or many machines that look alike. [tools/icon3d/README.md](../tools/icon3d/README.md) shows how,
  with three examples.

# See it in the game

The 3D view is in [vgstation-coders/OpenDream](https://github.com/vgstation-coders/OpenDream), not in BYOND. You can test on any server of
it that runs from your copy of the repository. OpenDream's README says how to run one. In the game:

| | |
| --- | --- |
| `\` | turns the 3D view on and off |
| `[` and `]` | turn the camera, so you can see every side |
| `.view3d reload` | loads changed `.3d.dmi` files again. Type it in the bar at the bottom of the window. No need to restart |

`.view3d` also turns the view on and off, and so does the `opendream.view3d` setting in OpenDream's console.

Look at the machine turned off and broken too, with its panel open, and against walls on different sides.

# Common mistakes

`python tools/icon3d check` finds those with a "yes".

| What you see | Why, and what to do | Found by `check` |
| --- | --- | --- |
| It's still a flat sprite | The name has to be the icon state, a space, and the face, such as `snack front`. Capitals in the icon state count. Type `.view3d reload` after changing a file. | yes |
| It goes flat when it breaks or turns off | That icon state has no faces. Give every state the machine can be in its own. | |
| It shows an old look | The 2D sprite was redrawn, and its 3D textures weren't. Redraw or remove them. | |
| A side is cut off or has a gap | The face isn't in the same columns as the box. The top sets where the box is: see [where each face goes](#where-each-face-goes). | yes |
| The front's edges are cut off | The top is narrower than the front, and it sets how wide the box is. Make them as wide as each other. | yes |
| The box fills the whole tile | An animation starts with an empty frame, and the box is measured from its first. Put a nearly see-through pixel in two opposite corners. | yes |
| It floats, or sinks into the floor | The front's bottom row has to be the image's bottom row. | |
| One part shows through another | Two boxes are partly inside each other. Make them only touch. | yes |
| The left side is back to front | `left` is seen from the left, so the front is on its right. | |
| People on a bed can't be seen | It has no `rest`: see [beds](#beds). | |
| It faces the wrong way | See [which way it faces](#which-way-it-faces). | |

# Reference

No code references a `.3d.dmi`, so BYOND never compiles it into the game and never sends it to players. Keep it that way: don't use
one in DM code or on a map. OpenDream's server looks for it beside each icon a client draws in 3D, and sends it if it's there.

If you redraw a 2D sprite that has 3D textures, the 3D view shows the old look until they're redrawn or removed. If you rename an icon
or icon state, rename its 3D textures too, or it goes back to its 2D sprite.

## States

Each state is an icon state of the 2D icon, a space, and a face:

| State | Face |
| --- | --- |
| `snack front` | the front, seen from straight in front |
| `snack back` | the back, seen from straight behind |
| `snack left`, `snack right` | each side, seen from straight beside it. The front is on your left for the right side, and on your right for the left side |
| `snack side` | both sides, for a machine whose left side is its right side mirrored |
| `snack top` | the top, seen from above, the front at the bottom of the image |

An atom (anything on the map) whose icon state has any faces is drawn as a box. Other icon states of the same icon stay 2D, so give
each state the machine can be in (`snack`, `snack-off`, `snack-broken`) its faces.

Faces can be animated, like any icon state. They have one direction: the game turns the box.

## Where each face goes

Each face is drawn at one pixel per pixel of the map's icons (32 to a tile), and lined up with the tile. The images are as big as the
2D icon's, or higher for something taller than its icon: walls are 40 pixels high, so blast doors and shutters have images of 32x40.

- The **top's** opaque pixels are the box's footprint: where it stands on the tile. The bottom row of the image is the tile's south edge.
- The **front's** opaque pixels are how high the box starts and ends. The bottom row of the image is the floor.
- Without a top, the front's opaque columns are the box's width and a side's are its depth.

Opaque here means any pixel that isn't fully see-through. The other faces go in the same rows and columns as the box:

- A **side** or **right** is as far from the left of its image as the box is from the front of the tile.
- A **left** or **back** is the mirror image of that, as it's seen from the other way round.

A box is measured from the first frame of its faces. An animation that starts empty needs nearly transparent pixels in its corners.
A top narrower than the front makes the whole box narrower: the top's opaque pixels are the footprint.

## What's missing is filled in

- No back: the side, stretched as wide as the back, else a column of the front, carried across.
- No left or right: `side` (mirrored for the left), else the front's edge, carried across.
- No top: the front's top row, carried back.
- No front: the 2D sprite, as it faces south.

## More than one box

A number after the face is another box of the same object: `security front`, `security side`, `security top` are the
desk of a console, `security front2`, `security side2`, `security top2` its monitor, and so on. Each box is measured from its own faces,
so `front2` is drawn as high up as the monitor stands. Boxes may touch but shouldn't overlap. Give each box a front and a top.

## Overlays

Overlays on the machine (screens, panels) are painted on its front where they'd be drawn in 2D. With several boxes, each
front gets the part of the overlay that lands on it. An overlay whose own icon state has faces in its own icon's `.3d.dmi` goes
on those faces instead: `front2` of the overlay on the second box of the machine, and so on. A number the machine has no box
for makes a box of its own. Only an overlay's opaque pixels show, so most of a face can be left empty.

An overlay's faces ignore its `pixel_x`, `pixel_y` and `transform`.

The glow of screens and lights is an overlay too: icon states of `icons/lighting/moody_lights.dmi` that light up what's under
them. Their faces go in `icons/lighting/moody_lights.3d.dmi`.

## Which way it faces

The box turns to face the atom's `dir`; the textures are drawn as if it faced south.

If the 2D icon state only has one direction, it doesn't say which way it faces. The box then faces away from the wall behind it, else
from a window, and not into the next machine if there's another way. It keeps facing that way once it's been moved.

`shield fixed` isn't a face: any icon of that name keeps `shield` from being turned, for parts that join the ones next to them.

`blast door` isn't a face either: any icon of that name makes `blast` a [door](#doors).

Curtains (anything with "curtain" in its name) run along the row they're in instead, else between the walls beside them.

## Beds

`bed rest` isn't a face. It makes the model something to lie on: seen from in front, its lowest opaque row is how high up people
lie, and its opaque columns are from where to where along it. With more than one row it's a set of
shelves: what's in its `vis_contents` and has a model too stands on the one at its `pixel_y`, with the icon's height split evenly between
them. Crate shelves are made like this.

Whoever lies down on the tile is drawn on top of it, turned with it, with their head on the right and centered from front to back.
Boxes within the middle half of the tile and those columns are under them, such as a pillow. Boxes outside that can be in front of
them: a headboard, a monitor on an arm. Other models on the tile, such as a bedsheet, are lifted onto the bed, turned with it and
drawn over them, so a bedsheet's box starts at the floor.

People lying down are drawn flat on the floor, so what they can lie on needs a `rest` state, or the model hides them.

## Doors

Airlocks are boxes without any 3D textures. A door that has them needs a `door` state too: with `pdoor1 door`, `pdoor1` stands across the
way through, between the walls, windows and other doors beside it, whatever its `dir`. Give it to every state of the door: closed,
open, and the ones it flicks as it moves.

- A closed door hides what's on its tile, such as a window or a table, and the light stops at it like at a wall. Have it fill the tile.
- One on a layer that's under everything else is open. It doesn't hide who's in it, so leave the way through empty.
- The glow of a door that's moving, an effect that only flicks a state, goes on the faces of that state if it has a `door` state.

`icons/obj/doors/rapid_pdoor.3d.dmi` has the blast doors, pod doors and shutters.

## Worth knowing

- An object on a wall's tile isn't drawn as a model, as the wall would hide it.
- `flick()` plays on the model if the flicked icon state has faces too.
- Pipes and cables don't need textures: the client gives their 2D sprites depth where no floor covers them.

## The tool's commands

Run them from the repository's main folder. `--help` after any of them lists everything it can do.

| Command | What it does |
| --- | --- |
| `python tools/icon3d new <file.dmi> <icon states>` | Makes a first version. Icon states given together get a box of the same size. Other icon states in the `.3d.dmi` stay exactly as they are |
| `python tools/icon3d preview <file.dmi> <icon states>` | Draws models from four sides. `--wall` stands a wall behind, `--frame 3` draws the third frame of animations, `--overlay snack-panel` adds an overlay, `--out picture.png` saves the picture |
| `python tools/icon3d check <file.3d.dmi>` | Finds mistakes, and things worth a look that may be fine. Without a file it checks every one in the game and shows only mistakes |
