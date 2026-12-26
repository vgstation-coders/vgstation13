import { useBackend } from '../backend';
import { ClassicButton, ClassicDisplayBar, ClassicWindow } from '../layouts';

type Container = {
  amount: number;
  exists: string | null;
  notexists: string | null;
};

type Data = {
  resources: {
    cardboard: number;
    cardboard_max: number;
    glass: number;
    glass_max: number;
  };
  settings: {
    advanced: number;
    borg: number;
    brightness: number;
    color: string;
    frequency: number;
    shape: string;
    type: string;
  };
  supply: Container;
  waste: Container;
};

export const LightReplacer = () => {
  const { act, data } = useBackend<Data>();
  const { resources, settings, supply, waste } = data;

  return (
    <ClassicWindow width={430} height={280} scrollable>
      <div className="statusDisplay">
        <div className="line">
          <div className="statusLabel">
            Glass ({resources.glass}/{resources.glass_max})
          </div>
          <ClassicDisplayBar
            value={resources.glass}
            max={resources.glass_max}
          />
        </div>
        {!settings.borg && (
          <div className="line">
            <div className="statusLabel">
              Cardboard ({resources.cardboard}/{resources.cardboard_max})
            </div>
            <ClassicDisplayBar
              value={resources.cardboard}
              max={resources.cardboard_max}
            />
          </div>
        )}
      </div>

      <div className="line">
        <div className="itemLabel">Options</div>
      </div>
      <div className="line">
        <ClassicButton
          icon="lightbulb"
          onClick={() => act('settings', { settings: 'shape' })}
        >
          Shape: {settings.shape}
        </ClassicButton>
        <ClassicButton
          icon="sync"
          onClick={() => act('settings', { settings: 'type' })}
        >
          Type: {settings.type}
        </ClassicButton>
      </div>
      <div className="line">
        <ClassicButton
          icon="hammer"
          onClick={() => act('build', { build: 'single' })}
        >
          Build light
        </ClassicButton>
        <ClassicButton
          icon="lightbulb"
          onClick={() => act('recycle', { recycle: 'supply' })}
        >
          Recycle supply
        </ClassicButton>
        <ClassicButton
          icon="lightbulb"
          onClick={() => act('recycle', { recycle: 'waste' })}
        >
          Recycle waste
        </ClassicButton>
        {!!settings.borg && (
          <>
            <ClassicButton
              icon="lightbulb"
              onClick={() => act('recharge', { recharge: 'recharge' })}
            >
              Recharge glass
            </ClassicButton>
            <ClassicButton
              icon="lightbulb"
              onClick={() => act('dump', { dump: 'dump' })}
            >
              Dump supply
            </ClassicButton>
          </>
        )}
      </div>

      {settings.type === 'Smart' && (
        <>
          <div className="line">
            <div className="itemLabel">Advanced Options</div>
          </div>
          <div className="line">
            <ClassicButton
              icon="palette"
              onClick={() => act('settings', { settings: 'color' })}
            >
              Color:{' '}
              <span style={{ fontWeight: 'bolder', color: settings.color }}>
                {settings.color}
              </span>
            </ClassicButton>
            <ClassicButton
              icon="sun"
              onClick={() => act('settings', { settings: 'brightness' })}
            >
              Brightness: {settings.brightness}
            </ClassicButton>
            <ClassicButton
              icon="square-wave"
              onClick={() => act('settings', { settings: 'frequency' })}
            >
              Frequency: {settings.frequency}
            </ClassicButton>
          </div>
        </>
      )}

      <div className="line">
        <div className="statusDisplay">
          <div className="line">
            <div className="statusLabel">Supply ({supply.amount}/21)</div>
            {!settings.borg && (
              <>
                <ClassicButton
                  icon="box-open"
                  disabled={!!supply.notexists}
                  onClick={() => act('fold', { fold: 'supply' })}
                >
                  Fold
                </ClassicButton>
                <ClassicButton
                  icon="eject"
                  disabled={!!supply.exists}
                  onClick={() => act('eject', { eject: 'supply' })}
                >
                  Eject
                </ClassicButton>
              </>
            )}
          </div>
          <div className="line">
            <div className="statusLabel">Waste ({waste.amount}/21)</div>
            {!settings.borg && (
              <>
                <ClassicButton
                  icon="box-open"
                  disabled={!!waste.notexists}
                  onClick={() => act('fold', { fold: 'waste' })}
                >
                  Fold
                </ClassicButton>
                <ClassicButton
                  icon="eject"
                  disabled={!!waste.exists}
                  onClick={() => act('eject', { eject: 'waste' })}
                >
                  Eject
                </ClassicButton>
              </>
            )}
          </div>
        </div>
      </div>
    </ClassicWindow>
  );
};
