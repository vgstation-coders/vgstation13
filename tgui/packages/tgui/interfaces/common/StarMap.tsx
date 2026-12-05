import { type CSSProperties, type MouseEvent, useState } from 'react';
import { Box, Button, Dropdown, Flex, Section } from 'tgui-core/components';
import { classes } from 'tgui-core/react';

// Star map for overmap-tracked shuttles. Data comes from
// /obj/machinery/computer/shuttle_control/proc/overmap_payload().
// Sprites come from the "overmap" spritesheet (code/modules/overmap/assets.dm).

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
  dest_x?: number;
  dest_y?: number;
  ports?: OvermapPort[];
  plottable?: number;
  in_range?: number;
  eta_s?: number;
};

export type OvermapData = {
  name: string;
  width: number;
  height: number;
  self_id: string;
  offmap: number;
  objects: OvermapObject[];
  travel: {
    active: number;
    dest_name: string | null;
    dest_id: string | null;
    dest_x: number | null;
    dest_y: number | null;
    eta_s: number | null;
    holding: number;
  };
  can_reroute: number;
  can_stop: number;
  range: number;
  mothership_id: string | null;
  selected: string | null;
  point: { x: number; y: number; eta_s: number; in_range: number } | null;
};

type Act = (action: string, params?: object) => void;

type Rect = { x: number; y: number; w: number; h: number };

// The chart is drawn at 1:1 pixels so the sprites stay crisp
const MAP_PX = 480;
const SPRITE_PX = 32;
const LABEL_FONT = '11px Verdana, Geneva, sans-serif';
const LABEL_H = 13;

const COLOR_SELF = '#5fe08a';
const COLOR_SHIP = '#e0a46a';
const COLOR_RANGE = '#4f8fe6';
const COLOR_LABEL = '#c8d2dc';
const COLOR_HALO = '#080b12';

const SELF_OUTLINE = [
  `drop-shadow(1px 0 0 ${COLOR_SELF})`,
  `drop-shadow(-1px 0 0 ${COLOR_SELF})`,
  `drop-shadow(0 1px 0 ${COLOR_SELF})`,
  `drop-shadow(0 -1px 0 ${COLOR_SELF})`,
].join(' ');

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
  if (!o.traveling || o.dest_x === undefined || o.dest_y === undefined) {
    return 'n';
  }
  const dx = o.dest_x - o.x;
  const dy = o.dest_y - o.y;
  if (Math.abs(dx) < 0.05 && Math.abs(dy) < 0.05) {
    return 'n';
  }
  const step = Math.round(Math.atan2(dy, dx) / (Math.PI / 4));
  return HEADINGS[((step % 8) + 8) % 8];
};

const spriteName = (o: OvermapObject) =>
  o.kind === 'ship'
    ? `${o.sprite || 'ship_shuttle'}_${heading(o)}`
    : o.sprite || 'site_generic';

/** Size of the box a marker covers, for label placement and the reticle */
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

