import { useBackend } from '../backend';
import { ClassicButton, ClassicWindow } from '../layouts';

type Command = {
  [key: string]: string | number;
};

type Design = {
  command1?: Command;
  command2?: Command;
  cost: number;
  name: string;
  time: number;
};

type QueueItem = {
  commands: Command;
  cost?: number;
  name: string;
};

type Material = {
  commands: Command;
  name: string;
  storage: number;
};

type Data = {
  materials: Material[];
  nano_file: string;
  parts: Record<string, Design[]>;
  queue: QueueItem[];
  screen: number;
};

type Act = (action: string, params?: object) => void;

const runCommand = (act: Act, command?: Command) => {
  if (!command) {
    return;
  }
  const key = Object.keys(command)[0];
  if (key) {
    act(key, { [key]: command[key] });
  }
};

const QueuePanel = (props: { act: Act; queue: QueueItem[] }) => {
  const { act, queue } = props;

  return (
    <div style={{ float: 'right', width: '63%' }}>
      <div className="itemLabel">Queue</div>
      <div className="itemContentWide" style={{ width: '90%' }}>
        <div className="statusDisplay">
          <div
            className="line"
            style={{
              overflowY: 'auto',
              overflowX: 'hidden',
              height: '184px',
            }}
          >
            {queue.map((item, index) => (
              <div className="statusValue" key={`${item.name}-${index}`}>
                <ClassicButton icon="gear">{item.name}</ClassicButton>
                <ClassicButton
                  icon="circle-arrow-s"
                  className="fixedLeftWide"
                  onClick={() => runCommand(act, item.commands)}
                >
                  Remove
                </ClassicButton>
              </div>
            ))}
            {!queue.length && <i>No parts in memory</i>}
          </div>
          <br />
          <div className="line">
            <ClassicButton
              icon="circle-arrow-s"
              onClick={() => act('process_queue')}
            >
              Process Queue
            </ClassicButton>
            <ClassicButton
              icon="circle-arrow-s"
              className="fixedLeftWide"
              onClick={() => act('clear_queue')}
            >
              Clear Queue
            </ClassicButton>
          </div>
        </div>
      </div>
    </div>
  );
};

const CommandBar = (props: { act: Act }) => {
  const { act } = props;

  return (
    <div style={{ float: 'left', width: '37%' }}>
      <div className="itemLabel" style={{ float: 'left', width: '117px' }}>
        Commands
      </div>
      <div className="itemLabel" style={{ float: 'left', width: '17px' }}>
        <ClassicButton
          icon="transferthick-e-w"
          className="fixedLeft"
          onClick={() => act('sync', { sync: 1 })}
        >
          Sync
        </ClassicButton>
      </div>
      <br />
    </div>
  );
};

const ScreenButton = (props: {
  act: Act;
  label: string;
  screen: number;
  selected: boolean;
  wide?: boolean;
}) => {
  const { act, label, screen, selected, wide } = props;

  return (
    <ClassicButton
      icon="gear"
      className={wide ? 'fixedLeftWide' : 'fixedLeft'}
      selected={selected}
      onClick={() => act('screen', { screen })}
    >
      {label}
    </ClassicButton>
  );
};

const MaterialList = (props: { act: Act; materials: Material[] }) => {
  const { act, materials } = props;

  return (
    <div className="line">
      {materials.map((material, index) => (
        <div className="line" key={`${material.name}-${index}`}>
          <div className="statusValue">
            <ClassicButton className="fixedLeft">{material.name}</ClassicButton>
            <ClassicButton className="fixedLeft">
              {material.storage}
            </ClassicButton>
            <ClassicButton
              icon="circle-arrow-s"
              className="fixedLeft"
              onClick={() => runCommand(act, material.commands)}
            >
              Eject
            </ClassicButton>
          </div>
        </div>
      ))}
      {!materials.length && <i>No information is available</i>}
    </div>
  );
};

const PartsSection = (props: {
  act: Act;
  designs?: Design[];
  title: string;
  heading?: boolean;
  quickLabel?: string;
  quickSet?: string;
}) => {
  const { act, designs, title, heading, quickLabel, quickSet } = props;

  return (
    <div className="item">
      <div
        className="itemLabel"
        style={heading ? undefined : { width: '100%' }}
      >
        {heading ? <h3>{title}</h3> : title}
      </div>
      {!!quickLabel && (
        <div className="line">
          <ClassicButton
            icon="gear"
            className="fixedLeftWidest"
            onClick={() => act('queue_part_set', { queue_part_set: quickSet })}
          >
            {quickLabel}
          </ClassicButton>
        </div>
      )}
      <div className="itemContentWide" style={{ width: '100%' }}>
        <div className="statusDisplay">
          <div className="line">
            {(designs ?? []).map((design, index) => (
              <div className="line" key={`${design.name}-${index}`}>
                <div className="statusValue">
                  <ClassicButton
                    icon="gear"
                    onClick={() => runCommand(act, design.command2)}
                  >
                    {design.name}
                  </ClassicButton>
                  <ClassicButton>{design.cost}</ClassicButton>
                  <ClassicButton
                    icon="gear"
                    className="fixedLeft"
                    onClick={() => runCommand(act, design.command1)}
                  >
                    Queue
                  </ClassicButton>
                </div>
              </div>
            ))}
            {!designs?.length && <i>No parts in memory</i>}
          </div>
        </div>
      </div>
    </div>
  );
};

