import {
  type MouseEvent as ReactMouseEvent,
  type ReactElement,
  useEffect,
  useRef,
  useState,
} from 'react';
import { Box, Button, Flex, Icon, Section } from 'tgui-core/components';

import { formatEta } from './StarMap';

// The bridge panel of a ship flown on engines, either side of the star map. To the left, what the ship has to fly on
// (HelmGauges: engines_payload() in code/modules/overmap/engines/ship.dm and the console's fuel tanks, helm_gauges.dm).
// To the right, the helm (HelmControls: helm_payload() in helm.dm): a compass ring to steer by, the master throttle
// with Full ahead and Ease to stop, the emergency brake and a throttle per kind of engine.

export type HelmKind = {
  kind: 'gas' | 'ion' | 'free';
  /** 0 to 100 */
  throttle: number;
};

export type HelmData = {
  mode: 'docked' | 'departing' | 'warm' | 'spooling' | 'stopped' | 'flying';
  /** Degrees clockwise from the top of the chart */
  heading: number;
  heading_goal: number;
  /** Degrees a second */
  turn_rate: number;
  turn_step: number;
  /** 0 to 100 */
  throttle: number;
  throttle_goal: number;
  /** Ramping toward the throttle set: Full ahead, or Ease to stop */
  ramping: number;
  /** Percent a second Full ahead and Ease to stop move the throttle */
  ramp_rate: number;
  kinds: HelmKind[];
  speed: number;
  top_speed: number;
  /** Bearing of the next waypoint, then the target; null with no course */
  chevron: number | null;
  in_range: number;
  eta_s: number | null;
  can_steer: number;
};

export type GaugeEngine = {
  name: string;
  kind: 'gas' | 'ion' | 'free';
  ok: number;
  /** Firing, Ready, or why it can't fire */
  status: string;
  /** 0 to 100; null for engines that can't be damaged */
  health: number | null;
};

export type GaugeCharge = {
  name: string;
  /** 0 to 100 */
  charge: number;
  /** 1 charging, -1 draining, 0 neither */
  trend: number;
};

export type FuelTank = {
  name: string;
  /** Id of its main gas, to colour its gauge by; null while it holds next to none */
  gas: string | null;
  /** kPa */
  pressure: number;
  /** Share of the most it has held, 0 to 1 */
  fill: number;
  /** At the throttle set; null when the engines aren't drawing it */
  minutes: number | null;
};

export type GaugesData = {
  thrust: number;
  mass: number;
  twr: number;
  min_twr: number;
  engines: GaugeEngine[];
  ion_banks: GaugeCharge[];
  smes: GaugeCharge[];
  fuel: FuelTank[];
};

type Act = (action: string, params?: object) => void;

const KIND_NAMES = { gas: 'Gas', ion: 'Ion', free: 'Stock' };

/** Ships on stock engines alone burn no fuel and have no kinds of engine to throttle apart */
const stockOnly = (helm: HelmData) =>
  helm.kinds.length > 0 && helm.kinds.every((k) => k.kind === 'free');
const MODE_NAMES = {
  docked: 'Docked',
  departing: 'Lining up',
  warm: 'Engines warm',
  spooling: 'Spooling up',
  stopped: 'Stopped',
  flying: 'Under way',
};

const COLOR_RING = '#5a6b7d';
const COLOR_TICK = '#8193a6';
const COLOR_SHIP = '#5fe08a';
const COLOR_GOAL = '#ffffff';
const COLOR_CHEVRON = '#e0c060';
const COLOR_IN_RANGE = '#5fe08a';

const COMPASS_PX = 150;
const RING_R = 56;

const normalize = (b: number) => ((b % 360) + 360) % 360;
/** Shortest turn from one bearing to another: negative to port */
const turnAngle = (from: number, to: number) => {
  const t = normalize(to - from);
  return t > 180 ? t - 360 : t;
};
const pad3 = (b: number) =>
  String(Math.round(normalize(b)) % 360).padStart(3, '0');
/** A point on the ring's circle, `r` out from the centre, at bearing `b` */
const polar = (b: number, r: number) => {
  const rad = (b * Math.PI) / 180;
  return {
    x: COMPASS_PX / 2 + Math.sin(rad) * r,
    y: COMPASS_PX / 2 - Math.cos(rad) * r,
  };
};

/**
 * The heading the compass shows: it turns toward the goal at the ship's turn rate between updates from the server,
 * so the ring moves smoothly while the chart ticks.
 */
