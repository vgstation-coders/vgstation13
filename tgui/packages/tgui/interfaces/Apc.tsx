import { useBackend } from '../backend';
import {
  ClassicButton,
  ClassicDisplayBar,
  ClassicItem,
  ClassicNotice,
  ClassicWindow,
} from '../layouts';

type PowerChannel = {
  id: string;
  powerLoad: number;
  status: number;
  title: string;
};

type Data = {
  chargeMode: number;
  chargingStatus: number;
  coverLocked: number;
  externalPower: number;
  isOperating: number;
  locked: number;
  malfStatus: number;
  powerCellCharge: number | null;
  powerCellMaxCharge: number | null;
  powerCellStatus: number | null;
  powerChannels: PowerChannel[];
  siliconUser: number;
  totalLoad: number;
};

const cellColor = (status: number) => {
  if (status >= 50) {
    return 'good';
  }
  if (status >= 25) {
    return 'average';
  }
  return 'bad';
};

export const Apc = () => {
  const { act, data } = useBackend<Data>();
  const {
    chargeMode,
    chargingStatus,
    coverLocked,
    externalPower,
    isOperating,
    locked,
    malfStatus,
    powerCellCharge,
    powerCellMaxCharge,
    powerCellStatus,
    powerChannels,
    siliconUser,
    totalLoad,
  } = data;

  const silicon = !!siliconUser;
  const lockedOut = !!locked && !silicon;

  return (
    <ClassicWindow width={520} height={silicon ? 465 : 440} scrollable>
      <ClassicNotice>
        {silicon ? (
          <>
            <div className="itemContentSmall">Interface Lock:</div>
            <div className="itemContentFull">
              <ClassicButton
                icon="locked"
                selected={!!locked}
                onClick={() => act('toggleaccess')}
              >
                Engaged
              </ClassicButton>
              <ClassicButton
                icon="unlocked"
                disabled={malfStatus >= 2}
                selected={!locked && malfStatus < 2}
                onClick={() => act('toggleaccess')}
              >
                Disengaged
              </ClassicButton>
            </div>
            <div className="clearBoth" />
          </>
        ) : locked ? (
          'Swipe an ID card to unlock this interface'
        ) : (
          'Swipe an ID card to lock this interface'
        )}
      </ClassicNotice>

      <div style={{ minWidth: '480px' }}>
        <h3>Power Status</h3>

        <ClassicItem label="Main Breaker:">
          {lockedOut ? (
            isOperating ? (
              <span className="good">On</span>
            ) : (
              <span className="bad">Off</span>
            )
          ) : (
            <>
              <ClassicButton
                icon="power"
                selected={!!isOperating}
                onClick={() => act('breaker')}
              >
                On
              </ClassicButton>
              <ClassicButton
                icon="close"
                selected={!isOperating}
                onClick={() => act('breaker')}
              >
                Off
              </ClassicButton>
            </>
          )}
        </ClassicItem>

        <ClassicItem label="External Power:">
          {externalPower === 2 ? (
            <span className="good">Good</span>
          ) : externalPower === 1 ? (
            <span className="average">Low</span>
          ) : (
            <span className="bad">None</span>
          )}
        </ClassicItem>

        {powerCellStatus === null ? (
          <div className="item">
            <div className="itemLabel">Power Cell:</div>
            <div className="itemContent bad">Power cell removed.</div>
          </div>
        ) : (
          <div className="item">
            <div className="itemLabel">Power Cell:</div>
            <ClassicDisplayBar
              value={powerCellStatus}
              min={0}
              max={100}
              color={cellColor(powerCellStatus)}
              text={`${powerCellCharge}/${powerCellMaxCharge}`}
            />
            <div className="itemContent" style={{ width: '60px' }}>
              {Math.round(powerCellStatus * 10) / 10}%
            </div>
          </div>
        )}

        {powerCellStatus !== null && (
          <ClassicItem label="Charge Mode:">
            {lockedOut ? (
              chargeMode ? (
                <span className="good">Auto</span>
              ) : (
                <span className="bad">Off</span>
              )
            ) : (
              <>
                <ClassicButton
                  icon="refresh"
                  selected={!!chargeMode}
                  onClick={() => act('cmode')}
                >
                  Auto
                </ClassicButton>
                <ClassicButton
                  icon="close"
                  selected={!chargeMode}
                  onClick={() => act('cmode')}
                >
                  Off
                </ClassicButton>
              </>
            )}
            &nbsp;
            {chargingStatus > 1 ? (
              <>
                [<span className="good">Fully Charged</span>]
              </>
            ) : chargingStatus === 1 ? (
              <>
                [<span className="average">Charging</span>]
              </>
            ) : (
              <>
                [<span className="bad">Not Charging</span>]
              </>
            )}
          </ClassicItem>
        )}

        <h3>Power Channels</h3>

        {powerChannels.map((channel) => (
          <div className="item" key={channel.id}>
            <div className="itemLabel">{channel.title}:</div>
            <div
              className="itemContent"
              style={{ width: '70px', textAlign: 'right' }}
            >
              {channel.powerLoad} W
            </div>
            <div className="itemContent" style={{ width: '105px' }}>
              &nbsp;&nbsp;
              {channel.status <= 1 ? (
                <span className="bad">Off</span>
              ) : (
                <span className="good">On</span>
              )}
              {!!locked && (
                <>
                  &nbsp;&nbsp;
                  {channel.status === 1 || channel.status === 3
                    ? 'Auto'
                    : 'Manual'}
                </>
              )}
            </div>
            {(!locked || silicon) && (
              <div className="itemContentFull">
                <ClassicButton
                  icon="refresh"
                  selected={channel.status === 1 || channel.status === 3}
                  onClick={() =>
                    act('set_channel', { channel: channel.id, value: 3 })
                  }
                >
                  Auto
                </ClassicButton>
                <ClassicButton
                  icon="power"
                  selected={channel.status === 2}
                  onClick={() =>
                    act('set_channel', { channel: channel.id, value: 2 })
                  }
                >
                  On
                </ClassicButton>
                <ClassicButton
                  icon="close"
                  selected={channel.status === 0}
                  onClick={() =>
                    act('set_channel', { channel: channel.id, value: 1 })
                  }
                >
                  Off
                </ClassicButton>
              </div>
            )}
          </div>
        ))}

        <div className="item" style={{ fontWeight: 'bold' }}>
          <div className="itemLabel">Total Load:</div>
          <div
            className="itemContent"
            style={{ width: '70px', textAlign: 'right' }}
          >
            {totalLoad} W
          </div>
        </div>

        <div className="item">&nbsp;</div>

        <ClassicItem label="Cover Lock:">
          {lockedOut ? (
            coverLocked ? (
              <span className="good">Engaged</span>
            ) : (
              <span className="bad">Disengaged</span>
            )
          ) : (
            <>
              <ClassicButton
                icon="locked"
                selected={!!coverLocked}
                onClick={() => act('lock')}
              >
                Engaged
              </ClassicButton>
              <ClassicButton
                icon="unlocked"
                selected={!coverLocked}
                onClick={() => act('lock')}
              >
                Disengaged
              </ClassicButton>
            </>
          )}
        </ClassicItem>

        {silicon && (
          <>
            <h3>System Overrides</h3>

            <div className="item">
              {malfStatus > 1 && (
                <>
                  <ClassicNotice>APC Hacked</ClassicNotice>
                  <ClassicButton icon="script" onClick={() => act('occupyapc')}>
                    Shunt Core Processes
                  </ClassicButton>
                </>
              )}
              <ClassicButton icon="lightbulb" onClick={() => act('overload')}>
                Overload Lighting Circuit
              </ClassicButton>
            </div>
          </>
        )}
      </div>
    </ClassicWindow>
  );
};
