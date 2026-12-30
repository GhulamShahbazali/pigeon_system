'use client';

import { useState } from 'react';
import Link from 'next/link';
import { Confirm, SwitchRow } from '@/components/ui';
import { Admin, type Split } from '@/lib/admin';
import { Ads } from '@/lib/ads';
import { AppControl } from '@/lib/appControl';
import { Bots } from '@/lib/bots';
import { fmtCalendar, fmtCount } from '@/lib/format';
import { useAdminPage } from '@/lib/useAdminPage';

const load = async () => {
  const [overview, app, ads] = await Promise.all([Admin.dashboard(), AppControl.get(), Ads.get()]);
  return { overview, app, ads: ads.settings.enabled };
};

function phonesText(phones: { version: string | null; count: number }[]): string {
  const all = phones.reduce((n, p) => n + p.count, 0);
  if (!all) return 'No phone has the app yet';
  const have = `${all} ${all === 1 ? 'phone has' : 'phones have'} the app`;
  const { version, count } = phones[0];
  if (!version) return have;
  return count === all ? `${have}, all on version ${version}` : `${have}, ${count} on version ${version}`;
}

export default function DashboardPage() {
  const { data, error, said, busy, run } = useAdminPage(load, []);
  const [closing, setClosing] = useState(false);
  if (!data) return error ? <div className="err">{error}</div> : <p className="muted">Loading…</p>;
  const { overview: o, app, ads } = data;

  const days = o.new_people;
  const top = Math.max(...days.map((d) => d.count), 1);
  const quiet = o.bots.enabled && o.bots.worked_hours < o.bots.hours_so_far - 1;
  const todo: { tag: string; tone: string; text: string; href: string; link: string }[] = [
    {
      tag: 'Safety',
      tone: o.safety.waiting ? 'bad' : 'grey',
      text: o.safety.waiting ? `${o.safety.waiting} ${o.safety.waiting === 1 ? 'thing is' : 'things are'} waiting for you to decide` : 'Nothing is waiting for you',
      href: '/safety',
      link: 'Open safety',
    },
    ...(quiet
      ? [{ tag: 'Server', tone: 'amber', text: `Bots worked in only ${o.bots.worked_hours} of the last ${o.bots.hours_so_far} hours`, href: '/bots', link: 'See the hours' }]
      : []),
    ...(app.support_whatsapp ? [] : [{ tag: 'Contact', tone: 'blue', text: 'No support WhatsApp is set, so blocked people cannot reach you', href: '/app-control', link: 'Add it' }]),
  ];

  return (
    <>
      <div className="pagehead">
        <div>
          <h1>Dashboard</h1>
          <p>What is real, what is bots, and what needs you.</p>
        </div>
      </div>
      {error && <div className="err">{error}</div>}
      <div className="panel split3">
        <Number href="/users" label="Real people" value={o.people} note={phonesText(o.phones)} />
        <Number href="/tournaments" label="Real tournaments" value={o.tournaments} />
        <Number href="/posts" label="Real posts" value={o.posts} />
      </div>
      <div className="cols">
        <div className="panel">
          <h2>New people, last 14 days</h2>
          <div className="joined" role="img" aria-label={`New people by day: ${days.map((d) => `${fmtCalendar(d.day)} ${d.count}`).join(', ')}`}>
            {days.map((d) => (
              <div key={d.day} title={`${fmtCalendar(d.day)}: ${d.count}`}>
                <em>{d.count || ''}</em>
                <i style={{ height: `${(d.count / top) * 100}%` }} />
              </div>
            ))}
          </div>
          <div className="axis"><span>{fmtCalendar(days[0].day)}</span><span>Today</span></div>
        </div>
        <div className="panel padded">
          <h2>App right now</h2>
          <SwitchRow
            title="App is open"
            hint="Turn off to show a maintenance screen"
            on={!app.maintenance}
            disabled={busy}
            onChange={(on) => (on ? void run(() => AppControl.save({ maintenance: false }), 'The app is open') : setClosing(true))}
          />
          <SwitchRow
            title="Ads"
            hint={ads ? 'People see your ads' : 'Nobody sees ads'}
            on={ads}
            disabled={busy}
            onChange={(on) => void run(() => Ads.save({ enabled: on }), on ? 'Ads are on' : 'Nobody sees ads')}
          />
          <SwitchRow
            title="Bots"
            hint={`${o.bots.awake} of ${o.bots.total} awake`}
            on={o.bots.enabled}
            disabled={busy}
            onChange={(on) => void run(() => Bots.updateConfig({ enabled: on }), on ? 'Bots are running' : 'Bots stopped')}
          />
          <SwitchRow
            title="New sign ups"
            hint={app.allow_signups ? 'Anyone can join' : 'Nobody new can join'}
            on={app.allow_signups}
            disabled={busy}
            onChange={(on) => void run(() => AppControl.save({ allow_signups: on }), on ? 'Anyone can join' : 'Sign ups are closed')}
          />
        </div>
      </div>
      <div className="panel" style={{ marginTop: 18 }}>
        <h2>Needs you</h2>
        {todo.map((t) => (
          <div key={t.tag} className="todo">
            <span className={`tag ${t.tone}`}>{t.tag}</span>
            <span>{t.text}</span>
            <Link href={t.href} className="linkbtn">{t.link}</Link>
          </div>
        ))}
      </div>
      {closing && (
        <Confirm
          danger
          title="Close the app for everyone?"
          text="People see a maintenance screen until you turn it on again. The text is in App control."
          button="Close the app"
          onClose={() => setClosing(false)}
          onYes={() => {
            setClosing(false);
            void run(() => AppControl.save({ maintenance: true }), 'The app is closed');
          }}
        />
      )}
      {said && <div className="said" role="status">{said}</div>}
    </>
  );
}

function Number({ href, label, value, note }: { href: string; label: string; value: Split; note?: string }) {
  return (
    <Link href={href}>
      <span>{label}</span>
      <b className="num">{fmtCount(value.real)}</b>
      <small>{note ?? `and ${fmtCount(value.bots)} by bots`}</small>
    </Link>
  );
}
