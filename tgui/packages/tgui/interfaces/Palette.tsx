import { useBackend } from '../backend';
import { ClassicButton, ClassicWindow } from '../layouts';

type PaintColour = {
  base_color: string;
  nano_paint: string;
  tag: string;
};

type Data = {
  paint_colours?: PaintColour[];
};

export const Palette = () => {
  const { act, data } = useBackend<Data>();
  const colours = data.paint_colours ?? [];

  return (
    <ClassicWindow width={580} height={410} scrollable>
      <h3>Palette </h3>
      {colours.map((colour) => (
        <div className="item" key={colour.tag}>
          <span
            style={{
              border: `2px solid ${colour.nano_paint}`,
              backgroundColor: colour.base_color,
            }}
          >
            &nbsp;&nbsp;&nbsp;
          </span>{' '}
          <ClassicButton
            onClick={() => act('colour', { act: 'apply', colour: colour.tag })}
          >
            Apply
          </ClassicButton>
          <ClassicButton
            onClick={() =>
              act('colour', { act: 'duplicate', colour: colour.tag })
            }
          >
            Duplicate
          </ClassicButton>
          <ClassicButton
            onClick={() => act('colour', { act: 'delete', colour: colour.tag })}
          >
            Delete
          </ClassicButton>{' '}
          <br />
        </div>
      ))}
      {!colours.length && 'No colours in palette yet.'}
      <h3>---</h3>
      <ClassicButton onClick={() => act('wash_pencil', { wash_pencil: 1 })}>
        Wash pencil
      </ClassicButton>
    </ClassicWindow>
  );
};
