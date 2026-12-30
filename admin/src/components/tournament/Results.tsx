'use client';

import { Fragment, useEffect, useState } from 'react';
import { fmtCalendar, fmtFlew, fmtTimeIn } from '@/lib/format';
import { lateText, Tournaments, type Landing, type Loft, type Tournament } from '@/lib/tournaments';
import { Avatar, Chips } from '../ui';

type Day = Tournament['days'][number];

interface Props {
  t: Tournament;
  busy: boolean;
  /** The day shown; none = the whole tournament. */
  day?: Day;
  onDay: (dayId: string) => void;
  onAddLoft: () => void;
  onLoft: (loft: Loft) => void;
  onRemoveLoft: (loft: Loft) => void;
  onLanding: (loft: Loft, landing?: Landing) => void;
  onDeleteLanding: (loft: Loft, landing: Landing) => void;
}

const pigeons = (n: number) => `${n} ${n === 1 ? 'pigeon' : 'pigeons'}`;
const place = (loft: Loft) => [loft.address, loft.phone ?? loft.contact_no].filter(Boolean).join(', ');
/** The days added up, so the total is always what the table shows. */
const total = (loft: Loft) => loft.days.reduce((sum, d) => ({ seconds: sum.seconds + d.total_seconds, landed: sum.landed + d.landed }), { seconds: 0, landed: 0 });
const LoftNumber = ({ loft }: { loft: Loft }) => <span className="tag blue">Loft no. {loft.loft_number}</span>;
const ranked = (lofts: Loft[], seconds: (loft: Loft) => number) => [...lofts].sort((a, b) => seconds(b) - seconds(a));

/** Who is first, in one sentence. */
function leader(t: Tournament): string {
  const [first, second] = ranked(t.participants, (p) => total(p).seconds).map((p) => ({ name: p.name, ...total(p) }));
  if (!first?.landed) return t.phase === 'upcoming' ? 'The tournament has not started.' : 'No pigeon has come home yet.';
  const time = fmtFlew(first.seconds);
  const over = t.phase === 'completed';
  if (second?.seconds === first.seconds) return `${first.name} and ${second.name} ${over ? 'share first place' : 'are level'} with ${time}.`;
  return `${first.name} ${over ? 'won' : 'is first so far'} with ${time}.`;
}

export default function Results(p: Props) {
  const { t, day, onDay } = p;
  const [openLoft, setOpenLoft] = useState<string | null>(null);
  const goTo = (dayId: string, loftId: string | null) => {
    setOpenLoft(loftId);
    onDay(dayId);
  };
  return (
    <div className="panel results">
      <h2>Results</h2>
      <p className="lead"><b>{leader(t)}</b> All flying time is added up, and the longest total is first.</p>
      <div className="daychips">
        <Chips
          items={[
            { value: 'all', label: 'All days' },
            ...t.days.map((d) => ({ value: d.id, label: `Day ${d.day_number}, ${d.state === 'today' ? 'today' : fmtCalendar(d.date)}` })),
          ]}
          value={day?.id ?? 'all'}
          onChange={(id) => goTo(id, null)}
        />
      </div>
      {t.participants.length === 0 ? (
        <p className="empty">No lofts yet.</p>
      ) : !day ? (
        <AllDays {...p} onCell={goTo} />
      ) : day.state === 'coming' ? (
        <p className="empty">Day {day.day_number} is on {fmtCalendar(day.date, true)}. It has not started.</p>
      ) : (
        <OneDay key={day.id} {...p} day={day} openLoft={openLoft} setOpenLoft={setOpenLoft} />
      )}
      {!t.is_deleted && (
        <div className="listfoot">
          <button className="btn ghost sm" onClick={p.onAddLoft}>Add a loft</button>
        </div>
      )}
    </div>
  );
}

