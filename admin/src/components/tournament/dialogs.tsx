'use client';

import { useState } from 'react';
import { clockIn } from '@/lib/format';
import type { Landing, Loft, LoftForm, Tournament, TournamentForm } from '@/lib/tournaments';
import { Modal, PhotoField } from '../ui';
import TournamentFields, { formReady } from './TournamentFields';

/** A window with one form. [save] throws to keep it open with the reason. */
function FormModal(p: {
  title: string;
  hint?: string;
  button: string;
  ready: boolean;
  wide?: boolean;
  onClose: () => void;
  save: () => Promise<void>;
  children: React.ReactNode;
}) {
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);
  async function submit() {
    setBusy(true);
    setError(null);
    try {
      await p.save();
    } catch (e: any) {
      setError(e?.message ?? 'It was not saved. Try again.');
      setBusy(false);
    }
  }
  return (
    <Modal
      title={p.title}
      hint={p.hint}
      onClose={p.onClose}
      footer={
        <>
          <button type="button" className="btn ghost sm" onClick={p.onClose}>Cancel</button>
          <button type="button" className="btn sm" disabled={busy || !p.ready} onClick={submit}>{busy ? 'Saving…' : p.button}</button>
        </>
      }
    >
      <div className={`modal-body ${p.wide ? 'one' : 'single'}`}>
        <div>
          {error && <div className="err">{error}</div>}
          {p.children}
        </div>
      </div>
    </Modal>
  );
}

export function EditTournament({ t, onClose, save }: { t: Tournament; onClose: () => void; save: (f: Partial<TournamentForm>) => Promise<void> }) {
  const start: TournamentForm = {
    title: t.title,
    description: t.description,
    rules: t.rules,
    cover_url: t.cover_url,
    organizer_contact: t.organizer_contact,
    start_date: t.start_date,
    num_days: t.num_days,
    schedule_type: t.schedule_type,
    pigeon_count: t.pigeon_count,
    fly_time: t.fly_time.slice(0, 5),
    end_time: t.end_time.slice(0, 5),
  };
  const [form, setForm] = useState(start);
  const changed = Object.fromEntries(
    (Object.keys(form) as (keyof TournamentForm)[]).filter((k) => form[k] !== start[k]).map((k) => [k, form[k]]),
  );
  return (
    <FormModal
      title="Edit tournament"
      button="Save changes"
      wide
      ready={formReady(form) && Object.keys(changed).length > 0}
      onClose={onClose}
      save={() => save(changed)}
    >
      <TournamentFields value={form} onChange={setForm} datesLocked={t.has_results} />
    </FormModal>
  );
}

export function LoftDialog({ loft, onClose, save }: { loft?: Loft; onClose: () => void; save: (f: LoftForm) => Promise<void> }) {
  const [f, setF] = useState<LoftForm>({
    name: loft?.name ?? '',
    photo_url: loft?.photo_url ?? null,
    contact_no: loft?.contact_no ?? null,
    phone: loft?.phone ?? null,
    address: loft?.address ?? null,
  });
  const field = (k: 'name' | 'contact_no' | 'phone' | 'address', label: string, max: number) => (
    <>
      <label htmlFor={k}>{label}</label>
      <input id={k} className="field" maxLength={max} value={f[k] ?? ''} onChange={(e) => setF({ ...f, [k]: e.target.value || null })} />
    </>
  );
  return (
    <FormModal title={loft ? `Edit ${loft.name}` : 'Add a loft'} button={loft ? 'Save changes' : 'Add loft'} ready={!!f.name?.trim()} onClose={onClose} save={() => save(f)}>
      {field('name', 'Name', 80)}
      {field('contact_no', 'Contact number', 40)}
      {field('phone', 'Phone', 40)}
      {field('address', 'Address', 200)}
      <PhotoField label="Photo" value={f.photo_url} onChange={(photo_url) => setF({ ...f, photo_url })} />
    </FormModal>
  );
}

export function LandingDialog(p: {
  loft: string;
  day: number;
  timezone: string;
  landing?: Landing;
  onClose: () => void;
  save: (f: { pigeon_name: string; time?: string }) => Promise<void>;
}) {
  const was = p.landing ? clockIn(p.landing.landing_time, p.timezone) : '';
  const [name, setName] = useState(p.landing?.pigeon_name ?? '');
  const [time, setTime] = useState(was);
  return (
    <FormModal
      title={p.landing ? `Edit ${p.landing.pigeon_name}` : 'Add a pigeon'}
      hint={`${p.loft}, day ${p.day}. The old time is kept in the history.`}
      button={p.landing ? 'Save changes' : 'Add pigeon'}
      ready={!!name.trim() && !!time}
      onClose={p.onClose}
      // An untouched time is not sent, so its seconds stay.
      save={() => p.save({ pigeon_name: name.trim(), time: time === was ? undefined : time })}
    >
      <label htmlFor="pigeon">Pigeon</label>
      <input id="pigeon" className="field" maxLength={80} value={name} onChange={(e) => setName(e.target.value)} />
      <label htmlFor="landed">Landed at</label>
      <input id="landed" className="field" type="time" value={time} onChange={(e) => setTime(e.target.value)} />
    </FormModal>
  );
}
