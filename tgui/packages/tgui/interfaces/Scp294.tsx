import { useBackend } from '../backend';
import { ClassicButton, ClassicWindow } from '../layouts';

type BeakerContent = {
  name: string;
  volume: number;
};

type Data = {
  beakerContents: BeakerContent[];
  beakerCurrentVolume: number | null;
  beakerMaxVolume: number | null;
  glass: number;
  isBeakerLoaded: number;
};

export const Scp294 = () => {
  const { act, data } = useBackend<Data>();
  const {
    beakerContents,
    beakerCurrentVolume,
    beakerMaxVolume,
    glass,
    isBeakerLoaded,
  } = data;
  const recipient = glass ? 'Glass' : 'Recipient';

  return (
    <ClassicWindow width={390} height={315} scrollable>
      <div className="item">
        <div className="itemLabel">Recipient Contents</div>
        <div className="itemContent">
          <ClassicButton
            icon="eject"
            className="floatRight"
            disabled={!isBeakerLoaded}
            onClick={() => act('ejectBeaker', { ejectBeaker: 1 })}
          >
            {glass ? 'Eject Glass' : 'Eject Recipient'}
          </ClassicButton>
          <ClassicButton
            icon="circle-arrow-s"
            className="floatRight"
            onClick={() => act('input', { input: 1 })}
          >
            Input
          </ClassicButton>
        </div>
      </div>

      <div className="statusDisplay" style={{ minHeight: '180px' }}>
        <div className="item">
          <div className="itemContent" style={{ width: '100%' }}>
            {isBeakerLoaded ? (
              <>
                <b>
                  Volume:&nbsp;{beakerCurrentVolume}&nbsp;/&nbsp;
                  {beakerMaxVolume}
                </b>
                <br />
                {beakerContents.map((content, index) => (
                  <span className="highlight" key={`${content.name}-${index}`}>
                    {content.volume} units of {content.name}
                    <br />
                  </span>
                ))}
                {!beakerContents.length && (
                  <span className="bad">{recipient} is empty</span>
                )}
              </>
            ) : (
              <span className="average">
                <i>No {recipient} loaded</i>
              </span>
            )}
          </div>
        </div>
      </div>
    </ClassicWindow>
  );
};
