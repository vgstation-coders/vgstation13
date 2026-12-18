import {
  type CSSProperties,
  type MouseEvent as ReactMouseEvent,
  type ReactNode,
  useEffect,
  useRef,
  useState,
} from 'react';
import {
  Box,
  Button,
  Dropdown,
  Flex,
  Section,
  Stack,
} from 'tgui-core/components';
import { classes } from 'tgui-core/react';

// Star map for overmap-tracked shuttles. Data comes from
// overmap_chart_payload() in code/modules/overmap/console.dm.
// Sprites come from the "overmap" spritesheet (code/modules/overmap/assets.dm).
//
// Click picks a destination; clicking it again clears it.
// Shift-click adds a waypoint; clicking a waypoint removes it.
// Drag pans, the wheel zooms. A readOnly map (the wall star map) only pans and zooms.
// While a `pick` is given (a rendezvous point for docking), a click picks a point for it instead.
// A chart that's flown wraps: courses and ranges that run off one edge come back on at the other.

type OvermapKind =
  | 'site'
  | 'station'
  | 'planet'
  | 'encounter'
  | 'ship'
  | 'deep_space';

type OvermapPort = {
  ref: string;
  name: string;
  in_use: number;
};

type Point = { x: number; y: number };

/** What a course burns, by kind of fuel, for ships that fly on engines */
export type FuelEstimate = {
  kind: 'gas' | 'ion';
  need: string;
  have: string;
  short: number;
};

const FUEL_NAMES = { gas: 'Gas', ion: 'Charge' };

export type OvermapObject = {
  id: string;
  name: string;
  kind: OvermapKind;
  subkind: string | null;
  sprite: string | null;
  x: number;
  y: number;
  self: number;
  traveling?: number;
  /** The rest of a travelling ship's course: waypoints left, then its target */
  route?: Point[];
  /** Instead of route when the course leads somewhere hidden: a point just ahead, for the sprite's heading */
  facing?: Point;
  /** Ships flown by hand: the bearing they point along, degrees clockwise from the top of the chart */
  heading?: number;
  hand_flown?: number;
  ports?: OvermapPort[];
  plottable?: number;
  orbitable?: number;
  in_range?: number;
  eta_s?: number | null;
  fuel?: FuelEstimate[] | null;
};

export type OvermapData = {
  width: number;
  height: number;
  /** The ship the map follows; null on a wall star map with none */
  self_id: string | null;
  self_name: string | null;
  /** Where a wall star map with no ship to follow is: the station, or a site */
  here_id: string | null;
  here_name: string | null;
  anchor_id: string | null;
  orbiting_id: string | null;
  offmap: number;
  objects: OvermapObject[];
  travel: {
    active: number;
    dest_name: string | null;
    dest_id: string | null;
    eta_s: number | null;
    holding: number;
    /** Our course: the rest of the trip, or the one we take after the countdown */
    route: Point[];
    /** Where we head once the countdown ends */
    departing_to: string | null;
  };
  can_reroute: number;
  can_stop: number;
  /** The chart's edges wrap, and distances on it take the short way round */
  wraps?: number;
  /** Our ship is flown by hand: the Helm brakes it instead of the Drop out button */
  hand_flown?: number;
  range: number;
  mothership_id: string | null;
  selected: string | null;
  point: {
    x: number;
    y: number;
    eta_s: number | null;
    in_range: number;
    fuel?: FuelEstimate[] | null;
  } | null;
  waypoints: (Point & { in_range: number })[];
  max_waypoints: number;
  /** A rendezvous point for docking: proposed, or agreed */
  rendezvous?: {
    x: number;
    y: number;
    with: string;
    agreed: number;
    /** Ships within this many units of each other can dock */
    range: number;
  } | null;
};

/** Picking a point on the map for something other than a course */
export type MapPick = {
  prompt: string;
  onPick: (x: number, y: number) => void;
  onCancel: () => void;
};

type Act = (action: string, params?: object) => void;

type Rect = { x: number; y: number; w: number; h: number };

type View = { zoom: number; cx: number; cy: number };

/** A waypoint's index, the selected deep space point, or nothing */
type Hit = number | 'point' | null;

const SPRITE_PX = 32;
/** Markers grow with the square root of the zoom, up to this scale */
const MAX_MARKER_SCALE = 3;
const BG_PX = 480;
/** The starfield stops growing past this scale, so it stays crisp when zoomed in */
const BG_MAX_SCALE = 2;
const LABEL_FONT = '11px Verdana, Geneva, sans-serif';
const LABEL_H = 13;

const MAX_ZOOM = 10;
const ZOOM_STEP = 1.25;
/** Share of the viewport the whole chart fills when zoomed out */
const FIT_MARGIN = 0.94;
/** How far (px) the chart edge may be dragged past the viewport edge */
const PAN_SLACK_PX = 48;
/** Mouse travel (px) before a press counts as a drag rather than a click */
const DRAG_PX = 4;
/** How close (px) a click must land to a waypoint or point to hit it */
const HIT_PX = 9;
/** Grid cells are at least this many pixels wide */
const GRID_MIN_PX = 70;

const COLOR_SELF = '#5fe08a';
/** Length of the heading line drawn from a ship flown by hand */
const HEADING_PX = 36;
const COLOR_SHIP = '#e0a46a';
const COLOR_RANGE = '#4f8fe6';
const COLOR_LABEL = '#c8d2dc';
const COLOR_HALO = '#080b12';
const COLOR_PLAN = '#ffffff';
const COLOR_BAD = '#e05050';
const COLOR_RENDEZVOUS = '#e8b30c';

const SELF_OUTLINE = [
  `drop-shadow(1px 0 0 ${COLOR_SELF})`,
  `drop-shadow(-1px 0 0 ${COLOR_SELF})`,
  `drop-shadow(0 1px 0 ${COLOR_SELF})`,
  `drop-shadow(0 -1px 0 ${COLOR_SELF})`,
].join(' ');

const clamp = (v: number, lo: number, hi: number) =>
  Math.min(Math.max(v, lo), hi);

export const formatEta = (seconds: number | null | undefined) => {
  if (seconds === null || seconds === undefined) {
    return '-';
  }
  if (seconds <= 0) {
    return 'Here';
  }
  const m = Math.floor(seconds / 60);
  const s = Math.floor(seconds % 60);
  return `${m}:${s < 10 ? '0' : ''}${s}`;
};

