'use client';

import { useCallback, useEffect, useState } from 'react';

/** Loads something for a page, runs actions on it, and says what happened. */
export function useAdminPage<T>(load: () => Promise<T>, deps: unknown[]) {
  const [data, setData] = useState<T | null>(null);
  const [error, setError] = useState<string | null>(null);
  const [said, setSaid] = useState<string | null>(null);
  const [busy, setBusy] = useState(false);

  // eslint-disable-next-line react-hooks/exhaustive-deps
  const reload = useCallback(async () => {
    try {
      setData(await load());
      setError(null);
    } catch (e: any) {
      setError(e?.message ?? 'Could not load this page');
    }
  }, deps);
  useEffect(() => void reload(), [reload]);
  useEffect(() => {
    if (!said) return;
    const t = setTimeout(() => setSaid(null), 4000);
    return () => clearTimeout(t);
  }, [said]);

  const run = useCallback(
    async (work: () => Promise<unknown>, message: string): Promise<boolean> => {
      setBusy(true);
      try {
        await work();
        await reload();
        setSaid(message);
        return true;
      } catch (e: any) {
        setError(e?.message ?? 'It did not work. Try again.');
        return false;
      } finally {
        setBusy(false);
      }
    },
    [reload],
  );
  return { data, error, said, busy, reload, run, setSaid };
}
