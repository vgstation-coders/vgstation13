// Copyright (c) 2026 /vg/station coders
// SPDX-License-Identifier: MIT

import { useEffect, useState } from 'react';
import {
  Box,
  Button,
  Divider,
  Dropdown,
  Flex,
  Input,
  NoticeBox,
  NumberInput,
  Section,
  Stack,
  TextArea,
} from 'tgui-core/components';

import { useBackend } from '../backend';
import { Window } from '../layouts';

type Flag = number | boolean;

type BlockCond = {
  type: string;
  dir?: string;
  match?: string;
  var?: string;
  cmp?: string;
  value?: string | number;
  freq?: number;
  code?: number;
};

type BlockParams = {
  dir?: string;
  match?: string;
  tool?: string;
  zone?: string;
  ticks?: number;
  count?: number;
  var?: string;
  value?: string;
  text?: string;
  freq?: number;
  code?: number;
};

type ProgramBlock = {
  id: string;
  op: string;
  params: BlockParams;
  cond?: BlockCond;
  children?: ProgramBlock[];
  else_children?: ProgramBlock[];
};

type PresetDef = {
  id: string;
  name: string;
  desc: string;
  loop: Flag;
  blocks: ProgramBlock[];
};

type VarRow = {
  name: string;
  value: string;
};

type InsertTarget = {
  parentId: string | null;
  branch: 'children' | 'else_children';
  label: string;
};

type SignalLimits = {
  defaultFreq: number;
  defaultCode: number;
  minFreq: number;
  maxFreq: number;
  minCode: number;
  maxCode: number;
};

type StaticData = {
  dirs: string[];
  tools: string[];
  zones: string[];
  cmps: string[];
  conds: string[];
  unsafe_ops: string[];
  presets: PresetDef[];
  max_blocks: number;
  max_wait: number;
  max_repeat: number;
  blueprint_prefix: string;
  default_freq: number;
  default_code: number;
  min_freq: number;
  max_freq: number;
  min_code: number;
  max_code: number;
};

type SammiData = StaticData & {
  mode: string;
  host_name: string;
  program: {
    name: string;
    loop_program: Flag;
    blocks: ProgramBlock[];
  };
  program_rev: number;
  blueprint: string;
  status: string;
  running: Flag;
  paused: Flag;
  anchored: Flag;
  has_cell: Flag;
  cell_pct: number;
  locked: Flag;
  unsafe: Flag;
  held_item: string;
  inserted_id: string;
  cover_open: Flag;
  active_block_id: string | null;
  vars: VarRow[];
  exec_log: string[];
  last_error: string | null;
  last_notice: string | null;
  last_notice_is_error: Flag;
};

type PaletteEntry = {
  op: string;
  label: string;
};

type PaletteCategory = {
  name: string;
  color: string;
  items: PaletteEntry[];
};

const PALETTE: PaletteCategory[] = [
  {
    name: 'Control',
    color: '#ffab19',
    items: [
      { op: 'wait', label: 'Wait' },
      { op: 'if', label: 'If ... then' },
      { op: 'if_else', label: 'If ... else' },
      { op: 'repeat', label: 'Repeat N' },
      { op: 'while', label: 'While ...' },
      { op: 'restart', label: 'Restart' },
      { op: 'stop', label: 'Stop' },
    ],
  },
  {
    name: 'Hands & Tools',
    color: '#4c97ff',
    items: [
      { op: 'face', label: 'Face direction' },
      { op: 'equip_tool', label: 'Equip tool' },
      { op: 'pickup', label: 'Pick up item' },
      { op: 'drop', label: 'Drop at feet' },
      { op: 'pull', label: 'Pull target' },
      { op: 'release', label: 'Release pull' },
    ],
  },
  {
    name: 'Interact',
    color: '#9966ff',
    items: [
      { op: 'use_on_obj', label: 'Use on object' },
      { op: 'use_on_turf', label: 'Use on floor' },
      { op: 'interact_obj', label: 'Operate object' },
      { op: 'use_in_hand', label: 'Use in hand' },
      { op: 'set_zone', label: 'Target zone' },
      { op: 'use_on_mob', label: 'Use on subject' },
      { op: 'interact_mob', label: 'Interact w/ subject' },
    ],
  },
  {
    name: 'Memory',
    color: '#ff8c1a',
    items: [
      { op: 'set_var', label: 'Set memory' },
      { op: 'change_var', label: 'Adjust memory' },
      { op: 'count_items', label: 'Count items' },
    ],
  },
  {
    name: 'Comms',
    color: '#59c059',
    items: [
      { op: 'say', label: 'Say' },
      { op: 'send_signal', label: 'Send signal' },
      { op: 'log', label: 'Log note' },
    ],
  },
];

const OP_COLOR: Record<string, string> = {};
const OP_LABEL: Record<string, string> = {};
for (const cat of PALETTE) {
  for (const item of cat.items) {
    OP_COLOR[item.op] = cat.color;
    OP_LABEL[item.op] = item.label;
  }
}

