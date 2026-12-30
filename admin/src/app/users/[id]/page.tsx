'use client';

import { useCallback, useEffect, useState } from 'react';
import Link from 'next/link';
import { useParams, useRouter } from 'next/navigation';
import PostList from '@/components/PostList';
import UserActionDialog, { type UserAction } from '@/components/UserActionDialog';
import { Avatar, Chips, Kind, Modal, UserState } from '@/components/ui';
import { fmtAgo, fmtCount, fmtDate, fmtDateTime, fmtDay, fmtTime } from '@/lib/format';
import { Users, type ActivityEvent, type ActivityKind, type AdminUserDetail } from '@/lib/users';

type Tab = 'activity' | 'posts';

const KINDS: { value: ActivityKind; label: string }[] = [
  { value: 'all', label: 'Everything' },
  { value: 'tournaments', label: 'Tournaments' },
  { value: 'posts', label: 'Posts' },
  { value: 'records', label: 'Live records' },
  { value: 'social', label: 'Likes and follows' },
];

const SAY: Record<string, string> = {
  tournament_created: 'Created a tournament',
  post_created: 'Posted',
  went_live: 'Went live with a record',
  liked_post: 'Liked a post',
  liked_tournament: 'Liked a tournament',
  followed: 'Followed',
  got_warning: 'Got a warning',
  got_message: 'Got a message',
  got_update: 'Was asked to update',
  read_warning: 'Tapped "I understand" on a warning',
  read_message: 'Read a message',
  read_update: 'Closed the update dialog',
  suspended: 'Was suspended',
  blocked: 'Was blocked',
};
const ADMIN_EVENTS = /^(got|read)_|^(suspended|blocked)$/;

function eventText(e: ActivityEvent): string | null {
  if (e.type === 'went_live') return `${e.text} pigeons`;
  return e.text && e.text.length > 140 ? `${e.text.slice(0, 140)}…` : e.text;
}

function eventLink(e: ActivityEvent): string | null {
  if (e.target_type === 'tournament') return `/tournaments/${e.target_id}`;
  if (e.type === 'followed') return `/users/${e.target_id}`;
  return null;
}

