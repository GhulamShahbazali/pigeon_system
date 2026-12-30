'use client';

import { api } from './api';
import type { AdminPost } from './posts';
import type { TournamentRow } from './tournaments';

export type UserFilter = 'people' | 'bots' | 'suspended' | 'all';
export type ActivityKind = 'all' | 'tournaments' | 'posts' | 'records' | 'social';

export interface AdminUser {
  id: string;
  display_name: string;
  username: string;
  email: string | null;
  photo_url: string | null;
  city: string | null;
  country_code: string | null;
  role: 'user' | 'superadmin';
  is_bot: boolean;
  state: 'active' | 'suspended' | 'blocked';
  suspended_until: string | null;
  follower_count: number;
  created_at: string;
  last_active_at: string | null;
}

export interface Notice {
  id: string;
  kind: 'warning' | 'message' | 'update';
  title: string | null;
  body: string | null;
  reason: string | null;
  strict: boolean;
  created_at: string;
  acked_at: string | null;
  cancelled_at: string | null;
}

export interface AdminUserDetail extends AdminUser {
  bio: string | null;
  auth_provider: string;
  language_code: string;
  timezone: string;
  following_count: number;
  content_hidden: boolean;
  devices: { platform: string; app_version: string | null; last_used_at: string; gets_notifications: boolean }[];
  counts: {
    tournaments: number;
    posts: number;
    records: number;
    live_records: number;
    reports: number;
    warnings: number;
    suspensions: number;
  };
  reports: { id: string; target_type: string; reason: string; note: string | null; status: string; created_at: string }[];
  notices: Notice[];
  suspensions: {
    id: string;
    title: string | null;
    reason: string | null;
    until: string | null;
    created_at: string;
    lifted_at: string | null;
  }[];
  notes: { id: string; text: string; created_at: string }[];
}

export interface ActivityEvent {
  type: string;
  at: string;
  text: string | null;
  target_type: string | null;
  target_id: string | null;
  /** What it is about; null when it no longer exists. */
  post: AdminPost | null;
  tournament: TournamentRow | null;
  person: AdminUser | null;
  record: {
    total_pigeons: number;
    returned: number;
    is_live: boolean;
    is_deleted: boolean;
    like_count: number;
    view_count: number;
  } | null;
}

const at = (id: string) => `/admin/users/${id}`;

export const Users = {
  list: (filter: UserFilter, q: string, offset: number, limit: number) =>
    api.page<AdminUser, UserFilter>(
      `/admin/users?filter=${filter}&q=${encodeURIComponent(q)}&offset=${offset}&limit=${limit}`,
    ),
  get: (id: string) => api.get<AdminUserDetail>(at(id)),
  activity: (id: string, kind: ActivityKind) => api.get<ActivityEvent[]>(`${at(id)}/activity?kind=${kind}`),
  edit: (id: string, b: { display_name: string; username: string; bio: string | null; city: string | null }) =>
    api.patch(at(id), b),
  warn: (id: string, b: { title: string; body: string; reason: string; push: boolean }) => api.post(`${at(id)}/warn`, b),
  message: (id: string, b: { title: string; body: string; push: boolean }) => api.post(`${at(id)}/message`, b),
  notify: (id: string, b: { title: string; body: string }) => api.post(`${at(id)}/notify`, b),
  askUpdate: (id: string, b: { title: string; body: string; strict: boolean }) => api.post(`${at(id)}/ask-update`, b),
  takeBack: (id: string, noticeId: string) => api.del(`${at(id)}/notices/${noticeId}`),
  /** Without an end it is a block. */
  suspend: (id: string, b: { title: string; message: string; suspended_until?: string; hide_content?: boolean }) =>
    api.post(`${at(id)}/suspend`, b),
  restore: (id: string) => api.post(`${at(id)}/unsuspend`),
  signOut: (id: string) => api.post(`${at(id)}/sign-out`),
  remove: (id: string, username: string) => api.del(at(id), { username }),
  addNote: (id: string, text: string) => api.post(`${at(id)}/notes`, { text }),
  deleteNote: (id: string, noteId: string) => api.del(`${at(id)}/notes/${noteId}`),
};
