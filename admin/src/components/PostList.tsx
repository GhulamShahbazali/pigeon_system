'use client';

import { useCallback, useEffect, useState } from 'react';
import Link from 'next/link';
import { mediaSrc, type Page } from '@/lib/api';
import { fmtAgo, fmtCount } from '@/lib/format';
import { Posts, type AdminPost, type PostAction, type PostFilter } from '@/lib/posts';
import { Avatar, Chips, Kind, Pager } from './ui';

const LIMIT = 24;
const FILTERS: { value: PostFilter; label: string }[] = [
  { value: 'all', label: 'All' },
  { value: 'people', label: 'People' },
  { value: 'bots', label: 'Bots' },
  { value: 'reported', label: 'Reported' },
  { value: 'hidden', label: 'Hidden' },
];

/** Posts with their actions: everyone's, or one [author]'s. */
export default function PostList({ author, q = '' }: { author?: string; q?: string }) {
  const [filter, setFilter] = useState<PostFilter>('all');
  const [offset, setOffset] = useState(0);
  const [page, setPage] = useState<Page<AdminPost, PostFilter> | null>(null);
  const [error, setError] = useState<string | null>(null);
  const [busy, setBusy] = useState<string | null>(null);

  const load = useCallback(async () => {
    try {
      setPage(await Posts.list({ filter, q, author, offset, limit: LIMIT }));
      setError(null);
    } catch (e: any) {
      setError(e?.message ?? 'Could not load the posts');
    }
  }, [filter, q, author, offset]);
  useEffect(() => void load(), [load]);
  useEffect(() => setOffset(0), [filter, q]);

  async function act(p: AdminPost, action: PostAction) {
    if (action === 'remove' && !window.confirm(`Delete this post by ${p.author.display_name}?`)) return;
    setBusy(p.id);
    try {
      await Posts.act(p.id, action);
      await load();
    } catch (e: any) {
      setError(e?.message ?? 'It did not work. Try again.');
    } finally {
      setBusy(null);
    }
  }

  const filters = author ? FILTERS.filter((f) => f.value !== 'people' && f.value !== 'bots') : FILTERS;
  return (
    <>
      <Chips items={filters.map((f) => ({ ...f, count: page?.meta.counts[f.value] }))} value={filter} onChange={setFilter} />
      {error && <div className="err" style={{ marginTop: 14 }}>{error}</div>}
      {!page && !error && <p className="muted" style={{ marginTop: 18 }}>Loading…</p>}
      {page?.data.length === 0 && <p className="empty">{q ? `No posts match "${q}".` : 'No posts here.'}</p>}
      <div className="postgrid">
        {page?.data.map((p) => (
          <article key={p.id} className={`post ${p.is_hidden ? 'hidden-post' : ''}`}>
            {/* eslint-disable-next-line @next/next/no-img-element */}
            {p.image_url && <img src={mediaSrc(p.image_url)!} alt="" loading="lazy" />}
            <div className="post-in">
              <div className="post-by">
                <Avatar name={p.author.display_name} url={p.author.photo_url} size={34} />
                <div>
                  {author ? <b>{p.author.display_name}</b> : <Link href={`/users/${p.author.id}`}>{p.author.display_name}</Link>}
                  <span>{fmtAgo(p.created_at)}</span>
                </div>
                {!author && <Kind bot={p.author.is_bot} />}
              </div>
              {(p.is_pinned || p.is_hidden || p.is_reported) && (
                <div className="tags">
                  {p.is_pinned && <span className="tag blue">Pinned</span>}
                  {p.is_hidden && <span className="tag grey">Hidden</span>}
                  {p.is_reported && <span className="tag bad">Reported</span>}
                </div>
              )}
              {p.content && <p>{p.content}</p>}
              <span className="muted num">{fmtCount(p.like_count)} likes, {fmtCount(p.view_count)} views, {fmtCount(p.share_count)} shares</span>
              <div className="acts">
                {!p.is_hidden && (
                  <button className="btn ghost sm" disabled={busy === p.id} onClick={() => act(p, p.is_pinned ? 'unpin' : 'pin')}>{p.is_pinned ? 'Unpin' : 'Pin'}</button>
                )}
                <button className="btn ghost sm" disabled={busy === p.id} onClick={() => act(p, p.is_hidden ? 'show' : 'hide')}>{p.is_hidden ? 'Show again' : 'Hide'}</button>
                <button className="btn ghost sm redtext" disabled={busy === p.id} onClick={() => act(p, 'remove')}>Delete</button>
              </div>
            </div>
          </article>
        ))}
      </div>
      {page && <Pager offset={offset} limit={LIMIT} total={page.meta.total} onMove={setOffset} />}
    </>
  );
}
