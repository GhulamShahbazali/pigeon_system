'use client';

import { useEffect, useState } from 'react';
import PhonePreview from '@/components/PhonePreview';
import { Chips, Confirm, Modal, Pager } from '@/components/ui';
import { Broadcasts, type Audience, type Broadcast, type BroadcastDraft, type BroadcastKind } from '@/lib/admin';
import { fmtCount, fmtDateTime } from '@/lib/format';
import { Posts } from '@/lib/posts';
import { Tournaments } from '@/lib/tournaments';
import { useAdminPage } from '@/lib/useAdminPage';

type Opens = 'app' | 'tournament' | 'post' | 'link';
interface Thing {
  id: string;
  name: string;
}

const PAGE = 20;
const KINDS: { value: BroadcastKind; label: string }[] = [
  { value: 'notification', label: 'Notification' },
  { value: 'message', label: 'Dialog inside the app' },
  { value: 'update', label: 'Update dialog' },
];
const KIND_HINT: Record<BroadcastKind, string> = {
  notification: 'Arrives even when the app is closed.',
  message: 'Shows when they open the app, until they tap OK.',
  update: 'Asks them to update. Nobody sees it who already has the newest version.',
};
const STATE: Record<Broadcast['state'], [string, string]> = {
  waiting: ['Waiting', 'amber'],
  sending: ['Sending', 'blue'],
  sent: ['Sent', 'ok'],
  cancelled: ['Cancelled', 'grey'],
};
const people = (n: number) => `${fmtCount(n)} ${n === 1 ? 'person' : 'people'}`;
const country = (code: string) => new Intl.DisplayNames('en', { type: 'region' }).of(code) ?? code;

function audienceText(a: Audience): string {
  switch (a.who) {
    case 'everyone':
      return 'Everyone';
    case 'country':
      return `People in ${country(a.value ?? '')}`;
    case 'platform':
      return a.value === 'ios' ? 'iPhone only' : 'Android only';
    case 'inactive':
      return 'Not active for 7 days';
  }
}

