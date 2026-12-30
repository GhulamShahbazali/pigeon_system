'use client';

import { useState } from 'react';
import Link from 'next/link';
import { Chips, Pager } from '@/components/ui';
import { Admin, type LogEntry, type LogKind } from '@/lib/admin';
import { fmtDay, fmtTime } from '@/lib/format';
import { useAdminPage } from '@/lib/useAdminPage';

const PAGE = 50;
const DID: Record<string, string> = {
  hide: 'hid',
  show: 'showed again',
  remove: 'removed',
  delete: 'deleted',
  restore: 'brought back',
  edit: 'edited',
  add: 'made',
  pin: 'pinned',
  unpin: 'unpinned',
  feature: 'featured',
  unfeature: 'stopped featuring',
  end: 'ended',
  reopen: 'opened again',
  block: 'blocked',
  unblock: 'unblocked',
  suspend: 'suspended',
  unsuspend: 'ended the suspension of',
  warn: 'warned',
  notify: 'sent a message to',
  ask_update: 'asked for an update from',
  sign_out: 'signed out all phones of',
  settle: 'settled a report about',
  settings: 'changed',
  broadcast: 'wrote to many people:',
};
const THING: Record<string, string> = {
  user: 'an account',
  post: 'a post',
  tournament: 'a tournament',
  record: 'the record of',
  message: 'a private message',
  broadcast: 'a notification',
  ad: 'an ad',
  app: 'App control',
  safety: 'the safety rules',
  bots: 'the bots',
  ads: 'the ad settings',
};
const HREF: Record<string, string> = { app: '/app-control', safety: '/safety', bots: '/bots', ads: '/ads', broadcast: '/notifications', record: '/records', ad: '/ads' };

const hrefOf = (e: LogEntry): string | null =>
  e.target_type === 'user' || e.target_type === 'tournament' ? `/${e.target_type}s/${e.target_id}` : (HREF[e.target_type] ?? null);

/** Settings are kept as {"likes_per_min": 50}: "likes per min: 50". */
function noteText(note: string | null): string | null {
  if (!note?.startsWith('{')) return note;
  try {
    const say = (v: unknown) => (typeof v === 'boolean' ? (v ? 'on' : 'off') : v === null || v === '' ? 'empty' : Array.isArray(v) ? v.join(', ') : String(v));
    return Object.entries(JSON.parse(note))
      .map(([k, v]) => `${k.replace(/([A-Z])/g, ' $1').replace(/_/g, ' ').toLowerCase()}: ${say(v)}`)
      .join(', ');
  } catch {
    return note;
  }
}

export default function LogPage() {
  const [kind, setKind] = useState<LogKind>('all');
  const [offset, setOffset] = useState(0);
  const { data, error } = useAdminPage(() => Admin.log(kind, offset, PAGE), [kind, offset]);

  return (
    <>
      <div className="pagehead">
        <div>
          <h1>Activity log</h1>
          <p>Who changed what in this panel. Nothing here can be changed or deleted.</p>
        </div>
      </div>
      {error && <div className="err">{error}</div>}
      <Chips<LogKind>
        value={kind}
        onChange={(k) => {
          setKind(k);
          setOffset(0);
        }}
        items={[
          { value: 'all', label: 'Everything' },
          { value: 'people', label: 'People' },
          { value: 'content', label: 'Posts and tournaments' },
          { value: 'settings', label: 'Settings' },
        ]}
      />
      <div className="panel" style={{ marginTop: 16, paddingBottom: 12 }}>
        {!data && !error && <p className="empty">Loading…</p>}
        {data?.data.length === 0 && <p className="empty">Nothing was done here yet.</p>}
        {data?.data.map((e, i) => {
          const day = fmtDay(e.at);
          const href = hrefOf(e);
          const name = `${e.target_type === 'record' && e.target_name ? 'the record of ' : ''}${e.target_name ?? THING[e.target_type] ?? e.target_type}`;
          const note = noteText(e.note);
          return (
            <div key={e.id}>
              {(i === 0 || fmtDay(data.data[i - 1].at) !== day) && <div className="day">{day}</div>}
              <div className={`event ${e.by ? '' : 'amber'}`}>
                <b>
                  {e.by ?? 'By itself'} {e.action === 'add' && e.note?.startsWith('Added') ? 'added to' : DID[e.action] ?? e.action} {href ? <Link href={href}>{name}</Link> : name}
                </b>
                <span>{fmtTime(e.at)}{note ? `. ${note}` : ''}</span>
              </div>
            </div>
          );
        })}
      </div>
      {data && <Pager offset={offset} limit={PAGE} total={data.meta.total} onMove={setOffset} />}
    </>
  );
}
