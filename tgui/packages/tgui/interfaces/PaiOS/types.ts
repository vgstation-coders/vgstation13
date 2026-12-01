// Copyright (c) 2026 /vg/station coders
// SPDX-License-Identifier: MIT

import { BooleanLike } from 'tgui-core/react';

export type LabeledValue = {
  label: string;
  value: string;
};

export type RecordSummary = {
  ref: string;
  id: string;
  name: string;
};

export type SoftwareEntry = {
  id: string;
  name: string;
  cost: number;
  installed: BooleanLike;
};

export type RecordsData = {
  records?: RecordSummary[];
  active1?: LabeledValue[];
  active2?: LabeledValue[];
  comments?: string[];
  bioscan?: string;
  error?: string;
};

export type MessengerData = {
  toff?: BooleanLike;
  silent?: BooleanLike;
  error?: string;
  pdas?: { ref: string; name: string }[];
  messages?: { key: string; text: string; photo?: string | null }[];
};

export type AtmoData = {
  error?: string;
  pressure?: number;
  temperature?: number;
  gases?: { name: string; percent: number }[];
};

export type GpsData = {
  emped?: BooleanLike;
  transmitting?: BooleanLike;
  gpstag?: string;
  autorefresh?: BooleanLike;
  location_text?: string;
  devices?: { tag: string; location_text: string }[];
  beacon_ready?: BooleanLike;
  beacon_cooldown?: number;
  beacon_active?: BooleanLike;
  beacon_time_remaining?: number;
};

export type ManifestEntry = {
  name: string;
  rank: string;
  active: string;
};

export type ManifestData = Record<string, ManifestEntry[] | undefined>;

export type Toggles = {
  translator?: BooleanLike;
  light?: BooleanLike;
  mesons?: BooleanLike;
  volume?: BooleanLike;
};

export type Emotion = {
  name: string;
  state: string;
};

export type Data = {
  name: string;
  ram: number;
  theme: string;
  themes: string[];
  screen: string;
  subscreen: number;
  temp?: string | null;
  time?: string;
  dead?: BooleanLike;
  silenced?: number;
  emotion?: string | null;
  emotions?: Emotion[];
  software?: string[];
  available?: SoftwareEntry[];
  toggles?: Toggles;
  signal?: {
    frequency: string;
    code: number;
  };
  uninstall?: {
    progress: number;
    target?: string | null;
  };
  charge?: number;
  carrier?: string | null;
  directives?: {
    master?: string | null;
    dna?: string | null;
    law0?: string;
    laws?: string | null;
  };
  manifest?: ManifestData;
  medical?: RecordsData;
  security?: RecordsData;
  messenger?: MessengerData;
  atmo?: AtmoData;
  gps?: GpsData;
  xps?: GpsData;
  wirejack?: {
    target?: string | null;
    progress?: number;
  };
  chems?: { name: string; id: string }[];
  foods?: { name: string; path: string }[];
  holomap?: {
    mode?: string;
  };
};
