import {
  type MouseEvent as ReactMouseEvent,
  type ReactElement,
  useEffect,
  useRef,
  useState,
} from 'react';
import { Box, Button, Flex, Section } from 'tgui-core/components';

import { formatEta } from './StarMap';

// The helm of a ship flown on engines: a compass ring to steer by, the master throttle, a throttle per kind of engine
// and the brakes. Data comes from helm_payload() in code/modules/overmap/engines/helm.dm.

export type HelmKind = {
  kind: 'gas' | 'ion' | 'free';
  /** 0 to 100 */
  throttle: number;
};

export type HelmData = {
  mode: 'docked' | 'departing' | 'spooling' | 'stopped' | 'flying';
  /** Degrees clockwise from the top of the chart */
  heading: number;
  heading_goal: number;
  /** Degrees a second */
  turn_rate: number;
  turn_step: number;
  /** 0 to 100 */
  throttle: number;
  throttle_goal: number;
  smooth: number;
  ramping: number;
  /** Percent a second the slow brake and smooth changes move the throttle */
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

type Act = (action: string, params?: object) => void;

const KIND_NAMES = { gas: 'Gas', ion: 'Ion', free: 'Stock' };
const MODE_NAMES = {
  docked: 'Docked',
  departing: 'Lining up',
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

export const HelmPanel = (props: { helm: HelmData; act: Act }) => {
  const { helm, act } = props;
  const locked = !helm.can_steer;
  const flying = helm.mode === 'flying';
  const turn = (side: number) => act('helm_turn', { side });
  // Offered only while the helm is set off the chevron
  const lineUp =
    helm.chevron !== null &&
    !helm.in_range &&
    Math.abs(turnAngle(helm.heading_goal, helm.chevron)) > 1;

  return (
    <Section
      title="Helm"
      buttons={
        <Box inline color={locked ? 'bad' : 'label'}>
          {locked ? 'Bridge access needed' : MODE_NAMES[helm.mode]}
        </Box>
      }
    >
      <Flex align="stretch">
        <Flex.Item>
          <Compass helm={helm} act={act} />
          <Flex justify="space-between" mt={0.5}>
            <Button
              icon="rotate-left"
              disabled={locked}
              tooltip={`Port ${helm.turn_step}°`}
              onClick={() => turn(-1)}
            />
            <Box bold fontSize="1.1em" mt={0.3}>
              {pad3(helm.heading)}°
            </Box>
            <Button
              icon="rotate-right"
              disabled={locked}
              tooltip={`Starboard ${helm.turn_step}°`}
              onClick={() => turn(1)}
            />
          </Flex>
          {lineUp && (
            <Button
              fluid
              mt={0.5}
              icon="location-arrow"
              disabled={locked}
              tooltip="Steer for the chevron"
              onClick={() =>
                act('helm_heading', { bearing: Math.round(helm.chevron ?? 0) })
              }
            >
              Line up {pad3(helm.chevron ?? 0)}°
            </Button>
          )}
        </Flex.Item>

        <Flex.Item mx={2} textAlign="center">
          <Box color="label" mb={0.5}>
            Throttle
          </Box>
          <Flex justify="center">
            <Lever
              vertical
              length={150}
              value={helm.throttle_goal}
              actual={flying ? helm.throttle : undefined}
              disabled={locked}
              onSet={(value) => act('helm_throttle', { value })}
            />
          </Flex>
          <Box bold mt={0.5}>
            {Math.round(helm.throttle_goal)}%
          </Box>
          {flying && !!helm.ramping && (
            <Box color="average" fontSize="0.9em">
              {Math.round(helm.throttle)}%
            </Box>
          )}
        </Flex.Item>

        <Flex.Item grow basis={0}>
          <Flex>
            <Flex.Item grow basis={0}>
              <Box color="label">Speed</Box>
              <Box bold fontSize="1.4em">
                {flying ? helm.speed.toFixed(2) : '-'}
              </Box>
              <Box color="label" fontSize="0.9em">
                of {helm.top_speed.toFixed(2)} u/s
              </Box>
            </Flex.Item>
            <Flex.Item grow basis={0}>
              <Box color="label">ETA</Box>
              <Box
                bold
                fontSize="1.4em"
                color={helm.in_range ? 'good' : undefined}
              >
                {helm.in_range
                  ? 'In range'
                  : helm.eta_s !== null
                    ? formatEta(helm.eta_s)
                    : '-'}
              </Box>
              <Box color="label" fontSize="0.9em">
                {helm.in_range ? 'Stop to arrive' : 'On the chevron'}
              </Box>
            </Flex.Item>
          </Flex>

          {helm.kinds.length > 0 && (
            <Box mt={1}>
              {helm.kinds.map((k) => (
                <Flex key={k.kind} align="center" mb={0.5}>
                  <Flex.Item basis="44px" color="label">
                    {KIND_NAMES[k.kind]}
                  </Flex.Item>
                  <Flex.Item>
                    <Lever
                      length={140}
                      value={k.throttle}
                      disabled={locked}
                      onSet={(value) =>
                        act('helm_kind_throttle', { kind: k.kind, value })
                      }
                    />
                  </Flex.Item>
                  <Flex.Item ml={1} basis="36px" textAlign="right">
                    {k.throttle}%
                  </Flex.Item>
                </Flex>
              ))}
            </Box>
          )}

          <Flex mt={1}>
            <Flex.Item grow basis={0} mr={0.5}>
              <Button
                fluid
                icon="hand"
                color="bad"
                disabled={locked}
                tooltip="Full stop now. Jolts the crew."
                onClick={() => act('helm_brake')}
              >
                Brake
              </Button>
            </Flex.Item>
            <Flex.Item grow basis={0} mr={0.5}>
              <Button
                fluid
                icon="angles-down"
                color="average"
                disabled={locked}
                tooltip={`To 0% at ${helm.ramp_rate}%/s. No jolt.`}
                onClick={() => act('helm_slow_brake')}
              >
                Slow brake
              </Button>
            </Flex.Item>
            <Flex.Item grow basis={0}>
              <Button.Checkbox
                fluid
                checked={!!helm.smooth}
                disabled={locked}
                tooltip={`Throttle changes ramp at ${helm.ramp_rate}%/s. No jolt.`}
                onClick={() => act('helm_smooth')}
              >
                Smooth
              </Button.Checkbox>
            </Flex.Item>
          </Flex>
        </Flex.Item>
      </Flex>
    </Section>
  );
};
