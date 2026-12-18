import { useBackend } from '../backend';
import { ClassicButton, ClassicDisplayBar, ClassicWindow } from '../layouts';

type Cell = {
  charge: number;
  maxcharge: number;
};

type Data = {
  cell: Cell | null;
  coordx: number | null;
  coordy: number | null;
  coordz: number | null;
  pOffsetX: number;
  pOffsetY: number;
  recalibration_status: string;
};

export const TelescienceConsole = () => {
  const { act, data } = useBackend<Data>();
  const {
    cell,
    coordx,
    coordy,
    coordz,
    pOffsetX,
    pOffsetY,
    recalibration_status,
  } = data;
  const hasCoords = coordx !== null && coordy !== null && coordz !== null;

  return (
    <ClassicWindow width={380} height={210} scrollable>
      <div className="item">
        <div className="itemLabel">Recalibration:</div>
        <div className="itemContent">{recalibration_status}</div>
      </div>
      <div className="item">
        <div className="itemLabel">Offsets:</div>
        <div className="itemContent">
          <ClassicButton icon="gear" onClick={() => act('setPOffsetX')}>
            X offset: {pOffsetX}
          </ClassicButton>
          <ClassicButton icon="gear" onClick={() => act('setPOffsetY')}>
            Y offset: {pOffsetY}
          </ClassicButton>
        </div>
        <div className="itemLabel">Coordinates:</div>
        <div className="itemContent">
          <ClassicButton icon="gear" onClick={() => act('setx')}>
            X: {coordx}
          </ClassicButton>
          <ClassicButton icon="gear" onClick={() => act('sety')}>
            Y: {coordy}
          </ClassicButton>
          <ClassicButton icon="gear" onClick={() => act('setz')}>
            Z: {coordz}
          </ClassicButton>
        </div>
      </div>
      <div className="item">
        <div className="itemLabel">Controls:</div>
        <div className="itemContent">
          <ClassicButton
            icon="gear"
            disabled={!hasCoords}
            onClick={() => act('send')}
          >
            Send
          </ClassicButton>
          <ClassicButton
            icon="gear"
            disabled={!hasCoords}
            onClick={() => act('receive')}
          >
            Receive
          </ClassicButton>
          <ClassicButton icon="gear" onClick={() => act('recal')}>
            Recalibrate
          </ClassicButton>
        </div>
      </div>
      {!cell ? (
        <div className="notice">No power cell detected.</div>
      ) : (
        <div className="statusDisplay">
          <div className="line">
            <div className="statusLabel">Charge:</div>
            <ClassicDisplayBar
              value={cell.charge}
              min={0}
              max={cell.maxcharge}
              color={cell.charge < 1000 ? 'bad' : 'good'}
            />
            {cell.charge}/{cell.maxcharge}
            <ClassicButton icon="eject" onClick={() => act('eject_cell')}>
              Eject
            </ClassicButton>
          </div>
        </div>
      )}
    </ClassicWindow>
  );
};