const COND_LABELS: Record<string, string> = {
  holding_any: 'Holding anything',
  holding_match: 'Holding matches',
  item_in_dir: 'Item nearby',
  obj_in_dir: 'Object nearby',
  mob_in_dir: 'Subject nearby',
  var_cmp: 'Compare memory',
  cell_above: 'Cell % >=',
  signal_received: 'Signal received',
  is_unsafe: 'Safety unlocked',
};

const ZONE_LABELS: Record<string, string> = {
  chest: 'Chest',
  head: 'Head',
  eyes: 'Eyes',
  mouth: 'Mouth',
  groin: 'Groin',
  l_arm: 'Left Arm',
  r_arm: 'Right Arm',
  l_hand: 'Left Hand',
  r_hand: 'Right Hand',
  l_leg: 'Left Leg',
  r_leg: 'Right Leg',
  l_foot: 'Left Foot',
  r_foot: 'Right Foot',
};

const CONTAINER_OPS = new Set(['if', 'if_else', 'repeat', 'while']);
const COND_OPS = new Set(['if', 'if_else', 'while']);
const ROOT_TARGET: InsertTarget = {
  parentId: null,
  branch: 'children',
  label: 'Program Root',
};

let tempCounter = 1;
const nextLocalId = () => `n${tempCounter++}`;

const isTrue = (v: Flag | undefined) => Boolean(v);

function countBlocks(list: ProgramBlock[]): number {
  let total = 0;
  for (const b of list) {
    total += 1;
    if (b.children) total += countBlocks(b.children);
    if (b.else_children) total += countBlocks(b.else_children);
  }
  return total;
}

function treeHasBlock(list: ProgramBlock[], id: string): boolean {
  for (const item of list) {
    if (item.id === id) return true;
    if (item.children && treeHasBlock(item.children, id)) return true;
    if (item.else_children && treeHasBlock(item.else_children, id)) return true;
  }
  return false;
}

function makeDefaultBlock(op: string, signal: SignalLimits): ProgramBlock {
  const base: ProgramBlock = {
    id: nextLocalId(),
    op,
    params: {},
  };
  if (op === 'wait') base.params = { ticks: 2 };
  if (op === 'repeat') base.params = { count: 3 };
  if (op === 'face' || op === 'use_on_turf') {
    base.params = { dir: 'north' };
  }
  if (op === 'equip_tool') base.params = { tool: 'wrench' };
  if (op === 'set_zone') base.params = { zone: 'chest' };
  if (
    op === 'pickup' ||
    op === 'pull' ||
    op === 'use_on_obj' ||
    op === 'interact_obj' ||
    op === 'use_on_mob' ||
    op === 'interact_mob'
  ) {
    base.params = { dir: 'north', match: '' };
  }
  if (op === 'set_var' || op === 'change_var') {
    base.params = { var: 'count', value: op === 'change_var' ? '1' : '0' };
  }
  if (op === 'count_items') {
    base.params = { dir: 'west', match: '', var: 'items' };
  }
  if (op === 'say' || op === 'log') {
    base.params = { text: '' };
  }
  if (op === 'send_signal') {
    base.params = { freq: signal.defaultFreq, code: signal.defaultCode };
  }
  if (COND_OPS.has(op)) {
    base.cond = { type: 'item_in_dir', dir: 'west', match: '' };
  }
  if (CONTAINER_OPS.has(op)) {
    base.children = [];
  }
  if (op === 'if_else') {
    base.else_children = [];
  }
  return base;
}

function cloneWithNewIds(b: ProgramBlock): ProgramBlock {
  return {
    ...b,
    id: nextLocalId(),
    params: { ...b.params },
    cond: b.cond ? { ...b.cond } : undefined,
    children: b.children ? b.children.map(cloneWithNewIds) : undefined,
    else_children: b.else_children
      ? b.else_children.map(cloneWithNewIds)
      : undefined,
  };
}

function insertIntoTree(
  list: ProgramBlock[],
  target: InsertTarget,
  block: ProgramBlock,
): ProgramBlock[] {
  if (!target.parentId) {
    return [...list, block];
  }
  return list.map((item) => {
    if (item.id === target.parentId) {
      const existing = item[target.branch] ?? [];
      return { ...item, [target.branch]: [...existing, block] };
    }
    return {
      ...item,
      children: item.children
        ? insertIntoTree(item.children, target, block)
        : undefined,
      else_children: item.else_children
        ? insertIntoTree(item.else_children, target, block)
        : undefined,
    };
  });
}

function updateInTree(
  list: ProgramBlock[],
  id: string,
  updater: (b: ProgramBlock) => ProgramBlock,
): ProgramBlock[] {
  return list.map((item) => {
    if (item.id === id) {
      return updater(item);
    }
    return {
      ...item,
      children: item.children
        ? updateInTree(item.children, id, updater)
        : undefined,
      else_children: item.else_children
        ? updateInTree(item.else_children, id, updater)
        : undefined,
    };
  });
}

