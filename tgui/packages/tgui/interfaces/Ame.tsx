import { useBackend } from '../backend';
import {
  ClassicButton,
  ClassicDisplayBar,
  ClassicNotice,
  ClassicWindow,
} from '../layouts';

type FuelJar = {
  fuel: number;
  fuel_max: number;
  injecting: number;
};

type Data = {
  active: number;
  efficiency: number;
  fueljar: FuelJar | null;
  linked_cores: number;
  linked_shields: number;
  siliconUser: number;
  stability: number;
  stored_power: number;
};

export const Ame = () => {
  const { act, data } = useBackend<Data>();
  const {
    active,
    efficiency,
    fueljar,
    linked_cores,
    linked_shields,
    siliconUser,
    stability,
    stored_power,
  } = data;

  return (
    <ClassicWindow width={500} height={siliconUser ? 465 : 390}>
      <div className="line">
        <div className="statusLabel">Status:</div>
        {active ? (
          <div className="statusValue average">Injecting</div>
        ) : (
          <div className="statusValue good">Standby</div>
        )}
        &nbsp;
        <ClassicButton icon="gear" onClick={() => act('togglestatus')}>
          Toggle Status
        </ClassicButton>
      </div>

      {!fueljar ? (
        <ClassicNotice>No fuel jar detected.</ClassicNotice>
      ) : (
        <>
          <br />
          <div className="statusDisplay">
            <div className="line">
              <div className="statusLabel">Fuel:</div>
              <div className="statusValue">
                {fueljar.fuel}/{fueljar.fuel_max}
              </div>
              <ClassicButton
                icon="eject"
                className="floatRight"
                onClick={() => act('ejectjar')}
              >
                Eject
              </ClassicButton>
            </div>
            <div className="line">
              <div className="statusLabel">Injecting:</div>
              <div className="statusValue">
                <ClassicButton
                  icon="carat-2-n-s"
                  onClick={() => act('set_strength')}
                >
                  {fueljar.injecting} units
                </ClassicButton>
              </div>
            </div>
          </div>
        </>
      )}

      <div className="statusDisplay">
        <div className="line">
          <div className="statusLabel">Stability:</div>
          <div className="statusValue">
            <ClassicDisplayBar
              value={stability}
              min={0}
              max={100}
              color="good"
            />
            {stability}%
          </div>
        </div>
        <div className="line">
          <div className="statusLabel">Shielding Count:</div>
          <div className="statusValue">{linked_shields}</div>
        </div>
        <div className="line">
          <div className="statusLabel">Cores:</div>
          <div className="statusValue">{linked_cores}</div>
          <ClassicButton
            className="floatRight"
            disabled={!!active}
            onClick={() => act('refreshicons')}
          >
            Refresh Parts
          </ClassicButton>
        </div>
        <div className="line">
          <div className="statusLabel">Current Efficiency:</div>
          <div className="statusValue">{efficiency}</div>
        </div>
        <div className="line">
          <div className="statusLabel">Average Efficiency:</div>
          <div className="statusValue">{stability}</div>
        </div>
        <div className="line">
          <div className="statusLabel">Last Produced:</div>
          <div className="statusValue">{stored_power}</div>
        </div>
      </div>
    </ClassicWindow>
  );
};
