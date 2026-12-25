import type { ReactNode } from 'react';
import { useEffect, useState } from 'react';
import {
  Box,
  Button,
  Collapsible,
  Dropdown,
  Flex,
  Input,
  LabeledList,
  Modal,
  NumberInput,
  ProgressBar,
  Section,
  Stack,
} from 'tgui-core/components';

import { useBackend } from '../backend';
import { Window } from '../layouts';
import {
  type GaugesData,
  HelmControls,
  type HelmData,
  HelmGauges,
} from './common/Helm';
import { type MapPick, type OvermapData, StarMap } from './common/StarMap';

type Destination = {
  ref: string;
  name: string;
  in_use: number;
  kind: 'shuttle' | 'all' | 'disk' | 'procedural';
  procgen_key?: string;
  category: string;
};

const CATEGORY_ORDER = [
  'Space',
  'Planets',
  'Parking',
  'Restricted',
  'Transit',
  'Other',
];

type FreemoveCoords = {
  x: number;
  y: number;
  z: number;
  rot: number;
};

type DiskData = {
  present: number;
  header: string;
  kind: 'standard' | 'freemove' | 'procedural' | 'none';
  destination_name: string | null;
  compatible: number;
  freemove: FreemoveCoords | null;
  procedural: { name: string; kind: 'planet' | 'encounter' } | null;
  procedural_error: number;
};

type AdminData = {
  visible: number;
  allow_selecting_all: number;
  allow_silicons: number;
};

type DockRequest = {
  ref: string;
  is_initiator: number;
  other_name: string;
  secs_left: number;
  timeout_seconds: number;
  /** Where it asks to meet, for a rendezvous request */
  rendezvous: { x: number; y: number } | null;
};

/** An agreed rendezvous */
type DockMeeting = {
  ref: string;
  is_initiator: number;
  other_name: string;
  x: number;
  y: number;
  /** From us to the point, on the overmap */
  distance: number | null;
  /** Both stopped close enough to dock now */
  in_range: number;
};

type DockTarget = {
  ref: string;
  name: string;
  /** Chart units away; null off the overmap */
  distance: number | null;
  /** Close enough to dock now; farther, it has to be met at a rendezvous */
  in_range: number;
  moving: number;
  /** Answering another request */
  busy: number;
  /** Both ships can stop in deep space, so they can meet */
  can_meet: number;
};

type Progress = {
  phase:
    | 'ready'
    | 'warmup'
    /** Engines warm, holding until the helm throttles up */
    | 'warm'
    | 'transit'
    | 'cooldown'
    | 'lockdown'
    | 'unlinked'
    | 'no_shuttle';
  label: string;
  value: number;
  remaining_s: number | null;
};

type Data = {
  shuttle_name: string | null;
  /** Area name of the port the shuttle is at, null if unknown */
  location?: string | null;
  no_shuttle: number;
  status: Progress['phase'];
  lockdown: { active: number; reason: string | null };
  in_transit: { active: number; dest_name: string | null };
  progress: Progress;
  destinations: Destination[];
  selected_ref: string | null;
  procgen_selected: string | null;
  disk: DiskData;
  admin: AdminData;
  dock_enabled: number;
  dock_auto_accept: number;
  dock_request: DockRequest | null;
  dock_meeting?: DockMeeting | null;
  dock_links: string[];
  dock_targets: DockTarget[];
  theme: string;
  themes: string[];
  can_change_theme: number;
  overmap: OvermapData | null;
  /** Ships flown on engines: the left of the panel */
  engines: GaugesData | null;
  /** Ships flown on engines: the helm */
  helm: HelmData | null;
};

