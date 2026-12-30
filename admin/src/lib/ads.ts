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
  google: GoogleAds;
}

export const UNIT_KINDS = ['banner', 'native', 'interstitial', 'rewarded', 'rewarded_interstitial', 'app_open'] as const;
export type UnitKind = (typeof UNIT_KINDS)[number];
interface AdUnit {
  id: string;
  on: boolean;
}
/** AdMob, as stored on the server (backend: modules/ads/google-ads.ts). */
export interface GoogleAds {
  on: boolean;
  test: boolean;
  units: Record<UnitKind, AdUnit>;
  every_screens: number;
  minutes_between: number;
  reward_minutes: number;
  app_open_hours: number;
  banner_off: string[];
}
export type GoogleAdsPatch = Partial<Omit<GoogleAds, 'units'>> & { units?: Partial<Record<UnitKind, Partial<AdUnit>>> };
export type AdsPatch = Partial<Omit<AdsSettings, 'google'>> & { google?: GoogleAdsPatch };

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
  save: (patch: AdsPatch) => api.patch('/admin/ads/settings', patch),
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