const useShownHeading = (heading: number, goal: number, rate: number) => {
  const [shown, setShown] = useState(heading);
  const base = useRef({ heading, time: performance.now() });
  useEffect(() => {
    base.current = { heading, time: performance.now() };
    setShown(heading);
  }, [heading]);
  useEffect(() => {
    let frame = 0;
    const step = () => {
      const { heading: from, time } = base.current;
      const turn = turnAngle(from, goal);
      const most = (rate * (performance.now() - time)) / 1000;
      if (Math.abs(turn) <= most) {
        setShown(goal);
        return;
      }
      setShown(normalize(from + Math.sign(turn) * most));
      frame = requestAnimationFrame(step);
    };
    frame = requestAnimationFrame(step);
    return () => cancelAnimationFrame(frame);
  }, [heading, goal, rate]);
  return shown;
};

/** Drag on the ring to set a heading. It's sent when the mouse is let go. */
const Compass = (props: { helm: HelmData; act: Act }) => {
  const { helm, act } = props;
  const [dragGoal, setDragGoal] = useState<number | null>(null);
  const svg = useRef<SVGSVGElement>(null);
  const goal = dragGoal ?? helm.heading_goal;
  const shown = useShownHeading(
    helm.heading,
    helm.heading_goal,
    helm.turn_rate,
  );

  const bearingAt = (clientX: number, clientY: number) => {
    const rect = svg.current?.getBoundingClientRect();
    if (!rect) {
      return null;
    }
    const dx = clientX - (rect.left + rect.width / 2);
    const dy = clientY - (rect.top + rect.height / 2);
    if (!dx && !dy) {
      return null;
    }
    return normalize((Math.atan2(dx, -dy) * 180) / Math.PI);
  };

  const onMouseDown = (e: ReactMouseEvent<SVGSVGElement>) => {
    if (e.button !== 0 || !helm.can_steer) {
      return;
    }
    e.preventDefault();
    let last = bearingAt(e.clientX, e.clientY);
    setDragGoal(last);
    const onMove = (ev: MouseEvent) => {
      const b = bearingAt(ev.clientX, ev.clientY);
      if (b !== null) {
        last = b;
        setDragGoal(b);
      }
    };
    const onUp = () => {
      window.removeEventListener('mousemove', onMove);
      window.removeEventListener('mouseup', onUp);
      if (last !== null) {
        act('helm_heading', { bearing: Math.round(last) });
      }
      setDragGoal(null);
    };
    window.addEventListener('mousemove', onMove);
    window.addEventListener('mouseup', onUp);
  };

  const ticks: ReactElement[] = [];
  for (let b = 0; b < 360; b += 10) {
    const major = b % 30 === 0;
    const a = polar(b, RING_R);
    const c = polar(b, RING_R - (major ? 8 : 4));
    ticks.push(
      <line
        key={b}
        x1={a.x}
        y1={a.y}
        x2={c.x}
        y2={c.y}
        stroke={COLOR_TICK}
        strokeWidth={major ? 2 : 1}
      />,
    );
  }
  const labels = [0, 90, 180, 270].map((b) => {
    const p = polar(b, RING_R - 17);
    return (
      <text
        key={b}
        x={p.x}
        y={p.y + 4}
        textAnchor="middle"
        fontSize="10"
        fill={COLOR_TICK}
      >
        {pad3(b)}
      </text>
    );
  });

  // Marker just outside the ring pointing in at bearing b
  const outerMarker = (b: number, size: number) => {
    const tip = polar(b, RING_R + 2);
    const l = polar(b - size, RING_R + 2 + size * 0.9);
    const r = polar(b + size, RING_R + 2 + size * 0.9);
    return `${tip.x},${tip.y} ${l.x},${l.y} ${r.x},${r.y}`;
  };

  const nose = polar(shown, 24);
  const tailL = polar(shown + 145, 16);
  const tailR = polar(shown - 145, 16);
  const notch = polar(shown + 180, 8);
  const chevronColor = helm.in_range ? COLOR_IN_RANGE : COLOR_CHEVRON;

  return (
    <svg
      ref={svg}
      width={COMPASS_PX}
      height={COMPASS_PX}
      style={{ cursor: helm.can_steer ? 'crosshair' : 'default' }}
      onMouseDown={onMouseDown}
    >
      <circle
        cx={COMPASS_PX / 2}
        cy={COMPASS_PX / 2}
        r={RING_R}
        fill="rgba(0, 0, 0, 0.35)"
        stroke={COLOR_RING}
        strokeWidth={2}
      />
      {ticks}
      {labels}
      {helm.chevron !== null && (
        <polygon
          points={outerMarker(helm.chevron, 9)}
          fill={chevronColor}
          stroke="#000"
          strokeWidth={0.5}
        />
      )}
      {Math.abs(turnAngle(shown, goal)) > 0.5 && (
        <polygon
          points={outerMarker(goal, 6)}
          fill="none"
          stroke={COLOR_GOAL}
          strokeWidth={1.5}
        />
      )}
      <line
        x1={COMPASS_PX / 2}
        y1={COMPASS_PX / 2}
        x2={polar(goal, RING_R - 2).x}
        y2={polar(goal, RING_R - 2).y}
        stroke={COLOR_GOAL}
        strokeWidth={1}
        strokeDasharray="3 3"
        opacity={0.5}
      />
      <polygon
        points={`${nose.x},${nose.y} ${tailL.x},${tailL.y} ${notch.x},${notch.y} ${tailR.x},${tailR.y}`}
        fill={COLOR_SHIP}
        stroke="#000"
        strokeWidth={1}
      />
    </svg>
  );
};

