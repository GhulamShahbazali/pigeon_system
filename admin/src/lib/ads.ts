'use client';

import { api } from './api';

export interface AdsSettings {
  enabled: boolean;
  between_posts: boolean;
  posts_gap: number;
  tournament_list: boolean;
  tournament_page: boolean;
  full_screen: boolean;
  full_screen_per_day: number;
  app_open: boolean;
}

export interface AdForm {
  title: string;
  body: string | null;
  image_url: string | null;
  link_url: string | null;
  button_text: string | null;
  active: boolean;
  starts_at: string | null;
  ends_at: string | null;
}
export interface OwnAd extends AdForm {
  id: string;
  view_count: number;
  click_count: number;
}

export const NEW_AD: AdForm = { title: '', body: null, image_url: null, link_url: null, button_text: null, active: true, starts_at: null, ends_at: null };

export const Ads = {
  get: () => api.get<{ settings: AdsSettings; ads: OwnAd[] }>('/admin/ads'),
  save: (patch: Partial<AdsSettings>) => api.patch('/admin/ads/settings', patch),
  add: (ad: AdForm) => api.post<{ id: string }>('/admin/ads', ad),
  edit: (id: string, ad: AdForm) => api.patch(`/admin/ads/${id}`, ad),
  remove: (id: string) => api.del(`/admin/ads/${id}`),
};

export type AdState = 'off' | 'soon' | 'over' | 'running';
export function adState(a: OwnAd): AdState {
  if (!a.active) return 'off';
  if (a.ends_at && Date.parse(a.ends_at) <= Date.now()) return 'over';
  return a.starts_at && Date.parse(a.starts_at) > Date.now() ? 'soon' : 'running';
}