function mutateSiblingList(
  list: ProgramBlock[],
  id: string,
  kind: 'up' | 'down' | 'dup' | 'del',
): ProgramBlock[] {
  const idx = list.findIndex((b) => b.id === id);
  if (idx !== -1) {
    const copy = [...list];
    if (kind === 'del') {
      copy.splice(idx, 1);
    } else if (kind === 'dup') {
      copy.splice(idx + 1, 0, cloneWithNewIds(copy[idx]));
    } else if (kind === 'up' && idx > 0) {
      [copy[idx - 1], copy[idx]] = [copy[idx], copy[idx - 1]];
    } else if (kind === 'down' && idx < copy.length - 1) {
      [copy[idx], copy[idx + 1]] = [copy[idx + 1], copy[idx]];
    }
    return copy;
  }
  return list.map((item) => ({
    ...item,
    children: item.children
      ? mutateSiblingList(item.children, id, kind)
      : undefined,
    else_children: item.else_children
      ? mutateSiblingList(item.else_children, id, kind)
      : undefined,
  }));
}

function statusColor(status: string): string {
  switch (status) {
    case 'running':
      return 'good';
    case 'paused':
      return 'average';
    case 'error':
      return 'bad';
    default:
      return 'label';
  }
}

const CondEditor = (props: {
  cond: BlockCond;
  dirs: string[];
  cmps: string[];
  conds: string[];
  signal: SignalLimits;
  onChange: (next: BlockCond) => void;
}) => {
  const { cond, dirs, cmps, conds, signal, onChange } = props;
  return (
    <Flex align="center" wrap g={0.5} mt={0.3}>
      <Dropdown
        width="135px"
        options={conds.map((c) => ({
          value: c,
          displayText: COND_LABELS[c] ?? c,
        }))}
        selected={cond.type}
        displayText={COND_LABELS[cond.type] ?? cond.type}
        onSelected={(value) =>
          onChange(
            value === 'signal_received'
              ? {
                  ...cond,
                  type: value,
                  freq: cond.freq ?? signal.defaultFreq,
                  code: cond.code ?? signal.defaultCode,
                }
              : { ...cond, type: value },
          )
        }
      />
      {cond.type === 'holding_match' && (
        <Input
          width="110px"
          placeholder="name filter"
          value={cond.match ?? ''}
          onChange={(value) => onChange({ ...cond, match: value })}
        />
      )}
      {(cond.type === 'item_in_dir' ||
        cond.type === 'obj_in_dir' ||
        cond.type === 'mob_in_dir') && (
        <>
          <Dropdown
            width="95px"
            options={dirs}
            selected={cond.dir ?? 'north'}
            onSelected={(value) => onChange({ ...cond, dir: value })}
          />
          <Input
            width="95px"
            placeholder="any"
            value={cond.match ?? ''}
            onChange={(value) => onChange({ ...cond, match: value })}
          />
        </>
      )}
      {cond.type === 'var_cmp' && (
        <>
          <Input
            width="75px"
            placeholder="key"
            value={cond.var ?? ''}
            onChange={(value) => onChange({ ...cond, var: value })}
          />
          <Dropdown
            width="58px"
            options={cmps}
            selected={cond.cmp ?? '=='}
            onSelected={(value) => onChange({ ...cond, cmp: value })}
          />
          <Input
            width="75px"
            placeholder="value"
            value={String(cond.value ?? '')}
            onChange={(value) => onChange({ ...cond, value })}
          />
        </>
      )}
      {cond.type === 'cell_above' && (
        <NumberInput
          width="55px"
          minValue={0}
          maxValue={100}
          step={5}
          value={Number(cond.value ?? 50)}
          unit="%"
          onChange={(value) => onChange({ ...cond, value })}
        />
      )}
      {cond.type === 'signal_received' && (
        <>
          <NumberInput
            width="68px"
            minValue={signal.minFreq}
            maxValue={signal.maxFreq}
            step={0.2}
            value={Number(((cond.freq ?? signal.defaultFreq) / 10).toFixed(1))}
            format={(v) => v.toFixed(1)}
            onChange={(value) =>
              onChange({ ...cond, freq: Math.round(value * 10) })
            }
          />
          <NumberInput
            width="58px"
            minValue={signal.minCode}
            maxValue={signal.maxCode}
            step={1}
            value={cond.code ?? signal.defaultCode}
            format={(v) => `#${Math.round(v)}`}
            onChange={(value) => onChange({ ...cond, code: Math.round(value) })}
          />
        </>
      )}
    </Flex>
  );
};

