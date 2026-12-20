import { useBackend } from '../backend';
import {
  ClassicButton,
  ClassicDisplayBar,
  ClassicNotice,
  ClassicWindow,
} from '../layouts';

type Data = {
  active: number;
  cable: number;
  charge: number;
  charge_percentage: number;
  charge_rate: number;
  locked: number;
  max_charge: number;
  max_charge_rate: number;
  min_charge: number;
  min_charge_rate: number;
  stability: number;
};

const barColor = (value: number, max: number) => {
  if (value >= max / 2) {
    return 'good';
  }
  if (value >= max / 4) {
    return 'average';
  }
  return 'bad';
};

export const ShieldCapacitor = () => {
  const { act, data } = useBackend<Data>();
  const {
    active,
    cable,
    charge,
    charge_percentage,
    charge_rate,
    locked,
    max_charge,
    max_charge_rate,
    min_charge,
    min_charge_rate,
    stability,
  } = data;

  return (
    <ClassicWindow width={480} height={250} scrollable>
      {locked ? (
        <ClassicNotice>Swipe card to unlock.</ClassicNotice>
      ) : (
        <>
          <ClassicNotice>
            Remember to lock with ID card after use.
          </ClassicNotice>
          <div className="item">
            <div className="itemLabelWide">Status:</div>
            <div className="itemContents">
              <ClassicButton icon="power" onClick={() => act('toggle_active')}>
                {active ? 'On' : 'Off'}
              </ClassicButton>
            </div>
          </div>
          <div className="item">
            <div className="itemLabelWide">Cable power:</div>
            <div className="itemContents">
              {cable ? (
                <span className="good">Found.</span>
              ) : (
                <span className="bad">Not found.</span>
              )}
            </div>
          </div>
          <div className="item">
            <div className="itemLabelWide">Stability:</div>
            <div className="itemContents">
              {stability ? (
                <span className="good">Stable</span>
              ) : (
                <span className="bad">Warning, low charge!</span>
              )}
            </div>
          </div>
          <div className="item">
            <div className="itemLabelWide">Charge:</div>
            <div className="itemContents">
              <ClassicDisplayBar
                value={charge}
                min={min_charge}
                max={max_charge}
                color={barColor(charge, max_charge)}
                text={`${charge}/${max_charge} kilojoules (${charge_percentage}%)`}
              />
            </div>
          </div>
          <div className="item">
            <div className="itemLabelWide">Charge rate:</div>
            <div className="itemContents">
              <ClassicDisplayBar
                value={charge_rate}
                min={min_charge_rate}
                max={max_charge_rate}
                color={barColor(charge_rate, max_charge_rate)}
                text={`${charge_rate}/${max_charge_rate} kilowatts`}
              />
              <div style={{ clear: 'both', paddingTop: '4px' }}>
                <ClassicButton
                  disabled={charge_rate <= min_charge_rate}
                  onClick={() =>
                    act('adjust_charge_rate', { value: -max_charge_rate })
                  }
                >
                  MIN
                </ClassicButton>
                <ClassicButton onClick={() => act('set_charge_rate')}>
                  SET
                </ClassicButton>
                <ClassicButton
                  disabled={charge_rate >= max_charge_rate}
                  onClick={() =>
                    act('adjust_charge_rate', { value: max_charge_rate })
                  }
                >
                  MAX
                </ClassicButton>
              </div>
            </div>
          </div>
        </>
      )}
    </ClassicWindow>
  );
};
