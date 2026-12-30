'use client';

import { api } from './api';
import { fmtFlew } from './format';

export type TournamentFilter = 'all' | 'people' | 'bots' | 'running' | 'coming' | 'finished' | 'deleted';
export type TournamentAction = 'end' | 'reopen' | 'feature' | 'unfeature' | 'hide' | 'show' | 'delete' | 'restore';
export type Phase = 'upcoming' | 'live' | 'day_break' | 'completed';
export type Schedule = 'every_day' | 'alternate_days';

export interface Organizer {
  id: string;
  display_name: string;
  username: string;
  photo_url: string | null;
  is_bot: boolean;
  is_admin: boolean;
}

export interface TournamentRow {
  id: string;
  title: string;
  cover_url: string | null;
  phase: Phase;
  start_date: string;
  num_days: number;
  days_flown: number;
  pigeon_count: number;
  lofts: number;
  like_count: number;
  view_count: number;
  is_featured: boolean;
  is_hidden: boolean;
  is_deleted: boolean;
  organizer: Organizer;
}

export interface Day {
  id: string;
  day_number: number;
  date: string;
  state: 'past' | 'today' | 'coming';
}

export interface Loft {
  id: string;
  /** By order of joining, not the position. */
  loft_number: number;
  name: string;
  photo_url: string | null;
  contact_no: string | null;
  phone: string | null;
  address: string | null;
  total_seconds: number | null;
  landed: number;
  to_check: number;
  days: { day_id: string; total_seconds: number; landed: number; to_check: number }[];
}

export interface LandingChange {
  id: string;
  action: 'add' | 'edit' | 'delete';
  participant_name: string;
  day_number: number | null;
  pigeon_name: string;
  old_name: string | null;
  old_landing: string | null;
  new_landing: string | null;
  at: string;
}

export interface Tournament {
  id: string;
  title: string;
  description: string | null;
  rules: string | null;
  cover_url: string | null;
  organizer_contact: string | null;
  schedule_type: Schedule;
  num_days: number;
  pigeon_count: number;
  fly_time: string;
  end_time: string;
  start_date: string;
  timezone: string;
  phase: Phase;
  is_ended: boolean;
  is_featured: boolean;
  is_hidden: boolean;
  is_deleted: boolean;
  has_results: boolean;
  like_count: number;
  view_count: number;
  follower_count: number;
  created_at: string;
  organizer: Organizer;
  days: Day[];
  participants: Loft[];
  late: {
    flight_id: string;
    participant_name: string;
    day_number: number;
    pigeon_name: string;
    landing_time: string;
    written_at: string;
    minutes_late: number;
  }[];
  changes: LandingChange[];
  history: HistoryEntry[];
}

export interface HistoryEntry {
  type: string;
  at: string;
  text: string | null;
  /** Type `home`: what one loft's pigeons did on one day, first home first. */
  loft_day: {
    name: string;
    photo_url: string | null;
    is_removed: boolean;
    day_number: number | null;
    total_seconds: number;
    pigeons: { name: string; landing_time: string; duration_seconds: number }[];
  } | null;
}

export interface Landing {
  id: string;
  participant_id: string;
  pigeon_name: string;
  landing_time: string;
  duration_seconds: number;
  written_at: string;
  by_admin: boolean;
  minutes_late: number;
  changed_from: string | null;
}

export interface TournamentForm {
  title: string;
  description: string | null;
  rules: string | null;
  cover_url: string | null;
  organizer_contact: string | null;
  start_date: string;
  num_days: number;
  schedule_type: Schedule;
  pigeon_count: number;
  fly_time: string;
  end_time: string;
}

export type LoftForm = Pick<Loft, 'name' | 'photo_url' | 'contact_no' | 'phone' | 'address'>;

const at = (id: string, pid?: string, fid?: string) =>
  `/admin/tournaments/${id}${pid ? `/participants/${pid}` : ''}${fid ? `/flights/${fid}` : ''}`;

export const Tournaments = {
  list: (o: { filter: TournamentFilter; q: string; offset: number; limit: number }) =>
    api.page<TournamentRow, TournamentFilter>(
      `/admin/tournaments?filter=${o.filter}&q=${encodeURIComponent(o.q)}&offset=${o.offset}&limit=${o.limit}`,
    ),
  get: (id: string) => api.get<Tournament>(at(id)),
  day: (id: string, dayId: string) => api.get<Landing[]>(`${at(id)}/days/${dayId}`),
  edit: (id: string, patch: Partial<TournamentForm>) => api.patch(at(id), patch),
  act: (id: string, action: TournamentAction) => api.post(`${at(id)}/actions/${action}`),
  undo: (id: string, changeId: string) => api.post(`${at(id)}/changes/${changeId}/undo`),
  addLoft: (id: string, loft: LoftForm) =>
    api.post<{ id: string }>(`${at(id)}/participants`, Object.fromEntries(Object.entries(loft).filter(([, v]) => v))),
  editLoft: (id: string, pid: string, loft: LoftForm) => api.patch(at(id, pid), loft),
  removeLoft: (id: string, pid: string) => api.del(at(id, pid)),
  addLanding: (id: string, pid: string, b: { day_id: string; pigeon_name: string; time: string }) =>
    api.post(`${at(id, pid)}/flights`, b),
  editLanding: (id: string, pid: string, fid: string, b: { pigeon_name?: string; time?: string }) =>
    api.patch(at(id, pid, fid), b),
  deleteLanding: (id: string, pid: string, fid: string) => api.del(at(id, pid, fid)),
  /** The signed-in admin becomes the organizer. */
  create: (b: TournamentForm) =>
    api.post<{ id: string }>('/tournaments', Object.fromEntries(Object.entries(b).filter(([, v]) => v !== null))),
};

export const lateText = (minutes: number) => (minutes >= 60 ? fmtFlew(minutes * 60) : `${minutes} ${minutes === 1 ? 'minute' : 'minutes'}`);

export const PHASE: Record<Phase, { label: string; tone: string }> = {
  upcoming: { label: 'Coming', tone: 'amber' },
  live: { label: 'Flying today', tone: 'ok' },
  day_break: { label: 'Day break', tone: 'amber' },
  completed: { label: 'Finished', tone: 'grey' },
};