const ParamEditor = (props: {
  block: ProgramBlock;
  dirs: string[];
  tools: string[];
  zones: string[];
  maxWait: number;
  maxRepeat: number;
  signal: SignalLimits;
  onChange: (next: BlockParams) => void;
}) => {
  const { block, dirs, tools, zones, maxWait, maxRepeat, signal, onChange } =
    props;
  const p = block.params ?? {};
  const op = block.op;

  if (op === 'wait') {
    return (
      <NumberInput
        width="65px"
        minValue={1}
        maxValue={maxWait}
        step={1}
        value={p.ticks ?? 1}
        unit="cyc"
        onChange={(value) => onChange({ ...p, ticks: value })}
      />
    );
  }
  if (op === 'repeat') {
    return (
      <NumberInput
        width="65px"
        minValue={1}
        maxValue={maxRepeat}
        step={1}
        value={p.count ?? 2}
        unit="x"
        onChange={(value) => onChange({ ...p, count: value })}
      />
    );
  }
  if (op === 'equip_tool') {
    return (
      <Dropdown
        width="120px"
        options={tools}
        selected={p.tool ?? 'empty'}
        onSelected={(value) => onChange({ ...p, tool: value })}
      />
    );
  }
  if (op === 'set_zone') {
    const selectedZone = p.zone ?? 'chest';
    return (
      <Dropdown
        width="120px"
        options={zones.map((z) => ({
          value: z,
          displayText: ZONE_LABELS[z] ?? z,
        }))}
        selected={selectedZone}
        displayText={ZONE_LABELS[selectedZone] ?? selectedZone}
        onSelected={(value) => onChange({ ...p, zone: value })}
      />
    );
  }
  if (op === 'face' || op === 'use_on_turf') {
    return (
      <Dropdown
        width="100px"
        options={dirs}
        selected={p.dir ?? 'north'}
        onSelected={(value) => onChange({ ...p, dir: value })}
      />
    );
  }
  if (
    op === 'pickup' ||
    op === 'pull' ||
    op === 'use_on_obj' ||
    op === 'interact_obj' ||
    op === 'use_on_mob' ||
    op === 'interact_mob'
  ) {
    return (
      <>
        <Dropdown
          width="95px"
          options={dirs}
          selected={p.dir ?? 'north'}
          onSelected={(value) => onChange({ ...p, dir: value })}
        />
        <Input
          width="110px"
          placeholder="match any"
          value={p.match ?? ''}
          onChange={(value) => onChange({ ...p, match: value })}
        />
      </>
    );
  }
  if (op === 'set_var' || op === 'change_var') {
    return (
      <>
        <Input
          width="85px"
          placeholder="key"
          value={p.var ?? ''}
          onChange={(value) => onChange({ ...p, var: value })}
        />
        <Input
          width="85px"
          placeholder="value"
          value={p.value ?? ''}
          onChange={(value) => onChange({ ...p, value })}
        />
      </>
    );
  }
  if (op === 'count_items') {
    return (
      <>
        <Dropdown
          width="90px"
          options={dirs}
          selected={p.dir ?? 'west'}
          onSelected={(value) => onChange({ ...p, dir: value })}
        />
        <Input
          width="85px"
          placeholder="match"
          value={p.match ?? ''}
          onChange={(value) => onChange({ ...p, match: value })}
        />
        <Input
          width="75px"
          placeholder="-> key"
          value={p.var ?? ''}
          onChange={(value) => onChange({ ...p, var: value })}
        />
      </>
    );
  }
  if (op === 'say' || op === 'log') {
    return (
      <Input
        width="180px"
        placeholder="message (use {key})"
        value={p.text ?? ''}
        onChange={(value) => onChange({ ...p, text: value })}
      />
    );
  }
  if (op === 'send_signal') {
    return (
      <>
        <NumberInput
          width="68px"
          minValue={signal.minFreq}
          maxValue={signal.maxFreq}
          step={0.2}
          value={Number(((p.freq ?? signal.defaultFreq) / 10).toFixed(1))}
          format={(v) => v.toFixed(1)}
          onChange={(value) => onChange({ ...p, freq: Math.round(value * 10) })}
        />
        <NumberInput
          width="58px"
          minValue={signal.minCode}
          maxValue={signal.maxCode}
          step={1}
          value={p.code ?? signal.defaultCode}
          format={(v) => `#${Math.round(v)}`}
          onChange={(value) => onChange({ ...p, code: Math.round(value) })}
        />
      </>
    );
  }
  return null;
};

type TreeProps = {
  blocks: ProgramBlock[];
  depth: number;
  activeBlockId: string | null;
  insertTarget: InsertTarget;
  dirs: string[];
  tools: string[];
  zones: string[];
  cmps: string[];
  conds: string[];
  unsafeSet: Set<string>;
  maxWait: number;
  maxRepeat: number;
  signal: SignalLimits;
  onSelectTarget: (target: InsertTarget) => void;
  onUpdateBlock: (
    id: string,
    updater: (b: ProgramBlock) => ProgramBlock,
  ) => void;
  onMutate: (id: string, kind: 'up' | 'down' | 'dup' | 'del') => void;
};

