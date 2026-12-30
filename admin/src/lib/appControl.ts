'use client';

import { api } from './api';

export interface AppSettings {
  android_latest: string | null;
  android_min: string | null;
  ios_latest: string | null;
  ios_min: string | null;
  android_store_url: string | null;
  ios_store_url: string | null;
  suggest_update: boolean;
  force_update: boolean;
  update_message: string | null;
  maintenance: boolean;
  maintenance_message: string | null;
  notice_on: boolean;
  notice_text: string | null;
  support_whatsapp: string | null;
  privacy_url: string | null;
  terms_url: string | null;
  allow_posting: boolean;
  allow_chat: boolean;
  allow_tournaments: boolean;
  allow_go_live: boolean;
  allow_signups: boolean;
}

export interface AppControlData extends AppSettings {
  updated_at: string;
  versions: { platform: string; version: string | null; phones: number }[];
}

export const AppControl = {
  get: () => api.get<AppControlData>('/admin/app-config'),
  save: (patch: Partial<AppSettings>) => api.patch('/admin/app-config', patch),
};
