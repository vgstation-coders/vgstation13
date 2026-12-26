import { useBackend } from '../backend';
import { ClassicDisplayBar, ClassicWindow } from '../layouts';

type Reagent = {
  key1: string;
  key2: number;
};

type Data = {
  core_status?: number;
  field_color?: string;
  field_diameter?: number;
  field_frequency?: number;
  field_mega_energy?: number;
  field_strength?: number;
  field_string?: string;
  field_sub_mega_energy?: number;
  idtag?: string;
  linked_core: number;
  list_of_reagents?: Reagent[];
  owned_field?: number;
  power_available?: number;
  power_needed?: number;
  targeted_field_strength?: number;
};

const fieldColor = (color?: string) => {
  if (color === 'orange') {
    return 'orange';
  }
  if (color === 'green') {
    return 'green';
  }
  return 'red';
};

export const RustCoreMonitor = () => {
  const { data } = useBackend<Data>();
  const {
    core_status,
    field_color,
    field_diameter,
    field_frequency,
    field_mega_energy,
    field_strength,
    field_string,
    field_sub_mega_energy,
    idtag,
    linked_core,
    list_of_reagents,
    owned_field,
    power_available,
    power_needed,
    targeted_field_strength,
  } = data;

  return (
    <ClassicWindow width={650} height={500} scrollable>
      <div style={{ minWidth: '480px' }}>
        {!linked_core ? (
          <span style={{ color: 'red' }}>
            <b>No linked R-UST Mk. 7 pattern Electromagnetic Field Generator</b>
          </span>
        ) : (
          <>
            <h3>Device Data</h3>
            <div className="item">
              <div className="itemLabelWide">Device ID Tag:</div>
              <div className="itemContentSmall">{idtag}</div>
            </div>
            {!core_status ? (
              <b>
                <span style={{ color: 'red' }}>ERROR: Device unresponsive</span>
              </b>
            ) : (
              <>
                <div className="item">
                  <div className="itemLabelWide">Device Power Status:</div>
                  <div className="itemContentSmall">
                    <ClassicDisplayBar
                      value={power_available ?? 0}
                      min={0}
                      max={power_needed ?? 0}
                      text={`${power_available}/${power_needed}`}
                    />
                  </div>
                </div>
                <div className="item">
                  <div className="itemLabelWide">Device Field Status:</div>
                  <div className="itemContentSmall">
                    <span style={{ color: fieldColor(field_color) }}>
                      {field_string}
                    </span>
                  </div>
                </div>

                <div className="item">&nbsp;</div>
                <h3>Tokamak Field Settings</h3>
                <div className="item">
                  <div className="itemLabelWide">
                    Targeted Field power density (W.m<sup>-3</sup>):
                  </div>
                  <div className="itemContentSmall">
                    {targeted_field_strength}
                  </div>
                </div>
                <div className="item">
                  <div className="itemLabelWide">Field frequency (MHz):</div>
                  <div className="itemContentSmall">{field_frequency}</div>
                </div>
                <h3>Active Field Data</h3>
                {!owned_field ? (
                  <div className="item">
                    <span style={{ color: 'red' }}>
                      No active field detected.
                    </span>
                  </div>
                ) : (
                  <>
                    <div className="item">
                      <div className="itemLabelWide">
                        Active Field Power Density (W.m<sup>-3</sup>):
                      </div>
                      <div className="itemContentSmall">
                        <ClassicDisplayBar
                          value={field_strength ?? 0}
                          min={0}
                          max={targeted_field_strength ?? 0}
                          text={`${field_strength}/${targeted_field_strength}`}
                        />
                      </div>
                    </div>
                    <div className="item">
                      <div className="itemLabelWide">
                        Approximate field diameter (m):
                      </div>
                      <div className="itemContentSmall">{field_diameter}</div>
                    </div>
                    <div className="item">
                      <div className="itemLabelWide">Field mega energy:</div>
                      <div className="itemContentSmall">
                        {field_mega_energy}
                      </div>
                    </div>
                    <div className="item">
                      <div className="itemLabelWide">
                        Field sub-mega energy:
                      </div>
                      <div className="itemContentSmall">
                        <ClassicDisplayBar
                          value={field_sub_mega_energy ?? 0}
                          min={0}
                          max={1000000}
                          text={`${field_sub_mega_energy}/1000000`}
                        />
                      </div>
                    </div>

                    <div className="item">&nbsp;</div>

                    <h3>Field Dormant Reagents</h3>
                    <br />
                    <table>
                      <tbody>
                        <tr>
                          <th>Name</th>
                          <th>Amount</th>
                        </tr>
                        {(list_of_reagents || []).map((reagent) => (
                          <tr key={reagent.key1}>
                            <td>{reagent.key1}</td>
                            <td>{reagent.key2}</td>
                          </tr>
                        ))}
                      </tbody>
                    </table>
                  </>
                )}
              </>
            )}
          </>
        )}
      </div>
    </ClassicWindow>
  );
};
