'use client';

const BASE = process.env.NEXT_PUBLIC_API_BASE ?? 'http://localhost:3000/v1';
const TOKEN_KEY = 'pf_admin_token';

/** Keep only valid JWT characters — strips stray whitespace / non-ASCII that a
 *  paste can introduce (which otherwise breaks the fetch Authorization header:
 *  "String contains non ISO-8859-1 code point"). */
function sanitize(t: string): string {
  return (t ?? '').replace(/[^A-Za-z0-9._-]/g, '');
}

export function getToken(): string {
  try {
    return sanitize(localStorage.getItem(TOKEN_KEY) ?? '');
  } catch {
    return '';
  }
}
export function setToken(t: string): void {
  try {
    localStorage.setItem(TOKEN_KEY, sanitize(t));
  } catch {
    /* ignore */
  }
}
export function clearToken(): void {
  try {
    localStorage.removeItem(TOKEN_KEY);
  } catch {
    /* ignore */
  }
}

export class ApiError extends Error {
  constructor(public status: number, public code: string, message: string) {
    super(message);
  }
}

/** Photos uploaded in the app are stored as `/uploads/…` on the server. */
export function mediaSrc(url: string | null | undefined): string | null {
  if (!url) return null;
  const i = url.indexOf('/uploads/');
  return i >= 0 ? BASE.replace(/\/v1\/?$/, '') + url.slice(i) : url;
}

/** One sentence for a person: the reason for the first wrong field, else the message. */
function errorText(err: any, fallback: string): string {
  const fields = err?.details?.fields as Record<string, string> | undefined;
  const first = fields && Object.entries(fields)[0];
  if (!first) return err?.message ?? fallback;
  const name = first[0].split('.').slice(-2).join(' ').replace(/_/g, ' ').replace(/ id$/, ' ID');
  return err.code === 'invalid_request' ? `${name[0].toUpperCase()}${name.slice(1)}: ${first[1]}` : err.message;
}

/** Thin fetch wrapper: attaches the superadmin Bearer token, returns the whole answer. */
async function send(path: string, init: RequestInit = {}): Promise<any> {
  const res = await fetch(BASE + path, {
    ...init,
    headers: {
      'Content-Type': 'application/json',
      Authorization: `Bearer ${getToken()}`,
      ...(init.headers ?? {}),
    },
    cache: 'no-store',
  }).catch(() => {
    throw new ApiError(0, 'offline', 'The server did not answer. It may be waking up, try again in a minute.');
  });
  let body: any = null;
  try {
    body = await res.json();
  } catch {
    /* 204 */
  }
  if (!res.ok) {
    const err = body?.error ?? {};
    throw new ApiError(res.status, err.code ?? 'error', errorText(err, res.statusText));
  }
  return body;
}

export async function apiFetch<T = any>(path: string, init: RequestInit = {}): Promise<T> {
  const body = await send(path, init);
  // Endpoints return either { data } or a bare object (overview).
  return (body && 'data' in body ? body.data : body) as T;
}

/** One page of a list, with how many there are in each filter. */
export interface Page<T, F extends string, X = unknown> {
  data: T[];
  meta: { offset: number; limit: number; total: number; counts: Record<F, number> } & X;
}

export const api = {
  get: <T>(p: string) => apiFetch<T>(p),
  patch: <T>(p: string, b: unknown) => apiFetch<T>(p, { method: 'PATCH', body: JSON.stringify(b) }),
  post: <T>(p: string, b?: unknown) =>
    apiFetch<T>(p, { method: 'POST', body: b ? JSON.stringify(b) : undefined }),
  del: <T>(p: string, b?: unknown) =>
    apiFetch<T>(p, { method: 'DELETE', body: b ? JSON.stringify(b) : undefined }),
  page: <T, F extends string, X = unknown>(p: string): Promise<Page<T, F, X>> => send(p),
};

/** Staff login — username + password → stores the returned session token. */
export async function login(username: string, password: string): Promise<void> {
  const r = await apiFetch<{ session_token: string }>('/auth/admin/login', {
    method: 'POST',
    body: JSON.stringify({ username, password }),
  });
  if (!r?.session_token) throw new ApiError(500, 'error', 'No token returned');
  setToken(r.session_token);
}

/** Uploads a photo and returns where it is. */
export async function uploadPhoto(file: File): Promise<string> {
  const form = new FormData();
  form.append('file', file);
  const res = await fetch(`${BASE}/media`, { method: 'POST', headers: { Authorization: `Bearer ${getToken()}` }, body: form }).catch(() => null);
  const body = await res?.json().catch(() => null);
  if (!res?.ok) throw new ApiError(res?.status ?? 0, 'upload', body?.error?.message ?? 'The photo was not uploaded. Try again.');
  return body.data.url;
}
