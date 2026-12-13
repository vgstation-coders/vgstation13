import { useRef, useState } from 'react';

import { useBackend } from '../backend';
import { ClassicButton, ClassicWindow } from '../layouts';
import { sanitizeText } from '../sanitize';
import { AirAlarmContent, AirAlarmData } from './AirAlarm';

type Act = (action: string, params?: object) => void;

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

type Preset = {
  core: number;
  desc: string;
  name: string;
  noteworthy_thresholds: ThresholdRow[];
  other_threshold: number[];
  pressure_threshold: number[];
  scrubbed_gases: string[];
  target_temperature: number;
  temperature_threshold: number[];
};

type AlarmListEntry = {
  ID: string;
  area: string;
  danger: number;
  name: string;
  x: number;
  y: number;
  z: number;
};

type BluespacePipe = {
  name: string;
  x: number;
  y: number;
  z: number;
};

type Data = Partial<AirAlarmData> & {
  aca_screen: number;
  admin_access: number;
  alarm: string | null;
  alarms?: AlarmListEntry[];
  bspipe_exist?: number;
  bspipes: BluespacePipe[];
  emagged: number;
  gas_datums: GasDatum[];
  logged_in: number;
  login_name?: string | null;
  map_name: string;
  map_z: number;
  map_zlevels: number[];
  minimap_tiles: number;
  name?: string;
  presets: Preset[];
  selected_preset: Preset | null;
  selected_preset_name: string | null;
  show_map: number;
  worldmaxx: number;
  worldmaxy: number;
};

const dangerClass = (level: number) =>
  level === 0 ? 'good' : level === 1 ? 'average' : 'bad';

const dangerText = (level: number) =>
  level === 0 ? 'Good' : level === 1 ? 'Minor Alert' : 'Major Alert';

const precisionRound = (value: number, places: number) => {
  const multiplier = Math.pow(10, places);
  return Math.round(value * multiplier) / multiplier;
};

// Gas short names are HTML-formatted (e.g. O<sub>2</sub>) by XGM.
const gasName = (name: string) =>
  sanitizeText(name, false, ['b', 'i', 'u', 'span', 'sub', 'sup', 'br']);

const THRESHOLD_KEYS = ['min2', 'min1', 'max1', 'max2'] as const;
const ZOOM_LEVELS: [number, string][] = [
  [4, 'x1.0'],
  [6, 'x1.5'],
  [8, 'x2.0'],
  [12, 'x2.5'],
];

const LoggedInLine = (props: {
  emagged: number;
  login_name?: string | null;
  onLogout: () => void;
}) => {
  const { emagged, login_name, onLogout } = props;

  return (
    <div className="line">
      Logged in as: <b>{login_name}</b>{' '}
      <ClassicButton icon="locked" disabled={!!emagged} onClick={onLogout}>
        Log out
      </ClassicButton>
    </div>
  );
};

