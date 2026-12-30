'use client';

import { api } from './api';

export type SafetyTab = 'waiting' | 'auto' | 'reported' | 'settled';
export type SafetyKind = 'betting' | 'abuse' | 'illegal' | 'word' | 'result' | 'devices' | 'flood';
export type SafetyStep = 'nothing' | 'warn' | 'suspend_1' | 'suspend_7' | 'suspend_30' | 'block';
export type SafetyAction = 'remove' | 'warn' | 'block' | 'ok' | 'undo';
export type ReportReason = 'spam' | 'abuse' | 'inappropriate' | 'other' | 'betting' | 'cheating';

export interface SafetyCase {
  id: string;
  source: 'auto' | 'people';
  kind: SafetyKind;
  reasons: ReportReason[];
  notes: string[];
  count: number;
  at: string;
  status: 'open' | 'reviewed' | 'actioned' | 'dismissed';
  target_type: 'post' | 'tournament' | 'user' | 'message' | 'record';
  target_id: string;
  title: string | null;
  text: string | null;
  image_url: string | null;
  is_hidden: boolean;
  is_gone: boolean;
  tournament_id: string | null;
  detail: {
    match?: string;
    where?: 'message' | 'profile';
    what?: 'late' | 'changed' | 'post' | 'tournament' | 'message';
    minutes?: number;
    loft?: string | null;
    pigeon?: string;
    day?: number | null;
    old?: string;
    new?: string;
    timezone?: string;
    people?: { id: string; display_name: string; username: string }[];
  } | null;
  user: { id: string; display_name: string; username: string; photo_url: string | null; strikes: number; state: 'active' | 'suspended' | 'blocked' } | null;
  next_step: SafetyStep;
}

export interface SafetySettings {
  catch_betting: boolean;
  catch_abuse: boolean;
  catch_illegal: boolean;
  catch_results: boolean;
  catch_devices: boolean;
  catch_flood: boolean;
  words: string[];
  first_step: SafetyStep;
  second_step: SafetyStep;
  third_step: SafetyStep;
  ask_before_block: boolean;
}

export const STEPS: { value: SafetyStep; label: string }[] = [
  { value: 'nothing', label: 'Nothing' },
  { value: 'warn', label: 'Send a warning' },
  { value: 'suspend_1', label: 'Suspend 1 day' },
  { value: 'suspend_7', label: 'Suspend 7 days' },
  { value: 'suspend_30', label: 'Suspend 30 days' },
  { value: 'block', label: 'Block' },
];

export const Safety = {
  list: (tab: SafetyTab, offset: number, limit: number) =>
    api.page<SafetyCase, 'waiting' | 'auto' | 'reported'>(`/admin/safety?tab=${tab}&offset=${offset}&limit=${limit}`),
  act: (id: string, action: SafetyAction, block = false) =>
    api.post<{ step: SafetyStep; applied: boolean }>(`/admin/safety/${id}/${action}`, { block }),
  settings: () => api.get<SafetySettings>('/admin/safety/settings'),
  save: (b: Partial<SafetySettings>) => api.patch<SafetySettings>('/admin/safety/settings', b),
};