export default function UserPage() {
  const { id } = useParams<{ id: string }>();
  const router = useRouter();
  const [user, setUser] = useState<AdminUserDetail | null>(null);
  const [events, setEvents] = useState<ActivityEvent[] | null>(null);
  const [tab, setTab] = useState<Tab>('activity');
  const [kind, setKind] = useState<ActivityKind>('all');
  const [action, setAction] = useState<UserAction | null>(null);
  const [editing, setEditing] = useState(false);
  const [note, setNote] = useState('');
  const [error, setError] = useState<string | null>(null);
  const [said, setSaid] = useState<string | null>(null);

  const load = useCallback(async () => {
    try {
      setUser(await Users.get(id));
      setError(null);
    } catch (e: any) {
      setError(e?.message ?? 'Could not load this person');
    }
  }, [id]);
  const loadEvents = useCallback(async () => {
    try {
      setEvents(await Users.activity(id, kind));
    } catch (e: any) {
      setError(e?.message ?? 'Could not load what they did');
    }
  }, [id, kind]);
  useEffect(() => void load(), [load]);
  useEffect(() => void loadEvents(), [loadEvents]);
  useEffect(() => {
    if (!said) return;
    const t = setTimeout(() => setSaid(null), 4000);
    return () => clearTimeout(t);
  }, [said]);

  /** Run it, say so, and show the new state. */
  async function run(work: () => Promise<unknown>, message: string) {
    try {
      await work();
      setSaid(message);
      await Promise.all([load(), loadEvents()]);
    } catch (e: any) {
      setError(e?.message ?? 'It did not work. Try again.');
    }
  }

  const closeAction = useCallback(() => setAction(null), []);
  const closeEdit = useCallback(() => setEditing(false), []);

  if (!user) {
    return (
      <>
        <Link href="/users" className="back">Back to users</Link>
        {error ? <div className="err">{error}</div> : <p className="muted">Loading…</p>}
      </>
    );
  }

  const admin = user.role === 'superadmin';
  const out = user.state !== 'active';
  const openNotices = user.notices.filter((n) => !n.acked_at && !n.cancelled_at);
  const openReports = user.reports.filter((r) => r.status === 'open');
  const stats: [string, number][] = [
    ['Tournaments run', user.counts.tournaments],
    ['Posts', user.counts.posts],
    ['Records', user.counts.records],
    ['Followers', user.follower_count],
    ['Reports against', user.counts.reports],
    ['Warnings', user.counts.warnings],
  ];

  return (
    <>
      <Link href="/users" className="back">Back to users</Link>
      {error && <div className="err">{error}</div>}

      <div className="panel hero">
        <Avatar name={user.display_name} url={user.photo_url} size={104} />
        <div className="hero-in">
          <div className="hero-name">
            <h1>{user.display_name}</h1>
            <Kind bot={user.is_bot} />
            <UserState user={user} />
          </div>
          <p>
            @{user.username}{user.city ? `, ${user.city}` : ''}. Joined {fmtDate(user.created_at)}, last seen {fmtAgo(user.last_active_at)}.
            {user.state === 'suspended' && ` Suspended until ${fmtDateTime(user.suspended_until)}.`}
          </p>
          {admin ? (
            <p>This is an admin account. It cannot be warned, suspended or deleted here.</p>
          ) : (
            <div className="acts">
              {out && (
                <button className="btn sm" onClick={() => run(() => Users.restore(id), `${user.display_name} can use the app again`)}>
                  {user.state === 'blocked' ? 'Unblock' : 'End suspension'}
                </button>
              )}
              <button className="btn ghost sm" onClick={() => setAction('warn')}>Warn</button>
              <button className="btn ghost sm" onClick={() => setAction('message')}>Send a message</button>
              <button className="btn ghost sm" onClick={() => setAction('update')}>Ask to update</button>
              <button className="btn ghost sm" onClick={() => setEditing(true)}>Edit profile</button>
              <button
                className="btn ghost sm"
                onClick={() =>
                  window.confirm(`Sign ${user.display_name} out of all phones?`) &&
                  run(() => Users.signOut(id), 'Signed out of all phones')
                }
              >
                Sign out of all phones
              </button>
              {!out && <button className="btn ghost sm redtext" onClick={() => setAction('suspend')}>Suspend</button>}
              {user.state !== 'blocked' && <button className="btn ghost sm redtext" onClick={() => setAction('block')}>Block</button>}
              <button className="btn ghost sm redtext" onClick={() => setAction('delete')}>Delete account</button>
            </div>
          )}
        </div>
      </div>

      <div className="panel facts">
        {stats.map(([label, n]) => (
          <div key={label}>
            <span>{label}</span>
            <b className="num">{fmtCount(n)}</b>
          </div>
        ))}
      </div>

      <div className="cols">
        <div>
          <div className="tabs2">
            <button className={tab === 'activity' ? 'on' : ''} onClick={() => setTab('activity')}>What they did</button>
            <button className={tab === 'posts' ? 'on' : ''} onClick={() => setTab('posts')}>Posts</button>
          </div>
          {tab === 'posts' ? (
            <PostList author={id} />
          ) : (
            <>
              <Chips items={KINDS} value={kind} onChange={setKind} />
              <div className="panel" style={{ marginTop: 16, padding: '6px 0 12px' }}>
                {!events && <p className="empty">Loading…</p>}
                {events?.length === 0 && <p className="empty">Nothing yet.</p>}
                {events?.map((e, i) => {
                  const day = fmtDay(e.at);
                  const link = eventLink(e);
                  const text = eventText(e);
                  return (
                    <div key={`${e.type}${e.target_id}${e.at}`}>
                      {(i === 0 || fmtDay(events[i - 1].at) !== day) && <div className="day">{day}</div>}
                      <div className={`event ${ADMIN_EVENTS.test(e.type) ? 'amber' : ''}`}>
                        <b>{SAY[e.type] ?? e.type}</b>
                        <span>
                          {fmtTime(e.at)}
                          {text && <> · {link ? <Link href={link}>{text}</Link> : text}</>}
                        </span>
                      </div>
                    </div>
                  );
                })}
              </div>
              {user.counts.records > user.counts.live_records && (
                <p className="muted" style={{ marginTop: 10 }}>
                  {user.counts.records - user.counts.live_records} private records are counted but not shown.
                </p>
              )}
            </>
          )}
        </div>

        <div className="stack">
          {(openNotices.length > 0 || openReports.length > 0) && (
            <div className="panel">
              <h2>Open now</h2>
              {openNotices.map((n) => (
                <div key={n.id} className="check">
                  <b>{{ warning: 'Warning not read yet', message: 'Message not read yet', update: 'Has not updated yet' }[n.kind]}</b>
                  <span>{n.body ?? n.title ?? ''} Sent {fmtAgo(n.created_at)}.</span>
                  <button className="linkbtn" onClick={() => run(() => Users.takeBack(id, n.id), 'Taken back')}>Take back</button>
                </div>
              ))}
              {openReports.map((r) => (
                <div key={r.id} className="check">
                  <b>Reported for {r.reason}</b>
                  <span>A {r.target_type}, {fmtAgo(r.created_at)}. {r.note ?? ''}</span>
                </div>
              ))}
            </div>
          )}
          <div className="panel">
            <h2>Contact and phones</h2>
            <dl>
              <div><dt>Email</dt><dd>{user.email ?? 'None'}</dd></div>
              <div><dt>Signed up with</dt><dd>{{ google: 'Google', apple: 'Apple' }[user.auth_provider] ?? 'Made by the system'}</dd></div>
              {user.devices.map((d, i) => (
                <div key={i}>
                  <dt>{d.platform === 'ios' ? 'iPhone' : 'Android'}</dt>
                  <dd>
                    App {d.app_version ?? 'unknown'}, {fmtAgo(d.last_used_at)}
                    {!d.gets_notifications && <small>Gets no notifications</small>}
                  </dd>
                </div>
              ))}
              {user.devices.length === 0 && <div><dt>Phones</dt><dd>None signed in</dd></div>}
            </dl>
          </div>
          {user.suspensions.length > 0 && (
            <div className="panel">
              <h2>Suspended before</h2>
              <dl>
                {user.suspensions.map((s) => (
                  <div key={s.id}>
                    <dt>{fmtDate(s.created_at)}</dt>
                    <dd>{s.until ? 'Suspended' : 'Blocked'}<small>{s.reason ?? 'No reason written'}</small></dd>
                  </div>
                ))}
              </dl>
            </div>
          )}
          <div className="panel">
            <h2>Private notes</h2>
            <div className="notes">
              {user.notes.map((n) => (
                <div key={n.id} className="note">
                  <p>{n.text}</p>
                  <span className="muted">{fmtDateTime(n.created_at)}</span>
                  <button className="linkbtn" onClick={() => run(() => Users.deleteNote(id, n.id), 'Note deleted')}>Delete</button>
                </div>
              ))}
              <textarea className="field" rows={2} maxLength={1000} placeholder="Only admins see this" aria-label="New note" value={note} onChange={(e) => setNote(e.target.value)} />
              <button
                className="btn ghost sm"
                disabled={!note.trim()}
                onClick={() => run(async () => { await Users.addNote(id, note.trim()); setNote(''); }, 'Note saved')}
              >
                Save note
              </button>
            </div>
          </div>
        </div>
      </div>

      {action && (
        <UserActionDialog
          key={action}
          user={user}
          action={action}
          onClose={closeAction}
          onDone={(message) => {
            setAction(null);
            if (action === 'delete') return router.replace('/users');
            void run(async () => undefined, message);
          }}
        />
      )}
      {editing && (
        <EditProfile user={user} onClose={closeEdit} onSaved={() => { setEditing(false); void run(async () => undefined, 'Profile saved'); }} />
      )}
      {said && <div className="said" role="status">{said}</div>}
    </>
  );
}