export const ShuttleControl = (props) => {
  const { act, data } = useBackend<Data>();
  const {
    shuttle_name,
    no_shuttle,
    status,
    destinations,
    selected_ref,
    procgen_selected,
    progress,
    disk,
    admin,
    theme,
    themes,
    can_change_theme,
    overmap,
    engines,
    helm,
  } = data;
  const showMap = !!overmap;
  // Lockdown and unlinked shuttles only show why, and the admin controls
  const operable =
    !no_shuttle && status !== 'lockdown' && status !== 'unlinked';
  // Ships flown on engines lay out in three columns around the star map
  const helmLayout = operable && showMap && !!helm && !!engines;
  // The ship we're picking a rendezvous point with on the map
  const [meetWith, setMeetWith] = useState<DockTarget | null>(null);
  const hasRequest = !!data.dock_request;
  useEffect(() => {
    if (hasRequest) {
      setMeetWith(null);
    }
  }, [hasRequest]);
  const mapPick: MapPick | undefined = meetWith
    ? {
        prompt: `Click a rendezvous point with ${meetWith.name}`,
        onPick: (x, y) => {
          act('dock_rendezvous_open', { ref: meetWith.ref, x, y });
          setMeetWith(null);
        },
        onCancel: () => setMeetWith(null),
      }
    : undefined;
  const moving =
    status === 'warmup' || status === 'warm' || status === 'transit';
  const showLocation =
    !no_shuttle &&
    (status === 'ready' ||
      status === 'warm' ||
      status === 'cooldown' ||
      status === 'lockdown');

  const consoleButtons = (
    <>
      {!!can_change_theme && themes && themes.length > 0 && (
        <Box inline mr={0.5} style={{ verticalAlign: 'middle' }}>
          <Dropdown
            width="130px"
            options={themes}
            selected={theme}
            onSelected={(value) => act('set_theme', { theme: value })}
          />
        </Box>
      )}
      <Button
        icon="satellite-dish"
        disabled={moving || status === 'unlinked'}
        onClick={() => act('scan')}
      >
        Scan
      </Button>
    </>
  );

  const statusBar = (
    <StatusBar
      progress={progress}
      location={showLocation ? (data.location ?? null) : undefined}
      buttons={showMap ? consoleButtons : undefined}
    />
  );

  const extras = (
    <>
      {!!disk.present && disk.kind === 'freemove' && (
        <Stack.Item>
          <FreemoveSection disk={disk} act={act} />
        </Stack.Item>
      )}

      {!!disk.present && (
        <Stack.Item>
          <DiskRow data={data} showSend={showMap} act={act} />
        </Stack.Item>
      )}
    </>
  );

  const adminControls = !no_shuttle && !!admin.visible && (
    <Stack.Item>
      <Collapsible title="Admin Controls" color="bad">
        <AdminPanel admin={admin} act={act} />
        {operable && showMap && !!admin.allow_selecting_all && (
          <Box mt={1}>
            <DestinationGrid
              destinations={destinations}
              selectedRef={selected_ref}
              procgenSelected={procgen_selected}
              act={act}
            />
            <Box mt={0.5}>
              <SendButton data={data} act={act} />
            </Box>
          </Box>
        )}
      </Collapsible>
    </Stack.Item>
  );

  if (helmLayout && overmap && helm && engines) {
    return (
      <Window
        title={shuttle_name || 'Shuttle Control'}
        width={1360}
        height={900}
        theme={theme}
      >
        <Window.Content>
          <Stack vertical fill>
            <Stack.Item>{statusBar}</Stack.Item>
            <Stack.Item grow>
              <Stack fill>
                <Stack.Item width="300px" shrink={0}>
                  <Box height="100%" style={{ overflowY: 'auto' }}>
                    <HelmGauges helm={helm} gauges={engines} />
                  </Box>
                </Stack.Item>
                <Stack.Item grow basis={0}>
                  <Stack vertical fill>
                    <Stack.Item grow>
                      <StarMap
                        overmap={overmap}
                        status={status}
                        act={act}
                        pick={mapPick}
                      />
                    </Stack.Item>
                    {extras}
                    {adminControls}
                  </Stack>
                </Stack.Item>
                <Stack.Item width="330px" shrink={0}>
                  <Box height="100%" style={{ overflowY: 'auto' }}>
                    <HelmControls helm={helm} act={act} />
                    <DockingPanel data={data} act={act} onMeet={setMeetWith} />
                  </Box>
                </Stack.Item>
              </Stack>
            </Stack.Item>
          </Stack>
        </Window.Content>
      </Window>
    );
  }

  return (
    <Window
      title={shuttle_name || 'Shuttle Control'}
      width={overmap ? 760 : 480}
      height={overmap ? 900 : 520}
      theme={theme}
    >
      <Window.Content>
        <Stack vertical fill>
          <Stack.Item>{statusBar}</Stack.Item>

          {!!no_shuttle && (
            <Stack.Item grow>
              <Section fill>
                <Box color="label" mb={1}>
                  No shuttle linked.
                </Box>
                <Button onClick={() => act('link_shuttle')}>
                  Link to a Shuttle
                </Button>
                {!!admin.visible && (
                  <Button ml={1} onClick={() => act('link_shuttle_admin')}>
                    Admin Link
                  </Button>
                )}
              </Section>
            </Stack.Item>
          )}

          {!no_shuttle && status === 'lockdown' && (
            <Stack.Item grow>
              <Section fill title="Lockdown">
                <Box color="bad" bold mb={1}>
                  This shuttle is locked down.
                </Box>
                {!!data.lockdown.reason && (
                  <Box color="label">{data.lockdown.reason}</Box>
                )}
              </Section>
            </Stack.Item>
          )}

          {!no_shuttle && status === 'unlinked' && (
            <Stack.Item grow>
              <Section fill>
                <Box color="bad" bold>
                  Unable to find {shuttle_name || 'shuttle'}.
                </Box>
                <Box color="label" mt={1}>
                  The linked shuttle has no associated area.
                </Box>
              </Section>
            </Stack.Item>
          )}

          {operable && (
            <>
              {showMap && overmap && (
                <Stack.Item grow>
                  <StarMap
                    overmap={overmap}
                    status={status}
                    act={act}
                    pick={mapPick}
                  />
                </Stack.Item>
              )}

              {!showMap && (
                <Stack.Item grow>
                  <Section
                    fill
                    scrollable
                    title="Destinations"
                    buttons={consoleButtons}
                  >
                    <DestinationGrid
                      destinations={destinations}
                      selectedRef={selected_ref}
                      procgenSelected={procgen_selected}
                      act={act}
                    />
                  </Section>
                </Stack.Item>
              )}

              {extras}

              <Stack.Item>
                <DockingPanel data={data} act={act} onMeet={setMeetWith} />
              </Stack.Item>
            </>
          )}

          {adminControls}

          {operable && !showMap && (
            <Stack.Item>
              <SendButton data={data} act={act} />
            </Stack.Item>
          )}
        </Stack>
      </Window.Content>
    </Window>
  );
};