// Ship sprites come in eight headings, counter-clockwise from east
const HEADINGS = ['e', 'ne', 'n', 'nw', 'w', 'sw', 's', 'se'];

const heading = (o: OvermapObject) => {
  if (o.heading !== undefined && o.heading !== null) {
    const step = Math.round((90 - o.heading) / 45);
    return HEADINGS[((step % 8) + 8) % 8];
  }
  const ahead = o.route ?? (o.facing ? [o.facing] : undefined);
  const next = o.traveling
    ? ahead?.find(
        (p) => Math.abs(p.x - o.x) >= 0.05 || Math.abs(p.y - o.y) >= 0.05,
      )
    : undefined;
  if (!next) {
    return 'n';
  }
  const step = Math.round(
    Math.atan2(next.y - o.y, next.x - o.x) / (Math.PI / 4),
  );
  return HEADINGS[((step % 8) + 8) % 8];
};

const spriteName = (o: OvermapObject) =>
  o.kind === 'ship'
    ? `${o.sprite || 'ship_shuttle'}_${heading(o)}`
    : o.sprite || 'site_generic';

/** Size of the box a marker covers when zoomed out, for label placement and the reticle */
const footprint = (o: OvermapObject) => (o.kind === 'ship' ? 20 : 28);

let measurer: CanvasRenderingContext2D | null | undefined;
const textWidth = (text: string) => {
  if (measurer === undefined) {
    measurer = document.createElement('canvas').getContext('2d');
  }
  if (!measurer) {
    return text.length * 6.5;
  }
  measurer.font = LABEL_FONT;
  return measurer.measureText(text).width;
};

const overlap = (a: Rect, b: Rect) =>
  Math.max(0, Math.min(a.x + a.w, b.x + b.w) - Math.max(a.x, b.x)) *
  Math.max(0, Math.min(a.y + a.h, b.y + b.h) - Math.max(a.y, b.y));

const KIND_RANK: Record<string, number> = {
  station: 0,
  site: 1,
  planet: 2,
  encounter: 3,
};
const kindRank = (o: OvermapObject) => KIND_RANK[o.kind] ?? 4;

const polyline = (points: Point[]) =>
  points.map((p) => `${p.x},${p.y}`).join(' ');

/** Tracks an element's inner size */
const useElementSize = () => {
  const ref = useRef<HTMLDivElement>(null);
  const [size, setSize] = useState({ w: 0, h: 0 });
  useEffect(() => {
    const el = ref.current;
    if (!el) {
      return;
    }
    const update = () => setSize({ w: el.clientWidth, h: el.clientHeight });
    update();
    const observer = new ResizeObserver(update);
    observer.observe(el);
    return () => observer.disconnect();
  }, []);
  return [ref, size] as const;
};

/**
 * Where each marker is drawn, in viewport pixels. Ships docked at a point of
 * interest sit in a row above and beside it, own ship nearest, so neither
 * hides the other.
 */
const markerPositions = (
  objects: OvermapObject[],
  drawn: OvermapObject[],
  toScreen: (p: Point) => Point,
  viewWidth: number,
  markerScale: number,
) => {
  const pos: Record<string, Point> = {};
  for (const o of objects) {
    const p = toScreen(o);
    pos[o.id] = { x: Math.round(p.x), y: Math.round(p.y) };
  }
  const hosts = drawn.filter((o) => o.kind !== 'ship');
  const docked: Record<string, OvermapObject[]> = {};
  for (const o of drawn) {
    if (o.kind !== 'ship' || o.traveling) {
      continue;
    }
    const host = hosts.find(
      (h) => Math.abs(h.x - o.x) < 0.5 && Math.abs(h.y - o.y) < 0.5,
    );
    if (host) {
      (docked[host.id] = docked[host.id] || []).push(o);
    }
  }
  for (const hostId of Object.keys(docked)) {
    const host = pos[hostId];
    const side = host.x > viewWidth - 90 * markerScale ? -1 : 1;
    docked[hostId]
      .sort((a, b) => b.self - a.self)
      .forEach((o, i) => {
        pos[o.id] = {
          x: Math.round(host.x + side * (26 + i * 22) * markerScale),
          y: Math.round(host.y - 10 * markerScale),
        };
      });
  }
  return pos;
};

/** Starfield tiles of tile px, anchored to the chart's top left corner */
const starfieldTiles = (
  chartLeft: number,
  chartTop: number,
  tile: number,
  viewWidth: number,
  viewHeight: number,
) => {
  const tiles: Point[] = [];
  if (viewWidth <= 0 || viewHeight <= 0) {
    return tiles;
  }
  const startX = Math.round(chartLeft - Math.ceil(chartLeft / tile) * tile);
  const startY = Math.round(chartTop - Math.ceil(chartTop / tile) * tile);
  for (let tx = startX; tx < viewWidth; tx += tile) {
    for (let ty = startY; ty < viewHeight; ty += tile) {
      tiles.push({ x: tx, y: ty });
    }
  }
  return tiles;
};

/** Grid lines every 1, 2, 5 or 10 units, whichever is the finest that isn't cramped */
const gridStepAt = (ppu: number) =>
  [1, 2, 5, 10].find((s) => s * ppu >= GRID_MIN_PX) ?? 10;

/** Grid lines along one axis between lo and hi, inside the chart's span */
const gridLines = (step: number, lo: number, hi: number, span: number) => {
  const lines: number[] = [];
  for (
    let g = Math.max(step, Math.ceil(lo / step) * step);
    g < Math.min(span, hi);
    g += step
  ) {
    lines.push(g);
  }
  return lines;
};

/** A chart whose edges wrap: its size in chart units, and pixels per unit */
type Wrap = { w: number; h: number; ppu: number };

/** d, the short way along a span whose ends meet, as overmap_short_way() works it out */
const shortWay = (d: number, span: number) => {
  if (span <= 0) {
    return d;
  }
  const m = d - span * Math.floor(d / span);
  return m > span / 2 ? m - span : m;
};

/**
 * Moves each point of a path by whole charts, so every leg takes the short way round a chart that wraps. at: the
 * points in chart units; screen: the same points in pixels, which are what's moved.
 */
