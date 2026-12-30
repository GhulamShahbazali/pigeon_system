'use client';

import { useCallback, useEffect, useState } from 'react';
import Link from 'next/link';
import { useParams } from 'next/navigation';
import UserActionDialog, { type UserAction } from '@/components/UserActionDialog';
import { EditTournament, LandingDialog, LoftDialog } from '@/components/tournament/dialogs';
import { Avatar, Chips, Cover, Kind } from '@/components/ui';
import { fmtCalendar, fmtClock, fmtCount, fmtDate, fmtDateTime, fmtFlew, fmtTimeIn } from '@/lib/format';
import { PHASE, Tournaments, type Landing, type LandingChange, type Loft, type Tournament } from '@/lib/tournaments';
import { useAdminPage } from '@/lib/useAdminPage';

type Open =
  | { what: 'edit' }
  | { what: 'loft'; loft?: Loft }
  | { what: 'landing'; loft: Loft; landing?: Landing }
  | { what: 'organizer'; action: UserAction };

const SAY: Record<string, string> = {
  created: 'Tournament created',
  joined: 'Loft joined',
  landed: 'Landing written',
  landing_changed: 'Organizer changed a landing',
  landing_deleted: 'Organizer deleted a landing',
  admin_edit: 'Admin edited',
  admin_add: 'Admin added',
  admin_remove: 'Admin removed',
  admin_delete: 'Admin deleted',
  admin_restore: 'Admin put back',
  admin_feature: 'Featured by admin',
  admin_unfeature: 'Not featured any more',
  admin_end: 'Ended by admin',
  admin_reopen: 'Opened again by admin',
};

const lateText = (minutes: number) => (minutes >= 60 ? fmtFlew(minutes * 60) : `${minutes} minutes`);

