'use client';

import { useState } from 'react';
import AdDialog from '@/components/AdDialog';
import AdMap from '@/components/AdMap';
import GoogleAdsPanel, { GoogleAdsTimes } from '@/components/GoogleAdsPanel';
import { AdPreview } from '@/components/PhonePreview';
import { Confirm, Cover, Toggle } from '@/components/ui';
import { adState, Ads, type AdsPatch, type AdsSettings, type GoogleAdsPatch, type OwnAd } from '@/lib/ads';
import { fmtCount, fmtDate } from '@/lib/format';
import { useAdminPage } from '@/lib/useAdminPage';

const STATE = { running: ['Running', 'ok'], soon: ['Starts later', 'blue'], over: ['Over', 'grey'], off: ['Off', 'grey'] } as const;

type SwitchKey = { [K in keyof AdsSettings]: AdsSettings[K] extends boolean ? K : never }[keyof AdsSettings];
interface Place {
  key: SwitchKey;
  title: string;
  hint: string;
  pick?: { key: 'posts_gap' | 'full_screen_per_day'; from: number[]; say: (n: number) => string };
}
const PLACES: Place[] = [
  { key: 'between_posts', title: 'Between posts', hint: 'Your own or Google\'s, after every', pick: { key: 'posts_gap', from: [5, 8, 12, 20], say: (n) => `${n} posts` } },
  { key: 'tournament_list', title: 'Tournament list', hint: 'Your own or Google\'s, a small one after every 5 tournaments' },
  { key: 'tournament_page', title: 'Bottom of tournament page', hint: 'A thin banner with your own ad' },
  { key: 'full_screen', title: 'Full screen', hint: 'Your own ad when they leave a tournament, at most', pick: { key: 'full_screen_per_day', from: [1, 2, 3, 5], say: (n) => `${n} a day` } },
  { key: 'app_open', title: 'When the app opens', hint: 'Your own ad. Google\'s then stays away at the start' },
];

export default function AdsPage() {
  const { data, error, said, busy, run } = useAdminPage(() => Ads.get(), []);
  const [editing, setEditing] = useState<OwnAd | 'new' | null>(null);
  const [removing, setRemoving] = useState<OwnAd | null>(null);
  if (!data) return error ? <div className="err">{error}</div> : <p className="muted">Loading…</p>;
  const { settings: s, ads } = data;
  const save = (patch: AdsPatch, text = 'Saved') => void run(() => Ads.save(patch), text);
  const saveGoogle = (google: GoogleAdsPatch, text?: string) => save({ google }, text);
  const running = ads.filter((a) => adState(a) === 'running');

  return (
    <>
      <div className="pagehead">
        <div>
          <h1>Ads</h1>
          <p>Choose where ads appear and how often. Open apps follow within seconds. Your own ads show in app version 1.2.0 and newer, Google ads in 1.3.0 and newer.</p>
        </div>
        <div className="acts">
          <b>{s.enabled ? 'Ads are on' : 'Ads are off'}</b>
          <Toggle label="Ads are on" on={s.enabled} disabled={busy} onChange={(enabled) => save({ enabled }, enabled ? 'Ads are on' : 'Nobody sees ads')} />
        </div>
      </div>
      {error && <div className="err">{error}</div>}
      {s.enabled && !running.length && !s.google.on && <div className="hintbox" style={{ margin: '0 0 16px' }}>Ads are on, but Google ads are off and none of your own is running.</div>}
      <div className="cols" style={{ marginTop: 0 }}>
        <div className="stack">
          <AdMap s={s} ownRunning={running.length > 0} />
          <GoogleAdsPanel google={s.google} busy={busy} save={saveGoogle} />
          <div className="panel padded">
            <h2>Where ads appear</h2>
            {PLACES.map(({ key, title, hint, pick }) => (
              <div key={key} className="switchrow">
                <div>
                  <b>{title}</b>
                  <span>{hint}</span>
                </div>
                {pick && (
                  <select className="field small" aria-label={hint} disabled={busy} value={s[pick.key]} onChange={(e) => save({ [pick.key]: Number(e.target.value) })}>
                    {[...new Set([...pick.from, s[pick.key]])].sort((a, b) => a - b).map((n) => <option key={n} value={n}>{pick.say(n)}</option>)}
                  </select>
                )}
                <Toggle label={title} on={s[key]} disabled={busy} onChange={(on) => save({ [key]: on })} />
              </div>
            ))}
          </div>
          <div className="panel">
            <h2>Your own ads</h2>
            {ads.length === 0 && <p className="empty">No ads yet. Add the shops and feed makers who pay you.</p>}
            {ads.map((a) => {
              const [label, tone] = STATE[adState(a)];
              return (
                <div key={a.id} className="adrow">
                  <Cover url={a.image_url} />
                  <div className="who2">
                    <b>{a.title}</b>
                    <span>Shown {fmtCount(a.view_count)} {a.view_count === 1 ? 'time' : 'times'}, tapped {fmtCount(a.click_count)}{a.ends_at ? `, until ${fmtDate(a.ends_at)}` : ''}</span>
                  </div>
                  <span className={`tag ${tone}`}>{label}</span>
                  <div className="acts">
                    <button className="btn ghost sm" onClick={() => setEditing(a)}>Edit</button>
                    <button className="btn ghost sm redtext" onClick={() => setRemoving(a)}>Delete</button>
                  </div>
                </div>
              );
            })}
            <div className="listfoot"><button className="btn sm" onClick={() => setEditing('new')}>Add an ad</button></div>
          </div>
        </div>
        <div className="stack">
          <div className="panel previewbox"><AdPreview ad={running[0] ?? ads[0] ?? null} /></div>
          <GoogleAdsTimes google={s.google} busy={busy} save={saveGoogle} />
          <div className="panel padded">
            <h2>Which ad shows</h2>
            <p className="muted" style={{ lineHeight: 1.55 }}>While one of your own ads is running, it takes the places between posts and tournaments. When none is running, Google fills them. The banner at the bottom of a screen is always Google&apos;s.</p>
          </div>
        </div>
      </div>
      {editing && (
        <AdDialog
          ad={editing === 'new' ? null : editing}
          onClose={() => setEditing(null)}
          onSaved={() => {
            setEditing(null);
            void run(async () => undefined, 'Saved');
          }}
        />
      )}
      {removing && (
        <Confirm
          danger
          title={`Delete ${removing.title}?`}
          text="It disappears from the app and from this list. To stop it only for a while, open Edit and turn it off."
          button="Delete ad"
          onClose={() => setRemoving(null)}
          onYes={() => {
            const { id } = removing;
            setRemoving(null);
            void run(() => Ads.remove(id), 'Deleted');
          }}
        />
      )}
      {said && <div className="said" role="status">{said}</div>}
    </>
  );
}
