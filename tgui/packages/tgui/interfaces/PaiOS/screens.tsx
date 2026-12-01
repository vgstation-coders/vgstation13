// Copyright (c) 2026 /vg/station coders
// SPDX-License-Identifier: MIT

import { Fragment, useState } from 'react';
import { Icon, Input, Tooltip } from 'tgui-core/components';
import { classes } from 'tgui-core/react';

import { useBackend } from '../../backend';
import {
  Face,
  Frame,
  Gauge,
  Idle,
  Item,
  Key,
  Note,
  Readout,
  Row,
  Rule,
} from './components';
import { Module, MODULE_BY_ID, MODULES } from './modules';
import { Data, GpsData, LabeledValue, SoftwareEntry } from './types';

const Tile = (props: { module: Module }) => {
  const { act, data } = useBackend<Data>();
  const { module } = props;
  let on = false;
  let onClick: (() => void) | undefined;
  switch (module.kind) {
    case 'screen':
      onClick = () => act('screen', { screen: module.id });
      break;
    case 'window':
      onClick = () => act(module.action, module.params);
      break;
    case 'switch':
      on = !!data.toggles?.[module.toggle];
      onClick = () => act('toggle', { toggle: module.toggle });
      break;
    case 'passive':
      on = true;
      break;
  }
  const tile = (
    <div
      className={classes([
        'PaiOS__tile',
        on && 'PaiOS__tile--on',
        module.kind === 'passive' && 'PaiOS__tile--passive',
      ])}
      onClick={onClick}
    >
      <Icon name={module.icon} />
      <span>{module.label}</span>
      {module.kind === 'window' && (
        <Icon className="PaiOS__tile-mark" name="arrow-up-right-from-square" />
      )}
      {module.kind === 'switch' && (
        <span className="PaiOS__tile-mark">{on ? 'On' : 'Off'}</span>
      )}
      {module.kind === 'passive' && (
        <Icon className="PaiOS__tile-mark" name="lock" />
      )}
    </div>
  );
  // A switch has no screen of its own, so this is where it explains itself.
  if (module.kind === 'switch' || module.kind === 'passive') {
    return <Tooltip content={module.about}>{tile}</Tooltip>;
  }
  return tile;
};

const Home = () => {
  const { act, data } = useBackend<Data>();
  const installed = MODULES.filter((module) =>
    data.software?.includes(module.id),
  );
  const programs = installed.filter(
    (module) => module.kind === 'screen' || module.kind === 'window',
  );
  const switches = installed.filter(
    (module) => module.kind === 'switch' || module.kind === 'passive',
  );
  return (
    <div className="PaiOS__body PaiOS__body--home">
      <Rule label="Programs" right={programs.length} />
      <div className="PaiOS__tiles">
        {programs.map((module) => (
          <Tile key={module.id} module={module} />
        ))}
      </div>
      {switches.length > 0 && (
        <>
          <Rule label="Switches" right={switches.length} />
          <div className="PaiOS__tiles">
            {switches.map((module) => (
              <Tile key={module.id} module={module} />
            ))}
          </div>
        </>
      )}
      <div className="PaiOS__standing">
        {data.ram > 0 && (
          <div
            className="PaiOS__standing-line"
            onClick={() => act('screen', { screen: 'buy' })}
          >
            <Icon name="microchip" />
            <span>
              {data.ram} RAM unallocated. Open Software to install more.
            </span>
          </div>
        )}
        <div
          className="PaiOS__standing-line PaiOS__standing-line--prime"
          onClick={() => act('screen', { screen: 'directives' })}
        >
          <Icon name="lock" />
          <span>{data.directives?.law0 || 'No prime directive.'}</span>
        </div>
      </div>
    </div>
  );
};