const wrapPath = (at: Point[], screen: Point[], wrap: Wrap | null): Point[] => {
  if (!wrap) {
    return screen;
  }
  let ox = 0;
  let oy = 0;
  return screen.map((p, i) => {
    if (i > 0) {
      const dx = at[i].x - at[i - 1].x;
      const dy = at[i].y - at[i - 1].y;
      ox += shortWay(dx, wrap.w) - dx;
      oy += shortWay(dy, wrap.h) - dy;
    }
    return { x: p.x + ox * wrap.ppu, y: p.y - oy * wrap.ppu };
  });
};

const WRAP_COPIES = [-1, 0, 1].flatMap((i) => [-1, 0, 1].map((j) => [i, j]));
const CHART_CLIP = 'starmap-chart-clip';

/**
 * On a chart that wraps, draws children over the chart and over each copy of it around it, clipped to the chart, so
 * what runs off one edge comes back on at the other
 */
const WrapCopies = (props: { wrap: Wrap | null; children: ReactNode }) => {
  const { wrap, children } = props;
  if (!wrap) {
    return <g>{children}</g>;
  }
  return (
    <g clipPath={`url(#${CHART_CLIP})`}>
      {WRAP_COPIES.map(([i, j]) => (
        <g
          key={`${i},${j}`}
          transform={`translate(${i * wrap.w * wrap.ppu},${j * wrap.h * wrap.ppu})`}
        >
          {children}
        </g>
      ))}
    </g>
  );
};

/** Where a plotted course would end, in chart units and in pixels: the selected marker, or the selected point */
const planEnd = (
  overmap: OvermapData,
  selectedObj: OvermapObject | undefined,
  pos: Record<string, Point>,
  toScreen: (p: Point) => Point,
) => {
  if (selectedObj && !selectedObj.self) {
    return { at: selectedObj as Point, screen: pos[selectedObj.id] };
  }
  if (overmap.selected === 'point' && overmap.point) {
    return { at: overmap.point, screen: toScreen(overmap.point) };
  }
  return null;
};

/**
 * Our course and the one a plot would fly, in pixels: from our marker through the waypoints, then to the target or
 * the selection. Empty when there's nothing to draw.
 */
const coursePaths = (
  overmap: OvermapData,
  self: OvermapObject | undefined,
  selfPos: Point | undefined,
  selectedObj: OvermapObject | undefined,
  pos: Record<string, Point>,
  toScreen: (p: Point) => Point,
  wrap: Wrap | null,
) => {
  if (!self || !selfPos) {
    return { course: [], plan: [] };
  }
  const end = planEnd(overmap, selectedObj, pos, toScreen);
  const planAt = [self, ...overmap.waypoints, ...(end ? [end.at] : [])];
  const planPx = [
    selfPos,
    ...overmap.waypoints.map(toScreen),
    ...(end ? [end.screen] : []),
  ];
  const route = overmap.travel.route;
  return {
    course: route.length
      ? wrapPath([self, ...route], [selfPos, ...route.map(toScreen)], wrap)
      : [],
    plan: planAt.length > 1 ? wrapPath(planAt, planPx, wrap) : [],
  };
};

/** The courses of other ships in flight that we can see, in pixels */
const shipRoutes = (
  drawn: OvermapObject[],
  pos: Record<string, Point>,
  toScreen: (p: Point) => Point,
  wrap: Wrap | null,
) =>
  drawn
    .filter((o) => o.kind === 'ship' && !o.self && o.traveling && o.route)
    .map((o) => {
      const route = o.route || [];
      return {
        id: o.id,
        points: wrapPath(
          [o, ...route],
          [pos[o.id], ...route.map(toScreen)],
          wrap,
        ),
      };
    });

