import { useBackend } from '../backend';
import {
  ClassicButton,
  ClassicDisplayBar,
  ClassicItem,
  ClassicWindow,
} from '../layouts';

type HoldingTank = {
  name: string;
  tankPressure: number;
};

type Data = {
  canLabel: number;
  hasHoldingTank: number;
  holdingTank?: HoldingTank;
  maxReleasePressure: number;
  minReleasePressure: number;
  name: string;
  portConnected: number;
  releasePressure: number;
  tankPressure: number;
  valveOpen: number;
};

export const Canister = () => {
  const { act, data } = useBackend<Data>();
  const {
    canLabel,
    hasHoldingTank,
    holdingTank,
    maxReleasePressure,
    minReleasePressure,
    name,
    portConnected,
    releasePressure,
    tankPressure,
    valveOpen,
  } = data;

  return (
    <ClassicWindow width={480} height={400} scrollable>
      <h3>Tank Status</h3>
      <div className="item">
        <div className="itemLabel">Tank Label:</div>
        <div className="itemContent">
          <div style={{ float: 'left', width: '180px' }}>{name}</div>{' '}
          <ClassicButton
            icon="pencil"
            disabled={!canLabel}
            onClick={() => act('relabel')}
          >
            Relabel
          </ClassicButton>
        </div>
      </div>

      <ClassicItem label="Tank Pressure:">{tankPressure} kPa</ClassicItem>

      <ClassicItem label="Port Status:">
        {portConnected ? (
          <span className="good">Connected to external port</span>
        ) : (
          <span className="average">Disconnected from external port</span>
        )}
      </ClassicItem>

      <h3>Holding Tank Status</h3>
      {hasHoldingTank && holdingTank ? (
        <>
          <div className="item">
            <div className="itemLabel">Tank Label:</div>
            <div className="itemContent">
              <div style={{ float: 'left', width: '180px' }}>
                {holdingTank.name}
              </div>{' '}
              <ClassicButton icon="eject" onClick={() => act('remove_tank')}>
                Eject
              </ClassicButton>
            </div>
          </div>
          <ClassicItem label="Tank Pressure:">
            {holdingTank.tankPressure} kPa
          </ClassicItem>
        </>
      ) : (
        <>
          <div className="item">
            <span className="average">
              <i>No holding tank inserted.</i>
            </span>
          </div>
          <div className="item">&nbsp;</div>
        </>
      )}

      <h3>Release Valve Status</h3>
      <ClassicItem label="Release Pressure:">
        <ClassicDisplayBar
          value={releasePressure}
          min={minReleasePressure}
          max={maxReleasePressure}
        />
        <div style={{ clear: 'both', paddingTop: '4px' }}>
          <ClassicButton
            disabled={releasePressure <= minReleasePressure}
            onClick={() => act('pressure_adj', { value: -1000 })}
          >
            -
          </ClassicButton>
          <ClassicButton
            disabled={releasePressure <= minReleasePressure}
            onClick={() => act('pressure_adj', { value: -100 })}
          >
            -
          </ClassicButton>
          <ClassicButton
            disabled={releasePressure <= minReleasePressure}
            onClick={() => act('pressure_adj', { value: -10 })}
          >
            -
          </ClassicButton>
          <ClassicButton
            disabled={releasePressure <= minReleasePressure}
            onClick={() => act('pressure_adj', { value: -1 })}
          >
            -
          </ClassicButton>
          <div style={{ float: 'left', width: '80px', textAlign: 'center' }}>
            &nbsp;{releasePressure} kPa&nbsp;
          </div>
          <ClassicButton
            disabled={releasePressure >= maxReleasePressure}
            onClick={() => act('pressure_adj', { value: 1 })}
          >
            +
          </ClassicButton>
          <ClassicButton
            disabled={releasePressure >= maxReleasePressure}
            onClick={() => act('pressure_adj', { value: 10 })}
          >
            +
          </ClassicButton>
          <ClassicButton
            disabled={releasePressure >= maxReleasePressure}
            onClick={() => act('pressure_adj', { value: 100 })}
          >
            +
          </ClassicButton>
          <ClassicButton
            disabled={releasePressure >= maxReleasePressure}
            onClick={() => act('pressure_adj', { value: 1000 })}
          >
            +
          </ClassicButton>
        </div>
      </ClassicItem>

      <ClassicItem label="Release Valve:">
        <ClassicButton
          icon="unlocked"
          selected={!!valveOpen}
          onClick={() => act('toggle')}
        >
          Open
        </ClassicButton>
        <ClassicButton
          icon="locked"
          selected={!valveOpen}
          onClick={() => act('toggle')}
        >
          Close
        </ClassicButton>
      </ClassicItem>

      <ClassicItem label="Target:">
        {hasHoldingTank ? 'Holding tank' : 'Atmos'}
      </ClassicItem>
    </ClassicWindow>
  );
};