function EditProfile({ user, onClose, onSaved }: { user: AdminUserDetail; onClose: () => void; onSaved: () => void }) {
  const [f, setF] = useState({ display_name: user.display_name, username: user.username, city: user.city ?? '', bio: user.bio ?? '' });
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const field = (key: keyof typeof f, label: string, max: number) => (
    <>
      <label htmlFor={key}>{label}</label>
      <input id={key} className="field" maxLength={max} value={f[key]} onChange={(e) => setF({ ...f, [key]: e.target.value })} />
    </>
  );
  async function save() {
    setBusy(true);
    try {
      await Users.edit(user.id, { ...f, city: f.city || null, bio: f.bio || null });
      onSaved();
    } catch (e: any) {
      setError(e?.code === 'conflict' ? 'Someone else has this username.' : e?.message ?? 'It did not work. Try again.');
      setBusy(false);
    }
  }
  return (
    <Modal
      title="Edit profile"
      onClose={onClose}
      footer={
        <>
          <button className="btn ghost sm" onClick={onClose}>Cancel</button>
          <button className="btn sm" disabled={busy || !f.display_name.trim() || !f.username.trim()} onClick={save}>{busy ? 'Saving…' : 'Save changes'}</button>
        </>
      }
    >
      <div className="modal-body single">
        <div>
          {error && <div className="err">{error}</div>}
          {field('display_name', 'Name', 60)}
          {field('username', 'Username', 30)}
          {field('city', 'City', 80)}
          {field('bio', 'About', 300)}
        </div>
      </div>
    </Modal>
  );
}