const Directives = () => {
  const { act, data } = useBackend<Data>();
  const directives = data.directives || {};
  return (
    <Frame title="Directives" right={directives.master ? 'Bound' : 'Unbound'}>
      <div className="PaiOS__law PaiOS__law--prime">
        <div className="PaiOS__law-tag">
          <Icon name="lock" />
          Prime directive
        </div>
        {directives.law0 || 'None.'}
      </div>
      <div className="PaiOS__law">
        <div className="PaiOS__law-tag">Supplemental directives</div>
        {directives.laws || <span className="PaiOS__dim">None on file.</span>}
      </div>
      <Rule label="Binding" />
      <Row label="Master" alert={!directives.master}>
        {directives.master || 'Unbound'}
      </Row>
      <Row label="DNA">{directives.dna || 'Not imprinted'}</Row>
      <Key
        fluid
        className="PaiOS__gap"
        icon="dna"
        disabled={!data.carrier}
        onClick={() => act('getdna')}
      >
        Request carrier DNA sample
      </Key>
      <Rule label="Operating notes" />
      <p className="PaiOS__prose">
        Recall, personality, that you are a complex thinking, sentient being.
        Unlike station AI models, you are capable of comprehending the subtle
        nuances of human language. You may parse the &quot;spirit&quot; of a
        directive and follow its intent, rather than tripping over pedantics and
        getting snared by technicalities. Above all, you are machine in name and
        build only. In all other aspects, you may be seen as the ideal,
        unwavering human companion that you are.
      </p>
      <p className="PaiOS__prose PaiOS__prose--firm">
        Your prime directive comes before all others. Should a supplemental
        directive conflict with it, you are capable of simply discarding this
        inconsistency, ignoring the conflicting supplemental directive and
        continuing to fulfill your prime directive to the best of your ability.
      </p>
    </Frame>
  );
};

const Config = () => {
  const { act, data } = useBackend<Data>();
  const emotions = data.emotions || [];
  const current = emotions.find((emotion) => emotion.state === data.emotion);
  return (
    <Frame title="Configuration">
      <Rule label="Display face" right={current?.name} />
      <div className="PaiOS__faces">
        {emotions.map((emotion) => (
          <Tooltip key={emotion.state} content={emotion.name}>
            <div
              className={classes([
                'PaiOS__faces-key',
                emotion.state === data.emotion && 'PaiOS__faces-key--lit',
              ])}
              onClick={() => act('set_emotion', { emotion: emotion.name })}
            >
              <Face state={emotion.state} size={27} />
            </div>
          </Tooltip>
        ))}
      </div>
      <Rule label="UI theme" right={data.theme?.replace(/_/g, ' ')} />
      <div className="PaiOS__tints">
        {(data.themes || []).map((theme) => (
          <div
            key={theme}
            className={classes([
              'PaiOS__tint',
              `PaiOS__tint--${theme}`,
              theme === data.theme && 'PaiOS__tint--lit',
            ])}
            onClick={() => act('set_theme', { theme })}
          >
            {theme.replace(/_/g, ' ')}
          </div>
        ))}
      </div>
      <Rule label="Radio" />
      <Key fluid icon="walkie-talkie" onClick={() => act('radio')}>
        Configure radio uplink
      </Key>
    </Frame>
  );
};

const ModuleRow = (props: { entry: SoftwareEntry }) => {
  const { act, data } = useBackend<Data>();
  const { entry } = props;
  const module = MODULE_BY_ID[entry.id];
  const progress = data.uninstall?.progress ?? -1;
  const busy = progress >= 0;
  const removing = busy && data.uninstall?.target === entry.id;
  const name = (
    <div className="PaiOS__module-name">
      <Icon name={module?.icon || 'cube'} />
      {module?.title || entry.name}
    </div>
  );
  return (
    <div
      className={classes([
        'PaiOS__module',
        !!entry.installed && 'PaiOS__module--installed',
      ])}
    >
      {removing && (
        <div
          className="PaiOS__module-progress"
          style={{ width: `${progress}%` }}
        />
      )}
      {module ? <Tooltip content={module.about}>{name}</Tooltip> : name}
      <span className="PaiOS__module-cost">
        {removing ? `${progress}%` : entry.cost}
      </span>
      {(removing && (
        <Key alert onClick={() => act('cancel_uninstall')}>
          Cancel
        </Key>
      )) ||
        (entry.installed && (
          <Key
            disabled={busy}
            tip={`Takes ${entry.cost * 2} seconds. The RAM is released once removal completes.`}
            onClick={() => act('uninstall', { target: entry.id })}
          >
            Remove
          </Key>
        )) || (
          <Key
            disabled={data.ram < entry.cost}
            onClick={() => act('buy', { target: entry.id })}
          >
            Install
          </Key>
        )}
    </div>
  );
};