export const StarMap = (props: {
  overmap: OvermapData;
  /** The shuttle's status; not needed when readOnly */
  status?: string;
  /** Not needed when readOnly */
  act?: Act;
  /** Only pan and zoom: no selecting, no plotting */
  readOnly?: boolean;
  pick?: MapPick;
}) => {
  const { overmap, status = 'ready', readOnly, pick } = props;
  const act: Act = props.act || (() => undefined);
  const { width, height, objects, travel, selected, point, waypoints } =
    overmap;
  const [portChoice, setPortChoice] = useState<Record<string, string>>({});
  const [viewRef, size] = useElementSize();
  const [view, setView] = useState<View>({
    zoom: 1,
    cx: width / 2,
    cy: height / 2,
  });
  const [hover, setHover] = useState<Hit>(null);
  const [dragging, setDragging] = useState(false);
  const suppressClick = useRef(false);

  // At zoom 1 the whole chart fits the viewport
  const fit =
    size.w > 0 && size.h > 0
      ? Math.min(size.w / width, size.h / height) * FIT_MARGIN
      : 1;

  /** Keeps the chart on screen: centred when it fits, else edge to edge */
  const clampView = (v: View): View => {
    const zoom = clamp(v.zoom, 1, MAX_ZOOM);
    const p = fit * zoom;
    const axis = (c: number, viewPx: number, span: number) => {
      const half = viewPx / 2 / p;
      if (half * 2 >= span) {
        return span / 2;
      }
      const slack = PAN_SLACK_PX / p;
      return clamp(c, half - slack, span - half + slack);
    };
    return {
      zoom,
      cx: axis(v.cx, size.w, width),
      cy: axis(v.cy, size.h, height),
    };
  };

  const cv = clampView(view);
  const ppu = fit * cv.zoom;
  const markerScale = clamp(Math.sqrt(cv.zoom), 1, MAX_MARKER_SCALE);
  /** Size of the box a marker covers at this zoom */
  const markerSize = (o: OvermapObject) => footprint(o) * markerScale;

  // Overmap units to viewport pixels; map y grows north, screen y grows down
  const toX = (x: number) => size.w / 2 + (x - cv.cx) * ppu;
  const toY = (y: number) => size.h / 2 - (y - cv.cy) * ppu;
  const fromX = (px: number) => cv.cx + (px - size.w / 2) / ppu;
  const fromY = (py: number) => cv.cy - (py - size.h / 2) / ppu;
  const toScreen = (p: Point) => ({ x: toX(p.x), y: toY(p.y) });

  const zoomAt = (factor: number, px: number, py: number) => {
    setView((prev) => {
      const cur = clampView(prev);
      const zoom = clamp(cur.zoom * factor, 1, MAX_ZOOM);
      if (zoom === cur.zoom) {
        return prev;
      }
      // Keep the spot under the cursor where it is
      const p0 = fit * cur.zoom;
      const p1 = fit * zoom;
      const wx = cur.cx + (px - size.w / 2) / p0;
      const wy = cur.cy - (py - size.h / 2) / p0;
      return clampView({
        zoom,
        cx: wx - (px - size.w / 2) / p1,
        cy: wy + (py - size.h / 2) / p1,
      });
    });
  };

  // React's wheel listeners are passive, so preventDefault needs a native one
  const onWheel = useRef<(e: WheelEvent) => void>(() => undefined);
  onWheel.current = (e: WheelEvent) => {
    const el = viewRef.current;
    if (!el) {
      return;
    }
    const rect = el.getBoundingClientRect();
    zoomAt(
      e.deltaY < 0 ? ZOOM_STEP : 1 / ZOOM_STEP,
      e.clientX - rect.left - el.clientLeft,
      e.clientY - rect.top - el.clientTop,
    );
  };
  useEffect(() => {
    const el = viewRef.current;
    if (!el) {
      return;
    }
    const listener = (e: WheelEvent) => {
      e.preventDefault();
      onWheel.current(e);
    };
    el.addEventListener('wheel', listener, { passive: false });
    return () => el.removeEventListener('wheel', listener);
  }, []);

  const self = objects.find((o) => !!o.self);
  const here = overmap.here_id
    ? objects.find((o) => o.id === overmap.here_id)
    : undefined;
  /** What the crosshair finds and the green outline marks */
  const ours = self || here;
  const mothership = objects.find((o) => o.id === overmap.mothership_id);
  const selectedObj =
    selected && selected !== 'point'
      ? objects.find((o) => o.id === selected)
      : undefined;
  const drawn = objects.filter((o) => o.kind !== 'deep_space');

  const pos = markerPositions(objects, drawn, toScreen, size.w, markerScale);
  const selfPos = self && pos[self.id];
  const onScreen = (p: Point, margin: number) =>
    p.x > -margin &&
    p.y > -margin &&
    p.x < size.w + margin &&
    p.y < size.h + margin;

  // Names go below their marker if there is room, else above, right or left.
  // Ships in flight don't push names around.
  const screen: Rect = { x: 0, y: 0, w: size.w, h: size.h };
  const markers: { id: string; r: Rect }[] = drawn
    .filter((o) => !o.traveling)
    .map((o) => {
      const f = markerSize(o);
      return {
        id: o.id,
        r: { x: pos[o.id].x - f / 2, y: pos[o.id].y - f / 2, w: f, h: f },
      };
    });
  const placed: Rect[] = [];
  const labels = drawn
    .filter((o) => o.kind !== 'ship' && onScreen(pos[o.id], 120))
    .sort((a, b) => kindRank(a) - kindRank(b))
    .map((o) => {
      const p = pos[o.id];
      const half = markerSize(o) / 2;
      const w = Math.ceil(textWidth(o.name)) + 4;
      const h = LABEL_H;
      const options: Rect[] = [
        { x: p.x - w / 2, y: p.y + half + 1, w, h },
        { x: p.x - w / 2, y: p.y - half - h - 1, w, h },
        { x: p.x + half + 2, y: p.y - h / 2, w, h },
        { x: p.x - half - w - 2, y: p.y - h / 2, w, h },
      ];
      let best = options[0];
      let bestCost = Infinity;
      for (const r of options) {
        // Labels cut off by the viewport edge cost the part that's hidden
        let cost = (w * h - overlap(r, screen)) * 4;
        for (const m of markers) {
          if (m.id !== o.id) {
            cost += overlap(r, m.r);
          }
        }
        for (const l of placed) {
          cost += overlap(r, l) * 2;
        }
        if (cost < bestCost) {
          best = r;
          bestCost = cost;
        }
        if (cost === 0) {
          break;
        }
      }
      placed.push(best);
      return { o, r: best };
    });

  const wpPos = waypoints.map((w) => ({ x: toX(w.x), y: toY(w.y) }));

  /** What a click at (px, py) lands on: waypoints first (newest on top), then the selected point */
  const hitTest = (px: number, py: number): Hit => {
    for (let i = wpPos.length - 1; i >= 0; i--) {
      if (Math.hypot(wpPos[i].x - px, wpPos[i].y - py) <= HIT_PX) {
        return i;
      }
    }
    if (
      selected === 'point' &&
      point &&
      Math.hypot(toX(point.x) - px, toY(point.y) - py) <= HIT_PX
    ) {
      return 'point';
    }
    return null;
  };

  const localPos = (e: { clientX: number; clientY: number }) => {
    const el = viewRef.current;
    if (!el) {
      return { px: 0, py: 0 };
    }
    const rect = el.getBoundingClientRect();
    return {
      px: e.clientX - rect.left - el.clientLeft,
      py: e.clientY - rect.top - el.clientTop,
    };
  };

  const onMouseDown = (e: ReactMouseEvent<HTMLDivElement>) => {
    if (e.button !== 0) {
      return;
    }
    suppressClick.current = false;
    const start = { sx: e.clientX, sy: e.clientY, cx: cv.cx, cy: cv.cy };
    let moved = false;
    const p = ppu;
    const onMove = (ev: MouseEvent) => {
      const dx = ev.clientX - start.sx;
      const dy = ev.clientY - start.sy;
      if (!moved && Math.abs(dx) + Math.abs(dy) < DRAG_PX) {
        return;
      }
      if (!moved) {
        moved = true;
        setDragging(true);
        setHover(null);
      }
      setView((prev) =>
        clampView({
          zoom: prev.zoom,
          cx: start.cx - dx / p,
          cy: start.cy + dy / p,
        }),
      );
    };
    const onUp = () => {
      suppressClick.current = moved;
      setDragging(false);
      window.removeEventListener('mousemove', onMove);
      window.removeEventListener('mouseup', onUp);
    };
    window.addEventListener('mousemove', onMove);
    window.addEventListener('mouseup', onUp);
  };

  const onMouseMove = (e: ReactMouseEvent<HTMLDivElement>) => {
    if (dragging) {
      return;
    }
    const { px, py } = localPos(e);
    const hit = hitTest(px, py);
    if (hit !== hover) {
      setHover(hit);
    }
  };

  const onMapClick = (e: ReactMouseEvent<HTMLDivElement>) => {
    if (suppressClick.current) {
      suppressClick.current = false;
      return;
    }
    if (readOnly || overmap.offmap) {
      return;
    }
    const { px, py } = localPos(e);
    if (pick) {
      pick.onPick(
        Math.round(clamp(fromX(px), 0, width) * 10) / 10,
        Math.round(clamp(fromY(py), 0, height) * 10) / 10,
      );
      return;
    }
    const hit = hitTest(px, py);
    if (hit === 'point') {
      act('overmap_deselect');
      return;
    }
    if (hit !== null) {
      act('overmap_remove_waypoint', { index: hit + 1 });
      return;
    }
    const x = clamp(fromX(px), 0, width);
    const y = clamp(fromY(py), 0, height);
    if (e.shiftKey) {
      act('overmap_add_waypoint', { x, y });
      return;
    }
    const marker = (e.target as Element).closest?.('[data-om-id]');
    const id = marker?.getAttribute('data-om-id');
    if (id) {
      act('overmap_select', { id });
      return;
    }
    if (overmap.can_stop) {
      act('overmap_select_point', { x, y });
    }
  };

  const resetView = () => setView({ zoom: 1, cx: width / 2, cy: height / 2 });
  const centerOnShip = () =>
    ours &&
    setView((prev) =>
      clampView({ zoom: Math.max(prev.zoom, 2.5), cx: ours.x, cy: ours.y }),
    );

  // Starfield tiles, anchored to the chart's top left corner
  const bgTile = Math.round(
    BG_PX * clamp((width * ppu) / BG_PX, 1, BG_MAX_SCALE),
  );
  const tiles = starfieldTiles(toX(0), toY(height), bgTile, size.w, size.h);

  const gridStep = gridStepAt(ppu);
  const gridX = gridLines(gridStep, fromX(0), fromX(size.w), width);
  const gridY = gridLines(gridStep, fromY(size.h), fromY(0), height);
  const gridColor = (g: number) => (g % 10 === 0 ? '#ffffff1c' : '#ffffff0b');

  const wrap: Wrap | null = overmap.wraps ? { w: width, h: height, ppu } : null;
  const { course, plan } = coursePaths(
    overmap,
    self,
    selfPos,
    selectedObj,
    pos,
    toScreen,
    wrap,
  );

  // A ship flown by hand shows the way it points
  const selfHeading = self?.hand_flown ? self.heading : undefined;
  const headingEnd =
    selfPos && selfHeading !== undefined && selfHeading !== null
      ? {
          x: selfPos.x + Math.sin((selfHeading * Math.PI) / 180) * HEADING_PX,
          y: selfPos.y - Math.cos((selfHeading * Math.PI) / 180) * HEADING_PX,
        }
      : null;

  // Corner brackets around the selected marker
  let reticle: Rect | null = null;
  if (selectedObj) {
    const f = markerSize(selectedObj) + 6;
    const p = pos[selectedObj.id];
    reticle = { x: p.x - f / 2, y: p.y - f / 2, w: f, h: f };
  }

  const layer: CSSProperties = { position: 'absolute', left: 0, top: 0 };
  const stop = (e: ReactMouseEvent) => e.stopPropagation();

  let cursor = overmap.can_stop || pick ? 'crosshair' : 'default';
  if (readOnly) {
    cursor = 'grab';
  }
  /** Markers and names are clickable on a map that plots courses */
  const markerCursor = readOnly ? undefined : 'pointer';
  if (dragging) {
    cursor = 'grabbing';
  } else if (hover !== null && !pick) {
    cursor = 'pointer';
  }

  const rendezvous = overmap.rendezvous;
  const meetAt = rendezvous
    ? { x: toX(rendezvous.x), y: toY(rendezvous.y) }
    : null;

  return (
    <Stack vertical fill>
      <Stack.Item grow style={{ position: 'relative', minHeight: '240px' }}>
        <div
          ref={viewRef}
          onMouseDown={onMouseDown}
          onMouseMove={onMouseMove}
          onMouseLeave={() => setHover(null)}
          onClick={onMapClick}
          style={{
            position: 'absolute',
            inset: 0,
            overflow: 'hidden',
            border: '1px solid #2a3340',
            background: COLOR_HALO,
            cursor,
            userSelect: 'none',
          }}
        >
          {tiles.map((t) => (
            <span
              key={`${t.x},${t.y}`}
              className="overmap480x480 chart_bg"
              style={{
                ...layer,
                left: `${t.x}px`,
                top: `${t.y}px`,
                transform: `scale(${bgTile / BG_PX})`,
                transformOrigin: '0 0',
                imageRendering: 'pixelated',
              }}
            />
          ))}

          <svg width={size.w} height={size.h} style={layer}>
            {/* Dim everything off the chart */}
            <path
              d={`M0,0H${size.w}V${size.h}H0Z M${toX(0)},${toY(height)}V${toY(0)}H${toX(width)}V${toY(height)}Z`}
              fill="#000000"
              fillOpacity={0.5}
              fillRule="evenodd"
            />
            <rect
              x={Math.round(toX(0)) + 0.5}
              y={Math.round(toY(height)) + 0.5}
              width={Math.round(width * ppu)}
              height={Math.round(height * ppu)}
              fill="none"
              stroke="#3a4656"
              shapeRendering="crispEdges"
            />
            <defs>
              <clipPath id={CHART_CLIP}>
                <rect
                  x={toX(0)}
                  y={toY(height)}
                  width={width * ppu}
                  height={height * ppu}
                />
              </clipPath>
            </defs>

            <g shapeRendering="crispEdges">
              {gridX.map((g) => (
                <line
                  key={`gx${g}`}
                  x1={Math.round(toX(g)) + 0.5}
                  y1={Math.max(0, toY(height))}
                  x2={Math.round(toX(g)) + 0.5}
                  y2={Math.min(size.h, toY(0))}
                  stroke={gridColor(g)}
                />
              ))}
              {gridY.map((g) => (
                <line
                  key={`gy${g}`}
                  x1={Math.max(0, toX(0))}
                  y1={Math.round(toY(g)) + 0.5}
                  x2={Math.min(size.w, toX(width))}
                  y2={Math.round(toY(g)) + 0.5}
                  stroke={gridColor(g)}
                />
              ))}
            </g>

            <WrapCopies wrap={wrap}>
              {overmap.range > 0 && mothership && (
                <circle
                  cx={toX(mothership.x)}
                  cy={toY(mothership.y)}
                  r={overmap.range * ppu}
                  fill={`${COLOR_RANGE}14`}
                  stroke={COLOR_RANGE}
                  strokeWidth={1}
                  strokeDasharray="6 4"
                />
              )}

              {shipRoutes(drawn, pos, toScreen, wrap).map((r) => (
                <polyline
                  key={`course-${r.id}`}
                  points={polyline(r.points)}
                  fill="none"
                  stroke={COLOR_SHIP}
                  strokeWidth={1}
                  strokeDasharray="4 4"
                  opacity={0.7}
                />
              ))}

              {course.length > 1 && (
                <>
                  <polyline
                    points={polyline(course)}
                    fill="none"
                    stroke={COLOR_SELF}
                    strokeWidth={2}
                    strokeDasharray="8 5"
                  />
                  {course.slice(1, -1).map((p, i) => (
                    <circle
                      key={`course-wp-${i}`}
                      cx={p.x}
                      cy={p.y}
                      r={3}
                      fill={COLOR_SELF}
                    />
                  ))}
                </>
              )}

              {selfPos && headingEnd && (
                <line
                  x1={selfPos.x}
                  y1={selfPos.y}
                  x2={headingEnd.x}
                  y2={headingEnd.y}
                  stroke={COLOR_SELF}
                  strokeWidth={2}
                  opacity={0.9}
                />
              )}

              {plan.length > 1 && (
                <polyline
                  points={polyline(plan)}
                  fill="none"
                  stroke={COLOR_PLAN}
                  strokeWidth={1}
                  strokeDasharray="2 4"
                  opacity={0.8}
                />
              )}
            </WrapCopies>

            {labels.map(({ o, r }) => (
              <text
                key={`label-${o.id}`}
                data-om-id={o.id}
                x={r.x + 2}
                y={r.y + r.h - 3}
                style={{ font: LABEL_FONT, cursor: markerCursor }}
                fill={COLOR_LABEL}
                stroke={COLOR_HALO}
                strokeWidth={3}
                strokeLinejoin="round"
                paintOrder="stroke"
              >
                {o.name}
              </text>
            ))}
          </svg>

          {[...drawn]
            .filter((o) => onScreen(pos[o.id], SPRITE_PX * markerScale))
            .sort(
              (a, b) =>
                Number(a.kind === 'ship') - Number(b.kind === 'ship') ||
                a.self - b.self,
            )
            .map((o) => (
              <span
                key={o.id}
                data-om-id={o.id}
                title={o.name}
                className={classes([
                  `overmap${SPRITE_PX}x${SPRITE_PX}`,
                  spriteName(o),
                ])}
                style={{
                  position: 'absolute',
                  left: `${pos[o.id].x - SPRITE_PX / 2}px`,
                  top: `${pos[o.id].y - SPRITE_PX / 2}px`,
                  transform:
                    markerScale > 1 ? `scale(${markerScale})` : undefined,
                  cursor: markerCursor,
                  imageRendering: 'pixelated',
                  filter: o === ours ? SELF_OUTLINE : undefined,
                }}
              />
            ))}

          <svg
            width={size.w}
            height={size.h}
            style={{ ...layer, pointerEvents: 'none' }}
          >
            {reticle && (
              <path
                d={[
                  `M${reticle.x + 0.5},${reticle.y + 6.5}v-6h6`,
                  `M${reticle.x + reticle.w - 6.5},${reticle.y + 0.5}h6v6`,
                  `M${reticle.x + reticle.w - 0.5},${reticle.y + reticle.h - 6.5}v6h-6`,
                  `M${reticle.x + 6.5},${reticle.y + reticle.h - 0.5}h-6v-6`,
                ].join('')}
                fill="none"
                stroke="#ffffff"
                strokeWidth={1}
                shapeRendering="crispEdges"
              />
            )}
            {selected === 'point' && point && (
              <path
                d={`M${toX(point.x) - 4.5},${toY(point.y) - 4.5}l9,9M${toX(point.x) - 4.5},${toY(point.y) + 4.5}l9,-9`}
                stroke={hover === 'point' ? COLOR_BAD : '#ffffff'}
                strokeWidth={2}
              />
            )}
            {waypoints.map((w, i) => {
              const p = wpPos[i];
              const hot = hover === i;
              const color = hot || !w.in_range ? COLOR_BAD : COLOR_PLAN;
              return (
                <g key={`wp-${i}`}>
                  <circle
                    cx={p.x}
                    cy={p.y}
                    r={7}
                    fill={COLOR_HALO}
                    fillOpacity={0.85}
                    stroke={color}
                    strokeWidth={1.5}
                  />
                  <text
                    x={p.x}
                    y={p.y + 3.5}
                    textAnchor="middle"
                    style={{ font: 'bold 9px Verdana, Geneva, sans-serif' }}
                    fill={color}
                  >
                    {hot ? '×' : i + 1}
                  </text>
                </g>
              );
            })}
            {rendezvous && meetAt && (
              <g opacity={rendezvous.agreed ? 1 : 0.75}>
                <WrapCopies wrap={wrap}>
                  <circle
                    cx={meetAt.x}
                    cy={meetAt.y}
                    r={rendezvous.range * ppu}
                    fill={`${COLOR_RENDEZVOUS}10`}
                    stroke={COLOR_RENDEZVOUS}
                    strokeWidth={1}
                    strokeDasharray="5 4"
                  />
                </WrapCopies>
                <path
                  d={`M${meetAt.x},${meetAt.y - 7}l7,7l-7,7l-7,-7z`}
                  fill={rendezvous.agreed ? COLOR_RENDEZVOUS : COLOR_HALO}
                  stroke={COLOR_RENDEZVOUS}
                  strokeWidth={1.5}
                />
                <text
                  x={meetAt.x + 11}
                  y={meetAt.y + 4}
                  style={{ font: LABEL_FONT }}
                  fill={COLOR_RENDEZVOUS}
                  stroke={COLOR_HALO}
                  strokeWidth={3}
                  strokeLinejoin="round"
                  paintOrder="stroke"
                >
                  Meet {rendezvous.with}
                </text>
              </g>
            )}
          </svg>

          <div
            onMouseDown={stop}
            onClick={stop}
            style={{ position: 'absolute', top: '6px', right: '6px' }}
          >
            <Button
              icon="plus"
              tooltip="Zoom in"
              onClick={() => zoomAt(ZOOM_STEP, size.w / 2, size.h / 2)}
            />
            <Button
              icon="minus"
              tooltip="Zoom out"
              onClick={() => zoomAt(1 / ZOOM_STEP, size.w / 2, size.h / 2)}
            />
            <Button
              icon="crosshairs"
              tooltip={self || !here ? 'Find ship' : 'You are here'}
              disabled={!ours}
              onClick={centerOnShip}
            />
            <Button icon="expand" tooltip="Whole chart" onClick={resetView} />
          </div>

          {pick && (
            <div
              onMouseDown={stop}
              onClick={stop}
              style={{
                position: 'absolute',
                top: '6px',
                left: '6px',
                padding: '4px 6px',
                background: `${COLOR_HALO}e0`,
                border: `1px solid ${COLOR_RENDEZVOUS}`,
                color: COLOR_RENDEZVOUS,
              }}
            >
              <Box inline mr={1}>
                {pick.prompt}
              </Box>
              <Button icon="times" onClick={() => pick.onCancel()}>
                Cancel
              </Button>
            </div>
          )}

          <Box
            color="label"
            fontSize="0.85em"
            style={{
              position: 'absolute',
              left: '6px',
              bottom: '4px',
              pointerEvents: 'none',
              opacity: 0.7,
            }}
          >
            {readOnly
              ? 'Drag: pan · Wheel: zoom'
              : 'Shift-click: waypoint · Drag: pan · Wheel: zoom'}
          </Box>
        </div>
      </Stack.Item>

      <Stack.Item>
        {readOnly ? (
          <ShipStatus overmap={overmap} />
        ) : (
          <CoursePanel
            overmap={overmap}
            status={status}
            selectedObj={selectedObj}
            portChoice={portChoice}
            setPortChoice={setPortChoice}
            act={act}
          />
        )}
      </Stack.Item>
    </Stack>
  );
};

