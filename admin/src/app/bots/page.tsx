'use client';

import { useState } from 'react';
import Overview from '@/components/bots/Overview';
import PhotosAndText from '@/components/bots/PhotosAndText';
import Roster from '@/components/bots/Roster';
import Speed from '@/components/bots/Speed';
import { Tabs, Toggle } from '@/components/ui';
import { Bots } from '@/lib/bots';
import { useAdminPage } from '@/lib/useAdminPage';

type Tab = 'overview' | 'bots' | 'speed' | 'content';
const TABS: { value: Tab; label: string }[] = [
  { value: 'overview', label: 'Overview' },
  { value: 'bots', label: 'Bots' },
  { value: 'speed', label: 'Speed' },
  { value: 'content', label: 'Photos and text' },
];

export default function BotsPage() {
  const [tab, setTab] = useState<Tab>('overview');
  const { data, error, said, busy, run, reload } = useAdminPage(() => Bots.overview(), []);

  return (
    <>
      <div className="pagehead">
        <div>
          <h1>Bots</h1>
          <p>They post, like, follow and run tournaments so the app never looks empty.</p>
        </div>
        {data && (
          <div className="power">
            <div>
              <b className={data.enabled ? 'on' : ''}>{data.enabled ? 'Running' : 'Stopped'}</b>
              <span>{data.awake_now} of {data.total_bots} awake now</span>
            </div>
            <Toggle label="Bots are running" on={data.enabled} disabled={busy} onChange={(on) => void run(() => Bots.updateConfig({ enabled: on }), on ? 'Bots are running' : 'Bots stopped')} />
          </div>
        )}
      </div>
      {error && <div className="err">{error}</div>}
      <Tabs items={TABS} value={tab} onChange={setTab} />
      {tab === 'overview' && (data ? <Overview data={data} busy={busy} onSource={(s) => void run(() => Bots.setSource(s), 'Saved')} onPick={() => setTab('bots')} /> : !error && <p className="muted">Loading…</p>)}
      {tab === 'bots' && <Roster onPicked={() => void reload()} />}
      {tab === 'speed' && <Speed />}
      {tab === 'content' && <PhotosAndText />}
      {said && <div className="said" role="status">{said}</div>}
    </>
  );
}