const Exofab = (props: { act: Act; data: Data }) => {
  const { act, data } = props;
  const { materials, parts, queue, screen } = data;

  const sections: Record<
    number,
    {
      title: string;
      set: string;
      heading?: boolean;
      quickLabel?: string;
      quickSet?: string;
    }
  > = {
    11: {
      title: 'Cyborg Parts',
      set: 'Robot',
      quickLabel: 'Quick Robot',
      quickSet: 'Robot',
    },
    12: { title: 'Cyborg Components', set: 'Robot_Part', heading: true },
    13: {
      title: 'Cyborg Upgrade Parts',
      set: 'Robotic_Upgrade_Modules',
      heading: true,
    },
    51: { title: 'Hardsuit Parts', set: 'Hardsuit_Parts', heading: true },
    52: { title: 'Hardsuit Upgrades', set: 'Hardsuit_Upgrades', heading: true },
    21: { title: 'Exosuit Tools', set: 'Exosuit_Tools', heading: true },
    22: { title: 'Exosuit Modules', set: 'Exosuit_Modules', heading: true },
    23: { title: 'Exosuit Weapons', set: 'Exosuit_Weapons', heading: true },
    31: {
      title: 'Ripley Parts',
      set: 'Ripley',
      quickLabel: 'Quick Ripley',
      quickSet: 'Ripley',
    },
    32: {
      title: 'Odysseus Parts',
      set: 'Odysseus',
      quickLabel: 'Quick Odysseus',
      quickSet: 'Odysseus',
    },
    33: {
      title: 'Gygax Parts',
      set: 'Gygax',
      quickLabel: 'Quick Gygax',
      quickSet: 'Gygax',
    },
    34: {
      title: 'Durand Parts',
      set: 'Durand',
      quickLabel: 'Quick Durand',
      quickSet: 'Durand',
    },
    35: {
      title: 'H.O.N.K Parts',
      set: 'HONK',
      quickLabel: 'H.O.N.K.',
      quickSet: 'HONK',
    },
    36: {
      title: 'Phazon Parts',
      set: 'Phazon',
      quickLabel: 'Quick Phazon',
      quickSet: 'Phazon',
    },
    37: { title: 'Top Secret Parts', set: 'Nanotrasen' },
    38: {
      title: 'Clarke Parts',
      set: 'Clarke',
      quickLabel: 'Quick Clarke',
      quickSet: 'Clarke',
    },
    39: {
      title: 'Roswell Parts',
      set: 'Roswell',
      quickLabel: 'Quick Roswell',
      quickSet: 'Roswell',
    },
    41: { title: 'Misc Parts', set: 'Misc', heading: true },
  };
  const section = sections[screen];

  return (
    <>
      <QueuePanel act={act} queue={queue} />
      <CommandBar act={act} />
      <div style={{ float: 'left', width: '37%' }}>
        <div className="itemLabel" style={{ width: '100%' }}>
          Cyborg
        </div>
        <div className="line">
          <ScreenButton
            act={act}
            label="Robot Parts"
            screen={11}
            selected={screen === 11}
          />
          <ScreenButton
            act={act}
            label="Components"
            screen={12}
            selected={screen === 12}
          />
          <ScreenButton
            act={act}
            label="Upgrades"
            screen={13}
            selected={screen === 13}
          />
        </div>
        <br />
        <div className="itemLabel" style={{ width: '100%' }}>
          Hardsuit
        </div>
        <div className="line">
          <ScreenButton
            act={act}
            label="Hardsuit Parts"
            screen={51}
            selected={screen === 51}
          />
          <ScreenButton
            act={act}
            label="Upgrades"
            screen={52}
            selected={screen === 52}
          />
        </div>
        <br />
        <div className="itemLabel">Exosuit</div>
        <div className="line">
          <ScreenButton
            act={act}
            label="Tools"
            screen={21}
            selected={screen === 21}
          />
          <ScreenButton
            act={act}
            label="Modules"
            screen={22}
            selected={screen === 22}
          />
          <ScreenButton
            act={act}
            label="Weapons"
            screen={23}
            selected={screen === 23}
          />
        </div>
        <div className="line">
          <ScreenButton
            act={act}
            label="Ripley"
            screen={31}
            selected={screen === 31}
          />
          <ScreenButton
            act={act}
            label="Odysseus"
            screen={32}
            selected={screen === 32}
          />
          <ScreenButton
            act={act}
            label="Clarke"
            screen={38}
            selected={screen === 38}
          />
        </div>
        <div className="line">
          <ScreenButton
            act={act}
            label="Gygax"
            screen={33}
            selected={screen === 33}
          />
          <ScreenButton
            act={act}
            label="Durand"
            screen={34}
            selected={screen === 34}
          />
          <ScreenButton
            act={act}
            label="H.O.N.K"
            screen={35}
            selected={screen === 35}
          />
        </div>
        <div className="line">
          <ScreenButton
            act={act}
            label="Phazon"
            screen={36}
            selected={screen === 36}
          />
          {(parts.Roswell ?? []).length > 1 && (
            <ScreenButton
              act={act}
              label="Roswell"
              screen={39}
              selected={screen === 39}
            />
          )}
        </div>
        {(parts.Nanotrasen ?? []).length > 0 && (
          <div className="line">
            <ScreenButton
              act={act}
              label="Nanotrasen"
              screen={37}
              selected={screen === 37}
            />
          </div>
        )}
        <br />
        <div className="itemLabel">Other</div>
        <div className="line">
          <ScreenButton
            act={act}
            label="Material Storage"
            screen={1}
            selected={screen === 1}
            wide
          />
          <ScreenButton
            act={act}
            label="Misc"
            screen={41}
            selected={screen === 41}
          />
        </div>
        <br />
      </div>

      {screen === 1 && (
        <>
          <div className="item">
            <div className="itemLabel">Material Storage</div>
          </div>
          <div className="itemContentWide">
            <div className="statusDisplay">
              <MaterialList act={act} materials={materials} />
            </div>
          </div>
        </>
      )}

      {section && (
        <PartsSection
          act={act}
          designs={parts[section.set]}
          title={section.title}
          heading={section.heading}
          quickLabel={section.quickLabel}
          quickSet={section.quickSet}
        />
      )}
    </>
  );
};

