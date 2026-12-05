// Copyright (c) 2026 /vg/station coders
// SPDX-License-Identifier: MIT

import { useState } from 'react';
import {
  Box,
  Button,
  Icon,
  NoticeBox,
  Section,
  Stack,
  Tooltip,
} from 'tgui-core/components';
import type { BooleanLike } from 'tgui-core/react';

import { useBackend } from '../backend';
import { Window } from '../layouts';

type Offer = {
  id: string;
  cost: number;
  name: string;
  tip: string;
};

type Keepsake = {
  id: string;
  unlock: number;
  name: string;
  tip: string;
};

type Tier = {
  min: number;
  max: number | null;
  rate: number;
};

type Data = {
  // Static
  softCap: number;
  minAccountAge: number;
  tiers: Tier[];
  offers: Offer[];
  keepsakes: Keepsake[];
  // Updated every minute
  activePlayers: number;
  eligible: BooleanLike;
  credits: number;
  earnedToday: number;
  earnedMonth: number;
  submitted: string[] | null;
  lastPicks: string[];
  keepsakesOff: string[];
  unavailable: Record<string, string> | null;
  blocked: string | null;
};

export const OvertimeCredits = (props) => {
  const { act, data } = useBackend<Data>();
  const { offers, submitted, lastPicks, unavailable, credits, blocked } = data;
  // Ticks stay in the window until Submit; they start as the player's last picks.
  const [ticked, setTicked] = useState<string[]>(lastPicks);
  const picks = submitted || ticked.filter((id) => !unavailable?.[id]);
  const cost = offers
    .filter((offer) => picks.includes(offer.id))
    .reduce((total, offer) => total + offer.cost, 0);
  const toggle = (id: string) =>
    setTicked(
      ticked.includes(id)
        ? ticked.filter((other) => other !== id)
        : [...ticked, id],
    );
  return (
    <Window title="Overtime Credits" width={400} height={545}>
      <Window.Content>
        <Stack vertical fill>
          <Stack.Item grow basis={0} overflowY="auto">
            <Balance />
            <EarningRate />
            <Section title="Perks">
              <OfferList
                offers={offers}
                picks={picks}
                locked={!!submitted}
                unavailable={unavailable}
                onToggle={toggle}
              />
            </Section>
            <Keepsakes />
          </Stack.Item>
          <Stack.Item>
            <Section>
              <Stack align="center">
                <Stack.Item grow>
                  <Box color="label">
                    {submitted ? 'Spent this round' : 'Total'}
                  </Box>
                  <Box
                    fontSize={1.5}
                    bold
                    color={!submitted && cost > credits ? 'bad' : undefined}
                  >
                    {cost} OC
                  </Box>
                </Stack.Item>
                <Stack.Item>
                  {submitted ? (
                    <Button icon="lock" disabled fontSize={1.25} px={1.5}>
                      Locked in
                    </Button>
                  ) : (
                    <Button
                      icon="check"
                      color="good"
                      fontSize={1.25}
                      px={1.5}
                      disabled={!!blocked || !picks.length || cost > credits}
                      tooltip={
                        blocked ||
                        (cost > credits ? 'Not enough Overtime Credits' : null)
                      }
                      onClick={() => act('submit', { picks })}
                    >
                      Submit
                    </Button>
                  )}
                </Stack.Item>
              </Stack>
            </Section>
          </Stack.Item>
        </Stack>
      </Window.Content>
    </Window>
  );
};

const Balance = (props) => {
  const { data } = useBackend<Data>();
  const { credits, earnedToday, softCap, eligible, minAccountAge } = data;
  return (
    <Section>
      <Stack align="center">
        <Stack.Item mr={1}>
          <Icon name="clock" size={2.5} color="label" />
        </Stack.Item>
        <Stack.Item grow>
          <Box fontSize={2} bold>
            {credits.toLocaleString()}
          </Box>
          <Box color="label">Overtime Credits</Box>
        </Stack.Item>
        <Stack.Item textAlign="right">
          <Box fontSize={2} bold>
            {earnedToday.toLocaleString()}
            <Box as="span" color="label">
              /{softCap.toLocaleString()}
            </Box>
          </Box>
          <Box color="label">Earned today</Box>
        </Stack.Item>
      </Stack>
      {!eligible && (
        <NoticeBox mt={1} mb={0}>
          Accounts start earning {minAccountAge} days after they're first seen
          here.
        </NoticeBox>
      )}
    </Section>
  );
};

const tierLabel = (tier: Tier) => {
  if (tier.max === null) {
    return `${tier.min}+ players`;
  }
  if (tier.min === tier.max) {
    return `${tier.min} player${tier.min === 1 ? '' : 's'}`;
  }
  return `${tier.min}–${tier.max} players`;
};

