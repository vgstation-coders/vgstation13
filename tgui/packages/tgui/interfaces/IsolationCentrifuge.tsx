import { useBackend } from '../backend';
import { ClassicButton, ClassicDisplayBar, ClassicWindow } from '../layouts';

type Vial = {
  display_reagent?: string | null;
  has_antibodies?: number;
  has_pathogen?: number;
  inserted: number;
  name?: string;
  task_progress?: number;
  task_target_name?: string;
  task_type?: string | null;
  vaccines?: string;
};

type Data = {
  base_efficiency: number;
  efficiency: number;
  imbalance: number;
  on: number;
  vials: Vial[];
};

const DIRECTIONS = ['w', 'n', 'e', 's'] as const;

export const IsolationCentrifuge = () => {
  const { act, data } = useBackend<Data>();
  const { base_efficiency, efficiency, imbalance, on, vials } = data;

  return (
    <ClassicWindow width={700} height={500} scrollable>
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

      <h3>Vials</h3>

      <table className="statusDisplay">
        <tbody>
          {vials.map((vial, index) => (
            <tr key={index}>
              <td>
                <div className={`uiIcon16 icon-arrow-1-${DIRECTIONS[index]}`} />
              </td>
              {!vial.inserted ? (
                <>
                  <td style={{ minWidth: '65px' }}>
                    <ClassicButton
                      icon={on ? 'locked' : 'arrowstop-1-s'}
                      disabled={!!on}
                      className="wide"
                      onClick={() =>
                        act('insertvial', { insertvial: index + 1 })
                      }
                    >
                      Insert
                    </ClassicButton>
                  </td>
                  <td style={{ minWidth: '50px' }}>empty</td>
                </>
              ) : (
                <>
                  <td style={{ minWidth: '65px' }}>
                    <ClassicButton
                      icon={on ? 'locked' : 'eject'}
                      disabled={!!on}
                      className="wide"
                      onClick={() => act('ejectvial', { ejectvial: index + 1 })}
                    >
                      Eject
                    </ClassicButton>
                  </td>
                  <td style={{ minWidth: '50px' }}>{vial.name}</td>
                  {!vial.task_type ? (
                    vial.display_reagent === null ? (
                      <td>no blood detected</td>
                    ) : vial.display_reagent === 'vaccine' ? (
                      <td>vaccine ({vial.vaccines})</td>
                    ) : (
                      <>
                        <td>
                          blood (
                          {vial.has_pathogen
                            ? 'pathogen detected'
                            : 'no pathogen detected'}
                          )
                        </td>
                        <td>
                          {!!vial.has_pathogen && (
                            <ClassicButton
                              icon="arrowstop-1-s"
                              className="wide"
                              onClick={() =>
                                act('isolate', { isolate: index + 1 })
                              }
                            >
                              Isolate
                            </ClassicButton>
                          )}
                        </td>
                        <td>
                          <ClassicButton
                            icon="plus"
                            className="wide"
                            disabled={!vial.has_antibodies}
                            onClick={() =>
                              act('synthvaccine', { synthvaccine: index + 1 })
                            }
                          >
                            {vial.has_antibodies
                              ? 'Vaccine'
                              : 'Vaccine (antibody density too low)'}
                          </ClassicButton>
                        </td>
                      </>
                    )
                  ) : (
                    <>
                      <td>
                        {vial.task_type === 'dish'
                          ? 'isolating'
                          : 'synthesizing vaccine'}{' '}
                        ({vial.task_target_name})
                      </td>
                      <td>
                        <ClassicButton
                          icon="cancel"
                          className="wide"
                          onClick={() =>
                            act('interrupt', { interrupt: index + 1 })
                          }
                        >
                          Cancel
                        </ClassicButton>
                      </td>
                      <td style={{ minWidth: '100px' }}>
                        <ClassicDisplayBar
                          value={vial.task_progress ?? 0}
                          max={100}
                          color="wide"
                          text={`${Math.round(vial.task_progress ?? 0)}%`}
                        />
                      </td>
                    </>
                  )}
                </>
              )}
            </tr>
          ))}
        </tbody>
      </table>

      <h3>Status</h3>

      {!!on && imbalance >= 20 && (
        <div className="notice">
          WARNING: Load severely unbalanced. Throttling performance for safety.
        </div>
      )}

      <div className="item">
        <div className="itemLabel">Vial Chamber Lock:</div>
        <div className="itemContent">
          <span className="good">{on ? 'Secured' : 'Unlocked'}</span>
        </div>
        <div className="itemLabel">Power Usage:</div>
        <div className="itemContent">
          <span className={on ? 'average' : 'good'}>{on ? 'High' : 'Low'}</span>
        </div>
        <div className="itemLabel">Current RPM:</div>
        <div className="itemContent">
          {!on ? (
            <span className="good">0</span>
          ) : (
            <span
              className={efficiency === base_efficiency ? 'good' : 'average'}
            >
              ~{Math.round(efficiency * 2000)}
            </span>
          )}
        </div>
      </div>

      <div className="item safetyWarnings">
        Do not operate without appropriate training.
        <br />
        Operating with imbalanced loads for long durations of time can result in
        wear of centrifuge mechanism.
        <br />
        Do not attempt to bypass centrifuge chamber locking mechanism while
        device is active.
        <br />
        Do not activate device if centrifuge chamber locking mechanism fails to
        engage.
        <br />
      </div>
    </ClassicWindow>
  );
};
