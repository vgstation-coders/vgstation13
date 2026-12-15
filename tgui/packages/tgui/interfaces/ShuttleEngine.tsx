// The window of a ship engine machine: the gas injector and the ion capacitor bank.
// See code/modules/overmap/engines.

import {
  Box,
  Button,
  LabeledList,
  NumberInput,
  ProgressBar,
  Section,
} from 'tgui-core/components';

import { useBackend } from '../backend';
import { Window } from '../layouts';

type Data = {
  kind: 'gas' | 'ion';
  on: number;
  ok: number;
  status: string;
  limit: number;
  thrust: number;
  rated: number;
  nozzle: number;
  nozzle_misaligned: number;
  locked: number;
  emagged: number;
  ship: string | null;
  engine_driven: number;
  connected: number;

  // Gas injector
  pressure?: number;
  rated_pressure?: number;
  max_pressure?: number;
  plasma_share?: number | null;
  ideal_share?: number;
  oxygen_share?: number | null;
  ideal_oxygen_share?: number;
  burn_rate?: number;
  integrity?: number;
  cutoff?: number;
  fuel?: number;

  // Ion capacitor bank
  charge?: number;
  capacity?: number;
  charge_in?: number;
  charging_from?: string | null;
  drain?: number;
};

export const ShuttleEngine = () => {
  const { act, data } = useBackend<Data>();
  const { kind, on, ok, status, limit, thrust, rated, nozzle, locked, ship } =
    data;
  const lockTip = locked ? 'Needs engineering access.' : undefined;
  let nozzleText = 'None';
  if (nozzle) nozzleText = 'Attached';
  else if (data.nozzle_misaligned) nozzleText = 'Faces wrong way';

  return (
    <Window width={360} height={kind === 'gas' ? 412 : 330}>
      <Window.Content>
        <Section
          title="Engine"
          buttons={
            <Button
              icon="power-off"
              selected={!!on}
              disabled={!!locked}
              tooltip={lockTip}
              onClick={() => act('toggle')}
            >
              {on ? 'On' : 'Off'}
            </Button>
          }
        >
          <LabeledList>
            <LabeledList.Item label="Status">
              <Box bold color={ok ? 'good' : on ? 'bad' : 'label'}>
                {status}
              </Box>
            </LabeledList.Item>
            <LabeledList.Item label="Output">
              <ProgressBar
                value={rated > 0 ? thrust / rated : 0}
                color={ok ? 'good' : 'average'}
              >
                {thrust} / {rated}
              </ProgressBar>
            </LabeledList.Item>
            <LabeledList.Item label="Thrust limit">
              <NumberInput
                value={limit}
                step={5}
                minValue={0}
                maxValue={100}
                unit="%"
                width="70px"
                disabled={!!locked}
                onChange={(v) => act('set_limit', { limit: v })}
              />
            </LabeledList.Item>
            <LabeledList.Item label="Nozzle">
              <Box color={nozzle ? 'good' : 'bad'}>{nozzleText}</Box>
            </LabeledList.Item>
            <LabeledList.Item label="Ship">
              {ship ? (
                <Box color={data.engine_driven ? undefined : 'label'}>
                  {ship}
                  {!data.engine_driven && ' (not on engines)'}
                </Box>
              ) : (
                <Box color="label">None</Box>
              )}
            </LabeledList.Item>
          </LabeledList>
        </Section>
        {kind === 'gas' ? (
          <GasSection data={data} />
        ) : (
          <IonSection data={data} />
        )}
      </Window.Content>
    </Window>
  );
};

const GasSection = (props: { data: Data }) => {
  const { data } = props;
  const pressure = data.pressure ?? 0;
  const rated = data.rated_pressure ?? 1;
  const max = data.max_pressure ?? 1;
  const integrity = data.integrity ?? 100;
  let pressureColor = 'good';
  if (pressure > max) pressureColor = 'bad';
  else if (pressure < rated) pressureColor = 'average';

  return (
    <Section title="Fuel">
      <LabeledList>
        <LabeledList.Item label="Inlet">
          <ProgressBar
            value={Math.min(pressure / max, 1)}
            color={pressureColor}
          >
            {pressure} kPa
          </ProgressBar>
        </LabeledList.Item>
        <LabeledList.Item label="Plasma">
          <FuelShare share={data.plasma_share} ideal={data.ideal_share} />
        </LabeledList.Item>
        <LabeledList.Item label="Oxygen">
          <FuelShare
            share={data.oxygen_share}
            ideal={data.ideal_oxygen_share}
          />
        </LabeledList.Item>
        <LabeledList.Item label="Burn rate">
          {data.burn_rate} mol/s
        </LabeledList.Item>
        <LabeledList.Item label="Aboard">{data.fuel} mol</LabeledList.Item>
        <LabeledList.Item label="Pipe">
          <Box color={data.connected ? 'good' : 'bad'}>
            {data.connected ? 'Connected' : 'None'}
          </Box>
        </LabeledList.Item>
        <LabeledList.Item label="Cutoff">
          <Box color={data.cutoff ? 'good' : 'bad'}>
            {data.cutoff ? `${max} kPa` : 'Disabled'}
          </Box>
        </LabeledList.Item>
        {integrity < 100 && (
          <LabeledList.Item label="Casing">
            <Box color="bad">{integrity}%</Box>
          </LabeledList.Item>
        )}
      </LabeledList>
    </Section>
  );
};

// A gas's share of the fuel (plasma plus oxygen) at the inlet, against the best mix
const FuelShare = (props: {
  share: number | null | undefined;
  ideal: number | undefined;
}) => {
  const { share } = props;
  const ideal = props.ideal ?? 0;
  const off =
    share === null || share === undefined || Math.abs(share - ideal) > 0.05;
  return (
    <Box color={off ? 'average' : 'good'}>
      {share === null || share === undefined
        ? '-'
        : `${Math.round(share * 100)}%`}
      <Box as="span" color="label">
        {' '}
        (best {Math.round(ideal * 100)}%)
      </Box>
    </Box>
  );
};

const IonSection = (props: { data: Data }) => {
  const { data } = props;
  const charge = data.charge ?? 0;
  const capacity = data.capacity ?? 0;
  const ratio = capacity > 0 ? charge / capacity : 0;
  let chargeColor = 'good';
  if (ratio < 0.25) chargeColor = 'bad';
  else if (ratio < 0.5) chargeColor = 'average';

  return (
    <Section title="Charge">
      <LabeledList>
        <LabeledList.Item label="Charge">
          <ProgressBar value={ratio} color={chargeColor}>
            {charge} / {capacity} MJ
          </ProgressBar>
        </LabeledList.Item>
        <LabeledList.Item label="Charging">
          {data.charging_from ? (
            <Box color="good">
              {data.charge_in} kW from {data.charging_from}
            </Box>
          ) : (
            <Box color="label">No</Box>
          )}
        </LabeledList.Item>
        <LabeledList.Item label="Drain">{data.drain} kW</LabeledList.Item>
        <LabeledList.Item label="Cable">
          <Box color={data.connected ? 'good' : 'bad'}>
            {data.connected ? 'Connected' : 'None'}
          </Box>
        </LabeledList.Item>
      </LabeledList>
    </Section>
  );
};
