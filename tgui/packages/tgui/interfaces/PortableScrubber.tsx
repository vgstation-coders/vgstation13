import { useBackend } from '../backend';
import {
  ClassicButton,
  ClassicGasName,
  ClassicItem,
  ClassicWindow,
} from '../layouts';

type HoldingTank = {
  name: string;
  tankPressure: number;
};

type ScrubToggle = {
  active: number;
  id: string;
  name: string;
};

type Data = {
  hasHoldingTank: number;
  holdingTank?: HoldingTank;
  on: number;
  portConnected: number;
  scrub_toggles: ScrubToggle[];
  tankPressure: number;
};

export const PortableScrubber = () => {
  const { act, data } = useBackend<Data>();
  const {
    hasHoldingTank,
    holdingTank,
    on,
    portConnected,
    scrub_toggles,
    tankPressure,
  } = data;

  return (
    <ClassicWindow width={480} height={400} scrollable>
      <h3>Scrubber Status</h3>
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

      <ClassicItem label="Scrubbing Gases:">
        {(scrub_toggles || []).map((toggle) => (
          <ClassicButton
            key={toggle.id}
            selected={!!toggle.active}
            onClick={() => act('scrub_toggle', { id: toggle.id })}
          >
            <ClassicGasName name={toggle.name} />
          </ClassicButton>
        ))}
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
    </ClassicWindow>
  );
};
