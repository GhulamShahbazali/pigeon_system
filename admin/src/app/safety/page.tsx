'use client';

import { useState } from 'react';
import Link from 'next/link';
import SafetyRules from '@/components/SafetyRules';
import { Avatar, Chips, Confirm, Cover, Pager } from '@/components/ui';
import { fmtDateTime, fmtTimeIn } from '@/lib/format';
import { Safety, type SafetyAction, type SafetyCase, type SafetyKind, type SafetyStep, type SafetyTab } from '@/lib/safety';
import { useAdminPage } from '@/lib/useAdminPage';

const PAGE = 20;
const KIND: Record<SafetyKind, [string, string]> = {
  betting: ['Betting', 'bad'],
  abuse: ['Bad language', 'bad'],
  illegal: ['Drugs or weapons', 'bad'],
  word: ['Word not allowed', 'bad'],
  result: ['Results', 'amber'],
  devices: ['Many accounts', 'amber'],
  flood: ['Too many at once', 'amber'],
};
const REASON = { spam: 'Spam', abuse: 'Bad language', inappropriate: 'Not suitable', other: 'Other', betting: 'Betting', cheating: 'Cheating' };
const THING = { post: 'Post', tournament: 'Tournament', user: 'Account', message: 'Message', record: 'Record' };
const ENDED = { open: 'Waiting', reviewed: 'Looked at', actioned: 'Dealt with', dismissed: 'Nothing wrong' };

/** What happened, in one sentence. */
function story(c: SafetyCase): string {
  const d = c.detail;
  if (c.is_gone && !c.text && !c.title) return 'It is not there any more.';
  if (c.source === 'auto') {
    if (d?.what === 'changed' && d.old && d.new) {
      const at = (iso: string) => fmtTimeIn(iso, d.timezone ?? 'Asia/Karachi');
      return `${d.pigeon} of ${d.loft ?? 'a loft'} was changed from ${at(d.old)} to ${at(d.new)} by the organizer, day ${d.day}.`;
    }
    if (d?.what === 'late') return `${c.count === 1 ? 'One landing was' : `${c.count} landings were`} written more than an hour late by the organizer.`;
    if (c.kind === 'devices') return `${d?.people?.length ?? 0} accounts are used on one phone.`;
    if (c.kind === 'flood') return `Tried to send too many ${d?.what}s at once${c.count > 1 ? `, ${c.count} times` : ''}. The rest was stopped.`;
    if (d?.where === 'message') return `${c.count === 1 ? 'One private message was' : `${c.count} private messages were`} stopped. The text of a chat is not kept.`;
    if (d?.where === 'profile') return `Tried to use it as their name or bio: "${c.text}"`;
  }
  return c.text ? `"${c.text}"` : c.title ?? 'No text';
}

function heading(c: SafetyCase): string {
  const who = c.user?.display_name ?? 'someone who left';
  if (c.target_type === 'user') return who;
  if (c.target_type === 'tournament') return `${c.title ?? 'Tournament'}, run by ${who}`;
  return `${THING[c.target_type]} by ${who}`;
}

const STEP_TEXT: Record<SafetyStep, string> = {
  nothing: 'Nothing happens to the account.',
  warn: 'They get a warning they must read.',
  suspend_1: 'They are suspended for 1 day.',
  suspend_7: 'They are suspended for 7 days.',
  suspend_30: 'They are suspended for 30 days.',
  block: 'They are blocked.',
};

export default function SafetyPage() {
  const [tab, setTab] = useState<SafetyTab>('waiting');
  const [offset, setOffset] = useState(0);
  const [asking, setAsking] = useState<{ c: SafetyCase; action: 'remove' | 'block' | 'warn' } | null>(null);
  const { data, error, said, busy, run } = useAdminPage(() => Safety.list(tab, offset, PAGE), [tab, offset]);
  const counts = data?.meta.counts;

  const act = (c: SafetyCase, action: SafetyAction, block = false) => {
    setAsking(null);
    const done = { remove: 'Removed', warn: 'Warning sent', block: 'Blocked', ok: c.is_hidden ? 'It shows in the app again' : 'Settled', undo: 'The old time is back' };
    void run(() => Safety.act(c.id, action, block), done[action]);
  };

  return (
    <>
      <div className="pagehead">
        <div>
          <h1>Safety</h1>
          <p>Bad posts and tournaments are hidden first, then wait here for you to decide. Photos are not checked by itself.</p>
        </div>
      </div>
      {error && <div className="err">{error}</div>}
      <Chips<SafetyTab>
        value={tab}
        onChange={(t) => {
          setTab(t);
          setOffset(0);
        }}
        items={[
          { value: 'waiting', label: 'Waiting', count: counts?.waiting },
          { value: 'auto', label: 'Caught by itself', count: counts?.auto },
          { value: 'reported', label: 'Reported by people', count: counts?.reported },
          { value: 'settled', label: 'Settled' },
        ]}
      />
      <div className="cols">
        <div>
          <div className="panel">
            {!data && !error && <p className="empty">Loading…</p>}
            {data?.data.length === 0 && <p className="empty">{tab === 'settled' ? 'Nothing was settled yet.' : 'Nothing is waiting for you.'}</p>}
            {data?.data.map((c) => <Case key={c.id} c={c} busy={busy} act={act} ask={(action) => setAsking({ c, action })} />)}
          </div>
          {data && <Pager offset={offset} limit={PAGE} total={data.meta.total} onMove={setOffset} />}
        </div>
        <SafetyRules />
      </div>
      {asking && <Decide {...asking} onClose={() => setAsking(null)} act={act} />}
      {said && <div className="said" role="status">{said}</div>}
    </>
  );
}