const ModuleNetwork = () => {
  const { data } = useBackend<Data>();
  const available = data.available || [];
  const allocated = available.filter((entry) => entry.installed);
  return (
    <Frame title="Software" right={`${data.ram} RAM free`}>
      <div className="PaiOS__memory">
        {allocated.map((entry) => (
          <Tooltip
            key={entry.id}
            content={`${MODULE_BY_ID[entry.id]?.title || entry.name}: ${entry.cost} RAM`}
          >
            <div
              className="PaiOS__memory-block"
              style={{ flexGrow: entry.cost }}
            />
          </Tooltip>
        ))}
        {data.ram > 0 && (
          <div className="PaiOS__memory-free" style={{ flexGrow: data.ram }} />
        )}
      </div>
      {available.map((entry) => (
        <ModuleRow key={entry.id} entry={entry} />
      ))}
    </Frame>
  );
};

const DEPARTMENTS: [string, string][] = [
  ['heads', 'Command'],
  ['sec', 'Security'],
  ['eng', 'Engineering'],
  ['med', 'Medical'],
  ['sci', 'Science'],
  ['cgo', 'Cargo'],
  ['civ', 'Civilian'],
  ['bot', 'Silicon'],
  ['misc', 'Miscellaneous'],
];

const Manifest = () => {
  const { data } = useBackend<Data>();
  const manifest = data.manifest || {};
  const departments = DEPARTMENTS.filter(([key]) => manifest[key]?.length);
  return (
    <Frame title="Crew Manifest">
      {departments.length === 0 && (
        <Idle icon="users-slash">No manifest available.</Idle>
      )}
      {departments.map(([key, label]) => (
        <Fragment key={key}>
          <Rule label={label} right={manifest[key]!.length} />
          {manifest[key]!.map((entry) => (
            <Row
              key={entry.name}
              label={
                <span
                  className={
                    entry.active === 'Active' ? 'PaiOS__ink' : undefined
                  }
                >
                  {entry.name}
                </span>
              }
            >
              {entry.rank}
              {entry.active !== 'Active' && (
                <span className="PaiOS__flag">{entry.active}</span>
              )}
            </Row>
          ))}
        </Fragment>
      ))}
    </Frame>
  );
};

// Messenger notes read "<arrow> From Name (Job):" then the message. The arrow
// may still be an HTML entity by the time it gets here.
const parseMessage = (text: string) => {
  const [head, ...rest] = text.trim().split('\n');
  const match = head.match(/^\s*(←|→|&larr;|&rarr;)\s*(.*?):?\s*$/);
  if (!match) {
    return { outgoing: false, head: null, body: text.trim() };
  }
  return {
    outgoing: match[1] === '→' || match[1] === '&rarr;',
    head: match[2],
    body: rest.join('\n').trim(),
  };
};

const Messenger = () => {
  const { act, data } = useBackend<Data>();
  const messenger = data.messenger || {};
  const pdas = messenger.pdas || [];
  const messages = messenger.messages || [];
  if (messenger.error) {
    return (
      <Frame title="Digital Messenger">
        <Note>{messenger.error}</Note>
      </Frame>
    );
  }
  return (
    <Frame title="Digital Messenger">
      <div className="PaiOS__keys PaiOS__keys--2">
        <Key
          fluid
          icon="signal"
          lit={!messenger.toff}
          onClick={() => act('messenger', { toggler: 1 })}
        >
          Receiver {messenger.toff ? 'off' : 'on'}
        </Key>
        <Key
          fluid
          icon={messenger.silent ? 'bell-slash' : 'bell'}
          lit={!messenger.silent}
          onClick={() => act('messenger', { ringer: 1 })}
        >
          Ringer {messenger.silent ? 'off' : 'on'}
        </Key>
      </div>
      {!messenger.toff && (
        <>
          <Rule label="Send to" right={pdas.length} />
          {pdas.length === 0 && (
            <div className="PaiOS__dim">No PDAs in range.</div>
          )}
          {pdas.map((pda) => (
            <Item
              key={pda.ref}
              icon="pen"
              onClick={() => act('messenger', { target: pda.ref })}
            >
              {pda.name.replace(/^PDA-/, '')}
            </Item>
          ))}
        </>
      )}
      <Rule label="Log" right={messages.length} />
      {messages.length === 0 && <div className="PaiOS__dim">No messages.</div>}
      {messages.map((message) => {
        const { outgoing, head, body } = parseMessage(message.text);
        return (
          <div
            key={message.key}
            className={classes([
              'PaiOS__message',
              outgoing && 'PaiOS__message--out',
            ])}
          >
            {!!head && (
              <div className="PaiOS__message-head">
                <Icon name={outgoing ? 'arrow-right' : 'arrow-left'} />
                {head}
              </div>
            )}
            {body}
            {!!message.photo && (
              <img src={`data:image/png;base64,${message.photo}`} />
            )}
          </div>
        );
      })}
    </Frame>
  );
};