const kindLabel = (o: OvermapObject) => {
  switch (o.kind) {
    case 'planet':
      return o.subkind ? `${o.subkind} planet` : 'planet';
    case 'encounter':
      return 'anomaly';
    case 'station':
      return 'station';
    case 'ship':
      return 'ship';
    default:
      return 'site';
  }
};

/** Where the followed ship is, or where it's going */
const shipWhereabouts = (overmap: OvermapData) => {
  const { travel, objects } = overmap;
  const byId = (id: string | null) =>
    id ? objects.find((o) => o.id === id) : undefined;
  const orbited = byId(overmap.orbiting_id);
  const anchor = byId(overmap.anchor_id);
  if (overmap.offmap) {
    return 'Outside the sector';
  }
  if (travel.active) {
    return travel.holding
      ? `Holding near ${travel.dest_name}`
      : `En route to ${travel.dest_name}`;
  }
  if (travel.departing_to) {
    return `Departing for ${travel.departing_to}`;
  }
  if (orbited) {
    return `In orbit of ${orbited.name}`;
  }
  if (anchor) {
    return anchor.kind === 'planet'
      ? `Landed on ${anchor.name}`
      : `Docked at ${anchor.name}`;
  }
  return 'Deep space';
};

/** The followed ship's whereabouts and ETA, under a read-only map */
const ShipStatus = (props: { overmap: OvermapData }) => {
  const { overmap } = props;
  const { travel } = overmap;
  if (!overmap.self_id) {
    return (
      <Section>
        {overmap.here_name ? (
          <>
            <Box bold>{overmap.here_name}</Box>
            <Box color="label" fontSize="0.9em">
              You are here
            </Box>
          </>
        ) : (
          <Box color="label">No ship to follow.</Box>
        )}
      </Section>
    );
  }
  return (
    <Section>
      <Flex align="center">
        <Flex.Item grow basis={0}>
          <Box bold>{overmap.self_name}</Box>
          <Box color="label" fontSize="0.9em">
            {shipWhereabouts(overmap)}
          </Box>
        </Flex.Item>
        {!!travel.active && (
          <Flex.Item mx={1}>
            <Box bold fontSize="1.2em">
              {formatEta(travel.eta_s)}
            </Box>
          </Flex.Item>
        )}
      </Flex>
    </Section>
  );
};

