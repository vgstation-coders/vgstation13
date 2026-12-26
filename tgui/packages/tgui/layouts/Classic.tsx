import { CSSProperties, PropsWithChildren, ReactNode } from 'react';
import { classes } from 'tgui-core/react';

import { sanitizeText } from '../sanitize';
import { Window } from './Window';

type ClassicWindowProps = Partial<{
  buttons: ReactNode;
  height: number;
  scrollable: boolean;
  syndicate: boolean;
  width: number;
}> &
  PropsWithChildren;

/**
 * A TGUI window that reproduces the legacy NanoUI skin.
 *
 * The look itself lives in styles/themes/classic.scss. Interfaces built on
 * this layout are expected to use the Classic* widgets below so the result
 * matches the old templates pixel for pixel.
 *
 * Pass `syndicate` for windows whose NanoUI template called
 * `helper.syndicateMode()`: they keep the classic widgets but swap in the
 * red syndicate background and title fluff, like NanoUI did.
 */
export const ClassicWindow = (props: ClassicWindowProps) => {
  const { buttons, height, scrollable, syndicate, width, children } = props;

  return (
    <Window
      className={syndicate ? 'Window--syndicate' : undefined}
      theme="classic"
      width={width}
      height={height}
      buttons={buttons}
      titleCase={false}
    >
      <Window.Content scrollable={scrollable}>
        <div className="Classic">{children}</div>
      </Window.Content>
    </Window>
  );
};

type ClassicItemProps = Partial<{
  className: string;
  label: ReactNode;
}> &
  PropsWithChildren;

export const ClassicItem = (props: ClassicItemProps) => {
  const { className, label, children } = props;

  return (
    <div className={classes(['item', className])}>
      {label !== undefined && <div className="itemLabel">{label}</div>}
      <div className="itemContent">{children}</div>
    </div>
  );
};

type ClassicButtonProps = Partial<{
  className: string;
  danger: boolean;
  disabled: boolean;
  icon: string;
  selected: boolean;
  style: CSSProperties;
  onClick: () => void;
}> &
  PropsWithChildren;

export const ClassicButton = (props: ClassicButtonProps) => {
  const {
    className,
    danger,
    disabled,
    icon,
    selected,
    style,
    onClick,
    children,
  } = props;

  return (
    <div
      className={classes([
        'link',
        !selected && !disabled && 'linkActive',
        !!icon && 'hasIcon',
        selected && 'selected',
        disabled && 'linkOff',
        danger && 'linkDanger',
        className,
      ])}
      style={style}
      onClick={disabled ? undefined : onClick}
      onKeyDown={(event) => {
        if (disabled) {
          return;
        }
        if (event.key === 'Enter' || event.key === ' ') {
          event.preventDefault();
          onClick?.();
        }
      }}
      role="button"
      tabIndex={disabled ? undefined : 0}
    >
      {!!icon && <div className={`uiIcon16 icon-${icon}`} />}
      {children}
    </div>
  );
};

type ClassicNoticeProps = Partial<{
  className: string;
}> &
  PropsWithChildren;

export const ClassicNotice = (props: ClassicNoticeProps) => {
  const { className, children } = props;

  return <div className={classes(['notice', className])}>{children}</div>;
};

type ClassicDisplayBarProps = {
  color?: string;
  max?: number;
  min?: number;
  text?: ReactNode;
  value: number;
};

export const ClassicDisplayBar = (props: ClassicDisplayBarProps) => {
  const { color, max = 100, min = 0, text, value } = props;
  const percentage =
    max === min
      ? 0
      : Math.max(
          0,
          Math.min(100, Math.round(((value - min) / (max - min)) * 100)),
        );

  return (
    <div className={classes(['displayBar', color])}>
      <div
        className={classes(['displayBarFill', color])}
        style={{ width: `${percentage}%` }}
      />
      <div className={classes(['displayBarText', color])}>{text}</div>
    </div>
  );
};

const GAS_TOKEN_RE = /<(sub|sup)>(.*?)<\/\1>|<br\s*\/?>/gi;

/**
 * Renders gas formulas with <sub>/<sup>/<br> tags as pure React elements,
 * avoiding raw HTML injection.
 */
export const ClassicGasName = (props: { name?: string }) => {
  const raw = props.name ?? '';
  const nodes: ReactNode[] = [];
  let lastIndex = 0;
  let match: RegExpExecArray | null;
  let key = 0;

  GAS_TOKEN_RE.lastIndex = 0;
  while ((match = GAS_TOKEN_RE.exec(raw)) !== null) {
    if (match.index > lastIndex) {
      nodes.push(raw.slice(lastIndex, match.index));
    }
    const tag = match[1]?.toLowerCase();
    if (tag === 'sub') {
      nodes.push(<sub key={key++}>{match[2]}</sub>);
    } else if (tag === 'sup') {
      nodes.push(<sup key={key++}>{match[2]}</sup>);
    } else {
      nodes.push(<br key={key++} />);
    }
    lastIndex = GAS_TOKEN_RE.lastIndex;
  }
  if (lastIndex < raw.length) {
    nodes.push(raw.slice(lastIndex));
  }
  return <span>{nodes}</span>;
};

const CLASSIC_SAFE_ATTR_FORBID = ['style', 'background'];
const CLASSIC_ICON_TAGS = ['img', 'span'];

type ClassicHtmlProps = {
  allowImages?: boolean;
  as?: 'div' | 'h3' | 'span';
  className?: string;
  html?: string | null;
  style?: CSSProperties;
};

/**
 * Single sanitized HTML boundary for legacy NanoUI fragments (crew manifest,
 * comms messages, server-rendered cargo icons). Always passes through DOMPurify.
 */
export const ClassicHtml = (props: ClassicHtmlProps) => {
  const { allowImages = false, as = 'span', className, html, style } = props;
  const clean = sanitizeText(
    html ?? '',
    allowImages,
    allowImages ? CLASSIC_ICON_TAGS : undefined,
    CLASSIC_SAFE_ATTR_FORBID,
  );
  const Tag = as;
  return (
    <Tag
      className={className}
      style={style}
      dangerouslySetInnerHTML={{ __html: clean }}
    />
  );
};
