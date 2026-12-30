'use client';

import { useCallback, useState } from 'react';
import Link from 'next/link';
import { useParams } from 'next/navigation';
import UserActionDialog, { type UserAction } from '@/components/UserActionDialog';
import History from '@/components/tournament/History';
import Problems from '@/components/tournament/Problems';
import Results from '@/components/tournament/Results';
import { EditTournament, LandingDialog, LoftDialog } from '@/components/tournament/dialogs';
import { Cover, Kind } from '@/components/ui';
import { fmtCalendar, fmtClock, fmtCount, fmtDate } from '@/lib/format';
import { PHASE, Tournaments, type Landing, type Loft } from '@/lib/tournaments';
import { useAdminPage } from '@/lib/useAdminPage';

type Open =
  | { what: 'edit' }
  | { what: 'loft'; loft?: Loft }
  | { what: 'landing'; loft: Loft; landing?: Landing }
  | { what: 'organizer'; action: UserAction };

export default function TournamentPage() {
  const { id } = useParams<{ id: string }>();
  const { data: t, error, said, busy, run, setSaid } = useAdminPage(() => Tournaments.get(id), [id]);
  const [day, setDay] = useState<string>('all');
  const [open, setOpen] = useState<Open | null>(null);
  const close = useCallback(() => setOpen(null), []);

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
    ['Pigeons per loft', String(t.pigeon_count)],
    ['Flying hours', `${fmtClock(t.fly_time)} to ${fmtClock(t.end_time)}`],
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
            Run by <Link href={`/users/${t.organizer.id}`} className="linkbtn">{t.organizer.display_name}</Link>, created {fmtDate(t.created_at)}, {t.phase === 'upcoming' ? 'starts' : 'started'} {fmtCalendar(t.start_date, true)}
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

      <Problems t={t} busy={busy} onUndo={(c) => run(() => Tournaments.undo(id, c.id), 'Put back as it was')} />

      <Results
        t={t}
        day={chosen}
        busy={busy}
        onDay={setDay}
        onAddLoft={() => setOpen({ what: 'loft' })}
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

      <History t={t} />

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