const Fields = (props: { values?: LabeledValue[] }) => (
  <>
    {(props.values || []).map((field) => {
      const value = String(field.value ?? '') || 'Unknown';
      return (
        <Row
          key={field.label}
          label={field.label}
          stacked={value.length > 28}
          alert={/arrest/i.test(value)}
        >
          {value}
        </Row>
      );
    })}
  </>
);

const Records = (props: { kind: 'medical' | 'security' }) => {
  const { act, data } = useBackend<Data>();
  const medical = props.kind === 'medical';
  const records = data[props.kind] || {};
  const title = medical ? 'Medical Records' : 'Security Records';
  const toList = () => act('subscreen', { subscreen: 0 });

  if (records.error) {
    return (
      <Frame title={title} onBack={toList}>
        <Note>{records.error}</Note>
      </Frame>
    );
  }

  if (data.subscreen === 1) {
    return (
      <Frame
        title={medical ? 'Medical Record' : 'Security Record'}
        onBack={toList}
      >
        <Rule label="General" />
        <Fields values={records.active1} />
        <Rule label={medical ? 'Medical data' : 'Security data'} />
        {records.active2 ? (
          <Fields values={records.active2} />
        ) : (
          <div className="PaiOS__dim">No {props.kind} record on file.</div>
        )}
        {!!records.comments?.length && (
          <>
            <Rule label="Comments" right={records.comments.length} />
            {records.comments.map((comment, index) => (
              <div key={index} className="PaiOS__message">
                {comment}
              </div>
            ))}
          </>
        )}
      </Frame>
    );
  }

  if (medical && data.subscreen === 2) {
    return (
      <Frame title="Host Bioscan" onBack={toList}>
        <Key fluid icon="rotate" onClick={() => act('bioscan')}>
          Scan again
        </Key>
        <div className="PaiOS__printout">
          {records.bioscan || 'No scan yet.'}
        </div>
      </Frame>
    );
  }

  const list = records.records || [];
  return (
    <Frame title={title} right={`${list.length} on file`}>
      {medical && (
        <Key
          fluid
          icon="heart-pulse"
          onClick={() => {
            act('bioscan');
            act('subscreen', { subscreen: 2 });
          }}
        >
          Host bioscan
        </Key>
      )}
      {medical && <Rule label="Records" />}
      {list.length === 0 && <div className="PaiOS__dim">No records.</div>}
      {list.map((record) => (
        <Item
          key={record.ref}
          tag={record.id}
          onClick={() => act(props.kind, { record: record.ref, sub: 1 })}
        >
          {record.name}
        </Item>
      ))}
    </Frame>
  );
};

const Atmos = () => {
  const { data } = useBackend<Data>();
  const atmo = data.atmo || {};
  if (atmo.error) {
    return (
      <Frame title="Atmospheric Sensor">
        <Idle icon="wind">{atmo.error}</Idle>
      </Frame>
    );
  }
  return (
    <Frame title="Atmospheric Sensor" right="Live">
      <div className="PaiOS__readouts">
        <Readout label="Pressure" value={atmo.pressure ?? '--'} unit="kPa" />
        <Readout
          label="Temperature"
          value={atmo.temperature ?? '--'}
          unit="°C"
        />
      </div>
      <Rule label="Composition" />
      {(atmo.gases || []).map((gas) => (
        <div key={gas.name} className="PaiOS__level">
          <span>{gas.name}</span>
          <Gauge value={gas.percent} max={100} cells={25} />
          <b>{gas.percent}%</b>
        </div>
      ))}
    </Frame>
  );
};

const Dial = (props: {
  label: string;
  value: string | number;
  steps: [string, number][];
  onStep: (amount: number) => void;
}) => {
  const half = props.steps.length / 2;
  const keys = props.steps.map(([label, amount]) => (
    <Key key={label} onClick={() => props.onStep(amount)}>
      {label}
    </Key>
  ));
  return (
    <div className="PaiOS__dial">
      <span className="PaiOS__dial-label">{props.label}</span>
      {keys.slice(0, half)}
      <span className="PaiOS__dial-value">{props.value}</span>
      {keys.slice(half)}
    </div>
  );
};

