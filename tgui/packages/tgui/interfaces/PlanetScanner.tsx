import { useEffect, useState } from 'react';
import { Box, Button, ProgressBar, Section, Stack } from 'tgui-core/components';

import { useBackend } from '../backend';
import { Window } from '../layouts';

type BeaconData = {
  tag: string;
  active: boolean;
  location: string;
};

type PlanetData = {
  id: string; // \ref of the planet or encounter, which stays the same as more are discovered
  name: string;
  desc: string;
  type: string;
  procedural_name: string;
  icon_data: string;
  beacons: BeaconData[];
  has_active_beacon: boolean;
  is_encounter: boolean;
  added?: boolean; // Shuttle scanners: already in the shuttle's destinations
};

type Data = {
  anchored: boolean;
  powered: boolean;
  scanning: boolean;
  scans_completed: number;
  max_scans: number;
  progress: number;
  required_energy: number;
  min_power_rate: number;
  available_power: number;
  current_energy: number | null;
  can_scan: boolean;
  at_scan_limit: boolean;
  discovered_planets: PlanetData[] | null;
  has_discoveries: boolean;
  waiting_for_generation: boolean;
  generation_stage: number | null;
  generation_progress: number | null;
  other_scan_in_progress: boolean;
  scanning_disabled: boolean;
  // Shuttle scanner fields (only present when is_shuttle_scanner is true)
  is_shuttle_scanner?: boolean;
  shuttle_found?: boolean;
  shuttle_name?: string;
  shuttle_in_space?: boolean;
  passive_scanning?: boolean;
  passive_progress?: number | null;
};

const STAGE_TERRAIN = 1;
const STAGE_RUIN = 2;
const STAGE_POPULATION = 3;
const STAGE_WEATHER = 4;

