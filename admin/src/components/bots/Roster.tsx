'use client';

import { useEffect, useState } from 'react';
import Link from 'next/link';
import { Avatar, Pager, SearchBox } from '@/components/ui';
import { Bots, type RosterItem } from '@/lib/bots';
import { fmtCount } from '@/lib/format';
import { useAdminPage } from '@/lib/useAdminPage';

const PAGE = 50;
/** The hours are kept in UTC; Pakistan is 5 ahead and has no summer time. */
const PK = 5;
const hourName = (h: number) => `${h % 12 || 12} ${h < 12 ? 'AM' : 'PM'}`;

/** One or two pieces of the day, in percent: a night window goes over midnight. */
function windows(b: RosterItem): { left: number; width: number }[] {
  const { active_start_hour: s, active_end_hour: e } = b;
  if (s === null || e === null || s === e) return [{ left: 0, width: 100 }];
  const from = (s + PK) % 24;
  const to = (e + PK) % 24;
  const pieces = from < to ? [[from, to]] : [[from, 24], [0, to]];
  return pieces.filter(([x, y]) => y > x).map(([x, y]) => ({ left: (x / 24) * 100, width: ((y - x) / 24) * 100 }));
}
const hoursText = (b: RosterItem) =>
  b.active_start_hour === null || b.active_end_hour === null || b.active_start_hour === b.active_end_hour
    ? 'All day'
    : `${hourName((b.active_start_hour + PK) % 24)} to ${hourName((b.active_end_hour + PK) % 24)}`;

export default function Roster({ onPicked }: { onPicked: () => void }) {
  const [q, setQ] = useState('');
  const [offset, setOffset] = useState(0);
  const [picked, setPicked] = useState<Set<string> | null>(null);
  const [failed, setFailed] = useState<string | null>(null);
  useEffect(() => setOffset(0), [q]);
  const { data, error } = useAdminPage(() => Bots.roster(q, offset, PAGE), [q, offset]);
  useEffect(() => {
    Promise.all([Bots.source(), Bots.picked()]).then(([s, ids]) => setPicked(s.source === 'manual' ? new Set(ids) : null), (e) => setFailed(e.message));
  }, []);

  async function save(next: Set<string>) {
    const before = picked;
    setPicked(next);
    try {
      await Bots.pick([...next]);
      setFailed(null);
      onPicked();
    } catch (e: any) {
      setPicked(before);
      setFailed(e?.message ?? 'It was not saved. Try again.');
    }
  }
  const flip = (id: string) => {
    const next = new Set(picked);
    if (!next.delete(id)) next.add(id);
    void save(next);
  };
  const nowAt = ((new Date().getUTCHours() + PK + new Date().getUTCMinutes() / 60) % 24) / 24;

  return (
    <>
      <div className="barline">
        <SearchBox placeholder="Search name or city" onSearch={setQ} />
        {picked && (
          <div className="acts">
            <span className="muted">{picked.size} picked</span>
            <button className="btn ghost sm" onClick={() => void save(new Set([...picked, ...(data?.data ?? []).map((b) => b.id)]))}>Pick all on this page</button>
            <button className="btn ghost sm" disabled={!picked.size} onClick={() => void save(new Set())}>Pick nobody</button>
          </div>
        )}
      </div>
      {(error || failed) && <div className="err">{error ?? failed}</div>}
      <div className="panel">
        <div className="panel-head">
          <h2>{picked ? 'The ones you pick are awake' : 'Who is awake, and when'}</h2>
          <span className="muted">Pakistan time. The line marks now.</span>
        </div>
        {!data && !error && <p className="empty">Loading…</p>}
        {data?.data.length === 0 && <p className="empty">{q ? `No bot matches "${q}".` : 'There are no bots yet.'}</p>}
        {data?.data.map((b) => {
          const awake = picked ? picked.has(b.id) : b.awake_now;
          return (
            <div key={b.id} className="botrow">
              <Avatar name={b.display_name} url={b.photo_url} size={36} />
              <div className="who2">
                <b><Link href={`/users/${b.id}`}>{b.display_name}</Link></b>
                <span>{[b.city, `${fmtCount(b.follower_count)} followers`].filter(Boolean).join(', ')}</span>
              </div>
              <div className="window" title={hoursText(b)}>
                {windows(b).map((w) => <i key={w.left} className={b.awake_now ? 'on' : ''} style={{ left: `${w.left}%`, width: `${w.width}%` }} />)}
                <u style={{ left: `${nowAt * 100}%` }} />
              </div>
              <span className="muted mid">{hoursText(b)}</span>
              {picked ? (
                <button type="button" className={`btn sm ${awake ? '' : 'ghost'}`} aria-pressed={awake} onClick={() => flip(b.id)}>{awake ? 'Picked' : 'Pick'}</button>
              ) : (
                <span className={`tag ${awake ? 'ok' : 'grey'}`}>{awake ? 'Awake' : 'Asleep'}</span>
              )}
            </div>
          );
        })}
      </div>
      {data && <Pager offset={offset} limit={PAGE} total={data.meta.total} onMove={setOffset} />}
    </>
  );
}
