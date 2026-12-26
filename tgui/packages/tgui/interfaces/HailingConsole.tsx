import {
  Box,
  Button,
  LabeledList,
  NoticeBox,
  Section,
  Table,
} from 'tgui-core/components';

import { useBackend } from '../backend';
import { Window } from '../layouts';

type Ship = {
  name: string;
  ref: string;
  available: boolean;
};

type MissedHail = {
  ship: string;
  time: string;
};

type Data = {
  ship: string | null;
  pad: boolean;
  pad_in_use: boolean;
  ships: Ship[];
  state: 'idle' | 'outgoing' | 'incoming' | 'connected';
  other?: string;
  person?: string | null;
  seconds_left?: number;
  missed: MissedHail[];
};

const HailStatus = (props: { data: Data }) => {
  const { act } = useBackend<Data>();
  const { state, other, person, seconds_left } = props.data;
  switch (state) {
    case 'outgoing':
      return (
        <Section
          title="Hailing"
          buttons={
            <Button icon="phone-slash" color="bad" onClick={() => act('end')}>
              Cancel
            </Button>
          }
        >
          <LabeledList>
            <LabeledList.Item label="Ship">{other}</LabeledList.Item>
            <LabeledList.Item label="Rings for">
              {seconds_left}s
            </LabeledList.Item>
          </LabeledList>
        </Section>
      );
    case 'incoming':
      return (
        <Section
          title="Incoming hail"
          buttons={
            <>
              <Button icon="phone" color="good" onClick={() => act('answer')}>
                Answer
              </Button>
              <Button
                icon="phone-slash"
                color="bad"
                onClick={() => act('decline')}
              >
                Decline
              </Button>
            </>
          }
        >
          <LabeledList>
            <LabeledList.Item label="Ship">{other}</LabeledList.Item>
            <LabeledList.Item label="Caller">{person}</LabeledList.Item>
            <LabeledList.Item label="Rings for">
              {seconds_left}s
            </LabeledList.Item>
          </LabeledList>
        </Section>
      );
    case 'connected':
      return (
        <Section
          title="On a hail"
          buttons={
            <Button icon="phone-slash" color="bad" onClick={() => act('end')}>
              End hail
            </Button>
          }
        >
          <LabeledList>
            <LabeledList.Item label="Ship">{other}</LabeledList.Item>
            <LabeledList.Item label="On the pad">{person}</LabeledList.Item>
          </LabeledList>
        </Section>
      );
    default:
      return null;
  }
};

export const HailingConsole = (props) => {
  const { act, data } = useBackend<Data>();
  const { ship, pad, pad_in_use, ships = [], state, missed = [] } = data;
  const idle = state === 'idle';
  return (
    <Window title="Hailing Console" width={360} height={440}>
      <Window.Content scrollable>
        {!ship && <NoticeBox>Not aboard a ship.</NoticeBox>}
        {!!ship && !pad && <NoticeBox>No hailing pad aboard.</NoticeBox>}
        {!!pad_in_use && <NoticeBox>Hailing pad in use.</NoticeBox>}
        <HailStatus data={data} />
        <Section title={ship ? `Ships (from the ${ship})` : 'Ships'}>
          {ships.length === 0 ? (
            <Box color="label">No other ship has a hailing console.</Box>
          ) : (
            <Table>
              {ships.map((other) => (
                <Table.Row key={other.ref}>
                  <Table.Cell>{other.name}</Table.Cell>
                  <Table.Cell collapsing>
                    <Button
                      icon="satellite-dish"
                      disabled={!idle || !pad || !!pad_in_use}
                      tooltip={
                        other.available ? undefined : 'Busy: logs a missed hail'
                      }
                      onClick={() => act('hail', { ref: other.ref })}
                    >
                      Hail
                    </Button>
                  </Table.Cell>
                </Table.Row>
              ))}
            </Table>
          )}
        </Section>
        {missed.length > 0 && (
          <Section
            title="Missed"
            buttons={
              <Button icon="trash" onClick={() => act('clear_missed')}>
                Clear
              </Button>
            }
          >
            <Table>
              {missed.map((hail, i) => (
                <Table.Row key={i}>
                  <Table.Cell collapsing color="label">
                    {hail.time}
                  </Table.Cell>
                  <Table.Cell>{hail.ship}</Table.Cell>
                </Table.Row>
              ))}
            </Table>
          </Section>
        )}
      </Window.Content>
    </Window>
  );
};