const MapView = (props: {
  admin_access: number;
  alarms?: AlarmListEntry[];
  bspipe_exist?: number;
  emagged: number;
  login_name?: string | null;
  map_name: string;
  map_z: number;
  map_zlevels: number[];
  minimap_tiles: number;
  onLogout: () => void;
  onSelectAlarm: (id: string) => void;
  onSelectZ: (z: number) => void;
  onShowBluespace: () => void;
  onShowDetail: () => void;
  onShowPresets: () => void;
  worldmaxx: number;
  worldmaxy: number;
}) => {
  const {
    admin_access,
    alarms,
    bspipe_exist,
    emagged,
    login_name,
    map_name,
    map_z,
    map_zlevels,
    minimap_tiles,
    onLogout,
    onSelectAlarm,
    onSelectZ,
    onShowBluespace,
    onShowDetail,
    onShowPresets,
    worldmaxx,
    worldmaxy,
  } = props;

  // The z level lives on the server (mapZLevel), like NanoUI's map did, so it
  // survives closing and reopening the window; the zoom stays client-side.
  const [zoom, setZoom] = useState(4);
  const [pan, setPan] = useState({ x: 0, y: 0 });
  const dragRef = useRef<{
    panX: number;
    panY: number;
    x: number;
    y: number;
  } | null>(null);

  const scaledWidth = worldmaxx * zoom;
  const scaledHeight = worldmaxy * zoom;
  const markers = (alarms ?? []).filter((alarm) => alarm.z === map_z);

  return (
    <>
      <LoggedInLine
        emagged={emagged}
        login_name={login_name}
        onLogout={onLogout}
      />
      <div className="line">
        <ClassicButton icon="script" onClick={onShowDetail}>
          Show Detail List
        </ClassicButton>
        {!!bspipe_exist && (
          <ClassicButton icon="script" onClick={onShowBluespace}>
            Show Bluespace Caps List
          </ClassicButton>
        )}
        {!!admin_access && (
          <ClassicButton icon="gear" onClick={onShowPresets}>
            Show Presets Panel
          </ClassicButton>
        )}
        <div style={{ float: 'right', width: '365px' }}>
          <span style={{ float: 'left' }}>Z Level:&nbsp;</span>
          {map_zlevels.map((z) => (
            <ClassicButton
              key={z}
              selected={map_z === z}
              onClick={() => onSelectZ(z)}
            >
              {z}
            </ClassicButton>
          ))}
          <span style={{ float: 'left' }}>Zoom Level:&nbsp;</span>
          {ZOOM_LEVELS.map(([level, label]) => (
            <ClassicButton
              key={level}
              onClick={() => {
                setZoom(level);
                setPan({ x: 0, y: 0 });
              }}
            >
              {label}
            </ClassicButton>
          ))}
        </div>
      </div>
      <div className="mapWrapper">
        <div
          className="mapContainer"
          onMouseDown={(event) => {
            dragRef.current = {
              panX: pan.x,
              panY: pan.y,
              x: event.clientX,
              y: event.clientY,
            };
          }}
          onMouseMove={(event) => {
            const drag = dragRef.current;
            if (!drag) {
              return;
            }
            setPan({
              x: drag.panX + event.clientX - drag.x,
              y: drag.panY + event.clientY - drag.y,
            });
          }}
          onMouseUp={() => {
            dragRef.current = null;
          }}
          onMouseLeave={() => {
            dragRef.current = null;
          }}
        >
          <div
            className="mapLayer"
            style={{
              width: `${worldmaxx}px`,
              height: `${worldmaxy}px`,
              left: `calc(50% + ${pan.x}px)`,
              top: `calc(50% + ${pan.y}px)`,
              marginLeft: `${-Math.floor(scaledWidth / 2)}px`,
              marginTop: `${-Math.floor(scaledHeight / 2)}px`,
              transform: `scale(${zoom})`,
            }}
          >
            <img
              className="mapImage"
              src={`${map_name}${map_z}.png`}
              style={{
                width: `${minimap_tiles}px`,
                height: `${minimap_tiles}px`,
              }}
              draggable={false}
            />
            <div
              className="mapContent"
              style={{ width: `${worldmaxx}px`, height: `${worldmaxy}px` }}
            >
              {markers.map((alarm) => (
                <div
                  key={alarm.ID}
                  className={`linkActive mapIcon16 icon-airalarm ${dangerClass(alarm.danger)}`}
                  style={{
                    left: `${alarm.x}px`,
                    bottom: `${alarm.y}px`,
                  }}
                  title={`${alarm.name} (${dangerText(alarm.danger)} ${alarm.area}: ${alarm.x}, ${alarm.y})`}
                  onClick={(event) => {
                    event.stopPropagation();
                    onSelectAlarm(alarm.ID);
                  }}
                />
              ))}
            </div>
          </div>
        </div>
      </div>
    </>
  );
};

const PresetThresholdCell = (props: {
  act: Act;
  env: string;
  index: number;
  value: number;
}) => {
  const { act, env, index, value } = props;

  return (
    <td>
      <ClassicButton
        onClick={() =>
          act('set_preset_setting', {
            set_preset_setting: env,
            index: index + 1,
          })
        }
      >
        {value >= 0 ? precisionRound(value, 4) : 'OFF'}
      </ClassicButton>
    </td>
  );
};

