'use client';

import { useEffect, useState } from 'react';

interface Question {
  title: string;
  /** What happens, and whether it can be put back. */
  text: string;
  /** The word on the button that does it. */
  button: string;
  /** Takes something away. */
  danger?: boolean;
}

let show: ((q: Question & { answer: (yes: boolean) => void }) => void) | null = null;

/** Asks before something is done. True only when the button was pressed. */
export const askFirst = (q: Question) => new Promise<boolean>((answer) => (show ? show({ ...q, answer }) : answer(false)));

/** Shows the questions of [askFirst]. Once, in the layout. */
export default function ConfirmHost() {
  const [q, setQ] = useState<(Question & { answer: (yes: boolean) => void }) | null>(null);
  useEffect(() => {
    show = setQ;
    return () => {
      show = null;
    };
  }, []);
  useEffect(() => {
    if (!q) return;
    // Before the window underneath hears it, so only the question closes.
    const key = (e: KeyboardEvent) => {
      if (e.key !== 'Escape') return;
      e.stopPropagation();
      q.answer(false);
      setQ(null);
    };
    window.addEventListener('keydown', key, true);
    return () => window.removeEventListener('keydown', key, true);
  }, [q]);
  if (!q) return null;
  const close = (yes: boolean) => {
    q.answer(yes);
    setQ(null);
  };
  return (
    <div className="overlay ask" onMouseDown={(e) => e.target === e.currentTarget && close(false)}>
      <div className="modal" role="alertdialog" aria-modal aria-label={q.title} aria-describedby="ask-text">
        <div className="ask-in">
          <b>{q.title}</b>
          <p id="ask-text">{q.text}</p>
        </div>
        <div className="modal-foot">
          <button type="button" className="btn ghost sm" autoFocus onClick={() => close(false)}>Cancel</button>
          <button type="button" className={`btn sm ${q.danger ? 'red' : ''}`} onClick={() => close(true)}>{q.button}</button>
        </div>
      </div>
    </div>
  );
}
