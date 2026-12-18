import { useBackend } from '../backend';
import { ClassicButton, ClassicDisplayBar, ClassicWindow } from '../layouts';

type DoorStatus = {
  state: string;
};

type Data = {
  chamber_pressure?: number;
  exterior_status?: DoorStatus;
  external_pressure?: number;
  interior_status?: DoorStatus;
  internal_pressure?: number;
  kind: string;
  processing?: number;
  purge?: number;
  secure?: number;
};

const pressureColor = (pressure: number) =>
  pressure < 80 || pressure > 120
    ? 'bad'
    : pressure < 95 || pressure > 110
      ? 'average'
      : 'good';

const PressureItem = (props: { label: string; pressure: number }) => {
  const { label, pressure } = props;

  return (
    <div className="item">
      <div className="itemLabel">{label}</div>
      <div className="itemContent">
        <ClassicDisplayBar
          value={pressure}
          max={200}
          color={pressureColor(pressure)}
        />
        <div className="statusValue">{pressure} kPa</div>
      </div>
    </div>
  );
};

export const AirlockConsole = () => {
  const { act, data } = useBackend<Data>();
  const {
    chamber_pressure = 0,
    exterior_status,
    external_pressure = 0,
    interior_status,
    internal_pressure = 0,
    kind,
    processing,
    purge,
    secure,
  } = data;

  const command = (value: string) => act('command', { command: value });
  const doorWidth = kind === 'door' ? 330 : 470;
  const doorHeight = kind === 'door' ? 220 : 290;

  return (
    <ClassicWindow width={doorWidth} height={doorHeight} scrollable>
      {kind === 'advanced' && (
        <>
          <div className="item" style={{ paddingTop: '10px' }}>
            <PressureItem
              label="External Pressure:"
              pressure={external_pressure}
            />
            <PressureItem
              label="Chamber Pressure:"
              pressure={chamber_pressure}
            />
            <PressureItem
              label="Internal Pressure:"
              pressure={internal_pressure}
            />
          </div>
          <div className="item" style={{ paddingTop: '10px' }}>
            <div className="item" style={{ width: 'auto', float: 'left' }}>
              <div className="itemContent">
                <ClassicButton
                  icon="arrowthickstop-1-w"
                  disabled={!!processing}
                  onClick={() => command('cycle_ext')}
                >
                  Cycle to Exterior
                </ClassicButton>
                <ClassicButton
                  icon="arrowthickstop-1-e"
                  disabled={!!processing}
                  onClick={() => command('cycle_int')}
                >
                  Cycle to Interior
                </ClassicButton>
              </div>
              <div className="itemContent" style={{ paddingTop: '2px' }}>
                <ClassicButton
                  icon="alert"
                  className={processing ? 'yellowBackground' : undefined}
                  onClick={() => command('force_ext')}
                >
                  Force exterior door
                </ClassicButton>
                <ClassicButton
                  icon="alert"
                  className={processing ? 'yellowBackground' : undefined}
                  onClick={() => command('force_int')}
                >
                  Force interior door
                </ClassicButton>
              </div>
            </div>
            <div style={{ paddingLeft: '10px', width: '80px', float: 'left' }}>
              <div className="item">
                <div
                  className="itemContent"
                  style={{ paddingBottom: '2px', width: 'auto' }}
                >
                  <ClassicButton
                    icon="refresh"
                    disabled={!!processing}
                    selected={!!purge}
                    onClick={() => command('purge')}
                  >
                    Purge
                  </ClassicButton>
                </div>
                <div className="itemContent" style={{ width: 'auto' }}>
                  <ClassicButton
                    icon={secure ? 'locked' : 'unlocked'}
                    disabled={!!processing}
                    selected={!!secure}
                    onClick={() => command('secure')}
                  >
                    Secure
                  </ClassicButton>
                </div>
              </div>
            </div>
            <div className="item" style={{ paddingTop: '10px' }}>
              <ClassicButton
                icon="cancel"
                disabled={!processing}
                className={processing ? 'redBackground' : undefined}
                onClick={() => command('abort')}
              >
                Abort
              </ClassicButton>
            </div>
          </div>
        </>
      )}

      {kind === 'simple' && (
        <>
          <div className="item" style={{ paddingTop: '10px' }}>
            <PressureItem
              label="Chamber Pressure:"
              pressure={chamber_pressure}
            />
          </div>
          <div className="item" style={{ paddingTop: '10px' }}>
            <div className="item">
              <div className="itemContent" style={{ width: '100%' }}>
                <ClassicButton
                  icon="arrowthickstop-1-w"
                  disabled={!!processing}
                  onClick={() => command('cycle_ext')}
                >
                  Cycle to Exterior
                </ClassicButton>
                <ClassicButton
                  icon="arrowthickstop-1-e"
                  disabled={!!processing}
                  onClick={() => command('cycle_int')}
                >
                  Cycle to Interior
                </ClassicButton>
              </div>
              <div
                className="itemContent"
                style={{ paddingTop: '2px', width: '100%' }}
              >
                <ClassicButton
                  icon="alert"
                  className={
                    interior_status?.state === 'open'
                      ? 'redBackground'
                      : processing
                        ? 'yellowBackground'
                        : undefined
                  }
                  onClick={() => command('force_ext')}
                >
                  Force exterior door
                </ClassicButton>
                <ClassicButton
                  icon="alert"
                  className={
                    exterior_status?.state === 'open'
                      ? 'redBackground'
                      : processing
                        ? 'yellowBackground'
                        : undefined
                  }
                  onClick={() => command('force_int')}
                >
                  Force interior door
                </ClassicButton>
              </div>
              <div className="itemContent" style={{ width: 'auto' }}>
                <ClassicButton
                  icon={secure ? 'locked' : 'unlocked'}
                  disabled={!!processing}
                  selected={!!secure}
                  onClick={() => command('secure')}
                >
                  Secure
                </ClassicButton>
              </div>
            </div>
            <div className="item" style={{ paddingTop: '10px', width: '100%' }}>
              <ClassicButton
                icon="cancel"
                disabled={!processing}
                className={processing ? 'redBackground' : undefined}
                onClick={() => command('abort')}
              >
                Abort
              </ClassicButton>
            </div>
          </div>
        </>
      )}

      {kind === 'door' && (
        <>
          <div className="item" style={{ paddingTop: '10px' }}>
            <div className="item">
              <div className="itemLabel" style={{ width: '150px' }}>
                Exterior Door Status:{' '}
              </div>
              <div className="statusValue">
                {exterior_status?.state === 'closed' ? 'Locked' : 'Open'}
              </div>
            </div>
            <div className="item">
              <div className="itemLabel" style={{ width: '150px' }}>
                Interior Door Status:{' '}
              </div>
              <div className="statusValue">
                {interior_status?.state === 'closed' ? 'Locked' : 'Open'}
              </div>
            </div>
          </div>
          <div className="item" style={{ paddingTop: '10px' }}>
            <div className="item">
              <div className="itemContent" style={{ width: '100%' }}>
                {exterior_status?.state === 'open' ? (
                  <ClassicButton
                    icon="alert"
                    disabled={!!processing}
                    onClick={() => command('force_ext')}
                  >
                    Lock Exterior Door
                  </ClassicButton>
                ) : (
                  <ClassicButton
                    icon="arrowthickstop-1-w"
                    disabled={!!processing}
                    onClick={() => command('cycle_ext_door')}
                  >
                    Cycle to Exterior
                  </ClassicButton>
                )}
                {interior_status?.state === 'open' ? (
                  <ClassicButton
                    icon="alert"
                    disabled={!!processing}
                    onClick={() => command('force_int')}
                  >
                    Lock Interior Door
                  </ClassicButton>
                ) : (
                  <ClassicButton
                    icon="arrowthickstop-1-e"
                    disabled={!!processing}
                    onClick={() => command('cycle_int_door')}
                  >
                    Cycle to Interior
                  </ClassicButton>
                )}
              </div>
            </div>
          </div>
        </>
      )}

      {kind === 'pressure' && (
        <>
          <div className="item" style={{ paddingTop: '10px' }}>
            <PressureItem
              label="Chamber Pressure:"
              pressure={chamber_pressure}
            />
          </div>
          <div className="item" style={{ paddingTop: '10px' }}>
            <div className="item">
              <div className="itemContent" style={{ width: '100%' }}>
                <ClassicButton
                  icon="arrowthickstop-1-w"
                  disabled={!!processing}
                  onClick={() => command('cycle_ext')}
                >
                  Depressurize
                </ClassicButton>
                <ClassicButton
                  icon="arrowthickstop-1-e"
                  disabled={!!processing}
                  onClick={() => command('cycle_int')}
                >
                  Pressurize
                </ClassicButton>
              </div>
            </div>
            <div className="item" style={{ paddingTop: '10px', width: '100%' }}>
              <ClassicButton
                icon="cancel"
                disabled={!processing}
                className={processing ? 'redBackground' : undefined}
                onClick={() => command('abort')}
              >
                Abort
              </ClassicButton>
            </div>
          </div>
        </>
      )}
    </ClassicWindow>
  );
};
