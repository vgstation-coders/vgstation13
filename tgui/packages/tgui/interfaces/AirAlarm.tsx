import { useBackend } from '../backend';
import {
  ClassicButton,
  ClassicDisplayBar,
  ClassicNotice,
  ClassicWindow,
} from '../layouts';
import { sanitizeText } from '../sanitize';

type GasReadout = {
  danger: number;
  name: string;
  percentage: number;
};

type Air = {
  noteworthy_gases: GasReadout[];
  overall_danger: number;
  pressure: number;
  pressure_danger: number;
  temperature: number;
  temperature_c: number;
  temperature_danger: number;
};

type Vent = {
  checks: number;
  direction: number;
  external: number;
  id_tag: string;
  internal: number;
  name: string;
  power: number;
};

type Scrubber = Vent & {
  scrubbing: number;
  [key: string]: unknown;
};

type Mode = {
  desc: string;
  name: string;
};

type Preset = {
  desc: string;
  name: string;
};

type GasDatum = {
  id: string;
  name: string;
  short_name: string;
};

type ThresholdRow = {
  id: string;
  name: string;
  raw_values: {
    max1: number;
    max2: number;
    min1: number;
    min2: number;
  };
};

type Thresholds = {
  noteworthy_thresholds: ThresholdRow[];
  other_threshold: number[];
  pressure_threshold: number[];
  temperature_threshold: number[];
};

type Data = {
  air: Air | null;
  alarmActivated: number;
  atmos_alarm: number;
  cycle_after_preset: number;
  firedoor_override: number;
  gas_datums: GasDatum[];
  locked: number;
  mode: number;
  modes: Mode[];
  preset: string;
  presets: Preset[];
  rcon: number;
  screen: number;
  scrubbers: Scrubber[];
  suppression_mode: number;
  target_temp: number;
  thresholds: Thresholds;
  vents: Vent[];
};

const dangerClass = (level: number) =>
  level === 0 ? 'good' : level === 1 ? 'average' : 'bad';

const precisionRound = (value: number, places: number) => {
  const multiplier = Math.pow(10, places);
  return Math.round(value * multiplier) / multiplier;
};

// Gas short names are HTML-formatted (e.g. O<sub>2</sub>) by XGM.
const gasName = (name: string) =>
  sanitizeText(name, false, ['b', 'i', 'u', 'span', 'sub', 'sup', 'br']);

const SCREENS: [number, string][] = [
  [1, 'Main'],
  [2, 'Vents'],
  [3, 'Scrubbers'],
  [4, 'Mode'],
  [5, 'Thresholds'],
];

const THRESHOLD_KEYS = ['min2', 'min1', 'max1', 'max2'] as const;

