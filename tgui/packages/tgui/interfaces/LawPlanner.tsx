import { useBackend } from '../backend';
import { ClassicButton, ClassicWindow } from '../layouts';

type CrimeButton = {
  className: string;
  label: string;
  value: number | null;
};

type CrimeColumn = {
  buttons: CrimeButton[];
  key: string;
  label: string;
};

type Data = {
  announce: number;
  arresttime: string;
  crimes: string;
  perp?: string;
  starttimer: number;
  timearrest: number;
  timer: number;
};

const CRIME_COLUMNS: CrimeColumn[] = [
  {
    label: 'Assault',
    key: 'assault',
    buttons: [
      { label: 'MINOR ASSAULT', value: 1, className: 'greenButton' },
      { label: 'ASSAULT', value: 2, className: 'greenButton' },
      { label: 'ABDUCTION', value: 3, className: 'yellowButton' },
      { label: '', value: null, className: 'yellowButton' },
      { label: 'MANSLAUGHTER', value: 5, className: 'redButton' },
      { label: 'MURDER', value: 6, className: 'redButton' },
    ],
  },
  {
    label: 'Damage',
    key: 'damage',
    buttons: [
      { label: 'VANDALISM', value: 1, className: 'greenButton' },
      { label: '', value: null, className: 'greenButton' },
      { label: 'NEGLIGANCE', value: 3, className: 'yellowButton' },
      { label: 'SABOTAGE', value: 4, className: 'yellowButton' },
      { label: 'UNAUTH UPLOAD', value: 5, className: 'redButton' },
      { label: 'GRAND SABOTAGE', value: 6, className: 'redButton' },
    ],
  },
  {
    label: 'Theft',
    key: 'theft',
    buttons: [
      { label: 'PETTY THEFT', value: 1, className: 'greenButton' },
      { label: '', value: null, className: 'greenButton' },
      { label: 'THEFT', value: 3, className: 'yellowButton' },
      { label: '', value: null, className: 'yellowButton' },
      { label: 'GRAND THEFT', value: 5, className: 'redButton' },
      { label: '', value: null, className: 'redButton' },
    ],
  },
  {
    label: 'Contraband',
    key: 'contraband',
    buttons: [
      { label: 'MAKESHIFT WEP', value: 1, className: 'greenButton' },
      { label: '', value: null, className: 'greenButton' },
      { label: 'WEAPON/EXPLOS', value: 3, className: 'yellowButton' },
      { label: '', value: null, className: 'yellowButton' },
      { label: 'DISTRIB/MECHS', value: 5, className: 'redButton' },
      { label: 'ENEMY CONTRAB', value: 6, className: 'redButton' },
    ],
  },
];

const CRIME_COLUMNS_2: CrimeColumn[] = [
  {
    label: 'Trespass',
    key: 'trespass',
    buttons: [
      { label: 'MINOR TRESPASS', value: 1, className: 'greenButton' },
      { label: '', value: null, className: 'greenButton' },
      { label: 'TRESPASS', value: 3, className: 'yellowButton' },
      { label: '', value: null, className: 'yellowButton' },
      { label: 'MAJOR TRESPASS', value: 5, className: 'redButton' },
      { label: '', value: null, className: 'redButton' },
    ],
  },
  {
    label: 'Escape',
    key: 'escape',
    buttons: [
      { label: 'RESIST ARREST', value: 1, className: 'greenButton' },
      { label: '', value: null, className: 'greenButton' },
      { label: 'ESCAPE', value: 3, className: 'yellowButton' },
      { label: 'INTERFERENCE', value: 4, className: 'yellowButton' },
      { label: 'GRAND ESCAPE', value: 5, className: 'redButton' },
      { label: 'DEIMPLANTING', value: 6, className: 'redButton' },
    ],
  },
  {
    label: 'Insubordination',
    key: 'insubordination',
    buttons: [
      { label: 'MISUSE COMMS', value: 1, className: 'greenButton' },
      { label: 'INSUBORD', value: 2, className: 'greenButton' },
      { label: 'FRAMING', value: 3, className: 'yellowButton' },
      { label: '', value: null, className: 'yellowButton' },
      { label: 'POWER ABUSE', value: 5, className: 'redButton' },
      { label: 'ENEMY OF CORP', value: 6, className: 'redButton' },
    ],
  },
];

const CrimeColumns = (props: {
  act: (action: string, params?: object) => void;
  columns: CrimeColumn[];
}) => {
  const { act, columns } = props;

  return (
    <div className="item">
      {columns.map((column) => (
        <div key={column.key} style={{ float: 'left', width: '25%' }}>
          <div className="itemLabel">{column.label}</div>
          {column.buttons.map((button, index) => (
            <div className="line" key={`${column.key}-${index}`}>
              <ClassicButton
                className={button.className}
                onClick={
                  button.value === null
                    ? undefined
                    : () => act(column.key, { [column.key]: button.value })
                }
              >
                {button.label || '\u00a0'}
              </ClassicButton>
            </div>
          ))}
        </div>
      ))}
    </div>
  );
};

export const LawPlanner = () => {
  const { act, data } = useBackend<Data>();
  const { announce, arresttime, crimes, perp, starttimer, timearrest, timer } =
    data;

  return (
    <ClassicWindow width={520} height={500} scrollable>
      <div className="item">
        {!!perp && (
          <>
            <div className="itemLabel">Record:</div>
            <div className="itemContent">
              <span className="average">{perp}</span>{' '}
              <ClassicButton onClick={() => act('clear', { clear: 'record' })}>
                X
              </ClassicButton>
            </div>
          </>
        )}
        {!!timearrest && (
          <>
            <div className="itemLabel">Time of Arrest:</div>
            <div className="itemContent">
              <span className="average">{arresttime}</span>{' '}
              <ClassicButton
                onClick={() => act('clear', { clear: 'arresttime' })}
              >
                X
              </ClassicButton>
            </div>
          </>
        )}
        <div className="itemLabel">Rapsheet:</div>
        <div className="itemContent">
          {crimes} ({timer}){' '}
          <ClassicButton onClick={() => act('clear', { clear: 'rapsheet' })}>
            X
          </ClassicButton>
        </div>
      </div>
      <div className="item">
        <ClassicButton
          icon="volume-on"
          className={announce ? 'greenBackground' : undefined}
          onClick={() => act('toggle', { toggle: 'announce' })}
        >
          Announce Charges
        </ClassicButton>
        <ClassicButton
          icon="play"
          className={starttimer ? 'greenBackground' : undefined}
          onClick={() => act('toggle', { toggle: 'starttimer' })}
        >
          Autostart Celltimer
        </ClassicButton>
        <ClassicButton
          icon="clock"
          className={timearrest ? 'greenBackground' : undefined}
          onClick={() => act('toggle', { toggle: 'timearrest' })}
        >
          Time Arrest
        </ClassicButton>
      </div>
      <CrimeColumns act={act} columns={CRIME_COLUMNS} />
      <CrimeColumns act={act} columns={CRIME_COLUMNS_2} />
    </ClassicWindow>
  );
};
