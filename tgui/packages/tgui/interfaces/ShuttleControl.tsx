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
  Table,
} from 'tgui-core/components';

import { useBackend } from '../backend';
import { Window } from '../layouts';
import { type OvermapData, StarMap } from './common/StarMap';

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
  on_star_map: number;
  engine_driven: number;
};

type ShipEngine = {
  name: string;
  kind: 'gas' | 'ion' | 'free';
  ok: number;
  status: string;
  thrust: number;
  rated: number;
  fuel: string | null;
  fuel_ratio: number | null;
};

type EnginesData = {
  thrust: number;
  mass: number;
  twr: number;
  min_twr: number;
  speed: number;
  top_speed: number;
  rated_speed: number;
  engines: ShipEngine[];
};

type DockRequest = {
  ref: string;
  is_initiator: number;
  other_name: string;
  secs_left: number;
  timeout_seconds: number;
};

type DockTarget = {
  ref: string;
  name: string;
};

type Progress = {
  phase:
    | 'ready'
    | 'warmup'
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
  dock_links: string[];
  dockable_now: number;
  dock_targets: DockTarget[];
  theme: string;
  themes: string[];
  can_change_theme: number;
  overmap: OvermapData | null;
  engines: EnginesData | null;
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
  } = data;
  const showMap = !!overmap;
  // Lockdown and unlinked shuttles only show why, and the admin controls
  const operable =
    !no_shuttle && status !== 'lockdown' && status !== 'unlinked';
  const moving = status === 'warmup' || status === 'transit';
  const showLocation =
    !no_shuttle &&
    (status === 'ready' || status === 'cooldown' || status === 'lockdown');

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

  return (
    <Window
      title={shuttle_name || 'Shuttle Control'}
      width={overmap ? 760 : 480}
      height={overmap ? 900 : 520}
      theme={theme}
    >
      <Window.Content>
        <Stack vertical fill>
          <Stack.Item>
            <StatusBar
              progress={progress}
              location={showLocation ? (data.location ?? null) : undefined}
              buttons={showMap ? consoleButtons : undefined}
            />
          </Stack.Item>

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
                  <StarMap overmap={overmap} status={status} act={act} />
                </Stack.Item>
              )}

              {!!engines && (
                <Stack.Item>
                  <EnginesPanel engines={engines} />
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

              <Stack.Item>
                <DockingProtocols data={data} act={act} />
              </Stack.Item>
            </>
          )}

          {!no_shuttle && !!admin.visible && (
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
          )}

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
        <Button
          fluid
          disabled={!admin.on_star_map}
          tooltip={
            admin.on_star_map
              ? 'Puts the ship on engines and spawns a fuelled gas injector and a charged ion bank aboard, each with a nozzle.'
              : 'Only for ships on the star map.'
          }
          onClick={() => act('admin_use_engines')}
        >
          {admin.engine_driven ? 'Spawn More Engines' : 'Fly on Engines'}
        </Button>
      </Stack.Item>
      <Stack.Item>
        <Button fluid color="bad" onClick={() => act('reset_shuttle')}>
          Reset Shuttle
        </Button>
      </Stack.Item>
    </Stack>
  );
};

// The ship's engines, for ships that fly on them: thrust, mass, thrust-to-weight ratio, speed against top speed,
// then each engine
const EnginesPanel = (props: { engines: EnginesData }) => {
  const { thrust, mass, twr, min_twr, speed, top_speed, engines } =
    props.engines;
  const working = engines.filter((engine) => engine.ok).length;
  const title = `Engines: ${working}/${engines.length} working, ${thrust} thrust, TWR ${twr}, ${top_speed} u/s top`;
  return (
    <Collapsible title={title} color={working ? undefined : 'bad'}>
      <Section>
        <LabeledList>
          <LabeledList.Item label="Thrust">{thrust}</LabeledList.Item>
          <LabeledList.Item label="Mass">{mass} tiles</LabeledList.Item>
          <LabeledList.Item label="TWR">
            <Box color={twr >= min_twr ? 'good' : 'bad'}>
              {twr}
              {twr < min_twr && (
                <Box as="span" color="label">
                  {' '}
                  (needs {min_twr} to land on or lift off a planet)
                </Box>
              )}
            </Box>
          </LabeledList.Item>
          <LabeledList.Item label="Speed">
            {speed > 0 ? speed : '-'} / {top_speed} u/s
          </LabeledList.Item>
        </LabeledList>
        {engines.length > 0 ? (
          <Table mt={1}>
            <Table.Row header>
              <Table.Cell>Engine</Table.Cell>
              <Table.Cell>State</Table.Cell>
              <Table.Cell collapsing textAlign="right">
                Thrust
              </Table.Cell>
              <Table.Cell>Fuel</Table.Cell>
            </Table.Row>
            {engines.map((engine, i) => (
              <Table.Row key={i}>
                <Table.Cell>{engine.name}</Table.Cell>
                <Table.Cell color={engine.ok ? 'good' : 'bad'}>
                  {engine.status}
                </Table.Cell>
                <Table.Cell collapsing textAlign="right">
                  {engine.thrust}/{engine.rated}
                </Table.Cell>
                <Table.Cell>
                  {engine.fuel_ratio !== null ? (
                    <ProgressBar
                      value={engine.fuel_ratio}
                      color={
                        engine.fuel_ratio < 0.25
                          ? 'bad'
                          : engine.fuel_ratio < 0.5
                            ? 'average'
                            : 'good'
                      }
                    >
                      {engine.fuel}
                    </ProgressBar>
                  ) : (
                    <Box color="label">{engine.fuel ?? 'None needed'}</Box>
                  )}
                </Table.Cell>
              </Table.Row>
            ))}
          </Table>
        ) : (
          <Box color="bad" mt={1}>
            No engines aboard.
          </Box>
        )}
      </Section>
    </Collapsible>
  );
};

