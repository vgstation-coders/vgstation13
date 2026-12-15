// Copyright (c) 2021 /vg/station coders
// SPDX-License-Identifier: MIT

import { useMemo, useState } from 'react';
import { Box, Button, Collapsible, Divider, Flex, Input, LabeledList, Modal, NoticeBox, Section } from 'tgui-core/components';

import { useBackend } from '../backend';
import { Window } from '../layouts';

type Data = {
  mechas: Mecha[]
  mechaMessage: string,
  ref: string, // The \ref of the mech to whom we send a message!
}

type Mecha = {
  name: string,
  pilot: string,
  location: string,
  mechaimage: string, // base64 string icon
  status: string,
  charge: number,
  health: number,
  active: string,
  ref: string, // The \ref on the DM side
  log: string, // HTML page from /obj/mecha/proc/get_log_html(), or 0
}

type LogEntry = {
  time: string,
  message: string,
  red: boolean,
}

/**
 * Reads the entries out of the exosuit's log page, as text:
 * a time div, then a message div, per entry
 */
const parseMechaLog = (html: string): LogEntry[] => {
  // DOMParser documents are inert: nothing in them runs or loads
  const doc = new DOMParser().parseFromString(
    html.replace(/<br\s*\/?>/gi, '\n'), 'text/html');
  const divs = Array.from(doc.body.querySelectorAll('div'));
  const entries: LogEntry[] = [];
  for (let i = 0; i + 1 < divs.length; i += 2) {
    entries.push({
      time: divs[i].textContent || '',
      message: divs[i + 1].textContent || '',
      red: !!divs[i + 1].querySelector('font'),
    });
  }
  return entries;
};

const MechaLog = (props: { log: string }) => {
  const { log } = props;
  const entries = useMemo(
    () => (typeof log === 'string' ? parseMechaLog(log) : []),
    [log]);
  if (!entries.length) {
    return <Box color="label">No log entries.</Box>;
  }
  return (
    <Box style={{ fontFamily: 'monospace' }}>
      {entries.map((entry, i) => (
        <Box key={i} mb={1}>
          <Box bold>{entry.time}</Box>
          <Box
            ml={2}
            color={entry.red ? 'bad' : undefined}
            style={{ whiteSpace: 'pre-wrap' }}>
            {entry.message}
          </Box>
        </Box>
      ))}
    </Box>
  );
};

export const MechaControlConsole = (props) => {
  const { data } = useBackend<Data>();
  return (
    <Window
      width={600}
      height={460}>
      <Window.Content scrollable>
        <Mechas mechas={data.mechas} />
      </Window.Content>
    </Window>
  );
};

const Mechas = (props) => {
  const { act } = useBackend<Data>();
  const { mechas } = props;
  const [messageMechas, setMessageMechas] = useState('');
  const [messageText, setMessageText] = useState('');

  if (!mechas.length) {
    return (
      <NoticeBox>
        No exosuit tracking beacons detected.
      </NoticeBox>
    );
  }
  return mechas.map(mecha => {
    return (
      <Section
        key={mecha.ref}
        title={mecha.name}
        buttons={(
          <>
            <Button
              icon="envelope"
              content="Message"
              onClick={() => {
                return setMessageMechas(messageMechas.concat(mecha.ref));
              }} />
            <Button.Confirm
              icon={mecha.status ? 'unlock' : 'lock'}
              color={mecha.status ? 'good' : 'default'}
              content={mecha.status ? 'Release' : 'Lockdown'}
              confirmContent="Confirm?"
              onClick={() => act('lockdown', {
                ref: mecha.ref,
              })} />
            <Button.Confirm
              icon="bomb"
              content="Overload Beacon"
              confirmContent="Confirm?"
              color="bad"
              onClick={() => act('shock', {
                ref: mecha.ref,
              })} />
          </>
        )}>
        {messageMechas.includes(mecha.ref)
        && (
          <Modal align="center">
            Send Message:
            <Input
              value={messageText}
              placeholder="Enter Message"
              onChange={(value) => setMessageText(value)}
              onEnter={() => {
                if (messageText) {
                  act('message', {
                    mechamessage: messageText,
                    ref: mecha.ref,
                  });
                }
                // Empty out the Message mecha window
                setMessageText('');
                setMessageMechas('');
              }} />
          </Modal>)}
        <Flex align="center" justify="space-evenly">
          <Flex.Item>
            <img
              src={`data:image/jpeg;base64,${mecha.mechaimage}`}
              height="80px"
              width="80px"
              style={{
                imageRendering: 'pixelated',
                marginLeft: '5px',
                marginRight: '5px',
              }}

            />
          </Flex.Item>
          <Flex.Item align="stretch"><Divider vertical hidden={false} /></Flex.Item>
          <Flex.Item>
            <LabeledList>
              <LabeledList.Item label="Integrity">
                <Box color={mecha.health <= 30
                  ? 'bad'
                  : mecha.health <= 70
                    ? 'average'
                    : 'good'}>
                  {mecha.health > 0
                    ? mecha.health + '%'
                    : 'Not Functional'}
                </Box>
              </LabeledList.Item>
              <LabeledList.Item label="Cell Charge">
                <Box color={mecha.charge <= 30
                  ? 'bad'
                  : mecha.charge <= 70
                    ? 'average'
                    : 'good'}>
                  {typeof mecha.charge === 'number'
                    ? mecha.charge + '%'
                    : 'Not Found'}
                </Box>
              </LabeledList.Item>
              <LabeledList.Item label="Pilot">
                {mecha.pilot}
              </LabeledList.Item>
              <LabeledList.Item label="Location">
                {mecha.location}
              </LabeledList.Item>
              <LabeledList.Item label="Active Module">
                {mecha.active}
              </LabeledList.Item>
              <LabeledList.Item label="Status">
                <Box color={mecha.status ? 'average' : 'default'}>
                  {mecha.status ? 'Locked Down' : 'Functional'}
                </Box>
              </LabeledList.Item>
            </LabeledList>
          </Flex.Item>
        </Flex>
        <Collapsible title="Exosuit log" mt={1}>
          <MechaLog log={mecha.log} />
        </Collapsible>
      </Section>
    );
  });
};
