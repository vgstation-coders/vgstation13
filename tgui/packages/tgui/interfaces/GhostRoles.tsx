import { useEffect, useState } from 'react';
import { Box, Button, NoticeBox, Section, Stack } from 'tgui-core/components';

import { useBackend } from '../backend';
import { Window } from '../layouts';

type Recruitment = {
  id: string;
  name: string;
  desc: string | null;
  major: boolean;
  ignored: boolean;
  // Deciseconds, or null if nobody knows when it closes
  time_left: number | null;
  first_come: boolean;
  applicants: number;
  applied: boolean;
};

type Role = {
  id: string;
  name: string;
  desc: string;
};

type Data = {
  recruiting: Recruitment[];
  roles: Role[];
};

export const GhostRoles = () => {
  const { act, data } = useBackend<Data>();
  const { recruiting, roles } = data;
  // The big roles come first
  const sorted = [
    ...recruiting.filter((entry) => entry.major),
    ...recruiting.filter((entry) => !entry.major),
  ];

  return (
    <Window title="Ghost Roles" width={420} height={480}>
      <Window.Content scrollable>
        {sorted.length > 0 && (
          <Section title="Recruiting now">
            {sorted.map((entry) => (
              <RecruitmentRow key={entry.id} entry={entry} />
            ))}
          </Section>
        )}
        <Section title="Always open">
          {roles.length === 0 && (
            <NoticeBox info>Nothing you can join right now.</NoticeBox>
          )}
          {roles.map((role) => (
            <Row key={role.id} name={role.name} desc={role.desc}>
              <Button onClick={() => act('take', { id: role.id })}>Join</Button>
            </Row>
          ))}
        </Section>
      </Window.Content>
    </Window>
  );
};

const RecruitmentRow = (props: { entry: Recruitment }) => {
  const { act } = useBackend<Data>();
  const { entry } = props;

  return (
    <Row
      name={entry.name}
      desc={entry.desc}
      bold
      extra={entry.time_left !== null && <Countdown left={entry.time_left} />}
    >
      {!!entry.major && (
        <Button
          mr={0.5}
          icon={entry.ignored ? 'bell-slash' : 'bell'}
          selected={entry.ignored}
          tooltip={
            entry.ignored
              ? 'Click to be alerted for this role again'
              : 'Stop the Ghost Roles button from flashing for this role until the round ends'
          }
          onClick={() => act('ignore', { id: entry.id })}
        >
          {entry.ignored ? 'Ignored' : 'Ignore'}
        </Button>
      )}
      {entry.first_come ? (
        <Button color="good" onClick={() => act('apply', { id: entry.id })}>
          Claim
        </Button>
      ) : (
        <Button
          icon={entry.applied ? 'check' : undefined}
          selected={entry.applied}
          tooltip={
            entry.applied
              ? 'Click to withdraw'
              : 'Players are drawn from the applicants'
          }
          onClick={() => act('apply', { id: entry.id })}
        >
          {entry.applied ? 'Applied' : 'Apply'} ({entry.applicants})
        </Button>
      )}
    </Row>
  );
};

type RowProps = {
  name: string;
  desc?: string | null;
  bold?: boolean;
  extra?: React.ReactNode;
  children: React.ReactNode;
};

const Row = (props: RowProps) => {
  const { name, desc, bold, extra, children } = props;

  return (
    <Stack align="center" mb={1}>
      <Stack.Item grow>
        <Box bold={bold}>{name}</Box>
        {!!desc && <Box color="label">{desc}</Box>}
      </Stack.Item>
      {!!extra && <Stack.Item>{extra}</Stack.Item>}
      <Stack.Item>{children}</Stack.Item>
    </Stack>
  );
};

// Counts down by itself between updates from the server
const Countdown = (props: { left: number }) => {
  const { left } = props;
  const [seconds, setSeconds] = useState(Math.ceil(left / 10));

  useEffect(() => {
    const closesAt = Date.now() + left * 100;
    const update = () =>
      setSeconds(Math.max(0, Math.ceil((closesAt - Date.now()) / 1000)));
    update();
    const timer = setInterval(update, 250);
    return () => clearInterval(timer);
  }, [left]);

  return (
    <Box bold color={seconds <= 10 ? 'bad' : 'average'}>
      {Math.floor(seconds / 60)}:{String(seconds % 60).padStart(2, '0')}
    </Box>
  );
};
