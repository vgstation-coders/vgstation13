import { useBackend } from '../backend';
import { ClassicButton, ClassicHtml, ClassicWindow } from '../layouts';

type Data = {
  crystals: number;
  currentweather: string;
  error?: string | null;
  forecast: string;
  remaining_time: string;
};

export const WeatherControl = () => {
  const { act, data } = useBackend<Data>();
  const { crystals, currentweather, error, forecast, remaining_time } = data;

  return (
    <ClassicWindow width={380} height={250} scrollable>
      {error ? (
        <div className="item">
          <div className="statusDisplay">
            <div className="line">
              <span className="bad">{error}</span>
            </div>
          </div>
        </div>
      ) : (
        <>
          <div className="item">
            <div className="statusDisplay">
              <div className="line">
                <div className="statusLabel">Crystal refraction:</div>
                <div className="statusValue">{crystals}</div>
              </div>
            </div>
          </div>
          <div className="item">
            <div className="statusDisplay">
              <div className="line">
                <div className="statusLabel">Current snowfall:</div>
                <div className="statusValue">
                  <ClassicHtml html={currentweather} /> ({remaining_time})
                </div>
              </div>
              <div className="line">
                <div className="statusLabel">Forecast:</div>
                <div className="statusValue">
                  <ClassicHtml html={forecast} />
                </div>
              </div>
            </div>
          </div>
          <div className="item">
            <div className="statusDisplay">
              <div className="line">
                <ClassicButton
                  icon="arrowrefresh-1-w"
                  onClick={() => act('disrupt')}
                >
                  Disrupt
                </ClassicButton>
                <ClassicButton
                  icon="arrowstop-1-n"
                  onClick={() => act('intensify')}
                >
                  Intensify
                </ClassicButton>
                <ClassicButton
                  icon="arrowstop-1-s"
                  onClick={() => act('abate')}
                >
                  Abate
                </ClassicButton>
              </div>
            </div>
          </div>
        </>
      )}
    </ClassicWindow>
  );
};
