import { useBackend } from '../backend';
import { ClassicButton, ClassicDisplayBar, ClassicWindow } from '../layouts';

type Data = {
  defaultReleasePressure: number;
  maskConnected: number;
  maxReleasePressure: number;
  releasePressure: number;
  tankPressure: number;
  valveOpen: number;
};

export const Tank = () => {
  const { act, data } = useBackend<Data>();
  const {
    defaultReleasePressure,
    maskConnected,
    maxReleasePressure,
    releasePressure,
    tankPressure,
    valveOpen,
  } = data;

  const pressureColor =
    tankPressure > 200 ? 'good' : tankPressure > 100 ? 'average' : 'bad';
  const releaseColor =
    releasePressure >= 23
      ? undefined
      : releasePressure >= 17
        ? 'average'
        : 'bad';

  return (
    <ClassicWindow width={500} height={300} scrollable>
      {maskConnected ? (
        <div className="noticePlaceholder">
          This tank is connected to a mask.
        </div>
      ) : (
        <div className="notice">This tank is NOT connected to a mask.</div>
      )}

      <div className="item">
        <div className="itemLabel">Tank Pressure:</div>
        <div className="itemContent">
          <ClassicDisplayBar
            value={tankPressure}
            max={1013}
            color={pressureColor}
          />
          <div className="statusValue">{tankPressure} kPa</div>
        </div>
      </div>

      <div className="item">&nbsp;</div>

      <div className="item">
        <div className="itemLabel">Mask Release Pressure:</div>
        <div className="itemContent">
          <ClassicDisplayBar
            value={releasePressure}
            max={maxReleasePressure}
            color={releaseColor}
          />
          <div style={{ clear: 'both', paddingTop: '4px' }}>
            <ClassicButton
              disabled={releasePressure <= 0}
              onClick={() => act('dist_p', { dist_p: -10 })}
            >
              -
            </ClassicButton>
            <ClassicButton
              disabled={releasePressure <= 0}
              onClick={() => act('dist_p', { dist_p: -1 })}
            >
              -
            </ClassicButton>
            <div style={{ float: 'left', width: '80px', textAlign: 'center' }}>
              &nbsp;{releasePressure} kPa&nbsp;
            </div>
            <ClassicButton
              disabled={releasePressure >= maxReleasePressure}
              onClick={() => act('dist_p', { dist_p: 1 })}
            >
              +
            </ClassicButton>
            <ClassicButton
              disabled={releasePressure >= maxReleasePressure}
              onClick={() => act('dist_p', { dist_p: 10 })}
            >
              +
            </ClassicButton>
            <ClassicButton
              disabled={releasePressure >= maxReleasePressure}
              onClick={() => act('dist_p', { dist_p: 'max' })}
            >
              Max
            </ClassicButton>
            <ClassicButton
              disabled={releasePressure === defaultReleasePressure}
              onClick={() => act('dist_p', { dist_p: 'reset' })}
            >
              Reset
            </ClassicButton>
          </div>
        </div>
      </div>

      <div className="item">
        <div className="itemLabel">Mask Release Valve:</div>
        <div className="itemContent">
          <ClassicButton
            icon="unlocked"
            disabled={!maskConnected}
            selected={!!maskConnected && !!valveOpen}
            onClick={() => act('stat', { stat: 1 })}
          >
            Open
          </ClassicButton>
          <ClassicButton
            icon="locked"
            selected={!valveOpen}
            onClick={() => act('stat', { stat: 1 })}
          >
            Close
          </ClassicButton>
        </div>
      </div>
    </ClassicWindow>
  );
};