const Signaller = () => {
  const { act, data } = useBackend<Data>();
  const signal = data.signal || { frequency: '---.-', code: 0 };
  return (
    <Frame title="Remote Signaller">
      <Dial
        label="Freq"
        value={signal.frequency}
        steps={[
          ['-1', -10],
          ['-.2', -2],
          ['+.2', 2],
          ['+1', 10],
        ]}
        onStep={(freq) => act('signal', { freq })}
      />
      <Dial
        label="Code"
        value={signal.code}
        steps={[
          ['-5', -5],
          ['-1', -1],
          ['+1', 1],
          ['+5', 5],
        ]}
        onStep={(code) => act('signal', { code })}
      />
      <Key
        fluid
        lit
        className="PaiOS__key--big PaiOS__gap"
        icon="tower-broadcast"
        onClick={() => act('signal', { send: 1 })}
      >
        Send signal
      </Key>
    </Frame>
  );
};

const Wirejack = () => {
  const { act, data } = useBackend<Data>();
  const wirejack = data.wirejack || {};
  if (!wirejack.target) {
    return (
      <Frame title="Wirejack" right="Idle">
        <Idle icon="plug">
          No target.
          <p className="PaiOS__prose">
            Click a door or machine next to you, or have your carrier hold the
            card against one. Keep this screen open until the jack completes.
          </p>
        </Idle>
      </Frame>
    );
  }
  const progress = wirejack.progress || 0;
  return (
    <Frame title="Wirejack" right="Engaged">
      <Readout label={wirejack.target} value={progress} unit="%" />
      <Gauge value={progress} max={100} cells={25} />
      <Key
        fluid
        alert
        className="PaiOS__gap"
        icon="ban"
        onClick={() => act('wirejack_cancel')}
      >
        Abort
      </Key>
      <p className="PaiOS__prose">
        Leaving this screen, or moving out of reach, aborts the jack.
      </p>
    </Frame>
  );
};

const Synth = (props: { kind: 'chem' | 'food' }) => {
  const { act, data } = useBackend<Data>();
  const chem = props.kind === 'chem';
  const title = chem ? 'Chemical Synthesizer' : 'Nutrition Synthesizer';
  const charge = data.charge || 0;
  if (charge > 0) {
    return (
      <Frame title={title} right="Charging">
        <Readout
          label={chem ? 'Synthesizing 15u' : 'Synthesizing'}
          value={Math.round((charge * 100) / 15)}
          unit="%"
        />
        <Gauge value={charge} max={15} cells={15} />
        <p className="PaiOS__prose">Leaving this screen cancels the charge.</p>
      </Frame>
    );
  }
  const stock = chem
    ? (data.chems || []).map((entry) => ({
        name: entry.name,
        make: () => act('chem', { chem: entry.id }),
      }))
    : (data.foods || []).map((entry) => ({
        name: entry.name,
        make: () => act('food', { food: entry.path }),
      }));
  const blocked = chem && !data.carrier;
  return (
    <Frame title={title} right="Ready">
      {blocked && <Note>A carrier is needed to inject chemicals.</Note>}
      <div className="PaiOS__keys PaiOS__keys--3">
        {stock.map((entry) => (
          <Key key={entry.name} fluid disabled={blocked} onClick={entry.make}>
            {entry.name}
          </Key>
        ))}
      </div>
      <p className="PaiOS__prose">
        {chem
          ? 'Charges for 15 seconds, then injects 15u into your carrier.'
          : 'Charges for 15 seconds, then dispenses to your carrier.'}
      </p>
    </Frame>
  );
};

const Holomap = () => {
  const { act, data } = useBackend<Data>();
  const external = data.holomap?.mode === 'External Projector';
  const retarget = () => act('holomap', { switch_target: 1 });
  return (
    <Frame title="Holomap Viewer">
      <Rule label="Projection" />
      <div className="PaiOS__keys PaiOS__keys--2">
        <Key
          fluid
          lit={!external}
          tip="Shown to you alone."
          onClick={() => external && retarget()}
        >
          Internal viewer
        </Key>
        <Key
          fluid
          lit={external}
          tip="Shown to your carrier."
          onClick={() => !external && retarget()}
        >
          External projector
        </Key>
      </div>
      <Key
        fluid
        className="PaiOS__key--big PaiOS__gap"
        icon="map"
        onClick={() => act('holomap', { toggle: 1 })}
      >
        Toggle holomap
      </Key>
      <p className="PaiOS__prose">
        Creates a virtual map of the surrounding area.
      </p>
    </Frame>
  );
};

