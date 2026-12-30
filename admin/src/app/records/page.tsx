'use client';

import { useEffect, useState } from 'react';
import Link from 'next/link';
import { Avatar, Chips, Confirm, Kind, Pager, SearchBox } from '@/components/ui';
import { Records, type FlightRecord, type RecordFilter } from '@/lib/admin';
import { fmtCalendar, fmtClock, fmtCount, fmtFlew, fmtTimeIn } from '@/lib/format';
import { useAdminPage } from '@/lib/useAdminPage';

const PAGE = 30;

export default function RecordsPage() {
  const [filter, setFilter] = useState<RecordFilter>('live');
  const [q, setQ] = useState('');
  const [offset, setOffset] = useState(0);
  const [open, setOpen] = useState<string | null>(null);
  const [asking, setAsking] = useState<{ r: FlightRecord; what: 'end' | 'delete' } | null>(null);
  useEffect(() => setOffset(0), [filter, q]);
  const { data, error, said, busy, run } = useAdminPage(() => Records.list(filter, q, offset, PAGE), [filter, q, offset]);
  const counts = data?.meta.counts;

  return (
    <>
      <div className="pagehead">
        <div>
          <h1>Flight records</h1>
          <p>
            Live and finished records from every loft.
            {!!data?.meta.private_count && ` ${fmtCount(data.meta.private_count)} more are private and are not shown here.`}
          </p>
        </div>
        <SearchBox placeholder="Search name or username" onSearch={setQ} />
      </div>
      {error && <div className="err">{error}</div>}
      <Chips<RecordFilter>
        value={filter}
        onChange={setFilter}
        items={[
          { value: 'live', label: 'Live now', count: counts?.live },
          { value: 'finished', label: 'Finished', count: counts?.finished },
          { value: 'people', label: 'People', count: counts?.people },
          { value: 'bots', label: 'Bots', count: counts?.bots },
        ]}
      />
      <div className="panel" style={{ marginTop: 16 }}>
        {!data && !error && <p className="empty">Loading…</p>}
        {data?.data.length === 0 && <p className="empty">{q ? `Nobody matches "${q}".` : filter === 'live' ? 'Nobody is live right now.' : 'No records here.'}</p>}
        {data?.data.map((r) => (
          <div key={r.id} className="recitem">
            <div className="recrow">
              <Avatar name={r.user.display_name} url={r.user.photo_url} />
              <div className="who2">
                <b><Link href={`/users/${r.user.id}`}>{r.user.display_name}</Link></b>
                <span>{fmtCalendar(r.date)}, released {fmtClock(r.fly_time)}</span>
              </div>
              <span className="mid"><Kind bot={r.user.is_bot} /></span>
              <span className="muted num mid">{r.returned} of {r.total_pigeons} home</span>
              <span className={`tag ${r.is_live ? 'ok' : 'grey'}`}>{r.is_live ? 'Live' : 'Finished'}</span>
              <div className="acts">
                <button className="btn ghost sm" aria-expanded={open === r.id} onClick={() => setOpen(open === r.id ? null : r.id)}>{open === r.id ? 'Close' : 'Open'}</button>
                {r.is_live && <button className="btn ghost sm" disabled={busy} onClick={() => setAsking({ r, what: 'end' })}>End live</button>}
                <button className="btn ghost sm redtext" disabled={busy} onClick={() => setAsking({ r, what: 'delete' })}>Delete</button>
              </div>
            </div>
            {open === r.id && (
              <div className="loftbody">
                <p className="muted">
                  {r.returned} of {r.total_pigeons} home{r.average_seconds ? `, average ${fmtFlew(r.average_seconds)}` : ''}. {fmtCount(r.view_count)} views, {fmtCount(r.like_count)} likes.
                </p>
                {r.pigeons.map((p) => (
                  <div key={p.id} className="kv">
                    <b>{p.name}</b>
                    <span className="num">{fmtTimeIn(p.landing_time, r.timezone)}, flew {fmtFlew(p.duration_seconds)}</span>
                  </div>
                ))}
              </div>
            )}
          </div>
        ))}
      </div>
      {data && <Pager offset={offset} limit={PAGE} total={data.meta.total} onMove={setOffset} />}
      {asking && (
        <Confirm
          danger={asking.what === 'delete'}
          title={asking.what === 'end' ? `End ${asking.r.user.display_name}'s live record?` : `Delete ${asking.r.user.display_name}'s record?`}
          text={asking.what === 'end' ? 'It leaves "Live now" and stays on their profile as finished. It cannot go live again.' : 'It disappears from the app, for them too.'}
          button={asking.what === 'end' ? 'End live' : 'Delete record'}
          onClose={() => setAsking(null)}
          onYes={() => {
            const { r, what } = asking;
            setAsking(null);
            void run(() => (what === 'end' ? Records.end(r.id) : Records.remove(r.id)), what === 'end' ? 'It is finished' : 'Deleted');
          }}
        />
      )}
      {said && <div className="said" role="status">{said}</div>}
    </>
  );
}