/** One row for a loft, one column for a day; opening a loft lists the pigeons of all its days. */
function AllDays({ t, busy, onCell, onLoft, onRemoveLoft }: Props & { onCell: (dayId: string, loftId: string) => void }) {
  const lofts = ranked(t.participants, (l) => total(l).seconds);
  const flown = lofts.filter((l) => l.days.length > 0);
  const [open, setOpen] = useState<string[]>(() => flown.slice(0, 1).map((l) => l.id));
  const [landings, setLandings] = useState<{ of: Tournament; days: Record<string, Landing[]> }>({ of: t, days: {} });
  const [failed, setFailed] = useState(false);
  // What was read before the tournament changed is old.
  const read = landings.of === t ? landings.days : {};
  const wanted = [...new Set(flown.filter((l) => open.includes(l.id)).flatMap((l) => l.days.map((d) => d.day_id)))].filter((id) => !read[id]).join();
  useEffect(() => {
    if (!wanted) return;
    let here = true;
    const ids = wanted.split(',');
    Promise.all(ids.map((id) => Tournaments.day(t.id, id)))
      .then((lists) => {
        if (!here) return;
        const got = Object.fromEntries(ids.map((id, i) => [id, lists[i]]));
        setFailed(false);
        setLandings((was) => ({ of: t, days: { ...(was.of === t ? was.days : {}), ...got } }));
      })
      .catch(() => here && setFailed(true));
    return () => {
      here = false;
    };
  }, [t, wanted]);
  const allOpen = flown.every((l) => open.includes(l.id));
  const columns = t.days.length + (t.is_deleted ? 2 : 3);

  return (
    <>
      {flown.length > 1 && (
        <div className="openall">
          <button type="button" className="btn ghost sm" onClick={() => setOpen(allOpen ? [] : flown.map((l) => l.id))}>
            {allOpen ? 'Close all' : "Show everyone's pigeons"}
          </button>
        </div>
      )}
      <div className="scorebox">
        <table className="score">
          <thead>
            <tr>
              <th><div className="score-loft"><span>Place</span><span>Loft</span></div></th>
              <th>Total time</th>
              {t.days.map((d) => (
                <th key={d.id}>Day {d.day_number}<small>{d.state === 'today' ? 'Today' : fmtCalendar(d.date)}</small></th>
              ))}
              {!t.is_deleted && <th aria-label="Change" />}
            </tr>
          </thead>
          <tbody>
            {lofts.map((l, i) => {
              const sum = total(l);
              const isOpen = open.includes(l.id) && l.days.length > 0;
              return (
              <Fragment key={l.id}>
              <tr className={isOpen ? 'open' : ''}>
                <th scope="row">
                  <div className="score-loft">
                    <span className="num">{i + 1}</span>
                    <Avatar name={l.name} url={l.photo_url} size={36} />
                    <div>
                      <b>{l.name}</b> <LoftNumber loft={l} />
                      <small>{place(l)}</small>
                      {l.days.length > 0 && (
                        <button type="button" className="linkbtn" aria-expanded={isOpen} onClick={() => setOpen(isOpen ? open.filter((x) => x !== l.id) : [...open, l.id])}>
                          {isOpen ? 'Close' : 'Show pigeons'}
                        </button>
                      )}
                    </div>
                  </div>
                </th>
                <td className="total">{sum.landed ? <><b className="num">{fmtFlew(sum.seconds)}</b><small>{pigeons(sum.landed)}</small></> : <small>No pigeon</small>}</td>
                {t.days.map((d) => {
                  const r = l.days.find((x) => x.day_id === d.id);
                  if (!r) return <td key={d.id}><small>{d.state === 'coming' ? 'Not started' : d.state === 'today' ? 'None yet' : 'No pigeon'}</small></td>;
                  return (
                    <td key={d.id}>
                      <button type="button" className={r.to_check ? 'amber' : ''} onClick={() => onCell(d.id, l.id)} aria-label={`${l.name}, day ${d.day_number}: ${fmtFlew(r.total_seconds)}, ${pigeons(r.landed)}. Change them`}>
                        <b className="num">{fmtFlew(r.total_seconds)}</b>
                        <small>{pigeons(r.landed)}</small>
                        {r.to_check > 0 && <small>{r.to_check} to check</small>}
                      </button>
                    </td>
                  );
                })}
                {!t.is_deleted && (
                  <td className="change">
                    <button type="button" className="btn ghost sm" onClick={() => onLoft(l)}>Edit</button>
                    <button type="button" className="btn ghost sm redtext" disabled={busy} onClick={() => onRemoveLoft(l)}>Remove</button>
                  </td>
                )}
              </tr>
              {isOpen && (
                <tr className="daysrow">
                  <td colSpan={columns}>
                    <div className="daycards">
                      {t.days.filter((d) => d.state !== 'coming').map((d) => (
                        <DayCard key={d.id} t={t} day={d} loft={l} failed={failed} landings={read[d.id]} onEdit={() => onCell(d.id, l.id)} />
                      ))}
                    </div>
                  </td>
                </tr>
              )}
              </Fragment>
              );
            })}
          </tbody>
        </table>
      </div>
      {t.has_results && <p className="tip">Click a day's time to change or add a pigeon.<span> Swipe the table sideways for the other days.</span></p>}
    </>
  );
}

/** The pigeons of one loft on one day, first home first. */
function DayCard({ t, day, loft, landings, failed, onEdit }: { t: Tournament; day: Day; loft: Loft; landings?: Landing[]; failed: boolean; onEdit: () => void }) {
  const r = loft.days.find((d) => d.day_id === day.id);
  const own = landings?.filter((x) => x.participant_id === loft.id).sort((a, b) => a.landing_time.localeCompare(b.landing_time));
  return (
    <div className="daycard">
      <div className="daycard-top">
        <b>Day {day.day_number}<small>{day.state === 'today' ? 'Today' : fmtCalendar(day.date)}</small></b>
        {r && <b className="num">{fmtFlew(r.total_seconds)}<small>{r.landed} of {t.pigeon_count} home</small></b>}
      </div>
      {!r && <p>{day.state === 'today' ? 'No pigeon home yet.' : 'No pigeon came home.'}</p>}
      {r && !own && <p>{failed ? 'The pigeons did not load. Close and open again.' : 'Loading…'}</p>}
      {!!own?.length && (
        <>
          <div className="bird head"><span>Pigeon</span><span>Came home</span><span>Flew for</span></div>
          {own.map((x) => (
            <div key={x.id} className={`bird ${x.minutes_late > 0 || x.changed_from ? 'amber' : ''}`}>
              <div>
                <b>{x.pigeon_name}</b>
                {x.changed_from && <small>Was {fmtTimeIn(x.changed_from, t.timezone)}</small>}
                {x.minutes_late > 0 && <small>Entered {lateText(x.minutes_late)} late</small>}
              </div>
              <span className="num">{fmtTimeIn(x.landing_time, t.timezone)}</span>
              <span className="num">{fmtFlew(x.duration_seconds)}</span>
            </div>
          ))}
        </>
      )}
      {r && !t.is_deleted && <button type="button" className="linkbtn" onClick={onEdit}>Change or add a pigeon</button>}
    </div>
  );
}

/** The lofts of one day; opening one lists its pigeons. */
function OneDay({ t, day, busy, openLoft, setOpenLoft, onLanding, onDeleteLanding }: Props & { day: Day; openLoft: string | null; setOpenLoft: (id: string | null) => void }) {
  const [landings, setLandings] = useState<Landing[] | null>(null);
  const [failed, setFailed] = useState(false);
  useEffect(() => {
    let here = true;
    Tournaments.day(t.id, day.id)
      .then((l) => here && (setLandings(l), setFailed(false)))
      .catch(() => here && setFailed(true));
    return () => {
      here = false;
    };
    // [t] is new after every change, so the day is read again.
  }, [t, day]);
  const of = (l: Loft) => l.days.find((d) => d.day_id === day.id);

  return (
    <>
      {ranked(t.participants, (l) => of(l)?.total_seconds ?? 0).map((l, i) => {
        const r = of(l);
        const isOpen = openLoft === l.id;
        const own = landings?.filter((x) => x.participant_id === l.id).sort((a, b) => a.landing_time.localeCompare(b.landing_time));
        return (
          <div key={l.id} className="loft">
            <button type="button" className="loftrow" aria-expanded={isOpen} onClick={() => setOpenLoft(isOpen ? null : l.id)}>
              <span className="muted num">{i + 1}</span>
              <Avatar name={l.name} url={l.photo_url} size={36} />
              <span className="who2">
                <b>{l.name}</b>
                <LoftNumber loft={l} />
                <span>{r ? `${r.landed} of ${pigeons(t.pigeon_count)} came home` : day.state === 'today' ? 'No pigeon home yet' : 'No pigeon came home'}</span>
              </span>
              <span className="mid">{!!r?.to_check && <span className="tag amber">{r.to_check} to check</span>}</span>
              <span className="loft-time">{r && <><b className="num">{fmtFlew(r.total_seconds)}</b><small>total time</small></>}</span>
              <span className="loft-open">{isOpen ? 'Close' : 'Open'}</span>
            </button>
            {isOpen && (
              <div className="loftbody">
                {failed && <p className="muted">The pigeons did not load. Open the day again.</p>}
                {!failed && !own && <p className="muted">Loading…</p>}
                {!!own?.length && (
                  <div className="landing head"><span>Pigeon</span><span>Came home</span><span>Flew for</span><span className="wide">Entered at</span></div>
                )}
                {own?.map((x) => (
                  <div key={x.id} className="landing">
                    <b>{x.pigeon_name}</b>
                    <span className="num">{fmtTimeIn(x.landing_time, t.timezone)}</span>
                    <span className="num">{fmtFlew(x.duration_seconds)}</span>
                    <span className="num wide">{fmtTimeIn(x.written_at, t.timezone)}</span>
                    <div className="tags">
                      {x.minutes_late > 0 && <span className="tag amber">Entered {lateText(x.minutes_late)} late</span>}
                      {x.changed_from && <span className="tag bad">Was {fmtTimeIn(x.changed_from, t.timezone)}</span>}
                      {x.by_admin && <span className="tag blue">By admin</span>}
                    </div>
                    {!t.is_deleted && (
                      <div className="acts">
                        <button className="btn ghost sm" onClick={() => onLanding(l, x)}>Edit</button>
                        <button className="btn ghost sm redtext" disabled={busy} onClick={() => onDeleteLanding(l, x)}>Delete</button>
                      </div>
                    )}
                  </div>
                ))}
                {!t.is_deleted && own && own.length < t.pigeon_count && (
                  <div className="acts" style={{ paddingTop: 12 }}>
                    <button className="btn ghost sm" onClick={() => onLanding(l)}>Add a pigeon</button>
                  </div>
                )}
              </div>
            )}
          </div>
        );
      })}
    </>
  );
}