const EarningRate = (props) => {
  const { data } = useBackend<Data>();
  const { activePlayers, tiers } = data;
  return (
    <Section
      title="Earning rate"
      buttons={
        <Box color="label" mt={0.5}>
          <Icon name="users" mr={0.5} />
          {activePlayers} on now
        </Box>
      }
    >
      <Stack>
        {tiers.map((tier) => {
          const current =
            activePlayers >= tier.min &&
            (tier.max === null || activePlayers <= tier.max);
          return (
            <Stack.Item key={tier.min} grow basis={0} textAlign="center">
              <Box
                py={0.5}
                fontSize={1.5}
                bold
                color={current ? undefined : 'label'}
                backgroundColor={current ? 'good' : 'rgba(255, 255, 255, 0.06)'}
                style={{ borderRadius: '0.2em' }}
              >
                +{tier.rate}/min
              </Box>
              <Box mt={0.5} color={current ? undefined : 'label'}>
                {tierLabel(tier)}
              </Box>
            </Stack.Item>
          );
        })}
      </Stack>
    </Section>
  );
};

type OfferListProps = {
  offers: Offer[];
  picks: string[];
  locked: boolean;
  unavailable: Record<string, string> | null;
  onToggle: (id: string) => void;
};

const OfferList = (props: OfferListProps) => {
  const { offers, picks, locked, unavailable, onToggle } = props;
  return (
    <>
      {offers.map((offer) => {
        const reason = unavailable?.[offer.id];
        const picked = picks.includes(offer.id);
        return (
          <Stack key={offer.id} align="center" mb={0.25}>
            <Stack.Item>
              {locked ? (
                <Box width="1.75em" textAlign="center" lineHeight="1.667em">
                  <Icon
                    name={picked ? 'check-square-o' : 'square-o'}
                    color={picked ? 'good' : 'label'}
                  />
                </Box>
              ) : (
                <Button.Checkbox
                  checked={picked}
                  disabled={!!reason}
                  tooltip={reason}
                  onClick={() => onToggle(offer.id)}
                />
              )}
            </Stack.Item>
            <Stack.Item grow color={reason && !picked ? 'label' : undefined}>
              <Tooltip content={offer.tip} position="bottom-start">
                <Box
                  inline
                  style={{
                    borderBottom: '1px dotted rgba(255, 255, 255, 0.4)',
                    cursor: 'help',
                  }}
                >
                  {offer.name}
                </Box>
              </Tooltip>
            </Stack.Item>
            <Stack.Item color={picked ? 'good' : 'label'}>
              {offer.cost} OC
            </Stack.Item>
          </Stack>
        );
      })}
    </>
  );
};

// Free: each unlocks at a total earned this month, and comes in a box on every spawn unless turned off.
const Keepsakes = (props) => {
  const { act, data } = useBackend<Data>();
  const { keepsakes, keepsakesOff, earnedMonth } = data;
  return (
    <Section
      title="Keepsakes"
      buttons={
        <Box color="label" mt={0.5}>
          <Box as="span" bold color="white">
            {earnedMonth.toLocaleString()}
          </Box>{' '}
          earned this month
        </Box>
      }
    >
      {keepsakes.map((keepsake) => {
        const unlocked = earnedMonth >= keepsake.unlock;
        const on = unlocked && !keepsakesOff.includes(keepsake.id);
        return (
          <Stack key={keepsake.id} align="center" mb={0.25}>
            <Stack.Item>
              <Button.Checkbox
                checked={on}
                disabled={!unlocked}
                tooltip={
                  unlocked
                    ? null
                    : `Unlocks at ${keepsake.unlock.toLocaleString()} this month`
                }
                onClick={() => act('keepsake', { id: keepsake.id, on: !on })}
              />
            </Stack.Item>
            <Stack.Item grow color={unlocked ? undefined : 'label'}>
              <Tooltip content={keepsake.tip} position="bottom-start">
                <Box
                  inline
                  style={{
                    borderBottom: '1px dotted rgba(255, 255, 255, 0.4)',
                    cursor: 'help',
                  }}
                >
                  {keepsake.name}
                </Box>
              </Tooltip>
            </Stack.Item>
            <Stack.Item color={unlocked ? 'good' : 'label'}>
              <Icon name={unlocked ? 'unlock' : 'lock'} mr={0.5} />
              {keepsake.unlock.toLocaleString()} OC
            </Stack.Item>
          </Stack>
        );
      })}
    </Section>
  );
};
