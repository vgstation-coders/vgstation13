import { useBackend } from '../backend';
import { ClassicButton, ClassicWindow } from '../layouts';
import { sanitizeText } from '../sanitize';

type Shuttle = {
  call_label: string;
  cancel_label: string;
  eta?: string;
  on: number;
  pos: number;
};

type Preset = {
  desc: string;
  label: string;
  name: string;
};

type Alert = {
  alert: string;
  desc: string;
  label: string;
};

type StatDisplay = {
  alerts: Alert[];
  line_1: string;
  line_2: string;
  presets: Preset[];
  type: string;
};

type Message = {
  body: string;
  id: number;
  title: string;
};

type Level = {
  id: number;
  name: string;
};

type Data = {
  authenticated: number;
  current_message: number;
  defcon_1_enabled: number;
  emagged: number;
  ert_sent: number;
  exploration_terminated: number;
  is_ai: number;
  is_odyssey: number;
  last_shipment_time: string;
  levels: Level[];
  messages: Message[];
  next_shipment_time: string;
  portopen: number;
  screen: number;
  security_level: number;
  shuttle: Shuttle;
  shuttle_log?: { text: string }[];
  stat_display: StatDisplay;
  str_security_level: string;
};

const html = (value: string) => ({
  __html: sanitizeText(value, false, [
    'b',
    'i',
    'u',
    'br',
    'hr',
    'span',
    'div',
    'p',
    'sub',
    'sup',
  ]),
});

export const Communications = () => {
  const { act, data } = useBackend<Data>();
  const { authenticated, is_ai, screen, shuttle } = data;

  return (
    <ClassicWindow width={400} height={500} scrollable>
      {!authenticated ? (
        <div className="notice">
          Please swipe your ID card.{' '}
          <ClassicButton icon="unlocked" onClick={() => act('login')}>
            Log In
          </ClassicButton>
        </div>
      ) : (
        <>
          {!is_ai && (
            <div className="notice">
              Please remember to{' '}
              <ClassicButton icon="locked" onClick={() => act('logout')}>
                Log Out
              </ClassicButton>
            </div>
          )}
          <div className="item">
            <h3>Emergency Shuttle:</h3>
            {!!shuttle.eta && (
              <>
                <div className="itemLabel">ETA:</div>
                <div className="itemContents">{shuttle.eta}</div>
              </>
            )}
            <div className="itemLabel">Options:</div>
            <div className="itemContents">
              {shuttle.pos === 0 && (
                <>
                  {!!shuttle.on && !is_ai ? (
                    <ClassicButton
                      icon="arrowreturnthick-1-w"
                      onClick={() => act('cancelshuttle')}
                    >
                      {shuttle.cancel_label}
                    </ClassicButton>
                  ) : !shuttle.on ? (
                    <ClassicButton
                      icon="arrowthickstop-1-s"
                      onClick={() => act('callshuttle')}
                    >
                      {shuttle.call_label}
                    </ClassicButton>
                  ) : null}
                </>
              )}
              <ClassicButton icon="note" onClick={() => act('ViewShuttleLog')}>
                Show logs
              </ClassicButton>
            </div>
          </div>

          {screen === 1 && <MainScreen act={act} data={data} />}
          {screen === 2 && <StatusScreen act={act} data={data} />}
          {screen === 3 && <MessagesScreen act={act} data={data} />}
          {screen === 4 && <SecurityScreen act={act} data={data} />}
          {screen === 5 && <ErtScreen act={act} data={data} />}
          {screen === 6 && <ShuttleLogScreen act={act} data={data} />}
        </>
      )}
    </ClassicWindow>
  );
};

