import { useBackend } from '../backend';
import { ClassicButton, ClassicWindow } from '../layouts';

type Setup = {
  desc: string;
  name: string;
};

type Data = {
  forced_gender?: string | null;
  forced_name?: string | null;
  setups: Setup[];
  summoning?: string | null;
};

export const ApprenticeContract = () => {
  const { act, data } = useBackend<Data>();
  const { forced_gender, forced_name, setups, summoning } = data;

  return (
    <ClassicWindow width={530} height={280} syndicate scrollable>
      {!!summoning && (
        <div className="mask">
          <div className="maskContent" style={{ margin: '160px 0' }}>
            <h1>SUMMONING</h1>
            <h3>Summoning {summoning} apprentice...</h3>
          </div>
        </div>
      )}

      <div className="item">
        <div className="itemLabel">Forced name:</div>
        <div className="itemContent">
          <ClassicButton icon="pencil" onClick={() => act('set_name')}>
            {forced_name || 'Unspecified'}
          </ClassicButton>
        </div>
      </div>

      <div className="item">
        <div className="itemLabel">Forced gender:</div>
        <div className="itemContent">
          <ClassicButton
            disabled={!!forced_gender}
            onClick={() => act('unset_gender')}
          >
            Unspecified
          </ClassicButton>
          <ClassicButton
            disabled={forced_gender === 'male'}
            onClick={() => act('set_gender', { set_gender: 'male' })}
          >
            Male
          </ClassicButton>
          <ClassicButton
            disabled={forced_gender === 'female'}
            onClick={() => act('set_gender', { set_gender: 'female' })}
          >
            Female
          </ClassicButton>
        </div>
      </div>

      {setups.map((setup) => (
        <div className="item" key={setup.name}>
          <ClassicButton onClick={() => act('summon', { summon: setup.name })}>
            {setup.name}: {setup.desc}
          </ClassicButton>
        </div>
      ))}
    </ClassicWindow>
  );
};
