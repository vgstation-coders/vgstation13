import { useBackend } from '../backend';
import {
  ClassicButton,
  ClassicDisplayBar,
  ClassicNotice,
  ClassicWindow,
} from '../layouts';

type Data = {
  active: number;
  additional_energy_required: number;
  average_field_strength: number;
  capacitor: number;
  field_radius: number;
  field_strength_cap: number;
  locked: number;
  max_field_radius: number;
  max_field_strength_cap: number;
  max_strengthen_rate: number;
  min_field_radius: number;
  min_field_strength_cap: number;
  min_strengthen_rate: number;
  percentage_strength: number | string;
  stability: number;
  strengthen_rate: number;
  upkeep_energy: number;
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

export const ShieldGenerator = () => {
  const { act, data } = useBackend<Data>();
  const {
    active,
    additional_energy_required,
    average_field_strength,
    capacitor,
    field_radius,
    field_strength_cap,
    locked,
    max_field_radius,
    max_field_strength_cap,
    max_strengthen_rate,
    min_field_radius,
    min_field_strength_cap,
    min_strengthen_rate,
    percentage_strength,
    stability,
    strengthen_rate,
    upkeep_energy,
  } = data;

  return (
    <ClassicWindow width={500} height={400} scrollable>
      {locked ? (
        <ClassicNotice>Swipe card to unlock.</ClassicNotice>
      ) : (
        <>
          <ClassicNotice>
            Remember to lock with ID card after use.
          </ClassicNotice>
          <div className="item">
            <div className="itemLabelWide">Capacitor status:</div>
            <div className="itemContents">
              {capacitor ? (
                <span className="good">Connected</span>
              ) : (
                <span className="bad">Not connected</span>
              )}
            </div>
          </div>
          <div className="item">
            <div className="itemLabelWide">Generator status:</div>
            <div className="itemContents">
              <ClassicButton icon="power" onClick={() => act('toggle_active')}>
                {active ? 'On' : 'Off'}
              </ClassicButton>
            </div>
          </div>
          <div className="item">
            <div className="itemLabelWide">Stability:</div>
            <div className="itemContents">
              {stability ? (
                <span className="good">Stable</span>
              ) : (
                <span className="bad">Warning, field is unstable!</span>
              )}
            </div>
          </div>
          <div className="item">
            <div className="itemLabelWide">Coverage radius:</div>
            <div className="itemContents">
              <ClassicDisplayBar
                value={field_radius}
                min={min_field_radius}
                max={max_field_radius}
                color={barColor(field_radius, max_field_radius)}
                text={`${field_radius}/${max_field_radius} meters`}
              />
              <div style={{ clear: 'both', paddingTop: '4px' }}>
                <ClassicButton
                  disabled={field_radius <= min_field_radius}
                  onClick={() =>
                    act('adjust_field_radius', { value: -max_field_radius })
                  }
                >
                  MIN
                </ClassicButton>
                <ClassicButton onClick={() => act('set_field_radius')}>
                  SET
                </ClassicButton>
                <ClassicButton
                  disabled={field_radius >= max_field_radius}
                  onClick={() =>
                    act('adjust_field_radius', { value: max_field_radius })
                  }
                >
                  MAX
                </ClassicButton>
              </div>
            </div>
          </div>
          <div className="item">
            <div className="itemLabelWide">Overall field strength:</div>
            <div className="itemContents">
              <ClassicDisplayBar
                value={Number(percentage_strength) || 0}
                min={0}
                max={100}
                color={barColor(Number(percentage_strength) || 0, 100)}
                text={`${average_field_strength} Renwicks (${percentage_strength}%)`}
              />
            </div>
          </div>
          <div className="item">
            <div className="itemLabelWide">Charge rate:</div>
            <div className="itemContents">
              <ClassicDisplayBar
                value={strengthen_rate}
                min={min_strengthen_rate}
                max={max_strengthen_rate}
                color={barColor(strengthen_rate, max_strengthen_rate)}
                text={`${strengthen_rate}/${max_strengthen_rate} renwicks/sec`}
              />
              <div style={{ clear: 'both', paddingTop: '4px' }}>
                <ClassicButton
                  disabled={strengthen_rate <= min_strengthen_rate}
                  onClick={() =>
                    act('adjust_strengthen_rate', {
                      value: -max_strengthen_rate,
                    })
                  }
                >
                  MIN
                </ClassicButton>
                <ClassicButton onClick={() => act('set_strengthen_rate')}>
                  SET
                </ClassicButton>
                <ClassicButton
                  disabled={strengthen_rate >= max_strengthen_rate}
                  onClick={() =>
                    act('adjust_strengthen_rate', {
                      value: max_strengthen_rate,
                    })
                  }
                >
                  MAX
                </ClassicButton>
              </div>
            </div>
          </div>
          <div className="item">
            <div className="itemLabelWide">Upkeep energy:</div>
            <div className="itemContents">
              {Math.round(upkeep_energy)} Watts/sec
            </div>
          </div>
          <div className="item">
            <div className="itemLabelWide">
              Additional energy required to charge:
            </div>
            <div className="itemContents">
              {Math.round(additional_energy_required)} Watts/sec
            </div>
          </div>
          <div className="item">
            <div className="itemLabelWide">Maximum field strength:</div>
            <div className="itemContents">
              <ClassicDisplayBar
                value={field_strength_cap}
                min={min_field_strength_cap}
                max={max_field_strength_cap}
                color={barColor(field_strength_cap, max_field_strength_cap)}
                text={`${field_strength_cap}/${max_field_strength_cap} renwicks`}
              />
              <div style={{ clear: 'both', paddingTop: '4px' }}>
                <ClassicButton
                  disabled={field_strength_cap <= min_field_strength_cap}
                  onClick={() =>
                    act('adjust_field_strength_cap', {
                      value: -max_field_strength_cap,
                    })
                  }
                >
                  MIN
                </ClassicButton>
                <ClassicButton onClick={() => act('set_field_strength_cap')}>
                  SET
                </ClassicButton>
                <ClassicButton
                  disabled={field_strength_cap >= max_field_strength_cap}
                  onClick={() =>
                    act('adjust_field_strength_cap', {
                      value: max_field_strength_cap,
                    })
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
