'use client';

import { useCallback, useEffect, useState } from 'react';
import type { Page } from '@/lib/api';
import { Posts, type AdminPost, type PostFilter } from '@/lib/posts';
import { PostCard } from './FeedCard';
import { PostActions, PostDialog } from './PostActions';
import { Chips, Pager } from './ui';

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
  const [open, setOpen] = useState<AdminPost | null>(null);
  const close = useCallback(() => setOpen(null), []);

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

  const filters = author ? FILTERS.filter((f) => f.value !== 'people' && f.value !== 'bots') : FILTERS;
  return (
    <>
      <Chips items={filters.map((f) => ({ ...f, count: page?.meta.counts[f.value] }))} value={filter} onChange={setFilter} />
      {error && <div className="err" style={{ marginTop: 14 }}>{error}</div>}
      {!page && !error && <p className="muted" style={{ marginTop: 18 }}>Loading…</p>}
      {page?.data.length === 0 && <p className="empty">{q ? `No posts match "${q}".` : 'No posts here.'}</p>}
      <div className={`fgrid ${author ? 'fill' : ''}`} style={{ marginTop: 16 }}>
        {page?.data.map((p) => (
          <PostCard key={p.id} post={p} onOpen={() => setOpen(p)}>
            <PostActions post={p} onDone={load} onError={setError} />
          </PostCard>
        ))}
      </div>
      {page && <Pager offset={offset} limit={LIMIT} total={page.meta.total} onMove={setOffset} />}
      {open && (
        <PostDialog
          post={open}
          onClose={close}
          onChanged={() => {
            setOpen(null);
            void load();
          }}
        />
      )}
    </>
  );
}
