// Wall-mounted star map (/obj/machinery/star_map): the chart and a ship's course, read only.

import { Box, Section, Stack } from 'tgui-core/components';

import { useBackend } from '../backend';
import { Window } from '../layouts';
import { type OvermapData, StarMap } from './common/StarMap';

type Data = {
  overmap: OvermapData | null;
};

export const StarMapDisplay = () => {
  const { data } = useBackend<Data>();
  const { overmap } = data;

  return (
    <Window width={620} height={700}>
      <Window.Content>
        <Stack vertical fill>
          {overmap ? (
            <Stack.Item grow>
              <StarMap overmap={overmap} readOnly />
            </Stack.Item>
          ) : (
            <Stack.Item grow>
              <Section fill>
                <Box color="label">No chart for this sector.</Box>
              </Section>
            </Stack.Item>
          )}
        </Stack>
      </Window.Content>
    </Window>
  );
};
