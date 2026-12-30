'use client';

import { useCallback, useState } from 'react';
import { fmtDay, fmtTime } from '@/lib/format';
import type { FlightRecord } from '@/lib/admin';
import type { AdminPost } from '@/lib/posts';
import type { ActivityEvent } from '@/lib/users';
import { PersonCard, PostCard, RecordCard, TournamentCard } from './FeedCard';
import { PostDialog } from './PostActions';
import { RecordDialog } from './RecordDialog';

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

/** What one person did, newest first, with the posts and tournaments as they look in the app. */
export default function ActivityFeed({ events, onChanged }: { events: ActivityEvent[] | null; onChanged: () => void }) {
  const [open, setOpen] = useState<AdminPost | null>(null);
  const [record, setRecord] = useState<FlightRecord | null>(null);
  const close = useCallback(() => setOpen(null), []);
  const closeRecord = useCallback(() => setRecord(null), []);
  if (!events) return <p className="empty">Loading…</p>;
  if (!events.length) return <div className="panel" style={{ marginTop: 16 }}><p className="empty">Nothing yet.</p></div>;

  function card(e: ActivityEvent) {
    const key = `${e.type}${e.target_id}${e.at}`;
    const what = <><b>{SAY[e.type] ?? e.type}</b><span>{fmtDay(e.at, undefined, false)}, {fmtTime(e.at)}</span></>;
    if (e.post) return <PostCard key={key} post={e.post} what={what} onOpen={() => setOpen(e.post)} />;
    if (e.tournament) return <TournamentCard key={key} tournament={e.tournament} what={what} />;
    if (e.person) return <PersonCard key={key} person={e.person} what={what} />;
    if (e.record) return <RecordCard key={key} record={e.record} what={what} onOpen={() => setRecord(e.record)} />;
    return (
      <div key={key} className="fline">
        <div className="fwhat">{what}</div>
        {e.text && <p>{e.text}</p>}
      </div>
    );
  }

  return (
    <>
      <div className="fgrid fill">{events.map(card)}</div>
      {record && <RecordDialog record={record} onClose={closeRecord} />}
      {open && (
        <PostDialog
          post={open}
          onClose={close}
          onChanged={() => {
            setOpen(null);
            onChanged();
          }}
        />
      )}
    </>
  );
}