const StatusBar = (props: {
  progress: Progress;
  /** Where the shuttle is: undefined hides it, null shows it as unknown */
  location?: string | null;
  /** Console buttons; also puts the bar on the same row so the height never changes */
  buttons?: ReactNode;
}) => {
  const { progress, location, buttons } = props;
  const { phase, label, value, remaining_s } = progress;

  let barColor: string | undefined = 'good';
  if (phase === 'warmup') barColor = 'average';
  else if (phase === 'transit') barColor = 'average';
  else if (phase === 'cooldown') barColor = 'average';
  else if (phase === 'lockdown') barColor = 'bad';
  else if (phase === 'no_shuttle' || phase === 'unlinked') barColor = 'bad';
  else if (phase === 'ready') barColor = 'good';

  const showBar =
    phase === 'warmup' || phase === 'transit' || phase === 'cooldown';

  const bar = (
    <ProgressBar value={value} minValue={0} maxValue={1} color={barColor} />
  );
  const timeLeft = remaining_s !== null && remaining_s > 0 && (
    <Flex.Item>
      <Box color="label">{remaining_s}s</Box>
    </Flex.Item>
  );
  const locationText = location !== undefined && (
    <Box nowrap>
      <Box as="span" color="label">
        Location:
      </Box>{' '}
      <Box as="span" bold color={location ? undefined : 'bad'}>
        {location || 'Unknown'}
      </Box>
    </Box>
  );

  if (buttons) {
    return (
      <Section>
        <Flex align="center">
          <Flex.Item>
            <Box bold color={barColor} nowrap>
              {label}
            </Box>
          </Flex.Item>
          {locationText && <Flex.Item ml={1}>{locationText}</Flex.Item>}
          <Flex.Item grow basis={0} mx={1}>
            {showBar && bar}
          </Flex.Item>
          {timeLeft}
          <Flex.Item ml={1}>{buttons}</Flex.Item>
        </Flex>
      </Section>
    );
  }

  return (
    <Section>
      <Flex align="center" justify="space-between" mb={showBar ? 0.5 : 0}>
        <Flex.Item>
          <Box bold color={barColor}>
            {label}
          </Box>
        </Flex.Item>
        {timeLeft}
      </Flex>
      {locationText && <Box mb={showBar ? 0.5 : 0}>{locationText}</Box>}
      {showBar && bar}
    </Section>
  );
};

