// Copyright (c) 2026 /vg/station coders
// SPDX-License-Identifier: MIT

import { Icon, Tooltip } from 'tgui-core/components';
import { classes } from 'tgui-core/react';

import { backendSuspendStart, globalStore, useBackend } from '../../backend';
import { dragStartHandler } from '../../drag';
import { Window } from '../../layouts';
import { Face, Gauge, Note } from './components';
import { Corrupted, Screen } from './screens';
import { Data } from './types';

/**
 * The top of the card: its label strip and the close button. It replaces the
 * stock title bar, so it is also what the window drags by.
 */
const Casing = () => {
  const { config } = useBackend<Data>();
  const fancy = !!config.window?.fancy;
  return (
    <div
      className="PaiOS__casing"
      onMouseDown={(event) => fancy && dragStartHandler(event)}
    >
      <span className="PaiOS__casing-label">pAI</span>
      <span className="PaiOS__casing-model">Personal AI device</span>
      {fancy && (
        <div
          className="PaiOS__casing-close"
          onMouseDown={(event) => event.stopPropagation()}
          onClick={() => globalStore.dispatch(backendSuspendStart())}
        >
          <Icon name="xmark" />
        </div>
      )}
    </div>
  );
};

const clock = (seconds: number) =>
  `${Math.floor(seconds / 60)}:${String(seconds % 60).padStart(2, '0')}`;

const StatusBar = () => {
  const { act, data } = useBackend<Data>();
  const silenced = data.silenced || 0;
  return (
    <div className="PaiOS__status">
      <Tooltip content="Change display face" position="bottom-start">
        <div
          className="PaiOS__status-face"
          onClick={() => act('screen', { screen: 'settings' })}
        >
          <Face state={data.emotion} size={36} />
        </div>
      </Tooltip>
      <div className="PaiOS__status-lines">
        <div className="PaiOS__status-line">
          <span className="PaiOS__status-name">{data.name}</span>
          <span>{data.time}</span>
        </div>
        <div className="PaiOS__status-line">
          {silenced > 0 ? (
            <span className="PaiOS__status-alarm">
              <Icon name="volume-xmark" />
              Comms reboot {clock(silenced)}
            </span>
          ) : (
            <span className="PaiOS__status-link">
              <Icon name={data.carrier ? 'link' : 'link-slash'} />
              {data.carrier || 'No carrier'}
            </span>
          )}
          <Tooltip
            content={`${data.ram} of 100 RAM free`}
            position="bottom-end"
          >
            <span className="PaiOS__status-ram">
              RAM
              <Gauge value={data.ram} max={100} cells={20} />
              {data.ram}
            </span>
          </Tooltip>
        </div>
      </div>
    </div>
  );
};

const SOFTKEYS = [
  { label: 'Home', icon: 'house', screen: 'main', lit: ['main'] },
  {
    label: 'Directives',
    icon: 'scroll',
    screen: 'directives',
    lit: ['directives'],
  },
  {
    label: 'Software',
    icon: 'microchip',
    screen: 'buy',
    lit: ['buy', 'uninstall'],
  },
  { label: 'Config', icon: 'sliders', screen: 'settings', lit: ['settings'] },
];

const Softkeys = () => {
  const { act, data } = useBackend<Data>();
  return (
    <div className="PaiOS__softkeys">
      {SOFTKEYS.map((key) => (
        <div
          key={key.screen}
          className={classes([
            'PaiOS__softkey',
            key.lit.includes(data.screen) && 'PaiOS__softkey--lit',
          ])}
          onClick={() => act('screen', { screen: key.screen })}
        >
          <Icon name={key.icon} />
          {key.label}
        </div>
      ))}
    </div>
  );
};

export const PaiOS = () => {
  const { act, data } = useBackend<Data>();
  return (
    <Window
      title={`pAI OS - ${data.name}`}
      theme={`paios_${data.theme}`}
      width={380}
      height={470}
    >
      <Window.Content fitted className="PaiOS">
        <Casing />
        <div className="PaiOS__lcd">
          {data.dead ? (
            <Corrupted />
          ) : (
            <>
              <StatusBar />
              {!!data.temp && (
                <Note onDismiss={() => act('dismiss_temp')}>{data.temp}</Note>
              )}
              <Screen />
              <Softkeys />
            </>
          )}
        </div>
      </Window.Content>
    </Window>
  );
};
