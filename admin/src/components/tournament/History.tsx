'use client';

import { useState } from 'react';
import { fmtDay, fmtTimeIn } from '@/lib/format';
import type { HistoryEntry, Tournament } from '@/lib/tournaments';
import { Icon, type IconName } from '../ui';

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

/** Lofts that joined on the same day become one entry, and so do the landings of a flying day. */
type Entry = Omit<HistoryEntry, 'loft_day'> & { day: string; joined?: string[]; flown?: { title: string; lofts: string } };

/** The results have the details; here a flying day is one line. */
function flownDay(t: Tournament, dayNumber: number | null): Entry['flown'] {
  const id = t.days.find((d) => d.day_number === dayNumber)?.id;
  const lofts = t.participants.flatMap((p) => p.days.filter((d) => d.day_id === id).map((d) => ({ name: p.name, landed: d.landed })));
  const n = lofts.reduce((sum, l) => sum + l.landed, 0);
  if (!n) return undefined;
  return { title: `Day ${dayNumber}: ${n} ${n === 1 ? 'pigeon' : 'pigeons'} came home`, lofts: lofts.map((l) => `${l.name} ${l.landed}`).join(', ') };
}

function toEntries(t: Tournament): Entry[] {
  const list: Entry[] = [];
  // A loft an admin added is already told by the admin's own entry.
  const byAdmin = new Set(t.history.filter((h) => h.type === 'admin_add').map((h) => h.text));
  for (const h of t.history) {
    if (h.type === 'joined' && byAdmin.has(`Added the loft ${h.text}`)) continue;
    const day = fmtDay(h.at, t.timezone);
    if (h.loft_day) {
      const flown = flownDay(t, h.loft_day.day_number);
      if (flown && !list.some((e) => e.flown?.title === flown.title)) list.push({ type: h.type, at: h.at, text: null, day, flown });
      continue;
    }
    const same = h.type === 'joined' ? list.find((e) => e.joined && e.day === day) : undefined;
    if (same) same.joined!.push(h.text ?? 'A loft');
    else list.push({ type: h.type, at: h.at, text: h.text, day, ...(h.type === 'joined' && { joined: [h.text ?? 'A loft'] }) });
  }
  return list;
}

/** What happened in the tournament, newest first, in words anyone understands. */
export default function History({ t }: { t: Tournament }) {
  const [all, setAll] = useState(false);
  const entries = toEntries(t);
  const shown = all ? entries : entries.slice(0, FIRST);
  return (
    <div className="panel">
      <h2>History</h2>
      <div className="hist">
        {shown.map((e, i) => {
          const say = e.flown
            ? { text: e.flown.title, icon: 'records' as const, amber: false }
            : e.joined
            ? { text: e.joined.length === 1 ? `${e.joined[0]} joined` : `${e.joined.length} lofts joined`, icon: 'users' as const, amber: false }
            : (SAY[e.type] ?? { text: e.type.replace(/^admin_/, 'Admin: ').replace(/_/g, ' '), icon: 'log' as const });
          // An admin's note says exactly what was done, so it is the title.
          const noted = e.type.startsWith('admin_') && !!e.text;
          const title = noted ? e.text : say.text;
          const more = e.joined ? (e.joined.length > 1 ? e.joined.join(', ') : null) : noted ? 'By admin' : (e.flown?.lofts ?? e.text);
          return (
            <div key={i}>
              {shown[i - 1]?.day !== e.day && <div className="day">{e.day}</div>}
              <div className="hist-row">
                <time dateTime={e.at}>{fmtTimeIn(e.at, t.timezone)}</time>
                <span className={`hist-ic ${say.amber ? 'amber' : ''}`}><Icon name={say.icon} /></span>
                <div>
                  <b>{title}</b>
                  {more && <span>{more}</span>}
                </div>
              </div>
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
