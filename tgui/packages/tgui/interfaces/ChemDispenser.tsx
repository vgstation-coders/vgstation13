import { useBackend } from '../backend';
import { ClassicButton, ClassicDisplayBar, ClassicWindow } from '../layouts';

type Command = {
  [key: string]: string;
};

type Chemical = {
  commands: Command;
  id: string;
  title: string;
};

type BeakerContent = {
  name: string;
  volume: number;
};

type Data = {
  amount: number;
  beakerContents: BeakerContent[];
  beakerCurrentVolume: number | null;
  beakerMaxVolume: number | null;
  chemicals: Chemical[];
  custom: number;
  energy: number;
  glass: number;
  isBeakerLoaded: number;
  maxEnergy: number;
  template: string;
};

const runCommand = (
  act: (action: string, params?: object) => void,
  command: Command,
) => {
  const key = Object.keys(command)[0];
  if (key) {
    act(key, { [key]: command[key] });
  }
};

export const ChemDispenser = () => {
  const { act, data } = useBackend<Data>();
  const {
    amount,
    beakerContents,
    beakerCurrentVolume,
    beakerMaxVolume,
    chemicals,
    custom,
    energy,
    glass,
    isBeakerLoaded,
    maxEnergy,
    template,
  } = data;
  const condiment = template === 'condi_dispenser.tmpl';
  const amounts = condiment
    ? [5, 10, 15, 20, 25, 30]
    : [5, 10, 15, 20, 25, 30, 50, 100];
  const containerName = condiment ? 'Target' : glass ? 'Glass' : 'Beaker';

  return (
    <ClassicWindow width={390} height={630} scrollable>
      <div className="item">
        <div className="itemLabel">Energy:</div>
        <div className="itemContent">
          <ClassicDisplayBar
            value={energy}
            max={maxEnergy}
            color="good"
            text={`${energy} Units`}
          />
        </div>
      </div>

      <div className="item">
        <div className="itemLabel">Dispense:</div>
        <div className="itemContent">
          {amounts.map((value) => (
            <ClassicButton
              key={value}
              icon="gear"
              selected={amount === value && !custom}
              onClick={() => act('amount', { amount: value })}
            >
              {value}
            </ClassicButton>
          ))}
          <ClassicButton
            icon="gear"
            selected={!!custom}
            onClick={() => act('amount', { amount: 0 })}
          >
            {custom ? `Custom: ${amount}` : 'Custom'}
          </ClassicButton>
        </div>
      </div>
      <div className="item">&nbsp;</div>
      <div className="item">
        <div className="itemLabel" style={{ width: '100%' }}>
          {condiment
            ? 'Condiment Dispenser'
            : glass
              ? 'Drink Dispenser'
              : 'Chemical Dispenser'}
        </div>
      </div>
      <div className="item">
        <div className="itemContentWide" style={{ width: '100%' }}>
          {chemicals.map((chemical) => (
            <ClassicButton
              key={chemical.id}
              icon="circle-arrow-s"
              className={glass ? 'fixedLeftWide' : 'fixedLeft'}
              onClick={() => runCommand(act, chemical.commands)}
            >
              {chemical.title}
            </ClassicButton>
          ))}
        </div>
      </div>
      <div className="item">&nbsp;</div>
      <div className="item">
        <div className="itemLabel">
          {condiment
            ? 'Target Contents'
            : glass
              ? 'Glass Contents'
              : 'Beaker Contents'}
        </div>
        <div className="itemContent">
          <ClassicButton
            icon="eject"
            className="floatRight"
            disabled={!isBeakerLoaded}
            onClick={() => act('ejectBeaker', { ejectBeaker: 1 })}
          >
            {condiment
              ? 'Eject Target'
              : glass
                ? 'Eject Glass'
                : 'Eject Beaker'}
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
                  <span className="bad">
                    {condiment
                      ? 'Target is empty'
                      : `${containerName} is empty`}
                  </span>
                )}
              </>
            ) : (
              <span className="average">
                <i>
                  No{' '}
                  {condiment
                    ? 'food/condiment bottle'
                    : glass
                      ? 'Glass'
                      : 'Beaker'}{' '}
                  loaded
                </i>
              </span>
            )}
          </div>
        </div>
      </div>
    </ClassicWindow>
  );
};
