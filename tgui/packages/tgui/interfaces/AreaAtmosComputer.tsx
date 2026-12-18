import { useBackend } from '../backend';
import { ClassicButton, ClassicWindow } from '../layouts';

type Scrubber = {
  full_name: string;
  id: number;
  isOperating: number;
  pressure: number;
};

type Data = {
  scrubbers: Scrubber[];
  zone_text: string;
};

const precisionRound = (value: number, places: number) => {
  const multiplier = Math.pow(10, places);
  return Math.round(value * multiplier) / multiplier;
};

export const AreaAtmosComputer = () => {
  const { act, data } = useBackend<Data>();
  const { scrubbers, zone_text } = data;

  return (
    <ClassicWindow width={300} height={400} scrollable>
      <h3>Scrubbers:</h3>
      <div className="line">
        <ClassicButton icon="refresh" onClick={() => act('refresh')}>
          Refresh
        </ClassicButton>
      </div>
      {(scrubbers || []).length ? (
        (scrubbers || []).map((scrubber) => (
          <div className="statusDisplay" key={scrubber.id}>
            <div className="line">
              <b>{scrubber.full_name}:</b>
            </div>
            <div className="line">
              <div className="statusLabel">Operating:</div>
              <div className="statusValue">
                <ClassicButton
                  icon="power"
                  selected={!!scrubber.isOperating}
                  className={scrubber.isOperating ? undefined : 'red'}
                  onClick={() => act('toggle', { id: scrubber.id })}
                >
                  {scrubber.isOperating ? 'On' : 'Off'}
                </ClassicButton>
              </div>
            </div>
            <div className="line">
              <div className="statusLabel">Holding tank pressure:</div>
              <div className="statusValue">
                {precisionRound(scrubber.pressure, 4)} kPa
              </div>
            </div>
          </div>
        ))
      ) : (
        <div className="line">No scrubbers connected.</div>
      )}

      <div className="line">{zone_text}</div>
    </ClassicWindow>
  );
};
