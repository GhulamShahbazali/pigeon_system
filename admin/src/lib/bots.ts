'use client';

import { api } from './api';

// ── types (mirror backend snake_case — api/11-bots-admin.md) ──────────────────
export interface BotConfig {
  enabled: boolean;
  tickIntervalSec: number;
  gapWindowSec: number;
  postsPerMin: number;
  botPostCooldownMin: number;
  likesPerMin: number;
  newestBiasPct: number;
  maxBotLikesPerPost: number;
  viewsPerMin: number;
  viewBatchSize: number;
  followsPerMin: number;
  tournamentsPerDay: number;
  recordsPerDay: number;
}
export interface Overview {
  enabled: boolean;
  active_source: 'schedule' | 'manual';
  total_bots: number;
  awake_now: number;
  now_hour: number;
  /** For every hour of today, Pakistan time. */
  hours: Record<BotMetric, number[]>;
  hours_so_far: number;
  worked_hours: number;
  today: Record<BotMetric | 'tournaments' | 'records', number>;
  per_day: { tournaments: number; records: number };
  live_records_now: number;
}
export type BotMetric = 'posts' | 'likes' | 'views' | 'follows';
export interface RosterItem {
  id: string;
  display_name: string;
  username: string;
  photo_url: string | null;
  country_code: string | null;
  city: string | null;
  active_start_hour: number | null;
  active_end_hour: number | null;
  follower_count: number;
  awake_now: boolean;
}
export interface ContentPools {
  tournamentTitles: number;
  cities: number;
  countries: string[];
  photos: { desi: string[]; racing: string[]; medicine: string[] };
  racingShare: number;
  captionList: string[];
}

export const Bots = {
  overview: () => api.get<Overview>('/admin/bots/overview'),
  config: () => api.get<BotConfig>('/admin/bots/config'),
  updateConfig: (patch: Partial<BotConfig>) => api.patch<BotConfig>('/admin/bots/config', patch),
  roster: (q: string, offset: number, limit: number) =>
    api.page<RosterItem, never>(`/admin/bots/roster?q=${encodeURIComponent(q)}&offset=${offset}&limit=${limit}`),
  setSource: (source: 'schedule' | 'manual') => api.post('/admin/bots/active-source', { source }),
  source: () => api.get<{ source: 'schedule' | 'manual' }>('/admin/bots/active-source'),
  picked: () => api.get<string[]>('/admin/bots/manual-selection'),
  pick: (ids: string[]) => api.post('/admin/bots/manual-selection', { ids }),
  content: () => api.get<ContentPools>('/admin/bots/content'),
};
