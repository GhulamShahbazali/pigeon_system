'use client';

import { api } from './api';

export interface Split {
  real: number;
  bots: number;
}
export interface Dashboard {
  people: Split;
  tournaments: Split;
  posts: Split;
  live_records: Split;
  suspended: number;
  new_people: { day: string; count: number }[];
  phones: { version: string | null; count: number }[];
  bots: { enabled: boolean; total: number; awake: number; worked_hours: number; hours_so_far: number };
  safety: { waiting: number; auto: number; reported: number };
}

export type RecordFilter = 'live' | 'finished' | 'people' | 'bots';
export interface FlightRecord {
  id: string;
  date: string;
  fly_time: string;
  is_live: boolean;
  is_deleted: boolean;
  went_live_at: string | null;
  ended_at: string | null;
  total_pigeons: number;
  returned: number;
  average_seconds: number | null;
  view_count: number;
  like_count: number;
  timezone: string;
  user: { id: string; display_name: string; username: string; photo_url: string | null; is_bot: boolean };
  pigeons: { id: string; name: string; landing_time: string; duration_seconds: number }[];
}

export type LogKind = 'all' | 'people' | 'content' | 'settings';
export interface LogEntry {
  id: string;
  at: string;
  by: string | null;
  action: string;
  target_type: string;
  target_id: string;
  target_name: string | null;
  note: string | null;
}

export type BroadcastKind = 'notification' | 'message' | 'update';
export interface Audience {
  who: 'everyone' | 'country' | 'platform' | 'inactive';
  value?: string;
}
export interface BroadcastDraft {
  kind: BroadcastKind;
  title: string;
  body: string;
  strict: boolean;
  audience: Audience;
  opens: { type: 'tournament' | 'post' | 'link'; value: string } | null;
  send_at?: string | null;
}
export interface Broadcast {
  id: string;
  kind: BroadcastKind;
  title: string | null;
  body: string | null;
  strict: boolean;
  audience: Audience;
  send_at: string;
  sent_at: string | null;
  state: 'waiting' | 'sending' | 'sent' | 'cancelled';
  recipients: number;
}

const page = (offset: number, limit: number) => `offset=${offset}&limit=${limit}`;

export const Admin = {
  dashboard: () => api.get<Dashboard>('/admin/overview'),
  log: (kind: LogKind, offset: number, limit: number) => api.page<LogEntry, never>(`/admin/log?kind=${kind}&${page(offset, limit)}`),
};

export const Records = {
  list: (filter: RecordFilter, q: string, offset: number, limit: number) =>
    api.page<FlightRecord, RecordFilter, { private_count: number }>(`/admin/records?filter=${filter}&q=${encodeURIComponent(q)}&${page(offset, limit)}`),
  end: (id: string) => api.post(`/admin/records/${id}/end`),
  remove: (id: string) => api.del(`/admin/records/${id}`),
};

export const Broadcasts = {
  list: (offset: number, limit: number) => api.page<Broadcast, never>(`/admin/broadcasts?${page(offset, limit)}`),
  countries: () => api.get<{ code: string; people: number }[]>('/admin/broadcasts/countries'),
  reach: (a: Audience) => api.post<{ people: number; phones: number }>('/admin/broadcasts/reach', a),
  send: (b: BroadcastDraft) => api.post<{ id: string }>('/admin/broadcasts', b),
  tryOn: (username: string, b: BroadcastDraft) => api.post('/admin/broadcasts/try', { ...b, username }),
  cancel: (id: string) => api.post(`/admin/broadcasts/${id}/cancel`),
};
