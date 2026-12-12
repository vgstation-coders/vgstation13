import { useBackend } from '../backend';
import { ClassicButton, ClassicWindow } from '../layouts';
import { sanitizeText } from '../sanitize';

type Gas = {
  id: string;
  name: string;
};

type Data = {
  gases: Gas[];
};

const gasName = (name: string) =>
  sanitizeText(name, false, ['b', 'i', 'u', 'span', 'sub', 'sup', 'br']);

export const XgmData = () => {
  const { act, data } = useBackend<Data>();
  const { gases } = data;

  return (
    <ClassicWindow width={550} height={410} scrollable>
      <div className="statusDisplay">
        <div className="line" style={{ marginBottom: '6px' }}>
          <span className="bad">Debug only:</span> these changes are
          runtime-only and will not persist across rounds.
        </div>
        <div className="line" style={{ marginBottom: '6px' }}>
          After editing a gas, press its update button to apply the changes.
        </div>
        <div className="line" style={{ marginBottom: '6px' }}>
          <span className="bad">DO NOT</span> change the{' '}
          <span className="blue">id</span> var on any gas. It will fuck
          everything up.
        </div>
        <div className="line" style={{ marginBottom: '6px' }}>
          When you create a new gas, it will be initialized with default values
          for all vars except <span className="blue">id</span>. Edit and update
          it as usual to set the values you want.
        </div>
        <div className="line" style={{ marginBottom: '4px' }}>
          To add your new gas (or any other gas, for that matter) to a
          gas_mixture:
        </div>
        <div className="line" style={{ marginBottom: '2px' }}>
          1. VV the gas_mixture.
        </div>
        <div className="line">
          2. Add a string equal to the gas&apos;s{' '}
          <span className="blue">id</span> to the gas_mixture&apos;s{' '}
          <span className="blue">gas</span> list, and associate it with the
          desired number of moles.
        </div>
      </div>
      <div className="itemGroup">
        {gases.map((gas) => (
          <div className="item" key={gas.id}>
            <div
              className="itemLabel"
              dangerouslySetInnerHTML={{ __html: gasName(gas.name) }}
            />
            <div className="itemContent">
              <ClassicButton
                icon="pencil"
                onClick={() => act('edit', { edit: gas.id })}
              >
                Edit
              </ClassicButton>
              <ClassicButton
                icon="refresh"
                onClick={() => act('update', { update: gas.id })}
              >
                Update
              </ClassicButton>
            </div>
          </div>
        ))}
        <div className="item">
          <ClassicButton
            icon="plus"
            onClick={() => act('create', { create: 1 })}
          >
            Create New
          </ClassicButton>
        </div>
      </div>
    </ClassicWindow>
  );
};
