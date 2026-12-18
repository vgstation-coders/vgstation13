import { useBackend } from '../backend';
import { ClassicButton, ClassicDisplayBar, ClassicWindow } from '../layouts';

type Category = {
  category: string;
};

type SynthDesign = {
  category: string;
  cost: number;
  name: string;
};

type Data = {
  active: number;
  categories: Category[];
  charge: number;
  charging: number;
  consumption: number;
  name: string;
  powered: number;
  selectedCategory: string;
  synthList: SynthDesign[];
};

const round = (value: number) => Math.round(value);

export const AntiqueSynth = () => {
  const { act, data } = useBackend<Data>();
  const {
    active,
    categories,
    charge,
    charging,
    consumption,
    selectedCategory,
    synthList,
  } = data;

  return (
    <ClassicWindow width={520} height={460} scrollable>
      <div className="item">
        <div className="itemLabel">Stored Capacity:</div>
        <div className="itemContent">
          <ClassicDisplayBar
            value={charge}
            min={0}
            max={2000}
            color={active ? 'good' : 'average'}
          />
          <div className="statusValue">{round(charge)} megajoules</div>
        </div>
        <div className="itemLabel">Power Management:</div>
        <div className="itemContent">
          <ClassicButton icon="power" onClick={() => act('toggle')}>
            Toggle Power
          </ClassicButton>
          <ClassicButton icon="battery-3" onClick={() => act('set_draw')}>
            Set Consumption
          </ClassicButton>
        </div>
        <div className="itemLabel">Consumption:</div>
        <div className="itemContent">{consumption} megawatts</div>
        <div className="itemContent">
          {active ? (
            charging ? (
              <span className="good">Charging</span>
            ) : (
              <span className="bad">Insufficient Power</span>
            )
          ) : (
            <span className="average">Off</span>
          )}
        </div>
      </div>
      {categories.map((category) => (
        <ClassicButton
          key={category.category}
          icon="folder-collapsed"
          selected={category.category === selectedCategory}
          onClick={() => act('category', { category: category.category })}
        >
          {category.category}
        </ClassicButton>
      ))}
      <div className="item">&nbsp;</div>
      <div className="statusDisplay">
        {synthList
          .filter((design) => design.category === selectedCategory)
          .map((design) => (
            <div className="item" key={design.name}>
              <ClassicButton
                icon="gear"
                onClick={() => act('synth', { synth: design.name })}
              >
                {design.name}
              </ClassicButton>{' '}
              {design.cost} megajoules
            </div>
          ))}
      </div>
    </ClassicWindow>
  );
};