/** Eject button, plus a Send button for the disk's destination on star map consoles */
const DiskRow = (props: {
  data: Data;
  showSend: boolean;
  act: (action: string, params?: object) => void;
}) => {
  const { data, showSend, act } = props;
  const { disk, destinations, status } = data;
  const target = showSend
    ? destinations.find((d) => d.kind === 'disk' || d.kind === 'procedural')
    : undefined;
  const canSend = status === 'ready' && !!target && !target.in_use;
  return (
    <Flex>
      {!!target && (
        <Flex.Item grow mr={0.5}>
          <Button
            fluid
            icon="compact-disc"
            color={canSend ? 'good' : undefined}
            disabled={!canSend}
            onClick={() => act('overmap_disk_send')}
          >
            Send to {target.name}
          </Button>
        </Flex.Item>
      )}
      <Flex.Item grow={!target}>
        <Button fluid icon="eject" onClick={() => act('eject_disk')}>
          {target ? 'Eject' : `Eject Disk: ${disk.header}`}
        </Button>
      </Flex.Item>
    </Flex>
  );
};

const DestinationGrid = (props: {
  destinations: Destination[];
  selectedRef: string | null;
  procgenSelected: string | null;
  act: (action: string, params?: object) => void;
}) => {
  const { destinations, selectedRef, procgenSelected, act } = props;
  if (!destinations.length) {
    return <Box color="label">No destinations available.</Box>;
  }

  const grouped: Record<string, Destination[]> = {};
  for (const d of destinations) {
    const cat = d.category || 'Other';
    if (!grouped[cat]) grouped[cat] = [];
    grouped[cat].push(d);
  }
  const knownOrder = CATEGORY_ORDER.filter((c) => grouped[c]);
  const extra = Object.keys(grouped)
    .filter((c) => !CATEGORY_ORDER.includes(c))
    .sort();
  const categories = [...knownOrder, ...extra];

  return (
    <>
      {categories.map((cat, idx) => (
        <Box key={cat} mt={idx === 0 ? 0 : 0.75}>
          <Box color="label" fontSize="0.85em" mb={0.25}>
            {cat}
          </Box>
          <Flex wrap="wrap">
            {grouped[cat].map((d) => {
              const isSelected =
                d.kind === 'procedural'
                  ? !!procgenSelected && procgenSelected === d.procgen_key
                  : selectedRef === d.ref;
              return (
                <Flex.Item key={d.ref + d.name} basis="50%" p={0.3}>
                  <Button
                    fluid
                    disabled={!!d.in_use}
                    selected={isSelected}
                    tooltip={d.in_use ? 'In use' : undefined}
                    onClick={() => {
                      if (d.kind === 'procedural') {
                        act('select_procedural');
                      } else {
                        act('select', { ref: d.ref });
                      }
                    }}
                  >
                    {d.name}
                    {!!d.in_use && (
                      <Box as="span" ml={1} color="bad" fontSize="0.8em">
                        IN USE
                      </Box>
                    )}
                    {d.kind === 'disk' && (
                      <Box as="span" ml={1} color="label" fontSize="0.8em">
                        DISK
                      </Box>
                    )}
                  </Button>
                </Flex.Item>
              );
            })}
          </Flex>
        </Box>
      ))}
    </>
  );
};