function Case({ c, busy, act, ask }: { c: SafetyCase; busy: boolean; act: (c: SafetyCase, a: SafetyAction) => void; ask: (a: 'remove' | 'block' | 'warn') => void }) {
  const [label, tone] = KIND[c.kind];
  const open = c.status === 'open';
  const hasContent = c.target_type !== 'user' && !c.is_gone;
  const isResult = c.kind === 'result' && c.source === 'auto';
  const from = c.source === 'auto' ? (c.is_hidden ? 'Hidden by itself' : 'Caught by itself') : `Reported by ${c.count} ${c.count === 1 ? 'person' : 'people'}`;
  return (
    <div className="case">
      {c.image_url || c.target_type === 'tournament' ? <Cover url={c.image_url} /> : <Avatar name={c.user?.display_name ?? '?'} url={c.user?.photo_url ?? null} size={58} />}
      <div className="case-in">
        <div className="tags">
          {(c.source === 'people' ? c.reasons.map((r) => REASON[r]) : [label]).map((t) => <span key={t} className={`tag ${tone}`}>{t}</span>)}
          {!open && <span className="tag grey">{ENDED[c.status]}</span>}
          <span className="muted">{from}, {fmtDateTime(c.at)}</span>
        </div>
        <b>{c.user ? <Link href={`/users/${c.user.id}`}>{heading(c)}</Link> : heading(c)}</b>
        <p>{story(c)}</p>
        {c.notes.map((n, i) => <p key={i} className="muted">They wrote: {n}</p>)}
        {!!c.detail?.people?.length && (
          <p>{c.detail.people.map((p) => <Link key={p.id} className="linkbtn" href={`/users/${p.id}`}>@{p.username}</Link>)}</p>
        )}
        {!!c.user?.strikes && <p className="muted">Broke the rules {c.user.strikes === 1 ? 'once' : `${c.user.strikes} times`} before.</p>}
        <div className="acts">
          {open && c.detail?.what === 'changed' && <button className="btn sm" disabled={busy} onClick={() => act(c, 'undo')}>Put the old time back</button>}
          {open && hasContent && !isResult && <button className="btn sm red" disabled={busy} onClick={() => ask('remove')}>Remove</button>}
          {c.tournament_id && !c.is_gone && <Link className="btn ghost sm" href={`/tournaments/${c.tournament_id}`}>Open tournament</Link>}
          {open && c.user && !c.is_hidden && <button className="btn ghost sm" disabled={busy} onClick={() => ask('warn')}>Warn</button>}
          {open && c.user && !isResult && <button className="btn ghost sm redtext" disabled={busy} onClick={() => ask('block')}>Block</button>}
          {open && <button className="btn ghost sm" disabled={busy} onClick={() => act(c, 'ok')}>Nothing wrong</button>}
        </div>
      </div>
    </div>
  );
}

function Decide({ c, action, onClose, act }: { c: SafetyCase; action: 'remove' | 'block' | 'warn'; onClose: () => void; act: (c: SafetyCase, a: SafetyAction, block?: boolean) => void }) {
  const who = c.user?.display_name ?? 'this person';
  const thing = THING[c.target_type].toLowerCase();
  if (action === 'warn') {
    return <Confirm title={`Warn ${who}?`} text="They must read the warning before they can go on using the app. It is written in their language." button="Send warning" onClose={onClose} onYes={() => act(c, 'warn')} />;
  }
  if (action === 'block') {
    return <Confirm danger title={`Block ${who}?`} text={`They cannot use the app until you unblock them.${c.target_type === 'user' ? '' : ` The ${thing} is removed.`}`} button="Block" onClose={onClose} onYes={() => act(c, 'block')} />;
  }
  if (c.next_step === 'block') {
    return (
      <Confirm
        danger
        title={`Block ${who} too?`}
        text={`${who} already broke the rules ${c.user?.strikes ?? 0} times. By your rules the next step is a block.`}
        button="Remove and block"
        other={{ label: 'Only remove', onClick: () => act(c, 'remove', false) }}
        onClose={onClose}
        onYes={() => act(c, 'remove', true)}
      />
    );
  }
  return <Confirm danger title={`Remove this ${thing}?`} text={`It disappears from the app. ${c.user ? STEP_TEXT[c.next_step] : ''}`} button="Remove" onClose={onClose} onYes={() => act(c, 'remove')} />;
}