// Shuttle-to-shuttle docking panel, for shuttles that allow docking:
//  - current docks, if any
//  - a request we received: Accept / Reject
//  - a request we sent: Cancel
//  - otherwise: a picker to send one, or why we can't
//  - always: the auto-accept toggle
const DockingProtocols = (props: {
  data: Data;
  act: (action: string, params?: object) => void;
}) => {
  const { data, act } = props;
  const {
    dock_enabled,
    dock_auto_accept,
    dock_request,
    dock_links,
    dockable_now,
    dock_targets,
  } = data;
  const [pickerOpen, setPickerOpen] = useState(false);
  // Ref of the request the reject dialog was opened for. It only shows while that request is pending.
  const [rejectFor, setRejectFor] = useState<string | null>(null);
  const [rejectReason, setRejectReason] = useState('');

  // The picker closes once it can't be used, so it doesn't come back by itself later
  const canRequest =
    !dock_request &&
    !!dockable_now &&
    !!dock_targets &&
    dock_targets.length > 0;
  useEffect(() => {
    if (!canRequest) {
      setPickerOpen(false);
    }
  }, [canRequest]);

  if (!dock_enabled) {
    return null;
  }

  const autoAccept = (
    <Box mt={0.5}>
      <Button.Checkbox
        fluid
        checked={!!dock_auto_accept}
        tooltip="Accept incoming docking requests without asking."
        onClick={() => act('dock_toggle_auto_accept')}
      >
        Auto-accept Requests
      </Button.Checkbox>
    </Box>
  );

  const links =
    dock_links && dock_links.length > 0 ? (
      <Box mb={1}>
        {dock_links.map((line) => (
          <Box key={line} color="good">
            {line}
          </Box>
        ))}
      </Box>
    ) : null;

  if (dock_request) {
    const timer =
      dock_request.timeout_seconds > 0
        ? Math.min(dock_request.secs_left / dock_request.timeout_seconds, 1)
        : 0;
    const countdown = (
      <ProgressBar value={timer} minValue={0} maxValue={1} color="average">
        {dock_request.secs_left}s remaining
      </ProgressBar>
    );

    if (dock_request.is_initiator) {
      return (
        <Section title="Docking Protocols">
          {links}
          <Box mb={0.5}>
            Awaiting response from{' '}
            <Box as="span" bold>
              {dock_request.other_name}
            </Box>
          </Box>
          {countdown}
          <Box mt={0.5}>
            <Button
              fluid
              icon="ban"
              color="bad"
              onClick={() =>
                act('dock_request_cancel', { ref: dock_request.ref })
              }
            >
              Cancel Request
            </Button>
          </Box>
          {autoAccept}
        </Section>
      );
    }

    return (
      <Section title="Docking Protocols">
        {links}
        <Box mb={0.5}>
          <Box as="span" bold>
            {dock_request.other_name}
          </Box>{' '}
          is requesting to dock alongside
        </Box>
        {countdown}
        <Flex mt={0.5}>
          <Flex.Item grow={1} mr={0.5}>
            <Button
              fluid
              icon="check"
              color="good"
              onClick={() =>
                act('dock_request_accept', { ref: dock_request.ref })
              }
            >
              Accept
            </Button>
          </Flex.Item>
          <Flex.Item grow={1}>
            <Button
              fluid
              icon="times"
              color="bad"
              onClick={() => {
                setRejectFor(dock_request.ref);
                setRejectReason('');
              }}
            >
              Reject
            </Button>
          </Flex.Item>
        </Flex>
        {autoAccept}
        {rejectFor === dock_request.ref && (
          <Modal>
            <Box bold mb={1}>
              Reject docking request from {dock_request.other_name}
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
                  Send Rejection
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
  }

  return (
    <Section title="Docking Protocols">
      {links}
      {!dockable_now ? (
        <Box color="label">
          The shuttle must be parked in open space to request docking.
        </Box>
      ) : !canRequest ? (
        <Box color="label">No other shuttles are available to dock with.</Box>
      ) : (
        <Button fluid icon="link" onClick={() => setPickerOpen(true)}>
          Request Docking...
        </Button>
      )}
      {autoAccept}
      {pickerOpen && canRequest && (
        <Modal>
          <Box bold mb={1}>
            Request docking with...
          </Box>
          <Stack vertical>
            {dock_targets.map((t) => (
              <Stack.Item key={t.ref}>
                <Button
                  fluid
                  onClick={() => {
                    act('dock_request_open', { ref: t.ref });
                    setPickerOpen(false);
                  }}
                >
                  {t.name}
                </Button>
              </Stack.Item>
            ))}
            <Stack.Item>
              <Button fluid onClick={() => setPickerOpen(false)}>
                Cancel
              </Button>
            </Stack.Item>
          </Stack>
        </Modal>
      )}
    </Section>
  );
};
