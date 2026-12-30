'use client';

import { useState } from 'react';
import { fmtDateTime, fmtTimeIn } from '@/lib/format';
import { lateText, type LandingChange, type Tournament } from '@/lib/tournaments';

const FIRST = 3;

function changeTitle(c: LandingChange, t: Tournament): string {
  const at = (iso: string) => fmtTimeIn(iso, t.timezone);
  if (c.action === 'delete') return `${c.participant_name}: ${c.pigeon_name} was deleted${c.old_landing ? ` (came home ${at(c.old_landing)})` : ''}`;
  if (c.old_landing && c.new_landing && c.old_landing !== c.new_landing) {
    return `${c.participant_name}: the time of ${c.pigeon_name} was changed from ${at(c.old_landing)} to ${at(c.new_landing)}`;
  }
  return `${c.participant_name}: ${c.old_name} was renamed to ${c.pigeon_name}`;
}

/** What could be cheating: times changed afterwards or entered late. */
export default function Problems({ t, busy, onUndo }: { t: Tournament; busy: boolean; onUndo: (change: LandingChange) => void }) {
  const [all, setAll] = useState(false);
  const total = t.changes.length + t.late.length;
  if (total === 0) {
    if (!t.has_results) return null;
    return (
      <div className="panel allgood">
        <span aria-hidden>✓</span>
        <p><b>Nothing suspicious.</b> The organizer changed no time and entered none late.</p>
      </div>
    );
  }
  const items = [
    ...t.changes.map((c) => (
      <div key={c.id} className="check">
        <b>{changeTitle(c, t)}</b>
        <span>Day {c.day_number ?? '?'}. The organizer did this on {fmtDateTime(c.at)}.</span>
        {!t.is_deleted && (
          <button className="linkbtn" disabled={busy} onClick={() => onUndo(c)}>{c.action === 'delete' ? 'Put it back' : 'Put the old one back'}</button>
        )}
      </div>
    )),
    ...t.late.map((l) => (
      <div key={l.flight_id} className="check">
        <b>{l.participant_name}: {l.pigeon_name} was entered {lateText(l.minutes_late)} late</b>
        <span>Day {l.day_number}. It came home {fmtTimeIn(l.landing_time, t.timezone)}, but was entered {fmtDateTime(l.written_at)}.</span>
      </div>
    )),
  ];
  return (
    <div className="panel problems">
      <h2>{total === 1 ? '1 thing' : `${total} things`} to check</h2>
      {all ? items : items.slice(0, FIRST)}
      {total > FIRST && (
        <div className="listfoot">
          <button className="btn ghost sm" onClick={() => setAll(!all)}>{all ? 'Show less' : `Show all ${total}`}</button>
        </div>
      )}
    </div>
  );
}