/** A lever from 0 to 100%. Drag or click to set it; it's sent when the mouse is let go. */
const Lever = (props: {
  /** Where the lever is set */
  value: number;
  /** What the engines are at, if it differs, like while ramping */
  actual?: number;
  vertical?: boolean;
  length: number;
  disabled?: boolean;
  snap?: number;
  onSet: (value: number) => void;
}) => {
  const { value, actual, vertical, length, disabled, snap = 5, onSet } = props;
  const [drag, setDrag] = useState<number | null>(null);
  const track = useRef<HTMLDivElement>(null);
  const shown = drag ?? value;
  const thickness = vertical ? 26 : 14;

  const valueAt = (clientX: number, clientY: number) => {
    const rect = track.current?.getBoundingClientRect();
    if (!rect) {
      return null;
    }
    const share = vertical
      ? (rect.bottom - clientY) / rect.height
      : (clientX - rect.left) / rect.width;
    const v = Math.min(100, Math.max(0, share * 100));
    return Math.round(v / snap) * snap;
  };

  const onMouseDown = (e: ReactMouseEvent<HTMLDivElement>) => {
    if (e.button !== 0 || disabled) {
      return;
    }
    e.preventDefault();
    let last = valueAt(e.clientX, e.clientY);
    setDrag(last);
    const onMove = (ev: MouseEvent) => {
      const v = valueAt(ev.clientX, ev.clientY);
      if (v !== null) {
        last = v;
        setDrag(v);
      }
    };
    const onUp = () => {
      window.removeEventListener('mousemove', onMove);
      window.removeEventListener('mouseup', onUp);
      if (last !== null) {
        onSet(last);
      }
      setDrag(null);
    };
    window.addEventListener('mousemove', onMove);
    window.addEventListener('mouseup', onUp);
  };

  const fill = actual ?? shown;
  const handle = 6;
  return (
    <div
      ref={track}
      onMouseDown={onMouseDown}
      style={{
        position: 'relative',
        width: vertical ? `${thickness}px` : `${length}px`,
        height: vertical ? `${length}px` : `${thickness}px`,
        background: 'rgba(0, 0, 0, 0.4)',
        border: '1px solid #4a5868',
        cursor: disabled ? 'default' : 'pointer',
        opacity: disabled ? 0.6 : 1,
      }}
    >
      <div
        style={{
          position: 'absolute',
          left: 0,
          bottom: 0,
          width: vertical ? '100%' : `${fill}%`,
          height: vertical ? `${fill}%` : '100%',
          background: fill > 0 ? '#3d7a52' : 'transparent',
        }}
      />
      <div
        style={{
          position: 'absolute',
          background: '#d8e0e8',
          border: '1px solid #000',
          ...(vertical
            ? {
                left: '-4px',
                right: '-4px',
                height: `${handle}px`,
                bottom: `calc(${shown}% - ${handle / 2}px)`,
              }
            : {
                top: '-3px',
                bottom: '-3px',
                width: `${handle}px`,
                left: `calc(${shown}% - ${handle / 2}px)`,
              }),
        }}
      />
    </div>
  );
};