const MainScreen = (props: {
  act: (action: string, params?: object) => void;
  data: Data;
}) => {
  const { act, data } = props;

  return (
    <>
      <h3>Menu</h3>
      <div className="item">
        {data.authenticated === 2 && (
          <>
            <div className="line">
              <ClassicButton icon="alert" onClick={() => act('announce')}>
                Make an Announcement
              </ClassicButton>
            </div>
            <div className="line">
              {data.emagged ? (
                <ClassicButton
                  icon="mail-closed"
                  onClick={() => act('MessageSyndicate')}
                >
                  Message [UNKNOWN]
                </ClassicButton>
              ) : (
                <ClassicButton
                  icon="mail-closed"
                  onClick={() => act('MessageCentcomm')}
                >
                  Message CentComm
                </ClassicButton>
              )}
              {!!data.emagged && (
                <ClassicButton
                  icon="refresh"
                  onClick={() => act('RestoreBackup')}
                >
                  Reset Relays
                </ClassicButton>
              )}
            </div>
          </>
        )}
        <div className="line">
          <ClassicButton
            icon="signal-diag"
            onClick={() => act('changeseclevel')}
          >
            Change Alert Level
          </ClassicButton>
        </div>
        <div className="line">
          <ClassicButton icon="info" onClick={() => act('status')}>
            Change Status Displays
          </ClassicButton>
        </div>
        <div className="line">
          <ClassicButton icon="comment" onClick={() => act('messagelist')}>
            Message List
          </ClassicButton>
        </div>
        {!data.is_odyssey && (
          <>
            <div className="line">
              {data.portopen ? (
                <ClassicButton
                  icon="key"
                  className="redBackground"
                  onClick={() => act('SetPortRestriction')}
                >
                  Close Trader Port
                </ClassicButton>
              ) : (
                <ClassicButton
                  icon="key"
                  className="linkOn"
                  onClick={() => act('SetPortRestriction')}
                >
                  Open Trader Port
                </ClassicButton>
              )}
            </div>
            {data.authenticated === 2 && (
              <div className="line">
                {data.exploration_terminated ? (
                  <ClassicButton
                    icon="power"
                    className="linkOn"
                    onClick={() => act('ToggleExplorationProgram')}
                  >
                    Reactivate Exploration Program
                  </ClassicButton>
                ) : (
                  <ClassicButton
                    icon="cancel"
                    className="redBackground"
                    onClick={() => act('ToggleExplorationProgram')}
                  >
                    Suspend Exploration Program
                  </ClassicButton>
                )}
              </div>
            )}
          </>
        )}
        {(data.str_security_level === 'red' ||
          data.str_security_level === 'delta') && (
          <div className="line">
            <ClassicButton icon="alert" onClick={() => act('emergency_screen')}>
              Request Response Team
            </ClassicButton>
          </div>
        )}
        {!!data.defcon_1_enabled && (
          <div className="line">
            <div className="notice">DEFCON-1 Biohazard Level 5 supplies</div>
            <i>
              The equipment will be transfered in any available spot adjacent to
              the console.
            </i>{' '}
            <br />
            Last shipment: {data.last_shipment_time}, new supplies available at{' '}
            {data.next_shipment_time}
          </div>
        )}
        {!!data.defcon_1_enabled && (
          <>
            <div className="line">
              <ClassicButton
                onClick={() => act('request_supplies', { supplies: 'medical' })}
              >
                Request Medical Supplies
              </ClassicButton>
            </div>
            <div className="line">
              <ClassicButton
                onClick={() =>
                  act('request_supplies', { supplies: 'engineering' })
                }
              >
                Request Engineering Supplies
              </ClassicButton>
            </div>
            <div className="line">
              <ClassicButton
                onClick={() => act('request_supplies', { supplies: 'weapons' })}
              >
                Request Weapons
              </ClassicButton>
            </div>
          </>
        )}
      </div>
    </>
  );
};

const StatusScreen = (props: {
  act: (action: string, params?: object) => void;
  data: Data;
}) => {
  const { act, data } = props;
  const { stat_display } = data;

  return (
    <>
      <h2>Status Displays</h2>
      <ClassicButton icon="home" onClick={() => act('main')}>
        Back
      </ClassicButton>
      <h3>Presets</h3>
      {stat_display.presets.map((preset) => (
        <div className="line" key={preset.name}>
          <div className="statusLabel">
            <ClassicButton
              icon="info"
              selected={preset.name === stat_display.type}
              onClick={() => act('setstat', { statdisp: preset.name })}
            >
              {preset.label}
            </ClassicButton>
          </div>
        </div>
      ))}
      <h3>Alerts</h3>
      {stat_display.alerts.map((alert) => (
        <div className="line" key={alert.alert}>
          <div className="statusLabel">
            <ClassicButton
              icon="alert"
              selected={alert.alert === stat_display.type}
              onClick={() =>
                act('setstat', { statdisp: 'alert', alert: alert.alert })
              }
            >
              {alert.label}
            </ClassicButton>
          </div>
        </div>
      ))}
      <h3>Messages</h3>
      <div className="item">
        {!!stat_display.type && (
          <>
            <div className="line">
              <div className="statusLabel">
                <ClassicButton icon="gear" onClick={() => act('setmsg1')}>
                  Line 1:
                </ClassicButton>
              </div>
              <div className="statusValue">{stat_display.line_1}</div>
            </div>
            <div className="line">
              <div className="statusLabel">
                <ClassicButton icon="gear" onClick={() => act('setmsg2')}>
                  Line 2:
                </ClassicButton>
              </div>
              <div className="statusValue">{stat_display.line_2}</div>
            </div>
          </>
        )}
      </div>
    </>
  );
};

