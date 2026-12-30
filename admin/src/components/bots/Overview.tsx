'use client';

import { useEffect, useRef, useState } from 'react';
import Link from 'next/link';
import { Cover } from '@/components/ui';
import type { BotMetric, Overview as Data } from '@/lib/bots';
import { fmtCount } from '@/lib/format';
import { PHASE, Tournaments, type TournamentRow } from '@/lib/tournaments';

const METRICS: { value: BotMetric; label: string }[] = [
  { value: 'posts', label: 'Posts' },
  { value: 'likes', label: 'Likes' },
  { value: 'views', label: 'Views' },
  { value: 'follows', label: 'New follows' },
];
const hourName = (h: number) => `${h % 12 || 12} ${h < 12 ? 'am' : 'pm'}`;

export default function Overview({ data, busy, onSource, onPick }: { data: Data; busy: boolean; onSource: (s: 'schedule' | 'manual') => void; onPick: () => void }) {
  const [metric, setMetric] = useState<BotMetric>('likes');
  // On a phone the day is wider than the screen: begin at the hours just gone.
  const scroller = useRef<HTMLDivElement>(null);
  useEffect(() => {
    const el = scroller.current;
    if (el) el.scrollLeft = ((data.now_hour + 2) / 24) * el.scrollWidth - el.clientWidth;
  }, [data.now_hour]);

  const label = METRICS.find((m) => m.value === metric)!.label;
  const bars = data.hours[metric];
  const top = Math.max(...bars, 1);
  const quiet = data.hours_so_far - data.worked_hours;

  return (
    <>
      <div className="panel">
        <div className="metrics">
          {METRICS.map((m) => (
            <button key={m.value} type="button" aria-pressed={metric === m.value} className={metric === m.value ? 'on' : ''} onClick={() => setMetric(m.value)}>
              <span>{m.label}</span>
              <b className="num">{fmtCount(data.today[m.value])}</b>
            </button>
          ))}
        </div>
        <div className="chart">
          <div className="chart-head">
            <b>{label} today, hour by hour</b>
            <span>Pakistan time <i /> Active <i className="quiet" /> No activity</span>
          </div>
          <div className="hourscroll" ref={scroller}>
            <div className="hours">
              {bars.map((n, h) => {
                const kind = h > data.now_hour ? 'later' : n === 0 ? 'quiet' : '';
                return (
                  <div key={h} className={`${kind} ${h === data.now_hour ? 'now' : ''}`} title={h > data.now_hour ? hourName(h) : `${hourName(h)}: ${fmtCount(n)}`}>
                    {n > 0 && <em>{fmtCount(n)}</em>}
                    {n > 0 && <i style={{ height: `${Math.max((n / top) * 82, 3)}%` }} />}
                  </div>
                );
              })}
            </div>
            <div className="hours-axis">
              {bars.map((_, h) => <span key={h} className={h === data.now_hour ? 'now' : ''}>{h === data.now_hour ? 'now' : h % 3 === 0 && Math.abs(h - data.now_hour) > 1 ? hourName(h) : ''}</span>)}
            </div>
          </div>
          {data.enabled && quiet > 1 && (
            <p className="hintbox"><b>Bots worked in {data.worked_hours} of the last {data.hours_so_far} hours.</b> The server was probably asleep the rest of the time.</p>
          )}
          {!data.enabled && <p className="hintbox"><b>The bots are stopped.</b> Turn them on at the top.</p>}
        </div>
      </div>
      <div className="cols">
        <BotTournaments />
        <div className="stack">
          <div className="panel padded">
            <h2>Made today</h2>
            <Goal label="Tournaments" made={data.today.tournaments} of={data.per_day.tournaments} />
            <Goal label="Flight records" made={data.today.records} of={data.per_day.records} />
            <Link href="/records" className="livebox"><b className="num">{data.live_records_now}</b> {data.live_records_now === 1 ? 'record is' : 'records are'} live in the app right now</Link>
          </div>
          <div className="panel padded">
            <h2>Which bots are awake</h2>
            <p className="muted">Each bot keeps its own hours, or you pick them yourself.</p>
            <div className="seg wide">
              <button type="button" className={data.active_source === 'schedule' ? 'on' : ''} disabled={busy} onClick={() => onSource('schedule')}>By their hours</button>
              <button type="button" className={data.active_source === 'manual' ? 'on' : ''} disabled={busy} onClick={() => onSource('manual')}>I pick</button>
            </div>
            {data.active_source === 'manual' && (
              <p className="fieldhint">{data.awake_now ? `${data.awake_now} picked. ` : 'Nobody is picked, so no bot works. '}<button type="button" className="linkbtn" onClick={onPick}>Pick the bots</button></p>
            )}
          </div>
        </div>
      </div>
    </>
  );
}

function Goal({ label, made, of }: { label: string; made: number; of: number }) {
  return (
    <div className="goal">
      <div><b>{label}</b><span className="num">{made} of {of}</span></div>
      <div className="track"><i style={{ width: `${of ? Math.min((made / of) * 100, 100) : 0}%` }} /></div>
    </div>
  );
}

function BotTournaments() {
  const [rows, setRows] = useState<TournamentRow[] | null>(null);
  const [total, setTotal] = useState(0);
  useEffect(() => {
    Tournaments.list({ filter: 'bots', q: '', offset: 0, limit: 6 }).then(
      (p) => {
        setRows(p.data);
        setTotal(p.meta.total);
      },
      () => setRows([]),
    );
  }, []);
  return (
    <div className="panel">
      <div className="panel-head">
        <h2>Tournaments</h2>
        <Link href="/tournaments" className="linkbtn">See all {fmtCount(total)}</Link>
      </div>
      {rows?.length === 0 && <p className="empty">The bots have not made a tournament yet.</p>}
      {rows?.map((t) => (
        <Link key={t.id} href={`/tournaments/${t.id}`} className="racerow">
          <Cover url={t.cover_url} />
          <div className="who2">
            <b>{t.title}</b>
            <span>{t.phase === 'upcoming' ? `${t.lofts} joined so far` : `${t.lofts} lofts, ${t.pigeon_count} pigeons each`}</span>
          </div>
          <div className="race-days" aria-hidden>
            {Array.from({ length: t.num_days }, (_, i) => <i key={i} className={i < t.days_flown ? (i === t.days_flown - 1 && t.phase !== 'completed' ? 'now' : 'done') : ''} />)}
          </div>
          <span className={`tag ${PHASE[t.phase].tone}`}>{t.phase === 'live' || t.phase === 'day_break' ? `Day ${t.days_flown} of ${t.num_days}` : PHASE[t.phase].label}</span>
        </Link>
      ))}
    </div>
  );
}
