'use client';

import type { TournamentForm } from '@/lib/tournaments';
import { PhotoField } from '../ui';

interface Props {
  value: TournamentForm;
  onChange: (value: TournamentForm) => void;
  /** Landings exist, so the dates stay. */
  datesLocked?: boolean;
}

/** Everything about a tournament that can be written. */
export default function TournamentFields({ value: f, onChange, datesLocked }: Props) {
  const set = <K extends keyof TournamentForm>(k: K, v: TournamentForm[K]) => onChange({ ...f, [k]: v });
  const number = (k: 'num_days' | 'pigeon_count', label: string, max: number) => (
    <div>
      <label htmlFor={k}>{label}</label>
      <input id={k} className="field" type="number" min={1} max={max} value={f[k] || ''} onChange={(e) => set(k, Number(e.target.value))} />
    </div>
  );
  const input = (k: 'fly_time' | 'end_time' | 'start_date', label: string, type: string, disabled = false) => (
    <div>
      <label htmlFor={k}>{label}</label>
      <input id={k} className="field" type={type} disabled={disabled} value={f[k]} onChange={(e) => set(k, e.target.value)} />
    </div>
  );
  const long = (k: 'rules' | 'description', label: string) => (
    <>
      <label htmlFor={k}>{label}</label>
      <textarea id={k} className="field" rows={3} maxLength={5000} value={f[k] ?? ''} onChange={(e) => set(k, e.target.value || null)} />
    </>
  );
  return (
    <>
      <div className="fields">
        <div>
          <label htmlFor="title">Name</label>
          <input id="title" className="field" maxLength={120} value={f.title} onChange={(e) => set('title', e.target.value)} />
        </div>
        <div>
          <label htmlFor="organizer_contact">Organizer contact</label>
          <input id="organizer_contact" className="field" maxLength={40} value={f.organizer_contact ?? ''} onChange={(e) => set('organizer_contact', e.target.value || null)} />
        </div>
        {input('start_date', 'Start date', 'date', datesLocked)}
        <div>
          <label htmlFor="schedule_type">Flies</label>
          <select id="schedule_type" className="field" disabled={datesLocked} value={f.schedule_type} onChange={(e) => set('schedule_type', e.target.value as TournamentForm['schedule_type'])}>
            <option value="every_day">Every day</option>
            <option value="alternate_days">Every second day</option>
          </select>
        </div>
        {number('num_days', 'Days', 31)}
        {number('pigeon_count', 'Pigeons each', 1000)}
        {input('fly_time', 'Fly time', 'time')}
        {input('end_time', 'End time', 'time')}
      </div>
      {datesLocked && (
        <p className="fieldhint">Landings are written, so the start date stays. A new fly time counts every flight again.</p>
      )}
      <PhotoField label="Cover photo" value={f.cover_url} onChange={(v) => set('cover_url', v)} />
      {long('rules', 'Rules')}
      {long('description', 'Description')}
    </>
  );
}

export const formReady = (f: TournamentForm) =>
  !!f.title.trim() && !!f.start_date && !!f.fly_time && !!f.end_time && f.num_days >= 1 && f.pigeon_count >= 1;
