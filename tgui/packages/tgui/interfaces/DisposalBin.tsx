import { useBackend } from '../backend';
import { ClassicButton, ClassicDisplayBar, ClassicWindow } from '../layouts';

type Data = {
  charge: number;
  flush: number;
  isAI: number;
  mode: number;
  pressure: number;
  template: string;
};

export const DisposalBin = () => {
  const { act, data } = useBackend<Data>();
  const { charge, flush, isAI, mode, pressure, template } = data;
  const compactor = template === 'disposalsbincompactor.tmpl';

  return (
    <ClassicWindow width={430} height={150} scrollable>
      {!isAI && !compactor && (
        <>
          <div className="item">
            <div className="itemLabel">Disposal handle:</div>
            <div className="itemContent">
              <ClassicButton
                icon="power"
                selected={!flush}
                onClick={() => act('handle', { handle: 0 })}
              >
                Disengage
              </ClassicButton>
              <ClassicButton
                icon="power"
                selected={!!flush}
                onClick={() => act('handle', { handle: 1 })}
              >
                Engage
              </ClassicButton>
            </div>
          </div>
          <div className="item">
            <div className="itemLabel">Contents:</div>
            <div className="itemContent">
              <ClassicButton
                icon="eject"
                onClick={() => act('eject', { eject: 1 })}
              >
                Eject
              </ClassicButton>
            </div>
          </div>
        </>
      )}

      {!isAI && compactor && (
        <>
          <div className="item">
            <div className="itemLabel">Compression:</div>
            <div className="itemContent">
              <ClassicButton
                icon="power"
                selected={!!flush}
                onClick={() => act('compact', { compact: 1 })}
              >
                Engage
              </ClassicButton>
            </div>
          </div>
          <div className="item">
            <div className="itemLabel">Contents:</div>
            <div className="itemContent">
              <ClassicButton
                icon="eject"
                onClick={() => act('eject', { eject: 1 })}
              >
                Eject
              </ClassicButton>
            </div>
          </div>
        </>
      )}

      {!compactor && (
        <div className="item">
          <div className="itemLabel">Pump:</div>
          <div className="itemContent">
            <ClassicButton
              icon="power"
              selected={mode >= 1}
              onClick={() => act('pump', { pump: 1 })}
            >
              On
            </ClassicButton>
            <ClassicButton
              icon="power"
              selected={mode === 0}
              onClick={() => act('pump', { pump: 0 })}
            >
              off
            </ClassicButton>
            {mode === 1 && <span className="average">(Pressurizing)</span>}
            {mode === 2 && <span className="good">(Idle)</span>}
          </div>
        </div>
      )}

      <div className="item">
        <div className="itemLabel">{compactor ? 'Charge:' : 'Pressure:'}</div>
        <div className="itemContent">
          <ClassicDisplayBar
            value={compactor ? charge : pressure}
            max={100}
            color={(compactor ? charge : pressure) === 100 ? 'good' : 'average'}
          />
          <span
            className={
              (compactor ? charge : pressure) === 100 ? 'good' : 'average'
            }
          >
            {compactor ? charge : pressure}%
          </span>
        </div>
      </div>
    </ClassicWindow>
  );
};