export const AtmosControl = () => {
  const { act, data } = useBackend<Data>();
  const {
    aca_screen,
    admin_access,
    alarms,
    alarm,
    bspipe_exist,
    bspipes = [],
    emagged,
    gas_datums = [],
    logged_in,
    login_name,
    map_name,
    map_z,
    map_zlevels = [],
    minimap_tiles,
    name,
    presets = [],
    selected_preset,
    selected_preset_name,
    show_map,
    worldmaxx,
    worldmaxy,
  } = data;

  const openScreen = (screen: number) => {
    act('show_map', { show_map: 0 });
    act('set_screen', { set_screen: screen });
  };

  // The old "Show Tracker Map" link sent reset=1 together with showMap=1, which also
  // cleared the alarm the window had opened; keep both so leaving the map lands on the
  // alarm list instead of the alarm you were looking at before.
  const openMap = () => {
    act('reset');
    act('show_map', { show_map: 1 });
  };

  if (!logged_in) {
    return (
      <ClassicWindow width={900} height={800} scrollable>
        <div className="line">
          <ClassicButton icon="unlocked" onClick={() => act('login')}>
            Log in
          </ClassicButton>
        </div>
      </ClassicWindow>
    );
  }

  const header = (
    <div className="line">
      <ClassicButton icon="pin-s" onClick={openMap}>
        Show Tracker Map
      </ClassicButton>
      {aca_screen !== 1 && (
        <ClassicButton icon="script" onClick={() => openScreen(1)}>
          Show Detail List
        </ClassicButton>
      )}
      {aca_screen !== 3 && !!bspipe_exist && (
        <ClassicButton icon="script" onClick={() => openScreen(3)}>
          Show Bluespace Caps List
        </ClassicButton>
      )}
      {aca_screen !== 2 && !!admin_access && (
        <ClassicButton icon="gear" onClick={() => openScreen(2)}>
          Show Presets Panel
        </ClassicButton>
      )}
      {aca_screen !== 2 && !!admin_access && (
        <ClassicButton
          icon="alert"
          className="floatRight"
          onClick={() => act('set_mass_mode')}
        >
          Mass Set Mode
        </ClassicButton>
      )}
    </div>
  );

  return (
    <ClassicWindow width={900} height={800} scrollable>
      {!!show_map ? (
        <MapView
          admin_access={admin_access}
          alarms={alarms}
          bspipe_exist={bspipe_exist}
          emagged={emagged}
          login_name={login_name}
          map_name={map_name}
          map_z={map_z}
          map_zlevels={map_zlevels}
          minimap_tiles={minimap_tiles}
          onLogout={() => {
            act('show_map', { show_map: 0 });
            act('logout');
          }}
          onSelectAlarm={(id) => {
            act('show_map', { show_map: 0 });
            act('alarm', { alarm: id });
          }}
          onSelectZ={(z) => act('mapZLevel', { mapZLevel: z })}
          onShowBluespace={() => openScreen(3)}
          onShowDetail={() => openScreen(1)}
          onShowPresets={() => openScreen(2)}
          worldmaxx={worldmaxx}
          worldmaxy={worldmaxy}
        />
      ) : (
        <>
          <LoggedInLine
            emagged={emagged}
            login_name={login_name}
            onLogout={() => act('logout')}
          />
          {aca_screen === 2 && (
            <>
              <div className="line">
                <ClassicButton icon="pin-s" onClick={openMap}>
                  Show Tracker Map
                </ClassicButton>
                <ClassicButton icon="script" onClick={() => openScreen(1)}>
                  Show Detail List
                </ClassicButton>
                {!!bspipe_exist && (
                  <ClassicButton icon="script" onClick={() => openScreen(3)}>
                    Show Bluespace Caps List
                  </ClassicButton>
                )}
              </div>
              <div className="line">
                <h3>System Presets</h3>
              </div>
              <div className="statusDisplay">
                {presets.map((preset) => (
                  <div className="line" key={preset.name}>
                    <div className="statusLabel">
                      <ClassicButton
                        selected={preset.name === selected_preset_name}
                        onClick={() =>
                          act('select_preset', {
                            select_preset: preset.name,
                          })
                        }
                      >
                        {preset.name}
                      </ClassicButton>
                    </div>
                    <div className="statusValue">{preset.desc}</div>
                  </div>
                ))}
                <div className="line">
                  <div className="statusLabel">
                    <ClassicButton
                      icon="plus"
                      onClick={() => act('add_preset')}
                    >
                      Add New
                    </ClassicButton>
                  </div>
                </div>
              </div>
              {!!selected_preset && (
                <>
                  <div className="line">
                    <h3>Preset Settings</h3>
                  </div>
                  <div className="line">
                    <b>
                      <span className="red">
                        Remember to save your changes!
                      </span>
                    </b>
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
                        {selected_preset.noteworthy_thresholds.map((row) => (
                          <tr key={row.id}>
                            <th>{row.name}</th>
                            {THRESHOLD_KEYS.map((key, index) => (
                              <PresetThresholdCell
                                key={key}
                                act={act}
                                env={row.id}
                                index={index}
                                value={row.raw_values[key]}
                              />
                            ))}
                          </tr>
                        ))}
                        <tr>
                          <th>Other Gases</th>
                          {selected_preset.other_threshold.map(
                            (value, index) => (
                              <PresetThresholdCell
                                key={`other-${index}`}
                                act={act}
                                env="other"
                                index={index}
                                value={value}
                              />
                            ),
                          )}
                        </tr>
                        <tr>
                          <th>Pressure</th>
                          {selected_preset.pressure_threshold.map(
                            (value, index) => (
                              <PresetThresholdCell
                                key={`pressure-${index}`}
                                act={act}
                                env="pressure"
                                index={index}
                                value={value}
                              />
                            ),
                          )}
                        </tr>
                        <tr>
                          <th>Temperature (K)</th>
                          {selected_preset.temperature_threshold.map(
                            (value, index) => (
                              <PresetThresholdCell
                                key={`temperature-${index}`}
                                act={act}
                                env="temperature"
                                index={index}
                                value={value}
                              />
                            ),
                          )}
                        </tr>
                      </tbody>
                    </table>
                    <div className="line">
                      <div className="statusLabel">Target temperature:</div>
                      <div className="statusValue">
                        <ClassicButton
                          icon="carat-2-n-s"
                          onClick={() =>
                            act('set_preset_setting', {
                              set_preset_setting: 'target_temperature',
                            })
                          }
                        >
                          {precisionRound(
                            selected_preset.target_temperature - 273.15,
                            4,
                          )}{' '}
                          C
                        </ClassicButton>
                      </div>
                    </div>
                    <div className="line">
                      <div className="statusLabel">Scrubbed gases:</div>
                      <div className="statusValue">
                        {gas_datums.map((gas) => {
                          const active =
                            selected_preset.scrubbed_gases.includes(gas.id);
                          return (
                            <ClassicButton
                              key={gas.id}
                              selected={active}
                              onClick={() =>
                                act('set_preset_setting', {
                                  set_preset_setting: 'scrubbed_gases',
                                  gas: gas.id,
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
                  </div>
                  <div className="line">
                    <ClassicButton
                      icon="disk"
                      onClick={() => act('save_preset_setting')}
                    >
                      Save
                    </ClassicButton>
                    {!!selected_preset.core ? (
                      <ClassicButton
                        icon="arrowreturn-1-w"
                        onClick={() => act('reset_preset')}
                      >
                        Reset
                      </ClassicButton>
                    ) : (
                      <>
                        <ClassicButton
                          icon="gear"
                          onClick={() => act('rename_preset')}
                        >
                          Edit Name/Desc.
                        </ClassicButton>
                        <ClassicButton
                          icon="trash"
                          onClick={() => act('delete_preset')}
                        >
                          Delete
                        </ClassicButton>
                      </>
                    )}
                    {!!admin_access && (
                      <ClassicButton
                        icon="arrowthick-1-n"
                        onClick={() => act('apply_preset_batch')}
                      >
                        Batch Apply
                      </ClassicButton>
                    )}
                  </div>
                </>
              )}
            </>
          )}

          {aca_screen === 1 && (
            <>
              {header}
              {!alarm ? (
                <>
                  <h3>Atmospherics Control</h3>
                  <div className="statusDisplay">
                    {(alarms ?? []).map((entry) => (
                      <div className="line" key={entry.ID}>
                        <div
                          className={`statusValue ${dangerClass(entry.danger)}`}
                        >
                          {entry.name}
                        </div>
                        <ClassicButton
                          icon="gear"
                          className="floatRight"
                          onClick={() => act('alarm', { alarm: entry.ID })}
                        >
                          Access
                        </ClassicButton>
                      </div>
                    ))}
                  </div>
                </>
              ) : (
                <>
                  <ClassicButton icon="gear" onClick={() => act('reset')}>
                    Main Menu
                  </ClassicButton>
                  <h3>{name}</h3>
                  <AirAlarmContent
                    act={act}
                    data={data as unknown as AirAlarmData}
                  />
                </>
              )}
            </>
          )}

          {aca_screen === 3 && (
            <>
              {header}
              <h3>Bluespace Pipes Locations</h3>
              <div className="statusDisplay">
                {bspipes.map((pipe) => (
                  <div
                    className="line"
                    key={`${pipe.name}-${pipe.x}-${pipe.y}-${pipe.z}`}
                  >
                    <div className="statusValue good">{pipe.name}</div>
                    <div className="floatRight">
                      X: {pipe.x}, Y: {pipe.y}, Z: {pipe.z}
                    </div>
                  </div>
                ))}
              </div>
            </>
          )}
        </>
      )}
    </ClassicWindow>
  );
};