const COLOR_TRACK = '#0b1015';
const COLOR_SPEED = '#4f8fcf';
const COLOR_LOW = '#f29a29';
const COLOR_ION = '#b59cff';
const COLOR_SMES = '#f2c94c';
const COLOR_GAS = '#9aa8b8';
const GAS_COLORS: Record<string, string> = {
  plasma: '#e07ad6',
  oxygen: '#6fb3ff',
};
/** Below this share a reserve's ring and number turn orange */
const LOW_SHARE = 0.25;

const clamp01 = (n: number) => Math.max(0, Math.min(1, n));

const SPEED_ARC = 'M20 80 A60 60 0 0 1 140 80';

/** A half dial of the speed against the top speed at the throttle set */
const SpeedArc = (props: { speed: number; top: number }) => {
  const { speed, top } = props;
  const share = top > 0 ? clamp01(speed / top) : 0;
  return (
    <div
      title={`Speed: ${speed.toFixed(2)} of ${top.toFixed(2)} u/s`}
      style={{ position: 'relative', width: '144px', flex: 'none' }}
    >
      <svg viewBox="0 0 160 92" width={144} height={83}>
        <path
          d={SPEED_ARC}
          fill="none"
          stroke={COLOR_TRACK}
          strokeWidth={10}
          strokeLinecap="round"
        />
        {share > 0 && (
          <path
            d={SPEED_ARC}
            fill="none"
            stroke={COLOR_SPEED}
            strokeWidth={10}
            strokeLinecap="round"
            pathLength={100}
            strokeDasharray={`${share * 100} 100`}
          />
        )}
      </svg>
      <div
        style={{
          position: 'absolute',
          left: 0,
          right: 0,
          top: '36px',
          textAlign: 'center',
        }}
      >
        <Box bold fontSize="1.8em">
          {speed.toFixed(2)}
        </Box>
        <Box color="label" fontSize="0.85em">
          u/s
        </Box>
      </div>
    </div>
  );
};

/** One of the small readouts beside the speed dial: an icon and a number */
const StatChip = (props: {
  icon: string;
  value: string;
  tooltip: string;
  color?: string;
  note?: string;
  warn?: boolean;
}) => {
  const { icon, value, tooltip, color, note, warn } = props;
  return (
    <div
      title={tooltip}
      style={{
        display: 'flex',
        alignItems: 'center',
        gap: '6px',
        padding: '4px 7px',
        background: '#0e151d',
        border: `1px solid ${warn ? '#8a5a1c' : '#233243'}`,
      }}
    >
      <Icon
        name={icon}
        color={color || 'label'}
        width="16px"
        textAlign="center"
      />
      <Box bold color={color} nowrap>
        {value}
      </Box>
      {!!note && (
        <Box fontSize="0.85em" color={color} nowrap>
          {note}
        </Box>
      )}
    </div>
  );
};

/** A ring filled to `share` (0 to 1) round an icon */
const Ring = (props: { share: number; color: string; icon: string }) => {
  const pct = clamp01(props.share) * 100;
  return (
    <div
      style={{
        position: 'relative',
        width: '40px',
        height: '40px',
        flex: 'none',
      }}
    >
      <svg viewBox="0 0 44 44" width={40} height={40}>
        <circle
          cx={22}
          cy={22}
          r={18}
          fill="none"
          stroke={COLOR_TRACK}
          strokeWidth={4}
        />
        {pct > 0 && (
          <circle
            cx={22}
            cy={22}
            r={18}
            fill="none"
            stroke={props.color}
            strokeWidth={4}
            pathLength={100}
            strokeDasharray={`${pct} 100`}
            transform="rotate(-90 22 22)"
          />
        )}
      </svg>
      <div
        style={{
          position: 'absolute',
          inset: 0,
          display: 'flex',
          alignItems: 'center',
          justifyContent: 'center',
        }}
      >
        <Icon name={props.icon} color={props.color} />
      </div>
    </div>
  );
};