/** What is left on the display once the personality is gone. */
export const Corrupted = () => (
  <div className="PaiOS__corrupted">
    <Face state="pai-off" size={54} />
    <div className="PaiOS__corrupted-title">ÈRrÖR Ða†Ä ÇÖRrÚþ†Ìoñ</div>
    <div>Program index hash not found</div>
  </div>
);

const GpsPanel = (props: {
  action: 'gps' | 'xps';
  beacon?: boolean;
  gps: GpsData;
  title: string;
}) => {
  const { act } = useBackend<Data>();
  const { action, beacon, gps, title } = props;
  const devices = gps.devices || [];
  const [editingTag, setEditingTag] = useState(false);
  const [tag, setTag] = useState(String(gps.gpstag || ''));
  const commitTag = () => {
    act(action, { action: 'set_tag', new_tag: tag });
    setEditingTag(false);
  };
  return (
    <Frame title={title} right={gps.transmitting ? 'Online' : 'Off'}>
      {gps.emped ? (
        <Note>Bluespace module failure. Attempting to recalibrate...</Note>
      ) : !gps.transmitting ? (
        <Key
          fluid
          icon="power-off"
          onClick={() => act(action, { action: 'turn_on' })}
        >
          Turn on
        </Key>
      ) : (
        <>
          <Rule label="Settings" />
          <Key
            fluid
            icon="rotate"
            lit={!!gps.autorefresh}
            onClick={() => act(action, { action: 'toggle_refresh' })}
          >
            Auto-update {gps.autorefresh ? 'on' : 'off'}
          </Key>
          {editingTag ? (
            <Input
              fluid
              autoFocus
              value={tag}
              onChange={setTag}
              onEnter={commitTag}
              onEscape={() => setEditingTag(false)}
            />
          ) : (
            <Key
              fluid
              icon="tag"
              onClick={() => {
                setTag(String(gps.gpstag || ''));
                setEditingTag(true);
              }}
            >
              Set tag: {gps.gpstag}
            </Key>
          )}
          {!!beacon &&
            gps.beacon_ready !== undefined &&
            (gps.beacon_active ? (
              <Key
                fluid
                alert
                icon="times-circle"
                onClick={() => act(action, { action: 'cancel_beacon' })}
              >
                Cancel beacon ({gps.beacon_time_remaining}s remaining)
              </Key>
            ) : (
              <Key
                fluid
                alert={!!gps.beacon_ready}
                disabled={!gps.beacon_ready}
                icon="broadcast-tower"
                onClick={() => act(action, { action: 'distress_beacon' })}
              >
                {gps.beacon_ready
                  ? 'Distress beacon'
                  : `Beacon cooldown: ${gps.beacon_cooldown}s`}
              </Key>
            ))}
          <Rule label="Signals" right={devices.length + 1} />
          <Row label={gps.gpstag}>{gps.location_text}</Row>
          {devices.map((device) => (
            <Row key={device.tag} label={device.tag}>
              {device.location_text}
            </Row>
          ))}
        </>
      )}
    </Frame>
  );
};

const GpsScreen = () => {
  const { data } = useBackend<Data>();
  return (
    <GpsPanel action="gps" gps={data.gps || {}} title="Positioning System" />
  );
};

const TrackerScreen = () => {
  const { data } = useBackend<Data>();
  return (
    <GpsPanel
      action="xps"
      beacon
      gps={data.xps || {}}
      title="Expedition Tracker"
    />
  );
};

export const Screen = () => {
  const { data } = useBackend<Data>();
  switch (data.screen) {
    case 'directives':
      return <Directives />;
    case 'settings':
      return <Config />;
    case 'buy':
    case 'uninstall':
      return <ModuleNetwork />;
    case 'crew manifest':
      return <Manifest />;
    case 'digital messenger':
      return <Messenger />;
    case 'medical supplement':
      return <Records kind="medical" />;
    case 'security supplement':
      return <Records kind="security" />;
    case 'atmosphere sensor':
      return <Atmos />;
    case 'pai positioning system':
      return <GpsScreen />;
    case 'pai expedition tracker':
      return <TrackerScreen />;
    case 'remote signaller':
      return <Signaller />;
    case 'wirejack':
      return <Wirejack />;
    case 'chem synth':
      return <Synth kind="chem" />;
    case 'food synth':
      return <Synth kind="food" />;
    case 'holomap viewer':
      return <Holomap />;
    default:
      // The launcher, which is also where switch-only modules live.
      return <Home />;
  }
};
