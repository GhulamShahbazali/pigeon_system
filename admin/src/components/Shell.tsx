'use client';

import { useEffect, useState } from 'react';
import { usePathname, useRouter } from 'next/navigation';
import Link from 'next/link';
import { clearToken, getToken } from '@/lib/api';
import { Icon, type IconName } from './ui';

interface NavItem {
  href: string;
  icon: IconName;
  label: string;
  /** Its name in the bar at the bottom on a phone; without one it is behind "More". */
  bar?: string;
}

/** In groups, with a little room between them. */
const GROUPS: NavItem[][] = [
  [{ href: '/dashboard', icon: 'dashboard', label: 'Dashboard', bar: 'Home' }],
  [
    { href: '/users', icon: 'users', label: 'Users', bar: 'Users' },
    { href: '/posts', icon: 'posts', label: 'Posts' },
    { href: '/tournaments', icon: 'tournaments', label: 'Tournaments', bar: 'Tournaments' },
    { href: '/records', icon: 'records', label: 'Flight records' },
    { href: '/safety', icon: 'safety', label: 'Safety' },
  ],
  [
    { href: '/bots', icon: 'bots', label: 'Bots', bar: 'Bots' },
    { href: '/notifications', icon: 'notifications', label: 'Notifications' },
    { href: '/ads', icon: 'ads', label: 'Ads' },
  ],
  [
    { href: '/app-control', icon: 'app', label: 'App control' },
    { href: '/log', icon: 'log', label: 'Activity log' },
  ],
];
const NAV = GROUPS.flat();

/** Shared admin shell: sign-in gate, side menu (icons only on a tablet) and a bottom bar on a phone. */
export default function Shell({ children }: { children: React.ReactNode }) {
  const router = useRouter();
  const pathname = usePathname();
  const [ready, setReady] = useState(false);
  const [more, setMore] = useState(false);

  useEffect(() => {
    if (!getToken()) router.replace('/login');
    else setReady(true);
  }, [router]);
  useEffect(() => setMore(false), [pathname]);

  if (!ready) return null;

  const isOn = (n: NavItem) => pathname === n.href || pathname.startsWith(n.href + '/');

  return (
    <div className={`shell ${more ? 'more' : ''}`}>
      <div className="mobile-top">
        <div className="logo">🕊️</div>PigeonFly admin
      </div>
      {more && <div className="scrim" onClick={() => setMore(false)} />}
      <aside className="side">
        <div className="brand">
          <div className="logo">🕊️</div>
          <div>
            <b>PigeonFly</b>
            <span>Admin Console</span>
          </div>
        </div>
        {GROUPS.map((group) => (
          <div key={group[0].href} className="navgroup">
            {group.map((n) => (
              <Link key={n.href} href={n.href} title={n.label} className={`navitem ${isOn(n) ? 'on' : ''}`} onClick={() => setMore(false)}>
                <Icon name={n.icon} /> <span>{n.label}</span>
              </Link>
            ))}
          </div>
        ))}
        <div className="foot">
          <button
            type="button"
            className="signout"
            onClick={() => {
              clearToken();
              router.replace('/login');
            }}
          >
            Sign out
          </button>
        </div>
      </aside>
      <main className="main">{children}</main>
      <nav className="mobile-bar">
        {NAV.filter((n) => n.bar).map((n) => (
          <Link key={n.href} href={n.href} className={isOn(n) ? 'on' : ''}>
            <Icon name={n.icon} size={22} />
            {n.bar}
          </Link>
        ))}
        <button type="button" className={NAV.some((n) => !n.bar && isOn(n)) ? 'on' : ''} aria-expanded={more} onClick={() => setMore(!more)}>
          <Icon name="more" size={22} />
          More
        </button>
      </nav>
    </div>
  );
}
