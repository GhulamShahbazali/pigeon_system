'use client';

import { useEffect, useState } from 'react';
import { mediaSrc, uploadPhoto } from '@/lib/api';
import type { AdminUser } from '@/lib/users';

const PATHS = {
  users: 'M9 11a4 4 0 1 0 0-8 4 4 0 0 0 0 8zM2 21v-1a6 6 0 0 1 6-6h2a6 6 0 0 1 6 6v1M17 4a4 4 0 0 1 0 7M22 21v-1a5 5 0 0 0-3-4.6',
  posts: 'M4 5h16v14H4zM4 16l5-5 4 4 3-3 4 4',
  tournaments: 'M7 4h10v5a5 5 0 0 1-10 0zM7 6H4a3 3 0 0 0 3 4M17 6h3a3 3 0 0 1-3 4M12 14v4M8 21h8',
  bots: 'M5 9h14v10H5zM12 5v4M9 13v2M15 13v2',
  app: 'M7 3h10v18H7zM11 18h2',
  dashboard: 'M4 11l8-7 8 7v9h-5v-6H9v6H4z',
  records: 'M12 21a9 9 0 1 0 0-18 9 9 0 0 0 0 18zM12 7v5l3 2',
  safety: 'M5 21V4h13l-2.5 4.5L18 13H5',
  notifications: 'M6 16v-5a6 6 0 0 1 12 0v5l1.5 2h-15zM10 21h4',
  ads: 'M3 6h18v12H3zM7 15l2-6 2 6M7.7 13h2.6M14 9v6h1a3 3 0 0 0 0-6z',
  log: 'M5 6h14M5 11h9M5 16h12M5 21h6',
  more: 'M5 6h14M5 12h14M5 18h14',
} as const;
export type IconName = keyof typeof PATHS;

export function Icon({ name, size = 18 }: { name: IconName; size?: number }) {
  return (
    <svg width={size} height={size} viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="1.8" strokeLinecap="round" strokeLinejoin="round" aria-hidden>
      <path d={PATHS[name]} />
    </svg>
  );
}

export function Avatar({ name, url, size = 42 }: { name: string; url: string | null; size?: number }) {
  const [broken, setBroken] = useState(false);
  const src = mediaSrc(url);
  useEffect(() => setBroken(false), [src]);
  const box = { width: size, height: size };
  return src && !broken ? (
    // eslint-disable-next-line @next/next/no-img-element
    <img className="ava" style={box} src={src} alt="" onError={() => setBroken(true)} />
  ) : (
    <span className="ava letter" style={{ ...box, fontSize: size * 0.4 }}>{(name || '?').trim().charAt(0).toUpperCase()}</span>
  );
}

/** A tournament's or post's photo; the app's own colour when there is none. */
export function Cover({ url, big }: { url: string | null; big?: boolean }) {
  const [broken, setBroken] = useState(false);
  const src = mediaSrc(url);
  useEffect(() => setBroken(false), [src]);
  const cls = `cover ${big ? 'big' : ''}`;
  return src && !broken ? (
    // eslint-disable-next-line @next/next/no-img-element
    <img className={cls} src={src} alt="" loading="lazy" onError={() => setBroken(true)} />
  ) : (
    <span className={`${cls} none`}><Icon name="tournaments" size={big ? 40 : 20} /></span>
  );
}

/** Choose a photo from the computer or phone; it is uploaded at once. */
export function PhotoField({ label, value, onChange }: { label: string; value: string | null; onChange: (url: string | null) => void }) {
  const [state, setState] = useState<'idle' | 'busy' | string>('idle');
  async function pick(file: File | undefined) {
    if (!file) return;
    setState('busy');
    try {
      onChange(await uploadPhoto(file));
      setState('idle');
    } catch (e: any) {
      setState(e?.message ?? 'The photo was not uploaded.');
    }
  }
  return (
    <>
      <label htmlFor={`photo-${label}`}>{label}</label>
      <div className="photofield">
        <Cover url={value} />
        <input id={`photo-${label}`} type="file" accept="image/*" disabled={state === 'busy'} onChange={(e) => void pick(e.target.files?.[0])} />
        {value && <button type="button" className="linkbtn" onClick={() => onChange(null)}>Take it off</button>}
      </div>
      {state === 'busy' && <p className="fieldhint">Uploading…</p>}
      {state !== 'busy' && state !== 'idle' && <p className="fieldhint bad">{state}</p>}
    </>
  );
}

export function Toggle({ on, onChange, label, disabled }: { on: boolean; onChange: (on: boolean) => void; label: string; disabled?: boolean }) {
  return (
    <button type="button" role="switch" aria-checked={on} aria-label={label} disabled={disabled} className={`toggle ${on ? '' : 'off'}`} onClick={() => onChange(!on)} />
  );
}

