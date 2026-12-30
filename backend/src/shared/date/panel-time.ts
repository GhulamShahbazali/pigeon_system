import { addDays, zonedToUtc } from './tz';

/** The panel counts its days on Pakistan's clock. */
export const PANEL_TZ = 'Asia/Karachi';

export const panelDay = (at = new Date()) => new Intl.DateTimeFormat('en-CA', { timeZone: PANEL_TZ }).format(at);
export const startOfPanelDay = (day = panelDay()) => zonedToUtc(day, '00:00', PANEL_TZ);
/** The last [n] days, oldest first, today included. */
export const lastDays = (n: number, today = panelDay()) => Array.from({ length: n }, (_, i) => addDays(today, i - n + 1));
export const panelHour = (at = new Date()) =>
  Number(new Intl.DateTimeFormat('en-GB', { timeZone: PANEL_TZ, hour: '2-digit', hourCycle: 'h23' }).format(at));
