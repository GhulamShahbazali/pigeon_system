import type { AppControlData, AppSettings } from '@/lib/appControl';

/** The first app version that can draw the server's dialogs. */
const DRAWS_DIALOGS = '1.1.0';

const parts = (v: string | null) => /^\s*v?(\d+(?:\.\d+){0,3})(?:[+-].*)?\s*$/.exec(v ?? '')?.[1].split('.').map(Number) ?? null;

/** Negative when [a] is older than [b]; null when either is not a version. */
function compare(a: string | null, b: string | null): number | null {
  const [x, y] = [parts(a), parts(b)];
  if (!x || !y) return null;
  for (let i = 0; i < Math.max(x.length, y.length); i++) {
    const d = (x[i] ?? 0) - (y[i] ?? 0);
    if (d) return d;
  }
  return 0;
}
const older = (a: string | null, b: string | null) => (compare(a, b) ?? 0) < 0;
const phones = (n: number) => `${n} ${n === 1 ? 'phone' : 'phones'}`;

/** Says on how many phones the update dialog shows with these settings, and why not on the others. */
export default function UpdateReach({ settings: s, versions }: { settings: AppSettings; versions: AppControlData['versions'] }) {
  if (!s.suggest_update && !s.force_update) return null;
  const lines = (['android', 'ios'] as const).flatMap((platform) => {
    const mine = versions.filter((v) => v.platform === platform);
    if (!mine.length) return [];
    const [name, latest, min] = platform === 'ios' ? ['iPhone', s.ios_latest, s.ios_min] : ['Android', s.android_latest, s.android_min];
    const asked = mine.filter((v) => (s.suggest_update && older(v.version, latest)) || (s.force_update && older(v.version, min)));
    const count = (list: typeof mine) => list.reduce((n, v) => n + v.phones, 0);
    const cannot = count(asked.filter((v) => older(v.version, DRAWS_DIALOGS)));
    const sees = count(asked) - cannot;
    const locked = s.force_update ? count(asked.filter((v) => older(v.version, min) && !older(v.version, DRAWS_DIALOGS))) : 0;
    const highest = mine.reduce<string | null>((top, v) => (top === null || older(top, v.version) ? v.version : top), null);
    const why = [];
    if (s.suggest_update && !latest) why.push('Write the newest version above first.');
    else if (s.suggest_update && older(latest, highest)) why.push(`You wrote ${latest} as the newest, but a phone already has ${highest}. Write a higher version once it can be downloaded.`);
    if (locked) why.push(`${phones(locked)} cannot use the app until ${locked === 1 ? 'it updates' : 'they update'}, so ${min} must already be there to download.`);
    else if (s.force_update && !min) why.push('Force does nothing yet: write the oldest allowed version above.');
    else if (s.force_update && sees) why.push(`People can close it: Force only locks apps older than ${min}, the oldest allowed. To lock more, raise that number once the new app can be downloaded.`);
    if (cannot) why.push(`${phones(cannot)} ${cannot === 1 ? 'has' : 'have'} an app older than ${DRAWS_DIALOGS}, which cannot show dialogs. Send ${cannot === 1 ? 'it' : 'them'} a notification instead.`);
    return [{ name, sees, why: why.join(' ') }];
  });
  return (
    <>
      {lines.map((l) => (
        <div key={l.name} className={`reach ${l.sees ? '' : 'none'}`} role="status">
          <b>{l.sees ? `${l.name}: the dialog shows on ${phones(l.sees)}.` : `${l.name}: the dialog shows on no phone.`}</b>
          {l.why && <span>{l.why}</span>}
        </div>
      ))}
    </>
  );
}
