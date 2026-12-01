// Copyright (c) 2026 /vg/station coders
// SPDX-License-Identifier: MIT

import { PropsWithChildren, ReactNode } from 'react';
import { Icon, Tooltip } from 'tgui-core/components';
import { BooleanLike, classes } from 'tgui-core/react';

import { FACES, UNKNOWN_FACE } from './faces';

/** One of the card's faces, drawn pixel for pixel in the display's ink. */
export const Face = (props: { state?: string | null; size: number }) => {
  const rows = (props.state && FACES[props.state]) || UNKNOWN_FACE;
  return (
    <svg
      className="PaiOS__face"
      width={props.size}
      height={props.size}
      viewBox="0 0 9 9"
      shapeRendering="crispEdges"
    >
      {rows.map((row, y) =>
        row
          .split('')
          .map(
            (pixel, x) =>
              pixel !== '.' && (
                <rect
                  key={`${x}.${y}`}
                  x={x + 0.06}
                  y={y + 0.06}
                  width={0.88}
                  height={0.88}
                  opacity={pixel === '+' ? 0.45 : 1}
                />
              ),
          ),
      )}
    </svg>
  );
};

type KeyProps = PropsWithChildren<{
  alert?: BooleanLike;
  className?: string;
  disabled?: BooleanLike;
  fluid?: BooleanLike;
  icon?: string;
  /** Drawn in inverse video: the key is on, or is the current choice. */
  lit?: BooleanLike;
  onClick?: () => void;
  tip?: ReactNode;
}>;

/** A soft key: outlined at rest, inverse video when lit or pressed. */
export const Key = (props: KeyProps) => {
  const { alert, className, disabled, fluid, icon, lit, onClick, tip } = props;
  const key = (
    <div
      className={classes([
        'PaiOS__key',
        !!alert && 'PaiOS__key--alert',
        !!disabled && 'PaiOS__key--disabled',
        !!fluid && 'PaiOS__key--fluid',
        !!lit && 'PaiOS__key--lit',
        className,
      ])}
      onClick={() => !disabled && onClick?.()}
    >
      {!!icon && <Icon name={icon} />}
      {props.children}
    </div>
  );
  return tip ? <Tooltip content={tip}>{key}</Tooltip> : key;
};

/** A captioned hairline that opens a group. */
export const Rule = (props: { label: string; right?: ReactNode }) => (
  <div className="PaiOS__rule">
    <span>{props.label}</span>
    <i />
    {props.right !== undefined && <span>{props.right}</span>}
  </div>
);

type RowProps = PropsWithChildren<{
  alert?: BooleanLike;
  label: ReactNode;
  /** Put the value under the label instead of across from it. */
  stacked?: BooleanLike;
}>;

/** A label and its value, joined by a dotted leader. */
export const Row = (props: RowProps) => (
  <div
    className={classes([
      'PaiOS__row',
      !!props.stacked && 'PaiOS__row--stacked',
      !!props.alert && 'PaiOS__row--alert',
    ])}
  >
    <span className="PaiOS__row-label">{props.label}</span>
    <i />
    <span className="PaiOS__row-value">{props.children}</span>
  </div>
);

type ItemProps = PropsWithChildren<{
  icon?: string;
  onClick: () => void;
  tag?: ReactNode;
}>;

/** A list line that opens something. */
export const Item = (props: ItemProps) => (
  <div className="PaiOS__item" onClick={props.onClick}>
    {!!props.tag && <span className="PaiOS__item-tag">{props.tag}</span>}
    <span className="PaiOS__item-text">{props.children}</span>
    <Icon name={props.icon || 'angle-right'} />
  </div>
);

/** A bar of discrete cells, the way a small LCD shows a level. */
export const Gauge = (props: {
  cells?: number;
  max: number;
  value: number;
}) => {
  const cells = props.cells || 20;
  const fraction = Math.max(0, Math.min(1, props.value / props.max));
  // A level that is not empty always shows at least one cell.
  const lit = fraction > 0 ? Math.max(1, Math.round(fraction * cells)) : 0;
  return (
    <div className="PaiOS__gauge">
      {Array.from({ length: cells }, (_, index) => (
        <i key={index} className={index < lit ? 'PaiOS__gauge--lit' : ''} />
      ))}
    </div>
  );
};

/** A large figure with its unit. */
export const Readout = (props: {
  label: string;
  unit?: string;
  value: ReactNode;
}) => (
  <div className="PaiOS__readout">
    <div className="PaiOS__readout-label">{props.label}</div>
    <div className="PaiOS__readout-value">
      {props.value}
      {!!props.unit && <small>{props.unit}</small>}
    </div>
  </div>
);

type NoteProps = PropsWithChildren<{
  icon?: string;
  onDismiss?: () => void;
}>;

/** A message from the system, in inverse video. */
export const Note = (props: NoteProps) => (
  <div className="PaiOS__note">
    <Icon name={props.icon || 'triangle-exclamation'} />
    <span>{props.children}</span>
    {!!props.onDismiss && (
      <div className="PaiOS__note-dismiss" onClick={props.onDismiss}>
        <Icon name="xmark" />
      </div>
    )}
  </div>
);

/** What a screen says when it has nothing to list. */
export const Idle = (props: PropsWithChildren<{ icon: string }>) => (
  <div className="PaiOS__idle">
    <Icon name={props.icon} />
    <div>{props.children}</div>
  </div>
);

type FrameProps = PropsWithChildren<{
  /** Leaves a sub-screen; shown as a chevron ahead of the title. */
  onBack?: () => void;
  right?: ReactNode;
  title: string;
}>;

/** A program's screen: an inverse caption strip over a scrolling body. */
export const Frame = (props: FrameProps) => (
  <>
    <div className="PaiOS__caption">
      {!!props.onBack && (
        <div className="PaiOS__caption-back" onClick={props.onBack}>
          <Icon name="angle-left" />
        </div>
      )}
      <span className="PaiOS__caption-title">{props.title}</span>
      {props.right !== undefined && (
        <span className="PaiOS__caption-right">{props.right}</span>
      )}
    </div>
    <div className="PaiOS__body">{props.children}</div>
  </>
);
