import { useBackend } from '../backend';
import { ClassicButton } from '../layouts';

export type Command = {
  [key: string]: string | number;
};

export type SupplyPack = {
  amount: number;
  command1: Command;
  command2: Command;
  command3: Command;
  cost: number;
  name: string;
};

export type SupplyGroup = {
  category: string;
};

export type PackInfo = {
  access?: string;
  containsdesc?: string;
  containsicon?: string;
  has_access?: string;
  name: string;
  packicon?: string;
};

export type CargoData = {
  all_supply_groups: SupplyGroup[];
  last_viewed_group: string;
  name_of_source_account: string;
  authorized_name: string;
  money: string;
  supply_pack_info: PackInfo;
  supply_packs: SupplyPack[];
  sort_method: string;
};

export type Act = (action: string, params?: object) => void;

export const runCommand = (act: Act, command?: Command) => {
  if (!command) {
    return;
  }
  const key = Object.keys(command)[0];
  if (key) {
    act(key, { [key]: command[key] });
  }
};

const html = (value?: string) => ({ __html: value ?? '' });

export const CategoryList = (props: {
  act: Act;
  groups: SupplyGroup[];
  selected: string;
}) => {
  const { act, groups, selected } = props;

  return (
    <div style={{ float: 'left', width: '26%' }}>
      <div
        className="itemLabel"
        style={{ marginBottom: '3px', height: '21px' }}
      >
        Categories
      </div>
      <div className="itemContentWide" style={{ width: '100%' }}>
        <div className="statusDisplay">
          {groups.map((group) => (
            <div className="line" key={group.category}>
              <ClassicButton
                className="noOverflow"
                style={{ width: '125px' }}
                selected={selected === group.category}
                onClick={() =>
                  act('last_viewed_group', {
                    last_viewed_group: group.category,
                  })
                }
              >
                {group.category}
              </ClassicButton>
            </div>
          ))}
        </div>
      </div>
    </div>
  );
};

export const PackBrowser = (props: { act: Act; data: CargoData }) => {
  const { act, data } = props;
  const { last_viewed_group, sort_method, supply_packs, supply_pack_info } =
    data;

  return (
    <div style={{ float: 'right', width: 'calc(74% - 20px)' }}>
      <span className="itemLabel" style={{ width: '23%' }}>
        Supply Crates
      </span>
      <span style={{ width: '52%' }}>
        <ClassicButton icon="refresh" onClick={() => act('sort')}>
          Sort: {sort_method}
        </ClassicButton>
      </span>
      <span style={{ float: 'right', width: '24%', paddingRight: '1px' }}>
        <ClassicButton
          icon="search"
          selected={last_viewed_group === 'Search'}
          onClick={() => act('search')}
        >
          Search
        </ClassicButton>
      </span>
      <div className="itemContentWide" style={{ width: '92%' }}>
        <div className="statusDisplay">
          <div
            className="line"
            style={{
              overflowY: 'auto',
              overflowX: 'hidden',
              height: '240px',
            }}
          >
            {supply_packs.map((pack) => (
              <div className="line" key={pack.name}>
                <div className="statusValue">
                  <ClassicButton
                    className="fixedLeftWidest noOverflow"
                    onClick={() => runCommand(act, pack.command1)}
                  >
                    {pack.name}
                  </ClassicButton>
                  <ClassicButton onClick={() => runCommand(act, pack.command2)}>
                    #
                  </ClassicButton>
                  <ClassicButton
                    selected={supply_pack_info.name === pack.name}
                    onClick={() => runCommand(act, pack.command3)}
                  >
                    {'\ufffd"~'}
                  </ClassicButton>
                  ${pack.cost}
                </div>
              </div>
            ))}
          </div>
        </div>
      </div>
    </div>
  );
};

export const PackInformation = (props: { info: PackInfo }) => {
  const { info } = props;

  return (
    <div className="item">
      <div className="itemContentWide" style={{ width: '94%' }}>
        <div className="statusDisplay">
          <div
            className="line"
            style={{
              overflowY: 'auto',
              overflowX: 'hidden',
              height: '80px',
            }}
          >
            <span>
              <u>
                <b>{info.name}</b>
              </u>
            </span>
            {!!info.access && (
              <span style={{ float: 'right' }}>
                <i> Access Required: {info.access}</i>
              </span>
            )}
            {!!info.access &&
              (info.has_access === '1' ? (
                <span
                  className="uiIcon16 icon-check uiIcon16Green"
                  style={{ float: 'right' }}
                />
              ) : (
                <span
                  className="uiIcon16 icon-closethick uiIcon16Red"
                  style={{ float: 'right' }}
                />
              ))}
            <br />
            <div
              style={{ float: 'left', width: '36px' }}
              dangerouslySetInnerHTML={html(info.packicon)}
            />
            {!!info.containsicon && (
              <div
                style={{ float: 'left', width: '36px' }}
                dangerouslySetInnerHTML={html(info.containsicon)}
              />
            )}
            <div>{info.containsdesc}</div>
          </div>
        </div>
      </div>
    </div>
  );
};

export const useCargoData = () => useBackend<CargoData>();
