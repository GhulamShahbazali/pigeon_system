'use client';

import { useState } from 'react';
import { Bots, type BotConfig } from '@/lib/bots';
import { useAdminPage } from '@/lib/useAdminPage';

type Key = Exclude<keyof BotConfig, 'enabled'>;
interface Knob {
  key: Key;
  title: string;
  hint: string;
  unit: string;
  min: number;
  /** The slider ends here; the server allows a little more. */
  max: number;
}

const MAIN: Knob[] = [
  { key: 'postsPerMin', title: 'New posts', hint: 'Only when people have not posted enough themselves', unit: 'a minute', min: 0, max: 10 },
  { key: 'likesPerMin', title: 'Likes', hint: 'Newest posts get most of them', unit: 'a minute', min: 0, max: 300 },
  { key: 'viewsPerMin', title: 'Views', hint: 'Bots looking at posts', unit: 'a minute', min: 0, max: 1000 },
  { key: 'followsPerMin', title: 'Follows', hint: 'People get a notification for each', unit: 'a minute', min: 0, max: 30 },
  { key: 'tournamentsPerDay', title: 'Tournaments', hint: 'Announced 3 to 14 days ahead', unit: 'a day', min: 0, max: 40 },
  { key: 'recordsPerDay', title: 'Flight records', hint: 'Bots go live with their pigeons', unit: 'a day', min: 0, max: 60 },
];
const FINE: Knob[] = [
  { key: 'maxBotLikesPerPost', title: 'Most bot likes on one post', hint: 'So no post looks famous by mistake', unit: 'likes', min: 0, max: 200 },
  { key: 'newestBiasPct', title: 'Likes for the newest posts', hint: 'The rest goes to older posts', unit: '%', min: 0, max: 100 },
  { key: 'botPostCooldownMin', title: 'Rest after a post', hint: 'The same bot does not post again before', unit: 'minutes', min: 0, max: 240 },
  { key: 'gapWindowSec', title: 'Looks back over', hint: 'Counts the posts of this time to see if more are needed', unit: 'seconds', min: 30, max: 3600 },
  { key: 'viewBatchSize', title: 'Posts looked at in one go', hint: 'For each view', unit: 'posts', min: 1, max: 50 },
  { key: 'tickIntervalSec', title: 'Works every', hint: 'Lower is smoother but more work for the server', unit: 'seconds', min: 1, max: 60 },
];

export default function Speed() {
  const { data, error, said, busy, run } = useAdminPage(() => Bots.config(), []);
  const [draft, setDraft] = useState<Partial<BotConfig>>({});
  const [fine, setFine] = useState(false);
  if (!data) return error ? <div className="err">{error}</div> : <p className="muted">Loading…</p>;

  const changed = Object.keys(draft).length > 0;
  const row = (k: Knob) => {
    const value = draft[k.key] ?? data[k.key];
    return (
      <div key={k.key} className="knob">
        <label htmlFor={k.key}>
          {k.title}
          <span>{k.hint}</span>
        </label>
        <input
          id={k.key}
          type="range"
          min={k.min}
          max={Math.max(k.max, data[k.key])}
          value={value}
          onChange={(e) => {
            const n = Number(e.target.value);
            setDraft(({ [k.key]: _, ...rest }) => (n === data[k.key] ? rest : { ...rest, [k.key]: n }));
          }}
        />
        <b className="num">{value} <small>{k.unit}</small></b>
      </div>
    );
  };

  return (
    <>
      {error && <div className="err">{error}</div>}
      <div className="panel">
        <div className="panel-head">
          <h2>How much they do</h2>
          <div className="acts">
            {changed && <button className="btn ghost sm" onClick={() => setDraft({})}>Undo</button>}
            <button
              className="btn sm"
              disabled={!changed || busy}
              onClick={async () => {
                if (await run(() => Bots.updateConfig(draft), 'Saved. The bots follow it at once.')) setDraft({});
              }}
            >
              {busy ? 'Saving…' : 'Save changes'}
            </button>
          </div>
        </div>
        {MAIN.map(row)}
        {fine && FINE.map(row)}
        <div className="listfoot">
          <button type="button" className="linkbtn" aria-expanded={fine} onClick={() => setFine(!fine)}>{fine ? 'Hide fine tuning' : `Fine tuning (${FINE.length} more)`}</button>
        </div>
      </div>
      {said && <div className="said" role="status">{said}</div>}
    </>
  );
}
