import { useBackend } from '../backend';
import { ClassicButton, ClassicDisplayBar, ClassicWindow } from '../layouts';

type SmEntry = {
  id: string;
  location: string;
  type: string;
};

type Data = {
  dps?: number;
  formatted_thermal_power?: string;
  id?: string | number;
  location?: string;
  oxygen?: number;
  screen: number;
  smlist?: SmEntry[];
  stability?: number;
  temperature?: number;
};

const precisionRound = (value: number, places: number) => {
  const multiplier = Math.pow(10, places);
  return Math.round(value * multiplier) / multiplier;
};

export const SupermatterMonitor = () => {
  const { act, data } = useBackend<Data>();
  const {
    dps = 0,
    formatted_thermal_power,
    id,
    location,
    oxygen = 0,
    screen,
    smlist,
    stability = 0,
    temperature = 0,
  } = data;

  return (
    <ClassicWindow width={520} height={340} scrollable>
      {screen ? (
        <>
          <div style={{ width: '100%', color: '#e9c183' }}>
            Available Targets on Frequency
          </div>
          <div className="statusDisplay">
            {smlist?.length ? (
              <table>
                <thead>
                  <tr>
                    <th>Type</th>
                    <th>ID Tag</th>
                    <th>Location</th>
                  </tr>
                </thead>
                <tbody>
                  {smlist.map((entry) => (
                    <tr key={`${entry.id}-${entry.location}`}>
                      <td>{entry.type}</td>
                      <td>{entry.id}</td>
                      <td>{entry.location}</td>
                    </tr>
                  ))}
                </tbody>
              </table>
            ) : (
              'No signals received on this frequency.'
            )}
          </div>
          <ClassicButton icon="arrowreturn-1-w" onClick={() => act('list')}>
            Return
          </ClassicButton>
        </>
      ) : id ? (
        <>
          <div className="item">
            <div className="itemLabel">Target Supermatter</div>
            <div className="itemContent">
              {id}{' '}
              <ClassicButton icon="search" onClick={() => act('list')}>
                List Available
              </ClassicButton>
            </div>
            <div className="itemLabel">Target Location</div>
            <div className="itemContent">{location}</div>
          </div>

          <div style={{ width: '100%', color: '#e9c183' }}>
            Supermatter Core Readings
          </div>
          <div className="statusDisplay">
            <div className="line">
              <div className="statusLabel">Instability Data</div>
              <div className="statusValue">
                <ClassicDisplayBar
                  value={stability}
                  min={0}
                  max={100}
                  color={stability > 5 ? 'bad' : 'neutral'}
                />
                {Math.round(stability)}% Instability
              </div>
            </div>
            <div className="line">
              <div className="statusLabel">Instability Rate:</div>
              <div className="statusValue">
                <div
                  className={dps > 0 ? 'statusValue bad' : 'statusValue good'}
                >
                  {precisionRound(dps, 2)}%
                </div>
              </div>
            </div>
            <div className="line">
              <div className="statusLabel">Temperature:</div>
              <div className="statusValue">
                <ClassicDisplayBar
                  value={temperature}
                  min={0}
                  max={1000}
                  color={
                    temperature > 800
                      ? 'bad'
                      : temperature > 500
                        ? 'neutral'
                        : 'good'
                  }
                />
                {Math.round(temperature)} Kelvin
              </div>
            </div>
            <div className="line">
              <div className="statusLabel">Composition:</div>
              <div className="statusValue">
                <ClassicDisplayBar
                  value={oxygen}
                  min={0}
                  max={100}
                  color={oxygen > 80 ? 'good' : 'neutral'}
                />
                {Math.round(oxygen)}% Oxygen
              </div>
            </div>
            <div className="line">
              <div className="statusLabel">Thermal output:</div>
              <div className="statusValue">~{formatted_thermal_power}</div>
            </div>
            <div className="line">
              {oxygen > 80 ? (
                <div className="statusValue good">
                  Radiation Conditions Optimal
                </div>
              ) : (
                <div className="statusValue average">
                  Radiation Conditions Standard
                </div>
              )}
            </div>
          </div>
        </>
      ) : (
        <div className="item">
          <div className="itemLabel">Target Supermatter:</div>
          <div className="itemContent">
            Not Linked{' '}
            <ClassicButton icon="search" onClick={() => act('list')}>
              List Available
            </ClassicButton>
          </div>
        </div>
      )}
    </ClassicWindow>
  );
};
