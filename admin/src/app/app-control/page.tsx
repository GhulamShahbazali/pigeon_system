'use client';

import { askFirst } from '@/components/ConfirmHost';
import { useEffect, useState } from 'react';
import PhonePreview from '@/components/PhonePreview';
import UpdateReach from '@/components/UpdateReach';
import { SwitchRow } from '@/components/ui';
import { AppControl, type AppControlData, type AppSettings } from '@/lib/appControl';

type TextKey = { [K in keyof AppSettings]: AppSettings[K] extends string | null ? K : never }[keyof AppSettings];
type SwitchKey = { [K in keyof AppSettings]: AppSettings[K] extends boolean ? K : never }[keyof AppSettings];

const FEATURES: [SwitchKey, string][] = [
  ['allow_posting', 'Adding posts'],
  ['allow_chat', 'Chat and voice messages'],
  ['allow_tournaments', 'Creating tournaments'],
  ['allow_go_live', 'Going live with a record'],
  ['allow_signups', 'New sign ups'],
];

export default function AppControlPage() {
  const [saved, setSaved] = useState<AppControlData | null>(null);
  const [draft, setDraft] = useState<Partial<AppSettings>>({});
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [said, setSaid] = useState(false);

  const load = async () => {
    try {
      setSaved(await AppControl.get());
      setDraft({});
    } catch (e: any) {
      setError(e?.message ?? 'Could not load the settings');
    }
  };
  useEffect(() => void load(), []);

  if (!saved) return error ? <div className="err">{error}</div> : <p className="muted">Loading…</p>;

  const now: AppSettings = { ...saved, ...draft };
  const changed = Object.keys(draft).length > 0;
  const set = <K extends keyof AppSettings>(key: K, value: AppSettings[K]) => {
    setSaid(false);
    setDraft((d) => {
      const next = { ...d, [key]: value };
      if ((saved[key] ?? '') === (value ?? '')) delete next[key];
      return next;
    });
  };

  async function save() {
    if (draft.maintenance && !(await askFirst({ title: 'Close the app for everyone?', text: 'Nobody can use the app until you turn this off again.', button: 'Close the app', danger: true }))) return;
    if (draft.force_update && !(await askFirst({ title: 'Force everyone to update?', text: `Phones older than ${now.android_min ?? 'the oldest allowed version'} cannot open the app until they update.`, button: 'Force the update', danger: true }))) return;
    setBusy(true);
    setError(null);
    try {
      await AppControl.save(draft);
      await load();
      setSaid(true);
    } catch (e: any) {
      setError(e?.message ?? 'It was not saved. Try again.');
    } finally {
      setBusy(false);
    }
  }

  const input = (key: TextKey, label: string, placeholder = '', hidden = false) => (
    <div>
      <label htmlFor={key} className={hidden ? 'sr' : ''}>{label}</label>
      <input id={key} className="field" placeholder={placeholder} value={now[key] ?? ''} onChange={(e) => set(key, e.target.value)} />
    </div>
  );
  const toggle = (key: SwitchKey, title: string, hint?: string) => (
    <SwitchRow key={key} title={title} hint={hint} on={now[key]} onChange={(v) => set(key, v)} />
  );

  return (
    <>
      <div className="pagehead">
        <div>
          <h1>App control</h1>
          <p>Changes reach open apps within seconds. Dialogs show in app version 1.1.0 and newer.</p>
        </div>
        <div className="acts">
          {said && <span className="tag ok">Saved</span>}
          {changed && <button className="btn ghost sm" onClick={() => setDraft({})}>Undo</button>}
          <button className="btn sm" disabled={!changed || busy} onClick={save}>{busy ? 'Saving…' : 'Save changes'}</button>
        </div>
      </div>
      {error && <div className="err">{error}</div>}

      <div className="cols even">
        <div className="panel padded">
          <h2>Versions</h2>
          <div className="versions">
            <span />
            <span>Newest</span>
            <span>Oldest allowed</span>
            <b>Android</b>
            {input('android_latest', 'Android newest', '1.1.0', true)}
            {input('android_min', 'Android oldest allowed', '1.0.0', true)}
            <b>iPhone</b>
            {input('ios_latest', 'iPhone newest', '1.1.0', true)}
            {input('ios_min', 'iPhone oldest allowed', '1.0.0', true)}
          </div>
          {toggle('suggest_update', 'Suggest an update', 'Anyone older than the newest version. They can skip it.')}
          {toggle('force_update', 'Force an update', 'Older than the oldest allowed cannot open the app.')}
          <UpdateReach settings={now} versions={saved.versions} />
          <label htmlFor="update_message">Update message</label>
          <textarea id="update_message" className="field" rows={2} maxLength={500} value={now.update_message ?? ''} onChange={(e) => set('update_message', e.target.value)} />
          {input('android_store_url', 'Android download link', 'https://')}
          {input('ios_store_url', 'iPhone download link', 'https://')}
          <h3 className="sub">Versions people have now</h3>
          {saved.versions.length === 0 && <p className="muted">No phones yet.</p>}
          {saved.versions.map((v) => (
            <div key={`${v.platform}${v.version}`} className="kv">
              <span>{v.platform === 'ios' ? 'iPhone' : 'Android'} {v.version ?? 'unknown'}</span>
              <b className="num">{v.phones} {v.phones === 1 ? 'phone' : 'phones'}</b>
            </div>
          ))}
        </div>

        <div className="stack">
          <div className="panel padded">
            <h2>Features</h2>
            {FEATURES.map(([key, title]) => toggle(key, title))}
          </div>
          <div className="panel padded">
            <h2>Maintenance</h2>
            {toggle('maintenance', 'Close the app for everyone', 'For repairs. Turn it off to open the app again.')}
            <label htmlFor="maintenance_message">What people read</label>
            <textarea id="maintenance_message" className="field" rows={2} maxLength={500} value={now.maintenance_message ?? ''} onChange={(e) => set('maintenance_message', e.target.value)} />
            {now.maintenance && (
              <div style={{ marginTop: 18 }}>
                <PhonePreview dialog={{ tone: 'brand', icon: '⚙', title: 'We will be back soon', message: now.maintenance_message ?? '', action: 'Try again' }} />
              </div>
            )}
          </div>
          <div className="panel padded">
            <h2>Notice on Home</h2>
            {toggle('notice_on', 'Show it')}
            {input('notice_text', 'Text')}
          </div>
          <div className="panel padded">
            <h2>Contact and links</h2>
            {input('support_whatsapp', 'Support WhatsApp', '+92 300 0000000')}
            {input('privacy_url', 'Privacy policy link', 'https://')}
            {input('terms_url', 'Terms link', 'https://')}
          </div>
        </div>
      </div>
    </>
  );
}
