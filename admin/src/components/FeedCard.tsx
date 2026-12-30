'use client';

import { useEffect, useState } from 'react';
import Link from 'next/link';
import { mediaSrc } from '@/lib/api';
import { fmtAgo, fmtCalendar, fmtClock, fmtCount } from '@/lib/format';
import type { AdminPost } from '@/lib/posts';
import { PHASE, type TournamentRow } from '@/lib/tournaments';
import type { FlightRecord } from '@/lib/admin';
import type { AdminUser } from '@/lib/users';
import { Avatar } from './ui';

const ICONS = {
  heart: 'M12 20.5s-8-4.9-8-10.4A4.6 4.6 0 0 1 12 7a4.6 4.6 0 0 1 8 3.1c0 5.5-8 10.4-8 10.4z',
  eye: 'M2 12s3.6-6.5 10-6.5S22 12 22 12s-3.6 6.5-10 6.5S2 12 2 12zM12 14.8a2.8 2.8 0 1 0 0-5.6 2.8 2.8 0 0 0 0 5.6z',
  share: 'M18 8a3 3 0 1 0-3-3 3 3 0 0 0 3 3zM6 15a3 3 0 1 0-3-3 3 3 0 0 0 3 3zM18 22a3 3 0 1 0-3-3 3 3 0 0 0 3 3zM8.6 13.5l6.8 4M15.4 6.5l-6.8 4',
};

function Stat({ icon, n }: { icon: keyof typeof ICONS; n: number }) {
  return (
    <span className={`fstat ${icon}`}>
      <svg width="16" height="16" viewBox="0 0 24 24" fill={icon === 'heart' ? 'currentColor' : 'none'} stroke="currentColor" strokeWidth="2" strokeLinejoin="round" aria-hidden><path d={ICONS[icon]} /></svg>
      <b className="num">{fmtCount(n)}</b>
    </span>
  );
}

interface Tag {
  label: string;
  tone: string;
}

/**
 * The card of the app: a photo with the name over it, a line of details, then
 * likes and views. [what] says why it is in the list. A click anywhere on it opens it.
 */
function FeedCard(p: {
  tone: 'sky' | 'dusk';
  photo: string | null;
  title: string;
  by?: string;
  tags?: Tag[];
  details: string;
  more?: string;
  stats: React.ReactNode;
  person?: { display_name: string; photo_url: string | null };
  /** Shown large on the cover, for a card about a person. */
  face?: { display_name: string; photo_url: string | null };
  gone?: boolean;
  what?: React.ReactNode;
  href?: string;
  onOpen?: () => void;
  children?: React.ReactNode;
}) {
  const [broken, setBroken] = useState(false);
  const src = mediaSrc(p.photo);
  useEffect(() => setBroken(false), [src]);
  const photo = src && !broken;
  const inside = (
    <>
      <span className={`fcover ${p.tone} ${photo ? 'photo' : ''}`}>
        {photo ? (
          // eslint-disable-next-line @next/next/no-img-element
          <img src={src} alt="" loading="lazy" onError={() => setBroken(true)} />
        ) : (
          <svg className="fbird" viewBox="0 0 24 24" aria-hidden><path d="M2.6 13.4c4.7.5 8.2-1 10.6-4.5.7-1 2.2-.8 2.3.5.1 1-.5 1.9-1.4 2.6 1.9.2 3.5-.5 5-1.9-.2 3.3-2.6 6-6.1 6.8l.9 3.3-4.4-2.3c-3.3-.3-6-2.2-6.9-4.6Z" /></svg>
        )}
        {!!p.tags?.length && <span className="ftags">{p.tags.map((t) => <em key={t.label} className={`tag ${t.tone}`}>{t.label}</em>)}</span>}
        {p.face && <Avatar name={p.face.display_name} url={p.face.photo_url} size={46} />}
        <span className="fname">
          <b>{p.title}</b>
          {p.by && <span>{p.by}</span>}
        </span>
      </span>
      <span className="fbody">
        <span className="fdetails">{p.details}{p.more && <span>{p.more}</span>}</span>
        <span className="fstats">
          {p.stats}
          {p.person && <Avatar name={p.person.display_name} url={p.person.photo_url} size={26} />}
        </span>
      </span>
    </>
  );
  return (
    <article className={`fcard ${p.gone ? 'gone' : ''}`}>
      {p.what && <div className="fwhat">{p.what}</div>}
      {p.href ? (
        <Link href={p.href} className="fopen">{inside}</Link>
      ) : p.onOpen ? (
        <button type="button" className="fopen" onClick={p.onOpen}>{inside}</button>
      ) : (
        <div className="fopen">{inside}</div>
      )}
      {p.children}
    </article>
  );
}

