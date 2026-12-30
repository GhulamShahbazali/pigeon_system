'use client';

import { useEffect, useState } from 'react';
import { Confirm } from './ui';

interface Question {
  title: string;
  /** What happens, and whether it can be put back. */
  text: string;
  /** The word on the button that does it. */
  button: string;
  /** Takes something away. */
  danger?: boolean;
}
type Asked = Question & { answer: (yes: boolean) => void };

let show: ((q: Asked) => void) | null = null;

/** Asks before something is done. True only when the button was pressed. */
export const askFirst = (q: Question) => new Promise<boolean>((answer) => (show ? show({ ...q, answer }) : answer(false)));

/** Shows the questions of [askFirst]. Once, in the layout. */
export default function ConfirmHost() {
  const [q, setQ] = useState<Asked | null>(null);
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
  return <Confirm title={q.title} text={q.text} button={q.button} danger={q.danger} onClose={() => close(false)} onYes={() => close(true)} />;
}