/** A ring with its reading and name beside it. The ring keeps its colour; it turns orange when running low. */
const Reserve = (props: {
  share: number;
  color: string;
  icon: string;
  value: string;
  trend?: number;
  label: string;
  tooltip: string;
}) => {
  const { share, color, icon, value, trend, label, tooltip } = props;
  const low = share < LOW_SHARE;
  return (
    <div
      title={tooltip}
      style={{ display: 'flex', alignItems: 'center', gap: '7px', minWidth: 0 }}
    >
      <Ring share={share} color={low ? COLOR_LOW : color} icon={icon} />
      <div style={{ minWidth: 0 }}>
        <Flex align="center">
          <Box bold nowrap color={low ? 'average' : undefined}>
            {value}
          </Box>
          {trend !== undefined && (
            <Box ml={0.3}>
              <Trend trend={trend} />
            </Box>
          )}
        </Flex>
        <Box
          color="label"
          fontSize="0.8em"
          nowrap
          style={{
            overflow: 'hidden',
            textOverflow: 'ellipsis',
            textTransform: 'uppercase',
            letterSpacing: '0.05em',
          }}
        >
          {label}
        </Box>
      </div>
    </div>
  );
};

const Trend = (props: { trend: number }) => {
  if (props.trend > 0) {
    return <Box color="good">▲</Box>;
  }
  return <Box color="label">{props.trend < 0 ? '▼' : '–'}</Box>;
};

const TREND_WORDS = { '1': ', charging', '-1': ', draining', '0': '' };

/** Banks of one kind share a ring: their average charge, which way they're going on the whole, and each in the tooltip */
const ChargeReserve = (props: {
  rows: GaugeCharge[];
  kind: string;
  color: string;
  icon: string;
}) => {
  const { rows, kind, color, icon } = props;
  const charge = Math.round(
    rows.reduce((sum, r) => sum + r.charge, 0) / rows.length,
  );
  const trend = Math.sign(rows.reduce((sum, r) => sum + r.trend, 0));
  return (
    <Reserve
      share={charge / 100}
      color={color}
      icon={icon}
      value={`${charge}%`}
      trend={trend}
      label={rows.length > 1 ? `${kind} ×${rows.length}` : rows[0].name}
      tooltip={rows
        .map((r) => `${r.name}: ${r.charge}%${TREND_WORDS[r.trend] || ''}`)
        .join('\n')}
    />
  );
};

const FuelReserve = (props: { tank: FuelTank }) => {
  const { tank } = props;
  const pressure = `${tank.pressure.toLocaleString()} kPa`;
  const minutes = tank.minutes !== null ? `${tank.minutes} min` : null;
  return (
    <Reserve
      share={tank.fill}
      color={(tank.gas && GAS_COLORS[tank.gas]) || COLOR_GAS}
      icon="gas-pump"
      value={minutes || pressure}
      label={tank.name.replace(/ tank$/, '')}
      tooltip={`${tank.name}: ${pressure}${minutes ? `, ${minutes} left` : ''}`}
    />
  );
};

const statusColor = (engine: GaugeEngine) => {
  if (engine.status === 'Firing') {
    return 'good';
  }
  if (engine.ok) {
    return undefined;
  }
  return engine.status === 'Broken' ? 'bad' : 'average';
};

const healthColor = (health: number) => {
  if (health < 30) {
    return 'bad';
  }
  return health < 75 ? 'average' : undefined;
};

