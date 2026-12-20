import { useBackend } from '../backend';
import { ClassicButton, ClassicWindow } from '../layouts';

type Device = {
  location_text: string;
  tag: string;
};

type Data = {
  autorefresh: number;
  beacon_active?: number;
  beacon_cooldown?: number;
  beacon_ready?: number;
  beacon_time_remaining?: number;
  devices: Device[];
  emped: number;
  gpstag: string;
  location_text: string;
  transmitting: number;
};

export const GpsClassic = () => {
  const { act, data } = useBackend<Data>();
  const {
    autorefresh,
    beacon_active,
    beacon_cooldown,
    beacon_ready,
    beacon_time_remaining,
    devices,
    emped,
    gpstag,
    location_text,
    transmitting,
  } = data;

  return (
    <ClassicWindow width={530} height={600} scrollable>
      {!!emped && (
        <div className="mask">
          <div className="maskContent" style={{ margin: '160px 0' }}>
            <h1>
              <span className="bad">ERROR</span>
            </h1>
            <h3>Bluespace module failure. Attempting to recalibrate...</h3>
          </div>
        </div>
      )}

      <h3>Settings</h3>
      {!transmitting ? (
        <>
          This unit is currently <span className="bad">OFFLINE.</span>
          <ClassicButton icon="power" onClick={() => act('turn_on')}>
            Turn on
          </ClassicButton>
        </>
      ) : (
        <>
          <div className="item">
            <div className="itemLabel">Tag:</div>
            <div className="itemContent">
              <ClassicButton icon="pencil" onClick={() => act('set_tag')}>
                {gpstag}
              </ClassicButton>
            </div>
          </div>
          <div className="item">
            <div className="itemLabel">Auto-refresh:</div>
            <div className="itemContent">
              <ClassicButton
                icon="refresh"
                onClick={() => act('toggle_refresh')}
              >
                {autorefresh ? 'On' : 'Off'}
              </ClassicButton>
            </div>
          </div>
          {beacon_ready !== undefined && (
            <div className="item">
              <div className="itemLabel">Distress Beacon:</div>
              <div className="itemContent">
                {beacon_active ? (
                  <ClassicButton
                    icon="times-circle"
                    onClick={() => act('cancel_beacon')}
                  >
                    Cancel Beacon ({beacon_time_remaining}s remaining)
                  </ClassicButton>
                ) : beacon_ready ? (
                  <ClassicButton
                    icon="alert"
                    onClick={() => act('distress_beacon')}
                  >
                    Activate Beacon
                  </ClassicButton>
                ) : (
                  <span className="average">Cooldown: {beacon_cooldown}s</span>
                )}
              </div>
            </div>
          )}

          <h3>Detected signals</h3>
          <div className="item">
            <div className="itemLabelNarrow">{gpstag}</div>
            <div className="itemContentWide">{location_text}</div>
          </div>
          {devices.map((device, index) => (
            <div className="item" key={`${device.tag}-${index}`}>
              <div className="itemLabelNarrow">{device.tag}</div>
              <div className="itemContentWide">{device.location_text}</div>
            </div>
          ))}
          {!devices.length && <i>No signal detected.</i>}
        </>
      )}
    </ClassicWindow>
  );
};
