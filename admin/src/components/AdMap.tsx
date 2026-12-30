'use client';

import type { AdsSettings, UnitKind } from '@/lib/ads';
import { KIND_TITLES, SCREENS, plural } from './GoogleAdsPanel';

/** Every screen with the ads people see there, from the settings as they are now. */
export default function AdMap({ s, ownRunning }: { s: AdsSettings; ownRunning: boolean }) {
  const g = s.google;
  const shows = (kind: UnitKind) => s.enabled && g.on && g.units[kind].on && (g.test || !!g.units[kind].id);
  const google = (kind: UnitKind, here = true) => ({ name: KIND_TITLES[kind], on: shows(kind) && here });
  const own = (on: boolean) => ({ name: 'Your own ad', on: s.enabled && ownRunning && on });
  const inList = (on: boolean) => (ownRunning ? own(on) : google('native', on));
  const bannerOn = SCREENS.filter(([key]) => !g.banner_off.includes(key)).map(([, label]) => label);
  const bannerOff = SCREENS.filter(([key]) => g.banner_off.includes(key)).map(([, label]) => label);

  const rows: { screen: string; ads: { name: string; on: boolean }[]; when: string }[] = [
    {
      screen: 'App opens',
      ads: [s.app_open && ownRunning ? own(true) : google('app_open')],
      when: g.test ? 'Every start while Test ads is on, later once in ' + plural(g.app_open_hours, 'hour') : `Once in ${plural(g.app_open_hours, 'hour')}. Not the very first time`,
    },
    { screen: 'Home', ads: [inList(s.between_posts)], when: `After every ${s.posts_gap} posts, or after the last one when there are fewer` },
    { screen: 'Tournaments tab', ads: [inList(s.tournament_list)], when: 'After every 5 tournaments, or after the last one when there are fewer' },
    { screen: 'Records and Profile tabs', ads: [], when: 'No ads' },
    { screen: bannerOn.join(', ') || 'Screens without the bottom menu', ads: [google('banner', bannerOn.length > 0)], when: 'At the bottom, all the time. Hidden while they type' },
    ...(bannerOff.length ? [{ screen: bannerOff.join(', '), ads: [google('banner', false)], when: 'The banner is turned off here' }] : []),
    {
      screen: 'Going back from any screen',
      ads: [google('interstitial'), google('rewarded_interstitial')],
      when: `In turns: after ${plural(g.every_screens, 'opened screen')} and ${plural(g.minutes_between, 'minute')} since the last big ad`,
    },
    { screen: 'Settings', ads: [google('rewarded')], when: `Only when they tap "No ads for ${plural(g.reward_minutes, 'minute')}" there` },
    ...(ownRunning && (s.tournament_page || s.full_screen)
      ? [{ screen: 'Tournament page', ads: [own(true)], when: [s.tournament_page && 'At the bottom of the page', s.full_screen && `full screen when they leave, at most ${s.full_screen_per_day} a day`].filter(Boolean).join(', ') }]
      : []),
  ];

  return (
    <div className="panel padded">
      <h2>Which ad on which screen</h2>
      {rows.map(({ screen, ads, when }) => (
        <div key={screen} className="maprow">
          <b>{screen}</b>
          <div>
            {ads.map((a) => <span key={a.name} className={`tag ${a.on ? 'ok' : 'grey'}`}>{a.name}{a.on ? '' : ': off'}</span>)}
            <p>{when}</p>
          </div>
        </div>
      ))}
    </div>
  );
}
