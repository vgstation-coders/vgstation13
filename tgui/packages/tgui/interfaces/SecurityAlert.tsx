import { useBackend } from '../backend';
import { ClassicButton, ClassicWindow } from '../layouts';

type Data = {
  alerts?: string[];
};

export const SecurityAlert = () => {
  const { data } = useBackend<Data>();
  const alerts = data.alerts ?? [];

  return (
    <ClassicWindow width={450} height={200} scrollable>
      <table width="100%">
        <tbody>
          {alerts.map((alert, index) => (
            <tr key={index}>
              <td>
                <div className="statusValue">
                  <ClassicButton>
                    <span dangerouslySetInnerHTML={{ __html: alert }} />
                  </ClassicButton>
                </div>
              </td>
            </tr>
          ))}
        </tbody>
      </table>
    </ClassicWindow>
  );
};
