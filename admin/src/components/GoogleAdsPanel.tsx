'use client';

import { FormEvent, useEffect, useState } from 'react';
import { UNIT_KINDS, type GoogleAds, type GoogleAdsPatch, type UnitKind } from '@/lib/ads';
import { SwitchRow, Toggle } from './ui';

type Save = (patch: GoogleAdsPatch, text?: string) => void;

const KINDS: Record<UnitKind, [title: string, hint: string]> = {
  banner: ['Banner', 'At the bottom of screens without the bottom menu'],
  native: ['Native advanced', 'Between posts and in the tournament list, looks like a card'],
  interstitial: ['Interstitial', 'Over the whole screen, when someone goes back to a screen'],
  rewarded: ['Rewarded', 'In the app\'s settings: watch one, then see no ads for a while'],
  rewarded_interstitial: ['Rewarded interstitial', 'Takes turns with the interstitial. The app asks first, they can say no'],
  app_open: ['App open', 'While the app opens, or when they come back to it'],
};

export const KIND_TITLES = Object.fromEntries(UNIT_KINDS.map((k) => [k, KINDS[k][0]])) as Record<UnitKind, string>;

const USUAL: [key: string, label: string][] = [
  ['tournament', 'Tournament'], ['winner', 'Tournament winner'], ['my_tournaments', 'My tournaments'], ['post', 'Post'],
  ['live_record', 'Record'], ['profile', 'Someone\'s profile'], ['notifications', 'Notifications'], ['inbox', 'Messages'],
  ['requests', 'Message requests'], ['search', 'Search'], ['find_friends', 'Find friends'], ['settings', 'Settings'],
  ['edit_profile', 'Edit profile'], ['language', 'Language'], ['notification_settings', 'Notification settings'],
];
const RISKY: [key: string, label: string][] = [
  ['chat', 'Chat'], ['create_post', 'New post'], ['create_tournament', 'New tournament'], ['add_record', 'New record'],
];
export const SCREENS = [...USUAL, ...RISKY];

export const plural = (n: number, one: string) => `${n} ${one}${n === 1 ? '' : 's'}`;
type TimeKey = 'every_screens' | 'minutes_between' | 'app_open_hours' | 'reward_minutes';
const TIMES: { key: TimeKey; title: string; hint: string; from: number[]; say: (n: number) => string }[] = [
  { key: 'every_screens', title: 'Ad over the whole screen', hint: 'Once after this many opened screens', from: [3, 4, 6, 8, 12, 20], say: (n) => plural(n, 'screen') },
  { key: 'minutes_between', title: 'Pause between two of them', hint: 'Never sooner than this', from: [1, 2, 3, 5, 10, 30], say: (n) => plural(n, 'minute') },
  { key: 'app_open_hours', title: 'App open ad', hint: 'At most once in', from: [1, 2, 4, 8, 24], say: (n) => plural(n, 'hour') },
  { key: 'reward_minutes', title: 'Reward for watching an ad', hint: 'No ads at all for', from: [10, 15, 30, 60, 120, 1440], say: (n) => (n % 60 ? plural(n, 'minute') : plural(n / 60, 'hour')) },
];

function UnitRow({ kind, google, busy, save }: { kind: UnitKind; google: GoogleAds; busy: boolean; save: Save }) {
  const [title, hint] = KINDS[kind];
  const { id, on } = google.units[kind];
  const [text, setText] = useState(id);
  useEffect(() => setText(id), [id]);
  const changed = text.trim() !== id;
  const submit = (e: FormEvent) => {
    e.preventDefault();
    if (changed) save({ units: { [kind]: { id: text } } }, `${title} ID saved`);
  };
  return (
    <form className="unitrow" onSubmit={submit}>
      <div>
        <b>{title}</b>
        <span>{hint}</span>
      </div>
      <Toggle label={title} on={on} disabled={busy} onChange={(next) => save({ units: { [kind]: { on: next } } }, `${title} is ${next ? 'on' : 'off'}`)} />
      <div className="unitid">
        <input className="field" aria-label={`${title} ad unit ID`} placeholder="ca-app-pub-…/…" spellCheck={false} autoComplete="off" value={text} onChange={(e) => setText(e.target.value)} />
        {changed && <button className="btn sm" disabled={busy}>Save</button>}
      </div>
      {!id && !changed && on && !google.test && <p className="fieldhint bad">Shows nothing until you add its ID.</p>}
    </form>
  );
}

export function GoogleAdsTimes({ google, busy, save }: { google: GoogleAds; busy: boolean; save: Save }) {
  return (
    <div className="panel padded">
      <h2>How often Google ads show</h2>
      {TIMES.map(({ key, title, hint, from, say }) => (
        <div key={key} className="switchrow">
          <div>
            <b>{title}</b>
            <span>{hint}</span>
          </div>
          <select className="field small" aria-label={title} disabled={busy} value={google[key]} onChange={(e) => save({ [key]: Number(e.target.value) })}>
            {[...new Set([...from, google[key]])].sort((a, b) => a - b).map((n) => <option key={n} value={n}>{say(n)}</option>)}
          </select>
        </div>
      ))}
    </div>
  );
}

/** AdMob: the keys, what is on, and on which screens. */
export default function GoogleAdsPanel({ google, busy, save }: { google: GoogleAds; busy: boolean; save: Save }) {
  const banner = (key: string, label: string) => (
    <SwitchRow
      key={key}
      title={label}
      on={!google.banner_off.includes(key)}
      disabled={busy}
      onChange={(on) => save({ banner_off: on ? google.banner_off.filter((k) => k !== key) : [...google.banner_off, key] }, `Banner on ${label}: ${on ? 'on' : 'off'}`)}
    />
  );
  return (
    <>
      <div className="panel padded">
        <SwitchRow title="Google ads (AdMob)" hint="All six kinds below at once" on={google.on} disabled={busy} onChange={(on) => save({ on }, on ? 'Google ads are on' : 'Google ads are off')} />
        <SwitchRow title="Test ads" hint="Everyone sees Google's sample ads, which earn nothing. Turn it off when the app is in the store" on={google.test} disabled={busy} onChange={(test) => save({ test }, test ? 'Test ads' : 'Real ads')} />
        {google.on && !google.test && <div className="hintbox">Real ads are showing. Never tap them yourself: Google closes accounts for that. To try something out, turn on Test ads.</div>}
        <h3 className="sub">Ad unit IDs</h3>
        {UNIT_KINDS.map((k) => <UnitRow key={k} kind={k} google={google} busy={busy} save={save} />)}
      </div>
      <div className="panel padded">
        <h2>Banner on each screen</h2>
        <div className="screens">{USUAL.map(([key, label]) => banner(key, label))}</div>
        <h3 className="sub">Better left off</h3>
        <p className="fieldhint">People type and tap here. Google counts taps by mistake against you.</p>
        <div className="screens">{RISKY.map(([key, label]) => banner(key, label))}</div>
      </div>
    </>
  );
}