export const AirAlarmContent = (props: {
  act: (action: string, params?: object) => void;
  data: Data;
}) => {
  const { act, data } = props;
  const {
    air,
    alarmActivated,
    atmos_alarm,
    cycle_after_preset,
    firedoor_override,
    gas_datums,
    locked,
    mode,
    modes,
    preset,
    presets,
    rcon,
    screen,
    scrubbers,
    suppression_mode,
    target_temp,
    thresholds,
    vents,
  } = data;

  const renderThresholdCell = (value: number, env: string, index: number) => (
    <td key={`${env}-${index}`}>
      <ClassicButton
        onClick={() =>
          act('command', {
            command: 'set_threshold',
            env: env,
            var: index + 1,
          })
        }
      >
        {value >= 0 ? precisionRound(value, 4) : 'OFF'}
      </ClassicButton>
    </td>
  );

  return (
    <>
      {!air ? (
        <ClassicNotice>Unable to acquire air sample.</ClassicNotice>
      ) : (
        <div className="statusDisplay">
          <div className="line">
            <div className="statusLabel">Pressure:</div>
            <div className={`statusValue ${dangerClass(air.pressure_danger)}`}>
              {precisionRound(air.pressure, 4)} kPa
            </div>
            <div className="statusValue" style={{ marginLeft: '5px' }}>
              {!locked &&
                (mode === 3 ? (
                  <ClassicButton
                    selected
                    onClick={() => act('mode', { mode: 1 })}
                  >
                    DEACTIVATE PANIC SYPHON
                  </ClassicButton>
                ) : (
                  <ClassicButton
                    className="red"
                    onClick={() => act('mode', { mode: 3 })}
                  >
                    ACTIVATE PANIC SYPHON
                  </ClassicButton>
                ))}
            </div>
          </div>
          {air.noteworthy_gases.map((gas) => (
            <div className="line" key={gas.name}>
              <div className="statusLabel">{gas.name}:</div>
              <ClassicDisplayBar
                value={gas.percentage}
                min={0}
                max={100}
                color={dangerClass(gas.danger)}
              />
              <div className={`statusValue ${dangerClass(gas.danger)}`}>
                {precisionRound(gas.percentage, 2)}%
              </div>
            </div>
          ))}
          <div className="line">
            <div className="statusLabel">Temperature:</div>
            <div
              className={`statusValue ${dangerClass(air.temperature_danger)}`}
            >
              {precisionRound(air.temperature, 2)}K (
              {precisionRound(air.temperature_c, 2)}°C)
            </div>
          </div>
          <div className="line">
            <div className="statusLabel">Local Status:</div>
            {air.overall_danger === 0 ? (
              atmos_alarm ? (
                <div className="average">Caution: Atmos alert in area</div>
              ) : (
                <div className="good">Optimal</div>
              )
            ) : air.overall_danger === 1 ? (
              <div className="average">Caution</div>
            ) : (
              <ClassicNotice>DANGER: Internals Required</ClassicNotice>
            )}
            {!locked && (
              <>
                {alarmActivated ? (
                  <ClassicButton selected onClick={() => act('atmos_reset')}>
                    Reset Alarm
                  </ClassicButton>
                ) : (
                  <ClassicButton
                    className="red"
                    onClick={() => act('atmos_alarm')}
                  >
                    Activate Alarm
                  </ClassicButton>
                )}
                {firedoor_override ? (
                  <ClassicButton
                    selected
                    onClick={() => act('disable_override')}
                  >
                    Manual override enabled
                  </ClassicButton>
                ) : (
                  <ClassicButton
                    className="red"
                    onClick={() => act('enable_override')}
                  >
                    Manual override disabled
                  </ClassicButton>
                )}
              </>
            )}
          </div>
          <div className="line">
            <div className="statusLabel">Remote Control:</div>
            <ClassicButton
              disabled={!!locked && rcon !== 1}
              selected={rcon === 1}
              onClick={() => act('rcon', { rcon: 1 })}
            >
              Off
            </ClassicButton>
            <ClassicButton
              disabled={!!locked && rcon !== 2}
              selected={rcon === 2}
              onClick={() => act('rcon', { rcon: 2 })}
            >
              On
            </ClassicButton>
          </div>
          <div className="line">
            <div className="statusLabel">Thermostat:</div>
            <ClassicButton
              icon="carat-2-n-s"
              onClick={() => act('temperature')}
            >
              {target_temp} C
            </ClassicButton>
          </div>
        </div>
      )}

      {locked ? (
        <ClassicNotice>Swipe card to unlock.</ClassicNotice>
      ) : (
        <>
          <ClassicNotice>
            Remember to lock with ID card after use.
          </ClassicNotice>
          <div className="item">
            <div className="itemLabel">Screen:</div>
            <div className="itemContents">
              {SCREENS.map(([value, label]) => (
                <ClassicButton
                  key={value}
                  icon="gear"
                  selected={screen === value}
                  onClick={() => act('screen', { screen: value })}
                >
                  {label}
                </ClassicButton>
              ))}
            </div>
          </div>

          {screen === 2 && (
            <>
              <h3>Vent Pump Settings</h3>
              {vents.length ? (
                vents.map((vent) => (
                  <div className="statusDisplay" key={vent.id_tag}>
                    <div className="line">
                      <b>{vent.name}:</b>
                    </div>
                    <div className="line">
                      <div className="statusLabelWide">Operating:</div>
                      <div className="statusValue">
                        <ClassicButton
                          icon="power"
                          selected={!!vent.power}
                          className={vent.power ? undefined : 'red'}
                          onClick={() =>
                            act('command', {
                              id_tag: vent.id_tag,
                              command: 'power',
                              val: vent.power ? 0 : 1,
                            })
                          }
                        >
                          {vent.power ? 'On' : 'Off'}
                        </ClassicButton>
                        {vent.direction === 0 ? (
                          <ClassicButton
                            icon="arrowthickstop-1-s"
                            onClick={() =>
                              act('command', {
                                id_tag: vent.id_tag,
                                command: 'direction',
                                val: 1,
                              })
                            }
                          >
                            Siphoning
                          </ClassicButton>
                        ) : (
                          <ClassicButton
                            icon="arrowthick-1-n"
                            onClick={() =>
                              act('command', {
                                id_tag: vent.id_tag,
                                command: 'direction',
                                val: 0,
                              })
                            }
                          >
                            Blowing
                          </ClassicButton>
                        )}
                      </div>
                    </div>
                    <div className="line">
                      <div className="statusLabelWide">Pressure checks:</div>
                      <div className="statusValue">
                        <ClassicButton
                          icon="power"
                          selected={!!(vent.checks & 1)}
                          className={vent.checks & 1 ? undefined : 'red'}
                          onClick={() =>
                            act('command', {
                              id_tag: vent.id_tag,
                              command: 'checks',
                              val: vent.checks ^ 1,
                            })
                          }
                        >
                          External
                        </ClassicButton>
                        <ClassicButton
                          icon="power"
                          selected={!!(vent.checks & 2)}
                          className={vent.checks & 2 ? undefined : 'red'}
                          onClick={() =>
                            act('command', {
                              id_tag: vent.id_tag,
                              command: 'checks',
                              val: vent.checks ^ 2,
                            })
                          }
                        >
                          Internal
                        </ClassicButton>
                      </div>
                    </div>
                    <div className="line">
                      <div className="statusLabelWide">
                        External pressure target:
                      </div>
                      <div className="statusValue">
                        {precisionRound(vent.external, 4)} kPa
                      </div>
                      <ClassicButton
                        icon="gear"
                        onClick={() =>
                          act('command', {
                            id_tag: vent.id_tag,
                            command: 'set_external_pressure',
                          })
                        }
                      >
                        Set
                      </ClassicButton>
                      <ClassicButton
                        icon="arrowrefresh-1-n"
                        selected
                        onClick={() =>
                          act('command', {
                            id_tag: vent.id_tag,
                            command: 'set_external_pressure',
                            val: 101.325,
                          })
                        }
                      >
                        Reset
                      </ClassicButton>
                    </div>
                    <div className="line">
                      <div className="statusLabelWide">
                        Internal pressure target:
                      </div>
                      <div className="statusValue">
                        {precisionRound(vent.internal, 4)} kPa
                      </div>
                      <ClassicButton
                        icon="gear"
                        onClick={() =>
                          act('command', {
                            id_tag: vent.id_tag,
                            command: 'set_internal_pressure',
                          })
                        }
                      >
                        Set
                      </ClassicButton>
                      <ClassicButton
                        icon="arrowrefresh-1-n"
                        selected
                        onClick={() =>
                          act('command', {
                            id_tag: vent.id_tag,
                            command: 'set_internal_pressure',
                            val: 0,
                          })
                        }
                      >
                        Reset
                      </ClassicButton>
                    </div>
                  </div>
                ))
              ) : (
                <i>No vent pumps located in this area.</i>
              )}
            </>
          )}

          {screen === 3 && (
            <>
              <h3>Scrubbers</h3>
              {scrubbers.length ? (
                scrubbers.map((scrubber) => (
                  <div className="statusDisplay" key={scrubber.id_tag}>
                    <div className="line">
                      <b>{scrubber.name}:</b>
                    </div>
                    <div className="line">
                      <div className="statusLabel">Operating:</div>
                      <div className="statusValue">
                        <ClassicButton
                          icon="power"
                          selected={!!scrubber.power}
                          className={scrubber.power ? undefined : 'red'}
                          onClick={() =>
                            act('command', {
                              id_tag: scrubber.id_tag,
                              command: 'power',
                              val: scrubber.power ? 0 : 1,
                            })
                          }
                        >
                          {scrubber.power ? 'On' : 'Off'}
                        </ClassicButton>
                      </div>
                    </div>
                    <div className="line">
                      <div className="statusLabel">Type:</div>
                      <div className="statusValue">
                        {scrubber.scrubbing === 0 ? (
                          <ClassicButton
                            icon="arrowthickstop-1-s"
                            className="red"
                            onClick={() =>
                              act('command', {
                                id_tag: scrubber.id_tag,
                                command: 'scrubbing',
                                val: 1,
                              })
                            }
                          >
                            Siphoning
                          </ClassicButton>
                        ) : (
                          <ClassicButton
                            icon="transferthick-e-w"
                            selected
                            onClick={() =>
                              act('command', {
                                id_tag: scrubber.id_tag,
                                command: 'scrubbing',
                                val: 0,
                              })
                            }
                          >
                            Scrubbing
                          </ClassicButton>
                        )}
                      </div>
                    </div>
                    {scrubber.scrubbing === 1 && (
                      <div className="line">
                        <div className="statusLabel">Filtering:</div>
                        <div className="statusValue">
                          {gas_datums.map((gas) => {
                            const active = scrubber[`scrub_${gas.id}`] === 1;
                            return (
                              <ClassicButton
                                key={gas.id}
                                selected={active}
                                onClick={() =>
                                  act('command', {
                                    id_tag: scrubber.id_tag,
                                    command: gas.id,
                                    val: active ? 0 : 1,
                                  })
                                }
                              >
                                <span
                                  dangerouslySetInnerHTML={{
                                    __html: gasName(gas.short_name),
                                  }}
                                />
                              </ClassicButton>
                            );
                          })}
                        </div>
                      </div>
                    )}
                    <div className="line">
                      <div className="statusLabelWide">Pressure checks:</div>
                      <div className="statusValue">
                        <ClassicButton
                          icon="power"
                          selected={!!(scrubber.checks & 1)}
                          className={scrubber.checks & 1 ? undefined : 'red'}
                          onClick={() =>
                            act('command', {
                              id_tag: scrubber.id_tag,
                              command: 'checks',
                              val: scrubber.checks ^ 1,
                            })
                          }
                        >
                          External
                        </ClassicButton>
                        <ClassicButton
                          icon="power"
                          selected={!!(scrubber.checks & 2)}
                          className={scrubber.checks & 2 ? undefined : 'red'}
                          onClick={() =>
                            act('command', {
                              id_tag: scrubber.id_tag,
                              command: 'checks',
                              val: scrubber.checks ^ 2,
                            })
                          }
                        >
                          Internal
                        </ClassicButton>
                      </div>
                    </div>
                    <div className="line">
                      <div className="statusLabelWide">
                        External pressure target:
                      </div>
                      <div className="statusValue">
                        {precisionRound(scrubber.external, 4)} kPa
                      </div>
                      <ClassicButton
                        icon="gear"
                        onClick={() =>
                          act('command', {
                            id_tag: scrubber.id_tag,
                            command: 'set_external_pressure',
                          })
                        }
                      >
                        Set
                      </ClassicButton>
                      <ClassicButton
                        icon="arrowrefresh-1-n"
                        selected
                        onClick={() =>
                          act('command', {
                            id_tag: scrubber.id_tag,
                            command: 'set_external_pressure',
                            val: 101.325,
                          })
                        }
                      >
                        Reset
                      </ClassicButton>
                    </div>
                    <div className="line">
                      <div className="statusLabelWide">
                        Internal pressure target:
                      </div>
                      <div className="statusValue">
                        {precisionRound(scrubber.internal, 4)} kPa
                      </div>
                      <ClassicButton
                        icon="gear"
                        onClick={() =>
                          act('command', {
                            id_tag: scrubber.id_tag,
                            command: 'set_internal_pressure',
                          })
                        }
                      >
                        Set
                      </ClassicButton>
                      <ClassicButton
                        icon="arrowrefresh-1-n"
                        selected
                        onClick={() =>
                          act('command', {
                            id_tag: scrubber.id_tag,
                            command: 'set_internal_pressure',
                            val: 0,
                          })
                        }
                      >
                        Reset
                      </ClassicButton>
                    </div>
                  </div>
                ))
              ) : (
                <i>No scrubbers located in this area.</i>
              )}
            </>
          )}

          {screen === 4 && (
            <>
              <h3>System Mode</h3>
              <div className="statusDisplay">
                {modes.map((entry, index) => (
                  <div className="line" key={entry.name}>
                    <div className="statusLabel">
                      <ClassicButton
                        icon="gear"
                        selected={index + 1 === mode}
                        onClick={() => act('mode', { mode: index + 1 })}
                      >
                        {entry.name}
                      </ClassicButton>
                    </div>
                    <div className="statusValue">{entry.desc}</div>
                  </div>
                ))}
              </div>
              <h3>System Preset</h3>
              <div className="line">
                Cycle after changing preset{' '}
                {cycle_after_preset ? (
                  <ClassicButton
                    className="greenBackground"
                    onClick={() => act('toggle_cycle_after_preset')}
                  >
                    Yes
                  </ClassicButton>
                ) : (
                  <ClassicButton
                    className="redBackground"
                    onClick={() => act('toggle_cycle_after_preset')}
                  >
                    No
                  </ClassicButton>
                )}
              </div>
              <div className="statusDisplay">
                {presets.map((entry) => (
                  <div className="line" key={entry.name}>
                    <div className="statusLabel">
                      <ClassicButton
                        icon="gear"
                        selected={entry.name === preset}
                        onClick={() => act('preset', { preset: entry.name })}
                      >
                        {entry.name}
                      </ClassicButton>
                    </div>
                    <div className="statusValue">{entry.desc}</div>
                  </div>
                ))}
              </div>
              <div className="item">
                <div className="itemLabel">Automatic Fire Suppression:</div>
                <div className="itemContent">
                  <ClassicButton
                    icon="power"
                    selected={!!suppression_mode}
                    onClick={() => act('auto_suppress')}
                  >
                    On
                  </ClassicButton>
                  <ClassicButton
                    icon="close"
                    selected={!suppression_mode}
                    onClick={() => act('auto_suppress')}
                  >
                    Off
                  </ClassicButton>
                </div>
              </div>
            </>
          )}

          {screen === 5 && (
            <>
              <h3>Sensor Thresholds</h3>
              <div className="line">
                <ClassicButton
                  icon="arrowreturn-1-w"
                  onClick={() => act('reset_thresholds')}
                >
                  Reset
                </ClassicButton>
              </div>
              <div className="statusDisplay">
                <table>
                  <thead>
                    <tr>
                      <th>&nbsp;</th>
                      <th className="bad">min2</th>
                      <th className="average">min1</th>
                      <th className="average">max1</th>
                      <th className="bad">max2</th>
                    </tr>
                  </thead>
                  <tbody>
                    {thresholds.noteworthy_thresholds.map((row) => (
                      <tr key={row.id}>
                        <th>{row.name}</th>
                        {THRESHOLD_KEYS.map((key, index) =>
                          renderThresholdCell(
                            row.raw_values[key],
                            row.id,
                            index,
                          ),
                        )}
                      </tr>
                    ))}
                    <tr>
                      <th>Other Gases</th>
                      {thresholds.other_threshold.map((value, index) =>
                        renderThresholdCell(value, 'other', index),
                      )}
                    </tr>
                    <tr>
                      <th>Pressure</th>
                      {thresholds.pressure_threshold.map((value, index) =>
                        renderThresholdCell(value, 'pressure', index),
                      )}
                    </tr>
                    <tr>
                      <th>Temperature (K)</th>
                      {thresholds.temperature_threshold.map((value, index) =>
                        renderThresholdCell(value, 'temperature', index),
                      )}
                    </tr>
                  </tbody>
                </table>
              </div>
            </>
          )}
        </>
      )}
    </>
  );
};

export const AirAlarm = () => {
  const { act, data } = useBackend<Data>();

  return (
    <ClassicWindow width={580} height={410} scrollable>
      <AirAlarmContent act={act} data={data} />
      <div style={{ clear: 'both', height: '8px' }} />
    </ClassicWindow>
  );
};

export type AirAlarmData = Data;