export default function NotificationsPage() {
  const [kind, setKind] = useState<BroadcastKind>('notification');
  const [title, setTitle] = useState('');
  const [body, setBody] = useState('');
  const [strict, setStrict] = useState(false);
  const [who, setWho] = useState<'everyone' | 'country' | 'android' | 'ios' | 'inactive'>('everyone');
  const [code, setCode] = useState('');
  const [opens, setOpens] = useState<Opens>('app');
  const [thing, setThing] = useState<Thing | null>(null);
  const [link, setLink] = useState('');
  const [reach, setReach] = useState<{ people: number; phones: number } | null>(null);
  const [countries, setCountries] = useState<{ code: string; people: number }[]>([]);
  const [asking, setAsking] = useState<'now' | 'later' | 'try' | null>(null);
  const [offset, setOffset] = useState(0);
  const { data: sent, error, said, busy, run, reload } = useAdminPage(() => Broadcasts.list(offset, PAGE), [offset]);

  useEffect(() => {
    Broadcasts.countries().then((c) => {
      setCountries(c);
      setCode(c[0]?.code ?? '');
    }, () => setCountries([]));
  }, []);

  const audience: Audience =
    who === 'country' ? { who, value: code } : who === 'android' || who === 'ios' ? { who: 'platform', value: who } : { who };
  useEffect(() => {
    let current = true;
    setReach(null);
    if (who === 'country' && !code) return;
    Broadcasts.reach(audience).then((r) => current && setReach(r), () => undefined);
    return () => {
      current = false;
    };
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [who, code]);

  // Until everything went out, look again now and then.
  const moving = sent?.data.some((b) => b.state === 'sending' || (b.state === 'waiting' && Date.parse(b.send_at) <= Date.now() + 15_000));
  useEffect(() => {
    if (!moving) return;
    const t = setInterval(() => void reload(), 5000);
    return () => clearInterval(t);
  }, [moving, reload]);

  const isNote = kind === 'notification';
  const draft: BroadcastDraft = {
    kind,
    title: title.trim(),
    body: body.trim(),
    strict,
    audience,
    opens: !isNote || opens === 'app' ? null : { type: opens, value: opens === 'link' ? link.trim() : (thing?.id ?? '') },
  };
  const ready = (kind === 'update' || !!draft.body) && (!draft.opens || !!draft.opens.value);

  async function send(at: string | null) {
    setAsking(null);
    const ok = await run(() => Broadcasts.send({ ...draft, send_at: at }), at ? 'It will go out at that time' : 'It goes out within a few seconds');
    if (!ok) return;
    setTitle('');
    setBody('');
    setOffset(0);
  }

  return (
    <>
      <div className="pagehead">
        <div>
          <h1>Notifications</h1>
          <p>Write to everyone, or only to some. To write to one person, open them in Users.</p>
        </div>
      </div>
      {error && <div className="err">{error}</div>}
      <div className="cols">
        <div className="panel padded form">
          <label>How it shows</label>
          <Chips items={KINDS} value={kind} onChange={setKind} />
          <p className="fieldhint">{KIND_HINT[kind]}</p>
          <label htmlFor="title">Title</label>
          <input id="title" className="field" maxLength={80} placeholder={kind === 'update' ? 'Leave empty for "Update PigeonFly"' : 'New Year cup is open'} value={title} onChange={(e) => setTitle(e.target.value)} />
          <label htmlFor="body">Message</label>
          <textarea id="body" className="field" rows={3} maxLength={500} placeholder={kind === 'update' ? 'Leave empty to use the message from App control' : ''} value={body} onChange={(e) => setBody(e.target.value)} />
          {kind === 'update' && (
            <>
              <label>How strict</label>
              <Chips items={[{ value: 'skip', label: 'They can skip it' }, { value: 'must', label: 'They must update' }]} value={strict ? 'must' : 'skip'} onChange={(v) => setStrict(v === 'must')} />
            </>
          )}
          <label>Who gets it</label>
          <Chips
            items={[
              { value: 'everyone', label: 'Everyone' },
              { value: 'country', label: 'A country' },
              { value: 'android', label: 'Android only' },
              { value: 'ios', label: 'iPhone only' },
              { value: 'inactive', label: 'Not active for 7 days' },
            ]}
            value={who}
            onChange={setWho}
          />
          {who === 'country' && (
            <select className="field" style={{ marginTop: 10 }} aria-label="Country" value={code} onChange={(e) => setCode(e.target.value)}>
              {countries.map((c) => <option key={c.code} value={c.code}>{country(c.code)}, {people(c.people)}</option>)}
            </select>
          )}
          {who === 'country' && !countries.length && <p className="fieldhint">Nobody has chosen a country yet.</p>}
          {isNote && reach && reach.phones < reach.people && (
            <p className="fieldhint">{people(reach.phones)} can be reached on the phone. The others see it in the app.</p>
          )}
          {isNote && (
            <>
              <label>What opens when they tap</label>
              <Chips<Opens>
                items={[{ value: 'app', label: 'Just the app' }, { value: 'tournament', label: 'A tournament' }, { value: 'post', label: 'A post' }, { value: 'link', label: 'A link' }]}
                value={opens}
                onChange={(o) => {
                  setOpens(o);
                  setThing(null);
                }}
              />
              {(opens === 'tournament' || opens === 'post') && <ThingPicker key={opens} type={opens} value={thing} onChange={setThing} />}
              {opens === 'link' && <input className="field" style={{ marginTop: 10 }} aria-label="Link" placeholder="https://" value={link} onChange={(e) => setLink(e.target.value)} />}
            </>
          )}
          <div className="acts" style={{ marginTop: 24 }}>
            <button className="btn sm" disabled={!ready || busy || !reach?.people} onClick={() => setAsking('now')}>{reach ? `Send to ${people(reach.people)}` : 'Send'}</button>
            <button className="btn ghost sm" disabled={!ready || busy || !reach?.people} onClick={() => setAsking('later')}>Send later</button>
            <button className="btn ghost sm" disabled={!ready || busy} onClick={() => setAsking('try')}>Try on my phone</button>
          </div>
        </div>
        <div className="panel previewbox">
          {isNote ? (
            <PhonePreview notification={{ title: title || 'PigeonFly', message: body || 'Your message' }} />
          ) : kind === 'update' ? (
            <PhonePreview dialog={{ tone: 'brand', icon: '↑', title: title || 'Update PigeonFly', message: body || 'A better version is ready.', action: 'Update now', secondary: strict ? undefined : 'Later' }} />
          ) : (
            <PhonePreview dialog={{ tone: 'brand', icon: 'i', title: title || 'PigeonFly', message: body || 'Your message', action: 'OK' }} />
          )}
        </div>
      </div>

      <div className="panel" style={{ marginTop: 18 }}>
        <h2>Sent before</h2>
        {sent?.data.length === 0 && <p className="empty">Nothing was sent yet.</p>}
        {sent?.data.map((b) => (
          <div key={b.id} className="sentrow">
            <div className="who2">
              <b>{b.title || (b.kind === 'update' ? 'Update PigeonFly' : 'PigeonFly')}</b>
              <span>{b.body || 'The message from App control'}</span>
            </div>
            <div className="muted">
              {KINDS.find((k) => k.value === b.kind)?.label}, {audienceText(b.audience)}
              <br />
              {fmtDateTime(b.sent_at ?? b.send_at)}{b.state === 'sent' ? `, ${people(b.recipients)}` : ''}
            </div>
            <span className={`tag ${STATE[b.state][1]}`}>{STATE[b.state][0]}</span>
            {b.state === 'waiting' && <button className="btn ghost sm" disabled={busy} onClick={() => void run(() => Broadcasts.cancel(b.id), 'Cancelled')}>Cancel</button>}
          </div>
        ))}
      </div>
      {sent && <Pager offset={offset} limit={PAGE} total={sent.meta.total} onMove={setOffset} />}

      {asking === 'now' && reach && (
        <Confirm
          title={`Send to ${people(reach.people)}?`}
          text={`${audienceText(audience)}. It cannot be taken back.${kind === 'update' && strict ? ' They cannot use the app until they update.' : ''}`}
          button="Send now"
          onClose={() => setAsking(null)}
          onYes={() => void send(null)}
        />
      )}
      {asking === 'later' && <Later onClose={() => setAsking(null)} onSend={(at) => void send(at)} />}
      {asking === 'try' && (
        <Try
          onClose={() => setAsking(null)}
          onSend={async (username) => {
            setAsking(null);
            localStorage.setItem(TRY_KEY, username);
            await run(() => Broadcasts.tryOn(username, draft), `Sent to @${username}`);
          }}
        />
      )}
      {said && <div className="said" role="status">{said}</div>}
    </>
  );
}

const TRY_KEY = 'pf_admin_try_on';

function Try({ onClose, onSend }: { onClose: () => void; onSend: (username: string) => void }) {
  const [name, setName] = useState(() => localStorage.getItem(TRY_KEY) ?? '');
  const clean = name.trim().replace(/^@/, '');
  return (
    <Modal
      title="Try on my phone"
      hint="Only this account gets it."
      onClose={onClose}
      footer={
        <>
          <button type="button" className="btn ghost sm" onClick={onClose}>Cancel</button>
          <button type="button" className="btn sm" disabled={!clean} onClick={() => onSend(clean)}>Send to this account</button>
        </>
      }
    >
      <div className="modal-body single">
        <div>
          <label htmlFor="try">Your username in the app</label>
          <input id="try" className="field" autoCapitalize="none" value={name} onChange={(e) => setName(e.target.value)} />
        </div>
      </div>
    </Modal>
  );
}

function Later({ onClose, onSend }: { onClose: () => void; onSend: (at: string) => void }) {
  const [at, setAt] = useState('');
  const date = at ? new Date(at) : null;
  const ok = !!date && date.getTime() > Date.now();
  return (
    <Modal
      title="Send later"
      hint="The time on this computer."
      onClose={onClose}
      footer={
        <>
          <button type="button" className="btn ghost sm" onClick={onClose}>Cancel</button>
          <button type="button" className="btn sm" disabled={!ok} onClick={() => date && onSend(date.toISOString())}>Send at this time</button>
        </>
      }
    >
      <div className="modal-body single">
        <div>
          <label htmlFor="at">When</label>
          <input id="at" type="datetime-local" className="field" value={at} onChange={(e) => setAt(e.target.value)} />
          {date && !ok && <p className="fieldhint bad">That time is already over.</p>}
        </div>
      </div>
    </Modal>
  );
}

/** Find the tournament or post that opens. */
function ThingPicker({ type, value, onChange }: { type: 'tournament' | 'post'; value: Thing | null; onChange: (t: Thing | null) => void }) {
  const [q, setQ] = useState('');
  const [found, setFound] = useState<Thing[]>([]);
  useEffect(() => {
    let current = true;
    const t = setTimeout(async () => {
      const list =
        type === 'tournament'
          ? (await Tournaments.list({ filter: 'all', q: q.trim(), offset: 0, limit: 6 })).data.map((x) => ({ id: x.id, name: x.title }))
          : (await Posts.list({ filter: 'all', q: q.trim(), offset: 0, limit: 6 })).data.map((x) => ({ id: x.id, name: `${x.author.display_name}: ${x.content || 'a photo'}` }));
      if (current) setFound(list);
    }, 300);
    return () => {
      current = false;
      clearTimeout(t);
    };
  }, [q, type]);

  if (value) {
    return (
      <div className="chosen">
        <span>{value.name}</span>
        <button type="button" className="linkbtn" onClick={() => onChange(null)}>Change</button>
      </div>
    );
  }
  return (
    <div className="picker">
      <input className="field" type="search" placeholder={type === 'tournament' ? 'Search a tournament' : 'Search a post'} aria-label="Search" value={q} onChange={(e) => setQ(e.target.value)} />
      {found.map((f) => <button key={f.id} type="button" onClick={() => onChange(f)}>{f.name}</button>)}
      {!found.length && <p className="fieldhint">Nothing found.</p>}
    </div>
  );
}