type CourseAction = {
  label: string;
  icon?: string;
  disabled?: boolean;
  onClick: () => void;
};

const CoursePanel = (props: {
  overmap: OvermapData;
  status: string;
  selectedObj: OvermapObject | undefined;
  portChoice: Record<string, string>;
  setPortChoice: (v: Record<string, string>) => void;
  act: Act;
// eslint-disable-next-line complexity -- one branch per course option; split it up before it grows further
}) => {
  const { overmap, status, selectedObj, portChoice, setPortChoice, act } =
    props;
  const { travel, point, selected, waypoints, objects } = overmap;
  const traveling = !!travel.active;
  // A ship underway can only change course if it can reroute
  const canAct = traveling ? !!overmap.can_reroute : status === 'ready';
  // Ships flown by hand stop with the Helm's brakes instead
  const canDropOut =
    traveling &&
    !!overmap.can_stop &&
    !!overmap.can_reroute &&
    !overmap.hand_flown;
  const waypointsOk = waypoints.every((w) => !!w.in_range);
  const planned = waypoints.length > 0;

  if (overmap.offmap) {
    return (
      <Section>
        <Box color="label">Outside the sector.</Box>
      </Section>
    );
  }

  const byId = (id: string | null) =>
    id ? objects.find((o) => o.id === id) : undefined;
  const orbited = byId(overmap.orbiting_id);
  const anchor = byId(overmap.anchor_id);

  let title = traveling
    ? travel.dest_name
      ? `En route to ${travel.dest_name}`
      : 'Free flight'
    : 'No destination';
  let detail = 'Click a destination';
  let eta: number | null = null;
  let fuel: FuelEstimate[] | null | undefined = null;
  let inRange = true;
  // Whose ports the dropdown lists
  let portsOf: OvermapObject | undefined;
  const actions: CourseAction[] = [];

  const plotParams = (target: OvermapObject, mode?: string) => ({
    id: target.id,
    mode,
    port:
      portChoice[target.id] ||
      (target.ports?.length ? target.ports[0].ref : undefined),
  });
  const verb = (idle: string) => (traveling ? 'Reroute' : idle);

  if (selectedObj?.self) {
    title = selectedObj.name;
    detail = shipWhereabouts(overmap);
    // From orbit, the ship can land on the planet below
    if (orbited && !traveling) {
      eta = orbited.eta_s ?? null;
      fuel = orbited.fuel;
      portsOf = orbited;
      actions.push({
        label: `Land on ${orbited.name}`,
        icon: 'arrow-down',
        disabled: !canAct || !orbited.plottable || !waypointsOk,
        onClick: () => act('overmap_plot', plotParams(orbited, 'land')),
      });
    }
  } else if (selectedObj) {
    title = selectedObj.name;
    detail = kindLabel(selectedObj);
    eta = selectedObj.eta_s ?? null;
    fuel = selectedObj.fuel;
    inRange = !!selectedObj.in_range;
    portsOf = selectedObj;
    const blocked = !canAct || !inRange || !waypointsOk;
    if (selectedObj.kind === 'planet') {
      const inOrbit = orbited?.id === selectedObj.id;
      const landed = !traveling && anchor?.id === selectedObj.id;
      if (inOrbit) {
        detail += ', in orbit';
      } else if (landed) {
        detail += ', landed';
      }
      if (selectedObj.orbitable) {
        actions.push({
          label: inOrbit && !planned ? 'In orbit' : 'Orbit',
          icon: 'circle-notch',
          disabled: blocked || (inOrbit && !planned),
          onClick: () => act('overmap_plot', plotParams(selectedObj, 'orbit')),
        });
      }
      actions.push({
        label: landed && !planned ? 'Landed' : 'Land',
        icon: 'arrow-down',
        disabled: blocked || !selectedObj.plottable || (landed && !planned),
        onClick: () => act('overmap_plot', plotParams(selectedObj, 'land')),
      });
    } else if (traveling && selectedObj.id === travel.dest_id && !planned) {
      detail += ', current destination';
    } else {
      actions.push({
        label: verb('Plot course'),
        icon: 'location-arrow',
        disabled: blocked || !selectedObj.plottable,
        onClick: () => act('overmap_plot', plotParams(selectedObj)),
      });
    }
  } else if (selected === 'point' && point) {
    title = 'Deep space';
    detail = `${point.x.toFixed(1)}, ${point.y.toFixed(1)}`;
    eta = point.eta_s;
    fuel = point.fuel;
    inRange = !!point.in_range;
    actions.push({
      label: verb('Plot course'),
      icon: 'location-arrow',
      disabled: !canAct || !inRange || !waypointsOk || !overmap.can_stop,
      onClick: () => act('overmap_plot'),
    });
  } else if (planned) {
    detail = 'Pick where the course ends';
  }

  // The button row stays put so the chart above doesn't jump
  if (!actions.length) {
    actions.push({
      label: verb('Plot course'),
      icon: 'location-arrow',
      disabled: true,
      onClick: () => undefined,
    });
  }

  if (traveling && !overmap.can_reroute) {
    for (const a of actions) {
      a.label = 'Underway';
      a.disabled = true;
    }
  }

  const ports = portsOf?.ports || [];
  const portOptions = ports.map((p) => ({
    displayText: p.in_use ? `${p.name} (in use)` : p.name,
    value: p.ref,
  }));
  const chosenPort =
    (portsOf && portChoice[portsOf.id]) ||
    (ports.length ? ports[0].ref : undefined);
  const chosenPortEntry = portOptions.find((p) => p.value === chosenPort);

  return (
    <Section>
      <Flex align="center">
        <Flex.Item grow basis={0}>
          <Box bold>{title}</Box>
          <Box color="label" fontSize="0.9em">
            {detail}
          </Box>
        </Flex.Item>
        {(!inRange || !waypointsOk) && (
          <Flex.Item mx={1}>
            <Box color="bad">
              {inRange ? 'Waypoint out of range' : 'Out of range'} (
              {overmap.range} u)
            </Box>
          </Flex.Item>
        )}
        {!!fuel?.length && (
          <Flex.Item mx={1}>
            {fuel.map((f) => (
              <Box
                key={f.kind}
                fontSize="0.9em"
                textAlign="right"
                color={f.short ? 'bad' : 'label'}
              >
                {FUEL_NAMES[f.kind]} {f.need} of {f.have}
                {!!f.short && ', not enough'}
              </Box>
            ))}
          </Flex.Item>
        )}
        {eta !== null && (
          <Flex.Item mx={1}>
            <Box bold fontSize="1.2em">
              {formatEta(eta)}
            </Box>
          </Flex.Item>
        )}
        {canDropOut && (
          <Flex.Item>
            <Button
              icon="hand"
              color="average"
              onClick={() => act('overmap_abort')}
            >
              Drop out
            </Button>
          </Flex.Item>
        )}
      </Flex>

      <Flex mt={0.5} align="center">
        {ports.length > 1 && (
          <Flex.Item grow basis={0} mr={0.5}>
            <Dropdown
              width="100%"
              options={portOptions}
              selected={chosenPortEntry || null}
              displayText={chosenPortEntry?.displayText}
              onSelected={(value) =>
                portsOf && setPortChoice({ ...portChoice, [portsOf.id]: value })
              }
            />
          </Flex.Item>
        )}
        {actions.map((a) => (
          <Flex.Item key={a.label} grow basis={0} ml={0.5}>
            <Button
              fluid
              icon={a.icon}
              textAlign="center"
              color={a.disabled ? undefined : 'good'}
              disabled={a.disabled}
              onClick={() => a.onClick()}
            >
              {a.label}
            </Button>
          </Flex.Item>
        ))}
        <Flex.Item ml={0.5}>
          <Button
            icon="times"
            disabled={!planned}
            tooltip={`Clear waypoints (${waypoints.length}/${overmap.max_waypoints})`}
            onClick={() => act('overmap_clear_waypoints')}
          >
            Clear
          </Button>
        </Flex.Item>
      </Flex>
    </Section>
  );
};