const BlockTree = (props: TreeProps) => {
  const {
    blocks,
    depth,
    activeBlockId,
    insertTarget,
    dirs,
    tools,
    zones,
    cmps,
    conds,
    unsafeSet,
    maxWait,
    maxRepeat,
    signal,
    onSelectTarget,
    onUpdateBlock,
    onMutate,
  } = props;

  if (!blocks.length) {
    return (
      <Box color="label" italic fontSize={0.9} p={0.4}>
        Empty — select this slot and click a block on the left.
      </Box>
    );
  }

  return (
    <Stack vertical g={0.4}>
      {blocks.map((block, idx) => {
        const isActive = activeBlockId && activeBlockId === block.id;
        const isUnsafe = unsafeSet.has(block.op);
        const stripe = isUnsafe ? '#e5484d' : (OP_COLOR[block.op] ?? '#777');
        const isContainer = CONTAINER_OPS.has(block.op);
        const hasElse = block.op === 'if_else';
        const thenSelected =
          insertTarget.parentId === block.id &&
          insertTarget.branch === 'children';
        const elseSelected =
          insertTarget.parentId === block.id &&
          insertTarget.branch === 'else_children';

        return (
          <Stack.Item key={block.id}>
            <Box
              p={0.5}
              style={{
                background: isActive ? '#3b3316' : '#1f2329',
                borderLeft: `5px solid ${stripe}`,
                borderTop: `1px solid ${isActive ? '#ffd666' : '#3a404a'}`,
                borderRight: `1px solid ${isActive ? '#ffd666' : '#3a404a'}`,
                borderBottom: `1px solid ${isActive ? '#ffd666' : '#3a404a'}`,
                borderRadius: '4px',
              }}
            >
              <Flex align="center" justify="space-between" wrap g={0.5}>
                <Flex align="center" wrap g={0.5}>
                  <Box
                    px={0.6}
                    py={0.15}
                    bold
                    fontSize={0.85}
                    style={{
                      background: stripe,
                      color: '#111',
                      borderRadius: '3px',
                    }}
                  >
                    {OP_LABEL[block.op] ?? block.op}
                  </Box>
                  {isUnsafe && (
                    <Box
                      px={0.4}
                      fontSize={0.75}
                      bold
                      style={{
                        background: '#e5484d',
                        color: '#fff',
                        borderRadius: '3px',
                      }}
                    >
                      OVERRIDE
                    </Box>
                  )}
                  <ParamEditor
                    block={block}
                    dirs={dirs}
                    tools={tools}
                    zones={zones}
                    maxWait={maxWait}
                    maxRepeat={maxRepeat}
                    signal={signal}
                    onChange={(next) =>
                      onUpdateBlock(block.id, (b) => ({ ...b, params: next }))
                    }
                  />
                </Flex>
                <Flex align="center" g={0.2}>
                  <Button
                    icon="arrow-up"
                    disabled={idx === 0}
                    tooltip="Move up"
                    onClick={() => onMutate(block.id, 'up')}
                  />
                  <Button
                    icon="arrow-down"
                    disabled={idx === blocks.length - 1}
                    tooltip="Move down"
                    onClick={() => onMutate(block.id, 'down')}
                  />
                  <Button
                    icon="copy"
                    tooltip="Duplicate"
                    onClick={() => onMutate(block.id, 'dup')}
                  />
                  <Button
                    icon="trash"
                    color="bad"
                    tooltip="Delete"
                    onClick={() => onMutate(block.id, 'del')}
                  />
                </Flex>
              </Flex>

              {COND_OPS.has(block.op) && block.cond && (
                <CondEditor
                  cond={block.cond}
                  dirs={dirs}
                  cmps={cmps}
                  conds={conds}
                  signal={signal}
                  onChange={(next) =>
                    onUpdateBlock(block.id, (b) => ({ ...b, cond: next }))
                  }
                />
              )}

              {isContainer && (
                <Box
                  mt={0.5}
                  pl={1}
                  style={{ borderLeft: `2px dashed ${stripe}` }}
                >
                  <Flex align="center" justify="space-between" mb={0.25}>
                    <Box fontSize={0.8} color="label" bold>
                      {hasElse ? 'THEN' : 'DO'}
                    </Box>
                    <Button
                      compact
                      selected={thenSelected}
                      content={
                        thenSelected ? 'Inserting here' : '+ Insert here'
                      }
                      onClick={() =>
                        onSelectTarget({
                          parentId: block.id,
                          branch: 'children',
                          label: `Inside ${OP_LABEL[block.op] ?? block.op} (${hasElse ? 'THEN' : 'DO'})`,
                        })
                      }
                    />
                  </Flex>
                  <BlockTree
                    {...props}
                    blocks={block.children ?? []}
                    depth={depth + 1}
                  />
                </Box>
              )}

              {hasElse && (
                <Box
                  mt={0.5}
                  pl={1}
                  style={{ borderLeft: '2px dashed #ff8c1a' }}
                >
                  <Flex align="center" justify="space-between" mb={0.25}>
                    <Box fontSize={0.8} color="label" bold>
                      ELSE
                    </Box>
                    <Button
                      compact
                      selected={elseSelected}
                      content={
                        elseSelected ? 'Inserting here' : '+ Insert here'
                      }
                      onClick={() =>
                        onSelectTarget({
                          parentId: block.id,
                          branch: 'else_children',
                          label: `Inside ${OP_LABEL[block.op] ?? block.op} (ELSE)`,
                        })
                      }
                    />
                  </Flex>
                  <BlockTree
                    {...props}
                    blocks={block.else_children ?? []}
                    depth={depth + 1}
                  />
                </Box>
              )}
            </Box>
          </Stack.Item>
        );
      })}
    </Stack>
  );
};