const Podfab = (props: { act: Act; data: Data }) => {
  const { act, data } = props;
  const { materials, parts, queue, screen } = data;

  const sections: Record<
    number,
    { title: string; set: string; quickLabel?: string; quickSet?: string }
  > = {
    3: {
      title: 'Pod Frame Parts',
      set: 'Pod_Frame',
      quickLabel: 'Quick Pod',
      quickSet: 'Pod_Frame',
    },
    4: { title: 'Pod Armor', set: 'Pod_Armor' },
    5: { title: 'Pod Components', set: 'Pod_Parts' },
    6: { title: 'Pod Weaponry', set: 'Pod_Weaponry' },
    10: { title: 'Misc', set: 'Misc' },
  };
  const section = sections[screen];

  return (
    <>
      <QueuePanel act={act} queue={queue} />
      <CommandBar act={act} />
      <div style={{ float: 'left', width: '37%' }}>
        <div className="itemLabel">Type</div>
        <div className="line">
          <ScreenButton
            act={act}
            label="Pod Frame"
            screen={3}
            selected={screen === 3}
          />
          <ScreenButton
            act={act}
            label="Pod Armor"
            screen={4}
            selected={screen === 4}
          />
        </div>
        <div className="line">
          <ScreenButton
            act={act}
            label="Pod Parts"
            screen={5}
            selected={screen === 5}
          />
          <ScreenButton
            act={act}
            label="Pod Weapons"
            screen={6}
            selected={screen === 6}
          />
        </div>
        <div className="line">
          <ScreenButton
            act={act}
            label="Misc"
            screen={10}
            selected={screen === 10}
          />
        </div>
        <div className="item">
          <div className="itemLabel">Information</div>
          <div className="line">
            <ScreenButton
              act={act}
              label="Materials"
              screen={14}
              selected={screen === 14}
            />
          </div>
        </div>
      </div>

      {screen === 14 && (
        <>
          <div className="item">
            <div className="itemLabel">
              <h3>Material Storage</h3>
            </div>
          </div>
          <div className="itemContentWide">
            <div className="statusDisplay">
              <MaterialList act={act} materials={materials} />
            </div>
          </div>
        </>
      )}

      {section && (
        <PartsSection
          act={act}
          designs={parts[section.set]}
          title={section.title}
          heading
          quickLabel={section.quickLabel}
          quickSet={section.quickSet}
        />
      )}
    </>
  );
};

export const Fabricator = () => {
  const { act, data } = useBackend<Data>();

  return (
    <ClassicWindow width={1040} height={750} scrollable>
      {data.nano_file === 'exofab.tmpl' && <Exofab act={act} data={data} />}
      {data.nano_file === 'podfab.tmpl' && <Podfab act={act} data={data} />}
    </ClassicWindow>
  );
};