const FreemoveSection = (props: {
  disk: DiskData;
  act: (action: string, params?: object) => void;
}) => {
  const { disk, act } = props;
  const fm = disk.freemove || { x: 0, y: 0, z: 0, rot: 0 };
  return (
    <Section title="Course Plotting">
      <LabeledList>
        <LabeledList.Item label="X Offset">
          <NumberInput
            value={fm.x}
            step={1}
            minValue={-500}
            maxValue={500}
            onChange={(v) => act('set_coord', { axis: 'x', value: v })}
          />
        </LabeledList.Item>
        <LabeledList.Item label="Y Offset">
          <NumberInput
            value={fm.y}
            step={1}
            minValue={-500}
            maxValue={500}
            onChange={(v) => act('set_coord', { axis: 'y', value: v })}
          />
        </LabeledList.Item>
        <LabeledList.Item label="Z Offset">
          <NumberInput
            value={fm.z}
            step={1}
            minValue={-20}
            maxValue={20}
            onChange={(v) => act('set_coord', { axis: 'z', value: v })}
          />
        </LabeledList.Item>
        <LabeledList.Item label="Rotation">
          <NumberInput
            value={fm.rot}
            step={90}
            minValue={0}
            maxValue={270}
            onChange={(v) => act('set_coord', { axis: 'a', value: v })}
          />
        </LabeledList.Item>
      </LabeledList>
      <Box mt={1}>
        <Button icon="calculator" onClick={() => act('calculate_course')}>
          Calculate Course
        </Button>
      </Box>
    </Section>
  );
};

const SendButton = (props: {
  data: Data;
  act: (action: string, params?: object) => void;
}) => {
  const { data, act } = props;
  const { status, selected_ref, procgen_selected, progress, destinations } =
    data;

  let label = 'Select a Destination';
  let disabled = true;
  const canReroute =
    status === 'transit' &&
    !!data.overmap?.can_reroute &&
    !!data.overmap?.travel.active;

  if (canReroute && selected_ref) {
    const match = destinations.find((d) => d.ref === selected_ref);
    label = match ? `Reroute to ${match.name}` : progress.label;
    disabled = !match;
  } else if (
    status === 'cooldown' ||
    status === 'warmup' ||
    status === 'warm' ||
    status === 'transit'
  ) {
    label = progress.label;
    disabled = true;
  } else if (procgen_selected) {
    const procRow = destinations.find(
      (d) => d.procgen_key === procgen_selected,
    );
    label = `Send to ${procRow ? procRow.name : procgen_selected}`;
    disabled = false;
  } else if (selected_ref) {
    const match = destinations.find((d) => d.ref === selected_ref);
    if (match) {
      label = `Send to ${match.name}`;
      disabled = false;
    }
  }

  return (
    <Button
      fluid
      color={disabled ? undefined : 'good'}
      disabled={disabled}
      textAlign="center"
      onClick={() => act('send')}
    >
      <Box bold py={0.5}>
        {label}
      </Box>
    </Button>
  );
};

