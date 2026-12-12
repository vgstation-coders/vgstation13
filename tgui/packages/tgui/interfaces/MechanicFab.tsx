import { useBackend } from '../backend';
import { ClassicButton, ClassicWindow } from '../layouts';

type Command = {
  [key: string]: string | number;
};

type Design = {
  command1?: Command;
  command2?: Command;
  command3?: Command;
  cost: number;
  name: string;
  time: number;
};

type QueueItem = {
  commands: Command;
  cost: number;
  name: string;
};

type Material = {
  commands: Command;
  name: string;
  storage: number;
};

type Data = {
  hacked: number;
  materials: Material[];
  nano_file: string;
  parts: Record<string, Design[]>;
  queue: QueueItem[];
  removableDesigns: number;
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

const DesignRow = (props: {
  act: Act;
  design: Design;
  removableDesigns: number;
}) => {
  const { act, design, removableDesigns } = props;

  return (
    <div className="line">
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
        {!!removableDesigns && (
          <ClassicButton
            icon="circle-arrow-s"
            className="fixedLeft"
            onClick={() => runCommand(act, design.command3)}
          >
            Remove
          </ClassicButton>
        )}
      </div>
    </div>
  );
};

const QueueSection = (props: { act: Act; queue: QueueItem[] }) => {
  const { act, queue } = props;

  return (
    <>
      <div className="itemLabel">Queue</div>
      <div className="line">
        <div className="statusDisplay">
          <div className="line">
            {queue.map((item, index) => (
              <div className="line" key={`${item.name}-${index}`}>
                <div className="line">
                  <div className="statusValue">
                    <ClassicButton icon="gear">{item.name}</ClassicButton>
                    <ClassicButton>{item.cost}</ClassicButton>
                    <ClassicButton
                      icon="circle-arrow-s"
                      className="fixedLeft"
                      onClick={() => runCommand(act, item.commands)}
                    >
                      Remove
                    </ClassicButton>
                  </div>
                </div>
              </div>
            ))}
            {!queue.length && <i>Nothing in the queue.</i>}
          </div>
          <div className="item">&nbsp;</div>
          <div className="line">
            <ClassicButton
              icon="circle-arrow-s"
              onClick={() => act('process_queue')}
            >
              Process Queue
            </ClassicButton>
          </div>
        </div>
      </div>
    </>
  );
};

const MaterialsSection = (props: { act: Act; materials: Material[] }) => {
  const { act, materials } = props;

  return (
    <>
      <div className="itemLabel">Materials</div>
      <div className="line">
        <div className="statusDisplay">
          <div className="line">
            {materials.map((material, index) => (
              <div className="line" key={`${material.name}-${index}`}>
                <div className="statusValue">
                  <ClassicButton className="fixedLeft">
                    {material.name}
                  </ClassicButton>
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
        </div>
      </div>
    </>
  );
};

const DesignList = (props: {
  act: Act;
  designs?: Design[];
  removableDesigns: number;
  title: string;
  wide?: boolean;
}) => {
  const { act, designs, removableDesigns, title, wide } = props;

  return (
    <>
      <div className="itemLabel">{title}</div>
      <div className={wide ? 'itemContentWide' : 'line'}>
        <div className="statusDisplay">
          <div className="line">
            {(designs ?? []).map((design, index) => (
              <DesignRow
                key={`${design.name}-${index}`}
                act={act}
                design={design}
                removableDesigns={removableDesigns}
              />
            ))}
            {!designs?.length && <i>No designs loaded!</i>}
          </div>
        </div>
      </div>
    </>
  );
};

const GenericLayout = (props: {
  act: Act;
  data: Data;
  sections: [string, string, boolean?][];
}) => {
  const { act, data, sections } = props;

  return (
    <div className="item">
      {sections.map(([title, set, wide]) => (
        <DesignList
          key={set}
          act={act}
          designs={data.parts[set]}
          removableDesigns={data.removableDesigns}
          title={title}
          wide={wide}
        />
      ))}
      <QueueSection act={act} queue={data.queue} />
      <MaterialsSection act={act} materials={data.materials} />
    </div>
  );
};

const CategoryTab = (props: {
  act: Act;
  label: string;
  screen: number;
  selected: boolean;
}) => {
  const { act, label, screen, selected } = props;

  return (
    <div className="line">
      <ClassicButton
        icon="gear"
        className="fixedLeftWide"
        selected={selected}
        onClick={() => act('screen', { screen })}
      >
        {label}
      </ClassicButton>
    </div>
  );
};

const CategoryQueueSection = (props: { act: Act; queue: QueueItem[] }) => {
  const { act, queue } = props;

  return (
    <div style={{ float: 'right', width: '75%' }}>
      <div className="itemLabel">Queue</div>
      <div className="itemContentWide" style={{ width: '95%' }}>
        <div className="statusDisplay">
          <div
            className="line"
            style={{ overflowY: 'auto', overflowX: 'hidden', height: '165px' }}
          >
            {queue.map((item, index) => (
              <div className="statusValue" key={`${item.name}-${index}`}>
                <ClassicButton icon="gear" style={{ width: '350px' }}>
                  {item.name}
                </ClassicButton>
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
              style={{ width: '350px' }}
              onClick={() => act('process_queue')}
            >
              Process Queue
            </ClassicButton>
            <ClassicButton
              icon="circle-arrow-s"
              className="fixedLeft"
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

const CategoryLayout = (props: {
  act: Act;
  data: Data;
  tabs: { label: string; screen: number; set?: string }[];
}) => {
  const { act, data, tabs } = props;
  const screen = data.screen;
  const activeTab = tabs.find((tab) => tab.screen === screen);
  const hackedTabs = data.hacked
    ? tabs.filter((tab) => tab.screen === 51 || tab.screen === 111)
    : [];
  const normalTabs = tabs.filter(
    (tab) => tab.screen !== 51 && tab.screen !== 111,
  );

  return (
    <>
      <CategoryQueueSection act={act} queue={data.queue} />
      <div style={{ float: 'left', width: '25%' }}>
        <div className="itemLabel">Categories</div>
        {normalTabs.map((tab) => (
          <CategoryTab
            key={tab.screen}
            act={act}
            label={tab.label}
            screen={tab.screen}
            selected={screen === tab.screen}
          />
        ))}
        {hackedTabs.map((tab) => (
          <CategoryTab
            key={tab.screen}
            act={act}
            label={tab.label}
            screen={tab.screen}
            selected={screen === tab.screen}
          />
        ))}
        <div className="itemLabel">Other</div>
        <CategoryTab
          act={act}
          label="Material Storage"
          screen={1}
          selected={screen === 1}
        />
      </div>
      {screen === 1 && (
        <>
          <div className="item">
            <div className="itemLabel">Material Storage</div>
          </div>
          <div className="itemContentWide">
            <div className="statusDisplay">
              <div className="line">
                {data.materials.map((material, index) => (
                  <div className="line" key={`${material.name}-${index}`}>
                    <div className="statusValue">
                      <ClassicButton className="fixedLeft">
                        {material.name}
                      </ClassicButton>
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
                {!data.materials.length && <i>No information is available</i>}
              </div>
            </div>
          </div>
        </>
      )}
      {activeTab && activeTab.set && (
        <div className="item">
          <div className="itemLabel">{activeTab.label}</div>
          <div className="itemContentWide" style={{ width: '100%' }}>
            <div className="statusDisplay">
              <div className="line">
                {(data.parts[activeTab.set] ?? []).map((design, index) => (
                  <div className="line" key={`${design.name}-${index}`}>
                    <div className="statusValue">
                      <ClassicButton
                        icon="gear"
                        className="fixedLeft"
                        style={{ width: '350px' }}
                        onClick={() => runCommand(act, design.command2)}
                      >
                        {design.name}
                      </ClassicButton>
                      <ClassicButton
                        className="fixedLeft"
                        style={{ width: '250px' }}
                      >
                        {design.cost}
                      </ClassicButton>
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
                {!data.parts[activeTab.set]?.length && (
                  <i>No parts in memory</i>
                )}
              </div>
            </div>
          </div>
        </div>
      )}
    </>
  );
};

const AUTOLATHE_TABS = [
  { label: 'Tools', screen: 11, set: 'Tools' },
  { label: 'Containers', screen: 12, set: 'Containers' },
  { label: 'Assemblies', screen: 21, set: 'Assemblies' },
  { label: 'Stock Parts', screen: 22, set: 'Stock_Parts' },
  { label: 'Medical', screen: 31, set: 'Medical' },
  { label: 'Cutlery', screen: 32, set: 'Cutlery' },
  { label: 'Ammunition', screen: 33, set: 'Ammunition' },
  { label: 'Misc. Tools', screen: 41, set: 'Misc_Tools' },
  { label: 'Misc. Items', screen: 42, set: 'Misc_Other' },
  { label: 'CONTRABAND', screen: 51, set: 'Hidden_Items' },
];

const AMMOLATHE_TABS = [
  { label: 'Weapons', screen: 10, set: 'Weapons' },
  { label: 'Single Ammunition', screen: 11, set: 'Single_ammunition' },
  { label: 'Box Ammunition', screen: 100, set: 'Box_ammunition' },
  { label: 'Magazines', screen: 101, set: 'Magazines' },
  { label: 'Misc. Items', screen: 110, set: 'Misc_Other' },
  { label: 'CONTRABAND', screen: 111, set: 'Hidden_Items' },
];

const MEDAL_TABS = [
  { label: 'Standard Medals', screen: 11, set: 'Standard_Medals' },
  { label: 'Unique Medals', screen: 12, set: 'Unique_Medals' },
];

export const MechanicFab = () => {
  const { act, data } = useBackend<Data>();
  const nanoFile = data.nano_file ?? '';

  return (
    <ClassicWindow width={850} height={500} scrollable>
      {nanoFile === 'autolathe.tmpl' && (
        <CategoryLayout act={act} data={data} tabs={AUTOLATHE_TABS} />
      )}
      {nanoFile === 'ammolathe.tmpl' && (
        <CategoryLayout act={act} data={data} tabs={AMMOLATHE_TABS} />
      )}
      {nanoFile === 'medalprinter.tmpl' && (
        <CategoryLayout act={act} data={data} tabs={MEDAL_TABS} />
      )}
      {nanoFile === 'genfab.tmpl' && (
        <GenericLayout
          act={act}
          data={data}
          sections={[['Design List', 'Generic']]}
        />
      )}
      {nanoFile === 'flatpacker.tmpl' && (
        <GenericLayout
          act={act}
          data={data}
          sections={[
            ['Computer Designs', 'Computers'],
            ['Machine Designs', 'Machines'],
            ['Misc Designs', 'Misc', true],
          ]}
        />
      )}
    </ClassicWindow>
  );
};
