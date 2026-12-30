'use client';

import { useEffect, useState } from 'react';
import Link from 'next/link';
import { TournamentCard } from '@/components/FeedCard';
import { Chips, Pager, SearchBox } from '@/components/ui';
import { Tournaments, type TournamentFilter } from '@/lib/tournaments';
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
      {page?.data.length === 0 && <p className="empty">{q ? `No tournament matches "${q}".` : 'No tournaments here.'}</p>}
      <div className="fgrid" style={{ marginTop: 16 }}>
        {page?.data.map((t) => <TournamentCard key={t.id} tournament={t} />)}
      </div>
      {page && <Pager offset={offset} limit={LIMIT} total={page.meta.total} onMove={setOffset} />}
    </>
  );
}
