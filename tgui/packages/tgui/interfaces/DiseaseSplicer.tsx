import { useBackend } from '../backend';
import { ClassicButton, ClassicWindow } from '../layouts';

type DishEffect = {
  name: string;
  stage: number;
};

type Data = {
  burning: number;
  dish_effects?: DishEffect[];
  dish_error?: string;
  dish_name?: string;
  memorybank?: string;
  scanning: number;
  splicing: number;
};

const errorText = (error: string) => {
  if (error === 'no dish inserted') {
    return 'No dish inserted.';
  }
  if (error === 'no virus in dish') {
    return 'No virus found in the containment dish.';
  }
  if (error === 'dish not analysed') {
    return (
      <>
        The containment dish has no analysis data.
        <br />
        It has to be analysed before the pathogen&apos;s genes can be
        manipulated.
      </>
    );
  }
  if (error === 'not enough cells') {
    return (
      <>
        Dish growth insufficient for gene manipulation.
        <br />
        Incubate the dish with some virus food until reaching at least 50%
        growth.
      </>
    );
  }
  return 'Unknown error!';
};

export const DiseaseSplicer = () => {
  const { act, data } = useBackend<Data>();
  const {
    burning,
    dish_effects,
    dish_error,
    dish_name,
    memorybank,
    scanning,
    splicing,
  } = data;

  return (
    <ClassicWindow width={690} height={330} scrollable>
      {(!!splicing || !!scanning || !!burning) && (
        <div className="mask">
          <div className="maskContent" style={{ margin: '160px 0' }}>
            {splicing ? (
              <>
                <h1>Splicing</h1>
                <h3>Please wait until the splicing is complete.</h3>
              </>
            ) : scanning ? (
              <>
                <h1>Scanning</h1>
                <h3>Please wait until the scan is complete.</h3>
              </>
            ) : (
              <>
                <h1>Burning</h1>
                <h3>Please wait until the data is written to disk.</h3>
              </>
            )}
          </div>
        </div>
      )}

      <h3>Buffer</h3>
      <div className="item">
        <div className="itemLabelNarrow">Contents:</div>
        <div className="itemContent">
          <div className="statusDisplay">
            {memorybank ? memorybank : <b>EMPTY</b>}
          </div>
          <ClassicButton
            icon="trash"
            disabled={!memorybank}
            onClick={() => act('erase_buffer')}
          >
            Erase
          </ClassicButton>
          <ClassicButton
            icon="print"
            disabled={!memorybank}
            onClick={() => act('burn_buffer_to_disk')}
          >
            Save to data storage disk
          </ClassicButton>
          <ClassicButton
            icon="shuffle"
            disabled={!memorybank || !dish_name}
            onClick={() => act('splice_buffer_to_dish')}
          >
            Splice into containment dish
          </ClassicButton>
        </div>
      </div>

      <h3>Containment dish</h3>
      <div className="item">
        <div className="itemLabelNarrow">Dish:</div>
        <div className="itemContent">
          <ClassicButton icon="eject" onClick={() => act('eject_dish')}>
            {dish_name || '-----'}
          </ClassicButton>
        </div>
      </div>

      {!!dish_error && (
        <div className="item">
          <div className="itemLabelNarrow">Error:</div>
          <div className="itemContent">
            <span className="bad">{errorText(dish_error)}</span>
          </div>
        </div>
      )}

      {!!dish_effects?.length && (
        <>
          <div className="item">
            Choose a symptom to isolate its gene data. This will destroy the
            dish, so be sure to have a backup.
          </div>
          {dish_effects.map((effect) => (
            <div className="item" key={effect.stage}>
              <div className="itemLabelNarrow">Stage {effect.stage}:</div>
              <div className="itemContent">
                <ClassicButton
                  icon="shuffle"
                  onClick={() =>
                    act('dish_effect_to_buffer', {
                      dish_effect_to_buffer: effect.stage,
                    })
                  }
                >
                  Extract {effect.name}
                </ClassicButton>
              </div>
            </div>
          ))}
        </>
      )}
    </ClassicWindow>
  );
};
