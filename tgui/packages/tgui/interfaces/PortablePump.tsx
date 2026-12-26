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
  hasHoldingTank: number;
  holdingTank?: HoldingTank;
  maxpressure: number;
  minpressure: number;
  on: number;
  portConnected: number;
  pump_dir: number;
  tankPressure: number;
  targetpressure: number;
};

export const PortablePump = () => {
  const { act, data } = useBackend<Data>();
  const {
    hasHoldingTank,
    holdingTank,
    maxpressure,
    minpressure,
    on,
    portConnected,
    pump_dir,
    tankPressure,
    targetpressure,
  } = data;

  return (
    <ClassicWindow width={480} height={400} scrollable>
      <h3>Pump Status</h3>
      <ClassicItem label="Tank Pressure:">{tankPressure} kPa</ClassicItem>
      <ClassicItem label="Port Status:">
        {portConnected ? (
          <span className="good">Connected</span>
        ) : (
          <span className="average">Disconnected</span>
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

      <h3>Power Regulator Status</h3>
      <ClassicItem label="Target Pressure:">
        <ClassicDisplayBar
          value={targetpressure}
          min={minpressure}
          max={maxpressure}
        />
        <div style={{ clear: 'both', paddingTop: '4px' }}>
          <ClassicButton
            disabled={targetpressure <= minpressure}
            onClick={() => act('pressure_adj', { value: -1000 })}
          >
            -
          </ClassicButton>
          <ClassicButton
            disabled={targetpressure <= minpressure}
            onClick={() => act('pressure_adj', { value: -100 })}
          >
            -
          </ClassicButton>
          <ClassicButton
            disabled={targetpressure <= minpressure}
            onClick={() => act('pressure_adj', { value: -10 })}
          >
            -
          </ClassicButton>
          <ClassicButton
            disabled={targetpressure <= minpressure}
            onClick={() => act('pressure_adj', { value: -1 })}
          >
            -
          </ClassicButton>
          <div style={{ float: 'left', width: '80px', textAlign: 'center' }}>
            &nbsp;{targetpressure} kPa&nbsp;
          </div>
          <ClassicButton
            disabled={targetpressure >= maxpressure}
            onClick={() => act('pressure_adj', { value: 1 })}
          >
            +
          </ClassicButton>
          <ClassicButton
            disabled={targetpressure >= maxpressure}
            onClick={() => act('pressure_adj', { value: 10 })}
          >
            +
          </ClassicButton>
          <ClassicButton
            disabled={targetpressure >= maxpressure}
            onClick={() => act('pressure_adj', { value: 100 })}
          >
            +
          </ClassicButton>
          <ClassicButton
            disabled={targetpressure >= maxpressure}
            onClick={() => act('pressure_adj', { value: 1000 })}
          >
            +
          </ClassicButton>
        </div>
      </ClassicItem>

      <ClassicItem label="Power Switch:">
        <ClassicButton
          icon="unlocked"
          selected={!!on}
          onClick={() => act('power')}
        >
          On
        </ClassicButton>
        <ClassicButton
          icon="locked"
          selected={!on}
          onClick={() => act('power')}
        >
          Off
        </ClassicButton>
      </ClassicItem>

      <ClassicItem label="Pump Direction:">
        <ClassicButton
          icon="arrowreturn-1-e"
          selected={!!pump_dir}
          onClick={() => act('direction')}
        >
          Out
        </ClassicButton>
        <ClassicButton
          icon="arrowreturn-1-w"
          selected={!pump_dir}
          onClick={() => act('direction')}
        >
          In
        </ClassicButton>
      </ClassicItem>
    </ClassicWindow>
  );
};