/** The left of the panel: how the ship is flying, and what it has to fly on */
export const HelmGauges = (props: { helm: HelmData; gauges: GaugesData }) => {
  const { helm, gauges } = props;
  const flying = helm.mode === 'flying';
  let eta = '-';
  if (helm.in_range) {
    eta = 'In range';
  } else if (helm.eta_s !== null) {
    eta = formatEta(helm.eta_s);
  }
  const lowTwr = gauges.twr < gauges.min_twr;
  // Ships on stock engines alone burn no fuel
  const fuel = !stockOnly(helm);
  return (
    <>
      <Section title="Flight">
        <div style={{ display: 'flex', alignItems: 'center', gap: '8px' }}>
          <SpeedArc speed={flying ? helm.speed : 0} top={helm.top_speed} />
          <div
            style={{
              display: 'flex',
              flexDirection: 'column',
              gap: '5px',
              flex: 1,
              minWidth: 0,
            }}
          >
            <StatChip
              icon="clock"
              value={eta}
              color={helm.in_range ? 'good' : undefined}
              tooltip="Time to arrival"
            />
            <StatChip icon="fire" value={`${gauges.thrust}`} tooltip="Thrust" />
            <StatChip
              icon="arrow-up-long"
              value={gauges.twr.toFixed(2)}
              color={lowTwr ? 'average' : undefined}
              note={lowTwr ? 'low' : undefined}
              warn={lowTwr}
              tooltip={
                lowTwr
                  ? `Thrust to weight: needs ${gauges.min_twr} to land on or lift off a planet`
                  : 'Thrust to weight'
              }
            />
          </div>
        </div>
      </Section>

      {(fuel || gauges.ion_banks.length > 0 || gauges.smes.length > 0) && (
        <Section title="Reserves">
          {fuel && !gauges.fuel.length && (
            <Box color="label" mb={1}>
              No tank sensors linked
            </Box>
          )}
          <div
            style={{
              display: 'grid',
              gridTemplateColumns: 'repeat(2, minmax(0, 1fr))',
              gap: '12px 10px',
            }}
          >
            {fuel &&
              gauges.fuel.map((tank, i) => <FuelReserve key={i} tank={tank} />)}
            {gauges.ion_banks.length > 0 && (
              <ChargeReserve
                rows={gauges.ion_banks}
                kind="Ion"
                color={COLOR_ION}
                icon="bolt"
              />
            )}
            {gauges.smes.length > 0 && (
              <ChargeReserve
                rows={gauges.smes}
                kind="SMES"
                color={COLOR_SMES}
                icon="car-battery"
              />
            )}
          </div>
        </Section>
      )}

      <Section title="Engines">
        {gauges.engines.length ? (
          <div
            style={{
              display: 'grid',
              gridTemplateColumns: '84px 1fr 44px',
              gap: '6px 8px',
              alignItems: 'center',
            }}
          >
            <Box color="label">Engine</Box>
            <Box color="label">Status</Box>
            <Box color="label" textAlign="right">
              Health
            </Box>
            {gauges.engines.map((engine) => [
              <Box key={`${engine.name}-n`} nowrap>
                {engine.name}
              </Box>,
              <Box
                key={`${engine.name}-s`}
                fontSize="0.9em"
                color={statusColor(engine)}
              >
                {engine.status}
              </Box>,
              <Box
                key={`${engine.name}-h`}
                bold
                textAlign="right"
                color={
                  engine.health !== null ? healthColor(engine.health) : 'label'
                }
              >
                {engine.health !== null ? `${engine.health}%` : '–'}
              </Box>,
            ])}
          </div>
        ) : (
          <Box color="bad">No engines aboard</Box>
        )}
      </Section>
    </>
  );
};

/** The emergency brake: a big red button in a hazard-striped frame */
const EmergencyBrake = (props: { disabled: boolean; onClick: () => void }) => {
  const { disabled, onClick } = props;
  return (
    <div
      style={{
        height: '100%',
        boxSizing: 'border-box',
        padding: '5px',
        background:
          'repeating-linear-gradient(45deg, #e8b30c 0 9px, #15191e 9px 18px)',
        opacity: disabled ? 0.5 : 1,
      }}
    >
      <div
        role="button"
        title="Full stop now. Jolts the crew."
        onClick={disabled ? undefined : onClick}
        style={{
          height: '100%',
          boxSizing: 'border-box',
          background: '#c61f1f',
          border: '2px solid #7d1212',
          color: '#fff',
          fontWeight: 'bold',
          fontSize: '15px',
          lineHeight: 1.3,
          textAlign: 'center',
          cursor: disabled ? 'default' : 'pointer',
          display: 'flex',
          flexDirection: 'column',
          alignItems: 'center',
          justifyContent: 'center',
          gap: '10px',
          userSelect: 'none',
        }}
      >
        <svg
          width="40"
          height="40"
          viewBox="0 0 24 24"
          fill="none"
          stroke="#fff"
          strokeWidth="2"
          aria-hidden="true"
        >
          <path d="M8 2h8l6 6v8l-6 6H8l-6-6V8z" />
          <path d="M8 9.5v5M12 8v8M16 9.5v5" />
        </svg>
        <span>
          EMERGENCY
          <br />
          BRAKE
        </span>
      </div>
    </div>
  );
};

const LEVER_PX = 200;

