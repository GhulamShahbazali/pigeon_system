'use client';

import { useState } from 'react';
import { Ads, NEW_AD, type AdForm, type OwnAd } from '@/lib/ads';
import { AdPreview } from './PhonePreview';
import { Modal, PhotoField, SwitchRow } from './ui';

/** The date on this computer, for a date field. */
const dateOf = (iso: string | null) => (iso ? new Intl.DateTimeFormat('en-CA').format(new Date(iso)) : '');
/** From the first minute of the day, or until its last. */
const toIso = (date: string, end: boolean) => (date ? new Date(`${date}T${end ? '23:59:59' : '00:00:00'}`).toISOString() : null);

export default function AdDialog({ ad, onClose, onSaved }: { ad: OwnAd | null; onClose: () => void; onSaved: () => void }) {
  const [form, setForm] = useState<AdForm>(() => {
    if (!ad) return NEW_AD;
    const { title, body, image_url, link_url, button_text, active, starts_at, ends_at } = ad;
    return { title, body, image_url, link_url, button_text, active, starts_at, ends_at };
  });
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const set = <K extends keyof AdForm>(key: K, value: AdForm[K]) => setForm((f) => ({ ...f, [key]: value }));

  async function save() {
    setBusy(true);
    setError(null);
    try {
      await (ad ? Ads.edit(ad.id, form) : Ads.add(form));
      onSaved();
    } catch (e: any) {
      setError(e?.message ?? 'It was not saved. Try again.');
      setBusy(false);
    }
  }

  const input = (key: 'title' | 'body' | 'link_url' | 'button_text', label: string, max: number, placeholder = '') => (
    <>
      <label htmlFor={`ad-${key}`}>{label}</label>
      <input id={`ad-${key}`} className="field" maxLength={max} placeholder={placeholder} value={form[key] ?? ''} onChange={(e) => set(key, e.target.value)} />
    </>
  );

  return (
    <Modal
      title={ad ? 'Edit ad' : 'Add an ad'}
      onClose={onClose}
      footer={
        <>
          <button type="button" className="btn ghost sm" onClick={onClose}>Cancel</button>
          <button type="button" className="btn sm" disabled={busy || !form.title.trim()} onClick={() => void save()}>{busy ? 'Saving…' : ad ? 'Save changes' : 'Add ad'}</button>
        </>
      }
    >
      <div className="modal-body">
        <div>
          {error && <div className="err">{error}</div>}
          {input('title', 'Name', 60, 'Al Madina Pigeon Feed')}
          {input('body', 'Text', 140, 'Fresh race mix, delivered')}
          <PhotoField label="Photo" value={form.image_url} onChange={(url) => set('image_url', url)} />
          {input('link_url', 'What opens when they tap', 500, 'https://wa.me/923001234567')}
          {input('button_text', 'Button text', 24, 'See more')}
          <div className="fields">
            <div>
              <label htmlFor="ad-from">From</label>
              <input id="ad-from" type="date" className="field" value={dateOf(form.starts_at)} onChange={(e) => set('starts_at', toIso(e.target.value, false))} />
            </div>
            <div>
              <label htmlFor="ad-until">Until</label>
              <input id="ad-until" type="date" className="field" value={dateOf(form.ends_at)} onChange={(e) => set('ends_at', toIso(e.target.value, true))} />
            </div>
          </div>
          <p className="fieldhint">Leave the dates empty to run it from now on, without an end.</p>
          <SwitchRow title="Show this ad" on={form.active} onChange={(on) => set('active', on)} />
        </div>
        <div className="modal-side">
          <span className="muted">Between posts</span>
          <AdPreview ad={form} />
        </div>
      </div>
    </Modal>
  );
}
