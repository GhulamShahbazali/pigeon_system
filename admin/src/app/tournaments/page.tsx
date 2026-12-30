'use client';

import { useEffect, useState } from 'react';
import Link from 'next/link';
import { Chips, Cover, Pager, SearchBox } from '@/components/ui';
import { fmtCalendar } from '@/lib/format';
import { PHASE, Tournaments, type TournamentFilter, type TournamentRow } from '@/lib/tournaments';
import { useAdminPage } from '@/lib/useAdminPage';

const LIMIT = 30;
const FILTERS: { value: TournamentFilter; label: string }[] = [
  { value: 'all', label: 'All' },
  { value: 'people', label: 'People' },
  { value: 'bots', label: 'Bots' },
  { value: 'running', label: 'Running' },
  { value: 'coming', label: 'Coming' },
  { value: 'finished', label: 'Finished' },
  { value: 'deleted', label: 'Deleted' },
];

function when(t: TournamentRow): string {
  const lofts = `${t.lofts} ${t.lofts === 1 ? 'loft' : 'lofts'}, ${t.pigeon_count} pigeons each`;
  if (t.phase === 'upcoming') return `${lofts}. Starts ${fmtCalendar(t.start_date)}`;
  if (t.phase === 'completed') return `${lofts}. ${t.num_days} days`;
  return `${lofts}. Day ${t.days_flown} of ${t.num_days}`;
}

export default function TournamentsPage() {
  const [filter, setFilter] = useState<TournamentFilter>('all');
  const [q, setQ] = useState('');
  const [offset, setOffset] = useState(0);
  useEffect(() => setOffset(0), [filter, q]);
  const { data: page, error } = useAdminPage(() => Tournaments.list({ filter, q, offset, limit: LIMIT }), [filter, q, offset]);

  return (
    <>
      <div className="pagehead">
        <div>
          <h1>Tournaments</h1>
          <p>Open any of them to correct results, change the dates or take it down.</p>
        </div>
        <div className="acts">
          <SearchBox placeholder="Search name or organizer" onSearch={setQ} />
          <Link href="/tournaments/new" className="btn sm">New tournament</Link>
        </div>
      </div>
      <Chips items={FILTERS.map((f) => ({ ...f, count: page?.meta.counts[f.value] }))} value={filter} onChange={setFilter} />
      {error && <div className="err" style={{ marginTop: 14 }}>{error}</div>}
      {!page && !error && <p className="muted" style={{ marginTop: 18 }}>Loading…</p>}
      {page && (
        <div className="panel" style={{ marginTop: 16 }}>
          {page.data.map((t) => (
            <Link key={t.id} href={`/tournaments/${t.id}`} className="tourrow">
              <Cover url={t.cover_url} />
              <div className="who2">
                <b>{t.title}</b>
                <span>{when(t)}</span>
              </div>
              <span className="muted mid">{t.organizer.display_name}{t.organizer.is_bot ? ', bot' : ''}</span>
              <span className="mid">{t.is_hidden ? <span className="tag amber">Hidden</span> : t.is_featured && <span className="tag blue">Featured</span>}</span>
              <span className={`tag ${t.is_deleted ? 'bad' : PHASE[t.phase].tone}`}>{t.is_deleted ? 'Deleted' : PHASE[t.phase].label}</span>
            </Link>
          ))}
          {page.data.length === 0 && <p className="empty">{q ? `No tournament matches "${q}".` : 'No tournaments here.'}</p>}
        </div>
      )}
      {page && <Pager offset={offset} limit={LIMIT} total={page.meta.total} onMove={setOffset} />}
    </>
  );
}
