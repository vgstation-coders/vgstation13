import { useBackend } from '../backend';
import { ClassicButton, ClassicDisplayBar, ClassicWindow } from '../layouts';

type OccData = {
  mindTypeOne?: string;
  mindTypeTwo?: string;
  nameOne?: string;
  nameTwo?: string;
  statOne?: string;
  statTwo?: string;
};

type Data = {
  bluespaceConduit: number;
  errorMessage: string;
  lockedPods: number;
  manipRating: number;
  occData: OccData;
  occupantScan: number;
  soulShardSafety: number;
  swapProgress: number;
};

export const MindMachine = () => {
  const { act, data } = useBackend<Data>();
  const {
    bluespaceConduit,
    errorMessage,
    lockedPods,
    manipRating,
    occData,
    occupantScan,
    soulShardSafety,
    swapProgress,
  } = data;

  return (
    <ClassicWindow width={350} height={500} scrollable>
      <h1>Pod Controls</h1>
      <div className="item">
        <div className="itemContent">
          <ClassicButton icon="search" onClick={() => act('scan_start')}>
            Scan
          </ClassicButton>
          <ClassicButton icon="unlocked" onClick={() => act('unlock_pods')}>
            Unlock
          </ClassicButton>
          <ClassicButton icon="eject" onClick={() => act('eject_pods')}>
            Eject
          </ClassicButton>
          <br />
          <br />
          <ClassicButton
            icon="transferthick-e-w"
            onClick={() => act('mind_swap')}
          >
            Mind Transfer
          </ClassicButton>
          <ClassicButton icon="clock" onClick={() => act('delay_swap')}>
            Delayed Transfer
          </ClassicButton>
        </div>
      </div>
      <div className="item">
        <div className="statusLabel">
          <b>Swap Progress</b>:
          <ClassicDisplayBar
            value={swapProgress}
            min={0}
            max={40 / manipRating}
          />
        </div>
      </div>

      <div className="item">
        <div className="statusDisplay">
          <div className="line">
            <div className="statusLabel">Conduit charge:</div>
            <div className="statusValue">{bluespaceConduit}</div>
          </div>
          <div className="line">
            <div className="statusLabel">Safety present:</div>
            <div className="statusValue">
              {soulShardSafety ? 'TRUE' : 'FALSE'}
            </div>
          </div>
          <div className="line">
            {lockedPods ? (
              <span className="average">Pods are locked</span>
            ) : (
              <span className="average">Pods are unlocked</span>
            )}
            <b />
          </div>
        </div>
      </div>
      <div className="item">
        <div className="statusDisplay">
          <div className="line">
            <span className="bad">{errorMessage}</span>
          </div>
        </div>
      </div>
      <div style={{ float: 'left', width: '45%', minWidth: 0 }}>
        <div className="itemLabel" style={{ width: '100%' }}>
          <span className="red">
            <b>Pod One</b>
          </span>
        </div>
        <div
          className="statusDisplay"
          style={{ width: '100%', boxSizing: 'border-box' }}
        >
          <div className="statusLabel">Name:</div>
          <br />
          {!!occupantScan && <span className="average">{occData.nameOne}</span>}
          <br />
          <div className="statusLabel">Status:</div>
          <br />
          {!!occupantScan && <span className="average">{occData.statOne}</span>}
          <br />
          <div className="statusLabel">Mind type:</div>
          <br />
          {!!occupantScan && (
            <span className="average">{occData.mindTypeOne}</span>
          )}
        </div>
      </div>
      <div style={{ float: 'right', width: '45%', minWidth: 0 }}>
        <div className="itemLabel" style={{ width: '100%' }}>
          <span className="blue">
            <b>Pod Two</b>
          </span>
        </div>
        <div
          className="statusDisplay"
          style={{ width: '100%', boxSizing: 'border-box' }}
        >
          <div className="statusLabel">Name:</div>
          <br />
          {!!occupantScan && <span className="average">{occData.nameTwo}</span>}
          <br />
          <div className="statusLabel">Status:</div>
          <br />
          {!!occupantScan && <span className="average">{occData.statTwo}</span>}
          <br />
          <div className="statusLabel">Mind type:</div>
          <br />
          {!!occupantScan && (
            <span className="average">{occData.mindTypeTwo}</span>
          )}
        </div>
      </div>
    </ClassicWindow>
  );
};
