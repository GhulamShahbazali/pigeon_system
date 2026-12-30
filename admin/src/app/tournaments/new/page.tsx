'use client';

import { useState } from 'react';
import Link from 'next/link';
import { useRouter } from 'next/navigation';
import TournamentFields, { formReady } from '@/components/tournament/TournamentFields';
import { Tournaments, type TournamentForm } from '@/lib/tournaments';

const EMPTY: TournamentForm = {
  title: '',
  description: null,
  rules: null,
  cover_url: null,
  organizer_contact: null,
  start_date: '',
  num_days: 1,
  schedule_type: 'every_day',
  pigeon_count: 7,
  fly_time: '06:00',
  end_time: '18:00',
};

export default function NewTournamentPage() {
  const router = useRouter();
  const [form, setForm] = useState(EMPTY);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);

  async function create() {
    setBusy(true);
    setError(null);
    try {
      const { id } = await Tournaments.create(form);
      router.push(`/tournaments/${id}`);
    } catch (e: any) {
      setError(e?.message ?? 'It was not created. Try again.');
      setBusy(false);
    }
  }

  return (
    <>
      <Link href="/tournaments" className="back">Back to tournaments</Link>
      <div className="pagehead">
        <div>
          <h1>New tournament</h1>
          <p>You are the organizer. Add the lofts after creating it.</p>
        </div>
      </div>
      {error && <div className="err">{error}</div>}
      <div className="panel padded">
        <TournamentFields value={form} onChange={setForm} />
        <button className="btn" style={{ marginTop: 20 }} disabled={busy || !formReady(form)} onClick={create}>
          {busy ? 'Creating…' : 'Create tournament'}
        </button>
      </div>
    </>
  );
}