export default function TournamentPage() {
  const { id } = useParams<{ id: string }>();
  const { data: t, error, said, busy, run, setSaid } = useAdminPage(() => Tournaments.get(id), [id]);
  const [day, setDay] = useState<string>('all');
  const [open, setOpen] = useState<Open | null>(null);
  const close = useCallback(() => setOpen(null), []);

  // First the day people are asking about: today, else the last one flown.
  useEffect(() => {
    if (!t) return;
    const known = day === 'all' ? false : t.days.some((d) => d.id === day);
    if (known) return;
    const flown = t.days.filter((d) => d.state !== 'coming');
    if (day !== 'all' || !flown.length) return setDay('all');
    setDay((t.days.find((d) => d.state === 'today') ?? flown[flown.length - 1]).id);
    // Only when the tournament first arrives.
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [t?.id]);

  if (!t) {
    return (
      <>
        <Link href="/tournaments" className="back">Back to tournaments</Link>
        {error ? <div className="err">{error}</div> : <p className="muted">Loading…</p>}
      </>
    );
  }

  const act = (action: Parameters<typeof Tournaments.act>[1], message: string, ask?: string) =>
    (!ask || window.confirm(ask)) && run(() => Tournaments.act(id, action), message);
  /** For a window: throws to keep it open, closes it when saved. */
  const save = (work: () => Promise<unknown>, message: string) => async () => {
    await work();
    close();
    await run(async () => undefined, message);
  };
  const chosen = t.days.find((d) => d.id === day);
  const facts: [string, string][] = [
    ['Days', `${t.num_days}, ${t.schedule_type === 'every_day' ? 'every day' : 'every 2nd day'}`],
    ['Pigeons each', String(t.pigeon_count)],
    ['Fly time', `${fmtClock(t.fly_time)} to ${fmtClock(t.end_time)}`],
    ['Views', fmtCount(t.view_count)],
    ['Likes', fmtCount(t.like_count)],
    ['Followers', fmtCount(t.follower_count)],
  ];

  return (
    <>
      <Link href="/tournaments" className="back">Back to tournaments</Link>
      {error && <div className="err">{error}</div>}

      <div className="panel hero">
        <Cover url={t.cover_url} big />
        <div className="hero-in">
          <div className="hero-name">
            <h1>{t.title}</h1>
            <span className={`tag ${t.is_deleted ? 'bad' : PHASE[t.phase].tone}`}>{t.is_deleted ? 'Deleted' : PHASE[t.phase].label}</span>
            {t.is_featured && <span className="tag blue">Featured</span>}
            {t.is_hidden && <span className="tag amber">Hidden</span>}
            <Kind bot={t.organizer.is_bot} />
          </div>
          <p>
            Run by <Link href={`/users/${t.organizer.id}`} className="linkbtn">{t.organizer.display_name}</Link>, created {fmtDate(t.created_at)}, starts {fmtCalendar(t.start_date, true)}
          </p>
          <div className="acts">
            {t.is_deleted ? (
              <button className="btn sm" disabled={busy} onClick={() => act('restore', 'The tournament is back')}>Bring it back</button>
            ) : (
              <>
                <button className="btn ghost sm" onClick={() => setOpen({ what: 'edit' })}>Edit</button>
                <button className="btn ghost sm" disabled={busy} onClick={() => (t.is_featured ? act('unfeature', 'Not featured any more') : act('feature', 'It now shows first in the app'))}>
                  {t.is_featured ? 'Stop featuring' : 'Feature'}
                </button>
                <button className="btn ghost sm" disabled={busy} onClick={() => (t.is_hidden ? act('show', 'It shows in the app again') : act('hide', 'Only the organizer sees it now'))}>
                  {t.is_hidden ? 'Show' : 'Hide'}
                </button>
                {!t.organizer.is_admin && !t.organizer.is_bot && (
                  <>
                    <button className="btn ghost sm" onClick={() => setOpen({ what: 'organizer', action: 'message' })}>Message organizer</button>
                    <button className="btn ghost sm" onClick={() => setOpen({ what: 'organizer', action: 'warn' })}>Warn organizer</button>
                  </>
                )}
                {t.is_ended ? (
                  <button className="btn ghost sm" disabled={busy} onClick={() => act('reopen', 'Open again')}>Open again</button>
                ) : (
                  t.phase !== 'completed' && (
                    <button className="btn ghost sm" disabled={busy} onClick={() => act('end', 'The tournament has ended', `End "${t.title}" now? The organizer cannot add landings after this.`)}>End now</button>
                  )
                )}
                <button className="btn ghost sm redtext" disabled={busy} onClick={() => act('delete', 'Deleted. You can bring it back.', `Delete "${t.title}"? It disappears from the app.`)}>Delete</button>
              </>
            )}
          </div>
        </div>
      </div>

      <div className="panel facts tour">
        {facts.map(([label, value]) => (
          <div key={label}>
            <span>{label}</span>
            <b className="num">{value}</b>
          </div>
        ))}
      </div>

      <div className="cols">
        <div className="panel">
          <h2>Results</h2>
          <div className="daychips">
            <Chips
              items={[
                { value: 'all', label: 'Overall' },
                ...t.days.map((d) => ({ value: d.id, label: `Day ${d.day_number}, ${d.state === 'today' ? 'today' : fmtCalendar(d.date)}` })),
              ]}
              value={day}
              onChange={setDay}
            />
          </div>
          {chosen?.state === 'coming' && t.participants.length > 0 ? (
            <p className="empty">This day has not started. {t.participants.length} lofts will fly.</p>
          ) : (
            <Results
              key={day}
              t={t}
              day={chosen}
              busy={busy}
              onLoft={(loft) => setOpen({ what: 'loft', loft })}
              onRemoveLoft={(loft) =>
                window.confirm(`Remove ${loft.name}? Their results leave the ranking.`) && run(() => Tournaments.removeLoft(id, loft.id), `${loft.name} was removed`)
              }
              onLanding={(loft, landing) => setOpen({ what: 'landing', loft, landing })}
              onDeleteLanding={(loft, landing) =>
                window.confirm(`Delete ${landing.pigeon_name} of ${loft.name}?`) &&
                run(() => Tournaments.deleteLanding(id, loft.id, landing.id), `${landing.pigeon_name} was deleted`)
              }
            />
          )}
          {!t.is_deleted && (
            <div className="listfoot">
              <button className="btn ghost sm" onClick={() => setOpen({ what: 'loft' })}>Add a loft</button>
            </div>
          )}
        </div>

        <div className="stack">
          <div className="panel">
            <h2>Worth checking</h2>
            {t.changes.map((c) => (
              <div key={c.id} className="check">
                <b>{changeTitle(c, t)}</b>
                <span>
                  {c.participant_name}, day {c.day_number ?? '?'}. By the organizer, {fmtDateTime(c.at)}.
                </span>
                {!t.is_deleted && (
                  <button className="linkbtn" disabled={busy} onClick={() => run(() => Tournaments.undo(id, c.id), 'Put back as it was')}>
                    {c.action === 'delete' ? 'Put it back' : 'Put the old time back'}
                  </button>
                )}
              </div>
            ))}
            {t.late.map((l) => (
              <div key={l.flight_id} className="check">
                <b>{l.pigeon_name} was written {lateText(l.minutes_late)} late</b>
                <span>
                  {l.participant_name}, day {l.day_number}. Landed {fmtTimeIn(l.landing_time, t.timezone)}, written {fmtDateTime(l.written_at)}.
                </span>
              </div>
            ))}
            {t.changes.length + t.late.length === 0 && <p className="empty">Nothing was changed later or written late.</p>}
          </div>
          <div className="panel">
            <h2>Everything that happened</h2>
            <div className="scrollbox">
              {t.history.map((h, i) => (
                <div key={i} className={`event ${/changed|deleted/.test(h.type) ? 'amber' : ''}`}>
                  <b>{SAY[h.type] ?? h.type}</b>
                  <span>{h.text ? `${h.text}. ` : ''}{fmtDateTime(h.at)}</span>
                </div>
              ))}
            </div>
          </div>
        </div>
      </div>

      {open?.what === 'edit' && <EditTournament t={t} onClose={close} save={(f) => save(() => Tournaments.edit(id, f), 'Saved')()} />}
      {open?.what === 'loft' && (
        <LoftDialog
          loft={open.loft}
          onClose={close}
          save={(f) => save(() => (open.loft ? Tournaments.editLoft(id, open.loft.id, f) : Tournaments.addLoft(id, f)), open.loft ? 'Saved' : `${f.name} was added`)()}
        />
      )}
      {open?.what === 'landing' && chosen && (
        <LandingDialog
          loft={open.loft.name}
          day={chosen.day_number}
          timezone={t.timezone}
          landing={open.landing}
          onClose={close}
          save={(f) =>
            save(
              () =>
                open.landing
                  ? Tournaments.editLanding(id, open.loft.id, open.landing.id, f)
                  : Tournaments.addLanding(id, open.loft.id, { day_id: chosen.id, pigeon_name: f.pigeon_name, time: f.time! }),
              open.landing ? 'Saved' : `${f.pigeon_name} was added`,
            )()
          }
        />
      )}
      {open?.what === 'organizer' && (
        <UserActionDialog
          user={t.organizer}
          action={open.action}
          onClose={close}
          onDone={(message) => {
            close();
            setSaid(message);
          }}
        />
      )}
      {said && <div className="said" role="status">{said}</div>}
    </>
  );
}

function changeTitle(c: LandingChange, t: Tournament): string {
  const at = (iso: string) => fmtTimeIn(iso, t.timezone);
  if (c.action === 'delete') return `${c.pigeon_name} was deleted${c.old_landing ? ` (landed ${at(c.old_landing)})` : ''}`;
  if (c.old_landing && c.new_landing && c.old_landing !== c.new_landing) {
    return `${c.pigeon_name}: ${at(c.old_landing)} became ${at(c.new_landing)}`;
  }
  return `${c.old_name} was renamed to ${c.pigeon_name}`;
}

interface ResultsProps {
  t: Tournament;
  /** None = the whole tournament. */
  day?: Tournament['days'][number];
  busy: boolean;
  onLoft: (loft: Loft) => void;
  onRemoveLoft: (loft: Loft) => void;
  onLanding: (loft: Loft, landing?: Landing) => void;
  onDeleteLanding: (loft: Loft, landing: Landing) => void;
}

function Results({ t, day, busy, onLoft, onRemoveLoft, onLanding, onDeleteLanding }: ResultsProps) {
  const [landings, setLandings] = useState<Landing[] | null>(null);
  const [failed, setFailed] = useState(false);
  const [shown, setShown] = useState<string | null>(null);
  useEffect(() => {
    if (!day) return;
    let here = true;
    Tournaments.day(t.id, day.id)
      .then((l) => here && (setLandings(l), setFailed(false)))
      .catch(() => here && setFailed(true));
    return () => {
      here = false;
    };
    // [t] is new after every change, so the day is read again.
  }, [t, day]);

  const rows = t.participants
    .map((p) => ({ p, r: day ? p.days.find((d) => d.day_id === day.id) : { total_seconds: p.total_seconds ?? 0, landed: p.landed, to_check: p.to_check } }))
    .sort((a, b) => (b.r?.total_seconds ?? 0) - (a.r?.total_seconds ?? 0));
  const most = day ? t.pigeon_count : t.pigeon_count * t.num_days;
  if (rows.length === 0) return <p className="empty">No lofts yet.</p>;

  return (
    <>
      {rows.map(({ p, r }, i) => {
        const isOpen = shown === p.id;
        const contact = [p.address, p.phone ?? p.contact_no].filter(Boolean).join(', ');
        const own = landings?.filter((l) => l.participant_id === p.id);
        return (
          <div key={p.id} className="loft">
            <button type="button" className="loftrow" aria-expanded={isOpen} onClick={() => setShown(isOpen ? null : p.id)}>
              <span className="muted num">{i + 1}</span>
              <Avatar name={p.name} url={p.photo_url} size={36} />
              <span className="who2"><b>{p.name}</b><span>{contact || 'No contact written'}</span></span>
              <span className="mid">{!!r?.to_check && <span className="tag amber">{r.to_check} to check</span>}</span>
              <span className="muted num mid">{!!r?.landed && `${r.landed} of ${most} home`}</span>
              <b className={`num ${r?.landed ? '' : 'none'}`}>{r?.landed ? fmtFlew(r.total_seconds) : 'None home'}</b>
            </button>
            {isOpen && (
              <div className="loftbody">
                {day && failed && <p className="muted">The landings did not load. Close this loft and open it again.</p>}
                {day && !failed && !own && <p className="muted">Loading…</p>}
                {day && own?.length === 0 && <p className="muted">No pigeon came home on this day.</p>}
                {!day && t.days.filter((d) => d.state !== 'coming').map((d) => {
                  const x = p.days.find((y) => y.day_id === d.id);
                  return (
                    <div key={d.id} className="kv">
                      <span>Day {d.day_number}, {fmtCalendar(d.date)}</span>
                      <b className="num">{x ? `${x.landed} home, ${fmtFlew(x.total_seconds)}` : 'None home'}</b>
                    </div>
                  );
                })}
                {!!own?.length && (
                  <div className="landing head"><span>Pigeon</span><span>Landed</span><span>Flew</span><span>Written at</span></div>
                )}
                {own?.map((l) => (
                  <div key={l.id} className="landing">
                    <b>{l.pigeon_name}</b>
                    <span className="num">{fmtTimeIn(l.landing_time, t.timezone)}</span>
                    <span className="num">{fmtFlew(l.duration_seconds)}</span>
                    <span className="num wide">{fmtTimeIn(l.written_at, t.timezone)}</span>
                    <div className="tags">
                      {l.minutes_late > 0 && <span className="tag amber">Written {lateText(l.minutes_late)} late</span>}
                      {l.changed_from && <span className="tag bad">Was {fmtTimeIn(l.changed_from, t.timezone)}</span>}
                      {l.by_admin && <span className="tag blue">By admin</span>}
                    </div>
                    {!t.is_deleted && (
                      <div className="acts">
                        <button className="btn ghost sm" onClick={() => onLanding(p, l)}>Edit</button>
                        <button className="btn ghost sm redtext" disabled={busy} onClick={() => onDeleteLanding(p, l)}>Delete</button>
                      </div>
                    )}
                  </div>
                ))}
                {!t.is_deleted && (
                  <div className="acts" style={{ paddingTop: 12 }}>
                    {day && (own?.length ?? 0) < t.pigeon_count && <button className="btn ghost sm" onClick={() => onLanding(p)}>Add a pigeon</button>}
                    <button className="btn ghost sm" onClick={() => onLoft(p)}>Edit loft</button>
                    <button className="btn ghost sm redtext" disabled={busy} onClick={() => onRemoveLoft(p)}>Remove loft</button>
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