export function PostCard({ post: p, ...rest }: { post: AdminPost; what?: React.ReactNode; onOpen?: () => void; children?: React.ReactNode }) {
  const tags: Tag[] = [];
  if (p.is_deleted) tags.push({ label: 'Deleted', tone: 'bad' });
  if (p.is_pinned) tags.push({ label: 'Pinned', tone: 'blue' });
  if (p.is_hidden) tags.push({ label: 'Hidden', tone: 'grey' });
  if (p.is_reported) tags.push({ label: 'Reported', tone: 'bad' });
  return (
    <FeedCard
      {...rest}
      tone="sky"
      photo={p.image_url}
      title={p.content?.trim() || 'Photo'}
      by={`by ${p.author.display_name}${p.author.is_bot ? ', bot' : ''}`}
      tags={tags}
      details={`Posted ${fmtAgo(p.created_at)}`}
      stats={<><Stat icon="heart" n={p.like_count} /><Stat icon="eye" n={p.view_count} /><Stat icon="share" n={p.share_count} /></>}
      person={p.author}
      gone={p.is_deleted || p.is_hidden}
    />
  );
}

const many = (n: number, one: string) => `${n} ${one}${n === 1 ? '' : 's'}`;

function progress(t: TournamentRow): string {
  if (t.phase === 'upcoming') return `${many(t.num_days, 'day')} from ${fmtCalendar(t.start_date, true)}`;
  if (t.phase === 'completed') return `${many(t.num_days, 'day')}, started ${fmtCalendar(t.start_date, true)}`;
  return `Day ${t.days_flown} of ${t.num_days}`;
}

export function TournamentCard({ tournament: t, what }: { tournament: TournamentRow; what?: React.ReactNode }) {
  const tags: Tag[] = [t.is_deleted ? { label: 'Deleted', tone: 'bad' } : PHASE[t.phase]];
  if (t.is_featured) tags.push({ label: 'Featured', tone: 'blue' });
  if (t.is_hidden) tags.push({ label: 'Hidden', tone: 'grey' });
  return (
    <FeedCard
      what={what}
      href={`/tournaments/${t.id}`}
      tone="dusk"
      photo={t.cover_url}
      title={t.title}
      by={`by ${t.organizer.display_name}${t.organizer.is_bot ? ', bot' : ''}`}
      tags={tags}
      details={progress(t)}
      more={`${many(t.lofts, 'loft')}, ${many(t.pigeon_count, 'pigeon')} each`}
      stats={<><Stat icon="heart" n={t.like_count} /><Stat icon="eye" n={t.view_count} /></>}
      person={t.organizer}
      gone={t.is_deleted || t.is_hidden}
    />
  );
}

export function PersonCard({ person: u, what }: { person: AdminUser; what?: React.ReactNode }) {
  return (
    <FeedCard
      what={what}
      href={`/users/${u.id}`}
      tone="sky"
      photo={null}
      face={u}
      title={u.display_name}
      by={`@${u.username}`}
      tags={[u.is_bot ? { label: 'Bot', tone: 'grey' } : { label: 'Person', tone: 'blue' }]}
      details={`Joined ${fmtAgo(u.created_at)}`}
      more={u.city ? `From ${u.city}` : undefined}
      stats={<span className="fstat"><b className="num">{fmtCount(u.follower_count)}</b> {u.follower_count === 1 ? 'follower' : 'followers'}</span>}
    />
  );
}

export function RecordCard({ record: r, what, onOpen }: { record: FlightRecord; what?: React.ReactNode; onOpen: () => void }) {
  return (
    <FeedCard
      what={what}
      onOpen={onOpen}
      tone="dusk"
      photo={null}
      title={`${many(r.total_pigeons, 'pigeon')} flown`}
      by="Flight record"
      tags={[r.is_deleted ? { label: 'Deleted', tone: 'bad' } : r.is_live ? { label: 'Live', tone: 'ok' } : { label: 'Finished', tone: 'grey' }]}
      details={`${r.returned} of ${r.total_pigeons} home`}
      more={`Released ${fmtCalendar(r.date, true)}, ${fmtClock(r.fly_time)}`}
      stats={<><Stat icon="heart" n={r.like_count} /><Stat icon="eye" n={r.view_count} /></>}
      gone={r.is_deleted}
    />
  );
}