export const StarMap = (props: {
  overmap: OvermapData;
  status: string;
  act: Act;
}) => {
  const { overmap, status, act } = props;
  const { width, height, objects, travel, selected, point } = overmap;
  const [portChoice, setPortChoice] = useState<Record<string, string>>({});

  // Overmap units to chart pixels; map y grows north, screen y grows down
  const ppu = MAP_PX / Math.max(width, height);
  const pxW = Math.round(width * ppu);
  const pxH = Math.round(height * ppu);
  const toX = (x: number) => Math.round(x * ppu);
  const toY = (y: number) => Math.round((height - y) * ppu);

  const self = objects.find((o) => !!o.self);
  const mothership = objects.find((o) => o.id === overmap.mothership_id);
  const selectedObj =
    selected && selected !== 'point'
      ? objects.find((o) => o.id === selected)
      : undefined;
  const drawn = objects.filter((o) => o.kind !== 'deep_space');

  // Where each marker is drawn. Ships docked at a point of interest sit in a
  // row above and beside it, own ship nearest, so neither hides the other.
  const pos: Record<string, { x: number; y: number }> = {};
  for (const o of objects) {
    pos[o.id] = { x: toX(o.x), y: toY(o.y) };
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
    const side = host.x > pxW - 90 ? -1 : 1;
    docked[hostId]
      .sort((a, b) => b.self - a.self)
      .forEach((o, i) => {
        pos[o.id] = { x: host.x + side * (26 + i * 22), y: host.y - 10 };
      });
  }
  const selfPos = self && pos[self.id];

  // Names go below their marker if there is room, else above, right or left.
  // Ships in flight don't push names around.
  const markers: { id: string; r: Rect }[] = drawn
    .filter((o) => !o.traveling)
    .map((o) => {
      const f = footprint(o);
      return {
        id: o.id,
        r: { x: pos[o.id].x - f / 2, y: pos[o.id].y - f / 2, w: f, h: f },
      };
    });
  const placed: Rect[] = [];
  const labels = drawn
    .filter((o) => o.kind !== 'ship')
    .sort((a, b) => kindRank(a) - kindRank(b))
    .map((o) => {
      const p = pos[o.id];
      const half = footprint(o) / 2;
      const w = Math.ceil(textWidth(o.name)) + 4;
      const h = LABEL_H;
      const fit = (r: Rect): Rect => ({
        x: Math.min(Math.max(r.x, 2), pxW - w - 2),
        y: Math.min(Math.max(r.y, 2), pxH - h - 2),
        w,
        h,
      });
      const options = [
        { x: p.x - w / 2, y: p.y + half + 1, w, h },
        { x: p.x - w / 2, y: p.y - half - h - 1, w, h },
        { x: p.x + half + 2, y: p.y - h / 2, w, h },
        { x: p.x - half - w - 2, y: p.y - h / 2, w, h },
      ].map(fit);
      let best = options[0];
      let bestCost = Infinity;
      for (const r of options) {
        let cost = 0;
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

  const onMapClick = (e: MouseEvent<HTMLDivElement>) => {
    if (!overmap.can_stop) {
      return;
    }
    const el = e.currentTarget;
    const rect = el.getBoundingClientRect();
    const mx = (e.clientX - rect.left - el.clientLeft) / ppu;
    const my = height - (e.clientY - rect.top - el.clientTop) / ppu;
    act('overmap_select_point', { x: mx, y: my });
  };

  const select = (e: MouseEvent, id: string) => {
    e.stopPropagation();
    act('overmap_select', { id });
  };

  const gridLines: number[] = [];
  for (let g = 10; g < Math.max(width, height); g += 10) {
    gridLines.push(g);
  }

  // Where a course from here would go: the selection, or the current trip
  let preview: { x: number; y: number } | null = null;
  if (selectedObj && !selectedObj.self) {
    preview = pos[selectedObj.id];
  } else if (selected === 'point' && point) {
    preview = { x: toX(point.x), y: toY(point.y) };
  }

  // Corner brackets around the selected marker
  let reticle: Rect | null = null;
  if (selectedObj && selectedObj.kind !== 'deep_space') {
    const f = footprint(selectedObj) + 6;
    const p = pos[selectedObj.id];
    reticle = { x: p.x - f / 2, y: p.y - f / 2, w: f, h: f };
  }

  const layer: CSSProperties = { position: 'absolute', left: 0, top: 0 };

  return (
    <Box>
      <Flex justify="center">
        <Flex.Item>
          <div
            onClick={onMapClick}
            style={{
              position: 'relative',
              width: `${pxW}px`,
              height: `${pxH}px`,
              overflow: 'hidden',
              border: '1px solid #2a3340',
              background: '#080b12',
              cursor: overmap.can_stop ? 'crosshair' : 'default',
              boxSizing: 'content-box',
            }}
          >
            <span
              className="overmap480x480 chart_bg"
              style={{ ...layer, imageRendering: 'pixelated' }}
            />

            <svg width={pxW} height={pxH} style={layer}>
              {gridLines.map((g) => (
                <g key={g} stroke="#ffffff10" shapeRendering="crispEdges">
                  {g < width && (
                    <line x1={toX(g) + 0.5} y1={0} x2={toX(g) + 0.5} y2={pxH} />
                  )}
                  {g < height && (
                    <line x1={0} y1={toY(g) + 0.5} x2={pxW} y2={toY(g) + 0.5} />
                  )}
                </g>
              ))}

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

              {drawn
                .filter((o) => o.kind === 'ship' && !o.self && o.traveling)
                .map((o) => (
                  <line
                    key={`course-${o.id}`}
                    x1={pos[o.id].x}
                    y1={pos[o.id].y}
                    x2={toX(o.dest_x ?? o.x)}
                    y2={toY(o.dest_y ?? o.y)}
                    stroke={COLOR_SHIP}
                    strokeWidth={1}
                    strokeDasharray="4 4"
                    opacity={0.7}
                  />
                ))}

              {selfPos && !!travel.active && travel.dest_x !== null && (
                <line
                  x1={selfPos.x}
                  y1={selfPos.y}
                  x2={toX(travel.dest_x)}
                  y2={toY(travel.dest_y ?? 0)}
                  stroke={COLOR_SELF}
                  strokeWidth={2}
                  strokeDasharray="8 5"
                />
              )}

              {selfPos && preview && (
                <line
                  x1={selfPos.x}
                  y1={selfPos.y}
                  x2={preview.x}
                  y2={preview.y}
                  stroke="#ffffff"
                  strokeWidth={1}
                  strokeDasharray="2 4"
                  opacity={0.8}
                />
              )}

              {labels.map(({ o, r }) => (
                <text
                  key={`label-${o.id}`}
                  x={r.x + 2}
                  y={r.y + r.h - 3}
                  style={{ font: LABEL_FONT, cursor: 'pointer' }}
                  fill={COLOR_LABEL}
                  stroke={COLOR_HALO}
                  strokeWidth={3}
                  strokeLinejoin="round"
                  paintOrder="stroke"
                  onClick={(e) => select(e, o.id)}
                >
                  {o.name}
                </text>
              ))}
            </svg>

            {[...drawn]
              .sort(
                (a, b) =>
                  Number(a.kind === 'ship') - Number(b.kind === 'ship') ||
                  a.self - b.self,
              )
              .map((o) => (
                <span
                  key={o.id}
                  title={o.name}
                  className={classes([
                    `overmap${SPRITE_PX}x${SPRITE_PX}`,
                    spriteName(o),
                  ])}
                  onClick={(e) => select(e, o.id)}
                  style={{
                    position: 'absolute',
                    left: `${pos[o.id].x - SPRITE_PX / 2}px`,
                    top: `${pos[o.id].y - SPRITE_PX / 2}px`,
                    cursor: 'pointer',
                    imageRendering: 'pixelated',
                    filter: o.self ? SELF_OUTLINE : undefined,
                  }}
                />
              ))}

            <svg
              width={pxW}
              height={pxH}
              style={{ ...layer, pointerEvents: 'none' }}
              shapeRendering="crispEdges"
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
                />
              )}
              {selected === 'point' && point && (
                <path
                  d={`M${toX(point.x) - 4.5},${toY(point.y) - 4.5}l9,9M${toX(point.x) - 4.5},${toY(point.y) + 4.5}l9,-9`}
                  stroke="#ffffff"
                  strokeWidth={2}
                  shapeRendering="auto"
                />
              )}
            </svg>
          </div>
        </Flex.Item>
      </Flex>

      <CoursePanel
        overmap={overmap}
        status={status}
        selectedObj={selectedObj}
        portChoice={portChoice}
        setPortChoice={setPortChoice}
        act={act}
      />
    </Box>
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

const CoursePanel = (props: {
  overmap: OvermapData;
  status: string;
  selectedObj: OvermapObject | undefined;
  portChoice: Record<string, string>;
  setPortChoice: (v: Record<string, string>) => void;
  act: Act;
}) => {
  const { overmap, status, selectedObj, portChoice, setPortChoice, act } =
    props;
  const { travel, point, selected } = overmap;
  const traveling = !!travel.active;
  const ready = status === 'ready';

  if (overmap.offmap) {
    return (
      <Section mt={1}>
        <Box color="label">Outside the sector.</Box>
      </Section>
    );
  }

  let title = 'No target';
  let eta: number | null = null;
  let inRange = true;
  let canTarget = false;
  let ports: OvermapPort[] = [];
  let detail = '';

  // The progress bar above already shows the current trip
  const pickedDest =
    traveling && !!selectedObj && selectedObj.id === travel.dest_id;
  const canDropOut = traveling && !!overmap.can_stop && !!overmap.can_reroute;

  if (pickedDest || (traveling && !selectedObj && selected !== 'point')) {
    return (
      <Section mt={1}>
        {canDropOut ? (
          <Button
            fluid
            icon="hand"
            color="average"
            textAlign="center"
            onClick={() => act('overmap_abort')}
          >
            Drop out
          </Button>
        ) : (
          <Box color="label">Underway</Box>
        )}
      </Section>
    );
  }

  if (selectedObj && !selectedObj.self) {
    title = selectedObj.name;
    eta = selectedObj.eta_s ?? null;
    inRange = !!selectedObj.in_range;
    canTarget = !!selectedObj.plottable;
    ports = selectedObj.ports || [];
    detail = kindLabel(selectedObj);
  } else if (selected === 'point' && point) {
    title = 'Deep space';
    eta = point.eta_s;
    inRange = !!point.in_range;
    canTarget = !!overmap.can_stop;
    detail = `${point.x.toFixed(1)}, ${point.y.toFixed(1)}`;
  } else if (selectedObj && selectedObj.self) {
    title = selectedObj.name;
    detail = 'this ship';
  }

  const chosenPort =
    (selectedObj && portChoice[selectedObj.id]) ||
    (ports.length ? ports[0].ref : undefined);
  const portOptions = ports.map((p) => ({
    displayText: p.in_use ? `${p.name} (in use)` : p.name,
    value: p.ref,
  }));
  const chosenPortEntry = portOptions.find((p) => p.value === chosenPort);

  const plotDisabled = !canTarget || !inRange || (!traveling && !ready);
  const plotLabel = traveling ? 'Reroute' : 'Plot course';

  return (
    <Section mt={1}>
      {canDropOut && (
        <Button
          fluid
          mb={1}
          icon="hand"
          color="average"
          textAlign="center"
          onClick={() => act('overmap_abort')}
        >
          Drop out
        </Button>
      )}

      <Flex align="center">
        <Flex.Item grow>
          <Box bold>{title}</Box>
          <Box color="label" fontSize="0.9em">
            {detail}
          </Box>
        </Flex.Item>
        {eta !== null && (
          <Flex.Item>
            <Box bold fontSize="1.2em">
              {formatEta(eta)}
            </Box>
          </Flex.Item>
        )}
      </Flex>

      {!inRange && (
        <Box color="bad" mt={0.5}>
          Out of range ({overmap.range} u)
        </Box>
      )}

      {ports.length > 1 && (
        <Box mt={0.5}>
          <Dropdown
            width="100%"
            options={portOptions}
            selected={chosenPortEntry || null}
            displayText={chosenPortEntry?.displayText}
            onSelected={(value) =>
              selectedObj &&
              setPortChoice({ ...portChoice, [selectedObj.id]: value })
            }
          />
        </Box>
      )}

      {(selectedObj ? !selectedObj.self : selected === 'point') && (
        <Button
          fluid
          mt={1}
          textAlign="center"
          color={plotDisabled ? undefined : 'good'}
          disabled={plotDisabled || (traveling && !overmap.can_reroute)}
          onClick={() => act('overmap_plot', { port: chosenPort })}
        >
          {traveling && !overmap.can_reroute ? 'Underway' : plotLabel}
        </Button>
      )}
    </Section>
  );
};
