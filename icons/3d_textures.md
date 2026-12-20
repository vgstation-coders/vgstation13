# 3D textures for OpenDream's 3D view

OpenDream's client can draw the map through a tilted 3D camera (`.view3d`, or the `opendream.view3d` cvar).
Walls, doors and windows become boxes on their own, but most machines are 2D sprites standing up like
cards. A machine looks solid once its icon has **3D textures**: a box built from a front, sides and a top.

3D textures go in a second DMI beside the icon, named with `.3d.dmi` in place of `.dmi`:

```
icons/obj/vending.dmi       the 2D icon the code uses
icons/obj/vending.3d.dmi    its 3D textures
```

No code references a `.3d.dmi`, so BYOND never compiles it into the game and never sends it to players. Keep it that way:
don't use one in DM code or on a map. OpenDream's server looks for it beside each icon a client draws in 3D, and sends it if it's there.

They're optional: an icon or icon state without 3D textures is drawn from its 2D sprite. If you redraw a 2D sprite that has them,
the 3D view shows the old look until they're redrawn or removed. If you rename an icon or icon state, rename its 3D textures too,
or it goes back to its 2D sprite.

## States

Each state is an icon state of the 2D icon, a space, and a face:

| State | Face |
| --- | --- |
| `snack front` | the front, seen from straight in front |
| `snack back` | the back, seen from straight behind |
| `snack left`, `snack right` | each side, seen from straight beside it, the front on your left for the right side |
| `snack side` | both sides, for a machine whose left side is its right side mirrored |
| `snack top` | the top, seen from above, the front at the bottom of the image |

An atom whose icon state has any faces is drawn as a box. Other icon states of the same icon stay 2D, so give
each state the machine can be in (`snack`, `snack-off`, `snack-broken`) its faces.

Each face is drawn at one pixel per pixel of the map's icons (32 to a tile), and lined up with the tile:

- The **top's** opaque pixels are the box's footprint. The bottom row of the image is the tile's south edge.
- The **front's** opaque pixels are how high the box starts and ends. The bottom row of the image is the floor.
- Without a top, the front's opaque columns are the box's width and a side's are its depth.

The box turns to face the atom's `dir`; the textures are drawn as if it faced south. If the 2D icon state only has one
direction, the box faces away from the wall or window behind it, and keeps facing that way when it's moved. Faces can be
animated, like any icon state.

## More than one box

A number after the face is another box of the same object: `security front`, `security side`, `security top` are the
desk of a console, `security front2`, `security side2`, `security top2` its monitor, and so on. Each box is measured from its own faces,
so `front2` is drawn as high up as the monitor stands. Boxes may touch but shouldn't overlap. Give each box a front and a top.

## Joined parts

An icon state with one direction doesn't say which way it faces, so the model is turned away from the wall it's against. `shield fixed`
isn't a face: any icon of that name keeps `shield` from being turned, for parts that join the ones next to them.

## Beds

`bed rest` isn't a face. It makes the model something to lie on: seen from in front, its lowest opaque row is how high up people
lie, and its opaque columns are from where to where along it. With more than one row it's a set of
shelves: what's in its `vis_contents` and has a model too stands on the one at its `pixel_y`, with the icon's height split evenly between
them. Crate shelves are made like this.

Whoever lies down on the tile is drawn on top of it, turned with it, with their head on the right and centered from front to back.
Boxes within the middle half of the tile and those columns are under them, such as a pillow. Boxes outside that can be in front of
them: a headboard, a monitor on an arm. Other models on the tile, such as a bedsheet, are lifted onto the bed, turned with it and
drawn over them, so a bedsheet's box starts at the floor.

## What's missing is filled in

- No back: the side, stretched as wide as the back, else a column of the front, carried across.
- No left or right: `side` (mirrored for the left), else the front's edge, carried across.
- No top: the front's top row, carried back.
- No front: the 2D sprite, as it faces south.

Overlays on the machine (screens, panels) are painted on its front where they'd be drawn in 2D. With several boxes, each
front gets the part of the overlay that lands on it. An overlay whose own icon state has faces in its own icon's `.3d.dmi` goes
on those faces instead: `front2` of the overlay on the second box of the machine, and so on. A number the machine has no box
for makes a box of its own. Only an overlay's opaque pixels show, so most of a face can be left empty.

The glow of screens and lights is an overlay too: icon states of `icons/lighting/moody_lights.dmi` that light up what's under
them. Their faces go in `icons/lighting/moody_lights.3d.dmi`.

## Worth knowing

- A box is measured from the first frame of its faces. An animation that starts empty needs nearly transparent pixels in its corners.
- A top narrower than the front makes the whole box narrower: the top's opaque pixels are the footprint.
- An overlay's faces ignore its `pixel_x`, `pixel_y` and `transform`.
- An object on a wall's tile isn't drawn as a model, as the wall would hide it.
- An icon state drawn in one direction faces away from the wall behind it, else from a window, and not into the next machine if
  there's another way. It keeps facing that way once it's been moved.
- Curtains (anything with "curtain" in its name) run along the row they're in instead, else between the walls beside them.
- `flick()` plays on the model if the flicked icon state has faces too.
- People lying down are drawn flat on the floor, so what they can lie on needs a `rest` state, or the model hides them (see Beds).
- Pipes and cables don't need textures: the client gives their 2D sprites depth where no floor covers them.

Edit them like any other icon. In a running game, `.view3d reload` loads changed `.3d.dmi` files again.
