import { Fragment } from 'react';

import { useBackend } from '../backend';
import { ClassicButton, ClassicWindow } from '../layouts';

type App = {
  app: string;
  app_desc: string;
  app_name: string;
};

type Data = {
  has_pda_device: number;
  pda_apps: App[];
  pda_name: string;
};

export const PdaTerminal = () => {
  const { act, data } = useBackend<Data>();
  const { has_pda_device, pda_apps, pda_name } = data;

  return (
    <ClassicWindow width={800} height={700} scrollable>
      {!has_pda_device && (
        <>
          <span className="warning">
            <i>Please insert your PDA into the terminal to proceed.</i>
          </span>
          <br />
        </>
      )}

      <div className="item">
        <div className="itemLabel">Target PDA:</div>
        <div className="itemContent">
          <ClassicButton icon="eject" onClick={() => act('pda_device')}>
            {pda_name}
          </ClassicButton>
        </div>
      </div>

      {!!has_pda_device && (
        <div className="item">
          <table>
            <tbody>
              <tr>
                <th>Available Downloads</th>
              </tr>
              {pda_apps.map((app) => (
                <Fragment key={app.app}>
                  <tr>
                    <td>
                      <ClassicButton
                        onClick={() => act('purchase', { chosen_app: app.app })}
                      >
                        {app.app_name}
                      </ClassicButton>
                    </td>
                  </tr>
                  <tr>
                    <td>
                      <i>{app.app_desc}</i>
                    </td>
                  </tr>
                </Fragment>
              ))}
            </tbody>
          </table>
        </div>
      )}
      <hr />
      <div className="item">
        <ClassicButton onClick={() => act('new_pda')}>
          Purchase a new PDA (100$)
        </ClassicButton>
      </div>
    </ClassicWindow>
  );
};
