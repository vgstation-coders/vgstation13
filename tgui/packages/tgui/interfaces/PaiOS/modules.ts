// Copyright (c) 2026 /vg/station coders
// SPDX-License-Identifier: MIT

import { Toggles } from './types';

export type Module = {
  /** The software id, as in __DEFINES/pai_software.dm. */
  id: string;
  /** Name on the launcher, kept short enough for a tile. */
  label: string;
  /** Full name, for the caption strip and the module network. */
  title: string;
  icon: string;
  about: string;
} & (
  | { kind: 'screen' }
  // Opens a window of its own instead of a screen here.
  | { kind: 'window'; action: string; params?: Record<string, unknown> }
  | { kind: 'switch'; toggle: keyof Toggles }
  // Works by being installed; there is nothing to operate.
  | { kind: 'passive' }
);

/** Every module a pAI can run, in the order the launcher lists them. */
export const MODULES: Module[] = [
  {
    id: 'crew manifest',
    label: 'Manifest',
    title: 'Crew Manifest',
    icon: 'users',
    about: 'The station crew roster.',
    kind: 'screen',
  },
  {
    id: 'digital messenger',
    label: 'Messenger',
    title: 'Digital Messenger',
    icon: 'envelope',
    about: 'Exchange messages with PDAs.',
    kind: 'screen',
  },
  {
    id: 'newscaster',
    label: 'News',
    title: 'Newscaster',
    icon: 'newspaper',
    about: 'Read and write station news feeds.',
    kind: 'window',
    action: 'newscaster',
  },
  {
    id: 'remote signaller',
    label: 'Signaller',
    title: 'Remote Signaller',
    icon: 'tower-broadcast',
    about: 'Send a coded pulse to remote signalling devices.',
    kind: 'screen',
  },
  {
    id: 'atmosphere sensor',
    label: 'Atmos',
    title: 'Atmospheric Sensor',
    icon: 'wind',
    about: 'Pressure, temperature and composition of the local air.',
    kind: 'screen',
  },
  {
    id: 'medical supplement',
    label: 'Medical',
    title: 'Medical Records',
    icon: 'heart-pulse',
    about: 'Medical records, a medical HUD and a host bioscan.',
    kind: 'screen',
  },
  {
    id: 'security supplement',
    label: 'Security',
    title: 'Security Records',
    icon: 'shield-halved',
    about: 'Security records and a security HUD.',
    kind: 'screen',
  },
  {
    id: 'wirejack',
    label: 'Wirejack',
    title: 'Wirejack',
    icon: 'plug',
    about: 'Hack the door or machine the card is jacked into.',
    kind: 'screen',
  },
  {
    id: 'chem synth',
    label: 'Chem Synth',
    title: 'Chemical Synthesizer',
    icon: 'flask',
    about: 'Synthesize a dose of a chemical into your carrier.',
    kind: 'screen',
  },
  {
    id: 'food synth',
    label: 'Food Synth',
    title: 'Nutrition Synthesizer',
    icon: 'utensils',
    about: 'Synthesize a snack for your carrier.',
    kind: 'screen',
  },
  {
    id: 'pai positioning system',
    label: 'GPS',
    title: 'Positioning System',
    icon: 'location-dot',
    about: 'A global positioning uplink.',
    kind: 'window',
    action: 'open_device',
    params: { device: 'gps' },
  },
  {
    id: 'pai expedition tracker',
    label: 'Tracker',
    title: 'Expedition Tracker',
    icon: 'compass',
    about: 'A positioning uplink for planetary expeditions.',
    kind: 'window',
    action: 'open_device',
    params: { device: 'xps' },
  },
  {
    id: 'holomap viewer',
    label: 'Holomap',
    title: 'Holomap Viewer',
    icon: 'map',
    about: 'Creates a virtual map of the surrounding area.',
    kind: 'screen',
  },
  {
    id: 'flashlight',
    label: 'Light',
    title: 'Brightness Enhancer',
    icon: 'lightbulb',
    about: 'Backlight enhancement by increased local thermal generation.',
    kind: 'switch',
    toggle: 'light',
  },
  {
    id: 'universal translator',
    label: 'Translate',
    title: 'Universal Translator',
    icon: 'language',
    about:
      'Converts spoken and written language into a format any known recipient can understand.',
    kind: 'switch',
    toggle: 'translator',
  },
  {
    id: 'meson augmentation',
    label: 'Mesons',
    title: 'Meson Firmware',
    icon: 'eye',
    about: 'Low-intensity p-ray emitter for high resolution area mapping.',
    kind: 'switch',
    toggle: 'mesons',
  },
  {
    id: 'volume enhancer',
    label: 'Megaphone',
    title: 'Volume Enhancer',
    icon: 'bullhorn',
    about: 'Volume increase via targeted speaker overvoltage.',
    kind: 'switch',
    toggle: 'volume',
  },
  {
    id: 'redundant threading',
    label: 'Threading',
    title: 'Redundant Threading',
    icon: 'code-branch',
    about:
      'Redundant threads prevent critical failure from electromagnetics, and give added protection to core directives and comms. Active while installed.',
    kind: 'passive',
  },
];

export const MODULE_BY_ID: Record<string, Module | undefined> =
  Object.fromEntries(MODULES.map((module) => [module.id, module]));