// biome-ignore lint/complexity/noExcessiveCognitiveComplexity: one screen per scan stage; split it up before it grows further
export const PlanetScanner = (props) => {
  const { act, data } = useBackend<Data>();
  const {
    anchored,
    powered,
    scanning,
    scans_completed,
    max_scans,
    progress,
    required_energy,
    min_power_rate,
    available_power,
    current_energy,
    can_scan,
    at_scan_limit,
    discovered_planets,
    has_discoveries,
    waiting_for_generation,
    generation_stage,
    generation_progress,
    other_scan_in_progress,
    scanning_disabled,
    is_shuttle_scanner,
    shuttle_found,
    shuttle_name,
    shuttle_in_space,
    passive_scanning,
    passive_progress,
  } = data;

  // The shown discovery, by id: the list gains entries as things are discovered,
  // so a position in it could end up on another one
  const [currentPlanetId, setCurrentPlanetId] = useState<string | null>(null);

  // Only compute planet-related data when powered and anchored
  const planets = (powered && anchored && discovered_planets) ? discovered_planets : [];
  const totalPlanets = planets.length;
  const foundIndex = planets.findIndex((planet) => planet.id === currentPlanetId);
  const currentPlanetIndex = foundIndex === -1 ? 0 : foundIndex;
  const currentPlanet = totalPlanets > 0 ? planets[currentPlanetIndex] : null;
  // Remember the one shown first too, so a discovery listed before it doesn't take its place
  const currentId = currentPlanet ? currentPlanet.id : null;
  useEffect(() => {
    if (currentId !== null && currentId !== currentPlanetId) {
      setCurrentPlanetId(currentId);
    }
  }, [currentId, currentPlanetId]);

  const currentAlreadyAdded = !!is_shuttle_scanner && !!currentPlanet?.added;

  // Navigation functions
  const goToPreviousPlanet = () => {
    if (totalPlanets > 0) {
      setCurrentPlanetId(planets[
        currentPlanetIndex > 0 ? currentPlanetIndex - 1 : totalPlanets - 1
      ].id);
    }
  };

  const goToNextPlanet = () => {
    if (totalPlanets > 0) {
      setCurrentPlanetId(planets[
        currentPlanetIndex < totalPlanets - 1 ? currentPlanetIndex + 1 : 0
      ].id);
    }
  };

  return (
    <Window width={600} height={passive_scanning ? 590 : 485}>
      <Window.Content>
        <Stack fill vertical>
          {!anchored && (
            <Stack.Item>
              <Section>
                <Box color="bad">Scanner must be anchored before operation</Box>
              </Section>
            </Stack.Item>
          )}

          {!powered && !!anchored && (
            <Stack.Item>
              <Section>
                <Box color="bad">No power</Box>
              </Section>
            </Stack.Item>
          )}

          {!!is_shuttle_scanner && !!powered && !!anchored && !shuttle_found && (
            <Stack.Item>
              <Section>
                <Box color="bad">No shuttle detected - scanner must be installed on a shuttle</Box>
              </Section>
            </Stack.Item>
          )}

          {!!scanning_disabled && !!powered && !!anchored && (
            <Stack.Item grow>
              <Section fill>
                <Stack fill vertical justify="center" align="center">
                  <Stack.Item>
                    <Box
                      fontSize="48px"
                      color="bad"
                      bold
                      textAlign="center"
                      mb={2}
                    >
                      ⚠ ACCESS DENIED ⚠
                    </Box>
                  </Stack.Item>
                  <Stack.Item>
                    <Box
                      fontSize="20px"
                      color="bad"
                      textAlign="center"
                      mb={1}
                    >
                      DEEP SPACE SCANNING DISABLED
                    </Box>
                  </Stack.Item>
                  <Stack.Item>
                    <Box
                      fontSize="14px"
                      color="label"
                      textAlign="center"
                      style={{ maxWidth: '400px' }}
                    >
                      The exploration program has been suspended pending administrative review.
                    </Box>
                  </Stack.Item>
                  <Stack.Item mt={2}>
                    <Box
                      fontSize="12px"
                      color="average"
                      textAlign="center"
                      style={{
                        fontFamily: 'monospace',
                        border: '2px solid #aa5500',
                        padding: '8px 16px',
                        backgroundColor: '#331100',
                        borderRadius: '4px',
                      }}
                    >
                      AUTHORIZATION REQUIRED
                    </Box>
                  </Stack.Item>
                </Stack>
              </Section>
            </Stack.Item>
          )}

          {!!powered && !!anchored && !scanning_disabled && (
            <>
              <Stack.Item>
                <Section title="Scanner Status">
                  <Stack vertical>
                    <Stack.Item>
                      <Stack>
                        <Stack.Item basis="40%">
                          Available Power:
                        </Stack.Item>
                        <Stack.Item grow>
                          <ProgressBar
                            value={available_power || 0}
                            maxValue={Math.max(available_power || 0, min_power_rate || 1)}
                            color="good"
                          >
                            {available_power?.toLocaleString() || 0} W / {min_power_rate?.toLocaleString() || 0} W
                          </ProgressBar>
                        </Stack.Item>
                      </Stack>
                    </Stack.Item>
                    {!!at_scan_limit && (
                      <Stack.Item>
                        Scans Completed: {scans_completed} / {max_scans}
                      </Stack.Item>
                    )}
                  </Stack>
                </Section>
              </Stack.Item>

              {!!scanning && !waiting_for_generation && (
                <Stack.Item>
                  <Section title="Scanning Progress">
                    <ProgressBar value={progress} maxValue={100} />
                  </Section>
                </Stack.Item>
              )}


              {!!waiting_for_generation && generation_stage !== null &&(
                <Stack.Item>
                  <Section title="Generating Planet...">
                    <Stack vertical>
                      <Stack.Item>
                        <Box mb={0.5}>Analyzing Altimetry</Box>
                        <ProgressBar
                          value={generation_stage >= STAGE_TERRAIN ? (generation_stage > STAGE_TERRAIN ? 100 : (generation_progress ?? 0)) : 0}
                          maxValue={100}
                          color={generation_stage > STAGE_TERRAIN ? "good" : generation_stage === STAGE_TERRAIN ? "average" : "default"}
                        />
                      </Stack.Item>
                      <Stack.Item>
                        <Box mb={0.5}>Classifying Flora & Fauna</Box>
                        <ProgressBar
                          value={generation_stage >= STAGE_POPULATION ? (generation_stage > STAGE_POPULATION ? 100 : (generation_progress ?? 0)) : 0}
                          maxValue={100}
                          color={generation_stage > STAGE_POPULATION ? "good" : generation_stage === STAGE_POPULATION ? "average" : "default"}
                        />
                      </Stack.Item>
                      <Stack.Item>
                        <Box mb={0.5}>Writing data to memory</Box>
                        <ProgressBar
                          value={generation_stage >= STAGE_WEATHER ? 100 : 0}
                          maxValue={100}
                          color={generation_stage >= STAGE_WEATHER ? "good" : generation_stage >= STAGE_POPULATION ? "average" : "default"}
                        />
                      </Stack.Item>
                    </Stack>
                  </Section>
                </Stack.Item>
              )}

              {!!has_discoveries && !scanning && !waiting_for_generation && (
                <Stack.Item grow>
                  <Section title="Discoveries">
                    <Stack>
                      <Stack.Item width="280px">
                        <Box textAlign="center">
                          <img
                            src={currentPlanet ? `data:image/png;base64,${currentPlanet.icon_data}` : undefined}
                            height="256px"
                            width="256px"
                            style={{
                              border: '2px solid #888',
                              backgroundColor: '#333',
                              borderRadius: '8px',
                              imageRendering: 'pixelated',
                            }}
                          />
                          <Box mt={1} fontSize="12px" color={currentPlanet?.is_encounter ? "average" : "label"}>
                            {currentPlanet ? currentPlanet.name : 'No Data'}
                          </Box>
                        </Box>
                      </Stack.Item>
                      <Stack.Item grow>
                        <Stack vertical fill>
                          <Stack.Item>
                            <Stack>
                              <Stack.Item grow>
                                <Box fontSize="18px" bold color="good">
                                  {currentPlanet ? currentPlanet.procedural_name : 'No Planet Selected'}
                                </Box>
                              </Stack.Item>
                              <Stack.Item>
                                <Box fontSize="12px" color="label">
                                  {totalPlanets > 0 ? `${currentPlanetIndex + 1} / ${totalPlanets}` : '0 / 0'}
                                </Box>
                              </Stack.Item>
                            </Stack>
                          </Stack.Item>
                          <Stack.Item>
                            <Box mb={2} fontSize="14px">
                              {currentPlanet ? currentPlanet.desc : 'No planet data available.'}
                            </Box>
                          </Stack.Item>
                          {currentPlanet && currentPlanet.beacons && currentPlanet.beacons.length > 0 && (
                            <Stack.Item>
                              <Box mb={1} fontSize="14px" bold>
                                Active Trackers:
                              </Box>
                              {currentPlanet.beacons.map((beacon, index) => (
                                <Box
                                  key={index}
                                  fontSize="12px"
                                  color={beacon.active ? "bad" : "label"}
                                  bold={beacon.active}
                                  mb={0.5}
                                >
                                  {beacon.active ? "🚨 " : ""}{beacon.tag}
                                </Box>
                              ))}
                            </Stack.Item>
                          )}
                          <Stack.Item>
                            <Stack>
                              <Stack.Item>
                                <Button
                                  icon="chevron-left"
                                  content="Previous"
                                  disabled={totalPlanets <= 1}
                                  onClick={goToPreviousPlanet}
                                />
                              </Stack.Item>
                              <Stack.Item>
                                <Button
                                  icon="chevron-right"
                                  content="Next"
                                  disabled={totalPlanets <= 1}
                                  onClick={goToNextPlanet}
                                />
                              </Stack.Item>
                              <Stack.Item grow />
                              <Stack.Item>
                                {is_shuttle_scanner ? (
                                  <Button
                                    icon={currentAlreadyAdded ? "check" : "plus"}
                                    content={currentAlreadyAdded ? "Already Added" : "Add Destination"}
                                    disabled={!currentPlanet || currentAlreadyAdded || !shuttle_found}
                                    onClick={() => currentPlanet && act('add_destination', { id: currentPlanet.id })}
                                    tooltip={
                                      currentAlreadyAdded
                                        ? "This destination is already in the shuttle's navigation"
                                        : shuttle_found
                                          ? `Add to ${shuttle_name}'s destinations`
                                          : "No shuttle detected"
                                    }
                                  />
                                ) : (
                                  <Button
                                    icon="save"
                                    content="Print Destination Disk"
                                    disabled={!currentPlanet}
                                    onClick={() => currentPlanet && act('print_disk', { id: currentPlanet.id })}
                                    tooltip="Create a destination disk for this planet"
                                  />
                                )}
                              </Stack.Item>
                            </Stack>
                          </Stack.Item>
                        </Stack>
                      </Stack.Item>
                    </Stack>
                  </Section>
                </Stack.Item>
              )}

              {!has_discoveries && !scanning && !waiting_for_generation && !at_scan_limit && (
                <Stack.Item grow>
                  <Section title="Deep Space Scanner">
                    <Box textAlign="center" color="label" fontSize="14px">
                      No planets discovered yet. Start a scan to explore the cosmos.
                    </Box>
                  </Section>
                </Stack.Item>
              )}

              {!!is_shuttle_scanner && !!passive_scanning && !scanning && !waiting_for_generation && (
                <Stack.Item>
                  <Section title="Passive Scan">
                    <Stack vertical>
                      <Stack.Item>
                        <Box color="label" mb={1}>
                          Hyperspace transit detected. Scanning passively...
                        </Box>
                      </Stack.Item>
                      <Stack.Item>
                        <ProgressBar
                          value={passive_progress ?? 0}
                          maxValue={100}
                          color="teal"
                        />
                      </Stack.Item>
                    </Stack>
                  </Section>
                </Stack.Item>
              )}

              <Stack.Item>
                <Section>
                  <Button
                    fluid
                    icon="satellite-dish"
                    content={
                      scanning
                        ? "Scanning..."
                        : at_scan_limit
                        ? "Maximum scans reached"
                        : "Start Planet Scan"
                    }
                    disabled={!can_scan || (is_shuttle_scanner && (!shuttle_found || !shuttle_in_space))}
                    onClick={() => act('start_scan')}
                    tooltip={
                      is_shuttle_scanner && !shuttle_found
                        ? "No shuttle detected"
                        : is_shuttle_scanner && !shuttle_in_space
                        ? "Shuttle must be in deep space to scan"
                        : other_scan_in_progress
                        ? "A planet scan is already in progress on this station - multiple scans are disabled due to electrical infetterence."
                        : at_scan_limit
                        ? "Maximum scans reached"
                        : `Requires ${required_energy?.toLocaleString() || 0} J of energy`
                    }
                  />
                </Section>
              </Stack.Item>
            </>
          )}

        </Stack>
      </Window.Content>
    </Window>
  );
};
