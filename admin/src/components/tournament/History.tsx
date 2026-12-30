'use client';

import { useState } from 'react';
import { fmtDay, fmtFlew, fmtTimeIn } from '@/lib/format';
import type { HistoryEntry, Tournament } from '@/lib/tournaments';
import { Avatar, Icon, type IconName } from '../ui';

const FIRST = 6;

const SAY: Record<string, { text: string; icon: IconName; amber?: boolean }> = {
  created: { text: 'The tournament was created', icon: 'tournaments' },
  landing_changed: { text: 'The organizer changed a landing', icon: 'safety', amber: true },
  landing_deleted: { text: 'The organizer deleted a landing', icon: 'safety', amber: true },
  admin_edit: { text: 'Edited by admin', icon: 'log' },
  admin_add: { text: 'Added by admin', icon: 'log' },
  admin_remove: { text: 'Removed by admin', icon: 'log' },
  admin_delete: { text: 'Deleted by admin', icon: 'log' },
  admin_restore: { text: 'Brought back by admin', icon: 'log' },
  admin_feature: { text: 'Featured by admin', icon: 'log' },
  admin_unfeature: { text: 'Not featured any more', icon: 'log' },
  admin_hide: { text: 'Hidden by admin', icon: 'log' },
  admin_show: { text: 'Shown again by admin', icon: 'log' },
  admin_end: { text: 'Ended by admin', icon: 'log' },
  admin_reopen: { text: 'Opened again by admin', icon: 'log' },
  admin_settle: { text: 'Safety case decided by admin', icon: 'log' },
};

/** Lofts that joined on the same day become one entry. */
type Entry = HistoryEntry & { day: string; joined?: string[] };

function toEntries(t: Tournament): Entry[] {
  const list: Entry[] = [];
  // A loft an admin added is already told by the admin's own entry.
  const byAdmin = new Set(t.history.filter((h) => h.type === 'admin_add').map((h) => h.text));
  for (const h of t.history) {
    if (h.type === 'joined' && byAdmin.has(`Added the loft ${h.text}`)) continue;
    const day = fmtDay(h.at, t.timezone);
    const same = h.type === 'joined' ? list.find((e) => e.joined && e.day === day) : undefined;
    if (same) same.joined!.push(h.text ?? 'A loft');
    else list.push({ ...h, day, ...(h.type === 'joined' && { joined: [h.text ?? 'A loft'] }) });
  }
  return list;
}

function LoftDay({ entry, t }: { entry: Entry; t: Tournament }) {
  const l = entry.loft_day!;
  const n = l.pigeons.length;
  const who = t.pigeon_count === 1 && n === 1 ? 'Its pigeon' : n === t.pigeon_count ? `All ${n} pigeons` : `${n} of ${t.pigeon_count} pigeons`;
  const flew = fmtFlew(l.total_seconds).replace(' ', '\u00a0');
  return (
    <details>
      <summary className="hist-row">
        <Avatar name={l.name} url={l.photo_url} size={38} />
        <div>
          <b>{l.name}{l.is_removed ? ' (removed)' : ''}</b>
          <span>{who} came home{l.day_number ? ` on day ${l.day_number}` : ''}. {n === 1 ? 'It' : 'Together they'} flew {flew}.</span>
          <em className="more">Show the pigeons</em>
          <em className="less">Close</em>
        </div>
        <time dateTime={entry.at}>{fmtTimeIn(entry.at, t.timezone)}</time>
      </summary>
      <div className="birds">
        <div className="head"><span>Pigeon</span><span>Came home</span><span>Flew</span></div>
        {l.pigeons.map((p, i) => (
          <div key={i}>
            <b>{p.name}</b>
            <span className="num">{fmtTimeIn(p.landing_time, t.timezone)}</span>
            <span className="num">{fmtFlew(p.duration_seconds)}</span>
          </div>
        ))}
      </div>
    </details>
  );
}

/** What happened in the tournament, newest first, in words anyone understands. */
export default function History({ t }: { t: Tournament }) {
  const [all, setAll] = useState(false);
  const entries = toEntries(t);
  const shown = all ? entries : entries.slice(0, FIRST);
  return (
    <div className="panel">
      <h2>What happened</h2>
      <div className="hist">
        {shown.map((e, i) => {
          const say = e.joined
            ? { text: e.joined.length === 1 ? `${e.joined[0]} joined` : `${e.joined.length} lofts joined`, icon: 'users' as const, amber: false }
            : (SAY[e.type] ?? { text: e.type.replace(/^admin_/, 'Admin: ').replace(/_/g, ' '), icon: 'log' as const });
          // An admin's note says exactly what was done, so it is the title.
          const noted = e.type.startsWith('admin_') && !!e.text;
          const title = noted ? e.text : say.text;
          const more = e.joined ? (e.joined.length > 1 ? e.joined.join(', ') : null) : noted ? 'By admin' : e.text;
          return (
            <div key={i}>
              {shown[i - 1]?.day !== e.day && <div className="day">{e.day}</div>}
              {e.loft_day ? (
                <LoftDay entry={e} t={t} />
              ) : (
                <div className="hist-row">
                  <span className={`hist-ic ${say.amber ? 'amber' : ''}`}><Icon name={say.icon} /></span>
                  <div>
                    <b>{title}</b>
                    {more && <span>{more}</span>}
                  </div>
                  <time dateTime={e.at}>{fmtTimeIn(e.at, t.timezone)}</time>
                </div>
              )}
            </div>
          );
        })}
      </div>
      {entries.length > FIRST && (
        <div className="listfoot">
          <button className="btn ghost sm" onClick={() => setAll(!all)}>{all ? 'Show less' : `Show all ${entries.length}`}</button>
        </div>
      )}
    </div>
  );
}
