import { useBackend } from '../backend';
import { ClassicButton, ClassicWindow } from '../layouts';

type Command = {
  [key: string]: string | number;
};

type Design = {
  command1?: Command;
  command2?: Command;
  command3?: Command;
  name: string;
};

type Data = {
  ready_queue: Design[];
  research_queue: Design[];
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

const DesignList = (props: {
  act: Act;
  designs: Design[];
  labels: string[];
  empty: string;
}) => {
  const { act, designs, labels, empty } = props;

  return (
    <div className="statusDisplay">
      <div className="line">
        {designs.map((design, index) => (
          <div className="line" key={`${design.name}-${index}`}>
            <div className="statusValue">
              <ClassicButton icon="gear">{design.name}</ClassicButton>
              {labels.map((label, labelIndex) => (
                <ClassicButton
                  key={label}
                  icon="circle-arrow-s"
                  className="fixedLeftWide"
                  onClick={() =>
                    runCommand(
                      act,
                      labelIndex === 0
                        ? design.command1
                        : labelIndex === 1
                          ? design.command2
                          : design.command3,
                    )
                  }
                >
                  {label}
                </ClassicButton>
              ))}
            </div>
          </div>
        ))}
        {!designs.length && <i>{empty}</i>}
      </div>
    </div>
  );
};

export const ReverseEngine = () => {
  const { act, data } = useBackend<Data>();

  return (
    <ClassicWindow width={1200} height={400} scrollable>
      <div className="item">
        <div className="itemLabel">Queue</div>
        <div className="itemContentWide">
          <DesignList
            act={act}
            designs={data.research_queue}
            labels={['Research', 'Remove']}
            empty="No designs loaded!"
          />
          <div className="item">&nbsp;</div>
          <div className="line">
            <ClassicButton
              icon="circle-arrow-s"
              onClick={() => act('research_all')}
            >
              Process Queue
            </ClassicButton>
          </div>
        </div>
      </div>

      <div className="item">
        <div className="itemLabel">Researched Designs</div>
        <div className="itemContentWide">
          <DesignList
            act={act}
            designs={data.ready_queue}
            labels={['Print', 'Nanoprint', 'Remove']}
            empty="No designs researched!"
          />
          <div className="item">&nbsp;</div>
        </div>
      </div>
    </ClassicWindow>
  );
};