export function SwitchRow({ title, hint, on, onChange, disabled }: { title: string; hint?: string; on: boolean; onChange: (on: boolean) => void; disabled?: boolean }) {
  return (
    <div className="switchrow">
      <div>
        <b>{title}</b>
        {hint && <span>{hint}</span>}
      </div>
      <Toggle on={on} onChange={onChange} label={title} disabled={disabled} />
    </div>
  );
}

export interface Chip<T extends string> {
  value: T;
  label: string;
  count?: number;
}

export function Chips<T extends string>({ items, value, onChange }: { items: Chip<T>[]; value: T; onChange: (v: T) => void }) {
  return (
    <div className="chips">
      {items.map((i) => (
        <button key={i.value} type="button" aria-pressed={i.value === value} className={i.value === value ? 'on' : ''} onClick={() => onChange(i.value)}>
          {i.label}
          {i.count !== undefined && <em>{i.count.toLocaleString('en-US')}</em>}
        </button>
      ))}
    </div>
  );
}

/** Underlined tabs, for the parts of one page. */
export function Tabs<T extends string>({ items, value, onChange }: { items: { value: T; label: string }[]; value: T; onChange: (v: T) => void }) {
  return (
    <div className="tabs2">
      {items.map((i) => (
        <button key={i.value} type="button" aria-pressed={i.value === value} className={i.value === value ? 'on' : ''} onClick={() => onChange(i.value)}>{i.label}</button>
      ))}
    </div>
  );
}

/** Searches while typing, a moment after the last key. */
export function SearchBox({ placeholder, onSearch }: { placeholder: string; onSearch: (q: string) => void }) {
  const [text, setText] = useState('');
  useEffect(() => {
    const t = setTimeout(() => onSearch(text.trim()), 350);
    return () => clearTimeout(t);
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [text]);
  return <input className="field search" type="search" placeholder={placeholder} aria-label={placeholder} value={text} onChange={(e) => setText(e.target.value)} />;
}

export function UserState({ user }: { user: Pick<AdminUser, 'state' | 'role'> }) {
  if (user.role === 'superadmin') return <span className="tag blue">Admin</span>;
  if (user.state === 'active') return <span className="tag ok">Active</span>;
  return <span className="tag bad">{user.state === 'blocked' ? 'Blocked' : 'Suspended'}</span>;
}

export const Kind = ({ bot }: { bot: boolean }) => <span className={`tag ${bot ? 'grey' : 'blue'}`}>{bot ? 'Bot' : 'Person'}</span>;

export function Pager({ offset, limit, total, onMove }: { offset: number; limit: number; total: number; onMove: (offset: number) => void }) {
  if (total <= limit) return null;
  return (
    <div className="pager">
      <button className="btn ghost sm" disabled={offset === 0} onClick={() => onMove(Math.max(0, offset - limit))}>Newer</button>
      <span className="muted num">{offset + 1} to {Math.min(offset + limit, total)} of {total.toLocaleString('en-US')}</span>
      <button className="btn ghost sm" disabled={offset + limit >= total} onClick={() => onMove(offset + limit)}>Older</button>
    </div>
  );
}

/** "Are you sure?", with what will happen. */
export function Confirm(p: { title: string; text: string; button: string; danger?: boolean; other?: { label: string; onClick: () => void }; onClose: () => void; onYes: () => void }) {
  return (
    <Modal
      title={p.title}
      onClose={p.onClose}
      footer={
        <>
          <button type="button" className="btn ghost sm" autoFocus onClick={p.onClose}>Cancel</button>
          {p.other && <button type="button" className="btn ghost sm" onClick={p.other.onClick}>{p.other.label}</button>}
          <button type="button" className={`btn sm ${p.danger ? 'red' : ''}`} onClick={p.onYes}>{p.button}</button>
        </>
      }
    >
      <div className="modal-body single"><p className="ask">{p.text}</p></div>
    </Modal>
  );
}

/** A window over the page. Escape and a click outside close it. */
export function Modal({ title, hint, onClose, children, footer }: { title: string; hint?: string; onClose: () => void; children: React.ReactNode; footer: React.ReactNode }) {
  useEffect(() => {
    const key = (e: KeyboardEvent) => e.key === 'Escape' && onClose();
    document.addEventListener('keydown', key);
    document.body.style.overflow = 'hidden';
    return () => {
      document.removeEventListener('keydown', key);
      document.body.style.overflow = '';
    };
  }, [onClose]);
  return (
    <div className="overlay" onMouseDown={(e) => e.target === e.currentTarget && onClose()}>
      <div className="modal" role="dialog" aria-modal aria-label={title}>
        <div className="modal-head">
          <div>
            <b>{title}</b>
            {hint && <span>{hint}</span>}
          </div>
          <button type="button" className="close" onClick={onClose}>Close</button>
        </div>
        {children}
        <div className="modal-foot">{footer}</div>
      </div>
    </div>
  );
}
