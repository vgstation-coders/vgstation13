import { useBackend } from '../backend';
import {
  ClassicButton,
  ClassicDisplayBar,
  ClassicItem,
  ClassicNotice,
  ClassicWindow,
} from '../layouts';

type Data = {
  capacity: number;
  charge: number;
  chargeLevel: number;
  chargeLoad: number;
  chargeMax: number;
  chargeMode: number;
  charging: number;
  hasInput: number;
  hasOutput: number;
  nameTag: string | null;
  outputLevel: number;
  outputLoad: number;
  outputMax: number;
  outputOnline: number;
  storedCapacity: number;
};

export const Smes = () => {
  const { act, data } = useBackend<Data>();
  const {
    capacity,
    charge,
    chargeLevel,
    chargeLoad,
    chargeMax,
    chargeMode,
    charging,
    hasInput,
    hasOutput,
    outputLevel,
    outputLoad,
    outputMax,
    outputOnline,
    storedCapacity,
  } = data;

  return (
    <ClassicWindow width={540} height={380}>
      <div className="item">
        <div className="itemLabel">
          <ClassicButton icon="pencil" onClick={() => act('rename')}>
            Change nametag
          </ClassicButton>
        </div>
        <div className="itemLabel">Stored Capacity:</div>
        <div className="itemContent">
          <ClassicDisplayBar
            value={storedCapacity}
            min={0}
            max={100}
            color={charging ? 'good' : 'average'}
            text={`${charge}/${capacity} kW`}
          />
          <div className="statusValue">{Math.round(storedCapacity)}%</div>
        </div>
      </div>

      <h3>Input Management</h3>
      {hasInput ? (
        <>
          <ClassicItem label="Charge Mode:">
            <ClassicButton
              icon="refresh"
              selected={chargeMode === 2}
              onClick={() => act('cmode', { mode: 'auto' })}
            >
              Always
            </ClassicButton>
            <ClassicButton
              icon="refresh"
              selected={chargeMode === 1}
              onClick={() => act('cmode', { mode: 'manual' })}
            >
              Exact
            </ClassicButton>
            <ClassicButton
              icon="close"
              selected={!chargeMode}
              onClick={() => act('cmode', { mode: 'off' })}
            >
              Off
            </ClassicButton>
            &nbsp;
            {charging ? (
              <>
                [<span className="good">Charging</span>]
              </>
            ) : (
              <>
                [<span className="average">Not Charging</span>]
              </>
            )}
          </ClassicItem>
          <ClassicItem label="Input Level:">
            <ClassicDisplayBar value={chargeLevel} min={0} max={chargeMax} />
            <div style={{ clear: 'both', paddingTop: '4px' }}>
              <ClassicButton
                disabled={chargeLevel <= 0}
                onClick={() => act('input', { mode: 'min' })}
              >
                MIN
              </ClassicButton>
              <ClassicButton onClick={() => act('input', { mode: 'set' })}>
                SET
              </ClassicButton>
              <ClassicButton
                disabled={chargeLevel >= chargeMax}
                onClick={() => act('input', { mode: 'max' })}
              >
                MAX
              </ClassicButton>
              <div
                style={{ float: 'left', width: '80px', textAlign: 'center' }}
              >
                &nbsp;{chargeLevel} W&nbsp;
              </div>
            </div>
          </ClassicItem>
          <ClassicItem label="Input Charge:">
            {chargeLoad > 0 ? (
              <span className="good">+{chargeLoad} W</span>
            ) : (
              <span className="average">0 W</span>
            )}
          </ClassicItem>
        </>
      ) : (
        <div className="item">
          <div className="itemContent">
            <ClassicNotice>No input terminal detected!</ClassicNotice>
          </div>
        </div>
      )}

      <h3>Output Management</h3>
      {hasOutput ? (
        <>
          <ClassicItem label="Output Status:">
            <ClassicButton
              icon="power"
              selected={!!outputOnline}
              onClick={() => act('online')}
            >
              Online
            </ClassicButton>
            <ClassicButton
              icon="close"
              selected={!outputOnline}
              onClick={() => act('online')}
            >
              Offline
            </ClassicButton>
          </ClassicItem>
          <ClassicItem label="Output Level:">
            <ClassicDisplayBar value={outputLevel} min={0} max={outputMax} />
            <div style={{ clear: 'both', paddingTop: '4px' }}>
              <ClassicButton
                disabled={outputLevel <= 0}
                onClick={() => act('output', { mode: 'min' })}
              >
                MIN
              </ClassicButton>
              <ClassicButton onClick={() => act('output', { mode: 'set' })}>
                SET
              </ClassicButton>
              <ClassicButton
                disabled={outputLevel >= outputMax}
                onClick={() => act('output', { mode: 'max' })}
              >
                MAX
              </ClassicButton>
              <div
                style={{ float: 'left', width: '80px', textAlign: 'center' }}
              >
                &nbsp;{outputLevel} W&nbsp;
              </div>
            </div>
          </ClassicItem>
          <ClassicItem label="Output Load:">
            <ClassicDisplayBar
              value={outputLoad}
              min={0}
              max={outputMax}
              color={outputLoad < outputLevel ? 'good' : 'average'}
            />
            <div className="statusValue">{outputLoad} W</div>
          </ClassicItem>
        </>
      ) : (
        <div className="item">
          <div className="itemContent">
            <ClassicNotice>No output power cable connected!</ClassicNotice>
          </div>
        </div>
      )}
    </ClassicWindow>
  );
};
