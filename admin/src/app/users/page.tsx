'use client';

import { useCallback, useEffect, useState } from 'react';
import Link from 'next/link';
import { Avatar, Chips, Kind, Pager, SearchBox, UserState } from '@/components/ui';
import type { Page } from '@/lib/api';
import { fmtAgo, fmtCount, fmtDate } from '@/lib/format';
import { Users, type AdminUser, type UserFilter } from '@/lib/users';

const LIMIT = 50;
const FILTERS: { value: UserFilter; label: string }[] = [
  { value: 'people', label: 'People' },
  { value: 'bots', label: 'Bots' },
  { value: 'suspended', label: 'Suspended or blocked' },
  { value: 'all', label: 'Everyone' },
];

export default function UsersPage() {
  const [filter, setFilter] = useState<UserFilter>('people');
  const [q, setQ] = useState('');
  const [offset, setOffset] = useState(0);
  const [page, setPage] = useState<Page<AdminUser, UserFilter> | null>(null);
  const [error, setError] = useState<string | null>(null);

  const load = useCallback(async () => {
    try {
      setPage(await Users.list(filter, q, offset, LIMIT));
      setError(null);
    } catch (e: any) {
      setError(e?.message ?? 'Could not load the users');
    }
  }, [filter, q, offset]);
  useEffect(() => void load(), [load]);
  useEffect(() => setOffset(0), [filter, q]);

  return (
    <>
      <div className="pagehead">
        <div>
          <h1>Users</h1>
          <p>Open anyone to see everything they did and act on it.</p>
        </div>
        <SearchBox placeholder="Search name, username or email" onSearch={setQ} />
      </div>
      <Chips items={FILTERS.map((f) => ({ ...f, count: page?.meta.counts[f.value] }))} value={filter} onChange={setFilter} />
      {error && <div className="err" style={{ marginTop: 14 }}>{error}</div>}
      {!page && !error && <p className="muted" style={{ marginTop: 18 }}>Loading…</p>}
      {page && (
        <div className="panel" style={{ marginTop: 16 }}>
          {page.data.map((u) => (
            <Link key={u.id} href={`/users/${u.id}`} className="userrow">
              <Avatar name={u.display_name} url={u.photo_url} />
              <div className="who2">
                <b>{u.display_name}</b>
                <span>@{u.username}{u.city ? `, ${u.city}` : ''}</span>
              </div>
              <span className="muted wide">{u.email ?? ''}</span>
              <span className="muted wide num">{fmtCount(u.follower_count)} followers</span>
              <span className="muted mid">{u.is_bot ? `Joined ${fmtDate(u.created_at)}` : `Seen ${fmtAgo(u.last_active_at)}`}</span>
              <span className="mid"><Kind bot={u.is_bot} /></span>
              <UserState user={u} />
            </Link>
          ))}
          {page.data.length === 0 && <p className="empty">{q ? `Nobody matches "${q}".` : 'Nobody here.'}</p>}
        </div>
      )}
      {page && <Pager offset={offset} limit={LIMIT} total={page.meta.total} onMove={setOffset} />}
    </>
  );
}
