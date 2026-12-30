/** Which dialogs the app must put in front of a person. The app only draws them. */

export type Platform = 'android' | 'ios';

export interface VersionRules {
  latest: string | null;
  min: string | null;
  storeUrl: string | null;
  suggest: boolean;
  force: boolean;
  message: string | null;
}

export interface OpenNotice {
  id: string;
  kind: 'warning' | 'message' | 'update';
  title: string | null;
  body: string | null;
  strict: boolean;
}

export interface Dialog {
  type: 'maintenance' | 'suspended' | 'blocked' | 'update' | 'warning' | 'message';
  /** Set when closing it must be reported (`POST /app/notices/:id/ack`). */
  id: string | null;
  /** null = the app writes it in the person's own language. */
  title: string | null;
  message: string | null;
  dismissible: boolean;
  until: string | null;
  url: string | null;
}

export interface StatusInput {
  maintenance: { on: boolean; message: string | null };
  suspension: { title: string | null; message: string | null; until: Date | null } | null;
  version: string | null;
  rules: VersionRules;
  notices: OpenNotice[];
}

function parts(v: string | null): number[] | null {
  const m = /^\s*v?(\d+(?:\.\d+){0,3})(?:[+-].*)?\s*$/.exec(v ?? '');
  return m ? m[1].split('.').map(Number) : null;
}

/** Negative when `a` is older than `b`; null when either is not a version. */
export function compareVersions(a: string | null, b: string | null): number | null {
  const x = parts(a);
  const y = parts(b);
  if (!x || !y) return null;
  for (let i = 0; i < Math.max(x.length, y.length); i++) {
    const d = (x[i] ?? 0) - (y[i] ?? 0);
    if (d) return Math.sign(d);
  }
  return 0;
}

const olderThan = (a: string | null, b: string | null) => (compareVersions(a, b) ?? 0) < 0;

export function buildDialogs({ maintenance, suspension, version, rules, notices }: StatusInput): Dialog[] {
  const base = { id: null, title: null, until: null, url: null };
  if (maintenance.on) {
    return [{ ...base, type: 'maintenance', message: maintenance.message, dismissible: false }];
  }
  if (suspension) {
    return [
      {
        ...base,
        type: suspension.until ? 'suspended' : 'blocked',
        title: suspension.title,
        message: suspension.message,
        until: suspension.until?.toISOString() ?? null,
        dismissible: false,
      },
    ];
  }

  // Someone who already has the newest version has nothing to update to.
  const upToDate = (compareVersions(version, rules.latest) ?? -1) >= 0;
  const asked = upToDate ? [] : notices.filter((n) => n.kind === 'update');
  const strict = asked.find((n) => n.strict);
  const update = (n: OpenNotice | undefined, dismissible: boolean): Dialog => ({
    ...base,
    type: 'update',
    id: n?.id ?? null,
    title: n?.title ?? null,
    message: n?.body ?? rules.message,
    url: rules.storeUrl,
    dismissible,
  });

  if (strict || (rules.force && olderThan(version, rules.min))) return [update(strict, false)];

  const own = (kind: 'warning' | 'message'): Dialog[] =>
    notices
      .filter((n) => n.kind === kind)
      .map((n) => ({ ...base, type: kind, id: n.id, title: n.title, message: n.body, dismissible: true }));

  const dialogs = [...own('warning'), ...own('message')];
  if (asked.length || (rules.suggest && olderThan(version, rules.latest))) dialogs.push(update(asked[0], true));
  return dialogs;
}