/** The right of the panel: the compass, then the throttle and brakes */
export const HelmControls = (props: { helm: HelmData; act: Act }) => {
  const { helm, act } = props;
  const locked = !helm.can_steer;
  const flying = helm.mode === 'flying';
  const turn = (side: number) => act('helm_turn', { side });
  // Offered only while the helm is set off the chevron
  const lineUp =
    helm.chevron !== null &&
    !helm.in_range &&
    Math.abs(turnAngle(helm.heading_goal, helm.chevron)) > 1;
  const ramping = !!helm.ramping && helm.throttle !== helm.throttle_goal;

  return (
    <>
      <Section
        title="Helm"
        buttons={
          <Box inline color={locked ? 'bad' : 'label'}>
            {locked ? 'Bridge access needed' : MODE_NAMES[helm.mode]}
          </Box>
        }
      >
        <Flex align="center" justify="space-between">
          <Flex.Item>
            <Button
              icon="rotate-left"
              fontSize="1.3em"
              disabled={locked}
              tooltip={`Port ${helm.turn_step}°`}
              onClick={() => turn(-1)}
            />
          </Flex.Item>
          <Flex.Item>
            <Compass helm={helm} act={act} />
          </Flex.Item>
          <Flex.Item>
            <Button
              icon="rotate-right"
              fontSize="1.3em"
              disabled={locked}
              tooltip={`Starboard ${helm.turn_step}°`}
              onClick={() => turn(1)}
            />
          </Flex.Item>
        </Flex>
        <Flex align="center" mt={0.5}>
          <Flex.Item grow basis={0} textAlign="center" bold fontSize="1.3em">
            {pad3(helm.heading)}°
          </Flex.Item>
          {lineUp && (
            <Flex.Item>
              <Button
                icon="location-arrow"
                disabled={locked}
                tooltip="Steer for the chevron"
                onClick={() =>
                  act('helm_heading', {
                    bearing: Math.round(helm.chevron ?? 0),
                  })
                }
              >
                Line up {pad3(helm.chevron ?? 0)}°
              </Button>
            </Flex.Item>
          )}
        </Flex>
      </Section>

      <Section
        title="Throttle"
        buttons={
          <Box inline bold color={ramping ? 'average' : undefined}>
            {ramping
              ? `${Math.round(helm.throttle)}% → ${Math.round(helm.throttle_goal)}%`
              : `${Math.round(helm.throttle_goal)}%`}
          </Box>
        }
      >
        <Flex>
          <Flex.Item basis="130px" shrink={0}>
            <Button
              fluid
              icon="angles-up"
              textAlign="center"
              disabled={locked}
              tooltip={`To 100% at ${helm.ramp_rate}%/s. No jolt.`}
              onClick={() => act('helm_full_ahead')}
            >
              Full ahead
            </Button>
            <Flex justify="center" my={0.75}>
              <Flex.Item mr={0.75}>
                <Flex
                  direction="column"
                  justify="space-between"
                  height={`${LEVER_PX}px`}
                  color="label"
                  fontSize="0.85em"
                >
                  {[100, 75, 50, 25, 0].map((v) => (
                    <Flex.Item key={v}>{v}</Flex.Item>
                  ))}
                </Flex>
              </Flex.Item>
              <Flex.Item>
                <Lever
                  vertical
                  length={LEVER_PX}
                  value={helm.throttle_goal}
                  actual={flying ? helm.throttle : undefined}
                  disabled={locked}
                  onSet={(value) => act('helm_throttle', { value })}
                />
              </Flex.Item>
            </Flex>
            <Button
              fluid
              icon="angles-down"
              textAlign="center"
              disabled={locked}
              tooltip={`To 0% at ${helm.ramp_rate}%/s. No jolt.`}
              onClick={() => act('helm_slow_brake')}
            >
              Ease to stop
            </Button>
          </Flex.Item>
          <Flex.Item grow basis={0} ml={1}>
            <EmergencyBrake
              disabled={locked}
              onClick={() => act('helm_brake')}
            />
          </Flex.Item>
        </Flex>

        {helm.kinds.length > 0 && !stockOnly(helm) && (
          <Box mt={1}>
            {helm.kinds.map((k) => (
              <Flex key={k.kind} align="center" mb={0.5}>
                <Flex.Item basis="40px" color="label">
                  {KIND_NAMES[k.kind]}
                </Flex.Item>
                <Flex.Item grow basis={0}>
                  <Lever
                    length={200}
                    value={k.throttle}
                    disabled={locked}
                    onSet={(value) =>
                      act('helm_kind_throttle', { kind: k.kind, value })
                    }
                  />
                </Flex.Item>
                <Flex.Item ml={1} basis="40px" textAlign="right" bold>
                  {k.throttle}%
                </Flex.Item>
              </Flex>
            ))}
          </Box>
        )}
      </Section>
    </>
  );
};
