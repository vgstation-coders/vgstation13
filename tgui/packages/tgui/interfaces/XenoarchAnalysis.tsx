import { useBackend } from '../backend';
import { ClassicButton, ClassicDisplayBar, ClassicWindow } from '../layouts';

type BeakerContent = {
  name: string;
  volume: number;
};

type Data = {
  beaker: number;
  beaker_contents?: BeakerContent[];
  beaker_name?: string;
  scan_process: number;
  target_ticks: number;
  x_offset: number;
  y_offset: number;
};

export const XenoarchAnalysis = () => {
  const { act, data } = useBackend<Data>();
  const {
    beaker,
    beaker_contents,
    beaker_name,
    scan_process,
    target_ticks,
    x_offset,
    y_offset,
  } = data;

  return (
    <ClassicWindow width={480} height={400} scrollable>
      <div className="item">
        <div className="itemLabel">Scan Status:</div>
        <div className="itemContent">
          <ClassicDisplayBar
            value={scan_process - 1}
            min={0}
            max={target_ticks}
          />
          <div style={{ clear: 'both', paddingTop: '4px' }}>
            <ClassicButton
              icon="check"
              disabled={!!scan_process || !beaker}
              onClick={() => act('begin')}
            >
              start
            </ClassicButton>
            <ClassicButton
              icon="cancel"
              disabled={!scan_process}
              className={scan_process ? 'redBackground' : undefined}
              onClick={() => act('stop')}
            >
              abort
            </ClassicButton>
          </div>
        </div>
      </div>

      <ClassicButton onClick={() => act('change_x')}>
        X offset: {x_offset}
      </ClassicButton>
      <ClassicButton onClick={() => act('change_y')}>
        Y offset: {y_offset}
      </ClassicButton>

      <h3>Holding Container Status</h3>
      {beaker ? (
        <>
          <div className="item">
            <div className="itemLabel">Container:</div>
            <div className="itemContent">
              <div style={{ float: 'left', width: '180px' }}>{beaker_name}</div>{' '}
              <ClassicButton
                icon="eject"
                disabled={!!scan_process}
                onClick={() => act('eject')}
              >
                Eject
              </ClassicButton>
            </div>
          </div>

          <div className="statusDisplay" style={{ minHeight: '180px' }}>
            <div className="item">
              <div className="itemContent" style={{ width: '100%' }}>
                {(beaker_contents ?? []).map((content, index) => (
                  <span className="highlight" key={`${content.name}-${index}`}>
                    {content.volume} units of {content.name}
                    <br />
                  </span>
                ))}
                {!beaker_contents?.length && (
                  <span className="bad">Container is empty.</span>
                )}
              </div>
            </div>
          </div>
        </>
      ) : (
        <div className="item">
          <span className="average">
            <i>No container inserted.</i>
          </span>
        </div>
      )}
    </ClassicWindow>
  );
};