const AdminPanel = (props: {
  admin: AdminData;
  act: (action: string, params?: object) => void;
}) => {
  const { admin, act } = props;
  return (
    <Stack vertical>
      <Stack.Item>
        <Button fluid onClick={() => act('link_shuttle_admin')}>
          Link to Shuttle
        </Button>
      </Stack.Item>
      <Stack.Item>
        <Button fluid onClick={() => act('unlink_shuttle_admin')}>
          Unlink Shuttle
        </Button>
      </Stack.Item>
      <Stack.Item>
        <Button fluid onClick={() => act('toggle_lockdown')}>
          Toggle Lockdown
        </Button>
      </Stack.Item>
      <Stack.Item>
        <Button.Checkbox
          fluid
          checked={!!admin.allow_selecting_all}
          onClick={() => act('toggle_select_all')}
        >
          Select From All Ports
        </Button.Checkbox>
      </Stack.Item>
      <Stack.Item>
        <Button.Checkbox
          fluid
          checked={!!admin.allow_silicons}
          onClick={() => act('toggle_silicons')}
        >
          Allow Silicons
        </Button.Checkbox>
      </Stack.Item>
      <Stack.Item>
        <Button fluid color="bad" onClick={() => act('reset_shuttle')}>
          Reset Shuttle
        </Button>
      </Stack.Item>
    </Stack>
  );
};

// Icons for the docking buttons: a ship pulling alongside a port, and a ring with a tick
const DockIcon = () => (
  <svg
    width="30"
    height="30"
    viewBox="0 0 32 32"
    fill="none"
    stroke="currentColor"
    strokeWidth="2.2"
    aria-hidden="true"
  >
    <circle cx="20" cy="16" r="7" />
    <path d="M20 6v3M20 23v3M30 16h-3" />
    <path d="M2 16h9M8 12l4 4-4 4" />
  </svg>
);

const AutoAcceptIcon = () => (
  <svg
    width="30"
    height="30"
    viewBox="0 0 32 32"
    fill="none"
    stroke="currentColor"
    strokeWidth="2.2"
    aria-hidden="true"
  >
    <circle cx="16" cy="16" r="9" />
    <path d="M16 3v4M16 25v4M3 16h4M25 16h4" />
    <path d="M12 16l3 3 5-6" />
  </svg>
);

/** A big button: an icon, a label and a line under it */
const IconButton = (props: {
  icon: ReactNode;
  label: string;
  sub: string;
  color?: string;
  disabled?: boolean;
  tooltip?: string;
  onClick: () => void;
}) => (
  <Button
    fluid
    color={props.color}
    disabled={props.disabled}
    tooltip={props.tooltip}
    onClick={props.onClick}
  >
    <Box textAlign="center" py={0.5}>
      {props.icon}
      <Box mt={0.25} style={{ whiteSpace: 'normal' }}>
        {props.label}
      </Box>
      <Box fontSize="0.85em" opacity={0.7} style={{ whiteSpace: 'normal' }}>
        {props.sub}
      </Box>
    </Box>
  </Button>
);

const point = (p: { x: number; y: number }) =>
  `${p.x.toFixed(1)}, ${p.y.toFixed(1)}`;

/** What a ship in the docking list offers: docking now, a rendezvous, or nothing yet */
const targetOffer = (t: DockTarget) => {
  if (t.busy) {
    return { label: 'Busy', color: 'label', usable: false };
  }
  if (t.in_range) {
    return { label: 'Dock', color: 'good', usable: true };
  }
  if (t.can_meet) {
    return { label: 'Rendezvous', color: 'average', usable: true };
  }
  return { label: 'Out of range', color: 'label', usable: false };
};