export const SammiProgrammer = () => {
  const { act, data } = useBackend<SammiData>();
  const isDisk = data.mode === 'disk';
  const locked = isTrue(data.locked);
  const running = isTrue(data.running);
  const paused = isTrue(data.paused);
  const unsafe = isTrue(data.unsafe);
  const unsafeSet = new Set(data.unsafe_ops ?? []);

  const [progName, setProgName] = useState(data.program.name);
  const [loopProg, setLoopProg] = useState(isTrue(data.program.loop_program));
  const [draftBlocks, setDraftBlocks] = useState<ProgramBlock[]>(
    data.program.blocks ?? [],
  );
  const [dirty, setDirty] = useState(false);
  const [lastSyncedRev, setLastSyncedRev] = useState(data.program_rev ?? 0);
  const [target, setTarget] = useState<InsertTarget>(ROOT_TARGET);
  const [bpText, setBpText] = useState(data.blueprint ?? '');

  const signalLimits: SignalLimits = {
    defaultFreq: data.default_freq,
    defaultCode: data.default_code,
    minFreq: data.min_freq,
    maxFreq: data.max_freq,
    minCode: data.min_code,
    maxCode: data.max_code,
  };

  useEffect(() => {
    const rev = data.program_rev ?? 0;
    if (rev !== lastSyncedRev) {
      setProgName(data.program.name);
      setLoopProg(isTrue(data.program.loop_program));
      setDraftBlocks(data.program.blocks ?? []);
      setLastSyncedRev(rev);
      setDirty(false);
      setTarget(ROOT_TARGET);
    }
  }, [
    data.program_rev,
    data.program.name,
    data.program.loop_program,
    data.program.blocks,
    lastSyncedRev,
  ]);

  useEffect(() => {
    if (data.blueprint) setBpText(data.blueprint);
  }, [data.blueprint]);

  useEffect(() => {
    if (!data.blueprint) act('export_blueprint');
  }, []);

  useEffect(() => {
    if (target.parentId && !treeHasBlock(draftBlocks, target.parentId)) {
      setTarget(ROOT_TARGET);
    }
  }, [draftBlocks, target.parentId]);

  const totalBlocks = countBlocks(draftBlocks);

  const saveDraft = () => {
    act('save_program', {
      name: progName,
      loop_program: loopProg,
      blocks: draftBlocks,
    });
  };

  const addBlock = (op: string) => {
    if (totalBlocks >= data.max_blocks) return;
    const insertTarget =
      target.parentId && !treeHasBlock(draftBlocks, target.parentId)
        ? ROOT_TARGET
        : target;
    if (insertTarget !== target) setTarget(ROOT_TARGET);
    setDraftBlocks((prev) =>
      insertIntoTree(prev, insertTarget, makeDefaultBlock(op, signalLimits)),
    );
    setDirty(true);
  };

  const draftPayload = () => ({
    name: progName,
    loop_program: loopProg,
    blocks: draftBlocks,
  });

  return (
    <Window
      width={1060}
      height={700}
      className="SammiProgrammer"
      title={`${data.host_name} — Block Programmer`}
    >
      <Window.Content>
        <Stack vertical fill g={0.6}>
          <Stack.Item>
            <Section p={0.5}>
              <Flex align="center" justify="space-between" wrap g={0.5}>
                <Flex align="center" wrap g={0.8}>
                  <Box
                    px={0.7}
                    py={0.2}
                    bold
                    color={statusColor(data.status)}
                    style={{ border: '1px solid', borderRadius: '3px' }}
                  >
                    {data.status.toUpperCase()}
                  </Box>
                  {!isDisk && (
                    <>
                      <Box color="label">
                        Cell:{' '}
                        <b>
                          {isTrue(data.has_cell) ? `${data.cell_pct}%` : 'None'}
                        </b>
                      </Box>
                      <Box color="label">
                        Anchor: <b>{isTrue(data.anchored) ? 'Yes' : 'No'}</b>
                      </Box>
                      <Box color="label">
                        Held: <b>{data.held_item}</b>
                      </Box>
                      <Box
                        px={0.6}
                        py={0.1}
                        bold
                        color={unsafe ? 'bad' : 'good'}
                        style={{ border: '1px solid', borderRadius: '3px' }}
                      >
                        {unsafe ? 'SAFETY OFF' : 'SAFETY ON'}
                      </Box>
                    </>
                  )}
                  {isDisk && (
                    <Box color="label" bold>
                      PORTABLE PROGRAM DISK
                    </Box>
                  )}
                </Flex>
                <Flex align="center" wrap g={0.4}>
                  <Button
                    icon="save"
                    color={dirty ? 'good' : undefined}
                    content={dirty ? 'Save*' : 'Save'}
                    disabled={locked}
                    onClick={saveDraft}
                  />
                  {!isDisk && (
                    <>
                      {running ? (
                        <Button
                          icon="stop"
                          color="bad"
                          content="Stop"
                          disabled={locked}
                          onClick={() => act('stop')}
                        />
                      ) : (
                        <Button
                          icon="play"
                          color="good"
                          content="Run"
                          disabled={locked}
                          onClick={() =>
                            act('run', dirty ? draftPayload() : undefined)
                          }
                        />
                      )}
                      <Button
                        icon={paused ? 'play-circle' : 'pause'}
                        content={paused ? 'Resume' : 'Pause'}
                        disabled={locked || !running}
                        onClick={() => act(paused ? 'resume' : 'pause')}
                      />
                      <Button
                        icon="step-forward"
                        content="Step"
                        disabled={locked}
                        onClick={() =>
                          act('step', dirty ? draftPayload() : undefined)
                        }
                      />
                    </>
                  )}
                </Flex>
              </Flex>
              {data.last_notice && (
                <Box mt={0.5}>
                  {isTrue(data.last_notice_is_error) ? (
                    <NoticeBox danger>{data.last_notice}</NoticeBox>
                  ) : (
                    <NoticeBox info>{data.last_notice}</NoticeBox>
                  )}
                </Box>
              )}
            </Section>
          </Stack.Item>

          <Stack.Item grow>
            <Stack fill g={0.6}>
              <Stack.Item width="205px">
                <Section title="Blocks" fill scrollable>
                  <Box
                    mb={0.5}
                    p={0.4}
                    fontSize={0.85}
                    style={{
                      background: '#19202a',
                      border: '1px solid #303946',
                      borderRadius: '3px',
                    }}
                  >
                    Target: <b>{target.label}</b>
                    {target.parentId && (
                      <Button
                        ml={0.4}
                        compact
                        content="Root"
                        onClick={() => setTarget(ROOT_TARGET)}
                      />
                    )}
                  </Box>
                  <Stack vertical g={0.5}>
                    {PALETTE.map((cat) => (
                      <Stack.Item key={cat.name}>
                        <Box
                          bold
                          fontSize={0.85}
                          mb={0.25}
                          style={{ color: cat.color }}
                        >
                          {cat.name}
                        </Box>
                        <Stack vertical g={0.25}>
                          {cat.items.map((item) => {
                            const isUnsafeOp = unsafeSet.has(item.op);
                            return (
                              <Stack.Item key={item.op}>
                                <Button
                                  fluid
                                  disabled={
                                    locked || totalBlocks >= data.max_blocks
                                  }
                                  style={{
                                    borderLeft: `4px solid ${isUnsafeOp ? '#e5484d' : cat.color}`,
                                    textAlign: 'left',
                                  }}
                                  content={
                                    isUnsafeOp
                                      ? `${item.label} (!)`
                                      : item.label
                                  }
                                  onClick={() => addBlock(item.op)}
                                />
                              </Stack.Item>
                            );
                          })}
                        </Stack>
                      </Stack.Item>
                    ))}
                  </Stack>
                  <Divider />
                  <Box bold fontSize={0.85} mb={0.25}>
                    Starter Presets
                  </Box>
                  <Stack vertical g={0.25}>
                    {(data.presets ?? []).map((preset) => (
                      <Stack.Item key={preset.id}>
                        <Button
                          fluid
                          disabled={locked}
                          tooltip={preset.desc}
                          content={preset.name}
                          onClick={() => {
                            setTarget(ROOT_TARGET);
                            act('load_preset', { preset_id: preset.id });
                          }}
                        />
                      </Stack.Item>
                    ))}
                  </Stack>
                </Section>
              </Stack.Item>

              <Stack.Item grow>
                <Section
                  title={`Program (${totalBlocks}/${data.max_blocks} blocks)`}
                  fill
                  scrollable
                  buttons={
                    <Flex g={0.4} align="center">
                      <Button.Checkbox
                        checked={loopProg}
                        disabled={locked}
                        onClick={() => {
                          setLoopProg(!loopProg);
                          setDirty(true);
                        }}
                      >
                        Loop
                      </Button.Checkbox>
                      <Button
                        compact
                        color="bad"
                        disabled={locked || !draftBlocks.length}
                        content="Clear"
                        onClick={() => {
                          setDraftBlocks([]);
                          setTarget(ROOT_TARGET);
                          setDirty(true);
                        }}
                      />
                    </Flex>
                  }
                >
                  <Flex align="center" g={0.5} mb={0.5}>
                    <Box color="label">Name:</Box>
                    <Input
                      width="240px"
                      value={progName}
                      disabled={locked}
                      onChange={(value) => {
                        setProgName(value);
                        setDirty(true);
                      }}
                    />
                    <Button
                      compact
                      selected={!target.parentId}
                      content="Insert at Root"
                      onClick={() => setTarget(ROOT_TARGET)}
                    />
                  </Flex>
                  <BlockTree
                    blocks={draftBlocks}
                    depth={1}
                    activeBlockId={data.active_block_id}
                    insertTarget={target}
                    dirs={data.dirs ?? []}
                    tools={data.tools ?? []}
                    zones={data.zones ?? []}
                    cmps={data.cmps ?? []}
                    conds={data.conds ?? []}
                    unsafeSet={unsafeSet}
                    maxWait={data.max_wait}
                    maxRepeat={data.max_repeat}
                    signal={signalLimits}
                    onSelectTarget={setTarget}
                    onUpdateBlock={(id, updater) => {
                      setDraftBlocks((prev) => updateInTree(prev, id, updater));
                      setDirty(true);
                    }}
                    onMutate={(id, kind) => {
                      setDraftBlocks((prev) =>
                        mutateSiblingList(prev, id, kind),
                      );
                      setDirty(true);
                    }}
                  />
                </Section>
              </Stack.Item>

              <Stack.Item width="265px">
                <Stack vertical fill g={0.6}>
                  {!isDisk && (
                    <Stack.Item>
                      <Section title="Access">
                        <Flex
                          align="center"
                          justify="space-between"
                          wrap
                          g={0.5}
                        >
                          <Box color="label">
                            ID: <b>{data.inserted_id}</b>
                          </Box>
                          <Button
                            compact
                            icon="eject"
                            content="Eject ID"
                            disabled={locked || !isTrue(data.cover_open)}
                            tooltip={
                              !isTrue(data.cover_open)
                                ? 'Open the cover first.'
                                : undefined
                            }
                            onClick={() => act('eject_id')}
                          />
                        </Flex>
                      </Section>
                    </Stack.Item>
                  )}
                  {!isDisk && (
                    <Stack.Item>
                      <Section
                        title="Memory"
                        buttons={
                          <Button
                            compact
                            content="Reset"
                            disabled={locked}
                            onClick={() => act('reset_vars')}
                          />
                        }
                      >
                        {!data.vars.length ? (
                          <Box color="label" italic>
                            No memory registers set.
                          </Box>
                        ) : (
                          data.vars.map((v) => (
                            <Flex key={v.name} justify="space-between">
                              <Box color="label">{v.name}</Box>
                              <Box bold>{v.value}</Box>
                            </Flex>
                          ))
                        )}
                      </Section>
                    </Stack.Item>
                  )}

                  {!isDisk && (
                    <Stack.Item grow>
                      <Section
                        title="Execution Log"
                        fill
                        scrollable
                        buttons={
                          <Button
                            compact
                            content="Clear"
                            disabled={locked}
                            onClick={() => act('clear_log')}
                          />
                        }
                      >
                        {data.last_error && (
                          <NoticeBox danger>{data.last_error}</NoticeBox>
                        )}
                        {!data.exec_log.length ? (
                          <Box color="label" italic>
                            No log entries.
                          </Box>
                        ) : (
                          data.exec_log.map((line, i) => (
                            <Box key={i} fontSize={0.85} mb={0.2}>
                              {line}
                            </Box>
                          ))
                        )}
                      </Section>
                    </Stack.Item>
                  )}

                  <Stack.Item grow={isDisk}>
                    <Section title="Program Transfer">
                      <Box color="label" fontSize={0.85} mb={0.3}>
                        Copy or paste a <b>{data.blueprint_prefix}...</b> code
                        to transfer routines.
                      </Box>
                      <TextArea
                        height={isDisk ? '260px' : '110px'}
                        value={bpText}
                        onChange={(value) => setBpText(value)}
                      />
                      <Flex g={0.4} mt={0.4}>
                        <Button
                          fluid
                          icon="download"
                          content="Import"
                          disabled={locked}
                          onClick={() => {
                            setTarget(ROOT_TARGET);
                            act('import_blueprint', { blueprint: bpText });
                          }}
                        />
                        <Button
                          fluid
                          icon="sync"
                          content="Refresh"
                          onClick={() => act('export_blueprint')}
                        />
                      </Flex>
                    </Section>
                  </Stack.Item>
                </Stack>
              </Stack.Item>
            </Stack>
          </Stack.Item>
        </Stack>
      </Window.Content>
    </Window>
  );
};
