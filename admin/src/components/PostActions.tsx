'use client';

import { useState } from 'react';
import Link from 'next/link';
import { mediaSrc } from '@/lib/api';
import { fmtCount, fmtDateTime } from '@/lib/format';
import { Posts, type AdminPost, type PostAction } from '@/lib/posts';
import { askFirst } from './ConfirmHost';
import { Avatar, Kind, Modal } from './ui';

/** Pin, hide, show again and delete. */
export function PostActions({ post: p, onDone, onError }: { post: AdminPost; onDone: () => void | Promise<void>; onError: (text: string) => void }) {
  const [busy, setBusy] = useState(false);
  if (p.is_deleted) return null;
  async function act(action: PostAction) {
    if (
      action === 'remove' &&
      !(await askFirst({ title: 'Delete this post?', text: `The post by ${p.author.display_name} disappears from the app for everyone.`, button: 'Delete', danger: true }))
    ) return;
    setBusy(true);
    try {
      await Posts.act(p.id, action);
      await onDone();
    } catch (e: any) {
      onError(e?.message ?? 'It did not work. Try again.');
    } finally {
      setBusy(false);
    }
  }
  return (
    <div className="acts">
      {!p.is_hidden && <button type="button" className="btn ghost sm" disabled={busy} onClick={() => act(p.is_pinned ? 'unpin' : 'pin')}>{p.is_pinned ? 'Unpin' : 'Pin'}</button>}
      <button type="button" className="btn ghost sm" disabled={busy} onClick={() => act(p.is_hidden ? 'show' : 'hide')}>{p.is_hidden ? 'Show again' : 'Hide'}</button>
      <button type="button" className="btn ghost sm redtext" disabled={busy} onClick={() => act('remove')}>Delete</button>
    </div>
  );
}

/** The whole post: all of its text and the uncut photo. */
export function PostDialog({ post: p, onClose, onChanged }: { post: AdminPost; onClose: () => void; onChanged: () => void }) {
  const [error, setError] = useState<string | null>(null);
  return (
    <Modal
      title={p.is_deleted ? 'Deleted post' : p.is_hidden ? 'Hidden post' : 'Post'}
      onClose={onClose}
      footer={p.is_deleted ? <button type="button" className="btn ghost sm" onClick={onClose}>Close</button> : <PostActions post={p} onError={setError} onDone={onChanged} />}
    >
      <div className="modal-body single">
        <div className="fullpost">
          {error && <div className="err">{error}</div>}
          <div className="post-by">
            <Avatar name={p.author.display_name} url={p.author.photo_url} size={40} />
            <div>
              <Link href={`/users/${p.author.id}`} onClick={onClose}>{p.author.display_name}</Link>
              <span>{fmtDateTime(p.created_at)}</span>
            </div>
            <Kind bot={p.author.is_bot} />
          </div>
          {p.content && <p>{p.content}</p>}
          {/* eslint-disable-next-line @next/next/no-img-element */}
          {p.image_url && <img src={mediaSrc(p.image_url)!} alt="" onError={(e) => { e.currentTarget.hidden = true; }} />}
          <span className="muted num">{fmtCount(p.like_count)} likes, {fmtCount(p.view_count)} views, {fmtCount(p.share_count)} shares</span>
        </div>
      </div>
    </Modal>
  );
}