// Shuttle-to-shuttle docking: two buttons, to ask a ship to dock and to accept requests by ourselves, and above them
// whatever is going on: docks, a request waiting for an answer, an agreed rendezvous.
// A ship in range is asked to dock at once. One farther off is asked to meet at a point picked on the map (onMeet).
// At an agreed rendezvous the requester's button docks once both ships are in range.
const DockingPanel = (props: {
  data: Data;
  act: (action: string, params?: object) => void;
  onMeet: (target: DockTarget) => void;
}) => {
  const { data, act, onMeet } = props;
  const {
    dock_enabled,
    dock_auto_accept,
    dock_request,
    dock_meeting,
    dock_links,
    dock_targets,
  } = data;
  const [pickerOpen, setPickerOpen] = useState(false);
  // Ref of the request the reject dialog was opened for. It only shows while that request is pending.
  const [rejectFor, setRejectFor] = useState<string | null>(null);
  const [rejectReason, setRejectReason] = useState('');

  const targets = dock_targets || [];
  // The picker closes once it can't be used, so it doesn't come back by itself later
  const canRequest = !dock_request && targets.length > 0;
  useEffect(() => {
    if (!canRequest) {
      setPickerOpen(false);
    }
  }, [canRequest]);

  if (!dock_enabled) {
    return null;
  }

  // The request button. At a rendezvous we asked for, it docks.
  let request = {
    label: 'Request docking',
    sub: targets.length ? `${targets.length} known` : 'No ships known',
    disabled: !canRequest,
    color: undefined as string | undefined,
    onClick: () => setPickerOpen(true),
  };
  if (dock_meeting?.is_initiator) {
    let sub = 'In range';
    if (!dock_meeting.in_range) {
      sub =
        dock_meeting.distance !== null && dock_meeting.distance > 0.5
          ? `${dock_meeting.distance} u to the point`
          : `Waiting for ${dock_meeting.other_name}`;
    }
    request = {
      label: `Dock with ${dock_meeting.other_name}`,
      sub,
      disabled: !dock_meeting.in_range,
      color: dock_meeting.in_range ? 'good' : undefined,
      onClick: () => act('dock_rendezvous_dock', { ref: dock_meeting.ref }),
    };
  } else if (dock_request) {
    request.sub = dock_request.is_initiator
      ? `Awaiting ${dock_request.other_name}`
      : `Answer ${dock_request.other_name} first`;
  }

  const countdown = dock_request && (
    <ProgressBar
      value={
        dock_request.timeout_seconds > 0
          ? Math.min(dock_request.secs_left / dock_request.timeout_seconds, 1)
          : 0
      }
      minValue={0}
      maxValue={1}
      color="average"
    >
      {dock_request.secs_left}s
    </ProgressBar>
  );

  return (
    <Section title="Docking">
      {dock_links?.map((line) => (
        <Box key={line} color="good" mb={0.5}>
          {line}
        </Box>
      ))}

      {!!dock_request && !!dock_request.is_initiator && (
        <Box mb={1}>
          <Box mb={0.5}>
            {dock_request.rendezvous
              ? `Asked ${dock_request.other_name} to meet at ${point(dock_request.rendezvous)}`
              : `Asked ${dock_request.other_name} to dock`}
          </Box>
          {countdown}
          <Button
            fluid
            mt={0.5}
            icon="ban"
            color="bad"
            textAlign="center"
            onClick={() =>
              act('dock_request_cancel', { ref: dock_request.ref })
            }
          >
            Cancel request
          </Button>
        </Box>
      )}

      {!!dock_request && !dock_request.is_initiator && (
        <Box mb={1}>
          <Box mb={0.5}>
            <Box as="span" bold>
              {dock_request.other_name}
            </Box>{' '}
            {dock_request.rendezvous
              ? `asks to meet at ${point(dock_request.rendezvous)} and dock`
              : 'asks to dock alongside'}
          </Box>
          {countdown}
          <Flex mt={0.5}>
            <Flex.Item grow basis={0} mr={0.5}>
              <Button
                fluid
                icon="check"
                color="good"
                textAlign="center"
                onClick={() =>
                  act('dock_request_accept', { ref: dock_request.ref })
                }
              >
                Accept
              </Button>
            </Flex.Item>
            <Flex.Item grow basis={0}>
              <Button
                fluid
                icon="times"
                color="bad"
                textAlign="center"
                onClick={() => {
                  setRejectFor(dock_request.ref);
                  setRejectReason('');
                }}
              >
                Decline
              </Button>
            </Flex.Item>
          </Flex>
        </Box>
      )}

      {!!dock_meeting && (
        <Box mb={1}>
          <Box mb={0.5}>
            Meeting{' '}
            <Box as="span" bold>
              {dock_meeting.other_name}
            </Box>{' '}
            at {point(dock_meeting)}
          </Box>
          {!dock_meeting.is_initiator && (
            <Box color="label" mb={0.5}>
              {dock_meeting.in_range
                ? `Waiting for ${dock_meeting.other_name} to dock`
                : 'They dock once both ships are there'}
            </Box>
          )}
          <Flex>
            <Flex.Item grow basis={0} mr={0.5}>
              <Button
                fluid
                icon="location-arrow"
                textAlign="center"
                tooltip="Plot a course to the rendezvous point"
                onClick={() =>
                  act('dock_rendezvous_course', { ref: dock_meeting.ref })
                }
              >
                Set course
              </Button>
            </Flex.Item>
            <Flex.Item grow basis={0}>
              <Button
                fluid
                icon="ban"
                color="bad"
                textAlign="center"
                onClick={() =>
                  act('dock_rendezvous_cancel', { ref: dock_meeting.ref })
                }
              >
                Call off
              </Button>
            </Flex.Item>
          </Flex>
        </Box>
      )}

      <Flex>
        <Flex.Item grow basis={0} mr={0.5}>
          <IconButton
            icon={<DockIcon />}
            label={request.label}
            sub={request.sub}
            color={request.color}
            disabled={request.disabled}
            onClick={() => request.onClick()}
          />
        </Flex.Item>
        <Flex.Item grow basis={0}>
          <IconButton
            icon={<AutoAcceptIcon />}
            label="Auto-accept"
            sub={dock_auto_accept ? 'On' : 'Off'}
            color={dock_auto_accept ? 'good' : undefined}
            tooltip="Accept docking and rendezvous requests without asking"
            onClick={() => act('dock_toggle_auto_accept')}
          />
        </Flex.Item>
      </Flex>

      {pickerOpen && canRequest && (
        <Modal>
          <Box bold mb={1}>
            Dock with...
          </Box>
          <Stack vertical>
            {targets.map((t) => {
              const offer = targetOffer(t);
              return (
                <Stack.Item key={t.ref}>
                  <Button
                    fluid
                    disabled={!offer.usable}
                    onClick={() => {
                      setPickerOpen(false);
                      if (t.in_range) {
                        act('dock_request_open', { ref: t.ref });
                      } else {
                        onMeet(t);
                      }
                    }}
                  >
                    <Flex>
                      <Flex.Item grow>
                        {t.name}
                        {!!t.moving && (
                          <Box as="span" color="label" ml={1}>
                            under way
                          </Box>
                        )}
                      </Flex.Item>
                      {t.distance !== null && (
                        <Flex.Item color="label" ml={1}>
                          {t.distance} u
                        </Flex.Item>
                      )}
                      <Flex.Item color={offer.color} ml={1} bold>
                        {offer.label}
                      </Flex.Item>
                    </Flex>
                  </Button>
                </Stack.Item>
              );
            })}
            <Stack.Item>
              <Button
                fluid
                textAlign="center"
                onClick={() => setPickerOpen(false)}
              >
                Cancel
              </Button>
            </Stack.Item>
          </Stack>
        </Modal>
      )}

      {!!dock_request && rejectFor === dock_request.ref && (
        <Modal>
          <Box bold mb={1}>
            Decline {dock_request.other_name}
          </Box>
          <Box color="label" mb={0.5}>
            Reason (optional):
          </Box>
          <Input
            fluid
            value={rejectReason}
            onChange={(value) => setRejectReason(value)}
          />
          <Flex mt={1}>
            <Flex.Item grow={1} mr={0.5}>
              <Button
                fluid
                color="bad"
                onClick={() => {
                  act('dock_request_reject', {
                    ref: dock_request.ref,
                    reason: rejectReason,
                  });
                  setRejectFor(null);
                  setRejectReason('');
                }}
              >
                Send
              </Button>
            </Flex.Item>
            <Flex.Item grow={1}>
              <Button
                fluid
                onClick={() => {
                  setRejectFor(null);
                  setRejectReason('');
                }}
              >
                Back
              </Button>
            </Flex.Item>
          </Flex>
        </Modal>
      )}
    </Section>
  );
};
