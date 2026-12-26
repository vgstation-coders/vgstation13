import { decodeHtmlEntities } from 'tgui-core/string';

import { useBackend } from '../backend';
import { ClassicButton, ClassicNotice, ClassicWindow } from '../layouts';

type Data = {
  active_power_usage: number;
  emergency_insert_ready: number;
  fuel_usage: number;
  has_assembly: number;
  id_tag: string;
  injecting: number;
  locked: number;
  power_received: number;
  power_status_class: string;
  remote_access_enabled: number;
};

const precisionRound = (value: number, places: number) => {
  const multiplier = Math.pow(10, places);
  return Math.round(value * multiplier) / multiplier;
};

export const RustFuelInjector = () => {
  const { act, data } = useBackend<Data>();
  const {
    active_power_usage,
    emergency_insert_ready,
    fuel_usage,
    has_assembly,
    id_tag,
    injecting,
    locked,
    power_received,
    power_status_class,
    remote_access_enabled,
  } = data;

  return (
    <ClassicWindow width={500} height={360} scrollable>
      {locked ? (
        <ClassicNotice>Swipe card to unlock.</ClassicNotice>
      ) : (
        <>
          <ClassicNotice>
            Remember to lock with ID card after use.
          </ClassicNotice>

          <div className="statusDisplay">
            <div className="line">
              <div className="statusLabel">ID tag:</div>
              <div className="statusValue">
                <ClassicButton icon="pencil" onClick={() => act('modify_tag')}>
                  {decodeHtmlEntities(id_tag)}
                </ClassicButton>
              </div>
            </div>
          </div>

          <div className="statusDisplay">
            <div className="line">
              <div className="statusLabel">Power status:</div>
              <div className="statusValue">
                <span className={power_status_class}>
                  {power_received}/{active_power_usage} W
                </span>
              </div>
            </div>
          </div>

          <div className="statusDisplay">
            <div className="line">
              <div className="statusLabel">Injector status:</div>
              <div className="statusValue">
                <ClassicButton
                  icon="power"
                  selected={!!injecting}
                  onClick={() => act('toggle_injecting')}
                >
                  {injecting ? 'Injecting' : 'Standby'}
                </ClassicButton>
              </div>
            </div>
            <div className="line">
              <div className="statusLabel">Remote control:</div>
              <div className="statusValue">
                <ClassicButton
                  icon="gear"
                  selected={!!remote_access_enabled}
                  onClick={() => act('toggle_remote')}
                >
                  {remote_access_enabled ? 'Enabled' : 'Disabled'}
                </ClassicButton>
              </div>
            </div>
          </div>

          <div className="statusDisplay">
            <div className="line">
              <div className="statusLabel">Fuel consumption:</div>
              <div className="statusValue">
                {precisionRound(fuel_usage, 4)}%
                <ClassicButton icon="pencil" onClick={() => act('fuel_usage')}>
                  Change
                </ClassicButton>
              </div>
            </div>
          </div>

          <div className="statusDisplay">
            <div className="line">
              <div className="statusLabel">Fuel assembly port status:</div>
              <div className="statusValue">
                {has_assembly ? (
                  <>
                    <span className="good">Found</span>
                    <ClassicButton
                      icon="eject"
                      onClick={() => act('emergency_fuel_assembly')}
                    >
                      Emergency eject
                    </ClassicButton>
                  </>
                ) : (
                  <>
                    <span className="bad">Not found</span>
                    <ClassicButton
                      icon={emergency_insert_ready ? 'close' : 'transfer-e-w'}
                      onClick={() => act('emergency_fuel_assembly')}
                    >
                      {emergency_insert_ready
                        ? 'Cancel emergency insertion'
                        : 'Begin emergency insertion'}
                    </ClassicButton>
                  </>
                )}
                <ClassicButton
                  icon={has_assembly ? 'eject' : 'arrowstop-1-s'}
                  onClick={() => act('fuel_assembly')}
                >
                  {has_assembly
                    ? 'Eject assembly to port'
                    : 'Draw assembly from port'}
                </ClassicButton>
              </div>
            </div>
          </div>
        </>
      )}
    </ClassicWindow>
  );
};