const MessagesScreen = (props: {
  act: (action: string, params?: object) => void;
  data: Data;
}) => {
  const { act, data } = props;

  return (
    <>
      <h3>Messages</h3>
      {!!data.current_message ? (
        <>
          {data.messages.map((message) =>
            message.id === data.current_message ? (
              <div key={message.id}>
                <ClassicButton icon="home" onClick={() => act('messagelist')}>
                  Messages
                </ClassicButton>
                <h3 dangerouslySetInnerHTML={html(message.title)} />
                <div
                  className="item"
                  dangerouslySetInnerHTML={html(message.body)}
                />
              </div>
            ) : null,
          )}
        </>
      ) : (
        <>
          <ClassicButton icon="home" onClick={() => act('main')}>
            Back
          </ClassicButton>
          {data.messages.map((message) => (
            <div className="line" key={message.id}>
              <ClassicButton
                icon="mail-open"
                onClick={() => act('messagelist', { msgid: message.id })}
              >
                Open
              </ClassicButton>
              <ClassicButton
                icon="close"
                className="red"
                onClick={() => act('delmessage', { msgid: message.id })}
              >
                Delete
              </ClassicButton>
              <span dangerouslySetInnerHTML={html(message.title)} />
            </div>
          ))}
        </>
      )}
    </>
  );
};

const SecurityScreen = (props: {
  act: (action: string, params?: object) => void;
  data: Data;
}) => {
  const { act, data } = props;

  return (
    <>
      <h3>Security Level</h3>
      <ClassicButton icon="home" onClick={() => act('main')}>
        Back
      </ClassicButton>
      <div className="item">
        <div className="line">
          <div className="itemLabel">Security Level:</div>
          <div className={`itemContents ${data.str_security_level}`}>
            {data.str_security_level}
          </div>
        </div>
        <div className="line">
          <div className="itemLabel">Presets:</div>
          <div className="itemContents">
            {data.levels.map((level) => (
              <ClassicButton
                key={level.id}
                icon="comment"
                selected={level.id === data.security_level}
                onClick={() => act('newalertlevel', { level: level.id })}
              >
                {level.name}
              </ClassicButton>
            ))}
          </div>
        </div>
      </div>
    </>
  );
};

const ErtScreen = (props: {
  act: (action: string, params?: object) => void;
  data: Data;
}) => {
  const { act, data } = props;

  return (
    <>
      <h3>Emergency Response Team</h3>
      <ClassicButton icon="home" onClick={() => act('main')}>
        Back
      </ClassicButton>
      <div className="item">
        {data.ert_sent === 1 && <h2>ERT Enroute</h2>}
        <div className="line">
          <div className="itemLabel">Security Level:</div>
          <div className={`itemContents ${data.str_security_level}`}>
            {data.str_security_level}
          </div>
        </div>
        <ClassicButton
          icon="comment"
          disabled={data.ert_sent === 1}
          onClick={() => act('request_emergency_team')}
        >
          Request Emergency Response Team
        </ClassicButton>
      </div>
    </>
  );
};

const ShuttleLogScreen = (props: {
  act: (action: string, params?: object) => void;
  data: Data;
}) => {
  const { act, data } = props;

  return (
    <>
      <h3>Emergency shuttle log</h3>
      <ClassicButton icon="home" onClick={() => act('main')}>
        Back
      </ClassicButton>
      <div className="item">
        <div className="line">
          <div className="itemLabel">History:</div>
          <div className="itemContents">
            {(data.shuttle_log ?? []).map((entry, index) => (
              <div key={index}>
                <br />
                <span dangerouslySetInnerHTML={html(entry.text)} />
              </div>
            ))}
          </div>
        </div>
      </div>
    </>
  );
};
