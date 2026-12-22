import { useBackend } from '../backend';
import {
  ClassicButton,
  ClassicDisplayBar,
  ClassicItem,
  ClassicNotice,
  ClassicWindow,
} from '../layouts';

type Data = {
  awaiting_ID: number;
  mixrate: number;
  mixratio: number;
  powered: number;
  powerConsumption: number;
  tankVolume: number;
  unlocked: number;
  valveOpen: number;
};

export const Vaporizer = () => {
  const { act, data } = useBackend<Data>();
  const {
    awaiting_ID,
    mixrate,
    mixratio,
    powered,
    powerConsumption,
    tankVolume,
    unlocked,
    valveOpen,
  } = data;

  return (
    <ClassicWindow width={500} height={390} scrollable>
      {awaiting_ID ? (
        <>
          <h3>Preparing for Dump</h3>
          <div className="item">
            <div className="itemLabel">Maintenance:</div>
            <div className="itemContent">
              <ClassicButton icon="trash" onClick={() => act('dump_contents')}>
                Dump
              </ClassicButton>
              <ClassicButton
                icon="transferthick-e-w"
                onClick={() => act('force')}
              >
                Force Reaction
              </ClassicButton>
              <ClassicButton icon="eject" onClick={() => act('prepare_dump')}>
                Back
              </ClassicButton>
            </div>
          </div>
        </>
      ) : (
        <>
          <ClassicNotice>
            The vaporizer can be {unlocked ? 'locked' : 'unlocked'} with a valid
            ID card.
          </ClassicNotice>
          <h3>Machinery Status</h3>
          <ClassicItem label="Power Status:">
            {powered ? (
              <span className="good">Good</span>
            ) : (
              <span className="average">No External Power</span>
            )}
          </ClassicItem>
          <ClassicItem label="Power Consumption:">
            {powerConsumption} watts
          </ClassicItem>

          <h3>Reservoir Status</h3>
          <ClassicItem label="Current Volume:">
            {tankVolume} units{' '}
            <ClassicButton icon="key" onClick={() => act('prepare_dump')}>
              Maintenance
            </ClassicButton>
            <ClassicButton icon="suitcase" onClick={() => act('collapse')}>
              Collapse
            </ClassicButton>
          </ClassicItem>

          <h3>Mixing Valve Status</h3>
          <div className="item">
            <div className="itemLabel">Mix Rate:</div>
            <div className="itemContent">
              <ClassicDisplayBar value={mixrate} min={0} max={50} />
              <ClassicButton
                icon="carat-2-n-s"
                onClick={() => act('set_mixrate')}
              >
                {mixrate} units
              </ClassicButton>
            </div>
            <div className="itemLabel">Mix Ratio:</div>
            <div className="itemContent">
              <ClassicButton
                icon="carat-2-n-s"
                onClick={() => act('set_mixratio')}
              >
                {mixratio}% Oxygen
              </ClassicButton>
            </div>
          </div>

          <ClassicItem label="Mixing Valve:">
            {valveOpen ? (
              <span className="good">Open</span>
            ) : (
              <span className="average">Closed</span>
            )}
            <ClassicButton icon="valveOpen" onClick={() => act('toggle')}>
              Toggle Valve
            </ClassicButton>
          </ClassicItem>
        </>
      )}
    </ClassicWindow>
  );
};
