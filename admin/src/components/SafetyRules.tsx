'use client';

import { useEffect, useState } from 'react';
import { Safety, STEPS, type SafetySettings, type SafetyStep } from '@/lib/safety';
import { SwitchRow } from './ui';

type SwitchKey = { [K in keyof SafetySettings]: SafetySettings[K] extends boolean ? K : never }[keyof SafetySettings];

const CATCH: [SwitchKey, string, string?][] = [
  ['catch_betting', 'Betting and money', 'Posts, tournaments, messages and names'],
  ['catch_abuse', 'Threats and bad language', 'In English, Urdu, Roman Urdu, Hindi and Arabic. In a private chat only threats.'],
  ['catch_illegal', 'Selling drugs or weapons'],
  ['catch_results', 'Changed or late results', 'Landing changed by, or written after, more than 1 hour'],
  ['catch_devices', 'Many accounts on one phone', 'More than 3'],
  ['catch_flood', 'Too many posts or messages', '10 posts in 10 minutes, 40 messages in a minute, 5 tournaments in an hour'],
];
const TIMES: ['first_step' | 'second_step' | 'third_step', string][] = [
  ['first_step', 'First time'],
  ['second_step', 'Second time'],
  ['third_step', 'Third time'],
];

/** What is caught by itself and what happens next. Every change is saved at once. */
export default function SafetyRules() {
  const [s, setS] = useState<SafetySettings | null>(null);
  const [error, setError] = useState<string | null>(null);
  const [word, setWord] = useState('');

  useEffect(() => {
    Safety.settings().then(setS).catch((e) => setError(e.message));
  }, []);

  async function save(patch: Partial<SafetySettings>): Promise<boolean> {
    const before = s;
    setS((now) => now && { ...now, ...patch });
    try {
      setS(await Safety.save(patch));
      setError(null);
      return true;
    } catch (e: any) {
      setS(before);
      setError(e?.message ?? 'It was not saved. Try again.');
      return false;
    }
  }

  if (!s) return error ? <div className="err">{error}</div> : <div className="panel"><p className="empty">Loading…</p></div>;
  return (
    <div className="stack">
      {error && <div className="err">{error}</div>}
      <div className="panel padded">
        <h2>Caught by itself</h2>
        {CATCH.map(([key, title, hint]) => <SwitchRow key={key} title={title} hint={hint} on={s[key]} onChange={(on) => void save({ [key]: on })} />)}
        <label htmlFor="word">Words that are never allowed</label>
        <div className="words">
          {s.words.map((w) => (
            <span key={w}>
              {w}
              <button type="button" aria-label={`Allow ${w} again`} onClick={() => void save({ words: s.words.filter((x) => x !== w) })}>×</button>
            </span>
          ))}
        </div>
        <form
          className="addword"
          onSubmit={async (e) => {
            e.preventDefault();
            if (word.trim() && (await save({ words: [...s.words, word.trim().toLowerCase()] }))) setWord('');
          }}
        >
          <input id="word" className="field" maxLength={40} placeholder="Another word" value={word} onChange={(e) => setWord(e.target.value)} />
          <button className="btn ghost sm" disabled={word.trim().length < 3}>Add a word</button>
        </form>
      </div>
      <div className="panel padded">
        <h2>When someone breaks the rules</h2>
        {TIMES.map(([key, label]) => (
          <div key={key} className="steprow">
            <label htmlFor={key}>{label}</label>
            <select id={key} className="field" value={s[key]} onChange={(e) => void save({ [key]: e.target.value as SafetyStep })}>
              {STEPS.map((x) => <option key={x.value} value={x.value}>{x.label}</option>)}
            </select>
          </div>
        ))}
        <SwitchRow title="Ask me before blocking" hint="Nobody is blocked by mistake" on={s.ask_before_block} onChange={(on) => void save({ ask_before_block: on })} />
      </div>
    </div>
  );
}
