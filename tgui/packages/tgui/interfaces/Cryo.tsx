import { decodeHtmlEntities } from 'tgui-core/string';

import { useBackend } from '../backend';
import { ClassicButton, ClassicDisplayBar, ClassicWindow } from '../layouts';

type Occupant = {
  bodyTemperature: number;
  bruteLoss: number;
  fireLoss: number;
  health: number;
  maxHealth: number;
  minHealth: number;
  name: string;
  oxyLoss: number;
  stat: number;
  toxLoss: number;
};

type Data = {
  beakerLabel?: string | null;
  beakerVolume: number;
  cellTemperature: number;
  cellTemperatureStatus: string;
  ejecting: number;
  hasContents: number;
  hasOccupant: number;
  isBeakerLoaded: number;
  isOperating: number;
  occupant: Occupant;
  occupantTemperatureStatus: string;
};

const round = (value: number) => Math.round(value);

export const Cryo = () => {
  const { act, data } = useBackend<Data>();
  const {
    beakerLabel,
    beakerVolume,
    cellTemperature,
    cellTemperatureStatus,
    ejecting,
    hasContents,
    hasOccupant,
    isBeakerLoaded,
    isOperating,
    occupant,
    occupantTemperatureStatus,
  } = data;

  return (
    <ClassicWindow width={520} height={410} scrollable>
      <h3>Cryo Cell Status</h3>

      <div className="statusDisplay">
        {!hasOccupant ? (
          <div className="line">Cell Unoccupied</div>
        ) : (
          <>
            <div className="line">
              {occupant.name}&nbsp;=&gt;&nbsp;
              {occupant.stat === 0 ? (
                <span className="good">Conscious</span>
              ) : occupant.stat === 1 ? (
                <span className="average">Unconscious</span>
              ) : (
                <span className="bad">DEAD</span>
              )}
            </div>

            {occupant.stat < 2 && (
              <>
                <div className="line">
                  <div className="statusLabel">Health:</div>
                  {occupant.health >= 0 ? (
                    <ClassicDisplayBar
                      value={occupant.health}
                      min={0}
                      max={occupant.maxHealth}
                      color="good"
                    />
                  ) : (
                    <ClassicDisplayBar
                      value={occupant.health}
                      min={0}
                      max={occupant.minHealth}
                      color="average alignRight"
                    />
                  )}
                  <div className="statusValue">{round(occupant.health)}</div>
                </div>

                <div className="line">
                  <div className="statusLabel">=&gt; Brute Damage:</div>
                  <ClassicDisplayBar
                    value={occupant.bruteLoss}
                    min={0}
                    max={occupant.maxHealth}
                    color="bad"
                  />
                  <div className="statusValue">{round(occupant.bruteLoss)}</div>
                </div>

                <div className="line">
                  <div className="statusLabel">=&gt; Resp. Damage:</div>
                  <ClassicDisplayBar
                    value={occupant.oxyLoss}
                    min={0}
                    max={occupant.maxHealth}
                    color="bad"
                  />
                  <div className="statusValue">{round(occupant.oxyLoss)}</div>
                </div>

                <div className="line">
                  <div className="statusLabel">=&gt; Toxin Damage:</div>
                  <ClassicDisplayBar
                    value={occupant.toxLoss}
                    min={0}
                    max={occupant.maxHealth}
                    color="bad"
                  />
                  <div className="statusValue">{round(occupant.toxLoss)}</div>
                </div>

                <div className="line">
                  <div className="statusLabel">=&gt; Burn Severity:</div>
                  <ClassicDisplayBar
                    value={occupant.fireLoss}
                    min={0}
                    max={occupant.maxHealth}
                    color="bad"
                  />
                  <div className="statusValue">{round(occupant.fireLoss)}</div>
                </div>
              </>
            )}
          </>
        )}
        <div className="line">
          <div className="statusLabel">Cell Temperature:</div>
          <div className="statusValue">
            <span className={cellTemperatureStatus}>
              {round(cellTemperature - 273.15)} C ({round(cellTemperature)} K)
            </span>
          </div>
        </div>
        {!!hasOccupant && (
          <div className="line">
            <div className="statusLabel" style={{ width: '200px' }}>
              Occupant Body Temperature:
            </div>
            <div className="statusValue">
              <span className={occupantTemperatureStatus}>
                {round(occupant.bodyTemperature - 273.15)} C (
                {round(occupant.bodyTemperature)} K)
              </span>
            </div>
          </div>
        )}
      </div>

      <h3>Cryo Cell Operation</h3>
      <div className="item">
        <div className="itemLabel">Cryo Cell Status:</div>
        <div className="itemContent" style={{ width: '40%' }}>
          <ClassicButton
            icon="power"
            selected={!!isOperating}
            onClick={() => act('switchOn', { switchOn: 1 })}
          >
            On
          </ClassicButton>
          <ClassicButton
            icon="close"
            selected={!isOperating}
            onClick={() => act('switchOff', { switchOff: 1 })}
          >
            Off
          </ClassicButton>
        </div>
        <div className="itemContent" style={{ width: '26%' }}>
          <ClassicButton
            icon="arrowreturnthick-1-s"
            disabled={!hasContents}
            onClick={() => act('ejectOccupant', { ejectOccupant: 1 })}
          >
            Eject Occupant
          </ClassicButton>
        </div>
      </div>
      <div className="item">&nbsp;</div>
      <div className="item">
        <div className="itemLabel">Beaker:</div>
        <div className="itemContent" style={{ width: '40%' }}>
          {isBeakerLoaded ? (
            <>
              {beakerLabel ? (
                decodeHtmlEntities(beakerLabel)
              ) : (
                <span className="average">No label</span>
              )}
              <br />
              {beakerVolume ? (
                <span className="highlight">
                  {beakerVolume} units remaining
                </span>
              ) : (
                <span className="bad">Beaker is empty</span>
              )}
              <br />
            </>
          ) : (
            <span className="bad">
              <i>No beaker loaded</i>
            </span>
          )}
        </div>
        <div className="itemContent" style={{ width: '26%' }}>
          <ClassicButton
            icon="eject"
            disabled={!isBeakerLoaded}
            onClick={() => act('ejectBeaker', { ejectBeaker: 1 })}
          >
            Eject Beaker
          </ClassicButton>
        </div>
      </div>
      {!!ejecting && (
        <div className="mask">
          <div className="maskContent" style={{ margin: '160px 0' }}>
            <h1>Regulating Body Temperature</h1>
            <h3>Please standby while a safe temperature is reached.</h3>
          </div>
        </div>
      )}
    </ClassicWindow>
  );
};
