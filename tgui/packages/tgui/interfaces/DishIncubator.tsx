import { useBackend } from '../backend';
import { ClassicButton, ClassicDisplayBar, ClassicWindow } from '../layouts';

type Dish = {
  growth?: number;
  inserted: number;
  major_mutations?: number;
  minor_mutations_effects?: number;
  minor_mutations_robustness?: number;
  minor_mutations_strength?: number;
  name?: string;
  reagents_volume?: number;
};

type Data = {
  can_focus: number;
  dishes: Dish[];
  on: number;
};

export const DishIncubator = () => {
  const { act, data } = useBackend<Data>();
  const { can_focus, dishes, on } = data;

  return (
    <ClassicWindow width={800} height={400} scrollable>
      <div className="item">
        <div className="itemLabel">Power Status:</div>
        <div className="itemContent">
          <ClassicButton
            icon="power"
            selected={!!on}
            onClick={() => act('power', { power: 1 })}
          >
            On
          </ClassicButton>
          <ClassicButton
            icon="close"
            selected={!on}
            onClick={() => act('power', { power: 1 })}
          >
            Off
          </ClassicButton>
        </div>
      </div>

      <h3>Dishes</h3>

      <table className="statusDisplay">
        <tbody>
          <tr>
            <th colSpan={2}>Controls</th>
            <th style={{ minWidth: '175px' }}>Dish name</th>
            <th style={{ minWidth: '75px' }}>Growth</th>
            <th style={{ minWidth: '120px' }}>Reagents</th>
            <th>Major mutations</th>
            <th>Minor mutations</th>
          </tr>
          {dishes.map((dish, index) => (
            <tr key={index}>
              {!dish.inserted ? (
                <>
                  <td style={{ minWidth: '65px' }}>
                    <ClassicButton
                      icon="arrowstop-1-s"
                      className="wide"
                      onClick={() =>
                        act('insertdish', { insertdish: index + 1 })
                      }
                    >
                      Insert
                    </ClassicButton>
                  </td>
                  <td>
                    <ClassicButton icon="search" disabled className="wide" />
                  </td>
                  <td>empty</td>
                  <td></td>
                  <td></td>
                  <td></td>
                  <td></td>
                </>
              ) : (
                <>
                  <td style={{ minWidth: '65px' }}>
                    <ClassicButton
                      icon="eject"
                      className="wide"
                      onClick={() => act('ejectdish', { ejectdish: index + 1 })}
                    >
                      Eject
                    </ClassicButton>
                  </td>
                  <td>
                    <ClassicButton
                      icon="search"
                      className="wide"
                      onClick={() =>
                        act('examinedish', { examinedish: index + 1 })
                      }
                    />
                  </td>
                  <td>{dish.name}</td>
                  <td>
                    <ClassicDisplayBar
                      value={dish.growth ?? 0}
                      max={100}
                      color="wide"
                      text={`${Math.round(dish.growth ?? 0)}%`}
                    />
                  </td>
                  <td>
                    <ClassicButton
                      icon="close"
                      className="wide"
                      disabled={(dish.reagents_volume ?? 0) <= 0}
                      onClick={() => act('flushdish', { flushdish: index + 1 })}
                    >
                      Flush (
                      {Math.round((dish.reagents_volume ?? 0) * 100) / 100}
                      u)
                    </ClassicButton>
                  </td>
                  <td>{dish.major_mutations}</td>
                  <td>
                    str={dish.minor_mutations_strength}|rob=
                    {dish.minor_mutations_robustness}|eff=
                    {dish.minor_mutations_effects}
                  </td>
                  {!!can_focus && (
                    <td>
                      <ClassicButton
                        icon="location-arrow"
                        className="wide"
                        onClick={() =>
                          act('changefocus', { changefocus: index + 1 })
                        }
                      >
                        Focus
                      </ClassicButton>
                    </td>
                  )}
                </>
              )}
            </tr>
          ))}
        </tbody>
      </table>
    </ClassicWindow>
  );
};
